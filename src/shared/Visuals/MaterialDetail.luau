--!nonstrict
-- Sharper material textures. Roblox's built-in materials repeat their texture over a fixed number of studs, which
-- looks blurry on big surfaces like walls, roads and the ground. A MaterialVariant with a smaller StudsPerTile
-- repeats the same texture more often, so the detail looks finer and crisper. The server creates the variants (they
-- replicate); each client switches them on, and can switch them off again from the settings menu.

local MaterialService = game:GetService("MaterialService")
local RunService = game:GetService("RunService")

local MaterialDetail = {}

-- Studs per texture tile for each material
local TILES = {
	[Enum.Material.Brick] = 3.2,
	[Enum.Material.Concrete] = 4.5,
	[Enum.Material.WoodPlanks] = 3,
	[Enum.Material.Wood] = 3,
	[Enum.Material.Cobblestone] = 3.2,
	[Enum.Material.Asphalt] = 5,
	[Enum.Material.Pavement] = 5,
	[Enum.Material.Slate] = 3.6,
	[Enum.Material.CorrodedMetal] = 3.6,
	[Enum.Material.Metal] = 3.6,
	[Enum.Material.Ground] = 4.5,
	[Enum.Material.Mud] = 4.5,
	[Enum.Material.Grass] = 5.5,
	[Enum.Material.Sand] = 5.5,
	[Enum.Material.Rock] = 6,
	[Enum.Material.Sandstone] = 5,
}

local PREFIX = "SBD_"

-- Server: make the variants once
function MaterialDetail.createVariants()
	if not RunService:IsServer() then
		return
	end
	for material, tile in pairs(TILES) do
		local name = PREFIX .. material.Name
		if not MaterialService:FindFirstChild(name) then
			local ok, failure = pcall(function()
				local variant = Instance.new("MaterialVariant")
				variant.Name = name
				variant.BaseMaterial = material
				variant.StudsPerTile = tile
				variant.Parent = MaterialService
			end)
			if not ok then
				warn("[MaterialDetail] Could not create " .. name .. ": " .. tostring(failure))
			end
		end
	end
end

-- Client: switch the sharper textures on or off for this player
function MaterialDetail.apply(enabled: boolean)
	local applied = 0
	for material in pairs(TILES) do
		local ok = pcall(function()
			MaterialService:SetBaseMaterialOverride(material, if enabled then PREFIX .. material.Name else "")
		end)
		if ok then
			applied += 1
		end
	end
	return applied
end

return MaterialDetail
