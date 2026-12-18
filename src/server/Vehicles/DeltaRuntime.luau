--!strict
-- Server-owned driving loop for every vehicle in the roster. Roblox Studio play testing is still
-- needed to tune the physical assembly and verify device-specific controls.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Drivetrain = require(ReplicatedStorage.Shared.Simulation.Drivetrain)
local Suspension = require(ReplicatedStorage.Shared.Simulation.Suspension)
local Upgrades = require(ReplicatedStorage.Shared.Progression.Upgrades)
local VehicleRoster = require(ReplicatedStorage.Shared.VehicleDefinitions.VehicleRoster)

local VehicleDetails = require(script.Parent.VehicleDetails)
local TunedParts = require(script.Parent.TunedParts)
local Switches = require(script.Parent.Switches)
-- Loaded defensively: the market is an extra, and an error in it must not stop the bikes from loading.
local marketLoaded, marketModule = pcall(require, script.Parent.Parent.Market)
local Market = if marketLoaded then marketModule else {
	isListed = function(_player: Player, _vehicleId: string): boolean
		return false
	end,
	start = function() end,
}
if not marketLoaded then
	warn("[DeltaRuntime] Market module failed to load: " .. tostring(marketModule))
end
local TorusMesh = require(script.Parent.TorusMesh)

-- Smooth tyre and rim rings, built once in the background; wheels fall back to plain parts until ready.
task.spawn(function()
	TorusMesh.prepare("Tyre", 0.655, 0.12, 0.09, 64, 16)
	TorusMesh.prepare("Rim", 0.54, 0.05, 0.022, 48, 10)
end)

local function addRing(model: Model, wheel: BasePart, key: string, name: string, color: Color3, material: Enum.Material, offsetX: number): boolean
	local ring = TorusMesh.clone(key)
	if not ring then
		return false
	end
	ring.Name = name
	ring.Color = color
	ring.Material = material
	ring.Size = ring.Size * buildScale
	ring.CFrame = wheel.CFrame * CFrame.new(offsetX * buildScale, 0, 0)
	ring.Parent = model
	weldTo(wheel, ring)
	return true
end

-- The build kit of each bike, kept so the switches can be fitted once the runtime knows how to flip them.
local kits: { [Model]: VehicleDetails.Kit } = setmetatable({}, { __mode = "k" }) :: any
local Progression = require(script.Parent.Parent.Progression)

local DeltaRuntime = {}

-- Fuel, spark plug and clutch condition of each rider's bikes, kept for the session so putting a bike
-- away and spawning it again does not give a full tank and fresh plates.
local fuelBank: { [number]: { [string]: { fuel: number, plug: number, clutch: number, battery: number, chain: number, tyre: number } } } = {}
-- Fuel burn is sped up so a tank lasts minutes of play, not hours: real consumption x this.
local FUEL_TIME_SCALE = 18

-- Driving feel. Speeds are studs/s (about 1 km/h each); the powertrain itself works in metres.
local metersPerStud = 0.28
local reverseSpeedLimit = 5
local throttleResponse = 5 -- how fast the twist grip opens, in full turns per second
local maxSteerDegrees = 28
local steerResponse = 48 -- how fast the handlebars move towards the rider's input, in full locks per second
local steerReturn = 48 -- and how fast they come back to centre when the rider lets go or reverses
local steerSpeedFade = 0.4 -- how much of the lock is lost by the time the bike is at full speed (fast bikes twitch otherwise)
local yawSmoothing = 55 -- how quickly the turn rate follows the handlebars; removes the stepped feel of a held key
-- Wheelies: hold X with the throttle open, clutch out, in gear. The balance point is about 40 degrees.
local wheelieMaxAngle = 1.15 -- past this the bike loops out
local wheelieGravity = 6.2 -- pulls the front back down, per radian
local wheelieDamping = 1.6
-- Below the balance point gravity pulls the nose down; above it the bike tips over backwards, so a
-- wheelie is never held for you: the rider feathers the throttle and the rear brake to stay near it.
local wheelieBalance = 0.42 -- gravity starts to lose its grip here
local wheelieTipping = 0.72 -- and has fully reversed by here (the tipping point is about 0.57 rad, 33 degrees)
local wheelieLift = 5.6 -- angular acceleration at full throttle in first gear on a strong bike
local maxYawRate = 2.4 -- radians per second at low speed

local kilometersPerHourPerStudPerSecond = 0.28 * 3.6
local wheelRadiusUnits = 0.775
local wheelBaseUnits = 3.5

-- Suspension geometry, in unscaled vehicle space.
local forkAxis = Vector3.new(0, 0.8, -0.35).Unit -- from the front axle up the fork tubes
local swingarmPivot = Vector3.new(0, 0.17, -0.36)
local swingarmLength = 1.39

-- Size of the vehicle being built. createVehicle sets it and never yields.
local buildScale = 1.4

local function approach(value: number, target: number, step: number): number
	return if value < target then math.min(value + step, target) else math.max(value - step, target)
end

local function readAxis(value: any): number
	local axis = tonumber(value)
	if not axis or axis ~= axis or axis == math.huge or axis == -math.huge then
		return 0
	end
	return math.clamp(axis, -1, 1)
end

local function makePart(model: Model, name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = offset
	part.Color = color
	part.Material = material
	if shape == Enum.PartType.Ball and (size.X ~= size.Y or size.Y ~= size.Z) then
		-- Ball parts are forced to equal sides; a sphere mesh keeps the oval size.
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	else
		part.Shape = shape or Enum.PartType.Block
	end
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.Massless = true
	part.Parent = model
	return part
end

local function weldTo(root: BasePart, part: BasePart)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = root
end

local function makeLocalPart(
	model: Model,
	parent: BasePart,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?
): BasePart
	local scaledOffset = CFrame.new(offset.Position * buildScale) * offset.Rotation
	local part = makePart(
		model,
		name,
		size * buildScale,
		parent.CFrame * scaledOffset,
		color,
		material,
		shape
	)
	weldTo(parent, part)
	return part
end

local function makeBeam(
	model: Model,
	parent: BasePart,
	name: string,
	startPoint: Vector3,
	endPoint: Vector3,
	radius: number,
	color: Color3,
	material: Enum.Material
): BasePart
	local delta = endPoint - startPoint
	local length = delta.Magnitude
	local axis = delta.Unit
	local up = Vector3.yAxis - axis * axis:Dot(Vector3.yAxis)
	if up.Magnitude < 0.05 then
		up = Vector3.zAxis - axis * axis:Dot(Vector3.zAxis)
	end
	up = up.Unit
	local back = axis:Cross(up).Unit
	-- All of these are relative to the parent, so the beam turns with the bike.
	local localFrame = CFrame.fromMatrix((startPoint + endPoint) * 0.5, axis, up, back)
	return makeLocalPart(
		model,
		parent,
		name,
		Vector3.new(length, radius * 2, radius * 2),
		localFrame,
		color,
		material,
		Enum.PartType.Cylinder
	)
end

local function makeJoint(name: string, part0: BasePart, part1: BasePart): Motor6D
	local joint = Instance.new("Motor6D")
	joint.Name = name
	joint.Part0 = part0
	joint.Part1 = part1
	joint.C0 = part0.CFrame:ToObjectSpace(part1.CFrame)
	joint.Parent = part0
	return joint
end

local function createVehicle(spec: VehicleRoster.VehicleSpec, spawnCFrame: CFrame): Model
	buildScale = spec.scale
	local model = Instance.new("Model")
	model.Name = spec.name
	model:SetAttribute("VehicleId", spec.id)
	model:SetAttribute("EngineRunning", false)
	model:SetAttribute("EngineRPM", 0)
	model:SetAttribute("SpeedKmh", 0)
	model:SetAttribute("Gear", 0)
	model:SetAttribute("ClutchEngaged", false)
	-- Starting procedure: ignition on (I), fuel tap open (T), choke out when cold (C), neutral or clutch in, then F.
	model:SetAttribute("Ignition", false)
	model:SetAttribute("FuelTap", false)
	model:SetAttribute("FuelReserve", false)
	model:SetAttribute("Choke", false)
	model:SetAttribute("OnLift", false)

	local root = Instance.new("Part")
	root.Name = "Chassis"
	root.Size = Vector3.new(0.8, 0.4, 1.2)
	root.CFrame = spawnCFrame
	root.Color = Color3.fromRGB(25, 25, 25)
	root.Material = Enum.Material.Metal
	root.Anchored = false
	root.CanCollide = false
	root.Transparency = 1
	root.CustomPhysicalProperties = PhysicalProperties.new(1.1, 0, 0, 100, 1)
	root.RootPriority = 127
	root.Parent = model
	model.PrimaryPart = root

	local paint = spec.paint
	local trim = spec.trim
	local silver = Color3.fromRGB(153, 158, 156)
	local chrome = Color3.fromRGB(187, 190, 187)
	local black = Color3.fromRGB(43, 43, 40)
	local rubber = Color3.fromRGB(29, 28, 27)
	local cream = Color3.fromRGB(220, 207, 169)
	local amber = Color3.fromRGB(178, 105, 43)

	local collider = makeLocalPart(
		model,
		root,
		"ChassisCollider",
		Vector3.new(0.82, 0.8, 4.2),
		CFrame.new(0, 0.6, 0),
		black,
		Enum.Material.Metal,
		nil
	)
	collider.Transparency = 1
	collider.CanCollide = true
	collider.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 100, 1)

	local steeringOffset = Vector3.new(0, 1.55, 1.1)
	local steeringHead = makePart(
		model,
		"SteeringHead",
		Vector3.new(0.22, 0.22, 0.22) * buildScale,
		root.CFrame * CFrame.new(steeringOffset * buildScale),
		black,
		Enum.Material.Metal,
		Enum.PartType.Ball
	)
	steeringHead.Transparency = 1
	makeJoint("SteeringJoint", root, steeringHead)

	local forkLowerOffset = Vector3.new(0, 0.75, 1.45)
	local forkLower = makePart(
		model,
		"FrontForkLower",
		Vector3.new(0.18, 0.18, 0.18) * buildScale,
		root.CFrame * CFrame.new(forkLowerOffset * buildScale),
		black,
		Enum.Material.Metal,
		Enum.PartType.Ball
	)
	forkLower.Transparency = 1
	makeJoint("FrontSuspensionJoint", steeringHead, forkLower)

	local swingarmOffset = Vector3.new(0, 0.42, -0.5)
	local swingarm = makePart(
		model,
		"RearSwingarm",
		Vector3.new(0.18, 0.18, 0.18) * buildScale,
		root.CFrame * CFrame.new(swingarmOffset * buildScale),
		black,
		Enum.Material.Metal,
		Enum.PartType.Ball
	)
	swingarm.Transparency = 1
	makeJoint("RearSuspensionJoint", root, swingarm)
	-- Telescopic shocks: the body hangs from the frame, the rod rides on the swingarm.
	for _, side in ipairs({-1, 1}) do
		local top = Vector3.new(side * 0.27, 1.35, -1.0)
		local bottom = Vector3.new(side * 0.27, -0.07, -1.35)
		makeBeam(model, root, "ShockBody", top, top:Lerp(bottom, 0.5), 0.07, chrome, Enum.Material.Metal)
		makeBeam(model, swingarm, "ShockRod", bottom - swingarmOffset, bottom:Lerp(top, 0.65) - swingarmOffset, 0.04, silver, Enum.Material.Metal)
		local upper = Instance.new("Attachment")
		upper.Name = "ShockTop"
		upper.Position = top * buildScale
		upper.Parent = root
		local lower = Instance.new("Attachment")
		lower.Name = "ShockBottom"
		lower.Position = swingarm.CFrame:PointToObjectSpace(root.CFrame:PointToWorldSpace(bottom * buildScale))
		lower.Parent = swingarm
		-- Zero force: it only draws a coil that squashes and stretches with the wheel.
		local coil = Instance.new("SpringConstraint")
		coil.Name = "ShockCoil"
		coil.Attachment0 = upper
		coil.Attachment1 = lower
		coil.Stiffness = 0
		coil.Damping = 0
		coil.Visible = true
		coil.Coils = 11
		coil.Radius = 0.13 * buildScale
		coil.Thickness = 0.05 * buildScale
		coil.Color = BrickColor.new("Bright red")
		coil.Parent = root
		makeBeam(model, root, "ShockTopSeat", top, top + (bottom - top).Unit * 0.06, 0.15, black, Enum.Material.Metal)
		makeBeam(model, swingarm, "ShockBottomSeat", bottom - swingarmOffset, bottom - swingarmOffset + (top - bottom).Unit * 0.06, 0.15, black, Enum.Material.Metal)
		makeBeam(model, root, "ShockTopEye", top - Vector3.new(0, 0.0, 0), top + Vector3.new(side * 0.06, 0.05, 0), 0.05, chrome, Enum.Material.Metal)
	end

	local function addWheel(
		name: string,
		parent: BasePart,
		rootOffset: Vector3,
		isRear: boolean
	): BasePart
		local wheel = makePart(
			model,
			name,
			Vector3.new(0.36, 1.55, 1.55) * buildScale,
			root.CFrame * CFrame.new(rootOffset * buildScale),
			rubber,
			Enum.Material.Rubber,
			Enum.PartType.Cylinder
		)
		wheel.Transparency = 1 -- the visible tyre is the ring built below
		-- Frictionless: the script sets the velocity, so tyres must not fight it.
		wheel.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 100, 1)
		makeJoint(if isRear then "RearWheelJoint" else "FrontWheelJoint", parent, wheel)
		local noCollideRoot = Instance.new("NoCollisionConstraint")
		noCollideRoot.Part0 = root
		noCollideRoot.Part1 = wheel
		noCollideRoot.Parent = root
		local noCollideCollider = Instance.new("NoCollisionConstraint")
		noCollideCollider.Part0 = collider
		noCollideCollider.Part1 = wheel
		noCollideCollider.Parent = root

		if not addRing(model, wheel, "Tyre", "Tyre", rubber, Enum.Material.Rubber, 0) then
			for segment = 0, 35 do
				local angle0 = segment * math.pi * 2 / 36
				local angle1 = (segment + 1) * math.pi * 2 / 36
				local from = Vector3.new(0, math.cos(angle0), math.sin(angle0)) * 0.655
				local to = Vector3.new(0, math.cos(angle1), math.sin(angle1)) * 0.655
				local overlap = (to - from).Unit * 0.035
				makeBeam(model, wheel, "Tyre", from - overlap, to + overlap, 0.12, rubber, Enum.Material.Rubber)
			end
			if not TorusMesh.clone("Tyre") then
			for tread = 0, 17 do
					local ang = tread * math.pi * 2 / 18
					makeLocalPart(model, wheel, "TreadBlock", Vector3.new(0.13, 0.05, 0.14), CFrame.new(0, math.cos(ang) * 0.715, math.sin(ang) * 0.715) * CFrame.Angles(ang, 0, 0), rubber, Enum.Material.Rubber, Enum.PartType.Block)
				end
		end
		end
		for _, side in ipairs({ -1, 1 }) do
			makeLocalPart(model, wheel, "AxleNut", Vector3.new(0.06, 0.1, 0.1), CFrame.new(side * 0.21, 0, 0), chrome, Enum.Material.Metal, Enum.PartType.Cylinder)
		end
		makeLocalPart(model, wheel, "BrakeDisc", Vector3.new(0.02, 0.62, 0.62), CFrame.new(0.14, 0, 0), silver, Enum.Material.Metal, Enum.PartType.Cylinder)
		makeLocalPart(model, wheel, "BrakeDrum", Vector3.new(0.26, 0.5, 0.5), CFrame.new(0, 0, 0), black, Enum.Material.Metal, Enum.PartType.Cylinder)
		local wheelCenter = Vector3.new(0, 0, 0)
		local rimRadius = 0.54
		local hubRadius = if isRear then 0.2 else 0.18
		makeLocalPart(
			model,
			wheel,
			if isRear then "RearHub" else "FrontHub",
			Vector3.new(0.4, hubRadius * 2, hubRadius * 2),
			CFrame.new(wheelCenter),
			silver,
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		)
		for _, side in ipairs({-1, 1}) do
			makeLocalPart(
				model,
				wheel,
				"WheelBearing",
				Vector3.new(0.05, 0.24, 0.24),
				CFrame.new(side * 0.21, 0, 0),
				chrome,
				Enum.Material.Metal,
				Enum.PartType.Cylinder
			)
			if not addRing(model, wheel, "Rim", "RimRing", chrome, Enum.Material.Metal, side * 0.105) then
				for segment = 0, 23 do
					local angle0 = segment * math.pi * 2 / 24
					local angle1 = (segment + 1) * math.pi * 2 / 24
					local point0 = Vector3.new(
						side * 0.105,
						math.cos(angle0) * rimRadius,
						math.sin(angle0) * rimRadius
					)
					local point1 = Vector3.new(
						side * 0.105,
						math.cos(angle1) * rimRadius,
						math.sin(angle1) * rimRadius
					)
					makeBeam(model, wheel, "RimSegment", point0, point1, 0.023, chrome, Enum.Material.Metal)
				end
			end
			for spoke = 0, 15 do
				local angle0 = spoke * math.pi * 2 / 16
				local angle1 = angle0 + (if spoke % 2 == 0 then 0.4 else -0.4)
				local startPoint = Vector3.new(
					side * 0.17,
					math.cos(angle0) * hubRadius * 0.8,
					math.sin(angle0) * hubRadius * 0.8
				)
				local endPoint = Vector3.new(
					side * 0.105,
					math.cos(angle1) * rimRadius * 0.96,
					math.sin(angle1) * rimRadius * 0.96
				)
				makeBeam(model, wheel, "WheelSpoke", startPoint, endPoint, 0.012, silver, Enum.Material.Metal)
			end
		end
		return wheel
	end

	addWheel("Wheel", forkLower, Vector3.new(0, -0.225, 1.75), false)
	addWheel("Wheel", swingarm, Vector3.new(0, -0.225, -1.75), true)

	for _, side in ipairs({-1, 1}) do
		local x = side * 0.24
		makeBeam(model, root, "FrameDowntube", Vector3.new(x, 1.55, 0.94), Vector3.new(x, 0.36, 0.5), 0.065, black, Enum.Material.Metal)
		makeBeam(model, root, "EngineCradle", Vector3.new(x, 0.36, 0.5), Vector3.new(x, 0.38, -0.48), 0.055, black, Enum.Material.Metal)
		makeBeam(model, root, "RearFrameRail", Vector3.new(x, 0.46, -0.52), Vector3.new(x, 1.28, -1.02), 0.06, black, Enum.Material.Metal)
		makeBeam(model, root, "SeatRail", Vector3.new(x, 1.28, -1.02), Vector3.new(x, 1.27, -1.62), 0.045, black, Enum.Material.Metal)
		local down = Vector3.new(0, -0.916, 0.401) -- down the fork axis
		local top = Vector3.new(x * 0.82, 0.42, -0.22)
		local lowerOrigin = Vector3.new(0, -0.8, 0.35) -- where the lower fork sits relative to the steering head
		makeBeam(model, steeringHead, "UpperForkTube", top, top + down * 1.3, 0.052, chrome, Enum.Material.Metal)
		local sliderTop = top - lowerOrigin + down * 0.55
		makeBeam(model, forkLower, "LowerForkTube", sliderTop, sliderTop + down * 1.75, 0.078, silver, Enum.Material.Metal)
		makeBeam(model, forkLower, "ForkDustSeal", sliderTop, sliderTop + down * 0.12, 0.092, black, Enum.Material.Rubber)
		makeBeam(model, forkLower, "ForkSliderCap", sliderTop + down * 1.75, sliderTop + down * 1.82, 0.085, black, Enum.Material.Metal)
		-- Rubber gaiter on the stanchion: it rides with the head and stops at the seal.
		makeBeam(model, steeringHead, "ForkGaiter", top + down * 0.12, top + down * 0.58, 0.075, rubber, Enum.Material.Rubber)
		makeBeam(model, swingarm, "Swingarm", Vector3.new(x * 0.8, -0.25, 0.14), Vector3.new(x * 0.8, -0.645, -1.2), 0.07, black, Enum.Material.Metal)
	end
	makeLocalPart(
		model,
		swingarm,
		"ChainGuard",
		Vector3.new(0.1, 0.12, 1.3),
		CFrame.new(0.22, -0.27, -0.55),
		black,
		Enum.Material.Metal,
		Enum.PartType.Block
	)
	makeBeam(model, root, "FrameBackbone", Vector3.new(0, 1.5, 0.8), Vector3.new(0, 0.55, -0.42), 0.08, black, Enum.Material.Metal)
	makeBeam(model, root, "FrameCrossmember", Vector3.new(-0.25, 0.38, -0.4), Vector3.new(0.25, 0.38, -0.4), 0.045, black, Enum.Material.Metal)
	makeBeam(model, steeringHead, "UpperForkBridge", Vector3.new(-0.28, 0.16, -0.13), Vector3.new(0.28, 0.16, -0.13), 0.055, chrome, Enum.Material.Metal)
	makeBeam(model, forkLower, "LowerForkBrace", Vector3.new(-0.26, -0.62, 0.15), Vector3.new(0.26, -0.62, 0.15), 0.045, chrome, Enum.Material.Metal)

	makeLocalPart(
		model,
		root,
		"FuelTank",
		spec.tank,
		CFrame.new(0, 1.47, 0.0) * CFrame.Angles(math.rad(-5), 0, 0),
		paint,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	makeLocalPart(
		model,
		root,
		"FuelCap",
		Vector3.new(0.07, 0.14, 0.14),
		CFrame.new(0, 1.77, -0.08) * CFrame.Angles(0, 0, math.pi / 2),
		chrome,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	for _, side in ipairs({-1, 1}) do
		makeLocalPart(
			model,
			root,
			"TankKneePad",
			Vector3.new(0.035, 0.3, 0.48),
			CFrame.new(side * (spec.tank.X / 2 - 0.05), 1.4, 0.0) * CFrame.Angles(0, 0, math.rad(side * 8)),
			black,
			Enum.Material.Rubber,
			Enum.PartType.Ball
		)
		makeBeam(
			model,
			root,
			"TankPinstripe",
			Vector3.new(side * (spec.tank.X / 2 - 0.055), 1.47, 0.31),
			Vector3.new(side * (spec.tank.X / 2 - 0.055), 1.44, -0.25),
			0.012,
			trim,
			Enum.Material.SmoothPlastic
		)
	end

	makeLocalPart(
		model,
		root,
		"SeatPan",
		Vector3.new(0.62, 0.12, 1.22),
		CFrame.new(0, 1.19, -0.87),
		black,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Block
	)
	makeLocalPart(
		model,
		root,
		"Seat",
		Vector3.new(0.72, 0.24, 1.36),
		CFrame.new(0, 1.32, -0.87) * CFrame.Angles(math.rad(2), 0, 0),
		rubber,
		Enum.Material.Leather,
		Enum.PartType.Ball
	)
	makeBeam(model, root, "SeatTrim", Vector3.new(-0.34, 1.34, -0.95), Vector3.new(0.34, 1.34, -0.95), 0.014, silver, Enum.Material.Metal)

	makeLocalPart(
		model,
		root,
		"EngineCrankcase",
		Vector3.new(0.82, 0.68, 0.8),
		CFrame.new(0, 0.54, 0.0),
		silver,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	for _, side in ipairs({-1, 1}) do
		makeLocalPart(
			model,
			root,
			"EngineSideCover",
			Vector3.new(0.14, 0.46, 0.48),
			CFrame.new(side * 0.37, 0.54, -0.08),
			chrome,
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		)
	end
	if spec.engine == "single" then
		makeBeam(model, root, "CylinderBarrel", Vector3.new(0, 0.65, 0.18), Vector3.new(0, 1.1, 0.42), 0.19, silver, Enum.Material.Metal)
		makeLocalPart(
			model,
			root,
			"EngineHead",
			Vector3.new(0.46, 0.3, 0.42),
			CFrame.new(0, 1.08, 0.42),
			silver,
			Enum.Material.Metal,
			Enum.PartType.Block
		)
		makeLocalPart(
			model,
			root,
			"SparkPlug",
			Vector3.new(0.17, 0.08, 0.08),
			CFrame.new(0, 1.27, 0.42) * CFrame.Angles(0, 0, math.pi / 2),
			cream,
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		)
		makeLocalPart(
			model,
			root,
			"Carburetor",
			Vector3.new(0.24, 0.25, 0.24),
			CFrame.new(0, 0.72, -0.37),
			silver,
			Enum.Material.Metal,
			Enum.PartType.Ball
		)
		makeLocalPart(
			model,
			root,
			"CarburetorBowl",
			Vector3.new(0.12, 0.15, 0.15),
			CFrame.new(0, 0.56, -0.38) * CFrame.Angles(0, 0, math.pi / 2),
			chrome,
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		)
	else
		-- Twins stand side by side; boxers stick out sideways into the wind.
		local boxer = spec.engine == "boxer"
		for _, side in ipairs({-1, 1}) do
			local base = if boxer then Vector3.new(side * 0.3, 0.56, 0.05) else Vector3.new(side * 0.17, 0.65, 0.18)
			local tip = if boxer then Vector3.new(side * 0.72, 0.6, 0.05) else Vector3.new(side * 0.19, 1.1, 0.42)
			makeBeam(model, root, "CylinderBarrel", base, tip, 0.14, silver, Enum.Material.Metal)
			for fin = 1, 4 do
				local centre = base:Lerp(tip, fin / 4.5)
				local axis = (tip - base).Unit
				makeBeam(model, root, "CylinderCoolingFin", centre - axis * 0.015, centre + axis * 0.015, 0.19, silver, Enum.Material.Metal)
			end
			makeBeam(model, root, "EngineHead", tip, tip + (tip - base).Unit * 0.13, 0.17, chrome, Enum.Material.Metal)
		end
	end

	local exhaustSides = if spec.exhausts == 2 then { -1, 1 } else { 1 }
	for _, side in ipairs(exhaustSides) do
		makeBeam(model, root, "ExhaustHeader", Vector3.new(side * 0.12, 0.76, 0.34), Vector3.new(side * 0.37, 0.56, 0.18), 0.055, chrome, Enum.Material.Metal)
		makeBeam(model, root, "ExhaustFrontPipe", Vector3.new(side * 0.37, 0.56, 0.18), Vector3.new(side * 0.43, 0.48, -0.32), 0.065, chrome, Enum.Material.Metal)
		makeBeam(model, root, "ExhaustMuffler", Vector3.new(side * 0.43, 0.49, -0.34), Vector3.new(side * 0.43, 0.49, -1.82), 0.11, silver, Enum.Material.Metal)
		makeBeam(model, root, "ExhaustEnd", Vector3.new(side * 0.43, 0.49, -1.82), Vector3.new(side * 0.43, 0.49, -1.94), 0.075, black, Enum.Material.Metal)
		makeBeam(model, root, "ExhaustMount", Vector3.new(side * 0.35, 0.7, -0.62), Vector3.new(side * 0.45, 0.62, -0.72), 0.025, black, Enum.Material.Metal)
	end

	if spec.pedals then
		makeBeam(model, root, "PedalAxle", Vector3.new(-0.5, 0.34, -0.18), Vector3.new(0.5, 0.34, -0.18), 0.035, chrome, Enum.Material.Metal)
		for _, side in ipairs({-1, 1}) do
			local crankEnd = Vector3.new(side * 0.5, 0.34 - side * 0.24, -0.18 + side * 0.16)
			makeBeam(model, root, "PedalCrank", Vector3.new(side * 0.5, 0.34, -0.18), crankEnd, 0.03, chrome, Enum.Material.Metal)
			makeBeam(model, root, "Pedal", crankEnd, crankEnd + Vector3.new(side * 0.22, 0, 0), 0.05, rubber, Enum.Material.Rubber)
		end
	end

	for _, side in ipairs({-1, 1}) do
		makeLocalPart(
			model,
			root,
			"SideCover",
			Vector3.new(0.08, 0.46, 0.65),
			CFrame.new(side * 0.29, 1.03, -0.48) * CFrame.Angles(0, math.rad(side * 4), math.rad(side * 8)),
			trim,
			Enum.Material.SmoothPlastic,
			Enum.PartType.Ball
		)
		makeLocalPart(
			model,
			root,
			"Footpeg",
			Vector3.new(0.36, 0.1, 0.12),
			CFrame.new(side * 0.47, 0.36, -0.4),
			rubber,
			Enum.Material.Rubber,
			Enum.PartType.Cylinder
		)
	end

	local function addFender(parent: BasePart, parentCenter: Vector3, color: Color3, name: string)
		local segments = 24
		local firstAngle = math.rad(-110)
		local lastAngle = math.rad(110)
		local radius = 0.84
		for segment = 0, segments - 1 do
			local angle0 = firstAngle + (lastAngle - firstAngle) * segment / segments
			local angle1 = firstAngle + (lastAngle - firstAngle) * (segment + 1) / segments
			local point0 = parentCenter + Vector3.new(0, math.cos(angle0) * radius, math.sin(angle0) * radius)
			local point1 = parentCenter + Vector3.new(0, math.cos(angle1) * radius, math.sin(angle1) * radius)
			local middle = (point0 + point1) * 0.5
			local radial = Vector3.new(0, math.cos((angle0 + angle1) * 0.5), math.sin((angle0 + angle1) * 0.5))
			local xAxis = Vector3.xAxis
			local zAxis = xAxis:Cross(radial).Unit
			makeLocalPart(
				model,
				parent,
				name,
				Vector3.new(0.36, 0.055, (point1 - point0).Magnitude + 0.035),
				CFrame.fromMatrix(middle, xAxis, radial, zAxis),
				color,
				Enum.Material.SmoothPlastic,
				Enum.PartType.Block
			)
		end
	end

	local fenderColor = if spec.chromeFenders then chrome else paint
	addFender(forkLower, Vector3.new(0, -0.975, 0.3), fenderColor, "FrontMudguard")
	addFender(root, Vector3.new(0, -0.225, -1.75), fenderColor, "RearMudguard")

	for _, side in ipairs({-1, 1}) do
		makeBeam(model, steeringHead, "Handlebar", Vector3.new(0, 0.38, -0.08), Vector3.new(side * 0.68, 0.38, -0.08), 0.035, chrome, Enum.Material.Metal)
		makeBeam(model, steeringHead, "HandlebarGrip", Vector3.new(side * 0.65, 0.38, -0.08), Vector3.new(side * 0.89, 0.4, -0.12), 0.065, rubber, Enum.Material.Rubber)
		makeBeam(model, steeringHead, "MirrorStem", Vector3.new(side * 0.55, 0.4, -0.08), Vector3.new(side * 0.69, 0.72, -0.02), 		0.028, chrome, Enum.Material.Metal)
		makeLocalPart(
			model,
			steeringHead,
			"Mirror",
			Vector3.new(0.24, 0.16, 0.065),
			CFrame.new(side * 0.72, 0.76, -0.02) * CFrame.Angles(0, 0, math.rad(side * 12)),
			chrome,
			Enum.Material.Metal,
			Enum.PartType.Ball
		)
		makeLocalPart(
			model,
			steeringHead,
			"FrontIndicator",
			Vector3.new(0.13, 0.12, 0.12),
			CFrame.new(side * 0.43, 0.04, 0.2),
			amber,
			Enum.Material.Glass,
			Enum.PartType.Ball
		)
		makeLocalPart(
			model,
			root,
			"RearIndicator",
			Vector3.new(0.13, 0.12, 0.12),
			CFrame.new(side * 0.37, 1.13, -1.96),
			amber,
			Enum.Material.Glass,
			Enum.PartType.Ball
		)
	end
	makeLocalPart(
		model,
		steeringHead,
		"HeadlightHousing",
		Vector3.new(0.54, 0.48, 0.34),
		CFrame.new(0, 0.25, 0.18),
		black,
		Enum.Material.Metal,
		if spec.squareLamp then Enum.PartType.Block else Enum.PartType.Ball
	)
	local headlightLens = makeLocalPart(
		model,
		steeringHead,
		"HeadlightLens",
		Vector3.new(0.07, if spec.squareLamp then 0.32 else 0.37, if spec.squareLamp then 0.44 else 0.37),
		CFrame.new(0, 0.25, 0.34) * CFrame.Angles(0, -math.pi / 2, 0),
		cream,
		Enum.Material.Glass,
		if spec.squareLamp then Enum.PartType.Block else Enum.PartType.Cylinder
	)
	local headlight = Instance.new("SpotLight")
	headlight.Name = "Headlight"
	headlight.Face = Enum.NormalId.Right
	headlight.Range = 55
	headlight.Angle = 85
	headlight.Brightness = 2
	headlight.Enabled = false
	headlight.Parent = headlightLens
	local tailLightLens = makeLocalPart(
		model,
		root,
		"TailLightLens",
		Vector3.new(0.28, 0.2, 0.15),
		CFrame.new(0, 1.3, -2.03),
		Color3.fromRGB(151, 38, 32),
		Enum.Material.Glass,
		Enum.PartType.Ball
	)
	local brakeLight = Instance.new("PointLight")
	brakeLight.Name = "BrakeLight"
	brakeLight.Range = 6
	brakeLight.Brightness = 0.65
	brakeLight.Enabled = false
	brakeLight.Parent = tailLightLens

	-- Extra body detail: teardrop tank ends, seat nose and tail, headlight bucket, levers, filters, bolts.
	makeLocalPart(model, root, "TankNose", spec.tank * Vector3.new(0.7, 0.75, 0.5), CFrame.new(0, 1.45, 0.3), paint, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	makeLocalPart(model, root, "TankTail", spec.tank * Vector3.new(0.75, 0.7, 0.45), CFrame.new(0, 1.45, -0.28), paint, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	makeLocalPart(model, root, "SeatNose", Vector3.new(0.34, 0.18, 0.4), CFrame.new(0, 1.3, -0.35), rubber, Enum.Material.Leather, Enum.PartType.Ball)
	makeLocalPart(model, root, "SeatTail", Vector3.new(0.6, 0.2, 0.34), CFrame.new(0, 1.33, -1.5), rubber, Enum.Material.Leather, Enum.PartType.Ball)
	makeLocalPart(model, steeringHead, "HeadlightBucket", Vector3.new(0.46, 0.4, 0.34), CFrame.new(0, 0.1, 0.42), black, Enum.Material.Metal, Enum.PartType.Ball)
	makeLocalPart(model, root, "AirFilterBox", Vector3.new(0.3, 0.3, 0.42), CFrame.new(0.28, 0.82, -0.5), black, Enum.Material.Metal, Enum.PartType.Block)
	makeLocalPart(model, root, "OilFiller", Vector3.new(0.1, 0.07, 0.07), CFrame.new(0.4, 0.62, 0.1) * CFrame.Angles(0, 0, math.pi / 2), chrome, Enum.Material.Metal, Enum.PartType.Cylinder)
	for _, side in ipairs({ -1, 1 }) do
		makeBeam(model, steeringHead, "BrakeLever", Vector3.new(side * 0.6, 0.4, 0), Vector3.new(side * 0.8, 0.4, 0.2), 0.016, chrome, Enum.Material.Metal)
		makeBeam(model, steeringHead, "ControlCable", Vector3.new(side * 0.7, 0.4, 0.08), Vector3.new(side * 0.1, 0.05, 0.1), 0.01, black, Enum.Material.Rubber)
		makeBeam(model, root, "FrameSideTube", Vector3.new(side * 0.22, 0.5, 0.35), Vector3.new(side * 0.22, 1.3, -0.9), 0.04, black, Enum.Material.Metal)
		for bolt = 0, 5 do
			local ang = bolt * math.pi / 3
			makeLocalPart(model, root, "CoverBolt", Vector3.new(0.03, 0.04, 0.04), CFrame.new(side * 0.46, 0.54 + math.cos(ang) * 0.17, -0.08 + math.sin(ang) * 0.17) * CFrame.Angles(0, 0, math.pi / 2), chrome, Enum.Material.Metal, Enum.PartType.Cylinder)
		end
	end
	for fin = 0, 3 do
		makeLocalPart(model, root, "EngineFinRing", Vector3.new(0.3, 0.025, 0.3), CFrame.new(0, 0.78 + fin * 0.09, 0.24 + fin * 0.04) * CFrame.Angles(math.rad(25), 0, 0), silver, Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	makeLocalPart(model, root, "KickstandFolded", Vector3.new(0.05, 0.05, 0.4), CFrame.new(-0.3, 0.3, -0.35) * CFrame.Angles(math.rad(-8), 0, 0), black, Enum.Material.Metal, Enum.PartType.Block)
	local standDownPart = makeLocalPart(model, root, "KickstandDown", Vector3.new(0.05, 0.05, 0.62), CFrame.new(-0.36, 0.2, -0.3) * CFrame.Angles(0, 0, math.rad(55)), black, Enum.Material.Metal, Enum.PartType.Block)
	standDownPart.Transparency = 1
	local standFoot = makeLocalPart(model, root, "KickstandFoot", Vector3.new(0.16, 0.04, 0.12), CFrame.new(-0.5, 0.02, -0.3), black, Enum.Material.Metal, Enum.PartType.Block)
	standFoot.Transparency = 1
	for _, side in ipairs({ -1, 1 }) do
		makeLocalPart(model, root, "Footpeg", Vector3.new(0.3, 0.05, 0.05), CFrame.new(side * 0.42, 0.42, -0.2), chrome, Enum.Material.Metal, Enum.PartType.Block)
		makeLocalPart(model, root, "TurnSignal", Vector3.new(0.1, 0.1, 0.1), CFrame.new(side * 0.3, 1.22, -2.0), Color3.fromRGB(230, 150, 40), Enum.Material.Glass, Enum.PartType.Ball)
		makeLocalPart(model, root, "EngineSideCover", Vector3.new(0.05, 0.34, 0.4), CFrame.new(side * 0.27, 0.62, -0.18), silver, Enum.Material.Metal, Enum.PartType.Block)
	end
	makeLocalPart(model, root, "RearMudflap", Vector3.new(0.26, 0.24, 0.03), CFrame.new(0, 0.62, -2.1), rubber, Enum.Material.Rubber, Enum.PartType.Block)
	makeLocalPart(
		model,
		root,
		"RegistrationPlate",
		Vector3.new(0.4, 0.26, 0.045),
		CFrame.new(0, 1.02, -2.02) * CFrame.Angles(math.rad(-8), 0, 0),
		cream,
		Enum.Material.Metal,
		Enum.PartType.Block
	)
	makeBeam(model, root, "LuggageRackRail", Vector3.new(-0.22, 0.94, -1.35), Vector3.new(-0.22, 0.94, -1.96), 0.025, chrome, Enum.Material.Metal)
	makeBeam(model, root, "LuggageRackRail", Vector3.new(0.22, 0.94, -1.35), Vector3.new(0.22, 0.94, -1.96), 0.025, chrome, Enum.Material.Metal)
	makeBeam(model, root, "LuggageRackCrossbar", Vector3.new(-0.22, 0.94, -1.38), Vector3.new(0.22, 0.94, -1.38), 0.025, chrome, Enum.Material.Metal)
	makeBeam(model, root, "LuggageRackCrossbar", Vector3.new(-0.22, 0.94, -1.62), Vector3.new(0.22, 0.94, -1.62), 0.025, chrome, Enum.Material.Metal)
	makeBeam(model, root, "LuggageRackCrossbar", Vector3.new(-0.22, 0.94, -1.86), Vector3.new(0.22, 0.94, -1.86), 0.025, chrome, Enum.Material.Metal)

	if spec.sidecar then
		-- On the rider's right, which is -X because the bike faces +Z.
		local sideWheel = addWheel("Wheel", root, Vector3.new(-2.35, -0.225, -1.25), false)
		sideWheel:SetAttribute("Sidecar", true)
		local joint = root:FindFirstChild("FrontWheelJoint") :: Motor6D
		joint.Name = "SidecarWheelJoint"
		local function tubPart(name: string, size: Vector3, offset: Vector3, color: Color3, shape: Enum.PartType?)
			return makeLocalPart(model, root, name, size, CFrame.new(offset), color, Enum.Material.SmoothPlastic, shape)
		end
		tubPart("SidecarFloor", Vector3.new(1.15, 0.12, 2.1), Vector3.new(-1.45, 0.42, -0.45), trim)
		for _, x in ipairs({ -2.0, -0.9 }) do
			tubPart("SidecarWall", Vector3.new(0.1, 0.62, 2.1), Vector3.new(x, 0.76, -0.45), paint)
		end
		tubPart("SidecarBack", Vector3.new(1.2, 0.8, 0.12), Vector3.new(-1.45, 0.85, -1.5), paint)
		tubPart("SidecarNose", Vector3.new(1.2, 0.8, 1.1), Vector3.new(-1.45, 0.68, 0.65), paint, Enum.PartType.Ball)
		tubPart("SidecarSeat", Vector3.new(0.9, 0.18, 0.7), Vector3.new(-1.45, 0.66, -1.05), black)
		tubPart("SidecarFender", Vector3.new(0.42, 0.08, 1.2), Vector3.new(-2.35, 0.72, -1.25), paint)
		for _, z in ipairs({ 0.4, -1.25 }) do
			makeBeam(model, root, "SidecarStrut", Vector3.new(-0.25, 0.38, z), Vector3.new(-2.2, -0.2, z), 0.06, black, Enum.Material.Metal)
		end
		local tubCollider = tubPart("SidecarCollider", Vector3.new(1.3, 0.75, 2.8), Vector3.new(-1.5, 0.75, -0.1), black)
		tubCollider.Transparency = 1
		tubCollider.CanCollide = true
	end

	-- Finishing details shared by every model
	for _, side in ipairs({ -1, 1 }) do
		makeBeam(model, steeringHead, "ForkCover", Vector3.new(side * 0.197, 0.34, -0.2), Vector3.new(side * 0.197, -0.1, -0.07), 0.095, paint, Enum.Material.SmoothPlastic)
		makeLocalPart(model, root, "TankBadge", Vector3.new(0.05, 0.14, 0.34), CFrame.new(side * (spec.tank.X / 2 - 0.015), 1.54, 0.12), chrome, Enum.Material.Metal, Enum.PartType.Ball)
		makeBeam(model, root, "GrabRail", Vector3.new(side * 0.34, 1.36, -1.35), Vector3.new(side * 0.27, 1.46, -1.78), 0.03, chrome, Enum.Material.Metal)
	end
	makeBeam(model, root, "GrabRailBack", Vector3.new(-0.27, 1.46, -1.78), Vector3.new(0.27, 1.46, -1.78), 0.03, chrome, Enum.Material.Metal)
	makeBeam(model, root, "TankStripe", Vector3.new(0, 1.47 + spec.tank.Y / 2 - 0.015, 0.45), Vector3.new(0, 1.47 + spec.tank.Y / 2 - 0.015, -0.4), 0.03, trim, Enum.Material.SmoothPlastic)
	makeBeam(model, swingarm, "Chain", Vector3.new(0.26, 0.44, -0.3) - swingarmOffset, Vector3.new(0.26, -0.08, -1.75) - swingarmOffset, 0.028, black, Enum.Material.Metal)
	makeBeam(model, swingarm, "Chain", Vector3.new(0.26, 0.2, -0.3) - swingarmOffset, Vector3.new(0.26, -0.37, -1.75) - swingarmOffset, 0.028, black, Enum.Material.Metal)
	makeLocalPart(model, steeringHead, "HeadlightRim", Vector3.new(0.05, 0.43, 0.43), CFrame.new(0, 0.25, 0.31) * CFrame.Angles(0, -math.pi / 2, 0), chrome, Enum.Material.Metal, if spec.squareLamp then Enum.PartType.Block else Enum.PartType.Cylinder)
	makeLocalPart(model, steeringHead, "Speedometer", Vector3.new(0.08, 0.2, 0.2), CFrame.new(0, 0.52, 0.08) * CFrame.Angles(0, 0, math.pi / 2), black, Enum.Material.Metal, Enum.PartType.Cylinder)

	local seat = Instance.new("VehicleSeat")
	seat.Name = "RiderSeat"
	seat.HeadsUpDisplay = false -- Roblox draws its own speed bar otherwise
	seat.Size = Vector3.new(0.8, 0.3, 0.8)
	local seatHeight = 1.9 + (spec.scale - 1.4) * 1.32
	seat.CFrame = spawnCFrame * CFrame.new(0, seatHeight, -1.15 * spec.scale / 1.4) * CFrame.Angles(0, math.pi, 0)
	seat.Transparency = 1
	seat.CanCollide = false
	seat.CanTouch = false
	seat.Massless = true
	seat.MaxSpeed = 0
	seat.Torque = 0
	seat.Parent = model
	weldTo(root, seat)

	local kit: VehicleDetails.Kit = {
		root = root,
		steering = steeringHead,
		forkLower = forkLower,
		swingarm = swingarm,
		beam = function(parent, name, from, to, radius, color, material)
			buildScale = spec.scale
			return makeBeam(model, parent, name, from, to, radius, color, material)
		end,
		part = function(parent, name, size, offset, color, material, shape)
			buildScale = spec.scale
			return makeLocalPart(model, parent, name, size, offset, color, material, shape)
		end,
	}
	VehicleDetails.add(kit, spec, model, seat)
	-- Fitted-part models are decoration: if they fail the bike must still be built.
	local tunedOk, tunedFailure = pcall(TunedParts.attach, kit, model)
	if not tunedOk then
		warn("[DeltaRuntime] Tuned parts failed for " .. spec.name .. ": " .. tostring(tunedFailure))
	end
	kits[model] = kit

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "MountVehicle"
	prompt.ActionText = "Mount"
	prompt.ObjectText = spec.name
	-- Its own key, always shown: the parts shop, workbench, market and fuel pump all use E, and Roblox shows only the
	-- nearest prompt per key, so a bike parked beside one of them could not be mounted with E.
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	prompt.HoldDuration = 0.2
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = root

	local alignAttachment = Instance.new("Attachment")
	alignAttachment.Name = "BalanceAttachment"
	alignAttachment.Parent = root
	local balance = Instance.new("AlignOrientation")
	balance.Name = "UprightBalance"
	balance.Attachment0 = alignAttachment
	balance.Mode = Enum.OrientationAlignmentMode.OneAttachment
	balance.RigidityEnabled = true
	balance.CFrame = spawnCFrame.Rotation
	balance.Parent = root

	model:PivotTo(spawnCFrame)
	model.Parent = Workspace
	root:SetNetworkOwner(nil)

	prompt.Triggered:Connect(function(player)
		local character = player.Character
		if seat.Occupant or not character then return end
		-- (This ran in createVehicle, where the bike is called "model": `vehicle` is nil here, so every Mount
		-- press errored before it could seat anyone.)
		local ownerId = model:GetAttribute("OwnerUserId")
		if ownerId ~= nil and ownerId ~= player.UserId then return end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then return end
		-- A rider who just got off, or was thrown off, can still be in a stale seat or lying on the ground.
		-- Clear that first, or Sit silently does nothing and the bike cannot be mounted again.
		if humanoid.SeatPart then
			humanoid.Sit = false
		end
		local state = humanoid:GetState()
		if state == Enum.HumanoidStateType.FallingDown or state == Enum.HumanoidStateType.Ragdoll
			or state == Enum.HumanoidStateType.PlatformStanding or state == Enum.HumanoidStateType.Physics then
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
		seat:Sit(humanoid)
		-- If that did not take, put the rider on the seat and try once more.
		task.delay(0.3, function()
			if seat.Parent and not seat.Occupant and humanoid.Parent and humanoid.Health > 0 and not humanoid.SeatPart then
				character:PivotTo(seat.CFrame * CFrame.new(0, 2, 0))
				seat:Sit(humanoid)
			end
		end)
	end)
	-- Keep the prompt in step with the seat, so a missed change can never leave the bike without its Mount prompt.
	task.spawn(function()
		while model.Parent do
			prompt.Enabled = seat.Occupant == nil
			task.wait(0.5)
		end
	end)
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local occupant = seat.Occupant
		prompt.Enabled = occupant == nil
		-- The server drives the bike, so it must also simulate it.
		if root:CanSetNetworkOwnership() then
			root:SetNetworkOwner(nil)
		end
		if not occupant then
			model:SetAttribute("EngineRunning", false)
			model:SetAttribute("EngineRPM", 0)
			model:SetAttribute("Gear", 0)
		end
	end)

	return model
end

local function driveVehicle(spec: VehicleRoster.VehicleSpec, vehicle: Model, controlRemote: RemoteEvent)
	local connections: { RBXScriptConnection } = {}
	local wheelRadiusStuds = wheelRadiusUnits * spec.scale
	local wheelBaseStuds = wheelBaseUnits * spec.scale
	local seat = vehicle:FindFirstChild("RiderSeat") :: VehicleSeat
	local root = vehicle.PrimaryPart :: BasePart
	local balance = root:FindFirstChild("UprightBalance") :: AlignOrientation
	local steeringJoint = root:FindFirstChild("SteeringJoint") :: Motor6D
	local frontWheelJoint = vehicle:FindFirstChild("FrontWheelJoint", true) :: Motor6D
	local rearWheelJoint = vehicle:FindFirstChild("RearWheelJoint", true) :: Motor6D
	local steeringBase = steeringJoint.C0
	local frontWheelBase = frontWheelJoint.C0
	local rearWheelBase = rearWheelJoint.C0
	local steerPosition = 0
	-- Most mopeds have a centrifugal clutch and no lever: they never stall at a stop and shift without one.
	-- The Ring R-13 and R-22 are the exception: like the real Riga mopeds they have a multi-plate clutch and a lever.
	local isMoped = spec.category == "Mopeds"
	local centrifugal = isMoped and not spec.manualClutch
	-- Upgrade levels must be declared before anything below reads them.
	local tuning: { [string]: number } = {}
	local function readTuning()
		local encoded = vehicle:GetAttribute("Tuning")
		tuning = if type(encoded) == "string" then HttpService:JSONDecode(encoded) else {}
	end
	readTuning()
	-- Short messages for the dashboard ("Stalled!", air-time bonus and so on).
	local noticeCount = 0
	local function notify(text: string)
		noticeCount += 1
		vehicle:SetAttribute("Notice", text)
		vehicle:SetAttribute("NoticeId", noticeCount)
	end
	local lastRunning = false
	-- Engine health, 0 to 100. Engine braking, over-revving and overheating wear it down; the
	-- garage rebuilds it for rubles. It is saved per vehicle through Progression.
	local health = 100
	local saveTimer = 0
	local lastHealthNotice = 100
	local crankingUntil = 0 -- the starter motor is turning the engine over until this time
	local lastTemperature = 20
	local luggingAt = 0
	local function ownerPlayer(): Player?
		local id = vehicle:GetAttribute("OwnerUserId")
		return if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
	end
	do
		local rider = ownerPlayer()
		health = if rider then Progression.condition(rider, spec.id) else 100
		lastHealthNotice = health
		vehicle:SetAttribute("EngineHealth", math.floor(health))
	end
	;(connections :: any)[#connections + 1] = vehicle:GetAttributeChangedSignal("EngineHealth"):Connect(function()
		local value = vehicle:GetAttribute("EngineHealth")
		-- A repair writes a higher value from outside; wear only ever writes the rounded local value.
		if type(value) == "number" and value > math.floor(health) then
			health = value
			lastHealthNotice = value
		end
	end)
	-- Tank, spark plug and clutch plates. Small mopeds carry about 4 litres, a sidecar outfit 19.
	local capacity = if spec.sidecar then 19 elseif isMoped then 4 else 13
	local fuel, plug, clutchWear = capacity, 0, 0
	-- 6 V battery (starter, lights), chain slack and rear tyre pressure.
	-- Mopeds had no battery: a flywheel magneto ran the lights, so they only shine while the engine runs.
	local hasBattery = not isMoped
	local battery, chainSlack, tyre = if hasBattery then 80 else 0, 0, 100
	local chainWarned, punctureWarned, batteryWarned = false, false, false
	do
		local rider = ownerPlayer()
		local saved = if rider and fuelBank[rider.UserId] then fuelBank[rider.UserId][spec.id] else nil
		if saved then
			fuel, plug, clutchWear = math.min(saved.fuel, capacity), saved.plug, saved.clutch
			battery, chainSlack, tyre = saved.battery, saved.chain, saved.tyre
		end
	end
	local plugWarned, clutchWarned, fuelWarned = false, 0, false
	vehicle:SetAttribute("FuelCapacity", capacity)
	vehicle:SetAttribute("Fuel", math.floor(fuel * 10) / 10)
	vehicle:SetAttribute("PlugFouling", math.floor(plug))
	vehicle:SetAttribute("ClutchWear", math.floor(clutchWear))
	vehicle:SetAttribute("HasBattery", hasBattery)
	vehicle:SetAttribute("Battery", math.floor(battery))
	vehicle:SetAttribute("ChainSlack", math.floor(chainSlack))
	vehicle:SetAttribute("TyrePressure", math.floor(tyre))
	table.insert(connections, vehicle:GetAttributeChangedSignal("ChainSlack"):Connect(function()
		local value = vehicle:GetAttribute("ChainSlack")
		if type(value) == "number" and value < math.floor(chainSlack) then
			chainSlack = value
		end
	end))
	table.insert(connections, vehicle:GetAttributeChangedSignal("TyrePressure"):Connect(function()
		local value = vehicle:GetAttribute("TyrePressure")
		if type(value) == "number" and value > math.ceil(tyre) then
			tyre = value
		end
	end))
	-- A pump or the workshop writes a better value from outside; the loop below only ever writes rounded wear.
	table.insert(connections, vehicle:GetAttributeChangedSignal("Fuel"):Connect(function()
		local value = vehicle:GetAttribute("Fuel")
		if type(value) == "number" and value > fuel + 0.05 then
			fuel = math.min(value, capacity)
		end
	end))
	table.insert(connections, vehicle:GetAttributeChangedSignal("PlugFouling"):Connect(function()
		local value = vehicle:GetAttribute("PlugFouling")
		if type(value) == "number" and value < math.floor(plug) then
			plug = value
		end
	end))
	table.insert(connections, vehicle:GetAttributeChangedSignal("ClutchWear"):Connect(function()
		local value = vehicle:GetAttribute("ClutchWear")
		if type(value) == "number" and value < math.floor(clutchWear) then
			clutchWear = value
		end
	end))
	local spawnedAt = os.clock()
	local airTime = 0
	vehicle:SetAttribute("Stalled", false)
	local factorySetup = Suspension.setups[spec.category]
	local function buildSetup(): Suspension.Setup
		local level = tuning.suspension or 0
		local built = table.clone(factorySetup)
		built.damping += Upgrades.effect.suspensionDamping * level
		built.bumpTravel *= 1 + Upgrades.effect.suspensionTravel * level
		built.droopTravel *= 1 + Upgrades.effect.suspensionTravel * level
		return built
	end
	local setup = buildSetup()
	local frontSuspension = vehicle:FindFirstChild("FrontSuspensionJoint", true) :: Motor6D
	local rearSuspension = root:FindFirstChild("RearSuspensionJoint") :: Motor6D
	local frontSuspensionBase = frontSuspension.C0
	local rearSuspensionBase = rearSuspension.C0
	local dive, diveVelocity = 0, 0
	local frontTravel, frontTravelVelocity = 0, 0
	local rearTravel, rearTravelVelocity = 0, 0
	local sideTravel, sideTravelVelocity = 0, 0
	local lastSpeed = 0
	local yawRateNow = 0
	local wheelie, wheelieVelocity = 0, 0
	local wheelieTime = 0
	local wheelieGraceUntil = 0 -- while the nose is up (and a moment after) a scrape or landing is not a crash
	-- Strong, light bikes lift easily; a 50cc moped can only pop its front wheel a little.
	local wheelieEase = math.clamp((spec.powerHp / spec.massKg) / 0.15, 0.3, 1.25)
	local wheelAngle = 0
	local roll = 0
	local rollVelocity = 0
	local rollStage = 0 -- first of the two lean filters
	local automatic = false
	local lastShiftAt = 0
	local headlight = vehicle:FindFirstChild("Headlight", true) :: SpotLight
	-- Dust, mud or spray thrown up by the rear wheel.
	local dustAnchor = Instance.new("Attachment")
	dustAnchor.Name = "DustAnchor"
	dustAnchor.Parent = root
	local dust = Instance.new("ParticleEmitter")
	dust.Name = "WheelSpray"
	dust.Rate = 0
	dust.Lifetime = NumberRange.new(0.6, 1.1)
	dust.Speed = NumberRange.new(4, 9)
	dust.SpreadAngle = Vector2.new(25, 25)
	dust.EmissionDirection = Enum.NormalId.Back
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 2.4) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	dust.Acceleration = Vector3.new(0, 2, 0)
	dust.Parent = dustAnchor
	local brakeLight = vehicle:FindFirstChild("BrakeLight", true) :: PointLight
	local function buildDrivetrain()
		return Drivetrain.new({
			powerHp = spec.powerHp, massKg = spec.massKg, strokes = if spec.engine == "boxer" then 4 else 2,
			wheelRadiusM = wheelRadiusStuds * metersPerStud, topSpeeds = spec.topSpeeds, pedals = spec.pedals,
			centrifugal = centrifugal,
		}, tuning)
	end
	local drivetrain = buildDrivetrain()
	local throttleOpen = 0
	local shiftUntil = 0
	vehicle:SetAttribute("Redline", drivetrain.redline)
	;(connections :: any)[#connections + 1] = vehicle:GetAttributeChangedSignal("Tuning"):Connect(function()
		local wasRunning = drivetrain.isRunning()
		readTuning()
		drivetrain = buildDrivetrain()
		setup = buildSetup()
		if wasRunning then
			drivetrain.start()
		end
		vehicle:SetAttribute("Redline", drivetrain.redline)
	end)
	local input = { throttle = 0, steer = 0, clutch = false, wheelie = false }
	local gear = 0
	local lastCommand: { [Player]: number } = {}
	local lastSwitch: { [Player]: number } = {}
	local lastInputAt = 0
	-- Crash and stop detection: what the script pushed last frame against what physics gave back.
	local commandedSpeed = 0
	local standDown = false
	local lastStandAt = 0
	local commandedForward = Vector3.zAxis
	local lastCrashAt = 0
	local stallReason: string? = nil
	-- Soviet fuel taps have a reserve position: the main outlet sits above the bottom of the tank, so when the
	-- tank is nearly dry the engine starves until the lever is turned to reserve.
	local reserveLitres = math.max(0.6, capacity * 0.12)
	local starveLeft, starveWarned = 5, false
	local fuelLeft = 8 -- seconds the engine runs on what is in the carburettor once the tap is shut
	local richTime = 0
	local richWarned = false
	local rolledAbove = false -- the bike has been moving, so slowing to a halt in gear is a stop, not a launch
	local standstillTime = 0 -- how long it has sat still, in gear, with the clutch out and no throttle
	local _, targetYaw, _ = root.CFrame:ToOrientation()
	local pitch = 0
	local sidecarJoint = vehicle:FindFirstChild("SidecarWheelJoint", true) :: Motor6D?
	local sidecarBase = if sidecarJoint then sidecarJoint.C0 else CFrame.identity
	local groundParams = RaycastParams.new()
	groundParams.FilterType = Enum.RaycastFilterType.Exclude
	groundParams.RespectCanCollide = true

	connections[#connections + 1] = Players.PlayerRemoving:Connect(function(player)
		lastCommand[player] = nil
		lastSwitch[player] = nil
	end)

	-- Every bike starts on the kickstarter (F, or clicking the lever). There is no electric starter.
	local function beginStart(kick: boolean)
		if drivetrain.isRunning() then
			if kick then
				notify("The engine is already running.")
			end
		elseif vehicle:GetAttribute("Ignition") ~= true then
			notify("Ignition is off. Turn the key first (I).")
		elseif health <= 0 then
			notify("Engine wrecked. Rebuild it in the garage (M).")
		elseif drivetrain.isSeized() then
			notify("Engine seized from overheating. Let it cool down first.")
		elseif fuel <= 0 then
			notify("The tank is empty. Refuel at the petrol station or a farm fuel depot.")
		elseif plug >= 85 then
			notify("The spark plug is wet and fouled. Clean it (P) before starting.")
		elseif gear ~= 0 and not centrifugal and not automatic and not input.clutch then
			notify("In gear: hold the clutch (Shift) or select neutral to start.")
		elseif os.clock() < crankingUntil then
			return
		elseif not seat.Occupant then
			notify("Sit on the bike to start it.")
		else
			-- The engine turns over for a moment first; a cold engine takes longer, and a kick is slower than the starter.
			local cold = math.clamp((90 - lastTemperature) / 70, 0, 1)
			crankingUntil = os.clock() + (if kick then 0.4 + 1.1 * cold else 0.5 + 0.9 * cold)
			vehicle:SetAttribute("Cranking", true)
			if kick then
				vehicle:SetAttribute("KickCount", ((vehicle:GetAttribute("KickCount") :: number?) or 0) + 1)
			end
		end
	end

	-- One place for the switches, used by the keys and by clicking the parts on the bike.
	local function flip(player: Player, action: string)
		-- Switches are debounced so a held or spammed key cannot flood the notices.
		local now = os.clock()
		if now - (lastSwitch[player] or 0) < 0.2 then
			return
		end
		lastSwitch[player] = now
		if action == "ignition" then
			local on = vehicle:GetAttribute("Ignition") ~= true
			vehicle:SetAttribute("Ignition", on)
			notify(if on then "Ignition on." else "Ignition off.")
		elseif action == "fuel" then
			local on = vehicle:GetAttribute("FuelTap") ~= true
			vehicle:SetAttribute("FuelTap", on)
			notify(if on then "Fuel tap open." else "Fuel tap closed.")
		elseif action == "reserve" then
			local on = vehicle:GetAttribute("FuelReserve") ~= true
			vehicle:SetAttribute("FuelReserve", on)
			notify(if on then "Fuel tap lever on RESERVE." else "Fuel tap lever back on main.")
		elseif action == "choke" then
			local on = vehicle:GetAttribute("Choke") ~= true
			vehicle:SetAttribute("Choke", on)
			notify(if on then "Choke pulled out." else "Choke pushed in.")
		elseif action == "kick" then
			beginStart(true)
		end
	end

	local kit = kits[vehicle]
	if kit then
		local switchesOk, switchesFailure = pcall(Switches.attach, kit, vehicle, function(player, action)
			-- Only the owner flips switches, from beside the bike, and not while someone else sits on it.
			if vehicle:GetAttribute("OwnerUserId") ~= player.UserId then
				return
			end
			local rider = seat.Occupant
			if rider and Players:GetPlayerFromCharacter(rider.Parent) ~= player then
				return
			end
			local character = player.Character
			local body = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not body or (body.Position - seat.Position).Magnitude > 20 * spec.scale then
				return
			end
			flip(player, action)
		end)
		if not switchesOk then
			warn("[DeltaRuntime] Switches failed for " .. spec.name .. ": " .. tostring(switchesFailure))
		end
	end
	kits[vehicle] = nil

	;(connections :: any)[#connections + 1] = controlRemote.OnServerEvent:Connect(function(player, action, value)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid or seat.Occupant ~= humanoid then return end
		if action == "ignition" or action == "fuel" or action == "reserve" or action == "choke" or action == "kick" then
			flip(player, action)
		elseif action == "engine" then
			if drivetrain.isRunning() then
				drivetrain.stop()
				crankingUntil = 0
				lastRunning = false
				vehicle:SetAttribute("Stalled", false)
			else
				beginStart(true)
			end
			vehicle:SetAttribute("EngineRunning", drivetrain.isRunning())
		elseif action == "plate" then
			if os.clock() - lastStandAt < 0.3 then return end
			lastStandAt = os.clock()
			if (vehicle:GetAttribute("SpeedKmh") or 0) > 4 then
				notify("Stop the bike to fit or remove the number plate.")
			else
				local on = vehicle:GetAttribute("PlateOn") == false -- the new state: it was off, so it goes back on
				vehicle:SetAttribute("PlateOn", on)
				local face = vehicle:FindFirstChild("PlateFace", true)
				if face and face:IsA("BasePart") then
					face.Transparency = if on then 0 else 1
					for _, gui in ipairs(face:GetChildren()) do
						if gui:IsA("SurfaceGui") then
							gui.Enabled = on
						end
					end
				end
				notify(if on then "Number plate fitted." else "Number plate removed. The Militsiya cannot read it now, but riding without one is an offence.")
			end
		elseif action == "plug" then
			if os.clock() - lastStandAt < 0.3 then return end
			lastStandAt = os.clock()
			if drivetrain.isRunning() then
				notify("Switch the engine off before touching the spark plug.")
			elseif plug < 8 then
				notify("The spark plug is clean.")
			else
				-- Out with the plug, a wipe with a rag, a scrape of the electrodes and back in.
				plug = 4
				vehicle:SetAttribute("PlugFouling", 4)
				notify("Spark plug cleaned.")
			end
		elseif action == "stand" then
			if os.clock() - lastStandAt < 0.3 then return end
			lastStandAt = os.clock()
			if standDown then
				standDown = false
			elseif math.abs(commandedSpeed) < 3 then
				standDown = true
				input.throttle, input.steer = 0, 0
			end
			vehicle:SetAttribute("KickstandDown", standDown)
			for _, part in ipairs(vehicle:GetDescendants()) do
				if part.Name == "KickstandDown" or part.Name == "KickstandFoot" then
					(part :: BasePart).Transparency = if standDown then 0 else 1
				elseif part.Name == "KickstandFolded" then
					(part :: BasePart).Transparency = if standDown then 1 else 0
				end
			end
		elseif action == "input" and typeof(value) == "table" then
			local now = os.clock()
			if now - (lastCommand[player] or 0) < 1 / 100 then return end
			lastCommand[player] = now
			input.throttle = readAxis(value.throttle)
			input.steer = readAxis(value.steer)
			input.clutch = value.clutch == true
			input.wheelie = value.wheelie == true
			lastInputAt = now
		elseif action == "shift" and typeof(value) == "table" then
			local direction = tonumber(value.direction)
			if direction ~= -1 and direction ~= 1 then return end
			if centrifugal then
				-- No lever: lifting off the throttle for a moment is enough.
				shiftUntil = os.clock() + 0.16
			elseif value.clutch ~= true then
				return
			else
				input.clutch = true
			end
			gear = math.clamp(gear + direction, 0, #spec.topSpeeds)
			vehicle:SetAttribute("Gear", gear)
		elseif action == "auto" then
			automatic = not automatic
			vehicle:SetAttribute("AutoGears", automatic)
		elseif action == "dismount" then
			local humanoid = seat.Occupant
			if humanoid then humanoid.Sit = false end
		end
	end)

	-- The lift (and putting the bike back down) moves the bike: set PlaceCFrame, then bump PlaceId.
	;(connections :: any)[#connections + 1] = vehicle:GetAttributeChangedSignal("PlaceId"):Connect(function()
		local placed = vehicle:GetAttribute("PlaceCFrame")
		if typeof(placed) ~= "CFrame" then
			return
		end
		vehicle:PivotTo(placed)
		local _, yaw, _ = placed:ToOrientation()
		targetYaw = yaw
		pitch, roll, rollVelocity = 0, 0, 0
		commandedSpeed = 0
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end)
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		if seat.Occupant then
			vehicle:SetAttribute("OnLift", false)
		end
	end)
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		if not seat.Occupant then
			drivetrain.stop()
			lastRunning = false
			airTime = 0
			vehicle:SetAttribute("Stalled", false)
			vehicle:SetAttribute("EngineBraking", false)
			throttleOpen = 0
			gear = 0
			crankingUntil = 0
			vehicle:SetAttribute("Cranking", false)
			vehicle:SetAttribute("Lugging", false)
			input = { throttle = 0, steer = 0, clutch = false, wheelie = false }
			wheelie, wheelieVelocity, wheelieTime = 0, 0, 0
			commandedSpeed = 0
			rolledAbove = false
			if standDown then
				standDown = false
				vehicle:SetAttribute("KickstandDown", false)
			end
			vehicle:SetAttribute("Ignition", false)
			vehicle:SetAttribute("Choke", false)
			yawRateNow = 0
			rollVelocity = 0
			lastInputAt = 0
			vehicle:SetAttribute("Gear", gear)
		end
	end)

	;(connections :: any)[#connections + 1] = RunService.Heartbeat:Connect(function(dt)
		local occupant = seat.Occupant
		local deltaTime = math.clamp(dt, 1 / 240, 1 / 20)
		if standDown then
			input.throttle, input.steer, input.wheelie = 0, 0, false
		end
		headlight.Enabled = occupant ~= nil and (if hasBattery then battery > 0 and (drivetrain.isRunning() or Workspace:GetAttribute("Night") == true) else drivetrain.isRunning())
		if not occupant or os.clock() - lastInputAt > 0.5 then
			input.throttle = 0
			input.steer = 0
			input.clutch = false
			input.wheelie = false
		end

		-- Ground under both axles gives the slope to lean the bike along.
		local ignored: { Instance } = { vehicle }
		for _, player in ipairs(Players:GetPlayers()) do
			if player.Character then
				table.insert(ignored, player.Character)
			end
		end
		groundParams.FilterDescendantsInstances = ignored
		local flatForward = Vector3.new(math.sin(targetYaw), 0, math.cos(targetYaw))
		local rearMaterial: Enum.Material? = nil
		local function groundHeight(along: number): number?
			local origin = root.Position + flatForward * along + Vector3.new(0, 2, 0)
			local hit = Workspace:Raycast(origin, Vector3.new(0, -8, 0), groundParams)
			if hit and along < 0 then
				rearMaterial = hit.Material
			end
			return if hit then hit.Position.Y else nil
		end
		local frontHeight = groundHeight(wheelBaseStuds / 2)
		local rearHeight = groundHeight(-wheelBaseStuds / 2)
		local targetPitch = 0
		if frontHeight and rearHeight then
			-- Negative rotation about X lifts the +Z nose.
			targetPitch = -math.clamp(math.atan2(frontHeight - rearHeight, wheelBaseStuds), -0.6, 0.6)
		end
		pitch += (targetPitch - pitch) * math.min(deltaTime * 8, 1)

		local velocity = root.AssemblyLinearVelocity
		local measuredSpeed = velocity:Dot(flatForward)
		local speed = measuredSpeed
		-- Friction and terrain contact bleed a little speed every frame; trust the drivetrain unless a real hit slowed us.
		if occupant and commandedSpeed > 0 and commandedSpeed - measuredSpeed < math.max(3.5, commandedSpeed * 0.2) then
			speed = math.max(measuredSpeed, commandedSpeed)
		end
		if standDown then
			speed = 0
		end
		local braking = input.throttle * speed < -0.5
		brakeLight.Enabled = occupant ~= nil and braking
		if automatic and occupant and drivetrain.isRunning() and os.clock() - lastShiftAt > 0.6 then
			local nextGear = gear
			if gear == 0 then
				if input.throttle > 0 then
					nextGear = 1
				end
			else
				local rpm = drivetrain.gearboxRPM(speed * metersPerStud, gear)
				if rpm > drivetrain.powerRPM * 1.04 and gear < #spec.topSpeeds and input.throttle > 0 then
					nextGear = gear + 1
				elseif rpm < drivetrain.peakTorqueRPM * 0.7 and gear > 1 then
					nextGear = gear - 1
				end
			end
			if nextGear ~= gear then
				gear = nextGear
				lastShiftAt = os.clock()
				shiftUntil = lastShiftAt + 0.16
				vehicle:SetAttribute("Gear", gear)
			end
		end
		if crankingUntil > 0 and os.clock() >= crankingUntil then
			crankingUntil = 0
			vehicle:SetAttribute("Cranking", false)
			if not occupant then
				-- The rider left while the starter was turning.
			elseif gear ~= 0 and not centrifugal and not automatic and not input.clutch then
				notify("Not started: you were in gear without the clutch. Pull the clutch (Shift) or select neutral.")
			elseif vehicle:GetAttribute("FuelTap") ~= true then
				notify("It turns over but nothing fires: the fuel tap is closed. Press T.")
			elseif vehicle:GetAttribute("FuelReserve") ~= true and fuel <= reserveLitres then
				notify("It turns over but nothing fires: only reserve fuel is left. Turn the tap to reserve (R).")
			elseif lastTemperature < 45 and vehicle:GetAttribute("Choke") ~= true then
				notify("Cold engine, it will not catch. Pull the choke (C) and try again.")
			elseif lastTemperature >= 45 and vehicle:GetAttribute("Choke") == true then
				notify("Flooded: the engine is warm and the choke is out. Push it in (C) and try again.")
			elseif drivetrain.start() then
				lastRunning = true
				richTime = 0
				richWarned = false
				fuelLeft = 8
				vehicle:SetAttribute("Stalled", false)
			end
		end
		local reversing = input.throttle < 0 and speed <= 0.5
		throttleOpen = approach(throttleOpen, if braking then 0 else math.max(input.throttle, 0), throttleResponse * deltaTime)
		-- Dabbing the rear brake to bring the nose down must not drag the engine to a stall.
		local clutchPulled = input.clutch or reversing or os.clock() < shiftUntil or (wheelie > 0.05 and braking)

		-- Hitting something: the script pushed the bike along at commandedSpeed, but a wall, a pole or a
		-- building took the speed away. How much was lost is how hard the bike hit.
		if occupant and commandedSpeed > 8 and os.clock() - lastCrashAt > 0.6 and os.clock() - spawnedAt > 2 then
			local along = velocity:Dot(commandedForward)
			local lost = commandedSpeed - along
			-- On one wheel the tail can touch the ground and the nose lands hard: only a real wall counts then.
			local inWheelie = os.clock() < wheelieGraceUntil
			if lost > (if inWheelie then math.max(18, commandedSpeed * 0.65) else math.max(7, commandedSpeed * 0.4)) then
				lastCrashAt = os.clock()
				wheelie, wheelieVelocity, wheelieTime = 0, 0, 0
				throttleOpen = 0
				diveVelocity -= math.clamp(lost / 25, 0.2, 1.4)
				-- The engine only dies if it was connected to the wheel (or the hit was brutal).
				if drivetrain.isRunning() and (lost > 30 or (not inWheelie and gear ~= 0 and not input.clutch)) then
					stallReason = "Crashed! The impact killed the engine. Pull the clutch (Shift) and press F to restart."
					drivetrain.stop()
				else
					notify("Crashed!")
				end
				if lost > 12 and health > 0 then
					health = math.max(0, health - math.clamp((lost - 12) * 0.5, 1, 45))
					vehicle:SetAttribute("EngineHealth", math.floor(health))
					lastHealthNotice = health
					if health <= 0 then
						drivetrain.stop()
						stallReason = "Engine wrecked in the crash! Rebuild it in the garage (M)."
					end
				end
				if lost > 55 then
					-- A violent stop throws the rider off.
					notify("Thrown off the bike!")
					occupant.Sit = false
					occupant:ChangeState(Enum.HumanoidStateType.FallingDown)
				end
			end
		end

		-- Coming to a stop in gear with the clutch out kills a manual engine.
		if math.abs(speed) > 6 then
			rolledAbove = true
		end
		-- A manual engine cannot idle with the gearbox connected to a motionless wheel: it dies, either
		-- as you roll to a stop in gear (and that hurts it), or a moment after the clutch is let out at rest.
		local inGearStopped = occupant ~= nil and wheelie < 0.05 and drivetrain.isRunning() and not centrifugal and not automatic and gear >= 1
			and not input.clutch and os.clock() >= shiftUntil and speed > -0.5 and speed < 1.2 and input.throttle < 0.1
		standstillTime = if inGearStopped then standstillTime + deltaTime else 0
		if inGearStopped and (rolledAbove or standstillTime > 0.3) then
			local wasMoving = rolledAbove
			rolledAbove = false
			standstillTime = 0
			drivetrain.stop()
			if wasMoving then
				stallReason = "Stalled: you stopped in gear without the clutch. That damaged the engine. Pull the clutch (Shift) before you stop."
				health = math.max(0, health - 4)
				vehicle:SetAttribute("EngineHealth", math.floor(health))
				lastHealthNotice = health
			else
				stallReason = "Stalled: the bike is in gear with the clutch out. Pull the clutch (Shift) or select neutral."
			end
		elseif gear == 0 or not drivetrain.isRunning() then
			rolledAbove = false
		end
		-- Ignition and fuel keep the engine alive. A shut tap leaves a few seconds of fuel in the carburettor.
		local choked = vehicle:GetAttribute("Choke") == true and lastTemperature > 70
		if drivetrain.isRunning() then
			if vehicle:GetAttribute("Ignition") ~= true then
				stallReason = "Ignition switched off."
				drivetrain.stop()
			elseif fuel <= 0 then
				stallReason = "Out of fuel. Refuel at the petrol station or a farm fuel depot, then press F."
				drivetrain.stop()
			elseif vehicle:GetAttribute("FuelTap") ~= true then
				fuelLeft -= deltaTime
				if fuelLeft <= 0 then
					stallReason = "Out of fuel: the fuel tap is closed. Press T, then F."
					drivetrain.stop()
				end
			elseif vehicle:GetAttribute("FuelReserve") ~= true and fuel <= reserveLitres then
				-- Main tank dry: it coughs for a few seconds, then dies
				fuelLeft = 8
				if not starveWarned then
					starveWarned = true
					notify("The engine is sputtering: the main tank is dry. Turn the tap to reserve (R)!")
				end
				starveLeft -= deltaTime
				if starveLeft <= 0 then
					stallReason = "Out of main fuel. Turn the tap to reserve (R), then kick it again."
					drivetrain.stop()
				end
			else
				fuelLeft = 8
				starveLeft = 5
				starveWarned = false
			end
			-- Choke left out on a warm engine: it runs rich and weak.
			if choked and occupant then
				richTime += deltaTime
				if richTime > 4 and not richWarned then
					richWarned = true
					notify("Running rich: push the choke in (C).")
				end
			else
				richTime = 0
				richWarned = false
			end
		end
		-- A fouled plug misfires: power drops, and past a point the engine coughs and stutters.
		local foulFactor = 1 - 0.45 * math.clamp((plug - 50) / 50, 0, 1)
		if plug > 70 and math.random() < 0.06 then
			foulFactor *= 0.25
		end
		local result = drivetrain.step({
			throttle = throttleOpen * (if choked then 0.65 else 1) * foulFactor,
			clutchPulled = clutchPulled,
			gear = gear,
			speed = speed * metersPerStud,
			slope = -pitch,
			braking = braking,
			occupied = occupant ~= nil,
			assist = automatic,
			condition = health / 100,
			clutchCondition = 1 - 0.7 * clutchWear / 100,
			gripFactor = 0.55 + 0.45 * tyre / 100,
			chainCondition = 1 - chainSlack / 100,
			deltaTime = deltaTime,
		})

		lastTemperature = result.temperature

		-- Fuel burn, spark plug fouling and clutch wear.
		do
			local twoStroke = spec.engine ~= "boxer"
			local revs = result.rpm / drivetrain.redline
			if result.running then
				if vehicle:GetAttribute("FuelTap") == true then
					local flow = spec.powerHp * 0.35 / 3600 * FUEL_TIME_SCALE * (0.12 + 0.88 * throttleOpen * math.clamp(revs, 0.2, 1))
					flow *= (if choked then 1.5 else 1) * (1 + 0.3 * (1 - health / 100))
					fuel = math.max(0, fuel - flow * deltaTime)
				end
				-- Plugs foul from a rich mixture and from long idling; hard revs burn the deposits off.
				local rate = 0
				if choked then
					rate += 0.9
				end
				if result.rpm < drivetrain.idle * 1.35 and throttleOpen < 0.1 then
					rate += 0.22 * (if twoStroke then 1.6 else 1)
				end
				if lastTemperature < 45 then
					rate += 0.1
				end
				if revs > 0.7 and throttleOpen > 0.6 then
					rate -= 3
				end
				plug = math.clamp(plug + rate * deltaTime, 0, 100)
			else
				plug = math.max(0, plug - 0.05 * deltaTime)
			end
			if occupant then
				if plug > 60 and not plugWarned then
					plugWarned = true
					notify("The spark plug is fouling. Rev it out above 70%, or stop and clean it (P).")
				elseif plug < 40 then
					plugWarned = false
				end
				if fuel < capacity * 0.12 and not fuelWarned and result.running then
					fuelWarned = true
					notify("Fuel is low. Find a petrol station or a farm fuel depot. If it sputters, turn the tap to reserve (R).")
				elseif fuel > capacity * 0.2 then
					fuelWarned = false
				end
				-- Slipping the clutch under power cooks the plates. Mopeds have a centrifugal clutch and skip this.
				if not centrifugal and result.clutchSlipJoules > 0 then
					clutchWear = math.min(100, clutchWear + math.min(result.clutchSlipJoules, 4000) * 0.00035)
					if clutchWear >= 85 and clutchWarned < 2 then
						clutchWarned = 2
						notify("The clutch is badly worn and slips under power. New plates at the garage lift.")
					elseif clutchWear >= 60 and clutchWarned < 1 then
						clutchWarned = 1
						notify("Clutch plates are wearing out. Slip it less, or service it at the garage lift.")
					end
				end
				if clutchWear < 50 then
					clutchWarned = 0
				end
			end
			-- Battery: the generator charges it above fast idle; lights and the starter drain it.
			if hasBattery and result.running and result.rpm > drivetrain.idle * 1.4 then
				battery = math.min(100, battery + 0.5 * deltaTime)
			end
			if hasBattery and headlight.Enabled then
				battery = math.max(0, battery - (if result.running and result.rpm > drivetrain.idle * 1.4 then 0 else 0.3) * deltaTime)
			end
			-- Chain: stretches with every stud ridden, and faster when it is hammered or hauled up on one wheel.
			if occupant and speed > 1 then
				chainSlack = math.min(100, chainSlack + math.abs(speed) * deltaTime * 0.0017 * (1 + throttleOpen + wheelie))
			end
			-- Punctures: nails, glass and sharp stones, likelier on loose ground and at speed.
			local grounded = frontHeight ~= nil and rearHeight ~= nil and root.Position.Y - (frontHeight + rearHeight) / 2 < spec.scale + 2.5
			if occupant and tyre >= 100 and grounded and speed > 15 then
				local loose = rearMaterial == Enum.Material.Ground or rearMaterial == Enum.Material.Grass or rearMaterial == Enum.Material.Mud
					or rearMaterial == Enum.Material.Sand or rearMaterial == Enum.Material.Rock
				if math.random() < (if loose then 0.004 else 0.0012) * deltaTime then
					tyre = 99
					notify("Puncture! The rear tyre is going flat. Slow down and get it patched at the garage lift.")
				end
			end
			if tyre < 100 then
				tyre = math.max(8, tyre - 5 * deltaTime)
				if occupant and math.abs(speed) > 10 and tyre < 60 then
					diveVelocity += (if math.random() < 0.5 then -0.35 else 0.35) * (1 - tyre / 60)
				end
			end
			if occupant then
				if chainSlack >= 60 and not chainWarned then
					chainWarned = true
					notify("The chain is badly stretched and wastes power. Get it adjusted at the garage lift.")
				elseif chainSlack < 40 then
					chainWarned = false
				end
				if hasBattery and battery < 20 and not batteryWarned then
					batteryWarned = true
					notify("The battery is low. Keep the revs up to charge it; the lights dim without it.")
				elseif battery > 35 then
					batteryWarned = false
				end
			end
			vehicle:SetAttribute("Battery", math.floor(battery))
			vehicle:SetAttribute("ChainSlack", math.floor(chainSlack))
			vehicle:SetAttribute("TyrePressure", math.floor(tyre))
			vehicle:SetAttribute("Fuel", math.floor(fuel * 10) / 10)
			vehicle:SetAttribute("PlugFouling", math.floor(plug))
			vehicle:SetAttribute("ClutchWear", math.floor(clutchWear))
		end
		-- Lugging: the revs sag towards stalling with the clutch biting. The bike shudders.
		local lugging = occupant ~= nil and result.running and not centrifugal and result.engagement > 0.25
			and result.rpm < drivetrain.idle * 0.8
		vehicle:SetAttribute("Lugging", lugging)
		if lugging and os.clock() - luggingAt > 0.09 then
			luggingAt = os.clock()
			diveVelocity += (if math.random() < 0.5 then -0.5 else 0.5)
		end
		-- Tell the rider when the engine dies or catches again.
		if occupant then
			if lastRunning and not result.running then
				if result.seized then
					notify("Engine seized from overheating! Let it cool down, then press F.")
				elseif stallReason then
					notify(stallReason :: string)
				elseif centrifugal then
					notify("Engine died. Press F to restart.")
				elseif automatic then
					notify("Engine died. Press F to restart.")
				else
					notify("Stalled! Hold the clutch (Shift) and press F, or roll and let the clutch out to bump-start.")
				end
				vehicle:SetAttribute("Stalled", true)
				vehicle:SetAttribute("Lugging", false)
				-- A stall at speed with the clutch out: the engine drags the rear wheel and the bike lurches.
				if result.engagement > 0.5 and speed > 3 then
					diveVelocity -= math.clamp(speed / 30, 0.1, 1) * 1.4
				end
			elseif not lastRunning and result.running then
				vehicle:SetAttribute("Stalled", false)
				notify("Bump-started!")
			end
		end
		stallReason = nil
		lastRunning = result.running

		-- Air time pays a small bonus when the bike lands again.
		local airborne = false
		if occupant then
			if frontHeight and rearHeight then
				airborne = root.Position.Y - (frontHeight + rearHeight) / 2 - math.sin(wheelie) * wheelBaseStuds / 2 > spec.scale + 2.5
			else
				airborne = true
			end
		end
		if airborne then
			airTime += deltaTime
		else
			if occupant and airTime >= 0.9 and os.clock() - spawnedAt > 3 then
				local rider = Players:GetPlayerFromCharacter(occupant.Parent)
				local bonus = math.min(25, math.floor((airTime - 0.6) * 8))
				if rider and bonus >= 5 and Progression.award(rider, bonus) then
					notify(`Air time {string.format("%.1f", airTime)}s: +{bonus} rubles`)
				end
			end
			airTime = 0
		end
		if reversing and occupant then
			-- Paddling backwards with both feet.
			speed = approach(speed, input.throttle * reverseSpeedLimit * 0.5, 5 * deltaTime)
		else
			speed = result.speed / metersPerStud
			if standDown then
				speed = 0
			end
		end
		if not occupant then
			speed = 0
		end

		-- The lock shrinks with speed: a little movement of the bars at 90 km/h is a lot of turn.
		local lock = 1 - steerSpeedFade * math.clamp(math.abs(speed) / 70, 0, 1)
		local wantedSteer = input.steer * lock
		local steerRate = if input.steer == 0 or wantedSteer * steerPosition < 0 then steerReturn else steerResponse
		-- Exponential approach: moves quickly at first, then settles with no hard stop at full lock.
		steerPosition += (wantedSteer - steerPosition) * (1 - math.exp(-steerRate * deltaTime))
		local rolling = math.clamp(speed / 8, -1, 1)
		local tyreGrip = 0.55 + 0.45 * tyre / 100
		local grip = tyreGrip * (1 + Upgrades.effect.tyresCorner * (tuning.tyres or 0)) * (1 - 0.22 * (((Workspace:GetAttribute("Wetness") :: number?) or 0)))
		local yawRate = maxYawRate * grip * (1 - 0.3 * math.clamp(math.abs(speed) / 50, 0, 1) / grip)
		-- Tyres only give so much sideways force: a = speed x turn rate cannot exceed grip x g.
		-- Past that the bike runs wide instead of turning tighter, and it leans to match.
		local metersPerSecond = math.abs(speed) * metersPerStud
		local lateralLimit = grip * 9.81 * 1.05
		-- The turn a given handlebar position produces, limited by the tightest circle (about 4.5 m radius) and by grip.
		local function limitTurn(rate: number): number
			if math.abs(rate) * 4.5 > metersPerSecond then
				rate = math.sign(rate) * metersPerSecond / 4.5
			end
			if metersPerSecond * math.abs(rate) > lateralLimit then
				rate = math.sign(rate) * lateralLimit / metersPerSecond
			end
			return rate
		end
		local turnRate = limitTurn(steerPosition * rolling * yawRate)
		-- What the rider is asking for right now, before the bars and the yaw have caught up. The lean follows this
		-- so the bike heels over with the key press instead of a moment after the bike has already turned.
		local askedTurn = limitTurn(wantedSteer * rolling * yawRate)
		-- Ease the turn rate towards the target so the bike never snaps into a corner.
		yawRateNow += (turnRate - yawRateNow) * math.min(deltaTime * yawSmoothing, 1)
		turnRate = yawRateNow
		-- The bike faces +Z, so a right turn is a negative rotation about +Y.
		targetYaw -= turnRate * deltaTime
		-- Lean angle that balances the cornering force: tan(lean) = lateral acceleration / g.
		local leanTurn = askedTurn
		local targetRoll = if spec.sidecar then 0 elseif standDown then math.rad(-12) else math.clamp(math.atan(speed * metersPerStud * leanTurn / 9.81), -math.rad(48), math.rad(48))
		-- The lean starts the moment the steering does (full speed from the first frame) and then eases smoothly
		-- into place, so it never snaps at the end. This is a first-order approach: unlike a spring it has no slow
		-- start, and unlike a plain follow it has no hard stop. Exact for any frame time.
		-- Two of these in a row: the lean still begins within a frame or two of the steering, but its speed builds up
		-- smoothly instead of jumping to full at once, and it settles gently at the end.
		local leanRate = 17
		local previousRoll = roll
		rollStage = targetRoll + (rollStage - targetRoll) * math.exp(-leanRate * deltaTime)
		roll = rollStage + (roll - rollStage) * math.exp(-leanRate * deltaTime)
		rollVelocity = (roll - previousRoll) / math.max(deltaTime, 1e-3)
		-- Loose ground throws dust (mud when wet) behind the rear wheel; wet tarmac throws fine spray at speed.
		local wetness = (Workspace:GetAttribute("Wetness") :: number?) or 0
		local loose = rearMaterial == Enum.Material.Ground or rearMaterial == Enum.Material.Grass or rearMaterial == Enum.Material.Mud
			or rearMaterial == Enum.Material.Sand or rearMaterial == Enum.Material.Rock or rearMaterial == Enum.Material.LeafyGrass
		local sprayRate = 0
		if occupant and not airborne and rearHeight and math.abs(speed) > 4 then
			if loose then
				sprayRate = math.clamp(math.abs(speed) * 0.9, 0, 45)
				dust.Color = ColorSequence.new(if wetness > 0.3 or rearMaterial == Enum.Material.Mud then Color3.fromRGB(74, 58, 44) else Color3.fromRGB(150, 132, 104))
			elseif wetness > 0.3 and math.abs(speed) > 25 then
				sprayRate = math.clamp((math.abs(speed) - 25) * 0.7, 0, 22)
				dust.Color = ColorSequence.new(Color3.fromRGB(190, 196, 200))
			end
		end
		dust.Rate = sprayRate
		if rearHeight then
			dustAnchor.WorldPosition = Vector3.new(root.Position.X, rearHeight + 0.3, root.Position.Z) - flatForward * (wheelBaseStuds / 2)
		end

		-- Weight transfer: the nose dives under braking and lifts under power.
		local longitudinal = if occupant then math.clamp((speed - lastSpeed) / deltaTime, -35, 25) else 0
		lastSpeed = speed
		dive, diveVelocity = Suspension.step(
			dive, diveVelocity, math.clamp(-longitudinal * setup.divePerAcceleration, -0.05, 0.085), 0,
			setup.frequency, setup.damping, deltaTime
		)
		-- Wheelie: engine torque at the rear wheel lifts the nose; gravity and the rear brake bring it down.
		local canWheelie = occupant ~= nil and not spec.sidecar and result.running and (gear >= 1 or centrifugal)
			and not clutchPulled and result.engagement > 0.8 and speed > 2 and not braking and not airborne
		local lifting = canWheelie and input.wheelie and throttleOpen > 0.25
		local lift = 0
		if lifting then
			lift = throttleOpen * wheelieLift * wheelieEase * (1.35 - 0.2 * math.min(gear, 4))
		end
		local brakeDrag = if input.throttle < 0 then 6 else 0
		if wheelie < 0.02 and not lifting then
			wheelie, wheelieVelocity = 0, 0
		else
			local restoring = wheelieGravity * math.sin(wheelie) * (1 - 2 * math.clamp((wheelie - wheelieBalance) / (wheelieTipping - wheelieBalance), 0, 1))
			local acceleration = lift - restoring - wheelieDamping * wheelieVelocity - brakeDrag * math.min(wheelie, 1)
			wheelieVelocity += acceleration * deltaTime
			wheelie = math.max(0, wheelie + wheelieVelocity * deltaTime)
			if wheelie == 0 then
				wheelieVelocity = math.max(wheelieVelocity, 0)
			end
		end
		if wheelie > 0.05 then
			wheelieGraceUntil = os.clock() + 0.8
		end
		if wheelie > 0.12 then
			wheelieTime += deltaTime
		elseif wheelieTime > 0 then
			-- Down again: a long wheelie pays a bonus.
			if occupant and wheelieTime >= 1.2 then
				local rider = Players:GetPlayerFromCharacter(occupant.Parent)
				local bonus = math.min(20, math.floor(wheelieTime * 2))
				if rider and Progression.award(rider, bonus) then
					notify(`Wheelie {string.format("%.1f", wheelieTime)}s: +{bonus} rubles`)
				end
			end
			wheelieTime = 0
		end
		if wheelie > wheelieMaxAngle then
			-- Too far back: the bike drops onto its wheels with a thump. The engine keeps running.
			wheelie, wheelieVelocity, wheelieTime = 0.9, -2.5, 0
			diveVelocity -= 1.2
			notify("Too far back! The bike dropped. Feather the throttle, or use the rear brake (S), to hold the balance point.")
		end
		vehicle:SetAttribute("Wheelie", wheelie > 0.1)
		vehicle:SetAttribute("WheelieAngle", math.floor(wheelie * 50) / 50) -- 2% steps: the HUD gauge, without flooding the network
		balance.CFrame = CFrame.fromOrientation(pitch + dive - wheelie, targetYaw, roll)

		local newForward = Vector3.new(math.sin(targetYaw), 0, math.cos(targetYaw))
		local vertical = velocity.Y
		if frontHeight and rearHeight then
			-- The body rides on springs above the average height of the two contact patches.
			local rideHeight = (frontHeight + rearHeight) / 2 + spec.scale + math.sin(wheelie) * wheelBaseStuds / 2
			local gap = rideHeight - root.Position.Y
			-- Far above the ground means a jump: leave that to gravity.
			if gap > -1.2 then
				local slopeVelocity = -math.tan(pitch) * speed
				local _, sprung = Suspension.step(
					root.Position.Y, vertical, rideHeight, slopeVelocity,
					setup.frequency, setup.damping, deltaTime
				)
				-- Physics applies gravity after this; the springs already carry the weight.
				vertical = sprung + Workspace.Gravity * deltaTime
				-- Bottomed out: the stops are far stiffer than the spring.
				if gap > setup.bumpTravel * spec.scale then
					vertical = math.max(vertical, slopeVelocity + (gap - setup.bumpTravel * spec.scale) * 18)
				end
				vertical = math.clamp(vertical, -40, 22)
			end
		end
		root.AssemblyLinearVelocity = newForward * speed + Vector3.new(0, vertical, 0)
		commandedSpeed = if occupant then speed else 0
		commandedForward = newForward

		steeringJoint.C0 = steeringBase * CFrame.Angles(0, -math.rad(steerPosition * maxSteerDegrees), 0)
		-- Each wheel follows its own patch of ground, within the travel of its springs.
		local function wheelTravel(offset: Vector3): number
			local nominal = root.CFrame:PointToWorldSpace(offset * spec.scale)
			local hit = Workspace:Raycast(nominal + Vector3.new(0, 2, 0), Vector3.new(0, -5, 0), groundParams)
			local wanted = if hit then hit.Position.Y - nominal.Y else -math.huge
			return math.clamp(wanted, -setup.droopTravel * spec.scale, setup.bumpTravel * spec.scale)
		end
		-- Wheels are light, so their springs are quicker than the body's.
		local function follow(position: number, speedNow: number, target: number): (number, number)
			return Suspension.step(position, speedNow, target, 0, setup.frequency * 3.2, 0.65, deltaTime)
		end
		frontTravel, frontTravelVelocity = follow(frontTravel, frontTravelVelocity, wheelTravel(Vector3.new(0, -1, 1.75)))
		rearTravel, rearTravelVelocity = follow(rearTravel, rearTravelVelocity, wheelTravel(Vector3.new(0, -1, -1.75)))
		frontSuspension.C0 = frontSuspensionBase + forkAxis * (frontTravel / forkAxis.Y)
		local pivot = swingarmPivot * spec.scale
		rearSuspension.C0 = CFrame.new(pivot)
			* CFrame.Angles(rearTravel / (swingarmLength * spec.scale), 0, 0)
			* CFrame.new(-pivot)
			* rearSuspensionBase

		wheelAngle = (wheelAngle + speed / wheelRadiusStuds * deltaTime) % (math.pi * 2)
		frontWheelJoint.C0 = frontWheelBase * CFrame.Angles(wheelAngle, 0, 0)
		rearWheelJoint.C0 = rearWheelBase * CFrame.Angles(wheelAngle, 0, 0)
		if sidecarJoint then
			sideTravel, sideTravelVelocity = follow(sideTravel, sideTravelVelocity, wheelTravel(Vector3.new(-2.35, -1, -1.25)))
			sidecarJoint.C0 = (sidecarBase + Vector3.new(0, sideTravel, 0)) * CFrame.Angles(wheelAngle, 0, 0)
		end

		vehicle:SetAttribute("EngineRunning", result.running)
		vehicle:SetAttribute("EngineRPM", math.floor(result.rpm))
		vehicle:SetAttribute("ClutchEngaged", result.engagement > 0.95)
		vehicle:SetAttribute("EngineTemp", math.floor(result.temperature))
		vehicle:SetAttribute("EngineBraking", result.engineBraking)
		if result.running and occupant then
			local revs = result.rpm / drivetrain.redline
			local wear = 0
			-- Normal riding costs nothing: lifting off the throttle is not abuse. Only engine braking
			-- at high revs (a hard downshift), sitting on the limiter, or real overheating wears the engine.
			if result.engineBraking and revs > 0.72 then
				local harsh = (revs - 0.72) / 0.28
				wear += 0.5 * harsh * harsh
			end
			-- Braking in gear with the clutch out drags the engine down: the lower the revs, the worse it is.
			if input.throttle < -0.1 and gear >= 1 and not centrifugal and not automatic and not input.clutch and math.abs(speed) > 1.2 and wheelie < 0.05 then
				wear += 0.6 + 1.2 * math.clamp((0.4 - revs) / 0.4, 0, 1)
			end
			if revs > 1.0 and throttleOpen > 0.8 then
				wear += 0.6
			end
			if result.temperature > 170 then
				wear += 0.5 * math.clamp((result.temperature - 170) / 30, 0, 1)
			end
			if wear > 0 then
				health = math.max(0, health - wear * deltaTime)
				local shown = math.floor(health)
				if shown ~= vehicle:GetAttribute("EngineHealth") then
					vehicle:SetAttribute("EngineHealth", shown)
				end
				if health <= 0 then
					drivetrain.stop()
					notify("Engine wrecked! Rebuild it in the garage (M).")
				elseif lastHealthNotice > 50 and health <= 50 then
					notify("Engine worn: half its health is gone. Ease off the engine braking.")
				elseif lastHealthNotice > 25 and health <= 25 then
					notify("Engine badly worn! Rebuild it in the garage (M).")
				end
				lastHealthNotice = health
			end
		end
		saveTimer += deltaTime
		if saveTimer > 5 then
			saveTimer = 0
			local rider = ownerPlayer()
			if rider then
				Progression.setCondition(rider, spec.id, health)
			end
		end
		if occupant and result.running and speed > 3 then
			local rider = Players:GetPlayerFromCharacter(occupant.Parent)
			if rider then
				Progression.addDistance(rider, speed * deltaTime)
			end
		end
		vehicle:SetAttribute("SpeedKmh", math.floor(math.abs(speed) * kilometersPerHourPerStudPerSecond + 0.5))
	end)

	vehicle.Destroying:Once(function()
		for _, connection in ipairs(connections) do
			connection:Disconnect()
		end
		table.clear(connections)
	end)
end

local SPAWN_COOLDOWN = 3
-- Places tried around the player, as (right, forward) multiples of the vehicle scale.
local spawnSpots = {
	Vector2.new(5, 0), Vector2.new(-5, 0), Vector2.new(0, 7), Vector2.new(5, 6),
	Vector2.new(-5, 6), Vector2.new(0, -7), Vector2.new(9, 0), Vector2.new(-9, 0),
}

local owned: { [Player]: Model } = {}
local lastSpawn: { [Player]: number } = {}

local function findSpec(id: any): VehicleRoster.VehicleSpec?
	for _, spec in ipairs(VehicleRoster) do
		if spec.id == id then
			return spec
		end
	end
	return nil
end

-- A clear, fairly level spot near the player, with the vehicle facing the way they face.
local function findSpawnFrame(spec: VehicleRoster.VehicleSpec, root: BasePart): CFrame?
	local look = root.CFrame.LookVector
	local forward = Vector3.new(look.X, 0, look.Z)
	forward = if forward.Magnitude > 0.05 then forward.Unit else Vector3.zAxis
	local right = Vector3.new(-forward.Z, 0, forward.X)

	local ignored: { Instance } = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if player.Character then
			table.insert(ignored, player.Character)
		end
		if owned[player] then
			-- Their own old vehicle is about to be removed; other players' ones still block.
			if player.Character == root.Parent then
				table.insert(ignored, owned[player])
			end
		end
	end
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = ignored
	ray.RespectCanCollide = true
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { Workspace.Terrain, table.unpack(ignored) }
	overlap.RespectCanCollide = true

	for _, spot in ipairs(spawnSpots) do
		local position = root.Position + (right * spot.X + forward * spot.Y) * spec.scale
		local hit = Workspace:Raycast(position + Vector3.new(0, 6, 0), Vector3.new(0, -30, 0), ray)
		if hit and hit.Normal.Y > 0.7 and math.abs(hit.Position.Y - root.Position.Y) < 8 then
			local parked = Vector3.new(position.X, hit.Position.Y + spec.scale + 0.2, position.Z)
			local frame = CFrame.lookAt(parked, parked - forward)
			local width = if spec.sidecar then 4.6 else 1.6
			local shift = if spec.sidecar then -1.1 else 0
			local box = frame * CFrame.new(shift * spec.scale, 1.2 * spec.scale, 0)
			if #Workspace:GetPartBoundsInBox(box, Vector3.new(width, 1.8, 5.2) * spec.scale, overlap) == 0 then
				return frame
			end
		end
	end
	return nil
end

local function removeVehicle(player: Player)
	local vehicle = owned[player]
	owned[player] = nil
	player:SetAttribute("BikeOnLift", "")
	if vehicle then
		local health = vehicle:GetAttribute("EngineHealth")
		local id = vehicle:GetAttribute("VehicleId")
		if type(health) == "number" and type(id) == "string" then
			Progression.setCondition(player, id, health)
		end
		local fuelNow, plugNow, clutchNow = vehicle:GetAttribute("Fuel"), vehicle:GetAttribute("PlugFouling"), vehicle:GetAttribute("ClutchWear")
		if type(id) == "string" and type(fuelNow) == "number" and type(plugNow) == "number" and type(clutchNow) == "number" then
			local bank = fuelBank[player.UserId] or {}
			local batteryNow, chainNow, tyreNow = vehicle:GetAttribute("Battery"), vehicle:GetAttribute("ChainSlack"), vehicle:GetAttribute("TyrePressure")
			bank[id] = {
				fuel = fuelNow, plug = plugNow, clutch = clutchNow,
				battery = if type(batteryNow) == "number" then batteryNow else 80,
				chain = if type(chainNow) == "number" then chainNow else 0,
				tyre = if type(tyreNow) == "number" then tyreNow else 100,
			}
			fuelBank[player.UserId] = bank
		end
		local seat = vehicle:FindFirstChild("RiderSeat") :: VehicleSeat?
		if seat and seat.Occupant then
			seat.Occupant.Sit = false
		end
		vehicle:Destroy()
	end
end

local function spawnFor(player: Player, id: any, controlRemote: RemoteEvent): (boolean, string)
	local spec = findSpec(id)
	if not spec then
		return false, "Unknown vehicle."
	end
	if not Progression.canUse(player, spec.id) then
		return false, "You do not own this bike yet. Buy it in the garage menu (M)."
	end
	if Market.isListed(player, spec.id) then
		return false, "That bike is for sale. Take it off the market first, or sell it."
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root or humanoid.Health <= 0 then
		return false, "Wait until you have respawned."
	end
	if os.clock() - (lastSpawn[player] or -SPAWN_COOLDOWN) < SPAWN_COOLDOWN then
		return false, "One moment before the next one."
	end
	lastSpawn[player] = os.clock() -- failures cool down too, so a spammer cannot loop the raycasts
	local frame = findSpawnFrame(spec, root)
	if not frame then
		return false, "No room here. Move to open ground."
	end
	removeVehicle(player)

	local vehicle = createVehicle(spec, frame)
	vehicle:SetAttribute("OwnerUserId", player.UserId)
	vehicle:SetAttribute("Tuning", HttpService:JSONEncode(Progression.tuning(player, spec.id)))
	owned[player] = vehicle
	player:SetAttribute("BikeOnLift", "")
	vehicle:GetAttributeChangedSignal("OnLift"):Connect(function()
		if owned[player] == vehicle then
			player:SetAttribute("BikeOnLift", if vehicle:GetAttribute("OnLift") == true then spec.id else "")
		end
	end)
	driveVehicle(spec, vehicle, controlRemote)
	task.delay(0.25, function()
		local seat = vehicle:FindFirstChild("RiderSeat") :: VehicleSeat?
		if seat and vehicle.Parent and not seat.Occupant and humanoid.Parent and not humanoid.SeatPart then
			seat:Sit(humanoid)
		end
	end)
	return true, spec.name .. " is ready. To start: I ignition, T fuel tap, C choke if cold, neutral, then F to kickstart."
end

local function getRemote(folder: Instance, name: string): RemoteEvent
	local remote = (folder:FindFirstChild(name) or Instance.new("RemoteEvent")) :: RemoteEvent
	remote.Name = name
	remote.Parent = folder
	return remote
end

-- Static starter-roster imports left in a place file; the garage replaces them.
local importedPrefixes = {
	"Moped_Delta", "Ring_R13", "Vierh_V6", "Karp_K2", "Misk_M112", "Kolhoz_K3M",
	"Pish_Planeta302", "Pish_Jupiter302", "Javo_350Type634", "Yar_Y6736", "Dipper_D16",
}

local function removeImportedVehicles()
	for _, child in ipairs(Workspace:GetChildren()) do
		for _, prefix in ipairs(importedPrefixes) do
			if string.sub(child.Name, 1, #prefix) == prefix then
				child:Destroy()
				break
			end
		end
	end
end

function DeltaRuntime.start()
	removeImportedVehicles()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
	local controlRemote = getRemote(remotes, "DeltaControl")
	local garageRemote = getRemote(remotes, "Garage")
	-- The market is an extra: if it fails to start, the bikes and garage must still work.
	local marketOk, marketFailure = pcall(Market.start, remotes, {
		removeSpawned = function(player: Player, vehicleId: string)
			local vehicle = owned[player]
			if vehicle and vehicle:GetAttribute("VehicleId") == vehicleId then
				removeVehicle(player)
			end
		end,
	})
	if not marketOk then
		warn("[DeltaRuntime] Bike market failed to start: " .. tostring(marketFailure))
	end

	local garageCalls: { [Player]: { number } } = {}
	garageRemote.OnServerEvent:Connect(function(player, action, id, upgradeId, tier)
		if typeof(action) ~= "string" then return end
		local now = os.clock()
		local bucket = garageCalls[player] or { 0, 0 }
		if now - bucket[1] > 1 then bucket[1], bucket[2] = now, 0 end
		bucket[2] += 1
		garageCalls[player] = bucket
		if bucket[2] > 12 then return end
		if action == "buy" then
			local spec = findSpec(id)
			if not spec then
				return
			end
			local ok, message = Progression.buy(player, spec.id, spec.category, upgradeId, tier)
			local vehicle = owned[player]
			if ok and vehicle and vehicle:GetAttribute("VehicleId") == spec.id then
				vehicle:SetAttribute("Tuning", HttpService:JSONEncode(Progression.tuning(player, spec.id)))
			end
			garageRemote:FireClient(player, ok, message, true)
		elseif action == "install" then
			local spec = findSpec(id)
			if not spec then
				return
			end
			-- Parts are fitted at the workbench in the garage.
			local bench = Workspace:GetAttribute("WorkbenchPosition")
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if typeof(bench) == "Vector3" and (not root or (root.Position - bench).Magnitude > 30) then
				garageRemote:FireClient(player, false, "Go to the workbench in your garage to fit parts.", true)
				return
			end
			if typeof(Workspace:GetAttribute("LiftPosition")) == "Vector3" then
				local onLift = owned[player]
				if not (onLift and onLift:GetAttribute("VehicleId") == spec.id and onLift:GetAttribute("OnLift") == true) then
					garageRemote:FireClient(player, false, `Put your {spec.name} on the lift first: spawn it, ride it in and use the lift.`, true)
					return
				end
			end
			local ok, message = Progression.install(player, spec.id, upgradeId)
			local vehicle = owned[player]
			if ok and vehicle and vehicle:GetAttribute("VehicleId") == spec.id then
				vehicle:SetAttribute("Tuning", HttpService:JSONEncode(Progression.tuning(player, spec.id)))
			end
			if ok then
				-- Say what the part does, so the gain is not a secret you have to guess at
				local upgrade = Upgrades.find(upgradeId)
				local fitted = Progression.tuning(player, spec.id)
				local tier = if upgrade then fitted[upgrade.id] or 0 else 0
				if upgrade and tier > 0 then
					local info = Upgrades.tierInfo(upgrade, tier, spec.id)
					message = `{message} {table.concat(info.pros, ", ")}.`
					if upgrade.id == "engine" or upgrade.id == "exhaust" or upgrade.id == "carb" then
						message = `{message} The engine now makes {string.format("%.1f", spec.powerHp * Upgrades.powerMultiplier(fitted))} hp.`
					end
				end
			end
			garageRemote:FireClient(player, ok, message, true)
		elseif action == "unlock" then
			local spec = findSpec(id)
			if spec then
				garageRemote:FireClient(player, Progression.unlock(player, spec, spec.name))
			end
		elseif action == "repair" then
			local spec = findSpec(id)
			if not spec then
				return
			end
			local ok, message = Progression.repair(player, spec.id, spec.category)
			local vehicle = owned[player]
			if ok and vehicle and vehicle:GetAttribute("VehicleId") == spec.id then
				vehicle:SetAttribute("EngineHealth", 100)
			end
			garageRemote:FireClient(player, ok, message, true)
		elseif action == "spawn" then
			garageRemote:FireClient(player, spawnFor(player, id, controlRemote))
		elseif action == "remove" then
			removeVehicle(player)
			garageRemote:FireClient(player, true, "Vehicle put away.")
		end
	end)
	-- The bike lift in the garage: puts your bike up on the lift, and back down again.
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if prompt.Name ~= "LiftPrompt" then
			return
		end
		local liftTop = Workspace:GetAttribute("LiftPosition")
		local floorSpot = Workspace:GetAttribute("LiftFloorPosition")
		local facing = Workspace:GetAttribute("HomeFacing")
		if typeof(liftTop) ~= "Vector3" or typeof(floorSpot) ~= "Vector3" or typeof(facing) ~= "Vector3" then
			return
		end
		local vehicle = owned[player]
		local root = if vehicle then vehicle.PrimaryPart else nil
		local seat = if vehicle then vehicle:FindFirstChild("RiderSeat") :: VehicleSeat? else nil
		if not vehicle or not root or not seat then
			garageRemote:FireClient(player, false, "Spawn your bike from the garage menu (M) first, then ride it in here.")
			return
		end
		if (root.Position - liftTop).Magnitude > 45 then
			garageRemote:FireClient(player, false, "Your bike is too far away. Ride it into the garage first.")
			return
		end
		if seat.Occupant then
			garageRemote:FireClient(player, false, "Get off the bike first (Space).")
			return
		end
		if vehicle:GetAttribute("EngineRunning") == true then
			garageRemote:FireClient(player, false, "Switch the engine off first (F).")
			return
		end
		local spec = findSpec(vehicle:GetAttribute("VehicleId"))
		if not spec then
			return
		end
		local up = vehicle:GetAttribute("OnLift") ~= true
		local look = Vector3.new(facing.X, 0, facing.Z).Unit
		local spot = (if up then liftTop else floorSpot) + Vector3.new(0, spec.scale + 0.2, 0)
		vehicle:SetAttribute("PlaceCFrame", CFrame.lookAt(spot, spot - look))
		vehicle:SetAttribute("PlaceId", ((vehicle:GetAttribute("PlaceId") or 0) :: number) + 1)
		vehicle:SetAttribute("OnLift", up)
		garageRemote:FireClient(player, true, if up then `{spec.name} is on the lift. Fit your parts at the workbench.` else `{spec.name} is back on the floor.`, true)
	end)
	-- Fuel pumps (petrol station, farm depots) and the workshop service at the lift.
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if prompt.Name ~= "FuelPump" and prompt.Name ~= "ServicePrompt" then
			return
		end
		local vehicle = owned[player]
		local root = if vehicle then vehicle.PrimaryPart else nil
		local anchor = prompt.Parent
		if not vehicle or not root or not anchor or not anchor:IsA("BasePart") then
			garageRemote:FireClient(player, false, "Bring your bike here first: spawn it from the garage menu (M) and ride up.")
			return
		end
		if (root.Position - anchor.Position).Magnitude > 45 then
			garageRemote:FireClient(player, false, "Your bike is too far away. Ride it up first.")
			return
		end
		if vehicle:GetAttribute("EngineRunning") == true then
			garageRemote:FireClient(player, false, "Switch the engine off first (F).")
			return
		end
		if prompt.Name == "FuelPump" then
			local capacityNow = vehicle:GetAttribute("FuelCapacity")
			local fuelNow = vehicle:GetAttribute("Fuel")
			if type(capacityNow) ~= "number" or type(fuelNow) ~= "number" then
				return
			end
			local missing = capacityNow - fuelNow
			if missing < 0.3 then
				garageRemote:FireClient(player, false, "The tank is already full.")
				return
			end
			local price = (prompt:GetAttribute("PricePerLitre") :: number?) or 4
			local rubles = (player:GetAttribute("Rubles") :: number?) or 0
			local litres = math.floor(math.min(missing, rubles / price) * 10) / 10
			if litres < 0.1 then
				garageRemote:FireClient(player, false, `Petrol costs {price} rubles a litre. Come back with some rubles.`)
				return
			end
			local cost = math.ceil(litres * price)
			if Progression.spend(player, cost) then
				vehicle:SetAttribute("Fuel", math.min(capacityNow, fuelNow + litres))
				garageRemote:FireClient(player, true, `Filled {string.format("%.1f", litres)} litres for {cost} rubles.`)
			end
		else
			local seat = vehicle:FindFirstChild("RiderSeat") :: VehicleSeat?
			if seat and seat.Occupant then
				garageRemote:FireClient(player, false, "Get off the bike first (Space).")
				return
			end
			if typeof(Workspace:GetAttribute("LiftPosition")) == "Vector3" and vehicle:GetAttribute("OnLift") ~= true then
				garageRemote:FireClient(player, false, "Put the bike on the lift first.")
				return
			end
			local wear = (vehicle:GetAttribute("ClutchWear") :: number?) or 0
			local plugNow = (vehicle:GetAttribute("PlugFouling") :: number?) or 0
			local chainNow = (vehicle:GetAttribute("ChainSlack") :: number?) or 0
			local tyreNow = (vehicle:GetAttribute("TyrePressure") :: number?) or 100
			if wear < 5 and plugNow < 8 and chainNow < 10 and tyreNow >= 100 then
				garageRemote:FireClient(player, false, "Nothing to service: plates, plug, chain and tyres are fine.")
				return
			end
			local cost = 8 + math.ceil(wear * 0.5) + math.ceil(chainNow * 0.2) + (if tyreNow < 100 then 6 else 0)
			if Progression.spend(player, cost) then
				vehicle:SetAttribute("ClutchWear", 0)
				vehicle:SetAttribute("PlugFouling", 0)
				vehicle:SetAttribute("ChainSlack", 0)
				vehicle:SetAttribute("TyrePressure", 100)
				garageRemote:FireClient(player, true, `Serviced for {cost} rubles: clutch plates, spark plug, chain adjusted and tyre patched.`)
			else
				garageRemote:FireClient(player, false, `Servicing costs {cost} rubles.`)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		removeVehicle(player)
		fuelBank[player.UserId] = nil
		lastSpawn[player] = nil
	end)

	print(string.format("[SovietBikeDay] Garage open with %d vehicles. Press M to choose one.", #VehicleRoster))
end

return table.freeze(DeltaRuntime)
