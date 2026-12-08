--!strict
-- Shows the fitted parts on the bike. Every upgrade slot changes what you can see: a bigger cylinder
-- gets a fatter barrel and more fins, a better carburettor gets bigger, an air filter and a real
-- exhaust replace the stock ones, and so on. Call apply again whenever the fitted parts change.
-- Positions are in unscaled vehicle space; the bike faces +Z and the rider's right is -X.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Upgrades = require(ReplicatedStorage.Shared.Progression.Upgrades)
local VehicleRoster = require(ReplicatedStorage.Shared.VehicleDefinitions.VehicleRoster)

local PartModels = {}

export type Tuning = { [string]: number }

local rgb = Color3.fromRGB
local chrome = rgb(200, 203, 200)
local black = rgb(30, 30, 29)
local metal = Enum.Material.Metal
local smooth = Enum.Material.SmoothPlastic

local FOLDER = "FittedParts"

-- Puts back anything an earlier apply changed on the stock parts.
local function restore(model: Model)
	local old = model:FindFirstChild(FOLDER)
	if old then
		old:Destroy()
	end
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("BasePart") then
			local size = descendant:GetAttribute("FitOrigSize")
			if typeof(size) == "Vector3" then
				descendant.Size = size
			end
			local color = descendant:GetAttribute("FitOrigColor")
			if typeof(color) == "Color3" then
				descendant.Color = color
			end
			local transparency = descendant:GetAttribute("FitOrigTransparency")
			if type(transparency) == "number" then
				descendant.Transparency = transparency
			end
			descendant:SetAttribute("FitOrigSize", nil)
			descendant:SetAttribute("FitOrigColor", nil)
			descendant:SetAttribute("FitOrigTransparency", nil)
		end
	end
end

local function remember(part: BasePart)
	if part:GetAttribute("FitOrigSize") == nil then
		part:SetAttribute("FitOrigSize", part.Size)
		part:SetAttribute("FitOrigColor", part.Color)
		part:SetAttribute("FitOrigTransparency", part.Transparency)
	end
end

local function resize(part: BasePart, size: Vector3)
	remember(part)
	part.Size = size
end

local function recolor(part: BasePart, color: Color3)
	remember(part)
	part.Color = color
end

local function hide(part: BasePart)
	remember(part)
	part.Transparency = 1
end

function PartModels.apply(model: Model, spec: VehicleRoster.VehicleSpec, tuning: Tuning)
	local root = model.PrimaryPart
	if not root then
		return
	end
	restore(model)

	local scale = spec.scale
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Parent = model

	local byName: { [string]: { BasePart } } = {}
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("BasePart") and not descendant:IsDescendantOf(folder) then
			local list = byName[descendant.Name] or {}
			list[#list + 1] = descendant
			byName[descendant.Name] = list
		end
	end
	local function each(name: string, action: (BasePart) -> ())
		for _, part in ipairs(byName[name] or {}) do
			action(part)
		end
	end

	-- A new part fixed to the frame, placed in the bike's unscaled space.
	local function build(
		name: string, size: Vector3, position: Vector3, rotation: CFrame?, color: Color3, material: Enum.Material, shape: Enum.PartType?
	): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size * scale
		part.CFrame = root.CFrame * CFrame.new(position * scale) * (rotation or CFrame.identity)
		part.Color = color
		part.Material = material
		part.Shape = shape or Enum.PartType.Block
		part.Anchored = false
		part.CanCollide = false
		part.CanTouch = false
		part.Massless = true
		part.Parent = folder
		local joint = Instance.new("WeldConstraint")
		joint.Part0 = root
		joint.Part1 = part
		joint.Parent = part
		return part
	end

	local function beam(name: string, from: Vector3, to: Vector3, radius: number, color: Color3, material: Enum.Material): Part
		local delta = to - from
		local axis = delta.Unit
		local up = Vector3.yAxis - axis * axis:Dot(Vector3.yAxis)
		if up.Magnitude < 0.05 then
			up = Vector3.zAxis - axis * axis:Dot(Vector3.zAxis)
		end
		up = up.Unit
		local frame = CFrame.fromMatrix((from + to) * 0.5, axis, up, axis:Cross(up).Unit)
		return build(name, Vector3.new(delta.Magnitude, radius * 2, radius * 2), frame.Position, frame.Rotation, color, material, Enum.PartType.Cylinder)
	end

	local alongZ = CFrame.Angles(0, math.pi / 2, 0)
	-- A short disc or tube lying along the bike (Z), centred at (x, y, z).
	local function ring(name: string, x: number, y: number, z: number, radius: number, length: number, color: Color3, material: Enum.Material): Part
		return build(name, Vector3.new(length, radius * 2, radius * 2), Vector3.new(x, y, z), alongZ, color, material, Enum.PartType.Cylinder)
	end

	local function tier(id: string): number
		return math.clamp(tuning[id] or 0, 0, 3)
	end

	-- ===== Cylinder kit: bigger bore, more fins, darker head =====
	local cylinder = tier("cylinder")
	if cylinder > 0 then
		local stock = spec.displacementCc
		local radiusFactor = math.sqrt(Upgrades.cylinderCc(Upgrades.kitSizes(spec.id, spec.category, stock), stock, cylinder) / stock)
		local headColors = { rgb(176, 180, 178), rgb(92, 96, 100), rgb(34, 36, 38) }
		each("CylinderBarrel", function(part)
			resize(part, Vector3.new(part.Size.X, part.Size.Y * radiusFactor, part.Size.Z * radiusFactor))
			if cylinder >= 2 then
				recolor(part, rgb(122, 127, 128))
			end
		end)
		each("EngineHead", function(part)
			if part.Shape == Enum.PartType.Cylinder then
				resize(part, Vector3.new(part.Size.X, part.Size.Y * radiusFactor, part.Size.Z * radiusFactor))
			else
				resize(part, Vector3.new(part.Size.X * radiusFactor, part.Size.Y * (1 + (radiusFactor - 1) * 0.5), part.Size.Z * radiusFactor))
			end
			recolor(part, headColors[cylinder])
		end)
		each("CoolingPlate", function(part)
			resize(part, Vector3.new(part.Size.X * radiusFactor, part.Size.Y, part.Size.Z * radiusFactor))
		end)
		each("CylinderCoolingFin", function(part)
			resize(part, Vector3.new(part.Size.X, part.Size.Y * radiusFactor, part.Size.Z * radiusFactor))
		end)
	end

	-- ===== Cooling fins: discs stacked along every barrel =====
	local cooling = tier("cooling")
	if cooling > 0 then
		local count = 3 + cooling * 3
		for _, barrel in ipairs(byName.CylinderBarrel or {}) do
			local relative = root.CFrame:ToObjectSpace(barrel.CFrame)
			local diameter = barrel.Size.Y * (1.4 + 0.12 * cooling)
			for index = 1, count do
				local along = (-0.4 + 0.8 * (index - 1) / (count - 1)) * barrel.Size.X
				local fin = Instance.new("Part")
				fin.Name = "FitCoolingFin"
				fin.Shape = Enum.PartType.Cylinder
				fin.Size = Vector3.new(0.025 * scale, diameter, diameter)
				fin.CFrame = root.CFrame * relative * CFrame.new(along, 0, 0)
				fin.Color = if cooling == 3 then rgb(110, 114, 116) else rgb(150, 155, 157)
				fin.Material = metal
				fin.Anchored = false
				fin.CanCollide = false
				fin.CanTouch = false
				fin.Massless = true
				fin.Parent = folder
				local joint = Instance.new("WeldConstraint")
				joint.Part0 = root
				joint.Part1 = fin
				joint.Parent = fin
			end
		end
	end

	-- ===== Carburettor: bigger body, brass then black, with an intake bell =====
	local carb = tier("carb")
	if carb > 0 then
		local factor = ({ 1.1, 1.25, 1.4 })[carb]
		local colors = { rgb(153, 158, 156), rgb(176, 140, 70), rgb(40, 40, 42) }
		each("Carburetor", function(part)
			resize(part, part.Size * factor)
			recolor(part, colors[carb])
		end)
		each("CarburetorBowl", function(part)
			resize(part, part.Size * factor)
			recolor(part, colors[carb])
		end)
		if carb >= 2 then
			ring("FitIntakeBell", 0, 0.72, -0.5, 0.09 + 0.02 * carb, 0.14, chrome, metal)
		end
	end

	-- ===== Air filter: foam sock, cone filter, velocity stack =====
	local filter = tier("airfilter")
	if filter > 0 then
		each("AirFilterBox", hide)
		if filter == 1 then
			ring("FitFoamFilter", 0, 0.8, -0.68, 0.15, 0.34, rgb(112, 96, 58), Enum.Material.Fabric)
			ring("FitFilterCap", 0, 0.8, -0.87, 0.16, 0.03, black, metal)
		elseif filter == 2 then
			ring("FitFilterBase", 0, 0.8, -0.58, 0.19, 0.04, rgb(150, 40, 35), metal)
			local z = -0.64
			for index, radius in ipairs({ 0.17, 0.14, 0.11 }) do
				ring("FitConeFilter", 0, 0.8, z - (index - 1) * 0.1, radius, 0.11, rgb(205, 202, 192), Enum.Material.Fabric)
			end
			ring("FitFilterCap", 0, 0.8, -0.95, 0.1, 0.03, chrome, metal)
		else
			ring("FitVelocityStack", 0, 0.8, -0.57, 0.08, 0.16, chrome, metal)
			ring("FitStackFlare", 0, 0.8, -0.66, 0.15, 0.03, chrome, metal)
			ring("FitFilterRing", 0, 0.8, -0.7, 0.215, 0.03, rgb(205, 170, 70), metal)
			for index, radius in ipairs({ 0.2, 0.17, 0.14, 0.11 }) do
				ring("FitConeFilter", 0, 0.8, -0.78 - (index - 1) * 0.1, radius, 0.11, rgb(58, 58, 60), Enum.Material.Fabric)
			end
			ring("FitFilterCap", 0, 0.8, -1.2, 0.1, 0.03, rgb(205, 170, 70), metal)
		end
	end

	-- ===== Exhaust: sport silencer, expansion chamber, racing pipe =====
	local exhaust = tier("exhaust")
	if exhaust > 0 then
		each("ExhaustMuffler", hide)
		each("ExhaustEnd", hide)
		each("ExhaustClamp", hide)
		for _, side in ipairs(if spec.exhausts == 2 then { -1, 1 } else { 1 }) do
			local x = side * 0.43
			if exhaust == 1 then
				beam("FitSilencer", Vector3.new(x, 0.49, -0.34), Vector3.new(x, 0.49, -1.55), 0.1, chrome, metal)
				beam("FitSilencerTip", Vector3.new(x, 0.49, -1.55), Vector3.new(x, 0.49, -1.74), 0.06, black, metal)
				for _, z in ipairs({ -0.5, -1.4 }) do
					ring("FitExhaustClamp", x, 0.49, z, 0.118, 0.04, black, metal)
				end
			else
				local radii = if exhaust == 2 then { 0.08, 0.13, 0.16, 0.16, 0.13 } else { 0.09, 0.15, 0.2, 0.2, 0.17, 0.12 }
				local first = if exhaust == 2 then -0.62 else -0.5
				local last = if exhaust == 2 then -1.3 else -1.5
				local color = if exhaust == 2 then chrome else rgb(72, 76, 88)
				beam("FitHeaderPipe", Vector3.new(x, 0.49, -0.34), Vector3.new(x, 0.49, first), 0.065, chrome, metal)
				local step = (last - first) / #radii
				for index, radius in ipairs(radii) do
					local z0 = first + (index - 1) * step
					beam("FitChamber", Vector3.new(x, 0.49, z0), Vector3.new(x, 0.49, z0 + step), radius, color, metal)
				end
				beam("FitTailPipe", Vector3.new(x, 0.49, last), Vector3.new(x, 0.49, -1.82), if exhaust == 2 then 0.06 else 0.07, chrome, metal)
				beam("FitTailEnd", Vector3.new(x, 0.49, -1.82), Vector3.new(x, 0.49, -1.96), if exhaust == 2 then 0.07 else 0.095, black, metal)
			end
		end
	end

	-- ===== Ignition: electronic box, sport coil, racing CDI =====
	local ignition = tier("ignition")
	if ignition > 0 then
		local boxColors = { rgb(70, 92, 124), rgb(150, 150, 154), rgb(190, 150, 50) }
		build("FitIgnitionBox", Vector3.new(0.16, 0.08, 0.22), Vector3.new(0.17, 1.1, -0.12), nil, boxColors[ignition], metal)
		beam("FitIgnitionWire", Vector3.new(0.12, 1.12, -0.05), Vector3.new(0.08, 1.2, 0.2), 0.012, black, smooth)
		each("IgnitionCoil", function(part)
			recolor(part, ({ rgb(30, 30, 29), rgb(170, 40, 36), rgb(40, 70, 170) })[ignition])
		end)
		if ignition >= 2 then
			build("FitPlugCap", Vector3.new(0.11, 0.11, 0.11), Vector3.new(0, 1.37, 0.42), nil, if ignition == 2 then rgb(50, 70, 170) else rgb(180, 40, 40), smooth, Enum.PartType.Ball)
		end
	end

	-- ===== Sprocket: bigger with every tooth added =====
	local gearing = tier("gearing")
	if gearing > 0 then
		local sprocket = build("FitSprocket", Vector3.new(0.04, 0.2 + 0.05 * gearing, 0.2 + 0.05 * gearing), Vector3.new(0.45, 0.33, -0.22), nil, chrome, metal, Enum.PartType.Cylinder)
		sprocket.Reflectance = 0.2
	end

	-- ===== Brakes: drum colour shows the grade =====
	local brakes = tier("brakes")
	if brakes > 0 then
		local colors = { rgb(110, 112, 116), rgb(176, 142, 64), rgb(170, 50, 40) }
		each("BrakeDrum", function(part)
			recolor(part, colors[brakes])
		end)
	end

	-- ===== Suspension: spring colour and shock bodies =====
	local suspension = tier("suspension")
	local springs = { "Black", "Dark stone grey", "Bright red", "Bright yellow" }
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("SpringConstraint") and descendant.Name == "ShockCoil" then
			descendant.Color = BrickColor.new(springs[suspension + 1])
		end
	end
	if suspension >= 2 then
		each("ShockBody", function(part)
			recolor(part, if suspension == 2 then rgb(150, 154, 158) else rgb(205, 170, 70))
		end)
	end

	-- ===== Tyres: deeper, wider tread blocks =====
	local tyres = tier("tyres")
	if tyres > 0 then
		each("TreadBlock", function(part)
			resize(part, Vector3.new(part.Size.X * (1 + 0.1 * tyres), part.Size.Y * (1 + 0.8 * tyres), part.Size.Z))
		end)
	end
end

return table.freeze(PartModels)
