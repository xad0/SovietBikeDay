--!strict
-- Loads player characters at the surveyed Pamiškė village entrance.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RoadNetworkData = require(Shared:WaitForChild("World"):WaitForChild("RoadNetworkData"))
local RoadClearance = require(Shared:WaitForChild("World"):WaitForChild("RoadClearance"))
local SpawnHouse = require(script.Parent.SpawnHouse)

local PlayerSpawnManager = {}

local SPAWN_FOLDER_NAME = "PamiskePlayerSpawn"
local ROAD_ID = "R2"
local ROAD_POINT_INDEX = 4
local SPAWN_OFFSET_STUDS = 38
local DEPTH_HALF = 8 -- half the spawn house's depth
local spawnLocation: SpawnLocation? = nil
local spawnCFrame = CFrame.identity
local vehicleSpawnCFrame = CFrame.identity
local isStarted = false
local loadingPlayers: { [Player]: boolean } = {}

-- The spawn sits at a junction (R2 meets R11), so one side of the street has another road running
-- off it. Try both sides and keep the one where the pad, the house yard and the shop are furthest
-- from any road.
local chosenSide: number? = nil
local function roadsideDirection(): Vector3
	local road = RoadNetworkData.getRoad(ROAD_ID)
	assert(road and road.points[ROAD_POINT_INDEX + 1], "Village spawn road data is missing")
	local point = road.points[ROAD_POINT_INDEX]
	local nextPoint = road.points[ROAD_POINT_INDEX + 1]
	local tangent = Vector3.new(nextPoint.X - point.X, 0, nextPoint.Z - point.Z).Unit
	local base = Vector3.new(-tangent.Z, 0, tangent.X)
	if not chosenSide then
		local origin = Vector3.new(point.X, 0, point.Z)
		local bestSide, bestScore = 1, -math.huge
		for _, side in ipairs({ 1, -1 }) do
			local across = base * side
			local position = origin + across * SPAWN_OFFSET_STUDS
			local centre = position + across * (10 + 8 + DEPTH_HALF)
			local samples = { position, position + across * 10 }
			-- Yard (36 either side, 31 in front of the house, 15 behind it).
			for _, dx in ipairs({ -36, 0, 36 }) do
				for _, dz in ipairs({ -33, 0, 17 }) do
					table.insert(samples, centre + tangent * dx + across * dz)
				end
			end
			-- Parts shop, west of the yard.
			local shop = position - tangent * 54 + across * 14
			for _, dx in ipairs({ -9, 0, 9 }) do
				for _, dz in ipairs({ -6, 0, 6 }) do
					table.insert(samples, shop + tangent * dx + across * dz)
				end
			end
			local score = math.huge
			for _, sample in ipairs(samples) do
				score = math.min(score, (RoadClearance.nearest(sample.X, sample.Z, 120)))
			end
			if score > bestScore then
				bestSide, bestScore = side, score
			end
		end
		chosenSide = bestSide
		print(string.format("[PlayerSpawnManager] Spawn yard on side %d, %.1f studs clear of the nearest road.", bestSide, bestScore))
	end
	return base * (chosenSide :: number)
end

-- Obtains the target spawn position along Road R2 point 4
local function getVillageSpawn(): (Vector3, Vector3)
	local road = RoadNetworkData.getRoad(ROAD_ID)
	assert(road and road.points[ROAD_POINT_INDEX + 1], "Village spawn road data is missing")
	local point = road.points[ROAD_POINT_INDEX]
	local nextPoint = road.points[ROAD_POINT_INDEX + 1]
	local tangent = Vector3.new(nextPoint.X - point.X, 0, nextPoint.Z - point.Z).Unit
	local position = Vector3.new(point.X, 0, point.Z) + roadsideDirection() * SPAWN_OFFSET_STUDS
	return position, tangent
end

-- Raycasts vertically from sky to abyss to find exact terrain elevation
local function findGroundY(position: Vector3): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = true

	-- Cast downwards from Y = 1000 down through Y = -1000
	local result = Workspace:Raycast(
		Vector3.new(position.X, 1000, position.Z),
		Vector3.new(0, -2000, 0),
		params
	)
	if result then
		return result.Position.Y
	end

	-- Secondary probe in small perimeter if exact coordinate missed
	for _, offset in ipairs({
		Vector2.new(2, 0),
		Vector2.new(-2, 0),
		Vector2.new(0, 2),
		Vector2.new(0, -2),
	}) do
		local altResult = Workspace:Raycast(
			Vector3.new(position.X + offset.X, 1000, position.Z + offset.Y),
			Vector3.new(0, -2000, 0),
			params
		)
		if altResult then
			return altResult.Position.Y
		end
	end

	return nil
end

local function prepareSpawn(): (Vector3, number)
	local position, tangent = getVillageSpawn()
	local groundY = findGroundY(position)

	if not groundY then
		error(string.format(
			"[PlayerSpawnManager] Fatal: Terrain surface not detected at village spawn (%.1f, %.1f). Refusing unsafe elevation fallback.",
			position.X, position.Z
		))
	end

	local folder = Workspace:FindFirstChild(SPAWN_FOLDER_NAME)
	if folder then
		folder:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = SPAWN_FOLDER_NAME
	folder.Parent = Workspace

	-- Firm ground-level spawn plate with collision enabled
	local point = Instance.new("SpawnLocation")
	point.Name = "VillageSpawn"
	point.Size = Vector3.new(12, 1, 12)
	-- Position center so bottom touches groundY and top is groundY + 1, supporting player above terrain
	point.Position = Vector3.new(position.X, groundY + 0.5, position.Z)
	point.Transparency = 1
	point.Anchored = true
	point.CanCollide = true -- Solid floor prevents clipping into terrain
	point.CanTouch = false
	point.Neutral = true
	point.Duration = 0
	point.Parent = folder
	spawnLocation = point

	-- Position character safely above the pad (HumanoidRootPart at ground + 4.5 studs)
	local spawnPos = Vector3.new(position.X, groundY + 4.5, position.Z)
	spawnCFrame = CFrame.lookAt(spawnPos, spawnPos + tangent)

	return position, groundY
end

local function loadAtVillage(player: Player)
	if player.Parent ~= Players or loadingPlayers[player] then
		return
	end
	local target = spawnLocation
	if not target then
		return
	end
	loadingPlayers[player] = true
	player.RespawnLocation = target

	local ok, failure = pcall(function()
		player:LoadCharacter()
	end)

	if not ok then
		loadingPlayers[player] = nil
		warn(string.format("[PlayerSpawnManager] Could not load %s: %s", player.Name, tostring(failure)))
		if player.Parent == Players then
			task.delay(1, loadAtVillage, player)
		end
		return
	end

	local character = player.Character
	if character then
		local root = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
		if root then
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end
		character:PivotTo(spawnCFrame)

		local humanoid = character:WaitForChild("Humanoid", 5) :: Humanoid?
		local respawnTriggered = false
		local function onCharacterEnd()
			if respawnTriggered then return end
			respawnTriggered = true
			task.delay(Players.RespawnTime, function()
				if player.Parent == Players then
					loadAtVillage(player)
				end
			end)
		end

		if humanoid then
			humanoid.Died:Once(onCharacterEnd)
		end
		character.Destroying:Once(onCharacterEnd)
	end

	loadingPlayers[player] = nil
end

-- The side of the street (a unit vector across it) that the spawn pad, house yard and shop are on.
-- Other world builders use this to keep their own props out of the yard.
function PlayerSpawnManager.roadsideDirection(): Vector3
	return roadsideDirection()
end

-- Circles ({ x, z, radius }) covering the spawn pad, the house with its yard and the parts shop,
-- so scenery and buildings can be kept off them.
function PlayerSpawnManager.reservedAreas(): { { x: number, z: number, radius: number } }
	local road = RoadNetworkData.getRoad(ROAD_ID)
	assert(road and road.points[ROAD_POINT_INDEX + 1], "Village spawn road data is missing")
	local point = road.points[ROAD_POINT_INDEX]
	local nextPoint = road.points[ROAD_POINT_INDEX + 1]
	local tangent = Vector3.new(nextPoint.X - point.X, 0, nextPoint.Z - point.Z).Unit
	local roadside = roadsideDirection()
	local origin = Vector3.new(point.X, 0, point.Z)
	local pad = origin + roadside * SPAWN_OFFSET_STUDS
	local yard = pad + roadside * (10 + 8 + DEPTH_HALF)
	local shop = pad - tangent * 54 + roadside * 14
	local market = pad + tangent * 80 + roadside * 14
	local sellSpot = pad + tangent * 130 + roadside * 14
	return {
		{ x = pad.X, z = pad.Z, radius = 16 },
		{ x = yard.X, z = yard.Z, radius = 52 },
		{ x = shop.X, z = shop.Z, radius = 20 },
		{ x = market.X, z = market.Z, radius = 26 },
		{ x = sellSpot.X, z = sellSpot.Z, radius = 16 },
	}
end

function PlayerSpawnManager.start(): CFrame
	if isStarted then
		return vehicleSpawnCFrame
	end

	local position, groundY = prepareSpawn()

	local road = RoadNetworkData.getRoad(ROAD_ID)
	assert(road, "Village spawn road data is missing")
	local point = road.points[ROAD_POINT_INDEX]
	local nextPoint = road.points[ROAD_POINT_INDEX + 1]
	local tangent = Vector3.new(nextPoint.X - point.X, 0, nextPoint.Z - point.Z).Unit
	local roadside = roadsideDirection()
	local parkedPosition = position + roadside * 10
	local vehicleGroundY = findGroundY(parkedPosition)
	if not vehicleGroundY then
		error(string.format(
			"[PlayerSpawnManager] Terrain surface not detected at vehicle spawn (%.1f, %.1f). Refusing unsafe elevation fallback.",
			parkedPosition.X, parkedPosition.Z
		))
	end
	local vehiclePosition = Vector3.new(parkedPosition.X, vehicleGroundY + 1.5, parkedPosition.Z)
	vehicleSpawnCFrame = CFrame.lookAt(vehiclePosition, vehiclePosition - tangent)

	-- The house stands behind the parked vehicle, door towards the road. A failure here must never
	-- stop players from spawning.
	local houseCentre = position + roadside * (10 + 8 + DEPTH_HALF)
	local houseFolder = Workspace:FindFirstChild(SPAWN_FOLDER_NAME)
	if houseFolder then
		local built, problem = pcall(SpawnHouse.build, houseFolder, houseCentre, -roadside)
		if not built then
			warn("[PlayerSpawnManager] Spawn house failed: " .. tostring(problem))
		end
		-- The parts shop stands west of the yard, along the road.
		local shopCentre = position - tangent * 54 + roadside * 14
		local shopBuilt, shopProblem = pcall(SpawnHouse.buildShop, houseFolder, shopCentre, -roadside)
		if not shopBuilt then
			warn("[PlayerSpawnManager] Parts shop failed: " .. tostring(shopProblem))
		end
		-- The bike market and the separate sell spot stand east of the yard, along the road.
		local marketCentre = position + tangent * 80 + roadside * 14
		local marketBuilt, marketProblem = pcall(SpawnHouse.buildMarket, houseFolder, marketCentre, -roadside)
		if not marketBuilt then
			warn("[PlayerSpawnManager] Bike market failed: " .. tostring(marketProblem))
		end
		local sellCentre = position + tangent * 130 + roadside * 14
		local sellBuilt, sellProblem = pcall(SpawnHouse.buildSellSpot, houseFolder, sellCentre, -roadside)
		if not sellBuilt then
			warn("[PlayerSpawnManager] Sell spot failed: " .. tostring(sellProblem))
		end
	end

	-- Only disable Roblox's automatic loading after both surveyed spawn locations are valid.
	isStarted = true
	Players.CharacterAutoLoads = false
	Players.PlayerAdded:Connect(function(player)
		task.spawn(loadAtVillage, player)
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(loadAtVillage, player)
	end

	print(string.format("[PlayerSpawnManager] Village spawn prepared at (%.1f, %.1f, %.1f).", position.X, groundY, position.Z))

	return vehicleSpawnCFrame
end

return table.freeze(PlayerSpawnManager)
