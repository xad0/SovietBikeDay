--!strict
-- SettlementEnvironment.luau
-- Constructs the authentic 1990s rural Lithuanian village environment for Pamiškė:
-- Utility poles, overhead power lines, street lamps, bus stop, village sign, bulletin boards,
-- fences, gates, driveways, outbuildings (firewood sheds, outhouses, wells), gardens,
-- apartment courtyard (clotheslines, carpet beater, benches), workshops (inspection ramps, barrels),
-- and agricultural details.

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RoadNetworkData = require(Shared:WaitForChild("World"):WaitForChild("RoadNetworkData"))
local SettlementLayout = require(Shared:WaitForChild("Environment"):WaitForChild("SettlementLayout"))

type BuildingPlot = SettlementLayout.BuildingPlot

local SettlementEnvironment = {}

local FOLDER_NAME = "PamiskeSettlementEnvironment"

local function getOrCreateFolder(name: string, parent: Instance): Folder
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function raycastTerrain(x: number, z: number): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = true
	local result = Workspace:Raycast(
		Vector3.new(x, 1000, z),
		Vector3.new(0, -2000, 0),
		params
	)
	return result and result.Position.Y or nil
end

local function createPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	canCollide: boolean?,
	shape: Enum.PartType?
): BasePart
	-- Upright cylinders are written as (diameter, height, diameter), but Roblox
	-- cylinders run along X, so swap the axes and stand them up.
	if shape == Enum.PartType.Cylinder and size.X == size.Z and size.Y ~= size.X then
		size = Vector3.new(size.Y, size.X, size.Z)
		cf *= CFrame.Angles(0, 0, math.pi / 2)
	end
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = canCollide == true
	part.CanTouch = false
	part.CanQuery = true
	part.CastShadow = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		part.Shape = shape
	end
	part.Parent = parent
	return part
end

-- =============================================================================
-- UTILITY POLES & OVERHEAD WIRES ALONG ROADS
-- =============================================================================
-- True when a spot is clear of every road and its shoulder, including at junctions.
local function isOffRoads(spot: Vector3): boolean
	for id, road in pairs(RoadNetworkData.getAllRoads()) do
		local limit = road.width * 0.5 + 5
		for segment = 1, #road.points - 1 do
			local steps = math.ceil((road.points[segment + 1] - road.points[segment]).Magnitude / 4)
			for step = 0, steps do
				local point = RoadNetworkData.evaluateSegment(id, segment, step / steps)
				if (point.X - spot.X) ^ 2 + (point.Z - spot.Z) ^ 2 < limit * limit then
					return false
				end
			end
		end
	end
	return true
end

function SettlementEnvironment.buildUtilityPoles(parent: Instance)
	local poleFolder = getOrCreateFolder("UtilityPoles", parent)
	local wireFolder = getOrCreateFolder("Wires", parent)

	local polePositions: { Vector3 } = {}
	local poleRoadIds = { "R2", "R11" }

	for _, roadId in ipairs(poleRoadIds) do
		local road = RoadNetworkData.getRoad(roadId)
		if not road then continue end

		local pts = road.points
		for i = 1, #pts - 1 do
			-- Follow the curved road itself; the straight line between waypoints cuts across it.
			local steps = math.max(1, math.round((pts[i + 1] - pts[i]).Magnitude / 75))
			for step = 0, steps - 1 do
				local roadPoint, tangent = RoadNetworkData.evaluateSegment(roadId, i, step / steps)
				local roadside = Vector3.new(-tangent.Z, 0, tangent.X).Unit
				local offset = roadPoint + roadside * (road.width * 0.5 + 7)
				local groundY = if isOffRoads(offset) then raycastTerrain(offset.X, offset.Z) else nil
				if groundY then
					table.insert(polePositions, Vector3.new(offset.X, groundY, offset.Z))
				end
			end
		end
	end

	local poleTipAttachments: { Vector3 } = {}

	for idx, pos in ipairs(polePositions) do
		local poleModel = Instance.new("Model")
		poleModel.Name = string.format("UtilityPole_%d", idx)
		poleModel.Parent = poleFolder

		-- Concrete base sleeve
		createPart(poleModel, "ConcreteBase", Vector3.new(1.4, 4.5, 1.4), CFrame.new(pos.X, pos.Y + 1.5, pos.Z), Color3.fromRGB(130, 128, 122), Enum.Material.Concrete, true)

		-- Wooden utility pole
		local poleHeight = 25.0
		createPart(poleModel, "WoodPole", Vector3.new(1.1, poleHeight, 1.1), CFrame.new(pos.X, pos.Y + poleHeight * 0.5 + 2.0, pos.Z), Color3.fromRGB(95, 75, 55), Enum.Material.Wood, true, Enum.PartType.Cylinder)

		-- Wooden crossarm near top
		local crossarmY = pos.Y + poleHeight + 0.5
		createPart(poleModel, "Crossarm", Vector3.new(5.0, 0.4, 0.4), CFrame.new(pos.X, crossarmY, pos.Z), Color3.fromRGB(80, 60, 45), Enum.Material.Wood, false)

		-- Ceramic insulators
		for _, ix in ipairs({-2.0, 0.0, 2.0}) do
			createPart(poleModel, "Insulator", Vector3.new(0.3, 0.6, 0.3), CFrame.new(pos.X + ix, crossarmY + 0.4, pos.Z), Color3.fromRGB(220, 225, 230), Enum.Material.Glass, false, Enum.PartType.Cylinder)
		end

		table.insert(poleTipAttachments, Vector3.new(pos.X, crossarmY + 0.6, pos.Z))

		-- Street lamp on every 2nd pole in village core
		if idx % 2 == 1 and idx <= 12 then
			local lampArm = createPart(poleModel, "LampArm", Vector3.new(0.2, 0.2, 3.2), CFrame.new(pos.X, crossarmY - 2.5, pos.Z + 1.6), Color3.fromRGB(60, 65, 60), Enum.Material.Metal, false)
			local lampShade = createPart(poleModel, "LampShade", Vector3.new(1.4, 0.6, 1.4), CFrame.new(pos.X, crossarmY - 2.8, pos.Z + 3.0), Color3.fromRGB(180, 185, 175), Enum.Material.Metal, false)
			local bulb = createPart(poleModel, "Bulb", Vector3.new(0.5, 0.5, 0.5), CFrame.new(pos.X, crossarmY - 3.1, pos.Z + 3.0), Color3.fromRGB(255, 240, 190), Enum.Material.Neon, false, Enum.PartType.Ball)

			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 235, 180)
			light.Brightness = 1.2
			light.Range = 32
			light.Shadows = false
			light.Parent = bulb
		end
	end

	-- Connect wires between consecutive poles
	for i = 1, #poleTipAttachments - 1 do
		local a = poleTipAttachments[i]
		local b = poleTipAttachments[i + 1]
		local dist = (b - a).Magnitude
		if dist < 120 then
			local mid = (a + b) * 0.5 - Vector3.new(0, 0.6, 0) -- subtle wire catenary sag
			createPart(wireFolder, "Wire_" .. i, Vector3.new(0.12, 0.12, dist), CFrame.lookAt(mid, b), Color3.fromRGB(35, 35, 35), Enum.Material.Metal, false)
		end
	end
end

-- =============================================================================
-- VILLAGE INFRASTRUCTURE: BUS STOP, VILLAGE SIGN, BULLETIN BOARD
-- =============================================================================
function SettlementEnvironment.buildVillageLandmarks(parent: Instance)
	local folder = getOrCreateFolder("VillageLandmarks", parent)

	-- 1. Authentic Concrete Bus Stop ("Pamiškės stotelė") near village entrance (R2 WP4 roadside)
	local stopPos = Vector3.new(-2125, 0, 874)
	local groundY = raycastTerrain(stopPos.X, stopPos.Z) or 128.5
	local stopCFrame = CFrame.new(stopPos.X, groundY, stopPos.Z) * CFrame.Angles(0, math.rad(-15), 0)

	local stopModel = Instance.new("Model")
	stopModel.Name = "BusStop_Pamiske"
	stopModel.Parent = folder

	-- Concrete foundation slab
	createPart(stopModel, "Platform", Vector3.new(16.0, 0.4, 10.0), stopCFrame * CFrame.new(0, 0.2, 0), Color3.fromRGB(130, 128, 122), Enum.Material.Concrete, true)

	-- Curved concrete canopy shelter (Authentic Soviet pavilion)
	local concreteColor = Color3.fromRGB(205, 202, 188)
	createPart(stopModel, "BackWall", Vector3.new(14.0, 8.5, 0.5), stopCFrame * CFrame.new(0, 4.45, 4.5), concreteColor, Enum.Material.Concrete, true)
	createPart(stopModel, "SideWallLeft", Vector3.new(0.5, 8.5, 8.0), stopCFrame * CFrame.new(-6.8, 4.45, 0.5), concreteColor, Enum.Material.Concrete, true)
	createPart(stopModel, "SideWallRight", Vector3.new(0.5, 8.5, 8.0), stopCFrame * CFrame.new(6.8, 4.45, 0.5), concreteColor, Enum.Material.Concrete, true)
	createPart(stopModel, "RoofCanopy", Vector3.new(15.5, 0.5, 11.0), stopCFrame * CFrame.new(0, 8.9, -0.5), concreteColor, Enum.Material.Concrete, true)

	-- Wooden slatted passenger bench inside
	createPart(stopModel, "BenchSeat", Vector3.new(11.0, 0.3, 1.8), stopCFrame * CFrame.new(0, 1.8, 3.2), Color3.fromRGB(140, 95, 60), Enum.Material.Wood, true)
	createPart(stopModel, "BenchBack", Vector3.new(11.0, 1.4, 0.3), stopCFrame * CFrame.new(0, 2.7, 4.1), Color3.fromRGB(140, 95, 60), Enum.Material.Wood, true)

	-- Bus Stop Signpost ("STOTELĖ / PAMIŠKĖ")
	local signPost = createPart(stopModel, "SignPost", Vector3.new(0.3, 10.0, 0.3), stopCFrame * CFrame.new(9.0, 5.0, -3.5), Color3.fromRGB(60, 65, 60), Enum.Material.Metal, true)
	local signPlate = createPart(stopModel, "SignPlate", Vector3.new(2.4, 3.2, 0.1), stopCFrame * CFrame.new(9.0, 8.5, -3.5), Color3.fromRGB(240, 215, 60), Enum.Material.Metal, false)
	local sGui = Instance.new("SurfaceGui")
	sGui.Face = Enum.NormalId.Front
	sGui.LightInfluence = 0
	sGui.Parent = signPlate
	local sLabel = Instance.new("TextLabel")
	sLabel.Size = UDim2.fromScale(1, 1)
	sLabel.BackgroundTransparency = 1
	sLabel.Text = "🚌\nSTOTELĖ\nPAMIŠKĖ"
	sLabel.TextColor3 = Color3.fromRGB(20, 25, 30)
	sLabel.Font = Enum.Font.GothamBold
	sLabel.TextScaled = true
	sLabel.Parent = sGui

	-- Concrete roadside trash bin
	createPart(stopModel, "TrashBin", Vector3.new(1.4, 2.2, 1.4), stopCFrame * CFrame.new(-8.5, 1.1, -2.5), Color3.fromRGB(120, 120, 115), Enum.Material.Concrete, true, Enum.PartType.Cylinder)

	-- 2. Traditional Wooden Lithuanian Village Entrance Signpost ("PAMIŠKĖ" stogastulpis)
	local signPos = Vector3.new(-2170, 0, 842)
	local signGroundY = raycastTerrain(signPos.X, signPos.Z) or 128.5
	local entranceModel = Instance.new("Model")
	entranceModel.Name = "VillageSign_Pamiske"
	entranceModel.Parent = folder

	local signCf = CFrame.new(signPos.X, signGroundY, signPos.Z) * CFrame.Angles(0, math.rad(20), 0)
	createPart(entranceModel, "CarvedPost", Vector3.new(1.2, 12.0, 1.2), signCf * CFrame.new(0, 6.0, 0), Color3.fromRGB(100, 75, 50), Enum.Material.Wood, true)
	local board = createPart(entranceModel, "NameBoard", Vector3.new(6.8, 1.8, 0.4), signCf * CFrame.new(0, 9.5, 0), Color3.fromRGB(210, 205, 185), Enum.Material.Wood, true)
	-- Traditional pitched rooflet
	createPart(entranceModel, "RoofletLeft", Vector3.new(4.2, 0.3, 1.4), signCf * CFrame.new(-1.8, 11.2, 0) * CFrame.Angles(0, 0, math.rad(30)), Color3.fromRGB(80, 55, 40), Enum.Material.Wood, false)
	createPart(entranceModel, "RoofletRight", Vector3.new(4.2, 0.3, 1.4), signCf * CFrame.new(1.8, 11.2, 0) * CFrame.Angles(0, 0, math.rad(-30)), Color3.fromRGB(80, 55, 40), Enum.Material.Wood, false)

	local bGui = Instance.new("SurfaceGui")
	bGui.Face = Enum.NormalId.Front
	bGui.LightInfluence = 0
	bGui.Parent = board
	local bLabel = Instance.new("TextLabel")
	bLabel.Size = UDim2.fromScale(1, 1)
	bLabel.BackgroundTransparency = 1
	bLabel.Text = "PAMIŠKĖ"
	bLabel.TextColor3 = Color3.fromRGB(45, 55, 45)
	bLabel.Font = Enum.Font.GothamBold
	bLabel.TextScaled = true
	bLabel.Parent = bGui

	-- 3. Community Bulletin Board ("Skelbimų lenta") beside Village Shop
	local bbPos = Vector3.new(-2342, 0, 832)
	local bbGroundY = raycastTerrain(bbPos.X, bbPos.Z) or 119.2
	local bbCf = CFrame.new(bbPos.X, bbGroundY, bbPos.Z) * CFrame.Angles(0, math.rad(-20), 0)
	local bbModel = Instance.new("Model")
	bbModel.Name = "BulletinBoard"
	bbModel.Parent = folder

	for _, px in ipairs({-3.0, 3.0}) do
		createPart(bbModel, "Post", Vector3.new(0.4, 9.0, 0.4), bbCf * CFrame.new(px, 4.5, 0), Color3.fromRGB(90, 70, 50), Enum.Material.Wood, true)
	end
	local boardPart = createPart(bbModel, "Board", Vector3.new(6.4, 4.2, 0.3), bbCf * CFrame.new(0, 6.2, 0), Color3.fromRGB(175, 165, 140), Enum.Material.Wood, false)
	createPart(bbModel, "Rooflet", Vector3.new(7.2, 0.3, 1.6), bbCf * CFrame.new(0, 8.5, 0) * CFrame.Angles(math.rad(15), 0, 0), Color3.fromRGB(115, 82, 66), Enum.Material.Metal, false)

	local bbGui = Instance.new("SurfaceGui")
	bbGui.Face = Enum.NormalId.Front
	bbGui.LightInfluence = 0
	bbGui.Parent = boardPart
	local bbLabel = Instance.new("TextLabel")
	bbLabel.Size = UDim2.fromScale(1, 1)
	bbLabel.BackgroundTransparency = 1
	bbLabel.Text = "SKELBIMAI\n• Parduodamas mopedas 'Delta'\n• Bulvių kasimas šeštadienį\n• Autobuso tvarkaraštis"
	bbLabel.TextColor3 = Color3.fromRGB(30, 30, 30)
	bbLabel.Font = Enum.Font.GothamMedium
	bbLabel.TextScaled = true
	bbLabel.Parent = bbGui
end

-- =============================================================================
-- AUTHENTIC YARDS, FENCES, OUTBUILDINGS & GARDENS
-- =============================================================================

-- Traditional Lithuanian wooden picket fence section
local function buildPicketFence(parent: Instance, startPos: Vector3, endPos: Vector3, fenceColor: Color3)
	local dir = endPos - startPos
	local length = dir.Magnitude
	if length < 2 then return end
	local unitDir = dir.Unit
	local rotY = math.atan2(unitDir.X, unitDir.Z)

	local postInterval = 8.0
	local numPosts = math.max(1, math.round(length / postInterval))

	for p = 0, numPosts do
		local t = p / numPosts
		local pPos = startPos + dir * t
		local gy = raycastTerrain(pPos.X, pPos.Z) or pPos.Y
		createPart(parent, "FencePost", Vector3.new(0.5, 4.5, 0.5), CFrame.new(pPos.X, gy + 2.2, pPos.Z), fenceColor, Enum.Material.Wood, true)
	end

	-- Horizontal cross-rails and pickets
	local mid = (startPos + endPos) * 0.5
	local midGy = raycastTerrain(mid.X, mid.Z) or mid.Y
	local fenceCf = CFrame.new(mid.X, midGy + 2.2, mid.Z) * CFrame.Angles(0, rotY + math.pi * 0.5, 0)

	createPart(parent, "UpperRail", Vector3.new(length, 0.25, 0.25), fenceCf * CFrame.new(0, 1.2, 0), fenceColor, Enum.Material.Wood, false)
	createPart(parent, "LowerRail", Vector3.new(length, 0.25, 0.25), fenceCf * CFrame.new(0, -1.0, 0), fenceColor, Enum.Material.Wood, false)

	-- Vertical pickets (represented as continuous slatted appearance part for high performance)
	createPart(parent, "Pickets", Vector3.new(length, 3.4, 0.15), fenceCf, fenceColor, Enum.Material.WoodPlanks, false)
end

-- Firewood shed (Malkinė) with stacked firewood
local function buildFirewoodShed(parent: Instance, cf: CFrame)
	local shed = Instance.new("Model")
	shed.Name = "FirewoodShed"
	shed.Parent = parent

	local sw, sl, sh = 10.0, 8.0, 7.5
	-- 4 Corner timber posts
	local postColor = Color3.fromRGB(80, 60, 45)
	for _, dx in ipairs({-sw * 0.5, sw * 0.5}) do
		for _, dz in ipairs({-sl * 0.5, sl * 0.5}) do
			createPart(shed, "Post", Vector3.new(0.6, sh, 0.6), cf * CFrame.new(dx, sh * 0.5, dz), postColor, Enum.Material.Wood, true)
		end
	end
	-- Corrugated rusted tin single-pitch shed roof
	createPart(shed, "Roof", Vector3.new(sw + 1.2, 0.3, sl + 1.2), cf * CFrame.new(0, sh + 0.3, 0) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(120, 75, 55), Enum.Material.Metal, true)
	-- Back wall slats
	createPart(shed, "BackWall", Vector3.new(sw, sh - 1, 0.2), cf * CFrame.new(0, sh * 0.5, sl * 0.5), Color3.fromRGB(100, 80, 65), Enum.Material.WoodPlanks, true)

	-- Stacked split firewood logs (Birch white bark + darker ends)
	createPart(shed, "FirewoodStack", Vector3.new(sw - 1.2, 4.5, sl - 2.0), cf * CFrame.new(0, 2.25, 0.5), Color3.fromRGB(220, 215, 205), Enum.Material.Wood, true)
	createPart(shed, "WoodBarkTrim", Vector3.new(sw - 1.0, 4.2, 0.3), cf * CFrame.new(0, 2.2, -sl * 0.5 + 1.0), Color3.fromRGB(70, 50, 40), Enum.Material.WoodPlanks, false)
end

-- Rural outdoor wooden privy (Lauko tualetas)
local function buildOuthouse(parent: Instance, cf: CFrame)
	local privy = Instance.new("Model")
	privy.Name = "Outhouse"
	privy.Parent = parent

	local pw, pl, ph = 4.2, 4.2, 7.8
	createPart(privy, "Walls", Vector3.new(pw, ph, pl), cf * CFrame.new(0, ph * 0.5, 0), Color3.fromRGB(115, 95, 75), Enum.Material.WoodPlanks, true)
	createPart(privy, "SlopedRoof", Vector3.new(pw + 0.8, 0.25, pl + 0.8), cf * CFrame.new(0, ph + 0.3, 0) * CFrame.Angles(math.rad(-12), 0, 0), Color3.fromRGB(90, 85, 80), Enum.Material.Slate, true)
	createPart(privy, "Door", Vector3.new(2.4, 6.2, 0.2), cf * CFrame.new(0, 3.2, -pl * 0.5 - 0.05), Color3.fromRGB(80, 60, 45), Enum.Material.Wood, false)
	-- Heart cutout indicator on door
	createPart(privy, "HeartVent", Vector3.new(0.6, 0.6, 0.25), cf * CFrame.new(0, 5.2, -pl * 0.5 - 0.1), Color3.fromRGB(25, 20, 15), Enum.Material.SmoothPlastic, false)
end

-- Traditional wooden water well (Šulinys)
local function buildWell(parent: Instance, cf: CFrame)
	local well = Instance.new("Model")
	well.Name = "WaterWell"
	well.Parent = parent

	-- Stone / timber well ring
	createPart(well, "WellBase", Vector3.new(4.5, 2.8, 4.5), cf * CFrame.new(0, 1.4, 0), Color3.fromRGB(110, 105, 100), Enum.Material.Cobblestone, true, Enum.PartType.Cylinder)
	-- Wooden upright posts
	for _, px in ipairs({-2.0, 2.0}) do
		createPart(well, "Upright", Vector3.new(0.4, 7.0, 0.4), cf * CFrame.new(px, 3.5, 0), Color3.fromRGB(85, 65, 45), Enum.Material.Wood, true)
	end
	-- Pitched rooflet
	createPart(well, "RoofLeft", Vector3.new(2.8, 0.25, 5.0), cf * CFrame.new(-1.1, 7.2, 0) * CFrame.Angles(0, 0, math.rad(35)), Color3.fromRGB(75, 55, 40), Enum.Material.Wood, false)
	createPart(well, "RoofRight", Vector3.new(2.8, 0.25, 5.0), cf * CFrame.new(1.1, 7.2, 0) * CFrame.Angles(0, 0, math.rad(-35)), Color3.fromRGB(75, 55, 40), Enum.Material.Wood, false)
	-- Crank spindle & bucket
	createPart(well, "Spindle", Vector3.new(4.0, 0.4, 0.4), cf * CFrame.new(0, 5.2, 0), Color3.fromRGB(120, 100, 80), Enum.Material.Wood, false)
	createPart(well, "Bucket", Vector3.new(1.0, 1.2, 1.0), cf * CFrame.new(0, 3.2, 0), Color3.fromRGB(90, 95, 100), Enum.Material.Metal, false, Enum.PartType.Cylinder)
end

-- Tilled vegetable garden patch (Daržas) with cabbage/potato furrows
local function buildVegetableGarden(parent: Instance, cf: CFrame, sizeX: number, sizeZ: number)
	local garden = Instance.new("Model")
	garden.Name = "VegetableGarden"
	garden.Parent = parent

	-- Tilled dark rich soil bed
	createPart(garden, "TilledSoil", Vector3.new(sizeX, 0.3, sizeZ), cf * CFrame.new(0, 0.15, 0), Color3.fromRGB(72, 60, 48), Enum.Material.Ground, true)

	-- Furrow rows & green leafy crop rows
	local rowSpacing = 3.2
	local numRows = math.floor(sizeZ / rowSpacing)
	for r = 1, numRows do
		local zOffset = -sizeZ * 0.5 + (r - 0.5) * rowSpacing
		createPart(garden, "SoilMound_" .. r, Vector3.new(sizeX - 1.0, 0.3, 1.4), cf * CFrame.new(0, 0.35, zOffset), Color3.fromRGB(60, 50, 40), Enum.Material.Mud, false)
		-- Plant foliage heads
		createPart(garden, "Crops_" .. r, Vector3.new(sizeX - 2.0, 0.6, 0.9), cf * CFrame.new(0, 0.7, zOffset), Color3.fromRGB(85, 130, 65), Enum.Material.LeafyGrass, false)
	end
end

-- Fruit tree (Apple / Rowan)
local function buildFruitTree(parent: Instance, cf: CFrame, leafColor: Color3?)
	local tree = Instance.new("Model")
	tree.Name = "OrchardTree"
	tree.Parent = parent

	local trunkH = 8.0
	createPart(tree, "Trunk", Vector3.new(1.2, trunkH, 1.2), cf * CFrame.new(0, trunkH * 0.5, 0), Color3.fromRGB(85, 68, 52), Enum.Material.Wood, true, Enum.PartType.Cylinder)
	-- Gnarled branch
	createPart(tree, "Branch", Vector3.new(4.0, 0.8, 0.8), cf * CFrame.new(1.0, trunkH - 1.0, 0) * CFrame.Angles(0, 0, math.rad(25)), Color3.fromRGB(85, 68, 52), Enum.Material.Wood, false)
	-- Foliage crown
	local col = leafColor or Color3.fromRGB(88, 125, 65)
	createPart(tree, "Crown", Vector3.new(10.0, 8.5, 10.0), cf * CFrame.new(0, trunkH + 3.5, 0), col, Enum.Material.LeafyGrass, false, Enum.PartType.Ball)
	-- Small apple details
	createPart(tree, "Apples", Vector3.new(6.0, 5.0, 6.0), cf * CFrame.new(0, trunkH + 3.0, 0), Color3.fromRGB(180, 45, 35), Enum.Material.Plastic, false, Enum.PartType.Ball)
end

-- Soviet Apartment Courtyard Details (Daugiabučio kiemas)
local function buildApartmentCourtyard(parent: Instance, plotCf: CFrame)
	local court = Instance.new("Model")
	court.Name = "ApartmentCourtyard"
	court.Parent = parent

	-- 1. Metal Carpet Beating Rack (Kilimų dulkintuvas)
	local beaterCf = plotCf * CFrame.new(18.0, 0, 16.0)
	local gy = raycastTerrain(beaterCf.Position.X, beaterCf.Position.Z) or beaterCf.Position.Y
	beaterCf = CFrame.new(beaterCf.Position.X, gy, beaterCf.Position.Z)
	createPart(court, "BeaterLegLeft", Vector3.new(0.3, 7.5, 0.3), beaterCf * CFrame.new(-4.0, 3.75, 0), Color3.fromRGB(60, 95, 75), Enum.Material.Metal, true)
	createPart(court, "BeaterLegRight", Vector3.new(0.3, 7.5, 0.3), beaterCf * CFrame.new(4.0, 3.75, 0), Color3.fromRGB(60, 95, 75), Enum.Material.Metal, true)
	createPart(court, "BeaterTopBar", Vector3.new(8.5, 0.3, 0.3), beaterCf * CFrame.new(0, 7.5, 0), Color3.fromRGB(60, 95, 75), Enum.Material.Metal, true)
	createPart(court, "BeaterMidBar", Vector3.new(8.5, 0.3, 0.3), beaterCf * CFrame.new(0, 3.8, 0), Color3.fromRGB(60, 95, 75), Enum.Material.Metal, false)

	-- 2. Clothesline T-posts (Skalbinių džiovykla)
	local lineCf1 = plotCf * CFrame.new(-18.0, 0, 12.0)
	local lineCf2 = plotCf * CFrame.new(-18.0, 0, 26.0)
	local gy1 = raycastTerrain(lineCf1.Position.X, lineCf1.Position.Z) or lineCf1.Position.Y
	local gy2 = raycastTerrain(lineCf2.Position.X, lineCf2.Position.Z) or lineCf2.Position.Y
	lineCf1 = CFrame.new(lineCf1.Position.X, gy1, lineCf1.Position.Z)
	lineCf2 = CFrame.new(lineCf2.Position.X, gy2, lineCf2.Position.Z)

	for idx, lcf in ipairs({lineCf1, lineCf2}) do
		createPart(court, "TPost_" .. idx, Vector3.new(0.3, 7.0, 0.3), lcf * CFrame.new(0, 3.5, 0), Color3.fromRGB(60, 95, 75), Enum.Material.Metal, true)
		createPart(court, "TCross_" .. idx, Vector3.new(5.0, 0.3, 0.3), lcf * CFrame.new(0, 7.0, 0), Color3.fromRGB(60, 95, 75), Enum.Material.Metal, false)
	end
	-- Parallel clotheslines
	for _, lx in ipairs({-2.0, 0.0, 2.0}) do
		createPart(court, "Line", Vector3.new(0.08, 0.08, 14.0), CFrame.new((lineCf1.Position + lineCf2.Position) * 0.5 + Vector3.new(lx, 6.9, 0)), Color3.fromRGB(220, 220, 220), Enum.Material.Fabric, false)
	end

	-- 3. Waste Dumpster Enclosure with Soviet metal bins
	local binCf = plotCf * CFrame.new(22.0, 0, -22.0)
	local binGy = raycastTerrain(binCf.Position.X, binCf.Position.Z) or binCf.Position.Y
	binCf = CFrame.new(binCf.Position.X, binGy, binCf.Position.Z)
	createPart(court, "DumpsterPad", Vector3.new(12.0, 0.3, 8.0), binCf * CFrame.new(0, 0.15, 0), Color3.fromRGB(120, 118, 112), Enum.Material.Concrete, true)
	createPart(court, "DumpsterWall", Vector3.new(12.0, 4.0, 0.4), binCf * CFrame.new(0, 2.0, 4.0), Color3.fromRGB(130, 128, 122), Enum.Material.Concrete, true)
	for b = 1, 3 do
		createPart(court, "DumpsterBin_" .. b, Vector3.new(3.2, 3.2, 3.2), binCf * CFrame.new(-4.0 + (b - 1) * 4.0, 1.8, 0), Color3.fromRGB(65, 85, 70), Enum.Material.Metal, true)
	end

	-- 4. Wooden benches under birch trees
	local benchCf = plotCf * CFrame.new(-10.0, 0, -18.0)
	local benchGy = raycastTerrain(benchCf.Position.X, benchCf.Position.Z) or benchCf.Position.Y
	benchCf = CFrame.new(benchCf.Position.X, benchGy, benchCf.Position.Z)
	createPart(court, "CourtBench", Vector3.new(7.0, 0.4, 1.8), benchCf * CFrame.new(0, 1.6, 0), Color3.fromRGB(135, 90, 55), Enum.Material.Wood, true)
	createPart(court, "CourtBenchBack", Vector3.new(7.0, 1.6, 0.3), benchCf * CFrame.new(0, 2.6, 0.9), Color3.fromRGB(135, 90, 55), Enum.Material.Wood, true)

	-- Birch tree
	buildFruitTree(court, plotCf * CFrame.new(-12.0, 0, -24.0), Color3.fromRGB(105, 145, 75))
end

-- Outdoor vehicle repair inspection ramp (Estakada) for workshop plots
local function buildInspectionRamp(parent: Instance, cf: CFrame)
	local ramp = Instance.new("Model")
	ramp.Name = "InspectionRamp"
	ramp.Parent = parent

	local rw, rl, rh = 8.0, 24.0, 4.0
	-- Elevated twin concrete/steel tracks with drive-up slope
	for _, tx in ipairs({-2.8, 2.8}) do
		-- Flat elevated working section
		createPart(ramp, "TrackElevated", Vector3.new(1.8, 0.4, 14.0), cf * CFrame.new(tx, rh, 3.0), Color3.fromRGB(115, 112, 108), Enum.Material.Concrete, true)
		-- Incline approach ramp
		createPart(ramp, "TrackIncline", Vector3.new(1.8, 0.4, 10.5), cf * CFrame.new(tx, rh * 0.5, -9.0) * CFrame.Angles(math.rad(-22), 0, 0), Color3.fromRGB(115, 112, 108), Enum.Material.Concrete, true)
		-- Concrete support pillars
		for _, pz in ipairs({-2.0, 5.0, 9.0}) do
			createPart(ramp, "Pillar", Vector3.new(1.4, rh, 1.4), cf * CFrame.new(tx, rh * 0.5, pz), Color3.fromRGB(125, 122, 118), Enum.Material.Concrete, true)
		end
	end

	-- Stack of old tires and oil barrels beside the ramp
	createPart(ramp, "OilDrumRed", Vector3.new(2.2, 3.2, 2.2), cf * CFrame.new(5.5, 1.6, 4.0), Color3.fromRGB(160, 45, 35), Enum.Material.Metal, true, Enum.PartType.Cylinder)
	createPart(ramp, "OilDrumBlue", Vector3.new(2.2, 3.2, 2.2), cf * CFrame.new(5.5, 1.6, 6.5), Color3.fromRGB(45, 80, 130), Enum.Material.Metal, true, Enum.PartType.Cylinder)
	createPart(ramp, "TireStack", Vector3.new(2.4, 2.4, 2.4), cf * CFrame.new(-5.5, 1.2, 4.0), Color3.fromRGB(28, 28, 28), Enum.Material.SmoothPlastic, true, Enum.PartType.Cylinder)
end

-- Stacks of cut timber lumber for sawmill plots
local function buildLumberStacks(parent: Instance, cf: CFrame)
	local sawmill = Instance.new("Model")
	sawmill.Name = "LumberYard"
	sawmill.Parent = parent

	-- 2 Neatly stacked lumber stacks with spacer battens
	for _, sx in ipairs({-8.0, 8.0}) do
		createPart(sawmill, "LumberStack", Vector3.new(6.0, 5.5, 16.0), cf * CFrame.new(sx, 2.75, 0), Color3.fromRGB(205, 185, 140), Enum.Material.WoodPlanks, true)
		createPart(sawmill, "StackTarp", Vector3.new(6.4, 0.2, 16.4), cf * CFrame.new(sx, 5.6, 0), Color3.fromRGB(45, 75, 95), Enum.Material.Fabric, false)
	end
	-- Log pile awaiting sawing
	for l = 1, 4 do
		createPart(sawmill, "Log_" .. l, Vector3.new(1.8, 1.8, 18.0), cf * CFrame.new(-1.0 + (l - 2) * 2.0, 0.9, -12.0), Color3.fromRGB(90, 70, 50), Enum.Material.Wood, true, Enum.PartType.Cylinder)
	end
end

-- =============================================================================
-- MASTER PLOT ENRICHMENT
-- =============================================================================
function SettlementEnvironment.enrichPlot(parent: Instance, plot: BuildingPlot, plotCFrame: CFrame)
	local plotFolder = getOrCreateFolder("Plot_" .. plot.plotId, parent)

	local kind = plot.buildingKind

	-- 1. Residential plots (Farmhouses & Brick houses)
	if kind == "Farmhouse_Timber" or kind == "House_Brick" then
		-- Driveway connecting to road
		local driveCf = plotCFrame * CFrame.new(12.0, 0, -plot.setbackStuds * 0.5)
		local dGy = raycastTerrain(driveCf.Position.X, driveCf.Position.Z) or driveCf.Position.Y
		createPart(plotFolder, "Driveway", Vector3.new(8.0, 0.2, plot.setbackStuds), CFrame.new(driveCf.Position.X, dGy + 0.1, driveCf.Position.Z) * CFrame.Angles(0, math.rad(plot.rotationYDeg), 0), Color3.fromRGB(115, 110, 98), Enum.Material.Sandstone, false)

		-- Front boundary picket fence along road setback
		local fenceZ = -plot.setbackStuds * 0.8
		local fLeft = plotCFrame:PointToWorldSpace(Vector3.new(-22.0, 0, fenceZ))
		local fGateLeft = plotCFrame:PointToWorldSpace(Vector3.new(-3.0, 0, fenceZ))
		local fGateRight = plotCFrame:PointToWorldSpace(Vector3.new(3.0, 0, fenceZ))
		local fRight = plotCFrame:PointToWorldSpace(Vector3.new(22.0, 0, fenceZ))

		local fenceCol = if kind == "House_Brick" then Color3.fromRGB(225, 222, 215) else Color3.fromRGB(150, 140, 125)
		buildPicketFence(plotFolder, fLeft, fGateLeft, fenceCol)
		buildPicketFence(plotFolder, fGateRight, fRight, fenceCol)

		-- Firewood shed in rear yard
		local shedCf = plotCFrame * CFrame.new(-14.0, 0, 18.0)
		local shedGy = raycastTerrain(shedCf.Position.X, shedCf.Position.Z) or shedCf.Position.Y
		buildFirewoodShed(plotFolder, CFrame.new(shedCf.Position.X, shedGy, shedCf.Position.Z) * CFrame.Angles(0, math.rad(plot.rotationYDeg + 90), 0))

		-- Outhouse in far corner
		local outhouseCf = plotCFrame * CFrame.new(16.0, 0, 24.0)
		local outGy = raycastTerrain(outhouseCf.Position.X, outhouseCf.Position.Z) or outhouseCf.Position.Y
		buildOuthouse(plotFolder, CFrame.new(outhouseCf.Position.X, outGy, outhouseCf.Position.Z) * CFrame.Angles(0, math.rad(plot.rotationYDeg), 0))

		-- Water well
		local wellCf = plotCFrame * CFrame.new(-12.0, 0, -8.0)
		local wellGy = raycastTerrain(wellCf.Position.X, wellCf.Position.Z) or wellCf.Position.Y
		buildWell(plotFolder, CFrame.new(wellCf.Position.X, wellGy, wellCf.Position.Z))

		-- Vegetable garden
		local gardenCf = plotCFrame * CFrame.new(14.0, 0, 8.0)
		local garGy = raycastTerrain(gardenCf.Position.X, gardenCf.Position.Z) or gardenCf.Position.Y
		buildVegetableGarden(plotFolder, CFrame.new(gardenCf.Position.X, garGy, gardenCf.Position.Z) * CFrame.Angles(0, math.rad(plot.rotationYDeg), 0), 16.0, 22.0)

		-- Fruit trees
		local tree1Cf = plotCFrame * CFrame.new(-16.0, 0, -2.0)
		local t1Gy = raycastTerrain(tree1Cf.Position.X, tree1Cf.Position.Z) or tree1Cf.Position.Y
		buildFruitTree(plotFolder, CFrame.new(tree1Cf.Position.X, t1Gy, tree1Cf.Position.Z))

	-- 2. Soviet Apartment Block
	elseif kind == "Apartment_Soviet" then
		buildApartmentCourtyard(plotFolder, plotCFrame)

	-- 3. Village Shop
	elseif kind == "Shop_Village" then
		-- Paved concrete apron in front
		local apronCf = plotCFrame * CFrame.new(0, 0, -14.0)
		local aGy = raycastTerrain(apronCf.Position.X, apronCf.Position.Z) or apronCf.Position.Y
		createPart(plotFolder, "ShopApron", Vector3.new(24.0, 0.25, 12.0), CFrame.new(apronCf.Position.X, aGy + 0.1, apronCf.Position.Z) * CFrame.Angles(0, math.rad(plot.rotationYDeg), 0), Color3.fromRGB(130, 128, 122), Enum.Material.Concrete, true)

		-- Bicycle rack (Dviračių stovas)
		local bikeCf = plotCFrame * CFrame.new(-12.0, 0, -12.0)
		local bGy = raycastTerrain(bikeCf.Position.X, bikeCf.Position.Z) or bikeCf.Position.Y
		local rackCf = CFrame.new(bikeCf.Position.X, bGy, bikeCf.Position.Z) * CFrame.Angles(0, math.rad(plot.rotationYDeg), 0)
		createPart(plotFolder, "BikeRackBase", Vector3.new(6.0, 0.2, 2.0), rackCf * CFrame.new(0, 0.1, 0), Color3.fromRGB(70, 75, 70), Enum.Material.Metal, true)
		for r = 1, 4 do
			createPart(plotFolder, "BikeSlot_" .. r, Vector3.new(0.15, 2.2, 1.8), rackCf * CFrame.new(-2.25 + (r - 0.5) * 1.5, 1.1, 0), Color3.fromRGB(70, 75, 70), Enum.Material.Metal, false)
		end

	-- 4. Workshops & Garages
	elseif kind == "Workshop_Garage" then
		local rampCf = plotCFrame * CFrame.new(16.0, 0, -8.0)
		local rGy = raycastTerrain(rampCf.Position.X, rampCf.Position.Z) or rampCf.Position.Y
		buildInspectionRamp(plotFolder, CFrame.new(rampCf.Position.X, rGy, rampCf.Position.Z) * CFrame.Angles(0, math.rad(plot.rotationYDeg), 0))

	-- 5. Agricultural Barn
	elseif kind == "Barn_Agricultural" then
		-- Haystack in field
		local hayCf = plotCFrame * CFrame.new(22.0, 0, 16.0)
		local hGy = raycastTerrain(hayCf.Position.X, hayCf.Position.Z) or hayCf.Position.Y
		createPart(plotFolder, "Haystack", Vector3.new(10.0, 9.0, 10.0), CFrame.new(hayCf.Position.X, hGy + 4.5, hayCf.Position.Z), Color3.fromRGB(195, 175, 95), Enum.Material.Grass, true, Enum.PartType.Ball)

		-- Rough timber livestock fence
		local f1 = plotCFrame:PointToWorldSpace(Vector3.new(10.0, 0, 26.0))
		local f2 = plotCFrame:PointToWorldSpace(Vector3.new(30.0, 0, 26.0))
		buildPicketFence(plotFolder, f1, f2, Color3.fromRGB(110, 90, 70))

	-- 6. Abandoned House
	elseif kind == "House_Abandoned" then
		-- Collapsed rotted fence sections
		local f1 = plotCFrame:PointToWorldSpace(Vector3.new(-16.0, 0, -plot.setbackStuds * 0.7))
		local f2 = plotCFrame:PointToWorldSpace(Vector3.new(4.0, 0, -plot.setbackStuds * 0.7))
		buildPicketFence(plotFolder, f1, f2, Color3.fromRGB(90, 85, 80))
		-- Broken barrel and scrap in weeds
		local scrapCf = plotCFrame * CFrame.new(-8.0, 0, -10.0)
		local sGy = raycastTerrain(scrapCf.Position.X, scrapCf.Position.Z) or scrapCf.Position.Y
		createPart(plotFolder, "RustedDrum", Vector3.new(2.2, 3.0, 2.2), CFrame.new(scrapCf.Position.X, sGy + 1.0, scrapCf.Position.Z) * CFrame.Angles(math.rad(25), 0, math.rad(45)), Color3.fromRGB(130, 65, 45), Enum.Material.CorrodedMetal, true, Enum.PartType.Cylinder)
	end
end

-- =============================================================================
-- MAIN ENTRY POINT
-- =============================================================================
function SettlementEnvironment.buildAll(plotsWithCFrames: { { plot: BuildingPlot, cframe: CFrame } }): Folder
	local existing = Workspace:FindFirstChild(FOLDER_NAME)
	if existing then
		existing:Destroy()
	end

	local rootFolder = Instance.new("Folder")
	rootFolder.Name = FOLDER_NAME
	rootFolder.Parent = Workspace

	print("[SettlementEnvironment] Constructing utility poles and wires along village streets...")
	SettlementEnvironment.buildUtilityPoles(rootFolder)

	print("[SettlementEnvironment] Constructing village bus stop, signpost, and bulletin board...")
	SettlementEnvironment.buildVillageLandmarks(rootFolder)

	print(string.format("[SettlementEnvironment] Enriching %d settlement plot yards...", #plotsWithCFrames))
	for _, item in ipairs(plotsWithCFrames) do
		SettlementEnvironment.enrichPlot(rootFolder, item.plot, item.cframe)
	end

	print("[SettlementEnvironment] Settlement streetscape and environment build complete!")
	return rootFolder
end

function SettlementEnvironment.clear()
	local existing = Workspace:FindFirstChild(FOLDER_NAME)
	if existing then
		existing:Destroy()
	end
end

return table.freeze(SettlementEnvironment)
