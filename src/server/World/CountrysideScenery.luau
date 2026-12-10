--!nonstrict
-- 1990s Lithuanian countryside dressing: landmarks, forests, fields and street clutter.
-- Everything is placed relative to roads and checked against roads, plots and other props.

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RoadNetworkData = require(Shared:WaitForChild("World"):WaitForChild("RoadNetworkData"))
local SettlementLayout = require(Shared:WaitForChild("Environment"):WaitForChild("SettlementLayout"))
local RoadClearance = require(Shared:WaitForChild("World"):WaitForChild("RoadClearance"))

local HouseModels = require(script.Parent.HouseModels)
local TreeModels = require(script.Parent.TreeModels)
local TownExpansion = require(script.Parent.TownExpansion)
local PlayerSpawnManager = require(script.Parent.PlayerSpawnManager)

local CountrysideScenery = {}

local FOLDER_NAME = "PamiskeScenery"
local random = Random.new(1991)
local roadCells = {} -- road samples bucketed by map cell for quick lookups
local CELL = 64
local occupied = {} -- { x, z, radius }

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local CONCRETE = rgb(163, 160, 150)
local WHITE_BRICK = rgb(198, 194, 182)
local RED_BRICK = rgb(140, 84, 66)
local ASBESTOS = rgb(122, 124, 120)
local WOOD = rgb(112, 86, 60)
local DARK_WOOD = rgb(76, 58, 42)
local RUST = rgb(128, 74, 46)
local METAL = rgb(92, 96, 94)
local MINT = rgb(128, 160, 140)
local OCHRE = rgb(190, 152, 88)
local BLUE = rgb(76, 108, 142)
local GLASS = rgb(74, 88, 96)
local STRAW = rgb(186, 160, 90)

-- ---------------------------------------------------------------- helpers

local function part(parent, name, size, cf, color, material, collide, class)
	local p = Instance.new(class or "Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.CanCollide = collide ~= false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Upright cylinder (Roblox cylinders run along X).
local function post(parent, name, height, diameter, cf, color, material, collide)
	local p = part(parent, name, Vector3.new(height, diameter, diameter), cf * CFrame.Angles(0, 0, math.pi / 2), color, material, collide)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ball(parent, name, size, cf, color, material, collide)
	local p = part(parent, name, size, cf, color, material, collide)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- Pitched roof with its ridge along local X.
local function gable(parent, width, depth, height, cf, color, material)
	local size = Vector3.new(width, height, depth / 2)
	part(parent, "Roof", size, cf * CFrame.new(0, height / 2, -depth / 4), color, material, true, "WedgePart")
	part(parent, "Roof", size, cf * CFrame.new(0, height / 2, depth / 4) * CFrame.Angles(0, math.pi, 0), color, material, true, "WedgePart")
end

local function sign(p, text, textColor, face)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = p
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.Oswald
	label.TextScaled = true
	label.TextColor3 = textColor
	label.Text = text
	label.Parent = gui
end

local function model(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
terrainParams.IgnoreWater = false

local function groundAt(x, z)
	terrainParams.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(Vector3.new(x, 1000, z), Vector3.new(0, -2000, 0), terrainParams)
	if not hit or hit.Material == Enum.Material.Water then
		return nil
	end
	return hit.Position.Y, hit.Normal
end

local function sampleRoads()
	table.clear(roadCells)
	for id, road in pairs(RoadNetworkData.getAllRoads()) do
		for i = 1, #road.points - 1 do
			local length = (road.points[i + 1] - road.points[i]).Magnitude
			local steps = math.max(1, math.ceil(length / 8))
			for s = 0, steps do
				local position = RoadNetworkData.evaluateSegment(id, i, s / steps)
				local key = math.floor(position.X / CELL) * 10000 + math.floor(position.Z / CELL)
				roadCells[key] = roadCells[key] or {}
				table.insert(roadCells[key], { position = position, halfWidth = road.width / 2 })
			end
		end
	end
end

local function resetOccupied()
	table.clear(occupied)
	for _, plot in ipairs(SettlementLayout.getAllPlots()) do
		table.insert(occupied, { x = plot.position.X, z = plot.position.Z, radius = 52 })
	end
	-- Keep the player spawn, parked moped, bus stop and village sign open.
	local road = RoadNetworkData.getRoad("R2")
	table.insert(occupied, { x = road.points[4].X, z = road.points[4].Z, radius = 70 })
	-- The spawn house, its fenced yard and the parts shop are built later; reserve their ground now.
	for _, area in ipairs(PlayerSpawnManager.reservedAreas()) do
		table.insert(occupied, area)
	end
end

local function isClear(x, z, radius)
	for _, o in ipairs(occupied) do
		local dx, dz = x - o.x, z - o.z
		if dx * dx + dz * dz < (radius + o.radius) ^ 2 then
			return false
		end
	end
	local reach = math.ceil((radius + 20) / CELL)
	local cellX, cellZ = math.floor(x / CELL), math.floor(z / CELL)
	for i = cellX - reach, cellX + reach do
		for j = cellZ - reach, cellZ + reach do
			for _, sample in ipairs(roadCells[i * 10000 + j] or {}) do
				local dx, dz = x - sample.position.X, z - sample.position.Z
				if dx * dx + dz * dz < (radius + sample.halfWidth + 4) ^ 2 then
					return false
				end
			end
		end
	end
	return true
end

-- Finds a free, dry, fairly level spot beside a road. Returns a frame whose front (-Z) faces the road.
local function roadside(roadId, segment, t, side, offset, radius)
	local road = RoadNetworkData.getRoad(roadId)
	if not road then
		return nil
	end
	segment = math.clamp(segment, 1, #road.points - 1)
	for attempt = 0, 23 do
		local shift = ((attempt % 6) - 2) * 0.17
		local extra = math.floor(attempt / 6) * 14
		local useSide = if attempt % 12 < 6 then side else -side
		local position, tangent = RoadNetworkData.evaluateSegment(roadId, segment, math.clamp(t + shift, 0, 1))
		local flat = Vector3.new(tangent.X, 0, tangent.Z).Unit
		local across = Vector3.new(-flat.Z, 0, flat.X) * useSide
		local spot = position + across * (road.width / 2 + offset + extra)
		if isClear(spot.X, spot.Z, radius) then
			local y = groundAt(spot.X, spot.Z)
			if y then
				local low, high = y, y
				for _, corner in ipairs({ Vector2.new(1, 1), Vector2.new(-1, 1), Vector2.new(1, -1), Vector2.new(-1, -1) }) do
					local cy = groundAt(spot.X + corner.X * radius * 0.6, spot.Z + corner.Y * radius * 0.6)
					if cy then
						low, high = math.min(low, cy), math.max(high, cy)
					end
				end
				if high - low < 7 then
					table.insert(occupied, { x = spot.X, z = spot.Z, radius = radius })
					local origin = Vector3.new(spot.X, y, spot.Z)
					return CFrame.lookAt(origin, origin - across)
				end
			end
		end
	end
	warn(string.format("[Scenery] No room beside %s segment %d", roadId, segment))
	return nil
end

local function foundation(parent, cf, width, depth)
	part(parent, "Foundation", Vector3.new(width, 8, depth), cf * CFrame.new(0, -3.6, 0), CONCRETE, Enum.Material.Concrete)
end

local function windows(parent, cf, width, depth, floors, columns, floorHeight)
	for floor = 0, floors - 1 do
		for column = 1, columns do
			local x = -width / 2 + width * (column - 0.5) / columns
			local y = 5 + floor * floorHeight
			for _, z in ipairs({ -depth / 2 - 0.1, depth / 2 + 0.1 }) do
				part(parent, "WindowFrame", Vector3.new(4.4, 5, 0.2), cf * CFrame.new(x, y, z), rgb(205, 200, 184), Enum.Material.Wood, false)
				part(parent, "Window", Vector3.new(3.8, 4.4, 0.3), cf * CFrame.new(x, y, z), GLASS, Enum.Material.Glass, false)
				part(parent, "WindowBar", Vector3.new(0.25, 4.4, 0.4), cf * CFrame.new(x, y, z), rgb(205, 200, 184), Enum.Material.Wood, false)
			end
		end
	end
end

-- ---------------------------------------------------------------- buildings

local function panelBlock(folder, cf, floors, name)
	local m = model(folder, name)
	local width, depth, floorHeight = 72, 26, 10
	local height = floors * floorHeight + 2
	foundation(m, cf, width + 1, depth + 1)
	part(m, "Body", Vector3.new(width, height, depth), cf * CFrame.new(0, height / 2, 0), rgb(176, 172, 160), Enum.Material.Concrete)
	part(m, "Roof", Vector3.new(width + 2, 1, depth + 2), cf * CFrame.new(0, height + 0.5, 0), rgb(66, 66, 64), Enum.Material.Slate)
	for seam = 1, floors - 1 do
		part(m, "PanelSeam", Vector3.new(width + 0.2, 0.25, depth + 0.2), cf * CFrame.new(0, seam * floorHeight + 0.5, 0), rgb(110, 106, 98), Enum.Material.Concrete, false)
	end
	windows(m, cf, width, depth, floors, 9, floorHeight)
	for floor = 1, floors - 1 do
		for _, x in ipairs({ -24, 8, 32 }) do
			local color = ({ MINT, OCHRE, BLUE, rgb(150, 92, 74) })[random:NextInteger(1, 4)]
			part(m, "Balcony", Vector3.new(7, 3.2, 2.6), cf * CFrame.new(x, floor * floorHeight + 2.4, -depth / 2 - 1.3), color, Enum.Material.Metal)
		end
	end
	for _, x in ipairs({ -16, 16 }) do
		part(m, "Door", Vector3.new(5, 7.5, 0.4), cf * CFrame.new(x, 3.75, -depth / 2 - 0.2), DARK_WOOD, Enum.Material.Wood, false)
		part(m, "Canopy", Vector3.new(9, 0.6, 4), cf * CFrame.new(x, 8.4, -depth / 2 - 2), CONCRETE, Enum.Material.Concrete)
		part(m, "Antenna", Vector3.new(0.2, 7, 0.2), cf * CFrame.new(x, height + 4.5, 0), METAL, Enum.Material.Metal, false)
		part(m, "AntennaBar", Vector3.new(4, 0.2, 0.2), cf * CFrame.new(x, height + 7, 0), METAL, Enum.Material.Metal, false)
	end
end

local function garageRow(folder, cf, count)
	local m = model(folder, "GarageRow")
	local bay = 11
	foundation(m, cf, count * bay, 18)
	for i = 1, count do
		local x = (i - (count + 1) / 2) * bay
		local wall = if i % 3 == 0 then RED_BRICK else WHITE_BRICK
		part(m, "Garage", Vector3.new(bay - 0.2, 10, 18), cf * CFrame.new(x, 5, 0), wall, Enum.Material.Brick)
		part(m, "Roof", Vector3.new(bay, 0.6, 19), cf * CFrame.new(x, 10.3 + (i % 2) * 0.15, 0), ASBESTOS, Enum.Material.CorrodedMetal)
		local doorColor = ({ RUST, BLUE, MINT, METAL, rgb(112, 60, 50) })[random:NextInteger(1, 5)]
		local door = part(m, "Door", Vector3.new(8, 8, 0.4), cf * CFrame.new(x, 4, -9.2), doorColor, Enum.Material.CorrodedMetal)
		part(m, "DoorSplit", Vector3.new(0.2, 8, 0.1), cf * CFrame.new(x, 4, -9.45), rgb(40, 36, 32), Enum.Material.Metal, false)
		sign(door, tostring(i + 10), rgb(225, 220, 200))
	end
end

local function shopfront(folder, cf, title, width, wallColor, name)
	local m = model(folder, name)
	foundation(m, cf, width, 20)
	part(m, "Body", Vector3.new(width, 13, 20), cf * CFrame.new(0, 6.5, 0), wallColor, Enum.Material.Brick)
	gable(m, width + 2, 23, 6, cf * CFrame.new(0, 13, 0), ASBESTOS, Enum.Material.CorrodedMetal)
	windows(m, cf, width, 20, 1, math.floor(width / 10), 10)
	part(m, "Door", Vector3.new(5, 8, 0.8), cf * CFrame.new(0, 4, -10.1), DARK_WOOD, Enum.Material.Wood, false)
	local board = part(m, "Board", Vector3.new(width * 0.75, 3, 0.4), cf * CFrame.new(0, 10.8, -10.4), rgb(120, 46, 40), Enum.Material.Wood, false)
	sign(board, title, rgb(238, 228, 196))
	part(m, "Step", Vector3.new(10, 0.8, 4), cf * CFrame.new(0, 0.4, -12), CONCRETE, Enum.Material.Concrete)
end

local function kiosk(folder, cf)
	local m = model(folder, "Kiosk")
	foundation(m, cf, 10, 8)
	part(m, "Body", Vector3.new(10, 9, 8), cf * CFrame.new(0, 4.5, 0), BLUE, Enum.Material.Metal)
	part(m, "Counter", Vector3.new(7, 3.4, 0.3), cf * CFrame.new(0, 5, -4.1), GLASS, Enum.Material.Glass, false)
	part(m, "Roof", Vector3.new(12, 0.7, 10), cf * CFrame.new(0, 9.4, -0.5), rgb(200, 196, 184), Enum.Material.Metal)
	local board = part(m, "Board", Vector3.new(9, 1.6, 0.3), cf * CFrame.new(0, 8, -4.3), rgb(222, 214, 190), Enum.Material.Wood, false)
	sign(board, "NEWS · LOTTERY", rgb(120, 40, 34))
end

local function petrolStation(folder, cf)
	local m = model(folder, "PetrolStation")
	foundation(m, cf, 40, 30)
	part(m, "Apron", Vector3.new(40, 0.3, 30), cf * CFrame.new(0, 0.3, 0), rgb(104, 100, 94), Enum.Material.Concrete)
	for _, x in ipairs({ -12, 12 }) do
		post(m, "Column", 13, 1.2, cf * CFrame.new(x, 6.5, -3), rgb(214, 208, 190), Enum.Material.Metal)
	end
	local canopy = part(m, "Canopy", Vector3.new(34, 2.4, 18), cf * CFrame.new(0, 14, -3), rgb(170, 52, 42), Enum.Material.Metal)
	sign(canopy, "PETROL STATION", rgb(240, 232, 204))
	for _, x in ipairs({ -6, 6 }) do
		local pump = part(m, "Pump", Vector3.new(2.6, 6, 1.8), cf * CFrame.new(x, 3.4, -3), OCHRE, Enum.Material.CorrodedMetal)
		sign(pump, if x < 0 then "A-76" else "A-93", rgb(40, 34, 28))
	end
	part(m, "Booth", Vector3.new(14, 9, 8), cf * CFrame.new(0, 4.8, 10), WHITE_BRICK, Enum.Material.Brick)
	local prices = part(m, "PriceBoard", Vector3.new(6, 4, 0.3), cf * CFrame.new(17, 6, -13), rgb(222, 214, 190), Enum.Material.Wood)
	sign(prices, "A-76  1,15 Lt\nA-93  1,40 Lt", rgb(40, 34, 28))
	post(m, "PricePost", 4, 0.5, cf * CFrame.new(17, 2, -13), METAL, Enum.Material.Metal)
end

local function cowshed(folder, cf)
	local m = model(folder, "KolkhozCowshed")
	foundation(m, cf, 96, 28)
	part(m, "Body", Vector3.new(96, 11, 28), cf * CFrame.new(0, 5.5, 0), WHITE_BRICK, Enum.Material.Brick)
	gable(m, 98, 32, 9, cf * CFrame.new(0, 11, 0), ASBESTOS, Enum.Material.CorrodedMetal)
	for x = -40, 40, 10 do
		part(m, "Window", Vector3.new(4, 2.4, 0.4), cf * CFrame.new(x, 7, -14.1), if random:NextNumber() < 0.3 then rgb(30, 28, 26) else GLASS, Enum.Material.Glass, false)
	end
	for _, x in ipairs({ -45, 0, 45 }) do
		part(m, "Gate", Vector3.new(6, 8, 0.5), cf * CFrame.new(x, 4, -14.2), RUST, Enum.Material.CorrodedMetal, false)
	end
	local slogan = part(m, "Slogan", Vector3.new(30, 2.4, 0.3), cf * CFrame.new(-22, 10, -14.3), WHITE_BRICK, Enum.Material.Brick, false)
	sign(slogan, "DAWN COLLECTIVE FARM", rgb(142, 72, 62))
end

local function waterTower(folder, cf)
	local m = model(folder, "WaterTower")
	foundation(m, cf, 12, 12)
	post(m, "Shaft", 56, 8, cf * CFrame.new(0, 28, 0), RED_BRICK, Enum.Material.Brick)
	post(m, "Tank", 16, 18, cf * CFrame.new(0, 63, 0), RUST, Enum.Material.CorrodedMetal)
	post(m, "Lid", 1.5, 20, cf * CFrame.new(0, 71.5, 0), METAL, Enum.Material.Metal)
	-- Stork nest and stork on top
	post(m, "Nest", 2, 9, cf * CFrame.new(0, 73.2, 0), DARK_WOOD, Enum.Material.Wood, false)
	ball(m, "StorkBody", Vector3.new(2, 2, 4), cf * CFrame.new(0, 77, 0), rgb(232, 230, 220), nil, false)
	ball(m, "StorkWing", Vector3.new(2.2, 1.2, 2.4), cf * CFrame.new(0, 77.1, 1), rgb(30, 30, 30), nil, false)
	part(m, "StorkNeck", Vector3.new(0.5, 2.6, 0.5), cf * CFrame.new(0, 78.5, -1.7), rgb(232, 230, 220), nil, false)
	part(m, "StorkBeak", Vector3.new(0.3, 0.3, 2), cf * CFrame.new(0, 79.7, -2.8), rgb(196, 72, 40), nil, false)
	for _, x in ipairs({ -0.5, 0.5 }) do
		part(m, "StorkLeg", Vector3.new(0.2, 2.4, 0.2), cf * CFrame.new(x, 75, 0), rgb(196, 72, 40), nil, false)
	end
end

local function chimney(folder, cf)
	local m = model(folder, "BoilerChimney")
	foundation(m, cf, 28, 20)
	part(m, "BoilerHouse", Vector3.new(26, 14, 18), cf * CFrame.new(0, 7, 0), WHITE_BRICK, Enum.Material.Brick)
	for i = 0, 9 do
		post(m, "Stack", 10, 8 - i * 0.35, cf * CFrame.new(18, 5 + i * 10, 0), if i >= 7 and i % 2 == 1 then rgb(214, 208, 196) else RED_BRICK, Enum.Material.Brick)
	end
	local smoke = Instance.new("Smoke")
	smoke.Color = rgb(150, 148, 144)
	smoke.Opacity = 0.18
	smoke.Size = 6
	smoke.RiseVelocity = 7
	smoke.Parent = part(m, "SmokeSource", Vector3.new(3, 1, 3), cf * CFrame.new(18, 101, 0), METAL, Enum.Material.Metal, false)
end

local function cross(folder, cf)
	local m = model(folder, "WaysideCross")
	foundation(m, cf, 5, 5)
	post(m, "Pillar", 13, 1.2, cf * CFrame.new(0, 6.5, 0), DARK_WOOD, Enum.Material.Wood)
	gable(m, 5, 4, 1.8, cf * CFrame.new(0, 13, 0), WOOD, Enum.Material.WoodPlanks)
	part(m, "Upright", Vector3.new(0.4, 4, 0.4), cf * CFrame.new(0, 16.6, 0), METAL, Enum.Material.Metal, false)
	part(m, "Arm", Vector3.new(2.4, 0.4, 0.4), cf * CFrame.new(0, 17.4, 0), METAL, Enum.Material.Metal, false)
	for x = -3, 3 do
		part(m, "Fence", Vector3.new(0.3, 2.4, 0.3), cf * CFrame.new(x, 1.2, -3), WOOD, Enum.Material.Wood, false)
		ball(m, "Flower", Vector3.new(0.7, 0.7, 0.7), cf * CFrame.new(x * 0.8, 0.8, -2.2), if x % 2 == 0 then rgb(196, 62, 48) else rgb(222, 188, 66), nil, false)
	end
end

-- ---------------------------------------------------------------- vehicles and clutter

local function wheel(parent, cf, diameter, width)
	local p = part(parent, "Wheel", Vector3.new(width, diameter, diameter), cf, rgb(28, 27, 26), Enum.Material.Rubber)
	p.Shape = Enum.PartType.Cylinder
end

local function oldCar(folder, cf, color)
	local m = model(folder, "OldSedan")
	part(m, "Lower", Vector3.new(14, 2.6, 6.4), cf * CFrame.new(0, 2.5, 0), color, Enum.Material.Metal)
	part(m, "Cabin", Vector3.new(7, 2.4, 6), cf * CFrame.new(0.8, 5, 0), GLASS, Enum.Material.Glass)
	part(m, "CabinRoof", Vector3.new(7.2, 0.4, 6.2), cf * CFrame.new(0.8, 6.3, 0), color, Enum.Material.Metal)
	for _, x in ipairs({ -2.6, 0.8, 4.2 }) do
		part(m, "Pillar", Vector3.new(0.4, 2.4, 6.1), cf * CFrame.new(x, 5, 0), color, Enum.Material.Metal, false)
	end
	for _, x in ipairs({ -7.2, 7.2 }) do
		part(m, "Bumper", Vector3.new(0.5, 0.6, 6.6), cf * CFrame.new(x, 1.8, 0), rgb(168, 170, 168), Enum.Material.Metal)
	end
	for _, x in ipairs({ -4.6, 4.6 }) do
		for _, z in ipairs({ -3, 3 }) do
			wheel(m, cf * CFrame.new(x, 1.4, z) * CFrame.Angles(0, math.pi / 2, 0), 2.8, 1)
		end
	end
	for _, z in ipairs({ -2.2, 2.2 }) do
		ball(m, "Headlight", Vector3.new(0.5, 1, 1), cf * CFrame.new(-7.1, 2.9, z), rgb(224, 216, 184), Enum.Material.Glass, false)
	end
end

local function tractor(folder, cf)
	local m = model(folder, "Tractor")
	local paint = rgb(70, 106, 138)
	part(m, "Chassis", Vector3.new(11, 1.6, 3.4), cf * CFrame.new(0, 3.2, 0), METAL, Enum.Material.CorrodedMetal)
	part(m, "Hood", Vector3.new(6, 2.6, 3), cf * CFrame.new(-2.6, 5.2, 0), paint, Enum.Material.Metal)
	part(m, "Cab", Vector3.new(4.6, 4.8, 4.6), cf * CFrame.new(3, 7.6, 0), GLASS, Enum.Material.Glass)
	part(m, "CabRoof", Vector3.new(5.2, 0.5, 5.2), cf * CFrame.new(3, 10.2, 0), rgb(212, 204, 184), Enum.Material.Metal)
	post(m, "Exhaust", 5, 0.6, cf * CFrame.new(-1, 8.5, 1), RUST, Enum.Material.CorrodedMetal, false)
	for _, z in ipairs({ -3.2, 3.2 }) do
		wheel(m, cf * CFrame.new(3.4, 3.6, z) * CFrame.Angles(0, math.pi / 2, 0), 7.2, 1.8)
		wheel(m, cf * CFrame.new(-4.4, 2, z * 0.85) * CFrame.Angles(0, math.pi / 2, 0), 4, 1.2)
	end
end

local function milkStand(folder, cf)
	local m = model(folder, "MilkStand")
	foundation(m, cf, 9, 6)
	part(m, "Deck", Vector3.new(9, 0.6, 6), cf * CFrame.new(0, 3, 0), WOOD, Enum.Material.WoodPlanks)
	for _, x in ipairs({ -4, 4 }) do
		for _, z in ipairs({ -2.5, 2.5 }) do
			part(m, "Leg", Vector3.new(0.6, 3, 0.6), cf * CFrame.new(x, 1.5, z), DARK_WOOD, Enum.Material.Wood)
		end
	end
	for i = -1, 1 do
		post(m, "MilkCan", 2.8, 1.7, cf * CFrame.new(i * 2.4, 4.7, 0), rgb(166, 170, 168), Enum.Material.Metal)
		post(m, "CanNeck", 0.7, 0.9, cf * CFrame.new(i * 2.4, 6.4, 0), rgb(166, 170, 168), Enum.Material.Metal)
	end
end

local function hayStack(folder, cf)
	local m = model(folder, "HayStack")
	post(m, "Pole", 14, 0.5, cf * CFrame.new(0, 7, 0), DARK_WOOD, Enum.Material.Wood)
	ball(m, "Hay", Vector3.new(10, 8, 10), cf * CFrame.new(0, 3.4, 0), STRAW, Enum.Material.Grass)
	ball(m, "HayTop", Vector3.new(6.5, 7, 6.5), cf * CFrame.new(0, 7.8, 0), STRAW, Enum.Material.Grass, false)
end

local function jump(folder, cf, name)
	local m = model(folder, name)
	-- Dirt ramp rising away from the road, with a matching landing slope.
	part(m, "TakeOff", Vector3.new(12, 3, 16), cf * CFrame.new(0, 1.3, -14), rgb(112, 90, 66), Enum.Material.Ground, true, "WedgePart")
	part(m, "Landing", Vector3.new(12, 3, 22), cf * CFrame.new(0, 1.3, 15) * CFrame.Angles(0, math.pi, 0), rgb(112, 90, 66), Enum.Material.Ground, true, "WedgePart")
	for _, x in ipairs({ -8, 8 }) do
		wheel(m, cf * CFrame.new(x, 1, -22) * CFrame.Angles(0, 0, math.pi / 2), 3.4, 1.2)
		post(m, "FlagPole", 8, 0.3, cf * CFrame.new(x, 4, -6), METAL, Enum.Material.Metal, false)
		part(m, "Flag", Vector3.new(2.4, 1.4, 0.1), cf * CFrame.new(x + 1.3, 7.2, -6), rgb(190, 58, 44), Enum.Material.Fabric, false)
	end
end

local function roadSign(folder, cf, text)
	local m = model(folder, "RoadSign")
	for _, x in ipairs({ -4, 4 }) do
		post(m, "Post", 7, 0.4, cf * CFrame.new(x, 3.5, 0), METAL, Enum.Material.Metal)
	end
	local plate = part(m, "Plate", Vector3.new(11, 3, 0.3), cf * CFrame.new(0, 7, 0), rgb(230, 228, 218), Enum.Material.Metal)
	sign(plate, text, rgb(26, 28, 30))
	sign(plate, text, rgb(26, 28, 30), Enum.NormalId.Back)
end

-- ---------------------------------------------------------------- nature

local function tree(folder, position, kind, full)
	return TreeModels.build(folder, kind, position, random, full)
end

local function pickKind(roadId)
	local roll = random:NextNumber()
	if roadId == "R2" or roadId == "R1" then
		return if roll < 0.5 then "Birch" elseif roll < 0.7 then "Oak" elseif roll < 0.85 then "Pine" else "Spruce"
	end
	return if roll < 0.3 then "Birch" elseif roll < 0.45 then "Oak" elseif roll < 0.75 then "Pine" else "Spruce"
end

local function forests(folder)
	local count = 0
	-- Trees line the lanes so every ride passes through scenery.
	for id, road in pairs(RoadNetworkData.getAllRoads()) do
		for i = 1, #road.points - 1 do
			local steps = math.floor((road.points[i + 1] - road.points[i]).Magnitude / 34)
			for s = 1, steps do
				for _, side in ipairs({ -1, 1 }) do
					if random:NextNumber() < 0.8 and count < 1800 then
						local position, tangent = RoadNetworkData.evaluateSegment(id, i, s / (steps + 1))
						local across = Vector3.new(-tangent.Z, 0, tangent.X).Unit * side
						local spot = position + across * (road.width / 2 + random:NextNumber(14, 46))
							+ Vector3.new(random:NextNumber(-9, 9), 0, random:NextNumber(-9, 9))
						if isClear(spot.X, spot.Z, 5) then
							local y = groundAt(spot.X, spot.Z)
							if y then
								tree(folder, Vector3.new(spot.X, y, spot.Z), pickKind(id), count < 700)
								count += 1
								if count % 25 == 0 then
									task.wait()
								end
							end
						end
					end
				end
			end
		end
	end
	return count
end

local function hayFields(folder)
	for _, field in ipairs({ Vector2.new(2600, 150), Vector2.new(-2750, 1050), Vector2.new(-1550, 2750), Vector2.new(-900, 150) }) do
		local placed = 0
		for _ = 1, 60 do
			local x = field.X + random:NextNumber(-170, 170)
			local z = field.Y + random:NextNumber(-170, 170)
			if placed < 10 and isClear(x, z, 8) then
				local y = groundAt(x, z)
				if y then
					table.insert(occupied, { x = x, z = z, radius = 8 })
					hayStack(folder, CFrame.new(x, y - 0.3, z))
					placed += 1
				end
			end
		end
	end
end

-- ---------------------------------------------------------------- homesteads and woods

local function homestead(folder, cf, variant)
	local m = model(folder, "Homestead")
	local home = if variant % 3 == 0 then HouseModels.brick(variant) elseif variant % 3 == 1 then HouseModels.cottage(variant) else HouseModels.timber(variant)
	home:PivotTo(cf * CFrame.new(0, 1, 4) * home:GetPivot())
	home.Parent = m
	-- Front fence with a gate gap, side shed, woodpile and apple tree
	for x = -30, 30, 2 do
		if math.abs(x) > 5 then
			part(m, "Picket", Vector3.new(0.5, 3.4, 0.25), cf * CFrame.new(x, 1.5, -30), WOOD, Enum.Material.WoodPlanks, false)
		end
	end
	for _, x in ipairs({ -18, 18 }) do
		part(m, "Rail", Vector3.new(25, 0.3, 0.3), cf * CFrame.new(x, 2.2, -29.8), WOOD, Enum.Material.Wood)
	end
	local shed = cf * CFrame.new(23, 0, 14)
	foundation(m, shed, 11, 15)
	part(m, "Shed", Vector3.new(11, 8, 15), shed * CFrame.new(0, 4, 0), DARK_WOOD, Enum.Material.WoodPlanks)
	gable(m, 13, 17, 4, shed * CFrame.new(0, 8, 0), ASBESTOS, Enum.Material.CorrodedMetal)
	for row = 0, 2 do
		for i = 0, 6 - row do
			local log = part(m, "Firewood", Vector3.new(3, 1, 1), cf * CFrame.new(-22 + i + row * 0.5, 0.5 + row * 0.85, 12) * CFrame.Angles(0, math.pi / 2, 0), rgb(150, 112, 74), Enum.Material.Wood)
			log.Shape = Enum.PartType.Cylinder
		end
	end
	local apple = cf * CFrame.new(-22, 0, -14)
	post(m, "Trunk", 7, 1.2, apple * CFrame.new(0, 3, 0), DARK_WOOD, Enum.Material.Wood)
	ball(m, "Crown", Vector3.new(11, 8, 11), apple * CFrame.new(0, 9, 0), rgb(94, 118, 62), Enum.Material.Grass, false)
	for i = 1, 6 do
		ball(m, "Apple", Vector3.new(0.7, 0.7, 0.7), apple * CFrame.new(math.cos(i) * 5, 7.5 + i % 3, math.sin(i) * 5), rgb(186, 56, 44), nil, false)
	end
end

local function church(folder, cf)
	local m = model(folder, "Church")
	local white = rgb(212, 206, 190)
	local roof = rgb(130, 62, 48)
	foundation(m, cf, 36, 62)
	part(m, "Nave", Vector3.new(30, 26, 48), cf * CFrame.new(0, 13, 6), white, Enum.Material.Concrete)
	gable(m, 50, 33, 14, cf * CFrame.new(0, 26, 6) * CFrame.Angles(0, math.pi / 2, 0), roof, Enum.Material.CorrodedMetal)
	for _, x in ipairs({ -10, 10 }) do
		part(m, "Tower", Vector3.new(10, 50, 10), cf * CFrame.new(x, 25, -22), white, Enum.Material.Concrete)
		for tier = 0, 3 do
			part(m, "Spire", Vector3.new(9 - tier * 2.3, 4, 9 - tier * 2.3), cf * CFrame.new(x, 52 + tier * 4, -22), roof, Enum.Material.CorrodedMetal)
		end
		part(m, "CrossUp", Vector3.new(0.5, 5, 0.5), cf * CFrame.new(x, 68, -22), OCHRE, Enum.Material.Metal, false)
		part(m, "CrossArm", Vector3.new(3, 0.5, 0.5), cf * CFrame.new(x, 69, -22), OCHRE, Enum.Material.Metal, false)
		part(m, "TowerWindow", Vector3.new(3, 8, 0.4), cf * CFrame.new(x, 38, -27.1), GLASS, Enum.Material.Glass, false)
	end
	part(m, "Door", Vector3.new(8, 13, 0.6), cf * CFrame.new(0, 6.5, -18.2), DARK_WOOD, Enum.Material.WoodPlanks, false)
	for _, x in ipairs({ -15.2, 15.2 }) do
		for _, z in ipairs({ -6, 6, 18 }) do
			part(m, "NaveWindow", Vector3.new(0.4, 11, 4), cf * CFrame.new(x, 14, z), GLASS, Enum.Material.Glass, false)
		end
	end
end

local function woods(folder)
	local count = 0
	local fullTrees = 0
	for clump = 1, 120 do
		local clumpCount = 0
		local cx, cz = random:NextNumber(-4700, 4700), random:NextNumber(-4700, 4700)
		-- Each wood has its own mix: birch groves, dark spruce, pine or old oaks.
		local mix = random:NextNumber()
		local grid = {}
		for _ = 1, 140 do
			local angle, distance = random:NextNumber(0, math.pi * 2), math.sqrt(random:NextNumber()) * 190
			local x, z = cx + math.cos(angle) * distance, cz + math.sin(angle) * distance
			local key = math.floor(x / 14) * 10000 + math.floor(z / 14)
			if clumpCount < 32 and not grid[key] and isClear(x, z, 8) then
				local y = groundAt(x, z)
				if y then
					grid[key] = true
					local roll = random:NextNumber()
					local kind
					if mix < 0.25 then
						kind = if roll < 0.7 then "Birch" elseif roll < 0.85 then "Oak" else "Pine"
					elseif mix < 0.55 then
						kind = if roll < 0.7 then "Spruce" elseif roll < 0.9 then "Pine" else "Birch"
					elseif mix < 0.85 then
						kind = if roll < 0.7 then "Pine" elseif roll < 0.85 then "Spruce" else "Birch"
					else
						kind = if roll < 0.55 then "Oak" elseif roll < 0.8 then "Birch" else "Pine"
					end
					-- Woods near a road show their detail; the far interior uses the lighter version.
					local full = fullTrees < 700 and RoadClearance.nearest(x, z, 60) < 60
					if full then
						fullTrees += 1
					end
					tree(folder, Vector3.new(x, y, z), kind, full)
					count += 1
					clumpCount += 1
					if count % 2 == 0 then
						local fx, fz = x + random:NextNumber(-9, 9), z + random:NextNumber(-9, 9)
						local fy = groundAt(fx, fz)
						if fy and isClear(fx, fz, 4) then
							TreeModels.undergrowth(folder, Vector3.new(fx, fy, fz), random)
						end
					end
					if count % 40 == 0 then
						task.wait()
					end
				end
			end
		end
	end
	return count
end

-- ---------------------------------------------------------------- bike day upgrades

local function place(roadId, segment, t, side, offset, radius, builder)
	local cf = roadside(roadId, segment, t, side, offset, radius)
	if cf then
		builder(cf)
	end
end

-- Free spot beside a road for features that follow the ground piece by piece.
local function openSpot(roadId, segment, t, side, offset, radius)
	local road = RoadNetworkData.getRoad(roadId)
	if not road then
		return nil
	end
	segment = math.clamp(segment, 1, #road.points - 1)
	for attempt = 0, 19 do
		local position, tangent = RoadNetworkData.evaluateSegment(roadId, segment, math.clamp(t + ((attempt % 5) - 2) * 0.18, 0, 1))
		local flat = Vector3.new(tangent.X, 0, tangent.Z).Unit
		local across = Vector3.new(-flat.Z, 0, flat.X) * (if attempt % 10 < 5 then side else -side)
		local spot = position + across * (road.width / 2 + offset + radius + math.floor(attempt / 10) * 30)
		if isClear(spot.X, spot.Z, radius) then
			local y = groundAt(spot.X, spot.Z)
			if y then
				table.insert(occupied, { x = spot.X, z = spot.Z, radius = radius })
				local origin = Vector3.new(spot.X, y, spot.Z)
				return CFrame.lookAt(origin, origin - across)
			end
		end
	end
	warn(string.format("[Scenery] No open ground beside %s segment %d", roadId, segment))
	return nil
end

-- The frame moved onto the ground under (x, z) of cf, keeping cf's heading.
local function snap(cf, x, z)
	local position = (cf * CFrame.new(x, 0, z)).Position
	local y = groundAt(position.X, position.Z)
	if not y then
		return nil
	end
	return CFrame.new(position.X, y, position.Z) * cf.Rotation
end

local FLAG_COLOURS = { rgb(190, 58, 44), rgb(214, 175, 48), rgb(62, 108, 70), rgb(225, 220, 200) }

-- Banner arch over the village street and a meeting ground beside the spawn.
local function bikeDayGrounds(folder)
	local m = model(folder, "BikeDayGrounds")
	local road = RoadNetworkData.getRoad("R2")
	local position, tangent = RoadNetworkData.evaluateSegment("R2", 4, 0.14)
	local flat = Vector3.new(tangent.X, 0, tangent.Z).Unit
	local across = Vector3.new(-flat.Z, 0, flat.X)
	local half = road.width / 2 + 4
	local top = position.Y + 16
	for _, side in ipairs({ -1, 1 }) do
		local foot = position + across * side * half
		local y = groundAt(foot.X, foot.Z) or position.Y
		post(m, "ArchPost", top - y + 2, 1, CFrame.new(foot.X, (top + y) / 2, foot.Z), RED_BRICK, Enum.Material.Wood)
	end
	local centre = Vector3.new(position.X, top, position.Z)
	local banner = part(m, "Banner", Vector3.new(half * 2, 3.6, 0.4), CFrame.lookAt(centre, centre + flat), rgb(160, 44, 36), Enum.Material.Fabric, false)
	sign(banner, "SOVIET BIKE DAY", rgb(244, 232, 196))
	sign(banner, "MOTORCYCLE FESTIVAL", rgb(244, 232, 196), Enum.NormalId.Back)
	for index = 0, 14 do
		local x = -half + index * half / 7
		part(m, "Pennant", Vector3.new(0.8, 1, 0.1), CFrame.lookAt(centre, centre + flat) * CFrame.new(x, -2.4, 0) * CFrame.Angles(0, 0, math.pi / 4), FLAG_COLOURS[index % 4 + 1], Enum.Material.Fabric, false)
	end

	-- Stalls, benches, flags and a campfire along the far side of the spawn.
	local here, heading = RoadNetworkData.evaluateSegment("R2", 4, 0.06)
	local along = Vector3.new(heading.X, 0, heading.Z).Unit
	local away = -Vector3.new(-along.Z, 0, along.X) -- the side clear of the northern road
	-- The spawn house, its yard and the parts shop stand on one side of the street, and they were
	-- being built over by this row of stalls. Pick a spot for the row that is clear of them and of roads:
	-- beside the stalls' usual place if the house is across the street, otherwise further along the
	-- street past the yard, then past the shop, then across the street.
	local houseSide = PlayerSpawnManager.roadsideDirection()
	local candidates = {}
	if away:Dot(houseSide) < 0 then
		table.insert(candidates, { side = away, shift = 0 })
	end
	table.insert(candidates, { side = away, shift = 110 })
	table.insert(candidates, { side = away, shift = -135 })
	table.insert(candidates, { side = -away, shift = 0 })
	table.insert(candidates, { side = -away, shift = 110 })
	local reserved = PlayerSpawnManager.reservedAreas()
	local chosen = candidates[1]
	local bestScore = -math.huge
	for _, candidate in ipairs(candidates) do
		local centre = here + candidate.side * 40 + along * candidate.shift
		local score = math.huge
		for dx = -46, 46, 23 do
			for dz = -10, 10, 10 do
				local point = centre + along * dx + candidate.side * dz
				score = math.min(score, (RoadClearance.nearest(point.X, point.Z, 60)))
				for _, area in ipairs(reserved) do
					score = math.min(score, math.sqrt((point.X - area.x) ^ 2 + (point.Z - area.z) ^ 2) - area.radius)
				end
			end
		end
		if score > bestScore then
			chosen, bestScore = candidate, score
		end
		if score >= 8 then
			break
		end
	end
	away = chosen.side
	local base = here + away * 40 + along * chosen.shift
	local frame = CFrame.lookAt(base, base - away)
	table.insert(occupied, { x = base.X, z = base.Z, radius = 50 })
	for index, x in ipairs({ -30, -10, 10, 30 }) do
		local cf = snap(frame, x, 6)
		if cf then
			foundation(m, cf, 11, 6)
			part(m, "Counter", Vector3.new(10, 3, 3), cf * CFrame.new(0, 1.5, 0), WOOD, Enum.Material.WoodPlanks)
			for _, px in ipairs({ -4.8, 4.8 }) do
				post(m, "StallPost", 9, 0.4, cf * CFrame.new(px, 4.5, 1), DARK_WOOD, Enum.Material.Wood)
			end
			part(m, "Awning", Vector3.new(12, 0.3, 7), cf * CFrame.new(0, 9, 0) * CFrame.Angles(math.rad(-8), 0, 0), FLAG_COLOURS[index], Enum.Material.Fabric, false)
			local board = part(m, "StallSign", Vector3.new(8, 1.6, 0.2), cf * CFrame.new(0, 7.6, -3.4), rgb(225, 220, 200), Enum.Material.Wood, false)
			sign(board, ({ "KVASS", "PARTS", "KEBABS", "PETROL" })[index], rgb(40, 36, 30))
		end
	end
	for _, x in ipairs({ -40, -20, 20, 40 }) do
		local cf = snap(frame, x, -4)
		if cf then
			post(m, "FlagPole", 18, 0.35, cf * CFrame.new(0, 9, 0), METAL, Enum.Material.Metal)
			part(m, "Flag", Vector3.new(4, 2.4, 0.1), cf * CFrame.new(2.1, 16.6, 0), FLAG_COLOURS[(x // 20) % 4 + 1], Enum.Material.Fabric, false)
			part(m, "Bench", Vector3.new(7, 0.5, 1.6), cf * CFrame.new(6, 1.4, 2), WOOD, Enum.Material.WoodPlanks)
			for _, lx in ipairs({ 3.4, 8.6 }) do
				part(m, "BenchLeg", Vector3.new(0.5, 2, 1.4), cf * CFrame.new(lx, 0.2, 2), METAL, Enum.Material.Metal)
			end
		end
	end
	local fire = snap(frame, 0, -6)
	if fire then
		for i = 0, 7 do
			local angle = i * math.pi / 4
			ball(m, "FireStone", Vector3.new(1.4, 1, 1.4), fire * CFrame.new(math.cos(angle) * 2.6, 0.3, math.sin(angle) * 2.6), CONCRETE, Enum.Material.Slate)
		end
		local embers = part(m, "Embers", Vector3.new(2.4, 0.4, 2.4), fire * CFrame.new(0, 0.3, 0), rgb(60, 40, 30), Enum.Material.Wood, false)
		local flame = Instance.new("Fire")
		flame.Size = 5
		flame.Heat = 7
		flame.Parent = embers
	end
end

-- An oval dirt track marked with tyres and flags, with two jumps on each straight.
local function motocross(folder, cf)
	local m = model(folder, "Motocross")
	local dirt = rgb(112, 90, 66)
	for i = 0, 47 do
		local angle = i / 48 * math.pi * 2
		for _, size in ipairs({ 1, 0.58 }) do
			local spot = snap(cf, math.cos(angle) * 80 * size, math.sin(angle) * 52 * size)
			if spot then
				local tyre = post(m, "Tyre", 1.2, 2.8, spot * CFrame.new(0, 0.5, 0), if i % 2 == 0 then rgb(32, 32, 30) else rgb(220, 214, 196), Enum.Material.Rubber)
				tyre.Name = "Tyre"
			end
		end
	end
	for _, side in ipairs({ -1, 1 }) do
		for _, x in ipairs({ -22, 22 }) do
			local spot = snap(cf, x, side * 41)
			if spot then
				local turned = spot * CFrame.Angles(0, math.pi / 2, 0)
				part(m, "TakeOff", Vector3.new(14, 2.6, 11), turned * CFrame.new(0, 1.1, -5.5), dirt, Enum.Material.Ground, true, "WedgePart")
				part(m, "Landing", Vector3.new(14, 2.6, 11), turned * CFrame.new(0, 1.1, 5.5) * CFrame.Angles(0, math.pi, 0), dirt, Enum.Material.Ground, true, "WedgePart")
			end
		end
	end
	local gate = snap(cf, 0, -42)
	if gate then
		for _, z in ipairs({ -13, 13 }) do
			post(m, "StartPost", 13, 0.8, gate * CFrame.new(0, 5.5, z), METAL, Enum.Material.Metal)
		end
		local board = part(m, "StartBoard", Vector3.new(0.4, 3, 27), gate * CFrame.new(0, 12, 0), rgb(160, 44, 36), Enum.Material.Metal, false)
		sign(board, "START", rgb(244, 232, 196), Enum.NormalId.Right)
		sign(board, "FINISH", rgb(244, 232, 196), Enum.NormalId.Left)
	end
end

local function busStop(folder, cf)
	local m = model(folder, "BusStop")
	foundation(m, cf, 13, 7)
	part(m, "Back", Vector3.new(12, 8, 0.6), cf * CFrame.new(0, 4, 3), OCHRE, Enum.Material.Concrete)
	for _, x in ipairs({ -6, 6 }) do
		part(m, "SideWall", Vector3.new(0.6, 8, 6), cf * CFrame.new(x, 4, 0), MINT, Enum.Material.Concrete)
	end
	part(m, "Roof", Vector3.new(14, 0.8, 8), cf * CFrame.new(0, 8.4, -0.4), CONCRETE, Enum.Material.Concrete)
	part(m, "Bench", Vector3.new(10, 0.5, 1.6), cf * CFrame.new(0, 2, 1.8), WOOD, Enum.Material.WoodPlanks)
	local board = part(m, "Board", Vector3.new(7, 1.4, 0.2), cf * CFrame.new(0, 7, -4.5), rgb(230, 228, 218), Enum.Material.Metal, false)
	sign(board, "BUS STOP", rgb(26, 28, 30))
end

local function windmill(folder, cf)
	local m = model(folder, "Windmill")
	foundation(m, cf, 18, 18)
	for tier = 0, 3 do
		post(m, "Tower", 9, 17 - tier * 2.4, cf * CFrame.new(0, 4.5 + tier * 9, 0), DARK_WOOD, Enum.Material.WoodPlanks)
	end
	ball(m, "Cap", Vector3.new(11, 8, 11), cf * CFrame.new(0, 37, 0), ASBESTOS, Enum.Material.CorrodedMetal)
	for i = 0, 3 do
		local hub = cf * CFrame.new(0, 34, -7.5) * CFrame.Angles(0, 0, i * math.pi / 2 + math.pi / 4)
		part(m, "Spar", Vector3.new(0.7, 22, 0.5), hub * CFrame.new(0, 11, 0), WOOD, Enum.Material.Wood, false)
		part(m, "Sail", Vector3.new(4, 17, 0.2), hub * CFrame.new(2.2, 13, 0), WOOD, Enum.Material.WoodPlanks, false)
	end
end

local function radioMast(folder, cf)
	local m = model(folder, "RadioMast")
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	foundation(m, cf, 14, 14)
	for tier = 0, 11 do
		local colour = if tier % 2 == 0 then rgb(176, 60, 46) else rgb(220, 216, 204)
		part(m, "Mast", Vector3.new(5 - tier * 0.32, 16, 5 - tier * 0.32), cf * CFrame.new(0, 8 + tier * 16, 0), colour, Enum.Material.Metal)
	end
	local beacon = ball(m, "Beacon", Vector3.new(3, 3, 3), cf * CFrame.new(0, 194, 0), rgb(220, 50, 40), Enum.Material.Neon, false)
	local light = Instance.new("PointLight")
	light.Color = beacon.Color
	light.Range = 30
	light.Parent = beacon
end

-- Rows of ripe grain or potato ridges that follow the ground.
local function cropField(folder, cf, colour, height)
	local m = model(folder, "Field")
	for row = -7, 7 do
		for column = -4, 4 do
			local spot = snap(cf, column * 9, row * 6)
			if spot then
				part(m, "Crop", Vector3.new(8.6, height, 3), spot * CFrame.new(random:NextNumber(-0.4, 0.4), height / 2 - 0.4, 0), colour, Enum.Material.Grass, false)
			end
		end
		task.wait()
	end
end

-- Flowers, bushes and boulders in the verges of every road.
local function verges(folder)
	local m = model(folder, "Verges")
	local petals = { rgb(228, 205, 64), rgb(226, 226, 216), rgb(92, 112, 186), rgb(182, 82, 96) }
	local count = 0
	for id, road in pairs(RoadNetworkData.getAllRoads()) do
		for i = 1, #road.points - 1 do
			local steps = math.floor((road.points[i + 1] - road.points[i]).Magnitude / 26)
			for s = 1, steps do
				local position, tangent = RoadNetworkData.evaluateSegment(id, i, s / (steps + 1))
				local side = if random:NextNumber() < 0.5 then -1 else 1
				local across = Vector3.new(-tangent.Z, 0, tangent.X).Unit * side
				local spot = position + across * (road.width / 2 + random:NextNumber(5, 11))
				local y = groundAt(spot.X, spot.Z)
				if y and count < 700 and isClear(spot.X, spot.Z, 0) then
					count += 1
					local roll = random:NextNumber()
					if roll < 0.55 then
						local colour = petals[random:NextInteger(1, #petals)]
						for _ = 1, 3 do
							ball(m, "Flower", Vector3.new(0.6, 0.5, 0.6), CFrame.new(spot.X + random:NextNumber(-2, 2), y + 0.4, spot.Z + random:NextNumber(-2, 2)), colour, Enum.Material.Grass, false)
						end
					elseif roll < 0.85 then
						ball(m, "Bush", Vector3.new(4, 2.6, 4) * random:NextNumber(0.7, 1.3), CFrame.new(spot.X, y + 0.6, spot.Z), rgb(78, 102, 58), Enum.Material.Grass, false)
					else
						ball(m, "Boulder", Vector3.new(3, 2, 2.6) * random:NextNumber(0.6, 1.5), CFrame.new(spot.X, y + 0.3, spot.Z), rgb(126, 122, 114), Enum.Material.Slate)
					end
					if count % 80 == 0 then
						task.wait()
					end
				end
			end
		end
	end
end

-- Landmarks claim their ground before homesteads and forests fill the rest.
local function upgrades(folder)
	bikeDayGrounds(folder)
	local function open(roadId, segment, t, side, offset, radius, builder)
		local cf = openSpot(roadId, segment, t, side, offset, radius)
		if cf then
			builder(cf)
		end
	end
	open("R11", 2, 0.2, 1, 20, 90, function(cf) motocross(folder, cf) end)
	open("R5", 4, 0.5, 1, 30, 90, function(cf) motocross(folder, cf) end)
	open("R7", 2, 0.4, -1, 40, 16, function(cf) windmill(folder, cf) end)
	open("R8", 3, 0.4, 1, 40, 16, function(cf) windmill(folder, cf) end)
	open("R2", 8, 0.5, 1, 90, 14, function(cf) radioMast(folder, cf) end)
	for _, spot in ipairs({ { "R2", 6 }, { "R1", 5 }, { "R5", 3 }, { "R7", 4 }, { "R11", 4 }, { "R6", 2 } }) do
		place(spot[1], spot[2], 0.75, -1, 9, 9, function(cf) busStop(folder, cf) end)
	end
	local grain, potato = rgb(196, 170, 92), rgb(96, 116, 62)
	for index, spot in ipairs({ { "R2", 1 }, { "R5", 2 }, { "R5", 6 }, { "R8", 2 }, { "R7", 5 }, { "R11", 5 } }) do
		open(spot[1], spot[2], 0.5, -1, 16, 52, function(cf)
			cropField(folder, cf, if index % 3 == 0 then potato else grain, if index % 3 == 0 then 1.2 else 2.4)
		end)
	end
end

-- ---------------------------------------------------------------- layout

local function homesteads(folder)
	local roads = RoadNetworkData.getAllRoads()
	local count = 0
	for number = 1, 15 do
		local id = "R" .. number
		local road = roads[id]
		if road and id ~= "R1" then
			for segment = 1, #road.points - 1 do
				-- Both sides of most lanes, at two points along each stretch, so the lanes feel lived in.
				for _, t in ipairs({ 0.3, 0.72 }) do
					for _, side in ipairs({ -1, 1 }) do
						local roll = random:NextNumber()
						if count < 170 and roll < 0.42 then
							place(id, segment, t, side, 42, 38, function(cf)
								count += 1
								homestead(folder, cf, count)
							end)
						end
					end
				end
				task.wait()
			end
		end
	end
	return count
end

-- A stone well with a little roof, bucket and crank.
local function well(folder, cf)
	local m = model(folder, "Well")
	local ring = post(m, "Ring", 3.2, 5, cf * CFrame.new(0, 1.6, 0), rgb(128, 124, 114), Enum.Material.Cobblestone)
	local water = post(m, "Water", 0.2, 3.6, cf * CFrame.new(0, 2.8, 0), rgb(40, 56, 62), Enum.Material.Glass, false)
	water.Transparency = 0.2
	for _, x in ipairs({ -2.2, 2.2 }) do
		part(m, "Upright", Vector3.new(0.45, 7, 0.45), cf * CFrame.new(x, 6, 0), DARK_WOOD, Enum.Material.Wood)
	end
	local drum = part(m, "Drum", Vector3.new(5, 0.5, 0.5), cf * CFrame.new(0, 8, 0), WOOD, Enum.Material.Wood, false)
	drum.Shape = Enum.PartType.Cylinder
	gable(m, 7, 6, 2.2, cf * CFrame.new(0, 9.3, 0) * CFrame.Angles(0, math.pi / 2, 0), rgb(112, 114, 110), Enum.Material.CorrodedMetal)
	post(m, "Bucket", 1.2, 1.1, cf * CFrame.new(1.2, 5.6, 0), rgb(120, 122, 124), Enum.Material.Metal, false)
	part(m, "Rope", Vector3.new(0.1, 3.4, 0.1), cf * CFrame.new(1.2, 7.4, 0), rgb(160, 140, 96), Enum.Material.Fabric, false)
	return m
end

-- Hamlets: three to five houses grouped round a shared yard and a well, set back from the lane,
-- with a lane-side track so the cluster reads as a real farming hamlet and not a row of single houses.
local function hamlets(folder)
	local spots = {
		{ "R4", 2, 0.5, 1 }, { "R5", 4, 0.5, -1 }, { "R6", 2, 0.5, 1 }, { "R7", 5, 0.5, 1 }, { "R8", 2, 0.5, -1 },
		{ "R9", 3, 0.5, 1 }, { "R10", 4, 0.5, -1 }, { "R11", 5, 0.4, 1 }, { "R12", 2, 0.5, 1 }, { "R13", 3, 0.5, -1 },
		{ "R14", 2, 0.5, 1 }, { "R15", 2, 0.5, -1 }, { "R3", 2, 0.8, 1 }, { "R2", 8, 0.4, -1 },
	}
	local layout = {
		{ -62, 0 }, { 0, -6 }, { 62, 0 }, { -30, 70 }, { 34, 72 },
	}
	local built = 0
	for index, spot in ipairs(spots) do
		local frame = openSpot(spot[1], spot[2], spot[3], spot[4], 30, 105)
		if frame then
			local base = (groundAt(frame.Position.X, frame.Position.Z)) or frame.Position.Y
			local houses = 3 + index % 3
			for house = 1, houses do
				local cell = layout[house]
				local at = snap(frame, cell[1], cell[2])
				if at and math.abs(at.Position.Y - base) < 7 then
					built += 1
					local m = model(folder, "HamletHouse")
					local home = if (index + house) % 3 == 0 then HouseModels.timber(index + house) elseif (index + house) % 3 == 1 then HouseModels.cottage(index + house) else HouseModels.brick(index + house)
					home:PivotTo(at * CFrame.new(0, 1, 2) * CFrame.Angles(0, ((index * 7 + house * 3) % 5 - 2) * 0.08, 0) * home:GetPivot())
					home.Parent = m
					-- Own fence line and a tree behind each house
					for x = -24, 24, 2 do
						if math.abs(x) > 4 then
							part(m, "Picket", Vector3.new(0.5, 3.2, 0.25), at * CFrame.new(x, 1.4, -22), WOOD, Enum.Material.WoodPlanks, false)
						end
					end
					local treeAt = (at * CFrame.new(random:NextNumber(-12, 12), 0, 24)).Position
					local treeY = groundAt(treeAt.X, treeAt.Z)
					if treeY then
						tree(m, Vector3.new(treeAt.X, treeY, treeAt.Z), if house % 2 == 0 then "Birch" else "Oak", true)
					end
				end
			end
			local wellAt = snap(frame, 0, 36)
			if wellAt then
				well(folder, wellAt)
			end
			-- Hay and a firewood stack for the yard
			local hayAt = snap(frame, 74, 40)
			if hayAt then
				hayStack(folder, hayAt * CFrame.new(0, -0.3, 0))
			end
			task.wait()
		end
	end
	return built
end

-- The grey grade and sky are set in WorldBootstrap; only the sun position is kept here.
local function atmosphere()
	Lighting.ClockTime = 10.5 -- flat overcast morning light
	Lighting.GeographicLatitude = 55
end

function CountrysideScenery.build()
	local old = Workspace:FindFirstChild(FOLDER_NAME)
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	folder.Parent = Workspace

	atmosphere()
	sampleRoads()
	resetOccupied()

	-- Pamiškė village: the busiest area, closest to spawn
	place("R2", 4, 0.5, 1, 40, 42, function(cf) panelBlock(folder, cf, 5, "PanelBlockA") end)
	place("R2", 5, 0.5, -1, 42, 42, function(cf) panelBlock(folder, cf, 4, "PanelBlockB") end)
	place("R2", 3, 0.4, 1, 18, 10, function(cf) kiosk(folder, cf) end)
	place("R2", 5, 0.2, 1, 30, 26, function(cf) shopfront(folder, cf, "HOUSE OF CULTURE", 44, OCHRE, "CultureHouse") end)
	place("R2", 2, 0.5, -1, 26, 20, function(cf) shopfront(folder, cf, "POST OFFICE · SAVINGS BANK", 30, MINT, "PostOffice") end)
	place("R2", 6, 0.5, 1, 26, 20, function(cf) shopfront(folder, cf, "BEER BAR", 28, RED_BRICK, "Bar") end)
	place("R2", 4, 0.9, -1, 60, 22, function(cf) chimney(folder, cf) end)
	place("R2", 3, 0.8, -1, 30, 24, function(cf) garageRow(folder, cf, 4) end)
	place("R2", 3, 0.6, 1, 8, 7, function(cf) milkStand(folder, cf) end)
	place("R2", 1, 0.6, 1, 14, 6, function(cf) cross(folder, cf) end)
	place("R2", 3, 0.1, -1, 8, 8, function(cf) roadSign(folder, cf, "PAMISKE") end)

	-- Garage cooperative
	for _, spot in ipairs({ { 2, 0.5, 1 }, { 3, 0.5, -1 }, { 4, 0.5, 1 } }) do
		place("R3", spot[1], spot[2], spot[3], 24, 36, function(cf) garageRow(folder, cf, 6) end)
	end
	place("R3", 2, 0.2, -1, 8, 8, function(cf) roadSign(folder, cf, "GARAGE COOPERATIVE") end)

	-- Regional road, collective farm and landmarks
	place("R1", 4, 0.5, 1, 28, 26, function(cf) petrolStation(folder, cf) end)
	place("R5", 2, 0.5, -1, 45, 52, function(cf) cowshed(folder, cf) end)
	place("R10", 2, 0.5, 1, 45, 52, function(cf) cowshed(folder, cf) end)
	place("R2", 7, 0.5, -1, 70, 14, function(cf) waterTower(folder, cf) end)
	place("R13", 2, 0.5, 1, 40, 14, function(cf) waterTower(folder, cf) end)
	place("R1", 3, 0.2, -1, 8, 8, function(cf) roadSign(folder, cf, "PAMISKE 2 · VILNIUS 87") end)
	place("R5", 1, 0.5, 1, 8, 8, function(cf) roadSign(folder, cf, "DAWN COLLECTIVE FARM") end)
	for index, roadId in ipairs({ "R1", "R4", "R7", "R11", "R13", "R14", "R15" }) do
		place(roadId, 2 + index % 3, 0.7, if index % 2 == 0 then 1 else -1, 10, 6, function(cf) cross(folder, cf) end)
	end

	-- Parked and forgotten vehicles
	local paints = { rgb(150, 54, 44), rgb(206, 196, 164), rgb(72, 104, 128), rgb(106, 128, 92), OCHRE }
	local parking = { { "R2", 5, 0.8 }, { "R2", 2, 0.2 }, { "R3", 3, 0.2 }, { "R6", 2, 0.5 }, { "R12", 2, 0.6 }, { "R7", 3, 0.5 } }
	for index, spot in ipairs(parking) do
		place(spot[1], spot[2], spot[3], if index % 2 == 0 then 1 else -1, 9, 8, function(cf) oldCar(folder, cf, paints[(index - 1) % #paints + 1]) end)
	end
	for _, spot in ipairs({ { "R5", 3 }, { "R10", 3 }, { "R12", 3 }, { "R6", 3 } }) do
		place(spot[1], spot[2], 0.4, 1, 16, 9, function(cf) tractor(folder, cf) end)
	end

	-- Moped jumps beside the quieter lanes
	for index, spot in ipairs({ { "R3", 1 }, { "R4", 2 }, { "R9", 2 }, { "R14", 3 }, { "R8", 2 } }) do
		place(spot[1], spot[2], 0.5, 1, 40, 28, function(cf)
			jump(folder, cf * CFrame.Angles(0, math.pi / 2, 0), "Jump_" .. index)
		end)
	end

	-- More village: church, school, flats and shops
	place("R11", 2, 0.5, 1, 50, 44, function(cf) church(folder, cf) end)
	place("R11", 3, 0.5, -1, 30, 28, function(cf) shopfront(folder, cf, "PAMISKE SCHOOL", 52, WHITE_BRICK, "School") end)
	place("R2", 6, 0.2, -1, 48, 42, function(cf) panelBlock(folder, cf, 5, "PanelBlockC") end)
	place("R11", 1, 0.5, -1, 48, 42, function(cf) panelBlock(folder, cf, 3, "PanelBlockD") end)
	place("R7", 3, 0.5, 1, 24, 18, function(cf) shopfront(folder, cf, "SHOP", 26, MINT, "NorthShop") end)
	place("R12", 2, 0.3, -1, 45, 52, function(cf) cowshed(folder, cf) end)

	upgrades(folder)
	TownExpansion.build(folder, {
		part = part, post = post, ball = ball, gable = gable, sign = sign, model = model,
		foundation = foundation, windows = windows, groundAt = groundAt, isClear = isClear,
		claim = function(x, z, radius)
			table.insert(occupied, { x = x, z = z, radius = radius })
		end,
	})
	local homes = homesteads(folder) + hamlets(folder)
	hayFields(folder)
	local trees = forests(folder) + woods(folder)
	verges(folder)
	print(string.format("[Scenery] Countryside built with %d homesteads and %d trees.", homes, trees))
end

return table.freeze(CountrysideScenery)
