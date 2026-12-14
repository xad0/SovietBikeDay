--!strict
-- Pamiškė District Road Network Dataset (Revision 0.3)
-- Generated directly from Pamiske_Road_Centerlines.csv & Pamiske_World_Plan.json.
-- Coordinate origin: World Center (0, 0, 0).
-- Dimensions: 10240 x 10240 studs.

export type RoadPoint = {
    position: Vector3,
    index: number,
}

export type RoadDefinition = {
    id: string,
    name: string,
    class: string,
    width: number,
    points: { Vector3 },
}

export type RoadClassProfile = {
    camberDropStuds: number,
    shoulderWidthStuds: number,
    shoulderDropStuds: number,
    material: Enum.Material,
    shoulderMaterial: Enum.Material,
    color: Color3,
    shoulderColor: Color3,
}

local ROAD_CLASSES: { [string]: RoadClassProfile } = {
    regional_asphalt = {
        camberDropStuds = 0.25,
        shoulderWidthStuds = 2.5,
        shoulderDropStuds = 0.4,
        material = Enum.Material.Asphalt,
        shoulderMaterial = Enum.Material.Sandstone,
        color = Color3.fromRGB(62, 60, 58),
        shoulderColor = Color3.fromRGB(115, 108, 96),
    },
    village_asphalt = {
        camberDropStuds = 0.18,
        shoulderWidthStuds = 1.8,
        shoulderDropStuds = 0.3,
        material = Enum.Material.Asphalt,
        shoulderMaterial = Enum.Material.Ground,
        color = Color3.fromRGB(75, 73, 70),
        shoulderColor = Color3.fromRGB(105, 98, 85),
    },
    service_asphalt = {
        camberDropStuds = 0.12,
        shoulderWidthStuds = 1.2,
        shoulderDropStuds = 0.25,
        material = Enum.Material.Concrete,
        shoulderMaterial = Enum.Material.Ground,
        color = Color3.fromRGB(90, 87, 82),
        shoulderColor = Color3.fromRGB(100, 94, 82),
    },
    highway = {
        camberDropStuds = 0.2,
        shoulderWidthStuds = 6.0,
        shoulderDropStuds = 0.3,
        material = Enum.Material.Asphalt,
        shoulderMaterial = Enum.Material.Pavement,
        color = Color3.fromRGB(50, 50, 52),
        shoulderColor = Color3.fromRGB(120, 118, 112),
    },
    gravel = {
        camberDropStuds = 0.15,
        shoulderWidthStuds = 1.0,
        shoulderDropStuds = 0.2,
        material = Enum.Material.Sandstone,
        shoulderMaterial = Enum.Material.Ground,
        color = Color3.fromRGB(128, 120, 104),
        shoulderColor = Color3.fromRGB(95, 90, 78),
    },
}

local ROADS: { [string]: RoadDefinition } = {
    ["R1"] = {
        id = "R1",
        name = "Regional paved road",
        class = "regional_asphalt",
        width = 26.0,
        points = {
            Vector3.new(-5120.0, 114.399, -1180.0),
            Vector3.new(-4550.0, 122.966, -1090.0),
            Vector3.new(-3970.0, 132.982, -930.0),
            Vector3.new(-3360.0, 124.834, -760.0),
            Vector3.new(-2780.0, 128.064, -590.0),
            Vector3.new(-2180.0, 118.293, -400.0),
            Vector3.new(-1600.0, 117.826, -180.0),
            Vector3.new(-1000.0, 111.985, 80.0),
            Vector3.new(-420.0, 115.593, 330.0),
            Vector3.new(180.0, 119.477, 580.0),
            Vector3.new(780.0, 125.160, 850.0),
            Vector3.new(1390.0, 115.076, 1160.0),
            Vector3.new(2010.0, 119.900, 1530.0),
            Vector3.new(2630.0, 114.869, 2040.0),
            Vector3.new(3270.0, 118.877, 2600.0),
            Vector3.new(3920.0, 114.585, 3140.0),
            Vector3.new(4550.0, 108.554, 3550.0),
            Vector3.new(5120.0, 115.889, 3790.0),
        },
    },
    ["R2"] = {
        id = "R2",
        name = "Pamiškė village street",
        class = "village_asphalt",
        width = 17.0,
        points = {
            Vector3.new(-3380.0, 117.689, 180.0),
            Vector3.new(-3020.0, 118.836, 440.0),
            Vector3.new(-2600.0, 115.135, 700.0),
            Vector3.new(-2150.0, 107.272, 850.0),
            Vector3.new(-1690.0, 119.686, 850.0),
            Vector3.new(-1250.0, 109.235, 680.0),
            Vector3.new(-880.0, 114.171, 390.0),
            Vector3.new(-560.0, 118.912, 80.0),
            Vector3.new(-260.0, 125.310, -220.0),
        },
    },
    ["R3"] = {
        id = "R3",
        name = "Garage cooperative service road",
        class = "service_asphalt",
        width = 14.0,
        points = {
            Vector3.new(-420.0, 115.593, 330.0),
            Vector3.new(-170.0, 128.220, 0.0),
            Vector3.new(120.0, 122.563, -340.0),
            Vector3.new(400.0, 115.787, -720.0),
            Vector3.new(680.0, 109.139, -1130.0),
            Vector3.new(960.0, 136.399, -1480.0),
            Vector3.new(1250.0, 138.240, -1750.0),
        },
    },
    ["R4"] = {
        id = "R4",
        name = "Lake and sawmill road",
        class = "gravel",
        width = 11.0,
        points = {
            Vector3.new(2630.0, 114.869, 2040.0),
            Vector3.new(2960.0, 125.663, 2370.0),
            Vector3.new(3350.0, 121.191, 2660.0),
            Vector3.new(3710.0, 124.675, 3030.0),
            Vector3.new(4050.0, 95.311, 3420.0),
        },
    },
    ["R5"] = {
        id = "R5",
        name = "Farm lane",
        class = "gravel",
        width = 10.0,
        points = {
            Vector3.new(1390.0, 115.076, 1160.0),
            Vector3.new(1880.0, 123.674, 830.0),
            Vector3.new(2360.0, 114.019, 390.0),
            Vector3.new(2800.0, 109.399, -160.0),
            Vector3.new(3290.0, 118.999, -840.0),
            Vector3.new(3740.0, 130.772, -1540.0),
            Vector3.new(4220.0, 130.420, -2210.0),
            Vector3.new(4720.0, 129.020, -2700.0),
        },
    },
    ["R6"] = {
        id = "R6",
        name = "West workshop lane",
        class = "gravel",
        width = 10.0,
        points = {
            Vector3.new(-3970.0, 132.982, -930.0),
            Vector3.new(-4180.0, 119.027, -1420.0),
            Vector3.new(-4320.0, 116.769, -1970.0),
            Vector3.new(-4410.0, 137.515, -2510.0),
            Vector3.new(-4680.0, 135.298, -3070.0),
        },
    },
    ["R7"] = {
        id = "R7",
        name = "Northern forest lane",
        class = "gravel",
        width = 9.0,
        points = {
            Vector3.new(-3020.0, 118.836, 440.0),
            Vector3.new(-3310.0, 125.886, 1010.0),
            Vector3.new(-3190.0, 121.934, 1640.0),
            Vector3.new(-2820.0, 118.062, 2210.0),
            Vector3.new(-2200.0, 123.693, 2670.0),
            Vector3.new(-1430.0, 146.205, 3020.0),
            Vector3.new(-600.0, 144.443, 3270.0),
            Vector3.new(260.0, 139.160, 3280.0),
        },
    },
    ["R8"] = {
        id = "R8",
        name = "East field access",
        class = "gravel",
        width = 9.0,
        points = {
            Vector3.new(2010.0, 119.900, 1530.0),
            Vector3.new(2580.0, 119.639, 1280.0),
            Vector3.new(3160.0, 126.742, 1120.0),
            Vector3.new(3790.0, 121.174, 1280.0),
            Vector3.new(4390.0, 129.615, 1660.0),
            Vector3.new(5010.0, 137.216, 2050.0),
        },
    },
    ["R9"] = {
        id = "R9",
        name = "Southern forest service road",
        class = "gravel",
        width = 8.0,
        points = {
            Vector3.new(120.0, 122.563, -340.0),
            Vector3.new(280.0, 111.165, -900.0),
            Vector3.new(540.0, 135.476, -1500.0),
            Vector3.new(420.0, 147.573, -2160.0),
            Vector3.new(120.0, 121.959, -2790.0),
            Vector3.new(260.0, 119.450, -3420.0),
        },
    },
    ["R10"] = {
        id = "R10",
        name = "West agricultural connector",
        class = "gravel",
        width = 8.0,
        points = {
            Vector3.new(-5120.0, 114.399, -1180.0),
            Vector3.new(-4930.0, 115.222, -620.0),
            Vector3.new(-4750.0, 122.419, 40.0),
            Vector3.new(-4400.0, 127.032, 620.0),
            Vector3.new(-3930.0, 125.402, 1100.0),
        },
    },
    ["R11"] = {
        id = "R11",
        name = "Northern settlement connector",
        class = "village_asphalt",
        width = 13.0,
        points = {
            Vector3.new(-2150.0, 107.272, 850.0),
            Vector3.new(-1860.0, 117.546, 1370.0),
            Vector3.new(-1450.0, 118.954, 1760.0),
            Vector3.new(-930.0, 132.824, 1970.0),
            Vector3.new(-380.0, 119.141, 1920.0),
            Vector3.new(160.0, 114.775, 1690.0),
            Vector3.new(620.0, 121.314, 1400.0),
        },
    },
    ["R12"] = {
        id = "R12",
        name = "Timber yard access",
        class = "service_asphalt",
        width = 12.0,
        points = {
            Vector3.new(620.0, 121.314, 1400.0),
            Vector3.new(1040.0, 129.979, 1610.0),
            Vector3.new(1500.0, 127.346, 1770.0),
            Vector3.new(1990.0, 129.017, 1780.0),
            Vector3.new(2460.0, 117.895, 1590.0),
        },
    },
    ["R13"] = {
        id = "R13",
        name = "Eastern rural loop",
        class = "gravel",
        width = 9.0,
        points = {
            Vector3.new(3920.0, 114.585, 3140.0),
            Vector3.new(4620.0, 124.392, 2820.0),
            Vector3.new(4930.0, 138.032, 2230.0),
            Vector3.new(4780.0, 124.516, 1650.0),
            Vector3.new(4390.0, 137.126, 1120.0),
            Vector3.new(3790.0, 118.445, 760.0),
            Vector3.new(3160.0, 118.674, 620.0),
        },
    },
    ["R14"] = {
        id = "R14",
        name = "Southern village connector",
        class = "gravel",
        width = 9.0,
        points = {
            Vector3.new(-880.0, 114.171, 390.0),
            Vector3.new(-1290.0, 116.931, -120.0),
            Vector3.new(-1780.0, 115.896, -650.0),
            Vector3.new(-2220.0, 119.220, -1210.0),
            Vector3.new(-2470.0, 131.980, -1860.0),
            Vector3.new(-2610.0, 149.473, -2480.0),
        },
    },
    ["R15"] = {
        id = "R15",
        name = "Farm and southern hamlet link",
        class = "gravel",
        width = 8.0,
        points = {
            Vector3.new(1250.0, 138.240, -1750.0),
            Vector3.new(1850.0, 155.123, -2250.0),
            Vector3.new(2520.0, 140.236, -2670.0),
            Vector3.new(3220.0, 119.456, -3000.0),
            Vector3.new(3910.0, 122.696, -3210.0),
            Vector3.new(4600.0, 120.012, -3380.0),
        },
    },
    -- A dual carriageway along the southern edge of the map: two lanes each way and a median, ending at the
    -- eastern end of the regional road. Heights are a level guess: roads follow the terrain at build time.
    ["R16"] = {
        id = "R16",
        name = "Southern highway",
        class = "highway",
        width = 44.0,
        points = {
            Vector3.new(-5100.0, 120.0, 4350.0),
            Vector3.new(-3900.0, 120.0, 4480.0),
            Vector3.new(-2600.0, 120.0, 4380.0),
            Vector3.new(-1200.0, 120.0, 4220.0),
            Vector3.new(200.0, 120.0, 4330.0),
            Vector3.new(1600.0, 120.0, 4500.0),
            Vector3.new(3000.0, 120.0, 4420.0),
            Vector3.new(4200.0, 120.0, 4250.0),
            Vector3.new(5000.0, 120.0, 3960.0),
            Vector3.new(5100.0, 115.9, 3830.0),
        },
    },
    -- Slip road from the northern forest lane down to the highway
    ["R17"] = {
        id = "R17",
        name = "Highway slip road",
        class = "service_asphalt",
        width = 14.0,
        points = {
            Vector3.new(260.0, 139.160, 3280.0),
            Vector3.new(330.0, 132.0, 3660.0),
            Vector3.new(300.0, 126.0, 4020.0),
            Vector3.new(200.0, 120.0, 4330.0),
        },
    },
}

local RoadNetworkData = {}

function RoadNetworkData.getRoad(id: string): RoadDefinition?
    return ROADS[id]
end

function RoadNetworkData.getAllRoads(): { [string]: RoadDefinition }
    return ROADS
end

function RoadNetworkData.getClassProfile(className: string): RoadClassProfile
    return ROAD_CLASSES[className] or ROAD_CLASSES.gravel
end

-- Catmull-Rom spline interpolation
local function catmullRom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
    local t2 = t * t
    local t3 = t2 * t
    return 0.5 * (
        (2 * p1) +
        (-p0 + p2) * t +
        (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 +
        (-p0 + 3 * p1 - 3 * p2 + p3) * t3
    )
end

local function catmullRomTangent(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
    local t2 = t * t
    local v = 0.5 * (
        (-p0 + p2) +
        2 * (2 * p0 - 5 * p1 + 4 * p2 - p3) * t +
        3 * (-p0 + 3 * p1 - 3 * p2 + p3) * t2
    )
    if v.Magnitude > 0.0001 then
        return v.Unit
    end
    return (p2 - p1).Unit
end

function RoadNetworkData.evaluateSegment(roadId: string, segmentIndex: number, t: number): (Vector3, Vector3)
    local road = ROADS[roadId]
    if not road then
        error("Unknown road: " .. tostring(roadId))
    end
    local pts = road.points
    local n = #pts
    if segmentIndex < 1 or segmentIndex >= n then
        error("Invalid segment index: " .. tostring(segmentIndex))
    end
    local p1 = pts[segmentIndex]
    local p2 = pts[segmentIndex + 1]
    local p0 = (segmentIndex > 1) and pts[segmentIndex - 1] or (p1 + (p1 - p2))
    local p3 = (segmentIndex + 2 <= n) and pts[segmentIndex + 2] or (p2 + (p2 - p1))
    return catmullRom(p0, p1, p2, p3, t), catmullRomTangent(p0, p1, p2, p3, t)
end

function RoadNetworkData.findIntersections(): { { roadA: string, indexA: number, roadB: string, indexB: number, position: Vector3 } }
    local junctions = {}
    local roadList = {}
    for _, r in pairs(ROADS) do
        table.insert(roadList, r)
    end
    for i = 1, #roadList do
        local rA = roadList[i]
        for j = i + 1, #roadList do
            local rB = roadList[j]
            for idxA, ptA in ipairs(rA.points) do
                for idxB, ptB in ipairs(rB.points) do
                    local dist = (Vector3.new(ptA.X, 0, ptA.Z) - Vector3.new(ptB.X, 0, ptB.Z)).Magnitude
                    if dist < 0.1 then
                        table.insert(junctions, {
                            roadA = rA.id,
                            indexA = idxA,
                            roadB = rB.id,
                            indexB = idxB,
                            position = ptA,
                        })
                    end
                end
            end
        end
    end
    return junctions
end

return table.freeze(RoadNetworkData)
