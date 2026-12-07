--!strict
-- Sole runtime owner for the imported Pamiške terrain, roads, buildings, foliage, and spawn.

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

local BuildingManager = require(script.Parent.BuildingManager)
local PlayerSpawnManager = require(script.Parent.PlayerSpawnManager)
local RoadGenerator = require(script.Parent.RoadGenerator)
local VegetationManager = require(script.Parent.VegetationManager)

local WorldBootstrap = {}

local WORLD_INITIALIZED_ATTRIBUTE = "PamiskeWorldInitialized"
local WORLD_MODE_ATTRIBUTE = "PamiskeWorldMode"
local terrainProbePositions = {
	Vector3.new(-2150, 0, 850), -- Pamiškė village junction
	Vector3.new(-4130, 0, -1450), -- West workshop
	Vector3.new(-1430, 0, 3020), -- Northern hamlet
	Vector3.new(2735, 0, -132), -- Farmstead
	Vector3.new(1540, 0, 1720), -- Timber yard
}

local started = false
local vehicleSpawnCFrame = CFrame.identity

local function hasImportedTerrain(): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = true
	for _, position in ipairs(terrainProbePositions) do
		local hit = Workspace:Raycast(
			Vector3.new(position.X, 512, position.Z),
			Vector3.new(0, -1024, 0),
			params
		)
		if not hit then
			warn(string.format("[WorldBootstrap] Terrain import probe missed at (%.0f, %.0f).", position.X, position.Z))
			return false
		end
	end
	return true
end

local function configureCountrysideLighting()
	Lighting.ClockTime = 14.2
	Lighting.Brightness = 1.7
	Lighting.GlobalShadows = true
	Lighting.Ambient = Color3.fromRGB(109, 112, 108)
	Lighting.OutdoorAmbient = Color3.fromRGB(137, 141, 132)
	Lighting.FogColor = Color3.fromRGB(164, 171, 166)
	Lighting.FogStart = 180
	Lighting.FogEnd = 2600
	Lighting.EnvironmentDiffuseScale = 0.65
	Lighting.EnvironmentSpecularScale = 0.3
	Workspace.GlobalWind = Vector3.new(2.5, 0, -1)
	Workspace.Terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(105, 118, 78))
	Workspace.Terrain:SetMaterialColor(Enum.Material.Asphalt, Color3.fromRGB(66, 65, 63))
	Workspace.Terrain:SetMaterialColor(Enum.Material.Pavement, Color3.fromRGB(98, 96, 90))
	-- Short grass, so verges never swallow wheels or hide the road edge.
	pcall(function()
		(Workspace.Terrain :: any).GrassLength = 0.2
	end)

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		local created = Instance.new("Atmosphere")
		created.Name = "PamiskeAtmosphere"
		created.Parent = Lighting
		atmosphere = created
	end
	if atmosphere:IsA("Atmosphere") then
		atmosphere.Density = 0.2
		atmosphere.Offset = 0.04
		atmosphere.Color = Color3.fromRGB(185, 194, 185)
		atmosphere.Decay = Color3.fromRGB(110, 121, 118)
		atmosphere.Glare = 0
		atmosphere.Haze = 0.9
	end

	local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds") :: Clouds?
	if not clouds then
		clouds = Instance.new("Clouds")
		clouds.Name = "PamiskeClouds"
		clouds.Parent = Workspace.Terrain
	end
	clouds.Cover = 0.82
	clouds.Density = 0.65
	clouds.Color = Color3.fromRGB(181, 185, 184)
end

function WorldBootstrap.start(): CFrame
	if started or Workspace:GetAttribute(WORLD_INITIALIZED_ATTRIBUTE) == true then
		warn("[WorldBootstrap] Startup was requested more than once; keeping the existing world.")
		vehicleSpawnCFrame = PlayerSpawnManager.start()
		return vehicleSpawnCFrame
	end
	configureCountrysideLighting()

	BuildingManager.clearLegacyBuildings()
	RoadGenerator.clear()
	VegetationManager.clear()
	local generationMode = if hasImportedTerrain() then "Imported" else "Fallback"
	Workspace:SetAttribute(WORLD_MODE_ATTRIBUTE, generationMode)
	if generationMode == "Fallback" then
		-- Keep the installed Studio terrain intact. When the full regional heightmap
		-- is unavailable, place roads and buildings at their surveyed elevations.
		-- This fallback creates no replacement terrain.
		RoadGenerator.generateGeometry({
			useTerrainRaycast = false,
			segmentLengthStuds = 32,
			generateShoulders = true,
			createCollision = true,
			castShadows = false,
		})
		BuildingManager.spawnAllBuildings({ raycastTerrain = false })
	else
		RoadGenerator.carveIntoTerrain()
		BuildingManager.spawnAllBuildings({ raycastTerrain = true })
	end
	VegetationManager.start()
	-- Scenery is decoration: a failure here must not stop the spawn or the moped.
	-- Built in the background so players do not wait for it to spawn.
	task.spawn(function()
		local ok, failure = pcall(function()
			require(script.Parent.CountrysideScenery).build()
		end)
		if not ok then
			warn("[WorldBootstrap] Countryside scenery failed: " .. tostring(failure))
		end
		-- Whatever ended up on a road gets moved off it.
		local swept, sweepFailure = pcall(function()
			require(script.Parent.RoadSweep).run()
		end)
		if not swept then
			warn("[WorldBootstrap] Road sweep failed: " .. tostring(sweepFailure))
		end
	end)

	vehicleSpawnCFrame = PlayerSpawnManager.start()
	started = true
	Workspace:SetAttribute(WORLD_INITIALIZED_ATTRIBUTE, true)
	return vehicleSpawnCFrame
end

return table.freeze(WorldBootstrap)
