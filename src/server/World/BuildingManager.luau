--!strict
-- Places Studio-imported Blender building models on the verified settlement plots.

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BuildingCatalog = require(Shared:WaitForChild("Environment"):WaitForChild("BuildingCatalog"))
local SettlementLayout = require(Shared:WaitForChild("Environment"):WaitForChild("SettlementLayout"))
local BuildingModels = require(script.Parent.BuildingModels)
local SettlementEnvironment = require(script.Parent.SettlementEnvironment)
local HouseModels = require(script.Parent.HouseModels)

type BuildingSpec = BuildingCatalog.BuildingSpec
type BuildingPlot = SettlementLayout.BuildingPlot

local BuildingManager = {}

local OUTPUT_FOLDER_NAME = "PamiskeSettlementBuildings"
local PREVIEW_FOLDER_NAME = "PamiskeBuildingPreviews"
local ASSET_FOLDER_PATH = "ServerStorage.Assets.Buildings"

local function getOrCreateFolder(name: string): Folder
	local existing = Workspace:FindFirstChild(name)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = Workspace
	return folder
end

local function getImportedBuildings(): Folder?
	local assets = ServerStorage:FindFirstChild("Assets")
	local buildings = assets and assets:FindFirstChild("Buildings")
	if buildings and buildings:IsA("Folder") then
		return buildings
	end
	return nil
end

local function raycastGround(position: Vector3): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = true
	return Workspace:Raycast(
		Vector3.new(position.X, 512, position.Z),
		Vector3.new(0, -1024, 0),
		params
	)
end

local function wrapImportedAsset(asset: Instance): Model?
	if asset:IsA("Model") then
		return asset:Clone()
	end
	if asset:IsA("BasePart") then
		local model = Instance.new("Model")
		local part = asset:Clone() :: BasePart
		part.Parent = model
		model.PrimaryPart = part
		return model
	end
	return nil
end

local function prepareImportedModel(model: Model, spec: BuildingSpec): boolean
	local partCount = 0
	local meshCount = 0
	local texturedMeshCount = 0
	for _, instance in ipairs(model:GetDescendants()) do
		if instance:IsA("BasePart") then
			partCount += 1
			instance.Anchored = true
			instance.CanCollide = spec.canCollide
			instance.CanTouch = false
			instance.CanQuery = true
			instance.CastShadow = spec.castShadow
			if instance:IsA("MeshPart") then
				meshCount += 1
				instance.CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition
				local appearance = instance:FindFirstChildOfClass("SurfaceAppearance")
				if instance.TextureID ~= "" or (appearance and appearance.ColorMap ~= "") then
					texturedMeshCount += 1
				end
			end
		elseif instance:IsA("Script") or instance:IsA("LocalScript") then
			instance:Destroy()
		end
	end
	if partCount == 0 then
		warn(string.format("[BuildingManager] %s import failed: no geometry was found; plot skipped.", spec.id))
		return false
	end
	if meshCount > 0 and texturedMeshCount ~= meshCount then
		warn(string.format(
			"[BuildingManager] %s import has textures on %d of %d MeshParts; assign %s to each mesh and reimport.",
			spec.id,
			texturedMeshCount,
			meshCount,
			spec.diffuseTextureFileName
		))
		return false
	end

	local expectedSize = spec.boundingSize
	local dimension = { expected = expectedSize, actual = model:GetExtentsSize() }
	for _, axis in ipairs({ "X", "Y", "Z" }) do
		local expected = dimension.expected[axis]
		local actual = dimension.actual[axis]
		if math.abs(actual - expected) > math.max(2, expected * 0.2) then
			warn(string.format(
				"[BuildingManager] %s import dimension %s is %.1f studs; catalog expects %.1f. Plot skipped.",
				spec.id,
				axis,
				actual,
				expected
			))
			return false
		end
	end

	return true
end

local function placeOnGround(model: Model, plotCFrame: CFrame, groundY: number)
	model:PivotTo(plotCFrame)
	local boundsCFrame, boundsSize = model:GetBoundingBox()
	local bottomY = boundsCFrame.Position.Y - boundsSize.Y * 0.5
	local lift = groundY - bottomY
	model:PivotTo(CFrame.new(0, lift, 0) * model:GetPivot())
end

-- A concrete plinth from the lowest ground under the building up to its floor, so a building on a
-- slope sits on the hill instead of floating over one side or sinking into the other.
local PLINTH_COLOR = Color3.fromRGB(122, 120, 112)
local function addFoundation(model: Model, floorY: number, lowestY: number)
	local depth = floorY - lowestY
	if depth < 0.5 or depth > 14 then
		return
	end
	local boundsCFrame, boundsSize = model:GetBoundingBox()
	local height = depth + 1.5
	local plinth = Instance.new("Part")
	plinth.Name = "Foundation"
	plinth.Anchored = true
	plinth.CanCollide = true
	plinth.CanTouch = false
	plinth.Material = Enum.Material.Concrete
	plinth.Color = PLINTH_COLOR
	plinth.TopSurface = Enum.SurfaceType.Smooth
	plinth.BottomSurface = Enum.SurfaceType.Smooth
	plinth.Size = Vector3.new(boundsSize.X * 0.96, height, boundsSize.Z * 0.96)
	plinth.CFrame = CFrame.new(boundsCFrame.Position.X, floorY - height / 2, boundsCFrame.Position.Z) * boundsCFrame.Rotation
	plinth.Parent = model
end

function BuildingManager.clearBuildings()
	for _, name in ipairs({ OUTPUT_FOLDER_NAME, PREVIEW_FOLDER_NAME }) do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			folder:Destroy()
		end
	end
	SettlementEnvironment.clear()
	print("[BuildingManager] Cleared imported settlement buildings and environment.")
end

function BuildingManager.clearLegacyBuildings()
	local legacyWorld = Workspace:FindFirstChild("SovietBikeDayWorld")
	if legacyWorld then
		local oldProps = legacyWorld:FindFirstChild("Props")
		local oldSpawn = oldProps and oldProps:FindFirstChild("VillagePlayerSpawn")
		if oldSpawn then
			oldSpawn:Destroy()
		end
	end
	BuildingManager.clearBuildings()
end

function BuildingManager.validateLayout(): { totalPlots: number, plotsByKind: { [string]: number }, plotsByDistrict: { [string]: number } }
	local plots = SettlementLayout.getAllPlots()
	local stats = {
		totalPlots = #plots,
		plotsByKind = {} :: { [string]: number },
		plotsByDistrict = {} :: { [string]: number },
	}
	for _, plot in ipairs(plots) do
		if not BuildingCatalog.get(plot.buildingKind) then
			warn(string.format("[BuildingManager] Unknown kind '%s' at '%s'", plot.buildingKind, plot.plotId))
		end
		stats.plotsByKind[plot.buildingKind] = (stats.plotsByKind[plot.buildingKind] or 0) + 1
		stats.plotsByDistrict[plot.district] = (stats.plotsByDistrict[plot.district] or 0) + 1
	end
	print(string.format("[BuildingManager] Validated %d building plots.", stats.totalPlots))
	return stats
end

function BuildingManager.previewPlots()
	local previewFolder = getOrCreateFolder(PREVIEW_FOLDER_NAME)
	previewFolder:ClearAllChildren()
	for _, plot in ipairs(SettlementLayout.getAllPlots()) do
		local spec = BuildingCatalog.get(plot.buildingKind)
		if spec then
			local marker = Instance.new("Part")
			marker.Name = plot.plotId
			marker.Size = Vector3.new(spec.boundingSize.X, 1, spec.boundingSize.Z)
			marker.CFrame = CFrame.new(plot.position) * CFrame.Angles(0, math.rad(plot.rotationYDeg), 0)
			marker.Anchored = true
			marker.CanCollide = false
			marker.CanTouch = false
			marker.CanQuery = false
			marker.Transparency = 0.5
			marker.Material = Enum.Material.Neon
			marker.Color = Color3.fromRGB(240, 180, 60)
			marker.Parent = previewFolder
		end
	end
	print(string.format("[BuildingManager] Generated %d non-colliding plot markers.", #SettlementLayout.getAllPlots()))
end

function BuildingManager.spawnAllBuildings(options: { raycastTerrain: boolean?, districts: { string }? }?): Folder
	local shouldRaycast = not options or options.raycastTerrain ~= false
	local districts = options and options.districts
	local output = getOrCreateFolder(OUTPUT_FOLDER_NAME)
	output:ClearAllChildren()
	local assets = getImportedBuildings()

	local spawned = 0
	local placedPlots: { { plot: BuildingPlot, cframe: CFrame } } = {}

	for _, plot: BuildingPlot in ipairs(SettlementLayout.getAllPlots()) do
		if districts and not table.find(districts, plot.district) then
			continue
		end
		local spec = BuildingCatalog.get(plot.buildingKind)
		if not spec then
			warn(string.format("[BuildingManager] Unknown building kind '%s' on plot %s", plot.buildingKind, plot.plotId))
			continue
		end

		-- The scripted houses are more detailed than the imported ones, so they win.
		local detailed: Model? = nil
		if spec.id == "Farmhouse_Timber" then
			detailed = HouseModels.timber(spawned + 1)
		elseif spec.id == "House_Brick" then
			detailed = HouseModels.brick(spawned + 1)
		end

		local asset = assets and assets:FindFirstChild(spec.id)
		local model: Model? = nil
		if detailed then
			model = detailed
		elseif asset then
			model = wrapImportedAsset(asset)
		else
			model = BuildingModels.get(spec.id)
		end

		if not model then
			warn(string.format("[BuildingManager] Could not obtain model for '%s' on %s", spec.id, plot.plotId))
			continue
		end

		model.Name = plot.plotId
		model:SetAttribute("BuildingType", spec.id)
		model:SetAttribute("District", plot.district)
		model:SetAttribute("RoadId", plot.roadId)
		model:SetAttribute("SetbackStuds", plot.setbackStuds)

		if not prepareImportedModel(model, spec) then
			model:Destroy()
			continue
		end

		local groundY = plot.position.Y
		local lowestY = groundY
		if shouldRaycast then
			local plotFrame = CFrame.new(plot.position.X, 0, plot.position.Z)
				* CFrame.Angles(0, math.rad(plot.rotationYDeg), 0)
			local halfX = spec.boundingSize.X * 0.45
			local halfZ = spec.boundingSize.Z * 0.45
			local terrainHeights = {}
			for _, offset in ipairs({
				Vector3.zero,
				Vector3.new(-halfX, 0, -halfZ),
				Vector3.new(-halfX, 0, halfZ),
				Vector3.new(halfX, 0, -halfZ),
				Vector3.new(halfX, 0, halfZ),
				Vector3.new(-halfX, 0, 0),
				Vector3.new(halfX, 0, 0),
				Vector3.new(0, 0, -halfZ),
				Vector3.new(0, 0, halfZ),
			}) do
				local samplePosition = plotFrame:PointToWorldSpace(offset)
				local result = raycastGround(samplePosition)
				if result then
					table.insert(terrainHeights, result.Position.Y)
				end
			end

			if #terrainHeights > 0 then
				table.sort(terrainHeights)
				-- The floor sits at the high side so nothing clips into the hill; a plinth fills the low side.
				lowestY = terrainHeights[1]
				groundY = terrainHeights[#terrainHeights]
			end
		end

		local plotCFrame = CFrame.new(plot.position.X, groundY, plot.position.Z)
			* CFrame.Angles(0, math.rad(plot.rotationYDeg), 0)
		placeOnGround(model, plotCFrame, groundY)
		addFoundation(model, groundY, lowestY)
		model.Parent = output
		spawned += 1

		table.insert(placedPlots, { plot = plot, cframe = plotCFrame })
	end

	print(string.format("[BuildingManager] Placed %d authentic Lithuanian buildings in Workspace.%s.", spawned, OUTPUT_FOLDER_NAME))

	-- Construct surrounding streetscape, yards, fences, utility poles, outbuildings and gardens
	SettlementEnvironment.buildAll(placedPlots)

	return output
end

return table.freeze(BuildingManager)
