--!nonstrict
-- Detailed village houses: gable end to the street, framed windows, shutters and porch.

local HouseModels = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function part(parent, name, size, cf, color, material, collide, class)
	local p = Instance.new(class or "Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.CanCollide = collide == true
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- A window whose outward direction is the frame's -Z.
local function window(model, cf, trim, shutter, flowers)
	part(model, "Frame", Vector3.new(4, 4.6, 0.3), cf, trim, Enum.Material.Wood)
	part(model, "Glass", Vector3.new(3.2, 3.8, 0.4), cf, rgb(70, 86, 96), Enum.Material.Glass)
	part(model, "Mullion", Vector3.new(0.2, 3.8, 0.5), cf, trim, Enum.Material.Wood)
	part(model, "Transom", Vector3.new(3.2, 0.2, 0.5), cf * CFrame.new(0, 0.7, 0), trim, Enum.Material.Wood)
	part(model, "Sill", Vector3.new(4.6, 0.35, 0.8), cf * CFrame.new(0, -2.4, -0.2), trim, Enum.Material.Wood)
	part(model, "Crest", Vector3.new(4.6, 0.5, 0.6), cf * CFrame.new(0, 2.5, -0.15), trim, Enum.Material.Wood)
	part(model, "LowerTransom", Vector3.new(3.2, 0.2, 0.5), cf * CFrame.new(0, -0.7, 0), trim, Enum.Material.Wood)
	if flowers then
		part(model, "FlowerBox", Vector3.new(4, 0.7, 0.9), cf * CFrame.new(0, -3, -0.75), rgb(110, 78, 52), Enum.Material.WoodPlanks)
		part(model, "Geraniums", Vector3.new(3.6, 0.6, 0.7), cf * CFrame.new(0, -2.45, -0.75), rgb(176, 48, 52), Enum.Material.Grass)
		part(model, "Foliage", Vector3.new(3.8, 0.4, 0.8), cf * CFrame.new(0, -2.7, -0.75), rgb(60, 110, 56), Enum.Material.Grass)
	end
	if shutter then
		for _, x in ipairs({ -3, 3 }) do
			part(model, "Shutter", Vector3.new(1.7, 4.4, 0.25), cf * CFrame.new(x, 0, 0), shutter, Enum.Material.WoodPlanks)
		end
	end
end

local function buildHouse(spec)
	local model = Instance.new("Model")
	model.Name = spec.name
	local w, l, h, rise = spec.width, spec.length, spec.height, spec.rise
	local eaves = 1 + h

	model.PrimaryPart = part(model, "Foundation", Vector3.new(w + 1, 3, l + 1), CFrame.new(0, -0.5, 0), rgb(116, 112, 104), Enum.Material.Cobblestone, true)
	part(model, "Walls", Vector3.new(w, h, l), CFrame.new(0, 1 + h / 2, 0), spec.wall, spec.wallMaterial, true)

	if spec.logs then
		for y = 1.9, eaves - 0.5, 1.15 do
			part(model, "LogSeam", Vector3.new(w + 0.12, 0.14, l + 0.12), CFrame.new(0, y, 0), spec.trimDark, Enum.Material.Wood)
		end
	else
		part(model, "BrickBelt", Vector3.new(w + 0.2, 0.8, l + 0.2), CFrame.new(0, 1.5, 0), rgb(146, 66, 50), Enum.Material.Brick)
		for y = 3.4, eaves - 1.6, 1.6 do
			part(model, "BrickCourse", Vector3.new(w + 0.14, 0.18, l + 0.14), CFrame.new(0, y, 0), rgb(120, 54, 42), Enum.Material.Brick)
		end
		part(model, "BrickCornice", Vector3.new(w + 0.3, 0.6, l + 0.3), CFrame.new(0, eaves - 0.4, 0), rgb(146, 66, 50), Enum.Material.Brick)
	end
	for _, x in ipairs({ -w / 2, w / 2 }) do
		for _, z in ipairs({ -l / 2, l / 2 }) do
			part(model, "Corner", Vector3.new(0.8, h, 0.8), CFrame.new(x, 1 + h / 2, z), spec.corner, spec.cornerMaterial)
		end
	end

	-- Solid triangular gables under two roof sheets
	for _, side in ipairs({ -1, 1 }) do
		part(model, "Gable", Vector3.new(l - 0.1, rise, w / 2), CFrame.new(side * w / 4, eaves + rise / 2, 0) * CFrame.Angles(0, -side * math.pi / 2, 0), spec.gable, Enum.Material.WoodPlanks, true, "WedgePart")
		local half = w / 2 + 1.8
		local fullRise = rise * half / (w / 2)
		local slope = math.sqrt(half * half + fullRise * fullRise)
		local pitch = math.atan2(fullRise, half)
		local roofCf = CFrame.new(side * half / 2, eaves + rise - fullRise / 2 + 0.25, 0) * CFrame.Angles(0, 0, -side * pitch)
		part(model, "RoofSheet", Vector3.new(slope, 0.4, l + 2.4), roofCf, spec.roof, spec.roofMaterial, true)
		local battenColor = spec.roof:Lerp(Color3.new(0, 0, 0), 0.28)
		for z = -l / 2 - 0.6, l / 2 + 0.6, 4.6 do
			part(model, "Batten", Vector3.new(slope, 0.16, 0.22), roofCf * CFrame.new(0, 0.26, z), battenColor, spec.roofMaterial)
		end
		part(model, "Gutter", Vector3.new(0.45, 0.45, l + 2.4), CFrame.new(side * (half + 0.15), eaves + rise - fullRise + 0.05, 0), rgb(92, 94, 92), Enum.Material.Metal)
		for _, z in ipairs({ -l / 2 - 1.25, l / 2 + 1.25 }) do
			part(model, "BargeBoard", Vector3.new(slope, 0.8, 0.3), roofCf * CFrame.new(0, -0.2, z), spec.trim, Enum.Material.Wood)
		end
	end
	part(model, "Ridge", Vector3.new(0.7, 0.5, l + 2.6), CFrame.new(0, eaves + rise + 0.4, 0), spec.trimDark, Enum.Material.Wood)

	-- Street gable: two windows and an attic light
	for _, x in ipairs({ -w / 4, w / 4 }) do
		window(model, CFrame.new(x, 6.2, l / 2 + 0.15) * CFrame.Angles(0, math.pi, 0), spec.trim, spec.shutter, true)
		window(model, CFrame.new(x * 1.35, 6.2, -l / 2 - 0.15), spec.trim, nil)
	end
	for _, z in ipairs({ -l / 2, l / 2 }) do
		local out = if z < 0 then -0.1 else 0.1
		part(model, "AtticFrame", Vector3.new(3, 2.8, 0.3), CFrame.new(0, eaves + rise * 0.35, z + out), spec.trim, Enum.Material.Wood)
		part(model, "AtticGlass", Vector3.new(2.3, 2.1, 0.4), CFrame.new(0, eaves + rise * 0.35, z + out), rgb(60, 72, 80), Enum.Material.Glass)
		part(model, "EaveBoard", Vector3.new(w + 0.4, 0.5, 0.4), CFrame.new(0, eaves, z + out), spec.trim, Enum.Material.Wood)
	end
	for _, side in ipairs({ -1, 1 }) do
		for _, z in ipairs({ -l / 3.4, 0, l / 3.4 }) do
			window(model, CFrame.new(side * (w / 2 + 0.15), 6.2, z) * CFrame.Angles(0, -side * math.pi / 2, 0), spec.trim, if math.abs(z) > 1 then spec.shutter else nil)
		end
	end

	-- Porch on the -Z end
	local front = -l / 2
	local depth = spec.porch
	local pz = front - depth / 2
	part(model, "PorchFloor", Vector3.new(10, 3, depth), CFrame.new(0, -0.5, pz), rgb(116, 112, 104), Enum.Material.Cobblestone, true)
	for _, x in ipairs({ -4.5, 4.5 }) do
		part(model, "PorchPost", Vector3.new(0.6, 8, 0.6), CFrame.new(x, 5, front - depth + 0.5), spec.trim, Enum.Material.Wood, true)
		part(model, "PorchRail", Vector3.new(0.3, 0.3, depth - 0.6), CFrame.new(x, 3.4, pz), spec.trim, Enum.Material.Wood)
		for k = 1, 4 do
			part(model, "Baluster", Vector3.new(0.25, 2.4, 0.25), CFrame.new(x, 2.2, front - depth * k / 4.6), spec.trim, Enum.Material.Wood)
		end
	end
	for _, side in ipairs({ -1, 1 }) do
		part(model, "PorchRoof", Vector3.new(6.4, 0.35, depth + 1), CFrame.new(side * 2.8, 10.2, pz) * CFrame.Angles(0, 0, -side * math.rad(26)), spec.roof, spec.roofMaterial, true)
	end
	part(model, "Door", Vector3.new(3.8, 7.2, 0.4), CFrame.new(0, 4.6, front - 0.2), spec.door, Enum.Material.WoodPlanks)
	part(model, "DoorFrame", Vector3.new(4.7, 0.5, 0.5), CFrame.new(0, 8.4, front - 0.1), spec.trim, Enum.Material.Wood)
	for _, x in ipairs({ -2.2, 2.2 }) do
		part(model, "DoorJamb", Vector3.new(0.5, 7.8, 0.5), CFrame.new(x, 4.8, front - 0.1), spec.trim, Enum.Material.Wood)
	end
	for _, y in ipairs({ 3.2, 6.2 }) do
		part(model, "DoorPanel", Vector3.new(2.8, 2.2, 0.15), CFrame.new(0, y + 0.4, front - 0.45), spec.door:Lerp(Color3.new(0, 0, 0), 0.2), Enum.Material.WoodPlanks)
	end
	part(model, "Lantern", Vector3.new(0.6, 0.9, 0.6), CFrame.new(2.9, 7.4, front - 0.5), rgb(255, 226, 160), Enum.Material.Neon)
	part(model, "Handle", Vector3.new(0.3, 0.3, 0.3), CFrame.new(1.2, 4.4, front - 0.55), rgb(180, 160, 100), Enum.Material.Metal)
	for step = 1, 5 do
		local top = 1 - step * 0.5
		part(model, "Step", Vector3.new(5, top + 2, 0.7), CFrame.new(0, (top - 2) / 2, front - depth - step * 0.7 + 0.35), rgb(132, 128, 120), Enum.Material.Concrete, true)
	end

	-- A television aerial on the ridge: a Soviet roof is not complete without one
	local ridgeTop = eaves + rise + 0.65
	part(model, "AerialMast", Vector3.new(0.25, 8, 0.25), CFrame.new(0, ridgeTop + 4, l * 0.28), rgb(150, 152, 150), Enum.Material.Metal)
	for index, y in ipairs({ 6.2, 4.8, 3.4 }) do
		part(model, "AerialBar", Vector3.new(0.15, 0.15, 5.2 - index * 0.9), CFrame.new(0, ridgeTop + y, l * 0.28), rgb(150, 152, 150), Enum.Material.Metal)
	end
	local chimneyY = eaves + rise * 0.75
	part(model, "Chimney", Vector3.new(2.2, 6, 2.2), CFrame.new(w * 0.16, chimneyY, l * 0.18), rgb(146, 66, 50), Enum.Material.Brick, true)
	part(model, "ChimneyCap", Vector3.new(2.8, 0.4, 2.8), CFrame.new(w * 0.16, chimneyY + 3.2, l * 0.18), rgb(150, 148, 140), Enum.Material.Concrete)
	return model
end

-- A plain box house, used only if the detailed builder ever errors, so no caller is left without a house.
local function plainHouse(spec)
	local model = Instance.new("Model")
	model.Name = spec.name
	local w, l, h = spec.width, spec.length, spec.height
	model.PrimaryPart = part(model, "Foundation", Vector3.new(w + 1, 3, l + 1), CFrame.new(0, -0.5, 0), rgb(116, 112, 104), Enum.Material.Cobblestone, true)
	part(model, "Walls", Vector3.new(w, h, l), CFrame.new(0, 1 + h / 2, 0), spec.wall, spec.wallMaterial, true)
	part(model, "Roof", Vector3.new(w + 3, 0.6, l + 2.4), CFrame.new(0, 1 + h + 2, 0), spec.roof, spec.roofMaterial, true)
	return model
end

local function house(spec)
	local ok, result = pcall(buildHouse, spec)
	if ok then
		return result
	end
	warn("[HouseModels] Detailed house failed, using a plain one: " .. tostring(result))
	return plainHouse(spec)
end

local TIMBER_WALLS = { rgb(134, 100, 66), rgb(176, 138, 76), rgb(108, 132, 100), rgb(112, 130, 142), rgb(140, 86, 66) }

function HouseModels.timber(variant)
	local index = ((variant or 2) - 1) % #TIMBER_WALLS + 1
	return house({
		name = "Farmhouse_Timber", width = 24, length = 38, height = 9, rise = 8, porch = 7, logs = true,
		wall = TIMBER_WALLS[index], wallMaterial = Enum.Material.WoodPlanks, gable = TIMBER_WALLS[index % #TIMBER_WALLS + 1],
		corner = rgb(222, 214, 190), cornerMaterial = Enum.Material.Wood,
		trim = rgb(226, 220, 200), trimDark = rgb(72, 52, 38),
		shutter = if index == 3 then rgb(150, 104, 62) else rgb(78, 118, 96),
		door = rgb(98, 68, 46), roof = rgb(112, 114, 110), roofMaterial = Enum.Material.Slate,
	})
end

function HouseModels.brick(variant)
	local white = (variant or 1) % 3 ~= 0
	return house({
		name = "House_Brick", width = 25, length = 33, height = 10.5, rise = 8.5, porch = 3, logs = false,
		wall = if white then rgb(200, 197, 186) else rgb(150, 92, 72), wallMaterial = Enum.Material.Brick,
		gable = rgb(122, 96, 70), corner = rgb(146, 66, 50), cornerMaterial = Enum.Material.Brick,
		trim = rgb(222, 218, 202), trimDark = rgb(70, 54, 44), shutter = nil,
		door = rgb(76, 108, 128), roof = if (variant or 1) % 2 == 0 then rgb(122, 78, 62) else rgb(104, 108, 104),
		roofMaterial = Enum.Material.CorrodedMetal,
	})
end

-- A small cottage: the cheaper wooden house of a pensioner or a summer dacha.
local COTTAGE_WALLS = { rgb(120, 96, 70), rgb(98, 122, 120), rgb(150, 120, 84), rgb(132, 104, 112) }

function HouseModels.cottage(variant)
	local index = ((variant or 1) - 1) % #COTTAGE_WALLS + 1
	return house({
		name = "House_Cottage", width = 17, length = 25, height = 8, rise = 6, porch = 4, logs = true,
		wall = COTTAGE_WALLS[index], wallMaterial = Enum.Material.WoodPlanks, gable = COTTAGE_WALLS[index],
		corner = rgb(200, 190, 164), cornerMaterial = Enum.Material.Wood,
		trim = rgb(214, 208, 188), trimDark = rgb(70, 52, 40),
		shutter = if index % 2 == 0 then rgb(66, 104, 126) else rgb(150, 104, 62),
		door = rgb(86, 78, 70), roof = if index % 2 == 0 then rgb(104, 62, 52) else rgb(122, 118, 108),
		roofMaterial = if index % 2 == 0 then Enum.Material.CorrodedMetal else Enum.Material.Slate,
	})
end

return table.freeze(HouseModels)
