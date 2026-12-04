--!strict
-- PamiskeSettlements.luau
-- Pamiškė settlement placement pipeline for Soviet Bike Day.
-- Integrated with BuildingManager, BuildingCatalog, and SettlementLayout.
-- Coordinates adhere strictly to Pamiškė District v0.3.

local ServerScriptService = game:GetService("ServerScriptService")
local World = ServerScriptService:WaitForChild("Server"):WaitForChild("World")
local BuildingManager = require(World:WaitForChild("BuildingManager"))
local WorldBootstrap = require(World:WaitForChild("WorldBootstrap"))

local PamiskeSettlements = {
    PREVIEW_ONLY = true,
}

function PamiskeSettlements.preview()
    BuildingManager.previewPlots()
end

function PamiskeSettlements.generate(): CFrame
	return WorldBootstrap.start()
end

function PamiskeSettlements.clear()
    BuildingManager.clearBuildings()
end

function PamiskeSettlements.validate()
    return BuildingManager.validateLayout()
end

return table.freeze(PamiskeSettlements)
