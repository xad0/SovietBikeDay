--!strict
-- SettlementLayout.luau
-- Verified settlement building plots for Pamiškė District v0.3.
-- Coordinates are placed along the road network in accordance with Pamiske_World_Plan.json.

export type BuildingPlot = {
    plotId: string,
    buildingKind: string,
    district: string,
    roadId: string,
    position: Vector3,
    rotationYDeg: number,
    setbackStuds: number,
}

local PLOTS: { BuildingPlot } = {
    -- =========================================================================
    -- DISTRICT 1: PAMIŠKĖ VILLAGE (Road R2 & R11, Center ~ [-2170, 760])
    -- =========================================================================
    {
        plotId = "Village_Shop_01",
        buildingKind = "Shop_Village",
        district = "Pamiškė village",
        roadId = "R2",
        position = Vector3.new(-2360, 112.0, 836), -- West approach to the R2/R11 village junction
        rotationYDeg = 341.6,
        setbackStuds = 38,
    },
    {
        plotId = "Village_Apartment_01",
        buildingKind = "Apartment_Soviet",
        district = "Pamiškė village",
        roadId = "R2",
        position = Vector3.new(-1640, 119.8, 910), -- Near community yard WP 5
        rotationYDeg = 0,
        setbackStuds = 55,
    },
    {
        plotId = "Village_Farmhouse_01",
        buildingKind = "Farmhouse_Timber",
        district = "Pamiškė village",
        roadId = "R2",
        position = Vector3.new(-2990, 118.8, 506), -- Shifted clear of R2, entrance faces the road
        rotationYDeg = 325,
        setbackStuds = 48,
    },
    {
        plotId = "Village_HouseBrick_01",
        buildingKind = "House_Brick",
        district = "Pamiškė village",
        roadId = "R2",
        position = Vector3.new(-2560, 115.2, 755), -- Near WP 3
        rotationYDeg = 330,
        setbackStuds = 52,
    },
    {
        plotId = "Village_HouseBrick_02",
        buildingKind = "House_Brick",
        district = "Pamiškė village",
        roadId = "R2",
        position = Vector3.new(-1200, 109.5, 730), -- Near WP 6
        rotationYDeg = 25,
        setbackStuds = 48,
    },
    {
        plotId = "Village_Farmhouse_02",
        buildingKind = "Farmhouse_Timber",
        district = "Pamiškė village",
        roadId = "R2",
        position = Vector3.new(-830, 114.3, 440), -- Near WP 7
        rotationYDeg = 35,
        setbackStuds = 50,
    },
    {
        plotId = "Village_Barn_01",
        buildingKind = "Barn_Agricultural",
        district = "Pamiškė village",
        roadId = "R2",
        position = Vector3.new(-3050, 118.5, 586), -- Keeps the farmhouse yard clear of its road setback
        rotationYDeg = 325,
        setbackStuds = 110,
    },
    {
        plotId = "Village_Abandoned_01",
        buildingKind = "House_Abandoned",
        district = "Pamiškė village",
        roadId = "R14",
        position = Vector3.new(-1357, 117.0, -149), -- Shifted clear of R14, entrance faces the road
        rotationYDeg = 312.8,
        setbackStuds = 45,
    },

    -- =========================================================================
    -- DISTRICT 2: GARAGE COOPERATIVE (Road R3, Center ~ [120, -340])
    -- =========================================================================
    {
        plotId = "Garage_Workshop_01",
        buildingKind = "Workshop_Garage",
        district = "Garage cooperative",
        roadId = "R3",
        position = Vector3.new(170, 122.5, -310), -- Near R3 WP 3
        rotationYDeg = 53.6,
        setbackStuds = 42,
    },
    {
        plotId = "Garage_Workshop_02",
        buildingKind = "Workshop_Garage",
        district = "Garage cooperative",
        roadId = "R3",
        position = Vector3.new(450, 115.8, -690), -- Near R3 WP 4
        rotationYDeg = 55.7,
        setbackStuds = 40,
    },

    -- =========================================================================
    -- DISTRICT 3: REPAIR WORKSHOP COMPOUND (Road R6, Center ~ [-4180, -1420])
    -- =========================================================================
    {
        plotId = "West_Workshop_01",
        buildingKind = "Workshop_Garage",
        district = "Repair workshop",
        roadId = "R6",
        position = Vector3.new(-4130, 119.0, -1450), -- Near R6 WP 2
        rotationYDeg = 75,
        setbackStuds = 45,
    },
    {
        plotId = "West_Abandoned_01",
        buildingKind = "House_Abandoned",
        district = "Repair workshop",
        roadId = "R6",
        position = Vector3.new(-4370, 116.8, -2020), -- Near R6 WP 3
        rotationYDeg = 245,
        setbackStuds = 55,
    },

    -- =========================================================================
    -- DISTRICT 4: FARMSTEAD (Road R5, Center ~ [2800, -160])
    -- =========================================================================
    {
        plotId = "Farmstead_House_01",
        buildingKind = "House_Brick",
        district = "Farmstead",
        roadId = "R5",
        position = Vector3.new(2735, 109.5, -132), -- Shifted clear of R5, entrance faces the road
        rotationYDeg = 240,
        setbackStuds = 55,
    },
    {
        plotId = "Farmstead_Barn_01",
        buildingKind = "Barn_Agricultural",
        district = "Farmstead",
        roadId = "R5",
        position = Vector3.new(2845, 109.2, -92), -- Preserve the farmhouse service yard after shifting it
        rotationYDeg = 60,
        setbackStuds = 105,
    },
    {
        plotId = "Farmstead_Timber_01",
        buildingKind = "Farmhouse_Timber",
        district = "Farmstead",
        roadId = "R5",
        position = Vector3.new(2288, 114.1, 406), -- Shifted clear of R5, entrance faces the road
        rotationYDeg = 220,
        setbackStuds = 60,
    },

    -- =========================================================================
    -- DISTRICT 5: SAWMILL & TIMBER YARD (Road R12, Center ~ [1500, 1770])
    -- =========================================================================
    {
        plotId = "Sawmill_Barn_01",
        buildingKind = "Barn_Agricultural",
        district = "Sawmill and timber yard",
        roadId = "R12",
        position = Vector3.new(1540, 127.5, 1720), -- Near R12 WP 3
        rotationYDeg = 195,
        setbackStuds = 48,
    },
    {
        plotId = "Sawmill_Workshop_01",
        buildingKind = "Workshop_Garage",
        district = "Sawmill and timber yard",
        roadId = "R12",
        position = Vector3.new(1080, 130.0, 1560), -- Near R12 WP 2
        rotationYDeg = 160.8,
        setbackStuds = 45,
    },

    -- =========================================================================
    -- DISTRICT 6: NORTHERN HAMLET (Road R7, Center ~ [-1430, 3020])
    -- =========================================================================
    {
        plotId = "North_Farmhouse_01",
        buildingKind = "Farmhouse_Timber",
        district = "Northern hamlet",
        roadId = "R7",
        position = Vector3.new(-1474, 146.2, 2957), -- Shifted clear of R7, entrance faces the road
        rotationYDeg = 200,
        setbackStuds = 52,
    },
    {
        plotId = "North_Barn_01",
        buildingKind = "Barn_Agricultural",
        district = "Northern hamlet",
        roadId = "R7",
        position = Vector3.new(-1400, 146.0, 2920), -- Hamlet barn
        rotationYDeg = 200,
        setbackStuds = 95,
    },
    {
        plotId = "North_Abandoned_01",
        buildingKind = "House_Abandoned",
        district = "Northern hamlet",
        roadId = "R7",
        position = Vector3.new(-650, 144.5, 3220), -- Near R7 WP 7
        rotationYDeg = 190,
        setbackStuds = 55,
    },
}

local SettlementLayout = {}

function SettlementLayout.getAllPlots(): { BuildingPlot }
    return PLOTS
end

function SettlementLayout.getPlotsByDistrict(districtName: string): { BuildingPlot }
    local matches = {}
    for _, plot in ipairs(PLOTS) do
        if plot.district == districtName then
            table.insert(matches, plot)
        end
    end
    return matches
end

return table.freeze(SettlementLayout)
