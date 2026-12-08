--!strict
-- The bike's own switches, built as real parts you can see and click: the ignition key, the fuel tap,
-- the choke lever, the kickstarter and (on rigs that have one) the electric starter button.
-- Each part moves to show its state, so you can read the bike at a glance.
-- Positions are in unscaled vehicle space; the bike faces +Z and the rider's right is -X.

local RunService = game:GetService("RunService")

local VehicleRoster = require(game:GetService("ReplicatedStorage").Shared.VehicleDefinitions.VehicleRoster)

export type Controls = {
	kick: () -> (), -- swing the kick lever through one stroke
	hasElectricStart: boolean,
}

-- Called with the player who clicked and the action: "ignition", "fuel", "choke", "kick" or "engine".
export type Operate = (player: Player, action: string) -> ()

local BikeControls = {}

local rgb = Color3.fromRGB
local chrome = rgb(200, 203, 200)
local black = rgb(30, 30, 29)
local rubber = rgb(24, 23, 22)
local red = rgb(176, 42, 34)
local metal = Enum.Material.Metal
local smooth = Enum.Material.SmoothPlastic

local CLICK_DISTANCE = 18

type Mover = { joint: Motor6D, base: CFrame, axis: Vector3, angle: number, target: number, speed: number }

function BikeControls.build(
	model: Model,
	spec: VehicleRoster.VehicleSpec,
	root: BasePart,
	steering: BasePart,
	operate: Operate
): Controls
	local scale = spec.scale
	local movers: { Mover } = {}

	local function newPart(name: string, size: Vector3, frame: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = frame
		part.Color = color
		part.Material = material
		part.Shape = shape or Enum.PartType.Block
		part.Anchored = false
		part.CanCollide = false
		part.CanTouch = false
		part.Massless = true
		part.Parent = model
		return part
	end

	local function weld(first: BasePart, second: BasePart)
		local joint = Instance.new("WeldConstraint")
		joint.Part0 = first
		joint.Part1 = second
		joint.Parent = second
	end

	-- A part fixed to `parent` (or to a lever pivot), placed in that part's own unscaled space.
	local function attach(
		parent: BasePart, name: string, size: Vector3, position: Vector3, rotation: CFrame?,
		color: Color3, material: Enum.Material, shape: Enum.PartType?
	): Part
		local frame = parent.CFrame * CFrame.new(position * scale) * (rotation or CFrame.identity)
		local part = newPart(name, size * scale, frame, color, material, shape)
		weld(parent, part)
		return part
	end

	local function attachBeam(
		parent: BasePart, name: string, from: Vector3, to: Vector3, radius: number, color: Color3, material: Enum.Material
	): Part
		local delta = to - from
		local axis = delta.Unit
		local up = Vector3.yAxis - axis * axis:Dot(Vector3.yAxis)
		if up.Magnitude < 0.05 then
			up = Vector3.zAxis - axis * axis:Dot(Vector3.zAxis)
		end
		up = up.Unit
		local frame = parent.CFrame * CFrame.fromMatrix((from + to) * 0.5 * scale, axis, up, axis:Cross(up).Unit)
		local part = newPart(name, Vector3.new(delta.Magnitude, radius * 2, radius * 2) * scale, frame, color, material, Enum.PartType.Cylinder)
		weld(parent, part)
		return part
	end

	-- A hinge: an invisible part on a Motor6D, with the lever parts welded to it.
	local function makePivot(parent: BasePart, name: string, position: Vector3, axis: Vector3, speed: number): (Part, Mover)
		local pivot = newPart(name, Vector3.one * 0.05 * scale, parent.CFrame * CFrame.new(position * scale), black, metal)
		pivot.Transparency = 1
		local joint = Instance.new("Motor6D")
		joint.Name = name .. "Joint"
		joint.Part0 = parent
		joint.Part1 = pivot
		joint.C0 = parent.CFrame:ToObjectSpace(pivot.CFrame)
		joint.Parent = parent
		local mover: Mover = { joint = joint, base = joint.C0, axis = axis, angle = 0, target = 0, speed = speed }
		table.insert(movers, mover)
		return pivot, mover
	end

	-- An invisible, generously sized target that sends a click to `operate`.
	local function makeClickable(parent: BasePart, name: string, position: Vector3, size: Vector3, action: string)
		local hitbox = attach(parent, name, size, position, nil, black, smooth)
		hitbox.Transparency = 1
		local detector = Instance.new("ClickDetector")
		detector.MaxActivationDistance = CLICK_DISTANCE
		detector.Parent = hitbox
		detector.MouseClick:Connect(function(player)
			operate(player, action)
		end)
	end

	-- Parts of the stock detailing that these controls replace.
	for _, child in ipairs(model:GetChildren()) do
		if child.Name == "KickStartArm" or child.Name == "KickStartPedal" or child.Name == "IgnitionKey" or child.Name == "FuelTap" then
			child:Destroy()
		end
	end

	-- ===== Ignition switch, on the top panel by the speedometer =====
	attach(steering, "IgnitionHousing", Vector3.new(0.05, 0.13, 0.13), Vector3.new(-0.17, 0.52, 0.1), CFrame.Angles(0, 0, math.pi / 2), black, metal, Enum.PartType.Cylinder)
	local ignitionPivot, ignitionMover = makePivot(steering, "IgnitionKeyPivot", Vector3.new(-0.17, 0.55, 0.1), Vector3.yAxis, 9)
	attach(ignitionPivot, "IgnitionKeyBlade", Vector3.new(0.02, 0.025, 0.1), Vector3.new(0, 0.005, 0.05), nil, chrome, metal)
	attach(ignitionPivot, "IgnitionKeyHead", Vector3.new(0.065, 0.065, 0.065), Vector3.new(0, 0.005, 0.115), nil, black, smooth, Enum.PartType.Ball)
	makeClickable(ignitionPivot, "IgnitionClick", Vector3.new(0, 0.03, 0.06), Vector3.new(0.3, 0.22, 0.3), "ignition")

	-- ===== Fuel tap, under the left of the tank. Lever down = shut, lever forward = open =====
	attach(root, "FuelTapBody", Vector3.new(0.12, 0.075, 0.075), Vector3.new(0.2, 1.2, 0.28), nil, chrome, metal, Enum.PartType.Cylinder)
	local fuelPivot, fuelMover = makePivot(root, "FuelTapPivot", Vector3.new(0.26, 1.2, 0.28), Vector3.xAxis, 9)
	attachBeam(fuelPivot, "FuelTapLever", Vector3.new(0, 0, 0), Vector3.new(0, -0.15, 0), 0.02, chrome, metal)
	attach(fuelPivot, "FuelTapKnob", Vector3.new(0.09, 0.09, 0.09), Vector3.new(0, -0.17, 0), nil, red, smooth, Enum.PartType.Ball)
	makeClickable(fuelPivot, "FuelTapClick", Vector3.new(0, -0.1, 0.05), Vector3.new(0.3, 0.4, 0.4), "fuel")

	-- ===== Choke lever on the carburettor. Down = pushed in, raised = pulled out =====
	local chokePivot, chokeMover = makePivot(root, "ChokePivot", Vector3.new(0.13, 0.8, -0.37), Vector3.zAxis, 9)
	attachBeam(chokePivot, "ChokeLever", Vector3.new(0, 0, 0), Vector3.new(0.2, 0, 0), 0.018, chrome, metal)
	attach(chokePivot, "ChokeKnob", Vector3.new(0.075, 0.075, 0.075), Vector3.new(0.23, 0, 0), nil, red, smooth, Enum.PartType.Ball)
	makeClickable(chokePivot, "ChokeClick", Vector3.new(0.15, 0.05, 0), Vector3.new(0.45, 0.4, 0.4), "choke")

	-- ===== Kickstarter on the rider's right of the engine =====
	local kickPivot, kickMover = makePivot(root, "KickStartPivot", Vector3.new(-0.46, 0.46, -0.28), Vector3.xAxis, 7)
	attach(kickPivot, "KickStartBoss", Vector3.new(0.09, 0.13, 0.13), Vector3.new(-0.02, 0, 0), nil, chrome, metal, Enum.PartType.Cylinder)
	attachBeam(kickPivot, "KickStartShaft", Vector3.new(0, 0, 0), Vector3.new(-0.1, 0, 0), 0.03, chrome, metal)
	attachBeam(kickPivot, "KickStartArm", Vector3.new(-0.1, 0, 0), Vector3.new(-0.1, 0.42, -0.28), 0.032, chrome, metal)
	attachBeam(kickPivot, "KickStartPedal", Vector3.new(-0.1, 0.42, -0.28), Vector3.new(-0.32, 0.42, -0.28), 0.05, rubber, Enum.Material.Rubber)
	makeClickable(kickPivot, "KickStartClick", Vector3.new(-0.2, 0.4, -0.26), Vector3.new(0.5, 0.35, 0.35), "kick")

	-- ===== Starter button, only on rigs with an electric starter =====
	local electric = spec.sidecar
	if electric then
		attach(steering, "StarterButtonBase", Vector3.new(0.09, 0.06, 0.09), Vector3.new(-0.45, 0.41, -0.02), CFrame.Angles(0, 0, math.pi / 2), black, metal, Enum.PartType.Cylinder)
		attach(steering, "StarterButton", Vector3.new(0.07, 0.07, 0.07), Vector3.new(-0.45, 0.45, -0.02), nil, red, smooth, Enum.PartType.Ball)
		makeClickable(steering, "StarterButtonClick", Vector3.new(-0.45, 0.45, -0.02), Vector3.new(0.25, 0.22, 0.25), "engine")
	end

	-- ===== Follow the bike's switch attributes =====
	local function follow(attribute: string, mover: Mover, onAngle: number)
		local function update()
			mover.target = if model:GetAttribute(attribute) == true then onAngle else 0
		end
		model:GetAttributeChangedSignal(attribute):Connect(update)
		update()
	end
	follow("Ignition", ignitionMover, math.rad(-80))
	follow("FuelTap", fuelMover, math.rad(-90))
	follow("Choke", chokeMover, math.rad(55))

	local heartbeat = RunService.Heartbeat:Connect(function(dt)
		for _, mover in ipairs(movers) do
			if mover.angle ~= mover.target then
				local step = mover.speed * dt
				if math.abs(mover.target - mover.angle) <= step then
					mover.angle = mover.target
				else
					mover.angle += math.sign(mover.target - mover.angle) * step
				end
				mover.joint.C0 = mover.base * CFrame.fromAxisAngle(mover.axis, mover.angle)
			end
		end
	end)
	model.Destroying:Once(function()
		heartbeat:Disconnect()
	end)

	local kicking = false
	local function kick()
		if kicking then
			return
		end
		kicking = true
		kickMover.speed = 9
		kickMover.target = math.rad(-105)
		task.delay(0.35, function()
			kickMover.speed = 5
			kickMover.target = 0
			task.delay(0.3, function()
				kicking = false
			end)
		end)
	end

	return { kick = kick, hasElectricStart = electric }
end

return table.freeze(BikeControls)
