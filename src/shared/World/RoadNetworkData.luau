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
    worn_asphalt = {
        camberDropStuds = 0.12,
        shoulderWidthStuds = 1.2,
        shoulderDropStuds = 0.3,
        material = Enum.Material.Asphalt,
        shoulderMaterial = Enum.Material.Ground,
        color = Color3.fromRGB(88, 86, 82),
        shoulderColor = Color3.fromRGB(100, 92, 78),
    },
    dirt_track = {
        camberDropStuds = 0.1,
        shoulderWidthStuds = 0.8,
        shoulderDropStuds = 0.15,
        material = Enum.Material.Ground,
        shoulderMaterial = Enum.Material.Mud,
        color = Color3.fromRGB(110, 88, 62),
        shoulderColor = Color3.fromRGB(88, 74, 54),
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
        width = 30.0,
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
        width = 20.0,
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
        class = "worn_asphalt",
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
        class = "dirt_track",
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
        class = "dirt_track",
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
        width = 16.0,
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
        class = "worn_asphalt",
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
        class = "dirt_track",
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

-- ===== Branch streets and tracks =====
-- Side streets, old farm roads and dirt tracks that leave the main roads, with the odd twig off a branch.
-- Generated once with a fixed seed, so the server and every client get exactly the same roads. A failure
-- here only means fewer branches: the main network above is untouched.
local branchOk, branchFailure = pcall(function()
    local SettlementLayout = require(script.Parent.Parent.Environment.SettlementLayout)
    local rnd = Random.new(7117)
    local plotCentres: { Vector3 } = {}
    for _, plot in ipairs(SettlementLayout.getAllPlots()) do
        table.insert(plotCentres, plot.position)
    end

    local samples: { { position: Vector3, road: string, halfWidth: number } } = {}
    local function sampleRoad(id: string)
        local road = ROADS[id]
        for segment = 1, #road.points - 1 do
            local length = (road.points[segment + 1] - road.points[segment]).Magnitude
            local steps = math.max(1, math.ceil(length / 40))
            for step = 0, steps - 1 do
                local position = RoadNetworkData.evaluateSegment(id, segment, step / steps)
                table.insert(samples, { position = position, road = id, halfWidth = road.width / 2 })
            end
        end
        table.insert(samples, { position = road.points[#road.points], road = id, halfWidth = road.width / 2 })
    end
    local ids = {}
    for id in pairs(ROADS) do
        table.insert(ids, id)
    end
    table.sort(ids)
    for _, id in ipairs(ids) do
        sampleRoad(id)
    end

    local GAP = 55
    local function isClear(p: Vector3, parent: string, origin: Vector3, halfWidth: number): boolean
        if math.abs(p.X) > 4850 or math.abs(p.Z) > 4850 then
            return false
        end
        for _, s in ipairs(samples) do
            local dx, dz = p.X - s.position.X, p.Z - s.position.Z
            local need = GAP + s.halfWidth + halfWidth
            if dx * dx + dz * dz < need * need then
                local ox, oz = p.X - origin.X, p.Z - origin.Z
                -- The parent road is allowed right where the branch leaves it
                if not (s.road == parent and ox * ox + oz * oz < 150 * 150) then
                    return false
                end
            end
        end
        for _, centre in ipairs(plotCentres) do
            local dx, dz = p.X - centre.X, p.Z - centre.Z
            if dx * dx + dz * dz < 80 * 80 then
                return false
            end
        end
        return true
    end

    local function turn(v: Vector3, degrees: number): Vector3
        local a = math.rad(degrees)
        return Vector3.new(v.X * math.cos(a) + v.Z * math.sin(a), 0, -v.X * math.sin(a) + v.Z * math.cos(a))
    end

    local counter = 0
    local function branch(parentId: string, fraction: number, twig: boolean): string?
        local parent = ROADS[parentId]
        -- The point `fraction` of the way along the parent's control polyline
        local total = 0
        for index = 1, #parent.points - 1 do
            total += (parent.points[index + 1] - parent.points[index]).Magnitude
        end
        local target, walked = total * fraction, 0
        local startPosition, startTangent
        for index = 1, #parent.points - 1 do
            local length = (parent.points[index + 1] - parent.points[index]).Magnitude
            if walked + length >= target then
                startPosition, startTangent = RoadNetworkData.evaluateSegment(parentId, index, (target - walked) / length)
                break
            end
            walked += length
        end
        if not startPosition then
            return nil
        end
        local flatTangent = Vector3.new(startTangent.X, 0, startTangent.Z).Unit
        local right = flatTangent:Cross(Vector3.yAxis)

        local className, width, label
        if parent.class == "highway" then
            className, width, label = "regional_asphalt", 12, "Highway exit"
        elseif twig then
            className, width, label = "dirt_track", 5.5, "Footpath track"
        elseif parent.class == "gravel" or parent.class == "dirt_track" then
            className, width, label = "dirt_track", 6.5, "Dirt track"
        else
            local roll = rnd:NextNumber()
            if roll < 0.5 then
                className, width, label = "village_asphalt", 8, "Side street"
            elseif roll < 0.72 then
                className, width, label = "worn_asphalt", 7.5, "Old farm road"
            else
                className, width, label = "dirt_track", 6.5, "Dirt track"
            end
        end

        local firstSide = if rnd:NextNumber() < 0.5 then 1 else -1
        for attempt = 1, 8 do
            local side = if attempt % 2 == 1 then firstSide else -firstSide
            local heading = turn(right * side, rnd:NextNumber(-18, 18))
            local points = { startPosition }
            local position = startPosition
            local wanted = if twig then rnd:NextInteger(2, 3) else rnd:NextInteger(3, 5)
            for _ = 1, wanted do
                local length = if twig then rnd:NextNumber(80, 150) else rnd:NextNumber(110, 230)
                heading = turn(heading, rnd:NextNumber(-24, 24))
                local y = math.clamp(position.Y + rnd:NextNumber(-3, 3), startPosition.Y - 14, startPosition.Y + 14)
                local candidate = position + heading * length
                candidate = Vector3.new(candidate.X, y, candidate.Z)
                local clear = isClear(candidate, parentId, startPosition, width / 2)
                    and isClear(position:Lerp(candidate, 0.33), parentId, startPosition, width / 2)
                    and isClear(position:Lerp(candidate, 0.66), parentId, startPosition, width / 2)
                if not clear then
                    break
                end
                table.insert(points, candidate)
                position = candidate
            end
            if #points >= 3 then
                counter += 1
                local id = "B" .. counter
                ROADS[id] = { id = id, name = label, class = className, width = width, points = points }
                sampleRoad(id)
                return id
            end
        end
        return nil
    end

    local plan = {
        { "R1", { 0.07, 0.15, 0.24, 0.33, 0.42, 0.52, 0.61, 0.70, 0.79, 0.88, 0.94 } },
        { "R2", { 0.25, 0.55, 0.85 } },
        { "R11", { 0.3, 0.7 } },
        { "R3", { 0.25, 0.5, 0.8 } },
        { "R5", { 0.2, 0.45, 0.7, 0.9 } },
        { "R12", { 0.5 } },
        { "R16", { 0.14, 0.3, 0.46, 0.62, 0.78, 0.9 } },
        { "R7", { 0.35, 0.65 } },
        { "R9", { 0.5 } },
        { "R15", { 0.5 } },
    }
    for _, entry in ipairs(plan) do
        if ROADS[entry[1]] then
            for _, fraction in ipairs(entry[2]) do
                local id = branch(entry[1], fraction, false)
                -- Now and then a short track leaves the branch itself
                if id and #ROADS[id].points >= 4 and rnd:NextNumber() < 0.55 then
                    branch(id, rnd:NextNumber(0.45, 0.75), true)
                end
            end
        end
    end
    print(string.format("[RoadNetwork] Generated %d branch roads.", counter))
end)
if not branchOk then
    warn("[RoadNetwork] Branch roads skipped: " .. tostring(branchFailure))
end

return table.freeze(RoadNetworkData)
