--!strict
-- Fine detail added on top of the basic vehicle build: controls, cables, stands, badges and trim.
-- Positions are in unscaled vehicle space; the bike faces +Z and the rider's right is -X.

local VehicleRoster = require(game:GetService("ReplicatedStorage").Shared.VehicleDefinitions.VehicleRoster)

export type Kit = {
	root: BasePart,
	steering: BasePart,
	forkLower: BasePart,
	swingarm: BasePart,
	beam: (parent: BasePart, name: string, from: Vector3, to: Vector3, radius: number, color: Color3, material: Enum.Material) -> BasePart,
	part: (parent: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?) -> BasePart,
}

local rgb = Color3.fromRGB
local silver = rgb(160, 164, 162)
local chrome = rgb(200, 203, 200)
local black = rgb(30, 30, 29)
local rubber = rgb(24, 23, 22)
local cream = rgb(226, 214, 176)
local red = rgb(158, 34, 28)
local amber = rgb(214, 128, 36)
local metal = Enum.Material.Metal
local smooth = Enum.Material.SmoothPlastic
local rubberMaterial = Enum.Material.Rubber

local VehicleDetails = {}

-- A cable or hose drawn through a list of points.
local function cable(kit: Kit, parent: BasePart, name: string, points: { Vector3 }, radius: number, color: Color3)
	for index = 1, #points - 1 do
		kit.beam(parent, name, points[index], points[index + 1], radius, color, smooth)
	end
end

local function label(part: BasePart, face: Enum.NormalId, text: string, color: Color3, background: Color3?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 120
	gui.LightInfluence = 1
	local textLabel = Instance.new("TextLabel")
	textLabel.Size = UDim2.fromScale(1, 1)
	textLabel.BackgroundTransparency = if background then 0 else 1
	textLabel.BackgroundColor3 = background or color
	textLabel.Text = text
	textLabel.TextColor3 = color
	textLabel.TextScaled = true
	textLabel.Font = Enum.Font.Oswald
	textLabel.Parent = gui
	gui.Parent = part
end

local function engineDetails(kit: Kit, spec: VehicleRoster.VehicleSpec)
	local root = kit.root
	if spec.engine == "single" then
		-- Broad cooling fins stacked along the leaning barrel.
		local base, tip = Vector3.new(0, 0.74, 0.22), Vector3.new(0, 1.08, 0.4)
		local axis = (tip - base).Unit
		local tilt = CFrame.Angles(math.atan2(axis.Z, axis.Y), 0, 0)
		for fin = 0, 6 do
			local width = 0.58 - math.abs(fin - 3) * 0.02
			kit.part(root, "CoolingPlate", Vector3.new(width, 0.022, 0.5), CFrame.new(base:Lerp(tip, fin / 6)) * tilt, silver, metal)
		end
		cable(kit, root, "PlugLead", { Vector3.new(0.08, 1.28, 0.42), Vector3.new(0.17, 1.38, 0.3), Vector3.new(0.08, 1.3, 0.05) }, 0.016, black)
	end
	-- Head bolts, case screws and covers
	for _, side in ipairs({ -1, 1 }) do
		for index = 0, 5 do
			local angle = index * math.pi / 3
			kit.part(root, "CaseScrew", Vector3.new(0.035, 0.045, 0.045),
				CFrame.new(side * 0.45, 0.54 + math.cos(angle) * 0.18, -0.08 + math.sin(angle) * 0.18), black, metal, Enum.PartType.Cylinder)
		end
		kit.part(root, "CoverBoss", Vector3.new(0.05, 0.17, 0.17), CFrame.new(side * 0.455, 0.54, -0.08), silver, metal, Enum.PartType.Cylinder)
	end
	kit.part(root, "AirFilterBox", Vector3.new(0.4, 0.3, 0.34), CFrame.new(0, 0.82, -0.7), black, metal)
	cable(kit, root, "IntakeHose", { Vector3.new(0, 0.74, -0.44), Vector3.new(0, 0.82, -0.56) }, 0.07, rubber)
	kit.part(root, "IgnitionCoil", Vector3.new(0.2, 0.12, 0.12), CFrame.new(0, 1.22, 0.02), black, smooth, Enum.PartType.Cylinder)
	cable(kit, root, "FuelHose", { Vector3.new(-0.18, 1.25, -0.25), Vector3.new(-0.24, 0.96, -0.36), Vector3.new(-0.1, 0.74, -0.38) }, 0.022, rgb(120, 84, 40))
	kit.part(root, "FuelTap", Vector3.new(0.1, 0.1, 0.1), CFrame.new(-0.18, 1.26, -0.25), chrome, metal, Enum.PartType.Ball)
	-- Kickstart lever (right) and gear lever (left)
	cable(kit, root, "KickStartArm", { Vector3.new(-0.44, 0.52, -0.3), Vector3.new(-0.56, 0.9, -0.52) }, 0.035, chrome)
	kit.beam(root, "KickStartPedal", Vector3.new(-0.56, 0.9, -0.52), Vector3.new(-0.74, 0.9, -0.52), 0.045, rubber, rubberMaterial)
	kit.beam(root, "GearLever", Vector3.new(0.45, 0.45, -0.1), Vector3.new(0.52, 0.42, 0.22), 0.025, chrome, metal)
	kit.beam(root, "GearLeverTip", Vector3.new(0.52, 0.42, 0.22), Vector3.new(0.66, 0.42, 0.22), 0.04, rubber, rubberMaterial)
	kit.beam(root, "BrakePedal", Vector3.new(-0.42, 0.28, -0.32), Vector3.new(-0.55, 0.28, 0.14), 0.028, black, metal)
	kit.part(root, "BrakePedalPad", Vector3.new(0.16, 0.06, 0.14), CFrame.new(-0.57, 0.29, 0.18), rubber, rubberMaterial)
	-- Exhaust clamps and heat-blued header collar
	for _, side in ipairs(if spec.exhausts == 2 then { -1, 1 } else { 1 }) do
		for _, z in ipairs({ -0.42, -1.1, -1.7 }) do
			kit.beam(root, "ExhaustClamp", Vector3.new(side * 0.43, 0.49, z), Vector3.new(side * 0.43, 0.49, z - 0.045), 0.128, chrome, metal)
		end
		kit.beam(root, "HeaderCollar", Vector3.new(side * 0.14, 0.75, 0.33), Vector3.new(side * 0.2, 0.71, 0.29), 0.08, rgb(110, 92, 84), metal)
	end
end

local function cockpitDetails(kit: Kit, spec: VehicleRoster.VehicleSpec)
	local steering = kit.steering
	for _, side in ipairs({ -1, 1 }) do
		kit.part(steering, "LeverClamp", Vector3.new(0.1, 0.13, 0.13), CFrame.new(side * 0.58, 0.38, -0.08), black, metal, Enum.PartType.Cylinder)
		cable(kit, steering, "HandLever", { Vector3.new(side * 0.58, 0.38, 0), Vector3.new(side * 0.68, 0.38, 0.09), Vector3.new(side * 0.88, 0.38, 0.05) }, 0.018, chrome)
		kit.part(steering, "GripEnd", Vector3.new(0.04, 0.15, 0.15), CFrame.new(side * 0.9, 0.4, -0.12), chrome, metal, Enum.PartType.Cylinder)
		cable(kit, steering, "ControlCable", { Vector3.new(side * 0.58, 0.36, 0.02), Vector3.new(side * 0.34, 0.56, 0.24), Vector3.new(side * 0.2, 0.18, 0.2), Vector3.new(side * 0.16, -0.24, 0.1) }, 0.012, black)
		kit.part(steering, "HeadlightBracket", Vector3.new(0.06, 0.09, 0.28), CFrame.new(side * 0.27, 0.22, 0.04), black, metal)
	end
	-- Speedometer face with a needle, plus warning lamps
	kit.part(steering, "DialFace", Vector3.new(0.012, 0.17, 0.17), CFrame.new(0, 0.565, 0.08) * CFrame.Angles(0, 0, math.pi / 2), cream, smooth, Enum.PartType.Cylinder)
	kit.beam(steering, "DialNeedle", Vector3.new(0, 0.575, 0.08), Vector3.new(0.05, 0.575, 0.13), 0.006, red, smooth)
	kit.part(steering, "NeutralLamp", Vector3.new(0.05, 0.05, 0.05), CFrame.new(0.15, 0.5, 0.09), rgb(70, 160, 80), Enum.Material.Glass, Enum.PartType.Ball)
	kit.part(steering, "IgnitionKey", Vector3.new(0.025, 0.07, 0.06), CFrame.new(-0.14, 0.51, 0.1), chrome, metal)
	-- Headlight peak, horn and the front reflectors
	kit.part(steering, "HeadlightPeak", Vector3.new(0.4, 0.045, 0.14), CFrame.new(0, 0.485, 0.34) * CFrame.Angles(math.rad(12), 0, 0), chrome, metal)
	kit.part(steering, "Horn", Vector3.new(0.09, 0.24, 0.24), CFrame.new(0, -0.14, 0.14) * CFrame.Angles(0, -math.pi / 2, 0), black, metal, Enum.PartType.Cylinder)
	kit.part(steering, "HornCap", Vector3.new(0.04, 0.1, 0.1), CFrame.new(0, -0.14, 0.2) * CFrame.Angles(0, -math.pi / 2, 0), chrome, metal, Enum.PartType.Cylinder)
	if spec.engine == "boxer" then
		kit.part(steering, "Windshield", Vector3.new(0.76, 0.46, 0.03), CFrame.new(0, 0.82, 0.22) * CFrame.Angles(math.rad(-24), 0, 0), rgb(190, 215, 220), Enum.Material.Glass).Transparency = 0.6
	end
end

local function bodyDetails(kit: Kit, spec: VehicleRoster.VehicleSpec)
	local root = kit.root
	local tank = spec.tank
	-- Brand lettering on both sides of the tank
	local brand = string.upper(string.match(spec.name, "^%S+") or spec.name)
	for _, side in ipairs({ -1, 1 }) do
		local plate = kit.part(root, "TankLettering", Vector3.new(0.012, 0.15, 0.6), CFrame.new(side * (tank.X / 2 + 0.014), 1.55, 0.1), cream, smooth)
		plate.Transparency = 1
		label(plate, if side > 0 then Enum.NormalId.Right else Enum.NormalId.Left, brand, cream)
		-- Toolbox lock, side-cover screws and frame gussets
		kit.part(root, "ToolboxLock", Vector3.new(0.03, 0.075, 0.075), CFrame.new(side * 0.345, 1.06, -0.5), chrome, metal, Enum.PartType.Cylinder)
		kit.part(root, "FrameGusset", Vector3.new(0.05, 0.22, 0.22), CFrame.new(side * 0.22, 0.52, 0.47) * CFrame.Angles(math.rad(35), 0, 0), black, metal)
		-- Rear fender stays and indicator stalks
		kit.beam(root, "FenderStay", Vector3.new(side * 0.22, 0.95, -1.9), Vector3.new(side * 0.2, 0.44, -2.25), 0.022, black, metal)
		kit.beam(root, "IndicatorStalk", Vector3.new(side * 0.1, 1.13, -1.96), Vector3.new(side * 0.34, 1.13, -1.96), 0.022, chrome, metal)
		kit.part(root, "SideReflector", Vector3.new(0.02, 0.1, 0.14), CFrame.new(side * 0.2, 0.98, -1.98), amber, Enum.Material.Glass)
		kit.beam(kit.forkLower, "FrontFenderStay", Vector3.new(side * 0.2, -0.62, 0.15), Vector3.new(side * 0.17, -0.5, 0.82), 0.018, chrome, metal)
	end
	kit.part(root, "FuelCapCollar", Vector3.new(0.03, 0.2, 0.2), CFrame.new(0, 1.47 + tank.Y / 2 + 0.01, -0.08) * CFrame.Angles(0, 0, math.pi / 2), chrome, metal, Enum.PartType.Cylinder)
	kit.part(root, "FuelCapTop", Vector3.new(0.07, 0.12, 0.12), CFrame.new(0, 1.47 + tank.Y / 2 + 0.05, -0.08) * CFrame.Angles(0, 0, math.pi / 2), chrome, metal, Enum.PartType.Cylinder)
	-- Seat seams and strap
	for index = 0, 4 do
		local z = -0.5 - index * 0.19
		kit.beam(root, "SeatSeam", Vector3.new(-0.22, 1.445, z), Vector3.new(0.22, 1.445, z), 0.008, black, smooth)
	end
	kit.beam(root, "SeatStrap", Vector3.new(-0.37, 1.37, -1.12), Vector3.new(0.37, 1.37, -1.12), 0.028, black, smooth)
	-- Tail lamp bracket, plate with a number and a rubber mudflap
	kit.part(root, "TailLampBase", Vector3.new(0.34, 0.26, 0.07), CFrame.new(0, 1.3, -1.96), chrome, metal)
	local plate = kit.part(root, "PlateFace", Vector3.new(0.38, 0.24, 0.012), CFrame.new(0, 1.02, -2.048) * CFrame.Angles(math.rad(-8), 0, 0), rgb(232, 232, 224), smooth)
	local number = 0
	for index = 1, #spec.id do
		number = (number * 31 + string.byte(spec.id, index)) % 9000
	end
	label(plate, Enum.NormalId.Front, string.format("LTU\n%04d", number + 1000), black, rgb(232, 232, 224))
	kit.part(root, "Mudflap", Vector3.new(0.34, 0.3, 0.035), CFrame.new(0, -0.62, -2.55) * CFrame.Angles(math.rad(14), 0, 0), rubber, rubberMaterial)
	kit.part(kit.forkLower, "FrontMudflap", Vector3.new(0.32, 0.24, 0.035), CFrame.new(0, -1.34, 1.1) * CFrame.Angles(math.rad(-14), 0, 0), rubber, rubberMaterial)
	kit.part(kit.forkLower, "FenderCrest", Vector3.new(0.06, 0.08, 0.26), CFrame.new(0, -0.1, 0.38), chrome, metal)
	kit.beam(kit.swingarm, "AxleBolt", Vector3.new(-0.3, -0.645, -1.25), Vector3.new(0.3, -0.645, -1.25), 0.05, chrome, metal)
	kit.beam(kit.forkLower, "FrontAxle", Vector3.new(-0.28, -0.975, 0.3), Vector3.new(0.28, -0.975, 0.3), 0.05, chrome, metal)
end

local function wheelDetails(kit: Kit, wheel: BasePart)
	-- Tread blocks, whitewall-free sidewall ribs and a valve stem
	for index = 0, 23 do
		local angle = index * math.pi * 2 / 24
		kit.part(wheel, "TreadBlock", Vector3.new(0.17, 0.035, 0.085),
			CFrame.Angles(angle, 0, 0) * CFrame.new((if index % 2 == 0 then 0.025 else -0.025), 0.777, 0), black, rubberMaterial)
	end
	kit.beam(wheel, "ValveStem", Vector3.new(0, 0.53, 0), Vector3.new(0, 0.44, 0), 0.018, chrome, metal)
	kit.beam(wheel, "BrakeTorqueArm", Vector3.new(0.19, 0, 0), Vector3.new(0.19, 0.2, 0.1), 0.02, silver, metal)
end

-- A side stand that is only down while nobody is riding.
local function stand(kit: Kit, model: Model, seat: VehicleSeat)
	local parts = {
		kit.beam(kit.root, "SideStand", Vector3.new(0.28, 0.34, -0.3), Vector3.new(0.7, -0.94, -0.48), 0.04, black, metal),
		kit.part(kit.root, "SideStandFoot", Vector3.new(0.18, 0.05, 0.18), CFrame.new(0.71, -0.96, -0.48), black, metal),
	}
	local function update()
		for _, standPart in ipairs(parts) do
			standPart.Transparency = if seat.Occupant then 1 else 0
		end
	end
	seat:GetPropertyChangedSignal("Occupant"):Connect(update)
	update()
end

function VehicleDetails.add(kit: Kit, spec: VehicleRoster.VehicleSpec, model: Model, seat: VehicleSeat)
	engineDetails(kit, spec)
	cockpitDetails(kit, spec)
	bodyDetails(kit, spec)
	for _, child in ipairs(model:GetChildren()) do
		if child:IsA("BasePart") and child.Name == "Wheel" then
			wheelDetails(kit, child)
		end
	end
	if not spec.sidecar then
		stand(kit, model, seat)
	end
	-- Gloss on paintwork and plated parts
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("BasePart") then
			if descendant.Color == spec.paint then
				descendant.Reflectance = 0.1
			elseif descendant.Material == metal and descendant.Color.R > 0.7 then
				descendant.Reflectance = 0.22
			end
		end
	end
end

return table.freeze(VehicleDetails)
