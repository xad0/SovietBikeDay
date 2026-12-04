-- Run from Studio's Command Bar after importing the seven FBXs into Workspace.
-- This moves only genuine imported meshes; it never creates replacement geometry.

local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local buildingNames = {
	"Farmhouse_Timber",
	"House_Brick",
	"Apartment_Soviet",
	"Shop_Village",
	"Workshop_Garage",
	"Barn_Agricultural",
	"House_Abandoned",
}
local expected = {}
for _, name in ipairs(buildingNames) do
	expected[name] = true
end

local imported = {}
local duplicateNames = {}
for _, object in ipairs(Workspace:GetDescendants()) do
	if expected[object.Name] and (object:IsA("Model") or object:IsA("BasePart")) then
		local parent = object.Parent
		local nestedInImportedModel = false
		while parent and parent ~= Workspace do
			if expected[parent.Name] then
				nestedInImportedModel = true
				break
			end
			parent = parent.Parent
		end
		if not nestedInImportedModel then
			if imported[object.Name] then
				table.insert(duplicateNames, object.Name)
			end
			imported[object.Name] = object
		end
	end
end

local missing = {}
if #duplicateNames > 0 then
	table.insert(missing, "ambiguous duplicate imported names: " .. table.concat(duplicateNames, ", "))
end
for _, name in ipairs(buildingNames) do
	local model = imported[name]
	local meshCount = 0
	local texturedCount = 0
	if model then
		for _, descendant in ipairs(model:GetDescendants()) do
			if descendant:IsA("MeshPart") then
				meshCount += 1
				if descendant.TextureID ~= "" or (descendant:FindFirstChildOfClass("SurfaceAppearance") and descendant:FindFirstChildOfClass("SurfaceAppearance").ColorMap ~= "") then
					texturedCount += 1
				end
			end
		end
		if model:IsA("MeshPart") then
			meshCount += 1
			if model.TextureID ~= "" or (model:FindFirstChildOfClass("SurfaceAppearance") and model:FindFirstChildOfClass("SurfaceAppearance").ColorMap ~= "") then
				texturedCount += 1
			end
		end
	end
	if not model or meshCount == 0 or texturedCount ~= meshCount then
		table.insert(missing, string.format("%s (model=%s, MeshParts=%d, textured MeshParts=%d)", name, tostring(model ~= nil), meshCount, texturedCount))
	end
end

if #missing > 0 then
	error("Building import check failed; nothing moved. Import FBXs with their diffuse textures, then retry:\n - " .. table.concat(missing, "\n - "))
end

local assets = ServerStorage:FindFirstChild("Assets")
if assets and not assets:IsA("Folder") then
	error("ServerStorage.Assets exists but is not a Folder; nothing moved.")
end
local existingBuildings = assets and assets:FindFirstChild("Buildings")
if existingBuildings and not existingBuildings:IsA("Folder") then
	error("ServerStorage.Assets.Buildings exists but is not a Folder; nothing moved.")
end
if existingBuildings then
	for _, name in ipairs(buildingNames) do
		if existingBuildings:FindFirstChild(name) then
			error(string.format("ServerStorage.Assets.Buildings.%s already exists; move or rename the existing import before installing another copy.", name))
		end
	end
end
if not assets then
	assets = Instance.new("Folder")
	assets.Name = "Assets"
	assets.Parent = ServerStorage
end
local buildings = assets:FindFirstChild("Buildings")
if not buildings then
	buildings = Instance.new("Folder")
	buildings.Name = "Buildings"
	buildings.Parent = assets
end

for _, name in ipairs(buildingNames) do
	local model = imported[name]
	model.Name = name
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = true
			descendant.CanTouch = false
			descendant.CanQuery = true
			if descendant:IsA("MeshPart") then
				descendant.CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition
			end
		end
	end
	model.Parent = buildings
end

print(string.format("Installed %d textured Blender building imports at ServerStorage.Assets.Buildings. Run Play to generate the world.", #buildingNames))
