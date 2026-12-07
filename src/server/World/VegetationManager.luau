--!strict
-- Places imported vegetation meshes in sampled countryside clear of roads.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local RoadNetworkData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("World"):WaitForChild("RoadNetworkData"))
local SettlementLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Environment"):WaitForChild("SettlementLayout"))

local VegetationManager = {}

local FOLDER_NAME = "PamiskeVegetation"
local TREE_ASSETS = { "Pine_Tall", "Pine_Young", "Birch_Mature", "Alder_Willow", "Broadleaf_Mixed" }
local TREE_COUNT = 180
local ROAD_CLEARANCE = 42
local PLOT_CLEARANCE = 95 -- no trees growing through houses, barns and their yards
local MIN_TREE_SPACING = 18
local RAY_ORIGIN_Y = 512
local RAY_LENGTH = 1024

local function getImportedVegetation(): Folder?
	local assets = ServerStorage:FindFirstChild("Assets")
	local vegetation = assets and assets:FindFirstChild("Vegetation")
	if vegetation and vegetation:IsA("Folder") then
		return vegetation
	end
	return nil
end

local function wrapAsset(asset: Instance): Model?
	if asset:IsA("Model") then
		return asset:Clone()
	elseif asset:IsA("BasePart") then
		local model = Instance.new("Model")
		local part = asset:Clone() :: BasePart
		part.Parent = model
		model.PrimaryPart = part
		return model
	end
	return nil
end

local function distanceToSegment(point: Vector3, startPoint: Vector3, endPoint: Vector3): number
	local delta = Vector3.new(endPoint.X - startPoint.X, 0, endPoint.Z - startPoint.Z)
	local offset = Vector3.new(point.X - startPoint.X, 0, point.Z - startPoint.Z)
	local lengthSquared = delta:Dot(delta)
	if lengthSquared < 0.001 then
		return offset.Magnitude
	end
	local t = math.clamp(offset:Dot(delta) / lengthSquared, 0, 1)
	return (offset - delta * t).Magnitude
end

local function isClearOfRoads(position: Vector3, roads: { [string]: RoadNetworkData.RoadDefinition }): boolean
	for _, road in pairs(roads) do
		local clearance = ROAD_CLEARANCE + road.width * 0.5
		for index = 1, #road.points - 1 do
			if distanceToSegment(position, road.points[index], road.points[index + 1]) < clearance then
				return false
			end
		end
	end
	return true
end

local function findGround(position: Vector3): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = true
	return Workspace:Raycast(Vector3.new(position.X, RAY_ORIGIN_Y, position.Z), Vector3.new(0, -RAY_LENGTH, 0), params)
end

local function prepareModel(model: Model): boolean
	local partCount = 0
	for _, item in ipairs(model:GetDescendants()) do
		if item:IsA("BasePart") then
			partCount += 1
			item.Anchored = true
			item.CanTouch = false
			item.CanQuery = true
		elseif item:IsA("Script") or item:IsA("LocalScript") then
			item:Destroy()
		end
	end
	return partCount > 0
end

local function placeOnGround(model: Model, groundPosition: Vector3, yaw: number)
	local pivot = model:GetPivot()
	local rotation = pivot - pivot.Position
	model:PivotTo(CFrame.new(groundPosition) * CFrame.Angles(0, yaw, 0) * rotation)
	local boundsCFrame, boundsSize = model:GetBoundingBox()
	local bottomY = boundsCFrame.Position.Y - boundsSize.Y * 0.5
	model:PivotTo(CFrame.new(0, groundPosition.Y - bottomY, 0) * model:GetPivot())
end

function VegetationManager.clear()
	local generated = Workspace:FindFirstChild(FOLDER_NAME)
	if generated then
		generated:Destroy()
	end
end

function VegetationManager.start(): Folder?
	VegetationManager.clear()
	local assets = getImportedVegetation()
	if not assets then
		warn("[VegetationManager] ServerStorage.Assets.Vegetation is missing; imported vegetation placement was skipped.")
		return nil
	end

	local availableAssets = {}
	for _, name in ipairs(TREE_ASSETS) do
		local asset = assets:FindFirstChild(name)
		if asset and (asset:IsA("Model") or asset:IsA("BasePart")) then
			table.insert(availableAssets, asset)
		else
			warn(string.format("[VegetationManager] Imported vegetation asset %s is missing or has no supported root; skipping it.", name))
		end
	end
	if #availableAssets == 0 then
		warn("[VegetationManager] No imported vegetation models are available; placement was skipped.")
		return nil
	end

	local output = Instance.new("Folder")
	output.Name = FOLDER_NAME
	output.Parent = Workspace
	local roads = RoadNetworkData.getAllRoads()
	local random = Random.new(1994)
	local placedPositions: { Vector3 } = {}
	local placed = 0
	local attempts = 0
	local maxAttempts = TREE_COUNT * 30

	while placed < TREE_COUNT and attempts < maxAttempts do
		attempts += 1
		-- Forest patches span the imported regional map while leaving the village center relatively open.
		local patch = random:NextInteger(1, 5)
		local x, z
		if patch == 1 then
			x, z = random:NextNumber(-4700, -3300), random:NextNumber(-3000, 3800)
		elseif patch == 2 then
			x, z = random:NextNumber(-3000, -900), random:NextNumber(2200, 4500)
		elseif patch == 3 then
			x, z = random:NextNumber(1000, 3300), random:NextNumber(-4500, -1800)
		elseif patch == 4 then
			x, z = random:NextNumber(3000, 4700), random:NextNumber(-1200, 3500)
		else
			x, z = random:NextNumber(-900, 1800), random:NextNumber(3000, 4700)
		end
		local candidate = Vector3.new(x, 0, z)
		local clear = isClearOfRoads(candidate, roads)
		if clear then
			for _, plot in ipairs(SettlementLayout.getAllPlots()) do
				local dx, dz = candidate.X - plot.position.X, candidate.Z - plot.position.Z
				if dx * dx + dz * dz < PLOT_CLEARANCE * PLOT_CLEARANCE then
					clear = false
					break
				end
			end
		end
		if clear then
			for _, prior in ipairs(placedPositions) do
				if (candidate - prior).Magnitude < MIN_TREE_SPACING then
					clear = false
					break
				end
			end
		end

		if clear then
			local ground = findGround(candidate)
			if ground then
				local source = availableAssets[random:NextInteger(1, #availableAssets)]
				local model = wrapAsset(source)
				if model and prepareModel(model) then
					model.Name = string.format("%s_%03d", source.Name, placed + 1)
					placeOnGround(model, ground.Position, random:NextNumber(0, math.pi * 2))
					model.Parent = output
					table.insert(placedPositions, candidate)
					placed += 1
				else
					if model then model:Destroy() end
					warn(string.format("[VegetationManager] %s has no placeable geometry.", source.Name))
				end
			end
		end

		if attempts % 100 == 0 then
			task.wait()
		end
	end

	print(string.format("[VegetationManager] Placed %d imported trees after %d terrain and clearance probes.", placed, attempts))
	return output
end

return table.freeze(VegetationManager)
