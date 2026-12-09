--!strict
-- BuildingModels.luau
-- High-fidelity architectural constructors for all 7 Pamiškė building types.
-- Follows authentic 1990s Lithuanian rural architecture and exact BuildingCatalog dimensions.

local BuildingCatalog = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Environment"):WaitForChild("BuildingCatalog"))

local BuildingModels = {}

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
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = canCollide ~= false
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

local function createWedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	canCollide: boolean?
): WedgePart
	local wedge = Instance.new("WedgePart")
	wedge.Name = name
	wedge.Size = size
	wedge.CFrame = cf
	wedge.Color = color
	wedge.Material = material
	wedge.Anchored = true
	wedge.CanCollide = canCollide ~= false
	wedge.CanTouch = false
	wedge.CanQuery = true
	wedge.CastShadow = true
	wedge.TopSurface = Enum.SurfaceType.Smooth
	wedge.BottomSurface = Enum.SurfaceType.Smooth
	wedge.Parent = parent
	return wedge
end

-- =============================================================================
-- 1. Farmhouse_Timber (Lithuanian rural wooden farmhouse / troba)
-- Bounding size: Vector3.new(27.8, 20.5, 48.9)
-- =============================================================================
function BuildingModels.buildFarmhouseTimber(): Model
	local model = Instance.new("Model")
	model.Name = "Farmhouse_Timber"

	local w, l, h = 24.0, 38.0, 9.0
	local root = createPart(model, "PrimaryPart", Vector3.new(w + 1.2, 3.0, l + 1.2), CFrame.new(0, -0.5, 0), Color3.fromRGB(122, 120, 115), Enum.Material.Concrete, true)
	model.PrimaryPart = root

	-- Foundation plinth (embeds deep into terrain for hillside stability)
	root.Name = "Foundation"

	-- Main wooden timber walls
	local wallColor = Color3.fromRGB(158, 122, 82)
	local wallMat = Enum.Material.WoodPlanks
	createPart(model, "MainWalls", Vector3.new(w, h, l), CFrame.new(0, 1.0 + h * 0.5, 0), wallColor, wallMat, true)

	-- Corner posts & belt course (dark timber)
	local trimColor = Color3.fromRGB(71, 51, 36)
	local trimMat = Enum.Material.Wood
	for sx in ipairs({-1, 1}) do
		local xSign = if sx == 1 then -1 else 1
		for sz in ipairs({-1, 1}) do
			local zSign = if sz == 1 then -1 else 1
			createPart(model, "CornerPost", Vector3.new(0.8, h + 0.2, 0.8), CFrame.new(xSign * (w * 0.5 - 0.2), 1.0 + h * 0.5, zSign * (l * 0.5 - 0.2)), trimColor, trimMat, false)
		end
	end
	createPart(model, "BeltCourse", Vector3.new(w + 0.4, 0.4, l + 0.4), CFrame.new(0, 1.0 + h - 0.2, 0), trimColor, trimMat, false)

	-- Gable Roof (Slate grey asbestos / slate shingles)
	local roofColor = Color3.fromRGB(89, 92, 97)
	local roofMat = Enum.Material.Slate
	local pitchDeg = 34.0
	local pitchRad = math.rad(pitchDeg)
	local overhang = 1.8
	local halfW = (w * 0.5) + overhang
	local totalL = l + (overhang * 2.0)
	local rise = halfW * math.tan(pitchRad)
	local slopeLen = math.sqrt(halfW * halfW + rise * rise)

	-- Roof slopes
	createPart(model, "RoofSlopeLeft", Vector3.new(slopeLen, 0.4, totalL),
		CFrame.new(-halfW * 0.5, 1.0 + h + rise * 0.5, 0) * CFrame.Angles(0, 0, pitchRad),
		roofColor, roofMat, true)
	createPart(model, "RoofSlopeRight", Vector3.new(slopeLen, 0.4, totalL),
		CFrame.new(halfW * 0.5, 1.0 + h + rise * 0.5, 0) * CFrame.Angles(0, 0, -pitchRad),
		roofColor, roofMat, true)
	createPart(model, "RoofRidge", Vector3.new(0.6, 0.3, totalL + 0.4),
		CFrame.new(0, 1.0 + h + rise + 0.15, 0),
		Color3.fromRGB(70, 72, 75), Enum.Material.Metal, false)

	-- Gable wall ends (vertical siding)
	for sz in ipairs({-1, 1}) do
		local zSign = if sz == 1 then -1 else 1
		createPart(model, "GableWall", Vector3.new(w * 0.88, rise * 0.88, 0.4),
			CFrame.new(0, 1.0 + h + rise * 0.44, zSign * (l * 0.5 - 0.2)),
			wallColor, wallMat, true)
		-- Attic vent / small decorative window
		createPart(model, "AtticWindow", Vector3.new(1.8, 2.2, 0.5),
			CFrame.new(0, 1.0 + h + rise * 0.55, zSign * (l * 0.5 + 0.05)),
			Color3.fromRGB(230, 227, 220), Enum.Material.SmoothPlastic, false)
	end

	-- Enclosed Front Porch (facing -Z towards street)
	local pw, pl, ph = 9.0, 6.0, 7.5
	local pz = -l * 0.5 - pl * 0.5
	createPart(model, "PorchFoundation", Vector3.new(pw + 0.6, 3.0, pl + 0.6), CFrame.new(0, -0.5, pz), Color3.fromRGB(122, 120, 115), Enum.Material.Concrete, true)
	createPart(model, "PorchWalls", Vector3.new(pw, ph, pl), CFrame.new(0, 1.0 + ph * 0.5, pz), wallColor, wallMat, true)
	createPart(model, "PorchRoofLeft", Vector3.new(pw * 0.65, 0.35, pl + 1.2),
		CFrame.new(-pw * 0.25, 1.0 + ph + 1.5, pz) * CFrame.Angles(0, 0, math.rad(28)),
		roofColor, roofMat, true)
	createPart(model, "PorchRoofRight", Vector3.new(pw * 0.65, 0.35, pl + 1.2),
		CFrame.new(pw * 0.25, 1.0 + ph + 1.5, pz) * CFrame.Angles(0, 0, math.rad(-28)),
		roofColor, roofMat, true)

	-- Porch Entrance Door & 3 wooden steps (facing -Z)
	local doorZ = pz - pl * 0.5
	createPart(model, "FrontDoor", Vector3.new(3.0, 6.5, 0.3), CFrame.new(0, 1.0 + 3.4, doorZ), Color3.fromRGB(71, 51, 36), Enum.Material.Wood, false)
	for i = 1, 3 do
		createPart(model, "PorchStep_" .. i, Vector3.new(4.5, 0.35, 1.1),
			CFrame.new(0, 0.18 + (3 - i) * 0.35, doorZ - 0.5 - i * 1.1),
			Color3.fromRGB(130, 128, 120), Enum.Material.Concrete, true)
	end

	-- Side Windows with authentic white trim & green glass
	local winTrim = Color3.fromRGB(235, 232, 225)
	local winGlass = Color3.fromRGB(160, 190, 200)
	for sx in ipairs({-1, 1}) do
		local xSign = if sx == 1 then -1 else 1
		for _, wz in ipairs({-9.0, 0.0, 9.0}) do
			createPart(model, "WindowFrame", Vector3.new(0.35, 4.4, 3.4), CFrame.new(xSign * (w * 0.5 + 0.05), 1.0 + 4.8, wz), winTrim, Enum.Material.SmoothPlastic, false)
			createPart(model, "WindowGlass", Vector3.new(0.2, 4.0, 3.0), CFrame.new(xSign * (w * 0.5 + 0.1), 1.0 + 4.8, wz), winGlass, Enum.Material.Glass, false)
			createPart(model, "WindowSill", Vector3.new(0.6, 0.3, 3.8), CFrame.new(xSign * (w * 0.5 + 0.2), 1.0 + 2.5, wz), winTrim, Enum.Material.Wood, false)
		end
	end

	-- Red clay brick chimney
	local chimX, chimZ = 2.5, 6.0
	local chimY = 1.0 + h + rise * 0.7 + 3.0
	createPart(model, "Chimney", Vector3.new(2.4, 8.0, 2.4), CFrame.new(chimX, chimY, chimZ), Color3.fromRGB(148, 61, 46), Enum.Material.Brick, true)
	createPart(model, "ChimneyCap", Vector3.new(2.8, 0.4, 2.8), CFrame.new(chimX, chimY + 4.2, chimZ), Color3.fromRGB(180, 178, 172), Enum.Material.Concrete, false)

	return model
end

-- =============================================================================
-- 2. House_Brick (Lithuanian countryside brick house / Alytnamis)
-- Bounding size: Vector3.new(29.4, 23.4, 38.8)
-- =============================================================================
function BuildingModels.buildHouseBrick(): Model
	local model = Instance.new("Model")
	model.Name = "House_Brick"

	local w, l, h = 26.0, 32.0, 10.5
	local root = createPart(model, "PrimaryPart", Vector3.new(w + 0.8, 3.5, l + 0.8), CFrame.new(0, -0.25, 0), Color3.fromRGB(115, 112, 108), Enum.Material.Concrete, true)
	model.PrimaryPart = root
	root.Name = "BasementPlinth"

	-- Main silicate white brick walls
	local wallColor = Color3.fromRGB(209, 209, 204)
	local wallMat = Enum.Material.Brick
	createPart(model, "MainBrickWalls", Vector3.new(w, h, l), CFrame.new(0, 1.5 + h * 0.5, 0), wallColor, wallMat, true)

	-- Red clay brick decorative horizontal belt
	createPart(model, "RedBrickBelt", Vector3.new(w + 0.25, 0.8, l + 0.25), CFrame.new(0, 1.5 + 0.4, 0), Color3.fromRGB(148, 61, 46), Enum.Material.Brick, false)

	-- Corrugated weathered tin roof (pitch 36°)
	local roofColor = Color3.fromRGB(115, 82, 66)
	local roofMat = Enum.Material.Metal
	local pitchDeg = 36.0
	local pitchRad = math.rad(pitchDeg)
	local overhang = 1.6
	local halfW = (w * 0.5) + overhang
	local totalL = l + (overhang * 2.0)
	local rise = halfW * math.tan(pitchRad)
	local slopeLen = math.sqrt(halfW * halfW + rise * rise)

	createPart(model, "RoofSlopeLeft", Vector3.new(slopeLen, 0.35, totalL),
		CFrame.new(-halfW * 0.5, 1.5 + h + rise * 0.5, 0) * CFrame.Angles(0, 0, pitchRad),
		roofColor, roofMat, true)
	createPart(model, "RoofSlopeRight", Vector3.new(slopeLen, 0.35, totalL),
		CFrame.new(halfW * 0.5, 1.5 + h + rise * 0.5, 0) * CFrame.Angles(0, 0, -pitchRad),
		roofColor, roofMat, true)
	createPart(model, "RoofRidge", Vector3.new(0.5, 0.25, totalL + 0.4),
		CFrame.new(0, 1.5 + h + rise + 0.12, 0),
		Color3.fromRGB(90, 65, 50), Enum.Material.Metal, false)

	-- Gable ends (brick)
	for sz in ipairs({-1, 1}) do
		local zSign = if sz == 1 then -1 else 1
		createPart(model, "GableWall", Vector3.new(w * 0.88, rise * 0.88, 0.4),
			CFrame.new(0, 1.5 + h + rise * 0.44, zSign * (l * 0.5 - 0.2)),
			wallColor, wallMat, true)
		createPart(model, "GableWindow", Vector3.new(2.8, 3.4, 0.5),
			CFrame.new(0, 1.5 + h + rise * 0.52, zSign * (l * 0.5 + 0.05)),
			Color3.fromRGB(230, 227, 220), Enum.Material.SmoothPlastic, false)
	end

	-- Concrete Entrance Stoop & Steel Railing (facing -Z)
	local stoopZ = -l * 0.5
	for i = 1, 4 do
		createPart(model, "StoopStep_" .. i, Vector3.new(6.0, 0.38, 1.2),
			CFrame.new(0, 0.2 + (4 - i) * 0.38, stoopZ - 1.2 - i * 1.2),
			Color3.fromRGB(120, 118, 114), Enum.Material.Concrete, true)
	end
	createPart(model, "StoopPlatform", Vector3.new(6.0, 0.4, 2.4), CFrame.new(0, 1.5, stoopZ - 1.2), Color3.fromRGB(120, 118, 114), Enum.Material.Concrete, true)
	createPart(model, "FrontDoor", Vector3.new(3.4, 6.8, 0.3), CFrame.new(0, 1.5 + 3.5, stoopZ), Color3.fromRGB(90, 50, 40), Enum.Material.Wood, false)

	-- Metal handrails
	for _, sx in ipairs({-2.8, 2.8}) do
		createPart(model, "StoopRail", Vector3.new(0.12, 0.12, 5.2),
			CFrame.new(sx, 2.8, stoopZ - 2.8) * CFrame.Angles(math.rad(-18), 0, 0),
			Color3.fromRGB(165, 170, 172), Enum.Material.Metal, false)
	end

	-- Windows
	for _, wx in ipairs({-6.5, 6.5}) do
		createPart(model, "FrontWindow", Vector3.new(4.2, 4.4, 0.3), CFrame.new(wx, 1.5 + 5.2, stoopZ), Color3.fromRGB(235, 235, 230), Enum.Material.SmoothPlastic, false)
		createPart(model, "FrontWindowGlass", Vector3.new(3.8, 4.0, 0.2), CFrame.new(wx, 1.5 + 5.2, stoopZ + 0.05), Color3.fromRGB(160, 190, 200), Enum.Material.Glass, false)
	end

	-- Chimney
	createPart(model, "Chimney", Vector3.new(2.4, 8.5, 2.4), CFrame.new(-3.5, 1.5 + h + rise * 0.65 + 3.0, 2.0), Color3.fromRGB(148, 61, 46), Enum.Material.Brick, true)

	return model
end

-- =============================================================================
-- 3. Apartment_Soviet (Soviet 3-storey rural apartment block)
-- Bounding size: Vector3.new(45.2, 30.2, 66.2)
-- =============================================================================
function BuildingModels.buildApartmentSoviet(): Model
	local model = Instance.new("Model")
	model.Name = "Apartment_Soviet"

	local w, l, h = 42.0, 62.0, 26.0
	local root = createPart(model, "PrimaryPart", Vector3.new(w + 1.2, 3.0, l + 1.2), CFrame.new(0, -0.5, 0), Color3.fromRGB(115, 113, 108), Enum.Material.Concrete, true)
	model.PrimaryPart = root
	root.Name = "FoundationPlinth"

	-- Main 3-storey rendered concrete block walls
	local wallColor = Color3.fromRGB(214, 209, 189)
	local wallMat = Enum.Material.Concrete
	createPart(model, "ApartmentBody", Vector3.new(w, h, l), CFrame.new(0, 1.0 + h * 0.5, 0), wallColor, wallMat, true)

	-- Floor dividing horizontal concrete belts
	local trimColor = Color3.fromRGB(122, 120, 115)
	for floor = 1, 2 do
		createPart(model, "FloorBelt_" .. floor, Vector3.new(w + 0.3, 0.4, l + 0.3), CFrame.new(0, 1.0 + floor * 8.6, 0), trimColor, Enum.Material.Concrete, false)
	end

	-- Rooftop parapet & flat bitumen roof
	local roofY = 1.0 + h
	createPart(model, "FlatRoof", Vector3.new(w - 0.4, 0.5, l - 0.4), CFrame.new(0, roofY, 0), Color3.fromRGB(89, 92, 97), Enum.Material.Slate, true)
	createPart(model, "ParapetFront", Vector3.new(w + 0.4, 1.4, 0.5), CFrame.new(0, roofY + 0.7, -l * 0.5), trimColor, Enum.Material.Concrete, true)
	createPart(model, "ParapetBack", Vector3.new(w + 0.4, 1.4, 0.5), CFrame.new(0, roofY + 0.7, l * 0.5), trimColor, Enum.Material.Concrete, true)
	createPart(model, "ParapetLeft", Vector3.new(0.5, 1.4, l + 0.4), CFrame.new(-w * 0.5, roofY + 0.7, 0), trimColor, Enum.Material.Concrete, true)
	createPart(model, "ParapetRight", Vector3.new(0.5, 1.4, l + 0.4), CFrame.new(w * 0.5, roofY + 0.7, 0), trimColor, Enum.Material.Concrete, true)

	-- Rooftop ventilation shafts & TV antenna
	for _, zOffset in ipairs({-18.0, 0.0, 18.0}) do
		createPart(model, "RoofVent", Vector3.new(3.0, 3.5, 3.0), CFrame.new(0, roofY + 1.8, zOffset), Color3.fromRGB(140, 60, 50), Enum.Material.Brick, true)
	end
	createPart(model, "TvAntennaMast", Vector3.new(0.2, 12.0, 0.2), CFrame.new(4.0, roofY + 6.0, 0), Color3.fromRGB(150, 150, 150), Enum.Material.Metal, false)

	-- 3 Stairwell Entrances along front façade (-Z) with concrete canopies
	local frontZ = -l * 0.5
	for _, zSection in ipairs({-18.0, 0.0, 18.0}) do
		local entranceX = zSection * (w / l) -- position along front
		-- Entry door
		createPart(model, "EntryDoor", Vector3.new(3.6, 6.8, 0.3), CFrame.new(entranceX, 1.0 + 3.4, frontZ - 0.1), Color3.fromRGB(45, 55, 50), Enum.Material.Metal, false)
		-- Concrete canopy
		createPart(model, "Canopy", Vector3.new(5.5, 0.4, 3.8), CFrame.new(entranceX, 1.0 + 7.4, frontZ - 1.8), trimColor, Enum.Material.Concrete, true)
		-- Concrete entry steps
		for step = 1, 2 do
			createPart(model, "EntryStep_" .. step, Vector3.new(6.0, 0.4, 1.2), CFrame.new(entranceX, 0.2 + (2 - step) * 0.4, frontZ - 0.6 - step * 1.2), trimColor, Enum.Material.Concrete, true)
		end
	end

	-- Balconies on rear (+Z)
	local backZ = l * 0.5
	for floor = 1, 2 do
		local balY = 1.0 + floor * 8.6 + 1.5
		for _, balX in ipairs({-12.0, 0.0, 12.0}) do
			createPart(model, "BalconySlab", Vector3.new(7.0, 0.4, 3.5), CFrame.new(balX, balY, backZ + 1.7), trimColor, Enum.Material.Concrete, true)
			createPart(model, "BalconyRailing", Vector3.new(7.0, 2.8, 0.15), CFrame.new(balX, balY + 1.6, backZ + 3.4), Color3.fromRGB(50, 65, 60), Enum.Material.Metal, true)
		end
	end

	return model
end

-- =============================================================================
-- 4. Shop_Village (Village grocery shop 'PARDUOTUVĖ')
-- Bounding size: Vector3.new(33.5, 15.6, 38.8)
-- =============================================================================
function BuildingModels.buildShopVillage(): Model
	local model = Instance.new("Model")
	model.Name = "Shop_Village"

	local w, l, h = 30.0, 34.0, 12.0
	local root = createPart(model, "PrimaryPart", Vector3.new(w + 1.0, 3.0, l + 1.0), CFrame.new(0, -0.5, 0), Color3.fromRGB(115, 113, 108), Enum.Material.Concrete, true)
	model.PrimaryPart = root
	root.Name = "FoundationPlinth"

	-- Main mint rendered walls
	local wallColor = Color3.fromRGB(184, 199, 186)
	createPart(model, "ShopBody", Vector3.new(w, h, l), CFrame.new(0, 1.0 + h * 0.5, 0), wallColor, Enum.Material.Concrete, true)

	-- Flat roof with parapet
	local roofY = 1.0 + h
	createPart(model, "Roof", Vector3.new(w - 0.4, 0.4, l - 0.4), CFrame.new(0, roofY, 0), Color3.fromRGB(105, 107, 110), Enum.Material.Slate, true)
	createPart(model, "Parapet", Vector3.new(w + 0.4, 1.2, 0.4), CFrame.new(0, roofY + 0.6, -l * 0.5), Color3.fromRGB(120, 120, 115), Enum.Material.Concrete, true)

	-- Front Façade (-Z): Retro Maroon Signboard ("SHOP")
	local frontZ = -l * 0.5
	local signBeam = createPart(model, "SignboardBeam", Vector3.new(22.0, 2.6, 0.4), CFrame.new(0, roofY - 1.2, frontZ - 0.2), Color3.fromRGB(115, 31, 36), Enum.Material.SmoothPlastic, false)
	local sGui = Instance.new("SurfaceGui")
	sGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sGui.PixelsPerStud = 40
	sGui.Name = "ShopSignGui"
	sGui.Face = Enum.NormalId.Front
	sGui.LightInfluence = 0
	sGui.Parent = signBeam
	local sLabel = Instance.new("TextLabel")
	sLabel.Size = UDim2.fromScale(1, 1)
	sLabel.BackgroundTransparency = 1
	sLabel.Text = "SHOP"
	sLabel.TextColor3 = Color3.fromRGB(245, 240, 230)
	sLabel.Font = Enum.Font.GothamBold
	sLabel.TextScaled = true
	sLabel.Parent = sGui

	-- Shop Entrance: Double glass doors with concrete stairs
	createPart(model, "ShopDoors", Vector3.new(5.0, 7.5, 0.2), CFrame.new(0, 1.0 + 3.8, frontZ), Color3.fromRGB(170, 200, 210), Enum.Material.Glass, false)
	for step = 1, 3 do
		createPart(model, "EntranceStep_" .. step, Vector3.new(8.0, 0.35, 1.2), CFrame.new(0, 0.18 + (3 - step) * 0.35, frontZ - 0.6 - step * 1.2), Color3.fromRGB(120, 120, 115), Enum.Material.Concrete, true)
	end

	-- Large Commercial Display Windows
	for _, wx in ipairs({-8.5, 8.5}) do
		createPart(model, "DisplayWindowFrame", Vector3.new(7.0, 6.0, 0.3), CFrame.new(wx, 1.0 + 4.5, frontZ), Color3.fromRGB(230, 228, 220), Enum.Material.SmoothPlastic, false)
		createPart(model, "DisplayWindowGlass", Vector3.new(6.6, 5.6, 0.2), CFrame.new(wx, 1.0 + 4.5, frontZ + 0.05), Color3.fromRGB(160, 195, 205), Enum.Material.Glass, false)
	end

	-- Rear Loading Dock (+Z)
	local backZ = l * 0.5
	createPart(model, "LoadingDockPlatform", Vector3.new(12.0, 1.2, 6.0), CFrame.new(0, 0.6, backZ + 3.0), Color3.fromRGB(115, 113, 108), Enum.Material.Concrete, true)
	createPart(model, "LoadingDockDoor", Vector3.new(4.5, 7.0, 0.3), CFrame.new(0, 1.0 + 3.5, backZ), Color3.fromRGB(60, 80, 70), Enum.Material.Metal, false)

	return model
end

-- =============================================================================
-- 5. Workshop_Garage (Rural repair workshop & garage)
-- Bounding size: Vector3.new(30.1, 16.6, 44.0)
-- =============================================================================
function BuildingModels.buildWorkshopGarage(): Model
	local model = Instance.new("Model")
	model.Name = "Workshop_Garage"

	local w, l, h = 26.0, 38.0, 11.5
	local root = createPart(model, "PrimaryPart", Vector3.new(w + 0.8, 3.0, l + 0.8), CFrame.new(0, -0.5, 0), Color3.fromRGB(110, 108, 105), Enum.Material.Concrete, true)
	model.PrimaryPart = root
	root.Name = "SlabFoundation"

	-- Main cinder block walls
	local wallColor = Color3.fromRGB(122, 120, 115)
	createPart(model, "WorkshopWalls", Vector3.new(w, h, l), CFrame.new(0, 1.0 + h * 0.5, 0), wallColor, Enum.Material.Concrete, true)

	-- Low-pitch corrugated tin roof (pitch 18°)
	local roofColor = Color3.fromRGB(115, 82, 66)
	local roofMat = Enum.Material.Metal
	local pitchDeg = 18.0
	local pitchRad = math.rad(pitchDeg)
	local overhang = 1.4
	local halfW = (w * 0.5) + overhang
	local totalL = l + (overhang * 2.0)
	local rise = halfW * math.tan(pitchRad)
	local slopeLen = math.sqrt(halfW * halfW + rise * rise)

	createPart(model, "RoofSlopeLeft", Vector3.new(slopeLen, 0.35, totalL),
		CFrame.new(-halfW * 0.5, 1.0 + h + rise * 0.5, 0) * CFrame.Angles(0, 0, pitchRad),
		roofColor, roofMat, true)
	createPart(model, "RoofSlopeRight", Vector3.new(slopeLen, 0.35, totalL),
		CFrame.new(halfW * 0.5, 1.0 + h + rise * 0.5, 0) * CFrame.Angles(0, 0, -pitchRad),
		roofColor, roofMat, true)

	-- Two Large Industrial Steel Garage Doors (facing -Z)
	local frontZ = -l * 0.5
	local doorColor = Color3.fromRGB(56, 97, 71)
	for _, dx in ipairs({-6.5, 6.5}) do
		createPart(model, "GarageDoorFrame", Vector3.new(9.5, 9.2, 0.4), CFrame.new(dx, 1.0 + 4.6, frontZ), Color3.fromRGB(40, 45, 42), Enum.Material.Metal, true)
		createPart(model, "GarageDoorLeafLeft", Vector3.new(4.4, 8.8, 0.2), CFrame.new(dx - 2.2, 1.0 + 4.6, frontZ - 0.1), doorColor, Enum.Material.Metal, true)
		createPart(model, "GarageDoorLeafRight", Vector3.new(4.4, 8.8, 0.2), CFrame.new(dx + 2.2, 1.0 + 4.6, frontZ - 0.1), doorColor, Enum.Material.Metal, true)
	end

	-- Clerestory industrial windows on side wall
	for _, wz in ipairs({-10.0, 0.0, 10.0}) do
		createPart(model, "SideWindow", Vector3.new(0.3, 2.5, 5.0), CFrame.new(w * 0.5, 1.0 + h - 2.0, wz), Color3.fromRGB(170, 190, 195), Enum.Material.Glass, false)
	end

	return model
end

-- =============================================================================
-- 6. Barn_Agricultural (Wooden agricultural barn / kluonas)
-- Bounding size: Vector3.new(38.2, 28.8, 56.2)
-- =============================================================================
function BuildingModels.buildBarnAgricultural(): Model
	local model = Instance.new("Model")
	model.Name = "Barn_Agricultural"

	local w, l, h = 34.0, 50.0, 12.0
	local root = createPart(model, "PrimaryPart", Vector3.new(w + 1.0, 3.5, l + 1.0), CFrame.new(0, -0.5, 0), Color3.fromRGB(105, 102, 98), Enum.Material.Cobblestone, true)
	model.PrimaryPart = root
	root.Name = "FieldstoneFoundation"

	-- Weathered silver-grey timber plank walls
	local wallColor = Color3.fromRGB(107, 107, 102)
	local wallMat = Enum.Material.WoodPlanks
	createPart(model, "BarnWalls", Vector3.new(w, h, l), CFrame.new(0, 1.0 + h * 0.5, 0), wallColor, wallMat, true)

	-- Steep Traditional Gable Roof (pitch 42°)
	local roofColor = Color3.fromRGB(90, 75, 65)
	local roofMat = Enum.Material.Slate
	local pitchDeg = 42.0
	local pitchRad = math.rad(pitchDeg)
	local overhang = 2.0
	local halfW = (w * 0.5) + overhang
	local totalL = l + (overhang * 2.0)
	local rise = halfW * math.tan(pitchRad)
	local slopeLen = math.sqrt(halfW * halfW + rise * rise)

	createPart(model, "RoofSlopeLeft", Vector3.new(slopeLen, 0.45, totalL),
		CFrame.new(-halfW * 0.5, 1.0 + h + rise * 0.5, 0) * CFrame.Angles(0, 0, pitchRad),
		roofColor, roofMat, true)
	createPart(model, "RoofSlopeRight", Vector3.new(slopeLen, 0.45, totalL),
		CFrame.new(halfW * 0.5, 1.0 + h + rise * 0.5, 0) * CFrame.Angles(0, 0, -pitchRad),
		roofColor, roofMat, true)

	-- Gable ends
	for sz in ipairs({-1, 1}) do
		local zSign = if sz == 1 then -1 else 1
		createPart(model, "BarnGableWall", Vector3.new(w * 0.88, rise * 0.88, 0.4),
			CFrame.new(0, 1.0 + h + rise * 0.44, zSign * (l * 0.5 - 0.2)),
			wallColor, wallMat, true)
	end

	-- Massive Double Wooden Barn Doors (facing -Z)
	local frontZ = -l * 0.5
	createPart(model, "BarnDoorLeft", Vector3.new(6.5, 10.5, 0.35), CFrame.new(-3.3, 1.0 + 5.25, frontZ - 0.1), Color3.fromRGB(75, 60, 48), Enum.Material.Wood, true)
	createPart(model, "BarnDoorRight", Vector3.new(6.5, 10.5, 0.35), CFrame.new(3.3, 1.0 + 5.25, frontZ - 0.1), Color3.fromRGB(75, 60, 48), Enum.Material.Wood, true)
	-- Iron strap hinges
	for _, hy in ipairs({3.0, 9.0}) do
		createPart(model, "HingeLeft", Vector3.new(5.0, 0.3, 0.4), CFrame.new(-3.8, hy, frontZ - 0.15), Color3.fromRGB(30, 30, 30), Enum.Material.Metal, false)
		createPart(model, "HingeRight", Vector3.new(5.0, 0.3, 0.4), CFrame.new(3.8, hy, frontZ - 0.15), Color3.fromRGB(30, 30, 30), Enum.Material.Metal, false)
	end

	return model
end

-- =============================================================================
-- 7. House_Abandoned (Abandoned countryside farmhouse with collapsed roof)
-- Bounding size: Vector3.new(23.9, 16.6, 36.0)
-- =============================================================================
function BuildingModels.buildHouseAbandoned(): Model
	local model = Instance.new("Model")
	model.Name = "House_Abandoned"

	local w, l, h = 20.0, 28.0, 8.0
	local root = createPart(model, "PrimaryPart", Vector3.new(w + 0.8, 3.0, l + 0.8), CFrame.new(0, -0.5, 0), Color3.fromRGB(95, 92, 88), Enum.Material.Cobblestone, true)
	model.PrimaryPart = root
	root.Name = "RuinFoundation"

	-- Rotting grey timber walls with gaps
	local wallColor = Color3.fromRGB(95, 95, 90)
	local wallMat = Enum.Material.WoodPlanks
	createPart(model, "RottedWalls", Vector3.new(w, h, l), CFrame.new(0, 1.0 + h * 0.5, 0), wallColor, wallMat, true)

	-- Partially Collapsed Roof: Intact Left Slope, Collapsed/Broken Right Slope
	local roofColor = Color3.fromRGB(115, 82, 66)
	local pitchDeg = 32.0
	local pitchRad = math.rad(pitchDeg)
	local halfW = (w * 0.5) + 1.2
	local totalL = l + 2.4
	local rise = halfW * math.tan(pitchRad)
	local slopeLen = math.sqrt(halfW * halfW + rise * rise)

	-- Intact left slope
	createPart(model, "RoofSlopeLeft", Vector3.new(slopeLen, 0.35, totalL),
		CFrame.new(-halfW * 0.5, 1.0 + h + rise * 0.5, 0) * CFrame.Angles(0, 0, pitchRad),
		roofColor, Enum.Material.Metal, true)

	-- Collapsed right slope (slumped into interior at a steeper broken angle)
	createPart(model, "CollapsedRafters", Vector3.new(slopeLen * 0.5, 0.35, totalL * 0.6),
		CFrame.new(halfW * 0.3, 1.0 + h + rise * 0.2, 0) * CFrame.Angles(math.rad(8), 0, math.rad(-52)),
		Color3.fromRGB(70, 60, 50), Enum.Material.Wood, true)

	-- Crumbling Chimney (loose missing bricks)
	createPart(model, "CrumblingChimney", Vector3.new(2.2, 5.0, 2.2), CFrame.new(2.0, 1.0 + h + 2.0, 3.0), Color3.fromRGB(135, 55, 40), Enum.Material.Brick, true)

	-- Boarded-up window with criss-cross planks
	local frontZ = -l * 0.5
	createPart(model, "BoardedWindow", Vector3.new(3.6, 4.0, 0.3), CFrame.new(-4.5, 1.0 + 4.0, frontZ), Color3.fromRGB(60, 55, 45), Enum.Material.Wood, false)
	createPart(model, "Plank1", Vector3.new(4.2, 0.4, 0.35), CFrame.new(-4.5, 1.0 + 4.0, frontZ - 0.1) * CFrame.Angles(0, 0, math.rad(25)), Color3.fromRGB(75, 65, 50), Enum.Material.Wood, false)
	createPart(model, "Plank2", Vector3.new(4.2, 0.4, 0.35), CFrame.new(-4.5, 1.0 + 4.0, frontZ - 0.1) * CFrame.Angles(0, 0, math.rad(-25)), Color3.fromRGB(75, 65, 50), Enum.Material.Wood, false)

	return model
end

function BuildingModels.get(id: string): Model?
	if id == "Farmhouse_Timber" then
		return BuildingModels.buildFarmhouseTimber()
	elseif id == "House_Brick" then
		return BuildingModels.buildHouseBrick()
	elseif id == "Apartment_Soviet" then
		return BuildingModels.buildApartmentSoviet()
	elseif id == "Shop_Village" then
		return BuildingModels.buildShopVillage()
	elseif id == "Workshop_Garage" then
		return BuildingModels.buildWorkshopGarage()
	elseif id == "Barn_Agricultural" then
		return BuildingModels.buildBarnAgricultural()
	elseif id == "House_Abandoned" then
		return BuildingModels.buildHouseAbandoned()
	end
	return nil
end

return table.freeze(BuildingModels)
