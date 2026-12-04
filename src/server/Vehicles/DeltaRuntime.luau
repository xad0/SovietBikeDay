--!strict
-- Server-owned first playable Delta loop. Roblox Studio play testing is still
-- needed to tune the physical assembly and verify device-specific controls.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local EngineModel = require(ReplicatedStorage.Shared.Simulation.EngineModel)
local ClutchModel = require(ReplicatedStorage.Shared.Simulation.ClutchModel)
local Units = require(ReplicatedStorage.Shared.Simulation.Units)

local DeltaRuntime = {}

local engineSpecification = {
	closedThrottleTorqueCurve = {
		{ rpm = 400, torqueNm = 0.1 }, { rpm = 600, torqueNm = 0.35 },
		{ rpm = 800, torqueNm = 0.35 }, { rpm = 1000, torqueNm = 0.2 },
		{ rpm = 1200, torqueNm = 0.1 }, { rpm = 1400, torqueNm = 0 },
		{ rpm = 5600, torqueNm = 0 },
	},
	fullLoadTorqueCurve = {
		{ rpm = 400, torqueNm = 0.1 }, { rpm = 600, torqueNm = 0.4 },
		{ rpm = 1000, torqueNm = 2.5 }, { rpm = 2000, torqueNm = 3.2 },
		{ rpm = 3000, torqueNm = 3.6 }, { rpm = 4000, torqueNm = 3.9 },
		{ rpm = 4800, torqueNm = 4 }, { rpm = 5200, torqueNm = 3.8 },
		{ rpm = 5600, torqueNm = 0 },
	},
	rotationalInertiaKgM2 = 0.008,
	frictionTorqueNm = 0.2,
	stallRPM = 400,
	startingRPM = 650,
	idleRPM = 1000,
	engineBrakingTorqueNm = 2,
	redlineRPM = 5600,
}

local engine = EngineModel.new(engineSpecification)

local clutchSpecification = {
	frictionCoefficient = 0.3,
	clampForceN = 100,
	meanFrictionRadiusM = 0.045,
	frictionInterfaces = 3,
}

local gearRatios = {
	[1] = 15,
	[2] = 10,
}

local mopedScale = 1.4
local wheelRadiusStuds = 0.775 * mopedScale
local metersPerStud = 0.28
local kilometersPerHourPerStudPerSecond = metersPerStud * 3.6
local wheelRadiusMeters = wheelRadiusStuds * metersPerStud
local clutchSynchronizationSeconds = 0.12
local reverseSpeedLimitStudsPerSecond = 5
local fixedSeatVisuals = {
	Seat = true,
	SeatPan = true,
}

local function scaledFrame(frame: CFrame): CFrame
	return CFrame.new(frame.Position * mopedScale) * frame.Rotation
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
	part.CanCollide = name == "Wheel"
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
	local position = if fixedSeatVisuals[name] then offset.Position else offset.Position * mopedScale
	local scaledOffset = CFrame.new(position) * offset.Rotation
	local part = makePart(
		model,
		name,
		size * mopedScale,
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

local function makeSpring(
	model: Model,
	name: string,
	part0: BasePart,
	part1: BasePart,
	frame0: CFrame,
	frame1: CFrame,
	stiffness: number,
	damping: number,
	freeLength: number,
	radius: number
): SpringConstraint
	local attachment0 = Instance.new("Attachment")
	attachment0.CFrame = frame0
	attachment0.Parent = part0
	local attachment1 = Instance.new("Attachment")
	attachment1.CFrame = frame1
	attachment1.Parent = part1
	local spring = Instance.new("SpringConstraint")
	spring.Name = name
	spring.Attachment0 = attachment0
	spring.Attachment1 = attachment1
	spring.Stiffness = stiffness
	spring.Damping = damping
	spring.FreeLength = freeLength
	spring.Visible = true
	spring.Coils = 6
	spring.Radius = radius
	spring.Thickness = 0.03
	spring.Color = BrickColor.new(Color3.fromRGB(155, 158, 158))
	spring.Parent = model
	return spring
end

local function createMoped(spawnCFrame: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "Delta RMR 24"
	model:SetAttribute("VehicleId", "Moped_Delta_50cc")
	model:SetAttribute("EngineRunning", false)
	model:SetAttribute("EngineRPM", 0)
	model:SetAttribute("SpeedKmh", 0)
	model:SetAttribute("Gear", 0)
	model:SetAttribute("ClutchEngaged", false)

	local root = Instance.new("Part")
	root.Name = "Chassis"
	root.Size = Vector3.new(0.8, 0.4, 1.2)
	root.CFrame = spawnCFrame
	root.Color = Color3.fromRGB(25, 25, 25)
	root.Material = Enum.Material.Metal
	root.Anchored = false
	root.CanCollide = false
	root.Transparency = 1
	root.CustomPhysicalProperties = PhysicalProperties.new(1.1, 0.8, 0.05, 1, 1)
	root.Parent = model
	model.PrimaryPart = root

	local red = Color3.fromRGB(132, 47, 42)
	local darkRed = Color3.fromRGB(91, 35, 33)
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
		Vector3.new(0.82, 0.58, 2.3),
		CFrame.new(0, 0.43, 0),
		black,
		Enum.Material.Metal,
		nil
	)
	collider.Transparency = 1
	collider.CanCollide = true
	collider.CustomPhysicalProperties = PhysicalProperties.new(1, 0.65, 0.02, 1, 1)

	local steeringOffset = Vector3.new(0, 1.55, 1.1)
	local steeringHead = makePart(
		model,
		"SteeringHead",
		Vector3.new(0.22, 0.22, 0.22) * mopedScale,
		root.CFrame * CFrame.new(steeringOffset * mopedScale),
		black,
		Enum.Material.Metal,
		Enum.PartType.Ball
	)
	steeringHead.Transparency = 1
	local steeringRootAttachment = Instance.new("Attachment")
	steeringRootAttachment.CFrame =
		CFrame.new(steeringOffset * mopedScale) * CFrame.Angles(0, 0, math.pi / 2)
	steeringRootAttachment.Parent = root
	local steeringHeadAttachment = Instance.new("Attachment")
	steeringHeadAttachment.CFrame = CFrame.Angles(0, 0, math.pi / 2)
	steeringHeadAttachment.Parent = steeringHead
	local steeringHinge = Instance.new("HingeConstraint")
	steeringHinge.Name = "SteeringHinge"
	steeringHinge.Attachment0 = steeringRootAttachment
	steeringHinge.Attachment1 = steeringHeadAttachment
	steeringHinge.LimitsEnabled = true
	steeringHinge.LowerAngle = -30
	steeringHinge.UpperAngle = 30
	steeringHinge.ActuatorType = Enum.ActuatorType.Servo
	steeringHinge.AngularSpeed = 5
	steeringHinge.ServoMaxTorque = 5000
	steeringHinge.TargetAngle = 0
	steeringHinge.Parent = root

	local forkLowerOffset = Vector3.new(0, 0.75, 1.45)
	local forkLower = makePart(
		model,
		"FrontForkLower",
		Vector3.new(0.18, 0.18, 0.18) * mopedScale,
		root.CFrame * CFrame.new(forkLowerOffset * mopedScale),
		black,
		Enum.Material.Metal,
		Enum.PartType.Ball
	)
	forkLower.Transparency = 1
	local forkAxis = Vector3.new(0, -0.94, 0.34).Unit
	local forkSide = Vector3.xAxis
	local forkAxisFrame = CFrame.fromMatrix(
		Vector3.zero,
		forkAxis,
		forkSide,
		forkAxis:Cross(forkSide)
	)
	local forkAnchor0 = Vector3.new(0, -0.25, 0.09)
	local forkAnchor1Root = steeringOffset + forkAnchor0 + forkAxis * 0.08
	local forkAnchor1 = forkAnchor1Root - forkLowerOffset
	local forkSliderAttachment0 = Instance.new("Attachment")
	forkSliderAttachment0.CFrame = CFrame.new(forkAnchor0 * mopedScale) * forkAxisFrame
	forkSliderAttachment0.Parent = steeringHead
	local forkSliderAttachment1 = Instance.new("Attachment")
	forkSliderAttachment1.CFrame = CFrame.new(forkAnchor1 * mopedScale) * forkAxisFrame
	forkSliderAttachment1.Parent = forkLower
	local frontSuspension = Instance.new("PrismaticConstraint")
	frontSuspension.Name = "FrontSuspensionSlider"
	frontSuspension.Attachment0 = forkSliderAttachment0
	frontSuspension.Attachment1 = forkSliderAttachment1
	frontSuspension.LimitsEnabled = true
	frontSuspension.LowerLimit = -0.6 * mopedScale
	frontSuspension.UpperLimit = 0.12 * mopedScale
	frontSuspension.Parent = root
	for _, side in ipairs({-1, 1}) do
		makeSpring(
			model,
			"FrontForkSpring",
			steeringHead,
			forkLower,
			scaledFrame(CFrame.new(forkAnchor0 + Vector3.new(side * 0.14, 0, 0)) * forkAxisFrame),
			scaledFrame(CFrame.new(forkAnchor1 + Vector3.new(side * 0.14, 0, 0)) * forkAxisFrame),
			220,
			24,
			0.7 * mopedScale,
			0.06 * mopedScale
		)
	end

	local swingarmOffset = Vector3.new(0, 0.42, -0.5)
	local swingarm = makePart(
		model,
		"RearSwingarm",
		Vector3.new(0.18, 0.18, 0.18) * mopedScale,
		root.CFrame * CFrame.new(swingarmOffset * mopedScale),
		black,
		Enum.Material.Metal,
		Enum.PartType.Ball
	)
	swingarm.Transparency = 1
	local swingRootAttachment = Instance.new("Attachment")
	swingRootAttachment.Position = swingarmOffset * mopedScale
	swingRootAttachment.Parent = root
	local swingarmAttachment = Instance.new("Attachment")
	swingarmAttachment.Parent = swingarm
	local swingarmHinge = Instance.new("HingeConstraint")
	swingarmHinge.Name = "RearSuspensionPivot"
	swingarmHinge.Attachment0 = swingRootAttachment
	swingarmHinge.Attachment1 = swingarmAttachment
	swingarmHinge.LimitsEnabled = true
	swingarmHinge.LowerAngle = -20
	swingarmHinge.UpperAngle = 24
	swingarmHinge.Parent = root
	for _, side in ipairs({-1, 1}) do
		makeSpring(
			model,
			"RearShock",
			root,
			swingarm,
			scaledFrame(CFrame.new(side * 0.25, 1.35, -1.0)),
			scaledFrame(CFrame.new(side * 0.25, 0.7, -1.0)),
			180,
			26,
			0.55 * mopedScale,
			0.085 * mopedScale
		)
	end

	local function addWheel(
		name: string,
		parent: BasePart,
		axleOffset: Vector3,
		rootOffset: Vector3,
		isRear: boolean
	): BasePart
		local wheel = makePart(
			model,
			name,
			Vector3.new(0.36, 1.55, 1.55) * mopedScale,
			root.CFrame * CFrame.new(rootOffset * mopedScale),
			rubber,
			Enum.Material.Rubber,
			Enum.PartType.Cylinder
		)
		wheel.CustomPhysicalProperties = PhysicalProperties.new(1, 0.85, 0.02, 1, 1)
		local axleAttachment = Instance.new("Attachment")
		axleAttachment.Name = if isRear then "RearAxle" else "FrontAxle"
		axleAttachment.Position = axleOffset * mopedScale
		axleAttachment.Parent = parent
		local wheelAttachment = Instance.new("Attachment")
		wheelAttachment.Name = "WheelAxle"
		wheelAttachment.Parent = wheel
		local hinge = Instance.new("HingeConstraint")
		hinge.Name = if isRear then "RearWheelHinge" else "FrontWheelHinge"
		hinge.Attachment0 = axleAttachment
		hinge.Attachment1 = wheelAttachment
		hinge.Parent = parent
		local noCollideRoot = Instance.new("NoCollisionConstraint")
		noCollideRoot.Part0 = root
		noCollideRoot.Part1 = wheel
		noCollideRoot.Parent = root
		local noCollideCollider = Instance.new("NoCollisionConstraint")
		noCollideCollider.Part0 = collider
		noCollideCollider.Part1 = wheel
		noCollideCollider.Parent = root

		local wheelCenter = Vector3.new(0, 0, 0)
		local rimRadius = 0.56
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
			for segment = 0, 7 do
				local angle0 = segment * math.pi * 2 / 8
				local angle1 = (segment + 1) * math.pi * 2 / 8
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
			for spoke = 0, 5 do
				local angle0 = spoke * math.pi * 2 / 6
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

	local frontWheel = addWheel(
		"Wheel",
		forkLower,
		Vector3.new(0, -0.975, 0.3),
		Vector3.new(0, -0.225, 1.75),
		false
	)
	local rearWheel = addWheel(
		"Wheel",
		swingarm,
		Vector3.new(0, -0.645, -1.25),
		Vector3.new(0, -0.225, -1.75),
		true
	)

	for _, side in ipairs({-1, 1}) do
		local x = side * 0.24
		makeBeam(model, root, "FrameDowntube", Vector3.new(x, 1.55, 0.94), Vector3.new(x, 0.36, 0.5), 0.065, black, Enum.Material.Metal)
		makeBeam(model, root, "EngineCradle", Vector3.new(x, 0.36, 0.5), Vector3.new(x, 0.38, -0.48), 0.055, black, Enum.Material.Metal)
		makeBeam(model, root, "RearFrameRail", Vector3.new(x, 0.46, -0.52), Vector3.new(x, 1.28, -1.02), 0.06, black, Enum.Material.Metal)
		makeBeam(model, root, "SeatRail", Vector3.new(x, 1.28, -1.02), Vector3.new(x, 1.27, -1.62), 0.045, black, Enum.Material.Metal)
		makeBeam(model, steeringHead, "UpperForkTube", Vector3.new(x * 0.82, 0.42, -0.22), Vector3.new(x * 0.82, -0.58, 0.12), 0.06, chrome, Enum.Material.Metal)
		makeBeam(model, forkLower, "LowerForkTube", Vector3.new(x * 0.82, 0.24, -0.16), Vector3.new(x * 0.72, -0.96, 0.28), 0.075, silver, Enum.Material.Metal)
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
		Vector3.new(0.92, 0.46, 1.52),
		CFrame.new(0, 1.47, 0.0) * CFrame.Angles(math.rad(-5), 0, 0),
		red,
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
			CFrame.new(side * 0.41, 1.4, 0.0) * CFrame.Angles(0, 0, math.rad(side * 8)),
			black,
			Enum.Material.Rubber,
			Enum.PartType.Ball
		)
		makeBeam(
			model,
			root,
			"TankPinstripe",
			Vector3.new(side * 0.405, 1.47, 0.31),
			Vector3.new(side * 0.405, 1.44, -0.25),
			0.012,
			cream,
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
	for fin = 0, 4 do
		makeBeam(
			model,
			root,
			"CylinderCoolingFin",
			Vector3.new(-0.23, 0.78 + fin * 0.07, 0.2),
			Vector3.new(0.23, 0.78 + fin * 0.07, 0.2),
			0.022,
			silver,
			Enum.Material.Metal
		)
	end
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

	makeBeam(model, root, "ExhaustHeader", Vector3.new(0.12, 0.76, 0.34), Vector3.new(0.37, 0.56, 0.18), 0.055, chrome, Enum.Material.Metal)
	makeBeam(model, root, "ExhaustFrontPipe", Vector3.new(0.37, 0.56, 0.18), Vector3.new(0.43, 0.48, -0.32), 0.065, chrome, Enum.Material.Metal)
	makeLocalPart(
		model,
		root,
		"ExhaustMuffler",
		Vector3.new(1.44, 0.22, 0.22),
		CFrame.new(0.43, 0.49, -1.08) * CFrame.Angles(0, math.pi / 2, 0),
		silver,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	makeLocalPart(
		model,
		root,
		"ExhaustEnd",
		Vector3.new(0.12, 0.15, 0.15),
		CFrame.new(0.43, 0.49, -1.88) * CFrame.Angles(0, math.pi / 2, 0),
		black,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	makeBeam(model, root, "ExhaustMount", Vector3.new(0.35, 0.7, -0.62), Vector3.new(0.45, 0.62, -0.72), 0.025, black, Enum.Material.Metal)

	for _, side in ipairs({-1, 1}) do
		makeLocalPart(
			model,
			root,
			"SideCover",
			Vector3.new(0.08, 0.46, 0.65),
			CFrame.new(side * 0.29, 1.03, -0.48) * CFrame.Angles(0, math.rad(side * 4), math.rad(side * 8)),
			darkRed,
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
		local segments = 8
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
				Vector3.new(0.4, 0.045, (point1 - point0).Magnitude + 0.035),
				CFrame.fromMatrix(middle, xAxis, radial, zAxis),
				color,
				Enum.Material.SmoothPlastic,
				Enum.PartType.Block
			)
		end
	end

	addFender(forkLower, Vector3.new(0, -0.975, 0.3), red, "FrontMudguard")
	addFender(root, Vector3.new(0, -0.225, -1.75), red, "RearMudguard")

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
		Enum.PartType.Ball
	)
	local headlightLens = makeLocalPart(
		model,
		steeringHead,
		"HeadlightLens",
		Vector3.new(0.07, 0.37, 0.37),
		CFrame.new(0, 0.25, 0.34) * CFrame.Angles(0, -math.pi / 2, 0),
		cream,
		Enum.Material.Glass,
		Enum.PartType.Cylinder
	)
	local headlight = Instance.new("SpotLight")
	headlight.Name = "Headlight"
	headlight.Face = Enum.NormalId.Right
	headlight.Range = 34
	headlight.Angle = 85
	headlight.Brightness = 1.2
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

	local seat = Instance.new("VehicleSeat")
	seat.Name = "RiderSeat"
	seat.Size = Vector3.new(0.8, 0.3, 0.8)
	seat.CFrame = spawnCFrame * CFrame.new(0, 1.55, -0.75) * CFrame.Angles(0, math.pi, 0)
	seat.Transparency = 1
	seat.CanCollide = false
	seat.CanTouch = false
	seat.Massless = true
	seat.MaxSpeed = 0
	seat.Torque = 0
	seat.Parent = model
	weldTo(root, seat)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "MountMoped"
	prompt.ActionText = "Mount"
	prompt.ObjectText = "Delta moped"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0.2
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = root

	local forceAttachment = Instance.new("Attachment")
	forceAttachment.Name = "DriveAttachment"
	forceAttachment.Parent = root
	local force = Instance.new("VectorForce")
	force.Name = "DriveForce"
	force.Attachment0 = forceAttachment
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	force.Force = Vector3.zero
	force.Parent = root
	local alignAttachment = Instance.new("Attachment")
	alignAttachment.Name = "BalanceAttachment"
	alignAttachment.Parent = root
	local balance = Instance.new("AlignOrientation")
	balance.Name = "UprightBalance"
	balance.Attachment0 = alignAttachment
	balance.Mode = Enum.OrientationAlignmentMode.OneAttachment
	balance.MaxTorque = 35000
	balance.Responsiveness = 16
	balance.CFrame = spawnCFrame.Rotation
	balance.Parent = root

	model:PivotTo(spawnCFrame)
	model.Parent = Workspace
	root:SetNetworkOwner(nil)

	prompt.Triggered:Connect(function(player)
		if seat.Occupant or not player.Character then return end
		local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
		if not humanoid then return end
		seat:Sit(humanoid)
	end)
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local occupant = seat.Occupant
		prompt.Enabled = occupant == nil
		root:SetNetworkOwner(
			if occupant
				then Players:GetPlayerFromCharacter(occupant.Parent)
				else nil
		)
		if not occupant then
			model:SetAttribute("EngineRunning", false)
			model:SetAttribute("EngineRPM", 0)
			model:SetAttribute("Gear", 0)
			force.Force = Vector3.zero
		end
	end)

	return model
end

function DeltaRuntime.start(spawnCFrame: CFrame?)
	local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
	local controlRemote = remotes:FindFirstChild("DeltaControl") or Instance.new("RemoteEvent")
	controlRemote.Name = "DeltaControl"
	controlRemote.Parent = remotes

	local vehicle = createMoped(spawnCFrame or CFrame.new(-20, 1, 110))
	local seat = vehicle:FindFirstChild("RiderSeat") :: VehicleSeat
	local root = vehicle.PrimaryPart :: BasePart
	local force = root:FindFirstChild("DriveForce") :: VectorForce
	local balance = root:FindFirstChild("UprightBalance") :: AlignOrientation
	local steering = root:FindFirstChild("SteeringHinge") :: HingeConstraint
	local headlight = vehicle:FindFirstChild("Headlight", true) :: SpotLight
	local brakeLight = vehicle:FindFirstChild("BrakeLight", true) :: PointLight
	local state: EngineModel.State = { rpm = 0, running = false }
	local input = { throttle = 0, steer = 0, clutch = false }
	local gear = 0
	local ignitionEnabled = false
	local lastCommand: { [Player]: number } = {}
	local lastInputAt = 0
	local targetYaw = root.Orientation.Y

	Players.PlayerRemoving:Connect(function(player)
		lastCommand[player] = nil
	end)

	controlRemote.OnServerEvent:Connect(function(player, action, value)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid or seat.Occupant ~= humanoid then return end
		if action == "engine" then
			if not state.running then
				ignitionEnabled = true
				state = { rpm = 0, running = false }
				local started = false
				for _ = 1, 60 do
					local result = engine.step(state, {
						throttle = 0, fuelAvailable = true, ignitionEnabled = true,
						starterTorqueNm = 8, drivetrainTorqueNm = 0,
						deltaTimeSeconds = 1 / 60,
					})
					state = result.state
					started = started or result.started
				end
				if not started then
					ignitionEnabled = false
					state = { rpm = 0, running = false }
				end
			else
				ignitionEnabled = false
				state = { rpm = 0, running = false }
			end
			vehicle:SetAttribute("EngineRunning", state.running)
			vehicle:SetAttribute("EngineRPM", state.rpm)
		elseif action == "input" and typeof(value) == "table" then
			local now = os.clock()
			if now - (lastCommand[player] or 0) < 1 / 20 then return end
			lastCommand[player] = now
			input.throttle = readAxis(value.throttle)
			input.steer = readAxis(value.steer)
			input.clutch = value.clutch == true
			lastInputAt = now
		elseif action == "shift" and typeof(value) == "table" then
			local direction = tonumber(value.direction)
			if (direction ~= -1 and direction ~= 1) or value.clutch ~= true then return end
			input.clutch = true
			gear = math.clamp(gear + direction, 0, 2)
			vehicle:SetAttribute("Gear", gear)
		elseif action == "dismount" then
			local humanoid = seat.Occupant
			if humanoid then humanoid.Sit = false end
		end
	end)

	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		if not seat.Occupant then
			ignitionEnabled = false
			gear = 0
			input = { throttle = 0, steer = 0, clutch = false }
			lastInputAt = 0
			vehicle:SetAttribute("Gear", gear)
		end
	end)

	RunService.Heartbeat:Connect(function(dt)
		local occupant = seat.Occupant
		headlight.Enabled = occupant ~= nil and vehicle:GetAttribute("EngineRunning") == true
		if not occupant then
			brakeLight.Enabled = false
			steering.TargetAngle = 0
			balance.CFrame = CFrame.fromOrientation(0, math.rad(targetYaw), 0)
			return
		end
		if os.clock() - lastInputAt > 0.35 then
			input.throttle = 0
			input.steer = 0
			input.clutch = false
		end

		local deltaTime = math.clamp(dt, 1 / 240, 1 / 20)
		local velocity = root.AssemblyLinearVelocity
		local forward = root.CFrame:VectorToWorldSpace(Vector3.new(0, 0, 1))
		local forwardSpeed = velocity:Dot(forward)
		local braking = input.throttle * forwardSpeed < -0.5
		brakeLight.Enabled = braking
		-- Steering input describes the handlebar direction, independent of
		-- whether the moped is travelling forwards or backwards. Only the body
		-- yaw response reverses with travel direction below.
		steering.TargetAngle = -input.steer * 28
		local ratio = gearRatios[gear]
		local clutchEngaged = ratio ~= nil and not input.clutch and not braking
		local engineThrottle = if state.running and not braking
			then math.abs(input.throttle)
			else 0
		local drivetrainTorque = 0

		if clutchEngaged then
			local baseResult = engine.step(state, {
				throttle = engineThrottle,
				fuelAvailable = true,
				ignitionEnabled = ignitionEnabled,
				starterTorqueNm = 0,
				drivetrainTorqueNm = 0,
				deltaTimeSeconds = deltaTime,
			})

			local engineRadiansPerSecond = Units.rpmToRadiansPerSecond(state.rpm)
			local gearboxInputRPM =
				math.abs(forwardSpeed) / wheelRadiusStuds
				* Units.RAD_PER_SECOND_TO_RPM
				* ratio
			local targetRadiansPerSecond =
				Units.rpmToRadiansPerSecond(gearboxInputRPM)
			local synchronizationAcceleration =
				(targetRadiansPerSecond - engineRadiansPerSecond)
				/ clutchSynchronizationSeconds
			local requestedTorque =
				baseResult.combustionTorqueNm
				- engineSpecification.frictionTorqueNm
				- engineSpecification.rotationalInertiaKgM2
					* synchronizationAcceleration
			local clutchResult = ClutchModel.calculate(
				clutchSpecification,
				{
					engagement = 1,
					conditionFactor = 1,
					requestedTorqueNm = requestedTorque,
					engineRPM = state.rpm,
					gearboxInputRPM = gearboxInputRPM,
				}
			)
			local transmittedTorque = clutchResult.transmittedTorqueNm
			if transmittedTorque > 0 then
				transmittedTorque = math.min(
					transmittedTorque,
					math.max(baseResult.netTorqueNm, 0)
				)
			end
			drivetrainTorque = transmittedTorque
		end

		local result = engine.step(state, {
			throttle = engineThrottle,
			fuelAvailable = true,
			ignitionEnabled = ignitionEnabled,
			starterTorqueNm = 0,
			drivetrainTorqueNm = drivetrainTorque,
			deltaTimeSeconds = deltaTime,
		})
		state = result.state
		if result.stalled then
			ignitionEnabled = false
			vehicle:SetAttribute("EngineRunning", false)
		end
		vehicle:SetAttribute("EngineRPM", math.floor(state.rpm))
		vehicle:SetAttribute("ClutchEngaged", clutchEngaged)

		local driveAcceleration = 0
		if state.running and clutchEngaged and ratio then
			local wheelTorqueDirection = -math.sign(forwardSpeed)
			if drivetrainTorque >= 0 then
				wheelTorqueDirection = if input.throttle ~= 0
					then math.sign(input.throttle)
					else math.sign(forwardSpeed)
			end
			driveAcceleration =
				math.abs(drivetrainTorque) * ratio
				/ wheelRadiusMeters / metersPerStud
				* wheelTorqueDirection / math.max(root.AssemblyMass, 1)
			if input.throttle < 0 and forwardSpeed <= 0.25 then
				local reverseSpeed = math.max(-forwardSpeed, 0)
				driveAcceleration *=
					0.35
					* math.clamp(
						1 - reverseSpeed / reverseSpeedLimitStudsPerSecond,
						0,
						1
					)
			end
		end

		local dragAcceleration =
			forwardSpeed * 0.06 + math.sign(forwardSpeed) * 0.15
		local brakeAcceleration = if braking
			then math.sign(forwardSpeed) * 5
			else 0
		force.Force = forward
			* (driveAcceleration - dragAcceleration - brakeAcceleration)
			* root.AssemblyMass

		local travelDirection = if math.abs(forwardSpeed) > 0.25 then math.sign(forwardSpeed) else 0
		local yawRate = input.steer * travelDirection * math.clamp(math.abs(forwardSpeed) / 12, 0, 1) * 0.3
		-- The bike faces +Z, so a right turn is a negative rotation about +Y.
		targetYaw -= math.deg(yawRate * dt)
		balance.CFrame = CFrame.fromOrientation(0, math.rad(targetYaw), 0)
		vehicle:SetAttribute(
			"SpeedKmh",
			math.floor(velocity.Magnitude * kilometersPerHourPerStudPerSecond + 0.5)
		)
		if not result.state.running then
			vehicle:SetAttribute("EngineRunning", false)
		end
	end)

	print("[SovietBikeDay] Delta moped spawned. Walk up and press E to mount.")
end

return table.freeze(DeltaRuntime)
