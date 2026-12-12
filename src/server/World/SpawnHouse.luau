--!strict
-- The player's house beside the spawn pad: a village house with an attached garage (workbench, lift,
-- tool wall) on a levelled foundation, facing the road, with the yard in front of it.

local Workspace = game:GetService("Workspace")

-- Decoration only: if the people module fails, the market still builds without them.
local peopleLoaded, peopleModule = pcall(require, script.Parent.PeopleModels)
local PeopleModels = if peopleLoaded then peopleModule else {
	person = function(): any
		return nil
	end,
}
if not peopleLoaded then
	warn("[SpawnHouse] People module failed to load: " .. tostring(peopleModule))
end

local SpawnHouse = {}

local HOUSE_WIDTH = 22 -- the dwelling, along the road
local GARAGE_WIDTH = 20 -- the garage beside it
local TOTAL_WIDTH = HOUSE_WIDTH + GARAGE_WIDTH
local DEPTH = 16 -- away from the road
local WALL = 0.8
local HEIGHT = 10
local DOOR = 4
local DOOR_HEIGHT = 7
local GARAGE_DOOR = 12
local GARAGE_DOOR_HEIGHT = 7.5
local ROOF_RISE = 4

local rgb = Color3.fromRGB
local plaster = rgb(214, 196, 150)
local timber = rgb(112, 78, 50)
local roofColor = rgb(138, 62, 44)
local stone = rgb(128, 124, 116)
local steel = rgb(78, 80, 78)

local function groundAt(x: number, z: number): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = true
	local hit = Workspace:Raycast(Vector3.new(x, 1000, z), Vector3.new(0, -2000, 0), params)
	return if hit then hit.Position.Y else nil
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = collide ~= false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

type Site = { model: Model, frame: CFrame, floorY: number, at: (number, number, number) -> CFrame }

-- Levels a foundation under a building of the given size. `center` is the middle of the building
-- on the ground; `toRoad` is a flat unit vector pointing at the road. Local -Z is the front.
-- Returns nil when the site is not usable (no terrain, or the ground is too steep).
local function prepareSite(parent: Instance, name: string, center: Vector3, toRoad: Vector3, width: number, depth: number, maxSteep: number?): Site?
	local frame = CFrame.lookAt(Vector3.new(center.X, 0, center.Z), Vector3.new(center.X, 0, center.Z) + toRoad)
	local lowest, highest = math.huge, -math.huge
	for _, dx in ipairs({ -width / 2, 0, width / 2 }) do
		for _, dz in ipairs({ -depth / 2, 0, depth / 2 }) do
			local p = frame * Vector3.new(dx, 0, dz)
			local y = groundAt(p.X, p.Z)
			if not y then
				warn(`[SpawnHouse] No terrain under {name}; skipping it.`)
				return nil
			end
			lowest = math.min(lowest, y)
			highest = math.max(highest, y)
		end
	end
	if highest - lowest > (maxSteep or 14) then
		warn(string.format("[SpawnHouse] Site of %s too steep (%.1f studs); skipping it.", name, highest - lowest))
		return nil
	end
	local floorY = highest + 0.3
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	local function at(x: number, y: number, z: number): CFrame
		return frame * CFrame.new(x, floorY + y, z)
	end
	local foundationHeight = floorY - (lowest - 3)
	part(model, "Foundation", Vector3.new(width + 1.2, foundationHeight, depth + 1.2),
		frame * CFrame.new(0, lowest - 3 + foundationHeight / 2, 0), stone, Enum.Material.Concrete)
	return { model = model, frame = frame, floorY = floorY, at = at }
end

function SpawnHouse.build(parent: Instance, center: Vector3, toRoad: Vector3): boolean
	local site = prepareSite(parent, "SpawnHouse", center, toRoad, TOTAL_WIDTH, DEPTH, 24)
	if not site then
		return false
	end
	local model, frame, floorY, at = site.model, site.frame, site.floorY, site.at
	-- The dwelling takes the right part of the building and the garage the left; local -Z is the front.
	local houseLeft = -TOTAL_WIDTH / 2 + GARAGE_WIDTH
	local HX = houseLeft + HOUSE_WIDTH / 2 -- middle of the dwelling
	local GX = -TOTAL_WIDTH / 2 + GARAGE_WIDTH / 2 -- middle of the garage
	local right = TOTAL_WIDTH / 2
	local left = -TOTAL_WIDTH / 2

	part(model, "HouseFloor", Vector3.new(HOUSE_WIDTH, 0.2, DEPTH), at(HX, 0.1, 0), rgb(150, 110, 72), Enum.Material.WoodPlanks)
	part(model, "GarageFloor", Vector3.new(GARAGE_WIDTH, 0.2, DEPTH), at(GX, 0.1, 0), rgb(122, 120, 112), Enum.Material.Concrete)

	-- ===== Outer walls =====
	-- Dwelling front, with the doorway.
	local frontSide = (HOUSE_WIDTH - DOOR) / 2
	part(model, "FrontLeft", Vector3.new(frontSide, HEIGHT, WALL), at(HX - (DOOR / 2 + frontSide / 2), HEIGHT / 2, -DEPTH / 2), plaster, Enum.Material.Plaster)
	part(model, "FrontRight", Vector3.new(frontSide, HEIGHT, WALL), at(HX + (DOOR / 2 + frontSide / 2), HEIGHT / 2, -DEPTH / 2), plaster, Enum.Material.Plaster)
	part(model, "Lintel", Vector3.new(DOOR, HEIGHT - DOOR_HEIGHT, WALL), at(HX, DOOR_HEIGHT + (HEIGHT - DOOR_HEIGHT) / 2, -DEPTH / 2), plaster, Enum.Material.Plaster)
	-- Garage front, with the wide opening the bikes ride out through.
	local garageSide = (GARAGE_WIDTH - GARAGE_DOOR) / 2
	part(model, "GarageFrontLeft", Vector3.new(garageSide, HEIGHT, WALL), at(GX - (GARAGE_DOOR / 2 + garageSide / 2), HEIGHT / 2, -DEPTH / 2), plaster, Enum.Material.Plaster)
	part(model, "GarageFrontRight", Vector3.new(garageSide, HEIGHT, WALL), at(GX + (GARAGE_DOOR / 2 + garageSide / 2), HEIGHT / 2, -DEPTH / 2), plaster, Enum.Material.Plaster)
	part(model, "GarageLintel", Vector3.new(GARAGE_DOOR, HEIGHT - GARAGE_DOOR_HEIGHT, WALL), at(GX, GARAGE_DOOR_HEIGHT + (HEIGHT - GARAGE_DOOR_HEIGHT) / 2, -DEPTH / 2), plaster, Enum.Material.Plaster)
	-- The roller door is rolled up above the opening.
	local coil = part(model, "RollerDoorCoil", Vector3.new(GARAGE_DOOR, 1.1, 1.1), at(GX, GARAGE_DOOR_HEIGHT - 0.6, -DEPTH / 2 + 0.9), steel, Enum.Material.Metal, false)
	coil.Shape = Enum.PartType.Cylinder
	part(model, "RollerDoorRailLeft", Vector3.new(0.4, GARAGE_DOOR_HEIGHT, 0.5), at(GX - GARAGE_DOOR / 2 + 0.2, GARAGE_DOOR_HEIGHT / 2, -DEPTH / 2 + 0.4), steel, Enum.Material.Metal, false)
	part(model, "RollerDoorRailRight", Vector3.new(0.4, GARAGE_DOOR_HEIGHT, 0.5), at(GX + GARAGE_DOOR / 2 - 0.2, GARAGE_DOOR_HEIGHT / 2, -DEPTH / 2 + 0.4), steel, Enum.Material.Metal, false)

	part(model, "BackWall", Vector3.new(TOTAL_WIDTH, HEIGHT, WALL), at(0, HEIGHT / 2, DEPTH / 2), plaster, Enum.Material.Plaster)
	part(model, "LeftWall", Vector3.new(WALL, HEIGHT, DEPTH), at(left, HEIGHT / 2, 0), plaster, Enum.Material.Plaster)
	part(model, "RightWall", Vector3.new(WALL, HEIGHT, DEPTH), at(right, HEIGHT / 2, 0), plaster, Enum.Material.Plaster)
	for _, x in ipairs({ left, right }) do
		for _, z in ipairs({ -DEPTH / 2, DEPTH / 2 }) do
			part(model, "CornerPost", Vector3.new(1.2, HEIGHT, 1.2), at(x, HEIGHT / 2, z), timber, Enum.Material.Wood)
		end
	end

	-- ===== Inner walls =====
	-- Between garage and dwelling, with a doorway so you can walk through.
	local passage = 4
	local frontRun = DEPTH / 2 - passage / 2
	part(model, "PartitionFront", Vector3.new(WALL, HEIGHT, frontRun), at(houseLeft, HEIGHT / 2, -DEPTH / 2 + frontRun / 2), plaster, Enum.Material.Plaster)
	part(model, "PartitionBack", Vector3.new(WALL, HEIGHT, frontRun), at(houseLeft, HEIGHT / 2, DEPTH / 2 - frontRun / 2), plaster, Enum.Material.Plaster)
	part(model, "PartitionLintel", Vector3.new(WALL, HEIGHT - DOOR_HEIGHT, passage), at(houseLeft, DOOR_HEIGHT + (HEIGHT - DOOR_HEIGHT) / 2, 0), plaster, Enum.Material.Plaster)
	-- Between the living room and the bedroom at the back of the dwelling.
	local roomZ = 1.5
	local roomDoorX = houseLeft + 7
	local roomDoor = 4
	local leftRun = roomDoorX - roomDoor / 2 - houseLeft
	local rightRun = right - (roomDoorX + roomDoor / 2)
	part(model, "RoomWallLeft", Vector3.new(leftRun, HEIGHT, WALL), at(houseLeft + leftRun / 2, HEIGHT / 2, roomZ), plaster, Enum.Material.Plaster)
	part(model, "RoomWallRight", Vector3.new(rightRun, HEIGHT, WALL), at(right - rightRun / 2, HEIGHT / 2, roomZ), plaster, Enum.Material.Plaster)
	part(model, "RoomLintel", Vector3.new(roomDoor, HEIGHT - DOOR_HEIGHT, WALL), at(roomDoorX, DOOR_HEIGHT + (HEIGHT - DOOR_HEIGHT) / 2, roomZ), plaster, Enum.Material.Plaster)

	local function window(x: number, z: number, face: string, y: number?)
		local wy = y or 5
		local onZ = face == "front" or face == "back"
		local outX = if face == "left" then -1 elseif face == "right" then 1 else 0
		local outZ = if face == "front" then -1 elseif face == "back" then 1 else 0
		local size = if onZ then Vector3.new(3.4, 3, 0.3) else Vector3.new(0.3, 3, 3.4)
		local frameSize = if onZ then Vector3.new(4.2, 3.8, 0.2) else Vector3.new(0.2, 3.8, 4.2)
		part(model, "WindowFrame", frameSize, at(x + outX * 0.45, wy, z + outZ * 0.45), timber, Enum.Material.Wood, false)
		local glass = part(model, "WindowGlass", size, at(x + outX * 0.54, wy, z + outZ * 0.54), rgb(190, 220, 232), Enum.Material.Glass, false)
		glass.Transparency = 0.45
	end
	window(HX - 5.5, -DEPTH / 2, "front")
	window(HX + 5.5, -DEPTH / 2, "front")
	window(right, -3.5, "right")
	window(right, 5.5, "right")
	window(HX, DEPTH / 2, "back")
	window(left, -2, "left")

	-- Door left open, with a stone step and a name board above it.
	part(model, "Step", Vector3.new(DOOR + 2, 0.6, 2.4), at(HX, 0, -DEPTH / 2 - 1.5), stone, Enum.Material.Concrete)
	local board = part(model, "NameBoard", Vector3.new(6, 1.4, 0.3), at(HX, DOOR_HEIGHT + 1.6, -DEPTH / 2 - 0.5), timber, Enum.Material.Wood, false)
	local gui = Instance.new("SurfaceGui")
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Face = Enum.NormalId.Front
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "NAMAI"
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = rgb(236, 226, 196)
	label.Parent = gui
	local garageBoard = part(model, "GarageBoard", Vector3.new(8, 1.2, 0.3), at(GX, HEIGHT - 0.7, -DEPTH / 2 - 0.5), timber, Enum.Material.Wood, false)
	local garageGui = Instance.new("SurfaceGui")
	garageGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	garageGui.PixelsPerStud = 40
	garageGui.Face = Enum.NormalId.Front
	garageGui.Parent = garageBoard
	local garageLabel = Instance.new("TextLabel")
	garageLabel.Size = UDim2.fromScale(1, 1)
	garageLabel.BackgroundTransparency = 1
	garageLabel.Text = "GARAŽAS"
	garageLabel.TextScaled = true
	garageLabel.Font = Enum.Font.GothamBold
	garageLabel.TextColor3 = rgb(236, 226, 196)
	garageLabel.Parent = garageGui

	-- Gabled roof over the whole building: two sloped panels along the ridge and a stepped gable fill at each end.
	local run = DEPTH / 2 + 1.2
	local slope = math.sqrt(run * run + ROOF_RISE * ROOF_RISE)
	local angle = math.atan2(ROOF_RISE, run)
	for _, side in ipairs({ -1, 1 }) do
		part(model, "Roof", Vector3.new(TOTAL_WIDTH + 2.4, 0.6, slope + 0.4),
			at(0, HEIGHT + ROOF_RISE / 2 + 0.3, side * run / 2) * CFrame.Angles(side * angle, 0, 0), roofColor, Enum.Material.Slate, false)
	end
	part(model, "Ridge", Vector3.new(TOTAL_WIDTH + 2.6, 0.5, 0.8), at(0, HEIGHT + ROOF_RISE + 0.5, 0), timber, Enum.Material.Wood, false)
	for step = 0, 3 do
		local depth = DEPTH * (1 - step / 4.4)
		for _, x in ipairs({ left, right }) do
			part(model, "Gable", Vector3.new(WALL, 1, depth), at(x, HEIGHT + 0.5 + step, 0), plaster, Enum.Material.Plaster, false)
		end
	end
	part(model, "Ceiling", Vector3.new(TOTAL_WIDTH, 0.3, DEPTH), at(0, HEIGHT, 0), rgb(190, 170, 130), Enum.Material.WoodPlanks, false)

	-- Chimney
	part(model, "Chimney", Vector3.new(2.2, ROOF_RISE + 6, 2.2), at(right - 4, HEIGHT + (ROOF_RISE + 6) / 2 - 1, 4), rgb(150, 82, 62), Enum.Material.Brick, false)

	-- ===== Dwelling: bedroom at the back, living room and kitchen at the front =====
	part(model, "Bed", Vector3.new(7, 1.4, 4), at(right - 5, 0.9, DEPTH / 2 - 3), rgb(120, 140, 120), Enum.Material.Fabric)
	part(model, "Pillow", Vector3.new(1.4, 0.6, 3), at(right - 7.8, 1.9, DEPTH / 2 - 3), rgb(230, 224, 210), Enum.Material.Fabric, false)
	part(model, "Wardrobe", Vector3.new(4, 7, 1.6), at(houseLeft + 3, 3.5, DEPTH / 2 - 1.4), timber, Enum.Material.Wood)
	part(model, "BedsideTable", Vector3.new(1.6, 1.6, 1.6), at(right - 1.4, 0.9, DEPTH / 2 - 1.6), timber, Enum.Material.Wood)
	part(model, "Rug", Vector3.new(7, 0.1, 5), at(HX - 2, 0.25, -3), rgb(142, 70, 60), Enum.Material.Fabric, false)
	part(model, "TableTop", Vector3.new(5, 0.4, 3), at(HX + 5, 3, -3.5), timber, Enum.Material.Wood)
	for _, x in ipairs({ HX + 3, HX + 7 }) do
		for _, z in ipairs({ -4.5, -2.5 }) do
			part(model, "TableLeg", Vector3.new(0.4, 2.8, 0.4), at(x, 1.5, z), timber, Enum.Material.Wood, false)
		end
	end
	for _, chair in ipairs({ { HX + 3.5, -6 }, { HX + 6.5, -6 }, { HX + 3.5, -1 }, { HX + 6.5, -1 } }) do
		part(model, "Chair", Vector3.new(1.6, 1.8, 1.6), at(chair[1], 1, chair[2]), rgb(150, 110, 72), Enum.Material.Wood)
	end
	-- Kitchen counter along the right wall, with a stove and a sink
	part(model, "KitchenCounter", Vector3.new(2.4, 3.2, 8), at(right - 1.6, 1.6, -3.8), rgb(176, 138, 92), Enum.Material.Wood)
	part(model, "Stove", Vector3.new(2, 0.5, 2.4), at(right - 1.6, 3.45, -5.8), rgb(40, 40, 38), Enum.Material.Metal, false)
	part(model, "Sink", Vector3.new(1.8, 0.4, 2.2), at(right - 1.6, 3.4, -1.8), rgb(176, 180, 178), Enum.Material.Metal, false)
	part(model, "Sofa", Vector3.new(7, 2, 2.6), at(HX - 5, 1.1, 0), rgb(102, 84, 70), Enum.Material.Fabric)
	part(model, "SofaBack", Vector3.new(7, 2.4, 0.8), at(HX - 5, 2.4, 1), rgb(88, 70, 58), Enum.Material.Fabric)

	local lampBulb = part(model, "Lamp", Vector3.new(1, 1, 1), at(HX, HEIGHT - 1.2, -2), rgb(255, 224, 160), Enum.Material.Neon, false)
	lampBulb.Shape = Enum.PartType.Ball
	local light = Instance.new("PointLight")
	light.Range = 26
	light.Brightness = 1.2
	light.Color = lampBulb.Color
	light.Shadows = false
	light.Parent = lampBulb
	local bedLamp = part(model, "BedroomLamp", Vector3.new(0.8, 0.8, 0.8), at(HX, HEIGHT - 1.2, DEPTH / 2 - 3), rgb(255, 224, 160), Enum.Material.Neon, false)
	bedLamp.Shape = Enum.PartType.Ball
	local bedLight = Instance.new("PointLight")
	bedLight.Range = 18
	bedLight.Brightness = 0.9
	bedLight.Color = bedLamp.Color
	bedLight.Shadows = false
	bedLight.Parent = bedLamp

	-- ===== Garage: workbench, tool wall, lift, shelves, tyres and barrels =====
	local benchZ = DEPTH / 2 - 1.8
	local benchX = GX - 1.5
	part(model, "WorkbenchTop", Vector3.new(11, 0.5, 2.8), at(benchX, 3.5, benchZ), rgb(138, 98, 62), Enum.Material.WoodPlanks)
	part(model, "WorkbenchShelf", Vector3.new(10.4, 0.3, 2.4), at(benchX, 1.2, benchZ), timber, Enum.Material.Wood)
	for _, x in ipairs({ benchX - 5.2, benchX + 5.2 }) do
		for _, z in ipairs({ benchZ - 1.1, benchZ + 1.1 }) do
			part(model, "WorkbenchLeg", Vector3.new(0.5, 3.3, 0.5), at(x, 1.65, z), timber, Enum.Material.Wood)
		end
	end
	part(model, "ToolChest", Vector3.new(3, 3.4, 2.4), at(benchX + 7.4, 1.7, benchZ), rgb(168, 44, 36), Enum.Material.Metal)
	for drawer = 1, 3 do
		part(model, "ChestDrawer", Vector3.new(2.6, 0.9, 0.2), at(benchX + 7.4, 0.5 + drawer * 0.95, benchZ - 1.25), rgb(120, 30, 26), Enum.Material.Metal, false)
	end
	part(model, "Vise", Vector3.new(0.9, 0.9, 1.3), at(benchX - 4, 4.2, benchZ - 1), rgb(52, 56, 58), Enum.Material.Metal, false)
	-- A little engine on the bench, so the table reads as somewhere engines get worked on
	part(model, "BenchCrankcase", Vector3.new(1.8, 1.1, 1.4), at(benchX + 1, 4.3, benchZ), rgb(160, 164, 160), Enum.Material.Metal, false)
	local barrel = part(model, "BenchCylinder", Vector3.new(1.8, 1, 1), at(benchX + 1, 5.3, benchZ), rgb(176, 180, 178), Enum.Material.Metal, false)
	barrel.Shape = Enum.PartType.Cylinder
	barrel.CFrame = barrel.CFrame * CFrame.Angles(0, 0, math.rad(90))
	part(model, "BenchBoxPlans", Vector3.new(2.2, 0.15, 1.6), at(benchX - 2, 3.85, benchZ - 0.2), rgb(214, 204, 168), Enum.Material.Fabric, false)
	-- Tool wall above the bench
	part(model, "Pegboard", Vector3.new(11, 4, 0.3), at(benchX, 6.4, DEPTH / 2 - 0.5), rgb(96, 70, 48), Enum.Material.Wood, false)
	local toolColors = { rgb(176, 52, 40), rgb(70, 96, 128), rgb(224, 164, 58), rgb(170, 174, 170) }
	for index = -4, 4 do
		part(model, "Tool", Vector3.new(0.45, 2 + (index % 3) * 0.5, 0.25), at(benchX + index * 1.1, 6.4, DEPTH / 2 - 0.8),
			toolColors[(index + 4) % #toolColors + 1], Enum.Material.Metal, false)
	end
	-- The prompt that opens the Workbench screen
	local benchAnchor = part(model, "WorkbenchPromptAnchor", Vector3.new(1, 1, 1), at(benchX, 5, benchZ - 1.8), rgb(255, 255, 255), Enum.Material.SmoothPlastic, false)
	benchAnchor.Transparency = 1
	benchAnchor.CanQuery = false
	local benchPrompt = Instance.new("ProximityPrompt")
	benchPrompt.Name = "WorkbenchPrompt"
	benchPrompt.ActionText = "Fit parts"
	benchPrompt.ObjectText = "Workbench"
	benchPrompt.HoldDuration = 0
	benchPrompt.MaxActivationDistance = 12
	benchPrompt.RequiresLineOfSight = false
	benchPrompt.Parent = benchAnchor
	local benchWorld = frame * Vector3.new(benchX, 0, benchZ - 2)
	Workspace:SetAttribute("WorkbenchPosition", Vector3.new(benchWorld.X, floorY + 2, benchWorld.Z))

	-- A bike lift against the left wall
	part(model, "LiftPlatform", Vector3.new(4.4, 1.2, 9.5), at(left + 3.4, 0.7, -0.5), rgb(60, 92, 120), Enum.Material.Metal)
	for _, z in ipairs({ -4.5, 3.5 }) do
		part(model, "LiftColumn", Vector3.new(0.7, 6, 0.7), at(left + 1.4, 3, z), steel, Enum.Material.Metal, false)
	end
	-- The prompt on the lift raises your bike onto it (and lowers it again). Fitting parts needs the bike up here.
	local liftAnchor = part(model, "LiftPromptAnchor", Vector3.new(1, 1, 1), at(left + 3.4, 3.2, -0.5), rgb(255, 255, 255), Enum.Material.SmoothPlastic, false)
	liftAnchor.Transparency = 1
	liftAnchor.CanQuery = false
	-- Second prompt higher up: new clutch plates and a fresh spark plug for a few rubles.
	local serviceAnchor = part(model, "ServicePromptAnchor", Vector3.new(1, 1, 1), at(left + 3.4, 5.2, -0.5), rgb(255, 255, 255), Enum.Material.SmoothPlastic, false)
	serviceAnchor.Transparency = 1
	serviceAnchor.CanQuery = false
	local servicePrompt = Instance.new("ProximityPrompt")
	servicePrompt.Name = "ServicePrompt"
	servicePrompt.ActionText = "Service: clutch plates and spark plug"
	servicePrompt.ObjectText = "Workshop"
	servicePrompt.HoldDuration = 0.6
	servicePrompt.KeyboardKeyCode = Enum.KeyCode.V
	servicePrompt.MaxActivationDistance = 12
	servicePrompt.RequiresLineOfSight = false
	servicePrompt.Parent = serviceAnchor
	local liftPrompt = Instance.new("ProximityPrompt")
	liftPrompt.Name = "LiftPrompt"
	liftPrompt.ActionText = "Lift bike up / down"
	liftPrompt.ObjectText = "Bike lift"
	liftPrompt.HoldDuration = 0.4
	liftPrompt.KeyboardKeyCode = Enum.KeyCode.R
	liftPrompt.MaxActivationDistance = 12
	liftPrompt.RequiresLineOfSight = false
	liftPrompt.Parent = liftAnchor
	local liftTop = frame * Vector3.new(left + 3.4, 0, -0.5)
	local liftFloor = frame * Vector3.new(GX + 1, 0, -1)
	Workspace:SetAttribute("LiftPosition", Vector3.new(liftTop.X, floorY + 1.3, liftTop.Z))
	Workspace:SetAttribute("LiftFloorPosition", Vector3.new(liftFloor.X, floorY + 0.2, liftFloor.Z))
	Workspace:SetAttribute("HomeFacing", frame.LookVector)
	-- Shelves with crates along the left wall, behind the lift
	for _, height in ipairs({ 2.2, 4.8, 7.4 }) do
		part(model, "GarageShelf", Vector3.new(1.6, 0.3, 5.4), at(left + 1, height, DEPTH / 2 - 3.6), timber, Enum.Material.Wood)
		for crate = 0, 2 do
			local box = part(model, "GarageCrate", Vector3.new(1.2, 1.2, 1.4), at(left + 1, height + 0.75, DEPTH / 2 - 5.6 + crate * 1.7),
				if (crate + height) % 2 == 0 then rgb(176, 138, 92) else rgb(70, 96, 128), Enum.Material.Wood, false)
			box.CanQuery = false
		end
	end
	-- Tyre stack and oil barrels by the door
	for index = 0, 2 do
		local tyre = part(model, "SpareTyre", Vector3.new(1, 3, 3), at(houseLeft - 2.4, 0.7 + index * 1, -DEPTH / 2 + 2.4), rgb(30, 30, 30), Enum.Material.Rubber, false)
		tyre.Shape = Enum.PartType.Cylinder
		tyre.CFrame = tyre.CFrame * CFrame.Angles(0, 0, math.rad(90))
	end
	for index, x in ipairs({ left + 2, left + 4.2 }) do
		local drum = part(model, "OilDrum", Vector3.new(3, 2.2, 2.2), at(x, 1.6, -DEPTH / 2 + 2 + (index - 1) * 0.4), rgb(52, 92, 140), Enum.Material.Metal, false)
		drum.Shape = Enum.PartType.Cylinder
		drum.CFrame = drum.CFrame * CFrame.Angles(0, 0, math.rad(90))
	end
	-- Strip lights
	for _, x in ipairs({ GX - 4, GX + 4 }) do
		local tube = part(model, "GarageStripLight", Vector3.new(6, 0.3, 0.6), at(x, HEIGHT - 0.5, 0), rgb(236, 240, 226), Enum.Material.Neon, false)
		local tubeLight = Instance.new("PointLight")
		tubeLight.Range = 30
		tubeLight.Brightness = 1.3
		tubeLight.Color = rgb(236, 240, 226)
		tubeLight.Shadows = false
		tubeLight.Parent = tube
	end
	-- A ramp from the garage floor down to the ground outside, so bikes can ride out
	local apronStart = frame * Vector3.new(GX, 0, -DEPTH / 2 - 0.4)
	local apronEnd = frame * Vector3.new(GX, 0, -DEPTH / 2 - 9)
	local endGround = groundAt(apronEnd.X, apronEnd.Z) or floorY
	local from = Vector3.new(apronStart.X, floorY + 0.05, apronStart.Z)
	local to = Vector3.new(apronEnd.X, endGround + 0.05, apronEnd.Z)
	part(model, "GarageApron", Vector3.new(GARAGE_DOOR, 0.5, (to - from).Magnitude + 0.4),
		CFrame.lookAt((from + to) / 2 - Vector3.new(0, 0.25, 0), to - Vector3.new(0, 0.25, 0)), rgb(122, 120, 112), Enum.Material.Concrete)

	-- ===== Yard: picket fence with a wide opening, lamp post, mailbox, flower beds =====
	local function onGround(x: number, z: number): Vector3
		local world = frame * Vector3.new(x, 0, z)
		return Vector3.new(world.X, groundAt(world.X, world.Z) or floorY, world.Z)
	end
	local function yardPart(name: string, size: Vector3, x: number, z: number, lift: number, color: Color3, material: Enum.Material, collide: boolean?): Part
		local base = onGround(x, z)
		return part(model, name, size, CFrame.new(base + Vector3.new(0, lift + size.Y / 2, 0)) * frame.Rotation, color, material, collide)
	end
	local YARD_X, YARD_FRONT, YARD_BACK = TOTAL_WIDTH / 2 + 14, -(DEPTH / 2 + 24), DEPTH / 2 + 8
	local function fence(ax: number, az: number, bx: number, bz: number)
		local length = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
		local count = math.max(1, math.floor(length / 3))
		for step = 0, count do
			local t = step / count
			yardPart("FencePost", Vector3.new(0.5, 3.4, 0.5), ax + (bx - ax) * t, az + (bz - az) * t, 0, timber, Enum.Material.Wood, false)
		end
		local mid = onGround((ax + bx) / 2, (az + bz) / 2)
		local direction = frame:VectorToWorldSpace(Vector3.new(bx - ax, 0, bz - az))
		for _, lift in ipairs({ 1.0, 2.3 }) do
			part(model, "FenceRail", Vector3.new(0.25, 0.4, length),
				CFrame.lookAt(mid + Vector3.new(0, lift + 0.2, 0), mid + Vector3.new(0, lift + 0.2, 0) + direction), rgb(176, 138, 92), Enum.Material.Wood, false)
		end
	end
	-- The opening in the front fence spans the garage door and the front door.
	local gateLeft, gateRight = GX - GARAGE_DOOR / 2 - 3, HX + DOOR / 2 + 4
	fence(-YARD_X, YARD_FRONT, gateLeft, YARD_FRONT)
	fence(gateRight, YARD_FRONT, YARD_X, YARD_FRONT)
	fence(-YARD_X, YARD_FRONT, -YARD_X, YARD_BACK)
	fence(YARD_X, YARD_FRONT, YARD_X, YARD_BACK)
	fence(-YARD_X, YARD_BACK, YARD_X, YARD_BACK)

	-- Lamp post at the gate
	yardPart("LampPost", Vector3.new(0.5, 11, 0.5), gateRight + 1.5, YARD_FRONT, 0, steel, Enum.Material.Metal)
	local lampHead = yardPart("LampHead", Vector3.new(1.4, 1.4, 1.4), gateRight + 1.5, YARD_FRONT, 11, rgb(255, 224, 160), Enum.Material.Neon, false)
	local lampLight = Instance.new("PointLight")
	lampLight.Range = 36
	lampLight.Brightness = 1.4
	lampLight.Color = lampHead.Color
	lampLight.Shadows = false
	lampLight.Parent = lampHead

	-- Mailbox
	yardPart("MailboxPost", Vector3.new(0.4, 3.2, 0.4), gateLeft - 2, YARD_FRONT, 0, timber, Enum.Material.Wood, false)
	yardPart("Mailbox", Vector3.new(1.6, 1, 1), gateLeft - 2, YARD_FRONT, 3.2, rgb(52, 92, 140), Enum.Material.Metal, false)

	-- Flower beds either side of the front door, and a stone path from the gate to the step
	for _, side in ipairs({ -1, 1 }) do
		local x = HX + side * (DOOR / 2 + 5)
		yardPart("FlowerBed", Vector3.new(7, 0.8, 2.4), x, -DEPTH / 2 - 2.4, 0, rgb(86, 58, 40), Enum.Material.Ground, false)
		for index = -2, 2 do
			local bloom = yardPart("Flower", Vector3.new(0.7, 0.7, 0.7), x + index * 1.3, -DEPTH / 2 - 2.4, 0.8,
				if (index + side) % 2 == 0 then rgb(214, 70, 70) else rgb(238, 200, 70), Enum.Material.SmoothPlastic, false)
			bloom.Shape = Enum.PartType.Ball
		end
	end
	for step = 0, 4 do
		yardPart("PathStone", Vector3.new(3.4, 0.25, 3), HX, -DEPTH / 2 - 3.5 - step * 3.6, 0, stone, Enum.Material.Cobblestone, false)
	end

	-- Porch lamp over the door
	local porch = part(model, "PorchLamp", Vector3.new(0.8, 0.8, 0.8), at(HX + DOOR / 2 + 1.2, DOOR_HEIGHT, -DEPTH / 2 - 0.6), rgb(255, 224, 160), Enum.Material.Neon, false)
	local porchLight = Instance.new("PointLight")
	porchLight.Range = 20
	porchLight.Brightness = 1.1
	porchLight.Color = porch.Color
	porchLight.Shadows = false
	porchLight.Parent = porch

	-- Where the map marks "home"
	Workspace:SetAttribute("HomePosition", Vector3.new(center.X, floorY, center.Z))
	return true
end


-- The spare parts shop: a small brick kiosk with a serving counter. Walking up to the counter shows
-- a prompt; the client opens the Parts Shop screen when it is used.
function SpawnHouse.buildShop(parent: Instance, center: Vector3, toRoad: Vector3): boolean
	local W, D, H = 16, 10, 8.5
	local site = prepareSite(parent, "PartsShopBuilding", center, toRoad, W, D)
	if not site then
		return false
	end
	local model, floorY, at = site.model, site.floorY, site.at
	local brick = rgb(150, 82, 62)
	part(model, "Floor", Vector3.new(W, 0.2, D), at(0, 0.1, 0), rgb(110, 108, 100), Enum.Material.Concrete)

	-- Walls; the front has a wide serving window with the counter in it.
	local window, sill = 9, 3.5
	local frontSide = (W - window) / 2
	part(model, "FrontLeft", Vector3.new(frontSide, H, WALL), at(-(window / 2 + frontSide / 2), H / 2, -D / 2), brick, Enum.Material.Brick)
	part(model, "FrontRight", Vector3.new(frontSide, H, WALL), at(window / 2 + frontSide / 2, H / 2, -D / 2), brick, Enum.Material.Brick)
	part(model, "FrontBelow", Vector3.new(window, sill, WALL), at(0, sill / 2, -D / 2), brick, Enum.Material.Brick)
	part(model, "FrontAbove", Vector3.new(window, H - 7, WALL), at(0, 7 + (H - 7) / 2, -D / 2), brick, Enum.Material.Brick)
	part(model, "BackWall", Vector3.new(W, H, WALL), at(0, H / 2, D / 2), brick, Enum.Material.Brick)
	part(model, "LeftWall", Vector3.new(WALL, H, D), at(-W / 2, H / 2, 0), brick, Enum.Material.Brick)
	part(model, "RightWall", Vector3.new(WALL, H, D), at(W / 2, H / 2, 0), brick, Enum.Material.Brick)
	part(model, "Roof", Vector3.new(W + 2.4, 0.7, D + 4.4), at(0, H + 0.35, -1), rgb(80, 82, 80), Enum.Material.Metal, false)

	-- Counter, shelves and stock
	part(model, "Counter", Vector3.new(window + 1, 0.5, 2), at(0, sill + 0.25, -D / 2 - 0.9), rgb(112, 78, 50), Enum.Material.Wood)
	for _, height in ipairs({ 2, 4.5, 7 }) do
		part(model, "Shelf", Vector3.new(W - 2, 0.3, 1.6), at(0, height, D / 2 - 1.2), rgb(112, 78, 50), Enum.Material.Wood)
		for index = -3, 3 do
			local crate = part(model, "Stock", Vector3.new(1.6, 1.3, 1.1), at(index * 2.1, height + 0.8, D / 2 - 1.2),
				if (index + height) % 2 == 0 then rgb(176, 138, 92) else rgb(70, 96, 128), Enum.Material.Wood, false)
			crate.CanQuery = false
		end
	end
	-- A wheel and a cylinder head on the counter, so the place reads as a parts shop
	local wheel = part(model, "DisplayWheel", Vector3.new(0.7, 3, 3), at(-3, sill + 2, -D / 2 - 1), rgb(30, 30, 30), Enum.Material.Rubber, false)
	wheel.Shape = Enum.PartType.Cylinder
	wheel.CFrame = wheel.CFrame * CFrame.Angles(0, math.rad(90), 0)
	part(model, "DisplayCylinder", Vector3.new(1.6, 1.2, 1.6), at(3, sill + 1.1, -D / 2 - 1), rgb(160, 164, 160), Enum.Material.Metal, false)

	-- Awning and signboard
	part(model, "Awning", Vector3.new(W, 0.3, 4), at(0, 7.6, -D / 2 - 2.4) * CFrame.Angles(math.rad(14), 0, 0), rgb(178, 52, 40), Enum.Material.Fabric, false)
	local board = part(model, "SignBoard", Vector3.new(W - 2, 2.2, 0.4), at(0, H + 2, -D / 2 - 0.3), rgb(32, 44, 34), Enum.Material.Wood, false)
	local gui = Instance.new("SurfaceGui")
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Face = Enum.NormalId.Front
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "SPARE PARTS"
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = rgb(236, 226, 196)
	label.Parent = gui
	local lampGlow = part(model, "Lamp", Vector3.new(1, 1, 1), at(0, 5.5, 0), rgb(255, 224, 160), Enum.Material.Neon, false)
	local light = Instance.new("PointLight")
	light.Range = 24
	light.Brightness = 1.2
	light.Color = lampGlow.Color
	light.Shadows = false
	light.Parent = lampGlow

	-- The counter prompt; the Parts Shop screen opens on the client when it is used.
	local anchor = part(model, "ShopPromptAnchor", Vector3.new(1, 1, 1), at(0, sill + 2, -D / 2 - 1.5), rgb(255, 255, 255), Enum.Material.SmoothPlastic, false)
	anchor.Transparency = 1
	anchor.CanQuery = false
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PartsShopPrompt"
	prompt.ActionText = "Open parts shop"
	prompt.ObjectText = "Spare parts"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor

	Workspace:SetAttribute("ShopPosition", Vector3.new(center.X, floorY, center.Z))
	return true
end

local function signText(parent: BasePart, text: string, face: Enum.NormalId, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Face = face
	gui.Parent = parent
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = color
	label.Parent = gui
end

local function promptAnchor(model: Model, name: string, cf: CFrame, action: string, object: string): ProximityPrompt
	local anchor = part(model, name .. "Anchor", Vector3.new(1, 1, 1), cf, rgb(255, 255, 255), Enum.Material.SmoothPlastic, false)
	anchor.Transparency = 1
	anchor.CanQuery = false
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 16
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor
	return prompt
end

-- The bike market: an open-air turgus. A fenced cobbled lot with a main booth, six stalls with striped awnings
-- (tyres, helmets, fuel, parts), bunting, vendors behind the counters and shoppers walking about.
-- Players list their own bikes for sale here and buy the ones others list.
local STALL_COLORS = {
	{ rgb(176, 48, 40), rgb(232, 224, 204) },
	{ rgb(52, 88, 140), rgb(232, 224, 204) },
	{ rgb(60, 112, 70), rgb(232, 224, 204) },
	{ rgb(200, 150, 50), rgb(232, 224, 204) },
}
local VENDOR_NAMES = { "Jonas", "Petras", "Algis", "Rimas", "Stasys", "Vytautas", "Romas", "Kazys" }

-- One stall. `cf` is its floor position; local -Z is the customer side, +Z the vendor's back.
local function buildStall(model: Model, cf: CFrame, label: string, wares: string, colors: { Color3 }, vendorName: string, random: Random)
	local wood = rgb(122, 92, 62)
	for _, x in ipairs({ -3.8, 3.8 }) do
		for _, z in ipairs({ -2.2, 2.2 }) do
			part(model, "StallPost", Vector3.new(0.4, 8, 0.4), cf * CFrame.new(x, 4.2, z), wood, Enum.Material.Wood, false)
		end
	end
	-- Striped awning, sloping down towards the customers
	for strip = 0, 5 do
		local x = -3.75 + strip * 1.5
		part(model, "Awning", Vector3.new(1.5, 0.25, 6.6), cf * CFrame.new(x, 8.4, -0.2) * CFrame.Angles(math.rad(-12), 0, 0),
			colors[strip % 2 + 1], Enum.Material.Fabric, false)
		part(model, "Valance", Vector3.new(1.5, 0.9, 0.15), cf * CFrame.new(x, 7.1, -3.55) * CFrame.Angles(math.rad(-12), 0, 0),
			colors[(strip + 1) % 2 + 1], Enum.Material.Fabric, false)
	end
	part(model, "StallBack", Vector3.new(8, 6, 0.3), cf * CFrame.new(0, 3.3, 2.4), rgb(84, 64, 46), Enum.Material.WoodPlanks, false)
	part(model, "Counter", Vector3.new(7.6, 0.5, 2.2), cf * CFrame.new(0, 3.3, -1.3), rgb(150, 114, 76), Enum.Material.Wood, false)
	local front = part(model, "CounterFront", Vector3.new(7.6, 3.1, 0.3), cf * CFrame.new(0, 1.75, -2.35), rgb(70, 54, 40), Enum.Material.WoodPlanks, true)
	signText(front, label, Enum.NormalId.Front, rgb(236, 226, 196))
	-- A bare bulb on a cord
	part(model, "Bulb", Vector3.new(0.6, 0.6, 0.6), cf * CFrame.new(0, 6.6, -0.8), rgb(255, 226, 160), Enum.Material.Neon, false)

	local black, steel = rgb(30, 30, 32), rgb(150, 152, 152)
	if wares == "tyres" then
		for index, x in ipairs({ -2.6, -0.9, 0.8, 2.5 }) do
			part(model, "Tyre", Vector3.new(1.2, 2.7, 2.7), cf * CFrame.new(x, 4.6 + (index % 2) * 0.4, 2.0) * CFrame.Angles(0, math.rad(90), 0), black, Enum.Material.Rubber, false).Shape = Enum.PartType.Cylinder
		end
		for index = 0, 2 do
			part(model, "TyreStack", Vector3.new(0.9, 2.2, 2.2), cf * CFrame.new(-2.4, 3.9 + index * 0.9, -1.2) * CFrame.Angles(0, 0, math.rad(90)), black, Enum.Material.Rubber, false).Shape = Enum.PartType.Cylinder
		end
	elseif wares == "helmets" then
		for index, x in ipairs({ -2.7, -0.9, 0.9, 2.7 }) do
			local color = ({ rgb(200, 60, 50), rgb(230, 226, 214), rgb(60, 90, 140), rgb(220, 180, 60) })[index]
			part(model, "Helmet", Vector3.new(1.6, 1.4, 1.7), cf * CFrame.new(x, 4.35, -1.3), color, Enum.Material.SmoothPlastic, false).Shape = Enum.PartType.Ball
			part(model, "Visor", Vector3.new(1.2, 0.5, 0.2), cf * CFrame.new(x, 4.3, -2.1), rgb(40, 48, 56), Enum.Material.Glass, false)
		end
	elseif wares == "fuel" then
		for _, x in ipairs({ -2.8, -1.2, 0.4 }) do
			part(model, "Jerrycan", Vector3.new(1.3, 1.8, 0.8), cf * CFrame.new(x, 4.5, -1.3), rgb(176, 54, 40), Enum.Material.Metal, false)
			part(model, "CanCap", Vector3.new(0.4, 0.3, 0.4), cf * CFrame.new(x + 0.3, 5.55, -1.3), rgb(40, 40, 40), Enum.Material.Metal, false)
		end
		for _, x in ipairs({ 2.0, 3.0 }) do
			part(model, "Barrel", Vector3.new(2.6, 2, 2), cf * CFrame.new(x, 1.4, -3.2) * CFrame.Angles(0, 0, math.rad(90)), rgb(60, 84, 100), Enum.Material.Metal, false).Shape = Enum.PartType.Cylinder
		end
	else -- parts
		for index = 1, 6 do
			part(model, "PartBox", Vector3.new(1.1 + (index % 2) * 0.4, 0.9, 0.9), cf * CFrame.new(-3 + index * 1.0, 3.9, -1.3),
				({ rgb(120, 100, 70), rgb(90, 96, 90), rgb(150, 120, 60) })[index % 3 + 1], Enum.Material.Cardboard, false)
		end
		part(model, "ExhaustHang", Vector3.new(4.8, 0.5, 0.5), cf * CFrame.new(1.2, 5.6, 2.0), steel, Enum.Material.Metal, false).Shape = Enum.PartType.Cylinder
		part(model, "ChainHang", Vector3.new(0.3, 2, 0.3), cf * CFrame.new(-2.5, 5.2, 2.1), rgb(70, 70, 72), Enum.Material.Metal, false)
	end

	PeopleModels.person(model, cf * CFrame.new(0, 0.2, 0.7), {
		random = random, name = vendorName, apron = true, hat = "cap", pose = if random:NextNumber() < 0.5 then "wave" else "lean",
	})
end

function SpawnHouse.buildMarket(parent: Instance, center: Vector3, toRoad: Vector3): boolean
	local W, D = 56, 36
	local site = prepareSite(parent, "Bike market", center, toRoad, W, D, 20)
	if not site then
		return false
	end
	local model, floorY, at = site.model, site.floorY, site.at
	local random = Random.new(7)
	part(model, "Yard", Vector3.new(W, 0.2, D), at(0, 0.1, 0), rgb(110, 104, 94), Enum.Material.Cobblestone)
	-- A packed-earth path from the entrance to the booth
	part(model, "Path", Vector3.new(7, 0.05, D - 2), at(0, 0.23, 0), rgb(124, 108, 84), Enum.Material.Ground, false)
	-- Painted bays for the bikes on offer
	for bay = -3, 3 do
		part(model, "BayLine", Vector3.new(0.3, 0.05, 6), at(bay * 4.4, 0.26, 3), rgb(226, 218, 190), Enum.Material.SmoothPlastic, false)
	end
	-- Low fence along the sides and back, open at the road
	for _, side in ipairs({ -1, 1 }) do
		part(model, "FenceSide", Vector3.new(0.4, 3, D), at(side * (W / 2 - 0.2), 1.7, 0), rgb(122, 96, 66), Enum.Material.WoodPlanks)
	end
	part(model, "FenceBack", Vector3.new(W, 3, 0.4), at(0, 1.7, D / 2 - 0.2), rgb(122, 96, 66), Enum.Material.WoodPlanks)

	-- The main booth, at the back
	part(model, "BoothFloor", Vector3.new(8, 0.3, 6), at(0, 0.3, D / 2 - 4), rgb(110, 108, 100), Enum.Material.Concrete)
	part(model, "BoothBack", Vector3.new(8, 7, 0.5), at(0, 3.8, D / 2 - 1.2), rgb(70, 96, 128), Enum.Material.WoodPlanks)
	part(model, "BoothSideL", Vector3.new(0.5, 7, 5), at(-3.75, 3.8, D / 2 - 3.7), rgb(70, 96, 128), Enum.Material.WoodPlanks)
	part(model, "BoothSideR", Vector3.new(0.5, 7, 5), at(3.75, 3.8, D / 2 - 3.7), rgb(70, 96, 128), Enum.Material.WoodPlanks)
	part(model, "BoothRoof", Vector3.new(10, 0.6, 7.5), at(0, 7.6, D / 2 - 3.8) * CFrame.Angles(math.rad(8), 0, 0), rgb(80, 82, 80), Enum.Material.Metal, false)
	part(model, "Counter", Vector3.new(7, 0.5, 1.6), at(0, 3.5, D / 2 - 5.9), rgb(112, 78, 50), Enum.Material.Wood)
	part(model, "CounterFront", Vector3.new(7, 3.2, 0.3), at(0, 1.9, D / 2 - 6.6), rgb(70, 54, 40), Enum.Material.WoodPlanks)
	PeopleModels.person(model, at(0, 0.45, D / 2 - 3.4), { random = random, name = "Dealer", apron = true, hat = "ushanka", pose = "hold" })

	-- Signboard on posts above the entrance
	for _, side in ipairs({ -1, 1 }) do
		part(model, "SignPost", Vector3.new(0.6, 12, 0.6), at(side * (W / 2 - 1), 6, -D / 2 + 0.5), rgb(70, 56, 42), Enum.Material.Wood)
	end
	local board = part(model, "SignBoard", Vector3.new(W - 4, 3, 0.5), at(0, 11, -D / 2 + 0.5), rgb(32, 44, 34), Enum.Material.Wood, false)
	signText(board, "BIKE MARKET  -  BUY AND SELL", Enum.NormalId.Front, rgb(236, 226, 196))
	part(model, "SignTrim", Vector3.new(W - 3.4, 0.4, 0.7), at(0, 12.7, -D / 2 + 0.5), rgb(168, 40, 32), Enum.Material.Wood, false)

	-- Six stalls: two down each side, two flanking the booth
	local sideStalls = {
		{ x = -W / 2 + 4.8, z = -8, yaw = -90, label = "TYRES", wares = "tyres" },
		{ x = -W / 2 + 4.8, z = 2, yaw = -90, label = "HELMETS", wares = "helmets" },
		{ x = W / 2 - 4.8, z = -8, yaw = 90, label = "FUEL", wares = "fuel" },
		{ x = W / 2 - 4.8, z = 2, yaw = 90, label = "SPARE PARTS", wares = "parts" },
		{ x = -16, z = D / 2 - 3.2, yaw = 0, label = "PARTS", wares = "parts" },
		{ x = 16, z = D / 2 - 3.2, yaw = 0, label = "HELMETS", wares = "helmets" },
	}
	for index, stall in ipairs(sideStalls) do
		buildStall(model, at(stall.x, 0.2, stall.z) * CFrame.Angles(0, math.rad(stall.yaw), 0), stall.label, stall.wares,
			STALL_COLORS[index % #STALL_COLORS + 1], VENDOR_NAMES[index], random)
	end

	-- Bunting between two masts across the lot
	for _, side in ipairs({ -1, 1 }) do
		part(model, "Mast", Vector3.new(0.5, 13, 0.5), at(side * 21, 6.5, -3), rgb(70, 56, 42), Enum.Material.Wood, false)
	end
	part(model, "Wire", Vector3.new(42, 0.12, 0.12), at(0, 12.6, -3), rgb(40, 40, 40), Enum.Material.Metal, false)
	local flagColors = { rgb(176, 48, 40), rgb(232, 224, 204), rgb(52, 88, 140), rgb(220, 180, 60) }
	for flag = 0, 13 do
		part(model, "Flag", Vector3.new(1.4, 1.5, 0.08), at(-19.5 + flag * 3, 11.8, -3) * CFrame.Angles(0, 0, math.rad(45)),
			flagColors[flag % 4 + 1], Enum.Material.Fabric, false)
	end

	-- Crates, barrels and a bench to make it feel lived in
	for _, side in ipairs({ -1, 1 }) do
		part(model, "CrateStack", Vector3.new(2.4, 2.4, 2.4), at(side * (W / 2 - 3), 1.4, -D / 2 + 2.4), rgb(144, 112, 70), Enum.Material.Wood, false)
		part(model, "CrateTop", Vector3.new(2, 1.8, 2), at(side * (W / 2 - 3), 3.5, -D / 2 + 2.4) * CFrame.Angles(0, math.rad(20), 0), rgb(130, 100, 62), Enum.Material.Wood, false)
		part(model, "Barrel", Vector3.new(2.6, 2.2, 2.2), at(side * (W / 2 - 5.6), 1.4, -D / 2 + 2.2) * CFrame.Angles(0, 0, math.rad(90)), rgb(92, 70, 52), Enum.Material.Wood, false).Shape = Enum.PartType.Cylinder
	end
	part(model, "BenchSeat", Vector3.new(5, 0.4, 1.4), at(-9, 1.7, D / 2 - 2.6), rgb(130, 100, 66), Enum.Material.WoodPlanks, false)
	for _, x in ipairs({ -10.8, -7.2 }) do
		part(model, "BenchLeg", Vector3.new(0.4, 1.5, 1.2), at(x, 0.95, D / 2 - 2.6), rgb(90, 70, 50), Enum.Material.Wood, false)
	end

	-- Shoppers: talking in pairs, browsing, one carrying a bag
	local shoppers = {
		{ x = -9, z = -3, yaw = 140, pose = "stand" }, { x = -7.4, z = -2.2, yaw = -35, pose = "wave" },
		{ x = 9, z = -3, yaw = -150, pose = "hold" }, { x = 7.6, z = -4.2, yaw = 40, pose = "stand" },
		{ x = -17, z = -2, yaw = -90, pose = "stand" }, { x = 17, z = -3, yaw = 90, pose = "stand" },
		{ x = -4, z = 9, yaw = 180, pose = "lean" }, { x = 12, z = 9, yaw = 200, pose = "stand" },
	}
	for index, shopper in ipairs(shoppers) do
		PeopleModels.person(model, at(shopper.x, 0.2, shopper.z) * CFrame.Angles(0, math.rad(shopper.yaw), 0), {
			random = random, pose = shopper.pose, bag = index % 3 == 0, female = index % 2 == 0,
			hat = if index % 2 == 0 then "scarf" else nil,
		})
	end

	local lamp = part(model, "Lamp", Vector3.new(1, 1, 1), at(0, 6.5, D / 2 - 4), rgb(255, 224, 160), Enum.Material.Neon, false)
	local light = Instance.new("PointLight")
	light.Range = 34
	light.Brightness = 1.4
	light.Color = lamp.Color
	light.Shadows = false
	light.Parent = lamp

	local prompt = promptAnchor(model, "MarketPrompt", at(0, 5, D / 2 - 7), "Open the bike market", "Bike market")
	prompt:SetAttribute("Tab", "buy")
	Workspace:SetAttribute("MarketPosition", Vector3.new(center.X, floorY, center.Z))
	return true
end

-- A separate sell spot: ride up and sell your bike to the dealer, or list it for other players.
function SpawnHouse.buildSellSpot(parent: Instance, center: Vector3, toRoad: Vector3): boolean
	local W, D = 18, 14
	local site = prepareSite(parent, "BikeSellSpot", center, toRoad, W, D)
	if not site then
		return false
	end
	local model, floorY, at = site.model, site.floorY, site.at
	part(model, "Pad", Vector3.new(W, 0.2, D), at(0, 0.1, 0), rgb(112, 108, 98), Enum.Material.Concrete)
	part(model, "PadFrame", Vector3.new(W - 3, 0.05, D - 3), at(0, 0.23, -0.5), rgb(190, 60, 44), Enum.Material.SmoothPlastic, false)
	part(model, "PadInner", Vector3.new(W - 3.6, 0.06, D - 3.6), at(0, 0.24, -0.5), rgb(112, 108, 98), Enum.Material.Concrete, false)
	-- An arch over the entrance
	for _, side in ipairs({ -1, 1 }) do
		part(model, "ArchPost", Vector3.new(0.7, 10, 0.7), at(side * (W / 2 - 0.8), 5, -D / 2 + 0.6), rgb(70, 56, 42), Enum.Material.Wood)
	end
	local board = part(model, "SignBoard", Vector3.new(W - 1, 2.6, 0.5), at(0, 9.5, -D / 2 + 0.6), rgb(150, 44, 34), Enum.Material.Wood, false)
	signText(board, "SELL YOUR BIKE", Enum.NormalId.Front, rgb(240, 232, 204))
	-- Cash hut at the back
	part(model, "HutBack", Vector3.new(6, 6.5, 0.5), at(0, 3.5, D / 2 - 0.5), rgb(150, 82, 62), Enum.Material.Brick)
	part(model, "HutSideL", Vector3.new(0.5, 6.5, 3.5), at(-2.75, 3.5, D / 2 - 2.5), rgb(150, 82, 62), Enum.Material.Brick)
	part(model, "HutSideR", Vector3.new(0.5, 6.5, 3.5), at(2.75, 3.5, D / 2 - 2.5), rgb(150, 82, 62), Enum.Material.Brick)
	part(model, "HutRoof", Vector3.new(7, 0.5, 5), at(0, 7, D / 2 - 2.6), rgb(80, 82, 80), Enum.Material.Metal, false)
	part(model, "HutCounter", Vector3.new(5, 0.4, 1.2), at(0, 3.4, D / 2 - 4), rgb(112, 78, 50), Enum.Material.Wood)
	local prompt = promptAnchor(model, "SellSpotPrompt", at(0, 4.5, D / 2 - 5), "Sell a bike", "Dealer")
	prompt:SetAttribute("Tab", "sell")
	Workspace:SetAttribute("SellSpotPosition", Vector3.new(center.X, floorY, center.Z))
	return true
end

return table.freeze(SpawnHouse)
