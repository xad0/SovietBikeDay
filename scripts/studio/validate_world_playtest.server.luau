-- Temporary server Script for Studio Play mode, or run from the Server Command Bar.
-- Requires the heightmap import and seven named models in ServerStorage.Assets.Buildings.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local BuildingCatalog = require(ReplicatedStorage.Shared.Environment.BuildingCatalog)

local function check(condition: boolean, message: string)
	if not condition then
		error("[Pamiške Playtest] " .. message, 2)
	end
end

local function terrainAt(position: Vector3): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = true
	return Workspace:Raycast(Vector3.new(position.X, 512, position.Z), Vector3.new(0, -1024, 0), params)
end

local result = terrainAt(Vector3.new(-2150, 0, 850))
check(result ~= nil, "terrain ray missed the surveyed Pamiške village sample")

local roads = Workspace:FindFirstChild("PamiskeRoads")
check(roads ~= nil and #roads:GetChildren() >= 15, "the 15-road network was not generated")
for _, road in ipairs(roads:GetChildren()) do
	local surface = nil
	for _, object in ipairs(road:GetChildren()) do
		if object:IsA("BasePart") and object.Name:find("_Seg_") then
			surface = object
			break
		end
	end
	check(surface ~= nil, road.Name .. " has no road surface segment")
	local ground = terrainAt((surface :: BasePart).Position)
	check(ground ~= nil, road.Name .. " segment is not above imported terrain")
	check(math.abs((surface :: BasePart).Position.Y - (ground :: RaycastResult).Position.Y) <= 4,
		road.Name .. " segment is floating above or buried in terrain")
end

local buildings = Workspace:FindFirstChild("PamiskeSettlementBuildings")
check(buildings ~= nil and #buildings:GetChildren() == 20, "expected 20 imported Blender building placements")

local kinds = {}
for _, building in ipairs(buildings:GetChildren()) do
	local kind = building:GetAttribute("BuildingType")
	check(typeof(kind) == "string", building.Name .. " has no BuildingType")
	kinds[kind] = true
	local _, size = building:GetBoundingBox()
	check(size.Y > 4, building.Name .. " has implausibly small imported geometry")
	local spec = BuildingCatalog.get(kind)
	check(spec ~= nil, building.Name .. " has an unknown catalog building type")
	for _, dimension in ipairs({ { "X", size.X, spec.boundingSize.X }, { "Y", size.Y, spec.boundingSize.Y }, { "Z", size.Z, spec.boundingSize.Z } }) do
		check(math.abs(dimension[2] - dimension[3]) <= math.max(1, dimension[3] * 0.04),
			string.format("%s %s size %.2f differs from catalog %.2f", building.Name, dimension[1], dimension[2], dimension[3]))
	end
	local boundsCFrame, boundsSize = building:GetBoundingBox()
	local foundationY = boundsCFrame.Position.Y - boundsSize.Y * 0.5
	for _, localPoint in ipairs({
		Vector3.new(0, 0, 0),
		Vector3.new(-boundsSize.X * 0.45, 0, -boundsSize.Z * 0.45),
		Vector3.new(-boundsSize.X * 0.45, 0, boundsSize.Z * 0.45),
		Vector3.new(boundsSize.X * 0.45, 0, -boundsSize.Z * 0.45),
		Vector3.new(boundsSize.X * 0.45, 0, boundsSize.Z * 0.45),
	}) do
		local sample = terrainAt(boundsCFrame:PointToWorldSpace(localPoint))
		check(sample ~= nil, building.Name .. " foundation corner is outside imported terrain")
		check(math.abs(foundationY - (sample :: RaycastResult).Position.Y) <= 3,
			building.Name .. " foundation floats above or sinks into terrain")
	end
	local textured = false
	local collidableMesh = false
	for _, part in ipairs(building:GetDescendants()) do
		if part:IsA("MeshPart") then
			local appearance = part:FindFirstChildOfClass("SurfaceAppearance")
			textured = textured or part.TextureID ~= "" or (appearance ~= nil and appearance.ColorMap ~= "")
			check(part.Anchored and part.CanCollide, building.Name .. " has an unanchored or non-collidable mesh")
			check(part.CollisionFidelity == Enum.CollisionFidelity.PreciseConvexDecomposition,
				building.Name .. " is missing precise mesh collisions")
			collidableMesh = true
		end
	end
	check(textured, building.Name .. " has no linked imported texture")
	check(collidableMesh, building.Name .. " contains no MeshPart collision geometry")
end
check((function()
	local count = 0
	for _ in pairs(kinds) do count += 1 end
	return count == 7
end)(), "not all seven distinct Blender assets were placed")

local spawnFolder = Workspace:FindFirstChild("PamiskePlayerSpawn")
local spawnLocation = spawnFolder and spawnFolder:FindFirstChild("VillageSpawn")
check(spawnLocation ~= nil and spawnLocation:IsA("SpawnLocation"), "village SpawnLocation is missing")
local spawnGround = terrainAt(spawnLocation.Position)
check(spawnGround ~= nil, "SpawnLocation is not above terrain")
check(math.abs(spawnLocation.Position.Y - (spawnGround :: RaycastResult).Position.Y - 0.5) < 1,
	"SpawnLocation is not level with the terrain surface")
local legacyWorld = Workspace:FindFirstChild("SovietBikeDayWorld")
check(legacyWorld == nil or legacyWorld:FindFirstChild("Buildings") == nil,
	"obsolete generated buildings are still present")

local assetFolder = ServerStorage:FindFirstChild("Assets")
local imported = assetFolder and assetFolder:FindFirstChild("Buildings")
check(imported ~= nil, "ServerStorage.Assets.Buildings is missing")

local vehicle = Workspace:FindFirstChild("Delta RMR 24")
check(vehicle ~= nil and vehicle:IsA("Model"), "Delta moped is missing")
local vehicleRoot = vehicle and vehicle:FindFirstChild("Chassis")
check(vehicleRoot ~= nil and vehicleRoot:IsA("BasePart"), "Delta moped has no chassis")
local vehicleGround = terrainAt((vehicleRoot :: BasePart).Position)
check(vehicleGround ~= nil, "Delta moped spawn is not above terrain")
local vehicleClearance = (vehicleRoot :: BasePart).Position.Y - (vehicleGround :: RaycastResult).Position.Y
check(vehicleClearance >= 0.5 and vehicleClearance <= 5, "Delta moped is floating above or buried in terrain")
check(((vehicleRoot :: BasePart).Position - spawnLocation.Position).Magnitude <= 20,
	"Delta moped is not accessible from the village spawn")
check((vehicleRoot :: BasePart):FindFirstChild("MountMoped") ~= nil, "Delta moped mount prompt is missing")

local player = Players:GetPlayers()[1]
check(player ~= nil, "Play test needs a connected player")
local function verifyRespawn()
	local previous = player.Character
	local humanoid = previous and previous:FindFirstChildOfClass("Humanoid")
	check(humanoid ~= nil, "player has no humanoid to respawn")
	local replacement: Model? = nil
	local connection = player.CharacterAdded:Connect(function(character)
		if character ~= previous then replacement = character end
	end)
	(humanoid :: Humanoid).Health = 0
	local deadline = os.clock() + 15
	while not replacement and os.clock() < deadline do task.wait(0.1) end
	connection:Disconnect()
	check(replacement ~= nil, "character did not respawn within 15 seconds")
	local root = (replacement :: Model):WaitForChild("HumanoidRootPart", 5)
	check(root ~= nil and root:IsA("BasePart"), "respawned character has no root part")
	local ground = terrainAt((root :: BasePart).Position)
	check(ground ~= nil, "respawned character is not over terrain")
	local clearance = (root :: BasePart).Position.Y - (ground :: RaycastResult).Position.Y
	check(clearance >= 0.5 and clearance <= 10, string.format("respawn clearance is %.2f studs", clearance))
end

verifyRespawn()
verifyRespawn()
print("[Pamiške Playtest] Terrain, 15 roads, 20 textured collidable buildings, village spawn, and two respawns verified.")
