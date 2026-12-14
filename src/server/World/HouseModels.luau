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
	-- Window rows: one storey, or two for the taller town houses
	local rows = if spec.storeys == 2 then { 6.2, 15.6 } else { 6.2 }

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
		for _, y in ipairs(rows) do
			window(model, CFrame.new(x, y, l / 2 + 0.15) * CFrame.Angles(0, math.pi, 0), spec.trim, spec.shutter, true)
			window(model, CFrame.new(x * 1.35, y, -l / 2 - 0.15), spec.trim, nil)
		end
	end
	for _, z in ipairs({ -l / 2, l / 2 }) do
		local out = if z < 0 then -0.1 else 0.1
		part(model, "AtticFrame", Vector3.new(3, 2.8, 0.3), CFrame.new(0, eaves + rise * 0.35, z + out), spec.trim, Enum.Material.Wood)
		part(model, "AtticGlass", Vector3.new(2.3, 2.1, 0.4), CFrame.new(0, eaves + rise * 0.35, z + out), rgb(60, 72, 80), Enum.Material.Glass)
		part(model, "EaveBoard", Vector3.new(w + 0.4, 0.5, 0.4), CFrame.new(0, eaves, z + out), spec.trim, Enum.Material.Wood)
	end
	for _, side in ipairs({ -1, 1 }) do
		for _, z in ipairs(spec.sideZs or { -l / 3.4, 0, l / 3.4 }) do
			for _, y in ipairs(rows) do
				window(model, CFrame.new(side * (w / 2 + 0.15), y, z) * CFrame.Angles(0, -side * math.pi / 2, 0), spec.trim, if math.abs(z) > 1 then spec.shutter else nil)
			end
		end
	end

	if not spec.noPorch then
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
	end

	local front = -l / 2
	if spec.veranda then
		-- A glazed dacha veranda across the front, with its own door and a shallow lean-to roof
		part(model, "VerandaFloor", Vector3.new(15.6, 3, 6.4), CFrame.new(0, -0.5, front - 3), rgb(116, 112, 104), Enum.Material.Cobblestone, true)
		part(model, "VerandaBase", Vector3.new(15, 1.6, 0.4), CFrame.new(0, 2, front - 6), spec.trim, Enum.Material.WoodPlanks)
		for _, x in ipairs({ -7.5, -3.75, 0, 3.75, 7.5 }) do
			part(model, "VerandaPost", Vector3.new(0.45, 7.4, 0.45), CFrame.new(x, 4.7, front - 6), spec.trim, Enum.Material.Wood, true)
		end
		for index, x in ipairs({ -5.6, -1.9, 1.9, 5.6 }) do
			if index == 3 then
				part(model, "VerandaDoor", Vector3.new(3.2, 6.2, 0.35), CFrame.new(x, 4.1, front - 6), spec.door, Enum.Material.WoodPlanks)
			else
				part(model, "VerandaGlass", Vector3.new(3.3, 4.8, 0.2), CFrame.new(x, 5.4, front - 6), rgb(120, 150, 160), Enum.Material.Glass).Transparency = 0.45
			end
		end
		part(model, "VerandaRail", Vector3.new(15.4, 0.4, 0.5), CFrame.new(0, 8.4, front - 6), spec.trim, Enum.Material.Wood)
		for _, side in ipairs({ -1, 1 }) do
			part(model, "VerandaSideGlass", Vector3.new(0.2, 4.8, 5.2), CFrame.new(side * 7.5, 5.4, front - 3), rgb(120, 150, 160), Enum.Material.Glass).Transparency = 0.45
			part(model, "VerandaSidePost", Vector3.new(0.45, 7.4, 0.45), CFrame.new(side * 7.5, 4.7, front), spec.trim, Enum.Material.Wood, true)
		end
		part(model, "VerandaRoof", Vector3.new(17, 0.4, 7.6), CFrame.new(0, 9.2, front - 3.2) * CFrame.Angles(-math.rad(8), 0, 0), spec.roof, spec.roofMaterial, true)
		part(model, "Door", Vector3.new(3.8, 7.2, 0.4), CFrame.new(0, 4.6, front - 0.2), spec.door, Enum.Material.WoodPlanks)
		for step = 1, 3 do
			local top = 1 - step * 0.4
			part(model, "Step", Vector3.new(5, top + 2, 0.7), CFrame.new(1.9, (top - 2) / 2, front - 6 - step * 0.7 + 0.35), rgb(132, 128, 120), Enum.Material.Concrete, true)
		end
	end

	if spec.garage then
		-- An attached garage along the side, flush with the front
		local gl = l * 0.7
		local gx, gz = w / 2 + 7, -l / 2 + gl / 2
		part(model, "GarageSlab", Vector3.new(12.6, 3, gl + 0.6), CFrame.new(gx, -0.5, gz), rgb(116, 112, 104), Enum.Material.Cobblestone, true)
		part(model, "GarageWalls", Vector3.new(12, 8, gl), CFrame.new(gx, 5, gz), spec.wall, spec.wallMaterial, true)
		part(model, "GarageRoof", Vector3.new(13.8, 0.5, gl + 1.8), CFrame.new(gx, 9.3, gz) * CFrame.Angles(0, 0, math.rad(3)), rgb(92, 94, 92), Enum.Material.CorrodedMetal, true)
		part(model, "GarageDoor", Vector3.new(9.6, 6.6, 0.3), CFrame.new(gx, 4.3, front - 0.2), rgb(84, 100, 86), Enum.Material.CorrodedMetal)
		for y = 2, 6, 1.3 do
			part(model, "GarageRib", Vector3.new(9.6, 0.16, 0.4), CFrame.new(gx, y + 1.3, front - 0.35), rgb(60, 72, 62), Enum.Material.Metal)
		end
		window(model, CFrame.new(gx + 6.15, 5.6, gz) * CFrame.Angles(0, -math.pi / 2, 0), spec.trim, nil)
	end

	-- A television aerial on the ridge: a Soviet roof is not complete without one
	local ridgeTop = eaves + rise + 0.65
	if not spec.noAerial then
		part(model, "AerialMast", Vector3.new(0.25, 8, 0.25), CFrame.new(0, ridgeTop + 4, l * 0.28), rgb(150, 152, 150), Enum.Material.Metal)
		for index, y in ipairs({ 6.2, 4.8, 3.4 }) do
			part(model, "AerialBar", Vector3.new(0.15, 0.15, 5.2 - index * 0.9), CFrame.new(0, ridgeTop + y, l * 0.28), rgb(150, 152, 150), Enum.Material.Metal)
		end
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

-- A two-storey town house in plaster or brick.
function HouseModels.twoStorey(variant)
	local plaster = (variant or 1) % 2 == 0
	return house({
		name = "House_TwoStorey", width = 22, length = 30, height = 18, rise = 8, porch = 4, logs = false, storeys = 2,
		wall = if plaster then rgb(206, 190, 140) else rgb(150, 88, 68), wallMaterial = if plaster then Enum.Material.Concrete else Enum.Material.Brick,
		gable = rgb(120, 96, 72), corner = rgb(222, 214, 192), cornerMaterial = Enum.Material.Concrete,
		trim = rgb(230, 226, 210), trimDark = rgb(64, 50, 42), shutter = if plaster then rgb(86, 112, 96) else nil,
		door = rgb(88, 62, 44), roof = rgb(118, 62, 52), roofMaterial = Enum.Material.CorrodedMetal,
	})
end

-- A dacha: a glazed veranda across the front and a pastel board finish.
local DACHA_WALLS = { rgb(150, 184, 170), rgb(214, 196, 150), rgb(160, 176, 200), rgb(190, 150, 140) }

function HouseModels.dacha(variant)
	local index = ((variant or 1) - 1) % #DACHA_WALLS + 1
	return house({
		name = "House_Dacha", width = 16, length = 22, height = 8, rise = 5.5, porch = 0, logs = true, noPorch = true, veranda = true,
		wall = DACHA_WALLS[index], wallMaterial = Enum.Material.WoodPlanks, gable = DACHA_WALLS[index],
		corner = rgb(236, 232, 218), cornerMaterial = Enum.Material.Wood,
		trim = rgb(240, 236, 224), trimDark = rgb(76, 58, 44),
		shutter = rgb(180, 74, 66), door = rgb(98, 76, 56),
		roof = if index % 2 == 0 then rgb(80, 118, 96) else rgb(128, 74, 58), roofMaterial = Enum.Material.CorrodedMetal,
	})
end

-- A brick house with an attached garage.
function HouseModels.garageHouse(variant)
	local white = (variant or 1) % 2 == 0
	return house({
		name = "House_Garage", width = 22, length = 30, height = 10, rise = 7.5, porch = 3, logs = false, garage = true,
		wall = if white then rgb(212, 208, 196) else rgb(160, 98, 74), wallMaterial = Enum.Material.Brick,
		gable = rgb(112, 90, 68), corner = rgb(222, 214, 190), cornerMaterial = Enum.Material.Brick,
		trim = rgb(226, 222, 206), trimDark = rgb(70, 54, 44), shutter = nil,
		door = rgb(70, 100, 120), roof = rgb(100, 104, 100), roofMaterial = Enum.Material.Slate,
	})
end

-- An L-shaped house: a main block with a cross-gabled wing out of one side.
function HouseModels.ell(variant)
	local index = ((variant or 1) - 1) % #TIMBER_WALLS + 1
	local base = {
		name = "House_L", width = 22, length = 32, height = 9, rise = 7.5, porch = 5, logs = true,
		wall = TIMBER_WALLS[index], wallMaterial = Enum.Material.WoodPlanks, gable = TIMBER_WALLS[index % #TIMBER_WALLS + 1],
		corner = rgb(222, 214, 190), cornerMaterial = Enum.Material.Wood,
		trim = rgb(226, 220, 200), trimDark = rgb(72, 52, 38), shutter = rgb(78, 118, 96),
		door = rgb(98, 68, 46), roof = rgb(112, 114, 110), roofMaterial = Enum.Material.Slate,
	}
	local main = house(base)
	local wingSpec = table.clone(base)
	wingSpec.name, wingSpec.width, wingSpec.length, wingSpec.height, wingSpec.rise = "Wing", 14, 18, 8, 5.5
	wingSpec.noPorch, wingSpec.noAerial = true, true
	local wing = house(wingSpec)
	wing:PivotTo(CFrame.new(11 + 9 - 2, -0.5, 4) * CFrame.Angles(0, math.pi / 2, 0))
	for _, child in ipairs(wing:GetChildren()) do
		child.Parent = main
	end
	wing:Destroy()
	return main
end

-- Any of the village house types, picked by number so neighbours differ.
function HouseModels.any(variant)
	local pick = (variant or 1) % 7
	if pick == 0 then
		return HouseModels.timber(variant)
	elseif pick == 1 then
		return HouseModels.brick(variant)
	elseif pick == 2 then
		return HouseModels.cottage(variant)
	elseif pick == 3 then
		return HouseModels.twoStorey(variant)
	elseif pick == 4 then
		return HouseModels.dacha(variant)
	elseif pick == 5 then
		return HouseModels.garageHouse(variant)
	end
	return HouseModels.ell(variant)
end

-- A five-storey prefabricated panel block of flats (a khrushchevka): joints, balconies, stairwell entrances.
local BLOCK_WALLS = { rgb(168, 166, 158), rgb(196, 188, 160), rgb(150, 164, 174) }

local function buildBlock(variant, length)
	local model = Instance.new("Model")
	model.Name = "Block_Panel"
	local L = length or 56
	local D, floors, fh = 15, 5, 8.6
	local entrances = {}
	for x = -L / 2 + 14, L / 2 - 14, 14 do
		table.insert(entrances, x)
	end
	local H = floors * fh
	local wall = BLOCK_WALLS[((variant or 1) - 1) % #BLOCK_WALLS + 1]
	local dark = wall:Lerp(Color3.new(0, 0, 0), 0.35)
	local concrete = Enum.Material.Concrete
	model.PrimaryPart = part(model, "Foundation", Vector3.new(L + 1, 3, D + 1), CFrame.new(0, -0.5, 0), rgb(110, 108, 102), concrete, true)
	part(model, "Walls", Vector3.new(L, H, D), CFrame.new(0, 1 + H / 2, 0), wall, concrete, true)
	part(model, "Plinth", Vector3.new(L + 0.5, 2, D + 0.5), CFrame.new(0, 2, 0), dark, concrete)
	for floor = 1, floors - 1 do
		part(model, "Joint", Vector3.new(L + 0.14, 0.2, D + 0.14), CFrame.new(0, 1 + floor * fh, 0), dark, concrete)
	end
	for x = -L / 2 + 7, L / 2 - 7, 7 do
		for _, z in ipairs({ -D / 2 - 0.05, D / 2 + 0.05 }) do
			part(model, "PanelJoint", Vector3.new(0.18, H, 0.12), CFrame.new(x, 1 + H / 2, z), dark, concrete)
		end
	end
	local frameColour = rgb(226, 222, 208)
	for bay = 0, math.floor(L / 7) - 1 do
		local x = -L / 2 + 3.5 + bay * 7
		for floor = 1, floors do
			local y = 1 + (floor - 1) * fh + 4.7
			for _, z in ipairs({ -D / 2 - 0.1, D / 2 + 0.1 }) do
				local facing = if z < 0 then 0 else math.pi
				local at = CFrame.new(x, y, z) * CFrame.Angles(0, facing, 0)
				part(model, "WindowFrame", Vector3.new(3.6, 4.2, 0.3), at, frameColour, Enum.Material.Wood)
				part(model, "WindowGlass", Vector3.new(3, 3.6, 0.4), at, rgb(70, 86, 96), Enum.Material.Glass)
			end
			-- Balconies on the street side of some bays, from the second floor up
			if floor >= 2 and (bay % 2 == 0) and (bay + floor + (variant or 1)) % 3 ~= 0 then
				local by = 1 + (floor - 1) * fh + 0.3
				part(model, "Balcony", Vector3.new(5.4, 0.4, 2.4), CFrame.new(x, by, -D / 2 - 1.2), dark, concrete, true)
				part(model, "BalconyRail", Vector3.new(5.4, 1.5, 0.2), CFrame.new(x, by + 1, -D / 2 - 2.3), rgb(96, 100, 98), Enum.Material.Metal)
				for _, side in ipairs({ -1, 1 }) do
					part(model, "BalconyRail", Vector3.new(0.2, 1.5, 2.4), CFrame.new(x + side * 2.6, by + 1, -D / 2 - 1.2), rgb(96, 100, 98), Enum.Material.Metal)
				end
			end
		end
	end
	for _, x in ipairs(entrances) do
		part(model, "EntranceDoor", Vector3.new(4.2, 6.6, 0.4), CFrame.new(x, 4.3, -D / 2 - 0.2), rgb(70, 88, 86), Enum.Material.Metal)
		part(model, "EntranceFrame", Vector3.new(5, 0.5, 0.5), CFrame.new(x, 7.8, -D / 2 - 0.2), dark, concrete)
		part(model, "Canopy", Vector3.new(7, 0.5, 3.4), CFrame.new(x, 8.9, -D / 2 - 1.7), dark, concrete, true)
		part(model, "EntranceLight", Vector3.new(0.6, 0.6, 0.6), CFrame.new(x + 2.8, 7.6, -D / 2 - 0.4), rgb(255, 226, 160), Enum.Material.Neon)
		for step = 1, 3 do
			local top = 1 - step * 0.5
			part(model, "Step", Vector3.new(6, top + 2, 0.8), CFrame.new(x, (top - 2) / 2, -D / 2 - step * 0.8 + 0.4), rgb(132, 128, 120), concrete, true)
		end
	end
	-- Flat roof with a parapet, stairwell bulkheads and aerials
	local top = 1 + H
	part(model, "Roof", Vector3.new(L, 0.4, D), CFrame.new(0, top + 0.2, 0), rgb(58, 56, 54), Enum.Material.Asphalt, true)
	for _, z in ipairs({ -D / 2 - 0.2, D / 2 + 0.2 }) do
		part(model, "Parapet", Vector3.new(L + 0.8, 1.4, 0.8), CFrame.new(0, top + 0.7, z), wall, concrete, true)
	end
	for _, x in ipairs({ -L / 2 - 0.2, L / 2 + 0.2 }) do
		part(model, "Parapet", Vector3.new(0.8, 1.4, D + 0.8), CFrame.new(x, top + 0.7, 0), wall, concrete, true)
	end
	for _, x in ipairs(entrances) do
		part(model, "Bulkhead", Vector3.new(6, 3, 6), CFrame.new(x, top + 1.9, 2), dark, concrete, true)
		part(model, "AerialMast", Vector3.new(0.25, 7, 0.25), CFrame.new(x + 7, top + 3.9, -2), rgb(150, 152, 150), Enum.Material.Metal)
		part(model, "AerialBar", Vector3.new(4, 0.15, 0.15), CFrame.new(x + 7, top + 6.2, -2), rgb(150, 152, 150), Enum.Material.Metal)
	end
	return model
end

function HouseModels.block(variant)
	local ok, result = pcall(buildBlock, variant)
	if ok then
		return result
	end
	warn("[HouseModels] Panel block failed, using a plain one: " .. tostring(result))
	return plainHouse({
		name = "Block_Plain", width = 56, length = 15, height = 43, wall = BLOCK_WALLS[1], wallMaterial = Enum.Material.Concrete,
		roof = rgb(58, 56, 54), roofMaterial = Enum.Material.Asphalt,
	})
end

-- A very long panel block: a whole wall of flats, 18 bays and eight stairwells.
function HouseModels.complex(variant)
	local ok, result = pcall(buildBlock, variant, 126)
	if ok then
		return result
	end
	warn("[HouseModels] Flat complex failed, using a short block: " .. tostring(result))
	return HouseModels.block(variant)
end

-- A Soviet barrack: one long, low, plank-built house split into rooms, each with its own door, a chimney
-- and an aerial, with an outhouse behind. The doors and the long side face the front (-Z).
local BARRACK_WALLS = { rgb(168, 138, 84), rgb(132, 110, 80), rgb(150, 156, 128) }

local function buildBarrack(variant)
	local index = ((variant or 1) - 1) % #BARRACK_WALLS + 1
	local rooms, l, w = 4, 60, 14
	local zs, doorZs = {}, {}
	for k = 1, rooms do
		local zc = -l / 2 + (k - 0.5) * l / rooms
		table.insert(doorZs, zc)
		table.insert(zs, zc - 5)
		table.insert(zs, zc + 5)
	end
	local model = house({
		name = "Barrack", width = w, length = l, height = 8, rise = 5, porch = 0, logs = true, noPorch = true, noAerial = true, sideZs = zs,
		wall = BARRACK_WALLS[index], wallMaterial = Enum.Material.WoodPlanks, gable = BARRACK_WALLS[index],
		corner = rgb(196, 188, 164), cornerMaterial = Enum.Material.Wood,
		trim = rgb(220, 214, 194), trimDark = rgb(64, 48, 38), shutter = nil,
		door = rgb(92, 70, 52), roof = rgb(92, 90, 86), roofMaterial = Enum.Material.CorrodedMetal,
	})
	local brick = rgb(146, 66, 50)
	for _, zc in ipairs(doorZs) do
		-- Door on the -X long side, with a frame, a little hood and two steps
		part(model, "BarrackDoor", Vector3.new(0.4, 6.8, 3.4), CFrame.new(-w / 2 - 0.2, 4.4, zc), rgb(92, 70, 52), Enum.Material.WoodPlanks)
		part(model, "BarrackDoorFrame", Vector3.new(0.5, 0.5, 4.4), CFrame.new(-w / 2 - 0.2, 8, zc), rgb(220, 214, 194), Enum.Material.Wood)
		part(model, "Hood", Vector3.new(2.6, 0.3, 6), CFrame.new(-w / 2 - 1.2, 8.8, zc) * CFrame.Angles(0, 0, math.rad(12)), rgb(92, 90, 86), Enum.Material.CorrodedMetal)
		part(model, "BarrackStep", Vector3.new(2.4, 3.6, 4), CFrame.new(-w / 2 - 1.2, -0.2, zc), rgb(132, 128, 120), Enum.Material.Concrete, true)
		part(model, "RoomLantern", Vector3.new(0.5, 0.7, 0.5), CFrame.new(-w / 2 - 0.5, 7.4, zc + 2.6), rgb(255, 226, 160), Enum.Material.Neon)
		part(model, "RoomAerialMast", Vector3.new(0.25, 6, 0.25), CFrame.new(0, 17.65, zc + 3), rgb(150, 152, 150), Enum.Material.Metal)
		part(model, "RoomAerialBar", Vector3.new(0.15, 0.15, 3.6), CFrame.new(0, 19.5, zc + 3), rgb(150, 152, 150), Enum.Material.Metal)
		part(model, "RoomChimney", Vector3.new(2.2, 6, 2.2), CFrame.new(w * 0.16, 12.75, zc - 2), brick, Enum.Material.Brick, true)
		part(model, "RoomChimneyCap", Vector3.new(2.8, 0.4, 2.8), CFrame.new(w * 0.16, 15.95, zc - 2), rgb(150, 148, 140), Enum.Material.Concrete)
	end
	-- Two outhouses behind, on the +X side
	for _, z in ipairs({ -18, 18 }) do
		part(model, "OuthouseFloor", Vector3.new(3.6, 0.4, 3.6), CFrame.new(w / 2 + 9, 1.2, z), rgb(116, 112, 104), Enum.Material.Cobblestone, true)
		part(model, "Outhouse", Vector3.new(3.2, 6.8, 3.2), CFrame.new(w / 2 + 9, 4.6, z), rgb(120, 96, 70), Enum.Material.WoodPlanks, true)
		part(model, "OuthouseRoof", Vector3.new(4.2, 0.4, 4.2), CFrame.new(w / 2 + 9, 8.2, z) * CFrame.Angles(0, 0, math.rad(6)), rgb(80, 78, 74), Enum.Material.CorrodedMetal)
	end
	-- Turn the model so the doored long side faces the front
	model:PivotTo(CFrame.new(0, -0.5, 0) * CFrame.Angles(0, -math.pi / 2, 0))
	return model
end

function HouseModels.barrack(variant)
	local ok, result = pcall(buildBarrack, variant)
	if ok then
		return result
	end
	warn("[HouseModels] Barrack failed, using a cottage: " .. tostring(result))
	return HouseModels.cottage(variant)
end

return table.freeze(HouseModels)
