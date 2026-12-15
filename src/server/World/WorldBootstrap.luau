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

-- Flat grey, damp and cold: an overcast morning somewhere in the Eastern Bloc.
local function configureCountrysideLighting()
	Lighting.ClockTime = 10.5
	Lighting.Brightness = 1.15
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.7
	Lighting.Ambient = Color3.fromRGB(88, 92, 94)
	Lighting.OutdoorAmbient = Color3.fromRGB(116, 120, 122)
	Lighting.ColorShift_Top = Color3.fromRGB(178, 186, 190)
	Lighting.FogColor = Color3.fromRGB(146, 152, 154)
	Lighting.FogStart = 90
	Lighting.FogEnd = 1500
	Lighting.EnvironmentDiffuseScale = 0.5
	Lighting.EnvironmentSpecularScale = 0.15
	Workspace.GlobalWind = Vector3.new(3.5, 0, -1.5)
	-- Dull, damp ground: grass the colour of old felt, wet dark asphalt, grey concrete.
	local terrain = Workspace.Terrain
	terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(86, 94, 68))
	terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(88, 80, 70))
	terrain:SetMaterialColor(Enum.Material.Mud, Color3.fromRGB(66, 58, 50))
	terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(128, 120, 104))
	terrain:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(104, 104, 102))
	terrain:SetMaterialColor(Enum.Material.Asphalt, Color3.fromRGB(54, 54, 54))
	terrain:SetMaterialColor(Enum.Material.Pavement, Color3.fromRGB(92, 92, 90))
	-- Short grass, so verges never swallow wheels or hide the road edge.
	pcall(function()
		(terrain :: any).GrassLength = 0.2
	end)

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		local created = Instance.new("Atmosphere")
		created.Name = "PamiskeAtmosphere"
		created.Parent = Lighting
		atmosphere = created
	end
	if atmosphere:IsA("Atmosphere") then
		atmosphere.Density = 0.36
		atmosphere.Offset = 0.08
		atmosphere.Color = Color3.fromRGB(164, 171, 173)
		atmosphere.Decay = Color3.fromRGB(96, 102, 106)
		atmosphere.Glare = 0
		atmosphere.Haze = 2.4
	end

	local clouds = terrain:FindFirstChildOfClass("Clouds") :: Clouds?
	if not clouds then
		clouds = Instance.new("Clouds")
		clouds.Name = "PamiskeClouds"
		clouds.Parent = terrain
	end
	clouds.Cover = 0.97
	clouds.Density = 0.85
	clouds.Color = Color3.fromRGB(150, 155, 157)

	-- Cold, washed-out grade with a little grain of contrast.
	local grade = (Lighting:FindFirstChild("Nineties") or Instance.new("ColorCorrectionEffect")) :: ColorCorrectionEffect
	grade.Name = "Nineties"
	grade.Saturation = -0.4
	grade.Contrast = 0.14
	grade.Brightness = -0.02
	grade.TintColor = Color3.fromRGB(226, 233, 238)
	grade.Parent = Lighting

	-- A little bloom and sun shafts for a softer, higher quality picture
	local ok = pcall(function()
		local bloom = (Lighting:FindFirstChild("PamiskeBloom") or Instance.new("BloomEffect")) :: BloomEffect
		bloom.Name = "PamiskeBloom"
		bloom.Intensity = 0.22
		bloom.Size = 22
		bloom.Threshold = 1.7
		bloom.Parent = Lighting
		local rays = (Lighting:FindFirstChild("PamiskeSunRays") or Instance.new("SunRaysEffect")) :: SunRaysEffect
		rays.Name = "PamiskeSunRays"
		rays.Intensity = 0.04
		rays.Spread = 0.6
		rays.Parent = Lighting
		pcall(function()
			(terrain :: any).Decoration = true
		end)
	end)
	if not ok then
		warn("[WorldBootstrap] Post-processing effects skipped")
	end
end

function WorldBootstrap.start(): CFrame
	if started or Workspace:GetAttribute(WORLD_INITIALIZED_ATTRIBUTE) == true then
		warn("[WorldBootstrap] Startup was requested more than once; keeping the existing world.")
		vehicleSpawnCFrame = PlayerSpawnManager.start()
		return vehicleSpawnCFrame
	end
	configureCountrysideLighting()
	pcall(function()
		require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Visuals"):WaitForChild("MaterialDetail")).createVariants()
	end)
	-- Weather and the day cycle are extras: a failure there must not stop the world from being built.
	local cycleOk, cycleFailure = pcall(function()
		require(script.Parent.DayCycle).start()
	end)
	local trafficOk, trafficFailure = pcall(function()
		require(script.Parent.Traffic).start()
	end)
	if not trafficOk then
		warn("[WorldBootstrap] Traffic failed: " .. tostring(trafficFailure))
	end
	local policeOk, policeFailure = pcall(function()
		require(script.Parent.Militsiya).start()
	end)
	if not policeOk then
		warn("[WorldBootstrap] Militsiya failed: " .. tostring(policeFailure))
	end
	if not cycleOk then
		warn("[WorldBootstrap] Day cycle failed: " .. tostring(cycleFailure))
	end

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
		-- The highway's barriers, rails, lamps and gantry signs (the road itself is carved with the others)
		local highwayOk, highwayFailure = pcall(function()
			require(script.Parent.Highway).build()
		end)
		if not highwayOk then
			warn("[WorldBootstrap] Highway furniture failed: " .. tostring(highwayFailure))
		end
		-- Whatever ended up on a road gets moved off it.
		local swept, sweepFailure = pcall(function()
			require(script.Parent.RoadSweep).run()
		end)
		if not swept then
			warn("[WorldBootstrap] Road sweep failed: " .. tostring(sweepFailure))
		end
		-- The loading screen waits for this
		Workspace:SetAttribute("WorldReady", true)
	end)

	vehicleSpawnCFrame = PlayerSpawnManager.start()
	started = true
	Workspace:SetAttribute(WORLD_INITIALIZED_ATTRIBUTE, true)
	return vehicleSpawnCFrame
end

return table.freeze(WorldBootstrap)
