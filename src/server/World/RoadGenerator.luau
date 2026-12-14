--!strict
-- RoadGenerator.luau
-- Procedural road generator and preview system for Pamiškė District v0.3.
-- Generates terrain-conforming road ribbons, intersections, and non-destructive preview guides.
-- Adheres strictly to Pamiškė v0.3 specifications.

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RoadNetworkData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("World"):WaitForChild("RoadNetworkData"))

local RoadGenerator = {}

local FOLDER_NAME = "PamiskeRoads"
local PREVIEW_FOLDER_NAME = "PamiskeRoadPreview"

export type GenerationOptions = {
    useTerrainRaycast: boolean?,
    segmentLengthStuds: number?,
    generateShoulders: boolean?,
    createCollision: boolean?,
    castShadows: boolean?,
    verticalOffsetStuds: number?,
    roadIds: { string }?,
}

local DEFAULT_OPTIONS: GenerationOptions = {
    useTerrainRaycast = true,
    segmentLengthStuds = 20,
    generateShoulders = true,
    createCollision = true,
    castShadows = false,
    verticalOffsetStuds = 0.05, -- slight lift above terrain to avoid z-fighting
}

local function getOrCreateFolder(name: string): Folder
    local existing = Workspace:FindFirstChild(name)
    if existing and existing:IsA("Folder") then
        return existing
    end
    local folder = Instance.new("Folder")
    folder.Name = name
    folder.Parent = Workspace
    return folder
end

-- Safely clears previous generated roads
function RoadGenerator.clear()
    local folder = Workspace:FindFirstChild(FOLDER_NAME)
    if folder then
        folder:Destroy()
    end
    local previewFolder = Workspace:FindFirstChild(PREVIEW_FOLDER_NAME)
    if previewFolder then
        previewFolder:Destroy()
    end
end

-- Validates network integrity, slopes, and intersection alignments
function RoadGenerator.validateNetwork(): { [string]: any }
    local roads = RoadNetworkData.getAllRoads()
    local intersections = RoadNetworkData.findIntersections()
    local results = {
        totalRoads = 0,
        totalWaypoints = 0,
        totalNetworkLengthStuds = 0,
        intersectionsFound = #intersections,
        maxSlopePercent = 0,
        maxSlopeSegment = "",
        roadsSummary = {} :: { [string]: { name: string, class: string, waypoints: number, length: number, maxSlope: number } },
    }

    for rid, r in pairs(roads) do
        results.totalRoads += 1
        results.totalWaypoints += #r.points
        local rLen = 0
        local rMaxSlope = 0
        for i = 1, #r.points - 1 do
            local p1 = r.points[i]
            local p2 = r.points[i + 1]
            local dx = p2.X - p1.X
            local dz = p2.Z - p1.Z
            local dy = p2.Y - p1.Y
            local horiz = math.sqrt(dx * dx + dz * dz)
            local dist3D = math.sqrt(dx * dx + dz * dz + dy * dy)
            rLen += dist3D
            if horiz > 0 then
                local slope = (math.abs(dy) / horiz) * 100
                if slope > rMaxSlope then
                    rMaxSlope = slope
                end
                if slope > results.maxSlopePercent then
                    results.maxSlopePercent = slope
                    results.maxSlopeSegment = string.format("%s pts %d-%d (%.2f%%)", rid, i, i + 1, slope)
                end
            end
        end
        results.totalNetworkLengthStuds += rLen
        results.roadsSummary[rid] = {
            name = r.name,
            class = r.class,
            waypoints = #r.points,
            length = math.round(rLen),
            maxSlope = math.round(rMaxSlope * 100) / 100,
        }
    end

    print(string.format("[Pamiškė RoadNetwork] Validated %d roads, %d waypoints, %.1f studs (~%.2f km) total length.",
        results.totalRoads, results.totalWaypoints, results.totalNetworkLengthStuds, (results.totalNetworkLengthStuds * 0.28) / 1000))
    print(string.format("[Pamiškė RoadNetwork] Found %d shared intersections. Max gradient: %.2f%% (%s)",
        results.intersectionsFound, results.maxSlopePercent, results.maxSlopeSegment))

    return results
end

-- Creates non-destructive waypoint previews and road guide lines
function RoadGenerator.preview()
    local previewFolder = getOrCreateFolder(PREVIEW_FOLDER_NAME)
    previewFolder:ClearAllChildren()

    local roads = RoadNetworkData.getAllRoads()
    local roadCount = 0
    for rid, r in pairs(roads) do
        roadCount += 1
        local roadFolder = Instance.new("Folder")
        roadFolder.Name = rid .. "_" .. r.class
        roadFolder.Parent = previewFolder

        for idx, pt in ipairs(r.points) do
            local marker = Instance.new("Part")
            marker.Name = string.format("WP_%d", idx)
            marker.Size = Vector3.new(3, 1, 3)
            marker.CFrame = CFrame.new(pt)
            marker.Anchored = true
            marker.CanCollide = false
            marker.CanTouch = false
            marker.CanQuery = false
            marker.CastShadow = false
            marker.Material = Enum.Material.Neon
            marker.Color = (idx == 1 or idx == #r.points) and Color3.fromRGB(255, 60, 60) or Color3.fromRGB(60, 180, 255)
            marker.Parent = roadFolder

            local bill = Instance.new("BillboardGui")
            bill.Size = UDim2.fromOffset(120, 36)
            bill.StudsOffset = Vector3.new(0, 3, 0)
            bill.AlwaysOnTop = true
            bill.MaxDistance = 600
            bill.Parent = marker

            local label = Instance.new("TextLabel")
            label.Size = UDim2.fromScale(1, 1)
            label.BackgroundTransparency = 0.5
            label.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
            label.TextColor3 = Color3.fromRGB(255, 255, 255)
            label.TextScaled = true
            label.Text = string.format("%s [%d]\nY=%.1f", rid, idx, pt.Y)
            label.Parent = bill

            if idx < #r.points then
                local nextPt = r.points[idx + 1]
                local beamPart = Instance.new("Part")
                beamPart.Name = string.format("Guide_%d_%d", idx, idx + 1)
                local mid = (pt + nextPt) * 0.5
                local diff = nextPt - pt
                beamPart.Size = Vector3.new(r.width * 0.5, 0.2, diff.Magnitude)
                beamPart.CFrame = CFrame.lookAt(mid, nextPt)
                beamPart.Anchored = true
                beamPart.CanCollide = false
                beamPart.CanTouch = false
                beamPart.CanQuery = false
                beamPart.Transparency = 0.6
                beamPart.Color = Color3.fromRGB(220, 200, 150)
                beamPart.Material = Enum.Material.SmoothPlastic
                beamPart.Parent = roadFolder
            end
        end
    end

    print(string.format("[Pamiškė] Road preview generated with %d roads in Workspace.%s", roadCount, PREVIEW_FOLDER_NAME))
end

local BED_STEP = 8
local BED_DEPTH = 8
local CLEARANCE = 14

local terrainMaterials: { [string]: { surface: Enum.Material, shoulder: Enum.Material } } = {
    regional_asphalt = { surface = Enum.Material.Asphalt, shoulder = Enum.Material.Ground },
    village_asphalt = { surface = Enum.Material.Asphalt, shoulder = Enum.Material.Ground },
    service_asphalt = { surface = Enum.Material.Pavement, shoulder = Enum.Material.Ground },
    highway = { surface = Enum.Material.Asphalt, shoulder = Enum.Material.Pavement },
    gravel = { surface = Enum.Material.Ground, shoulder = Enum.Material.Mud },
    worn_asphalt = { surface = Enum.Material.Asphalt, shoulder = Enum.Material.Ground },
    dirt_track = { surface = Enum.Material.Ground, shoulder = Enum.Material.Mud },
}

-- Cuts every road into the terrain itself, so nothing can bury it and there is no
-- ledge to climb. A thin non-colliding ribbon on top gives it a crisp surface.
function RoadGenerator.carveIntoTerrain(): Folder
    local terrain = Workspace.Terrain
    local folder = getOrCreateFolder(FOLDER_NAME)
    folder:ClearAllChildren()

    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Include
    rayParams.FilterDescendantsInstances = { terrain }
    rayParams.IgnoreWater = true

    -- Sample every road before digging any, so one road never reads another's cut.
    local profiles: { [string]: { Vector3 } } = {}
    for id, road in pairs(RoadNetworkData.getAllRoads()) do
        local samples: { Vector3 } = {}
        for segment = 1, #road.points - 1 do
            local length = (road.points[segment + 1] - road.points[segment]).Magnitude
            local steps = math.max(1, math.ceil(length / BED_STEP))
            for step = (if segment == 1 then 0 else 1), steps do
                local position = RoadNetworkData.evaluateSegment(id, segment, step / steps)
                local hit = Workspace:Raycast(Vector3.new(position.X, 512, position.Z), Vector3.new(0, -1024, 0), rayParams)
                table.insert(samples, Vector3.new(position.X, if hit then hit.Position.Y else position.Y, position.Z))
            end
        end
        local smooth: { Vector3 } = {}
        for index, sample in ipairs(samples) do
            local reach = math.min(4, index - 1, #samples - index)
            local total = 0
            for other = index - reach, index + reach do
                total += samples[other].Y
            end
            smooth[index] = Vector3.new(sample.X, total / (reach * 2 + 1), sample.Z)
        end
        profiles[id] = smooth
    end

    local function slab(a: Vector3, b: Vector3): (CFrame, number)
        local delta = b - a
        local look = delta.Unit
        local right = look:Cross(Vector3.yAxis).Unit
        return CFrame.fromMatrix((a + b) / 2, right, right:Cross(look).Unit, -look), delta.Magnitude
    end

    -- Clear everything first, then lay the beds, so a later cut never digs up a finished road.
    for id, road in pairs(RoadNetworkData.getAllRoads()) do
        local samples = profiles[id]
        for index = 1, #samples - 1 do
            local frame, length = slab(samples[index], samples[index + 1])
            terrain:FillBlock(frame * CFrame.new(0, CLEARANCE / 2, 0), Vector3.new(road.width + 8, CLEARANCE, length + 2), Enum.Material.Air)
        end
        task.wait()
    end

    for id, road in pairs(RoadNetworkData.getAllRoads()) do
        local samples = profiles[id]
        local profile = RoadNetworkData.getClassProfile(road.class)
        local materials = terrainMaterials[road.class] or terrainMaterials.gravel
        local roadFolder = Instance.new("Folder")
        roadFolder.Name = id .. "_" .. road.class
        roadFolder.Parent = folder
        local function ribbon(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material)
            local part = Instance.new("Part")
            part.Name = name
            part.Size = size
            part.CFrame = cf
            part.Color = color
            part.Material = material
            part.Anchored = true
            part.CanCollide = false
            part.CanTouch = false
            part.CanQuery = false
            part.CastShadow = false
            part.Parent = roadFolder
        end
        for index = 1, #samples - 1 do
            local frame, length = slab(samples[index], samples[index + 1])
            local bed = frame * CFrame.new(0, -BED_DEPTH / 2, 0)
            terrain:FillBlock(bed, Vector3.new(road.width + 8, BED_DEPTH, length + 2), materials.shoulder)
            terrain:FillBlock(bed, Vector3.new(road.width, BED_DEPTH, length + 2), materials.surface)
            -- Tiny height steps between roads stop the ribbons flickering at junctions.
            local lift = 0.2 + (string.byte(id, -1) % 5) * 0.012
            ribbon("Surface", Vector3.new(road.width, 0.2, length + 0.6), frame * CFrame.new(0, lift, 0), profile.color, profile.material)
            if road.class == "highway" then
                -- Dual carriageway: a solid yellow line each side of the median, dashed white lane lines, solid white edges
                ribbon("MedianStrip", Vector3.new(4, 0.05, length + 0.6), frame * CFrame.new(0, lift + 0.11, 0), Color3.fromRGB(96, 100, 92), Enum.Material.Concrete)
                for _, side in ipairs({ -1, 1 }) do
                    ribbon("MedianLine", Vector3.new(0.35, 0.05, length + 0.6), frame * CFrame.new(side * 2.6, lift + 0.12, 0), Color3.fromRGB(226, 190, 60), Enum.Material.SmoothPlastic)
                    ribbon("EdgeLine", Vector3.new(0.4, 0.05, length + 0.6), frame * CFrame.new(side * (road.width / 2 - 0.7), lift + 0.12, 0), Color3.fromRGB(230, 228, 218), Enum.Material.SmoothPlastic)
                    if index % 2 == 0 then
                        ribbon("LaneLine", Vector3.new(0.4, 0.05, length * 0.55), frame * CFrame.new(side * road.width * 0.27, lift + 0.12, 0), Color3.fromRGB(230, 228, 218), Enum.Material.SmoothPlastic)
                    end
                end
            elseif road.class == "dirt_track" then
                -- Two worn wheel ruts, with the odd puddle-dark patch
                if index % 3 ~= 0 then
                    for _, side in ipairs({ -1, 1 }) do
                        ribbon("Rut", Vector3.new(0.9, 0.04, length * 0.9), frame * CFrame.new(side * road.width * 0.2, lift + 0.1, 0), Color3.fromRGB(84, 66, 46), Enum.Material.Mud)
                    end
                end
                if (index * 7 + string.byte(id, -1)) % 11 == 0 then
                    ribbon("Puddle", Vector3.new(road.width * 0.5, 0.04, 3.5), frame * CFrame.new(0, lift + 0.11, 0), Color3.fromRGB(70, 64, 52), Enum.Material.Mud)
                end
            elseif road.class == "worn_asphalt" then
                -- Faded, broken markings, patched repairs and potholes
                if index % 4 == 0 then
                    ribbon("CentreLine", Vector3.new(0.4, 0.05, length * 0.4), frame * CFrame.new(0, lift + 0.11, 0), Color3.fromRGB(170, 166, 148), Enum.Material.SmoothPlastic)
                end
                local roll = (index * 13 + string.byte(id, -1) * 7) % 10
                if roll < 3 then
                    local side = if roll == 0 then -1 else 1
                    ribbon("Pothole", Vector3.new(2.6 + roll, 0.05, 2.2 + roll * 0.6), frame * CFrame.new(side * road.width * 0.22, lift + 0.12, 0), Color3.fromRGB(38, 37, 36), Enum.Material.Slate)
                elseif roll == 3 then
                    ribbon("Patch", Vector3.new(road.width * 0.6, 0.05, 6), frame * CFrame.new(0, lift + 0.11, 0), Color3.fromRGB(48, 47, 46), Enum.Material.Asphalt)
                end
            elseif road.class ~= "gravel" then
                if index % 2 == 0 then
                    ribbon("CentreLine", Vector3.new(0.45, 0.05, length * 0.7), frame * CFrame.new(0, lift + 0.11, 0), Color3.fromRGB(222, 216, 194), Enum.Material.SmoothPlastic)
                end
                for _, side in ipairs({ -1, 1 }) do
                    ribbon("EdgeLine", Vector3.new(0.3, 0.05, length + 0.6), frame * CFrame.new(side * (road.width / 2 - 0.6), lift + 0.11, 0), Color3.fromRGB(196, 192, 176), Enum.Material.SmoothPlastic)
                end
            end
        end
        task.wait()
    end

    print("[Pamiškė] Roads carved into the terrain.")
    return folder
end

-- Builds actual terrain-conforming road ribbons
function RoadGenerator.generateGeometry(customOptions: GenerationOptions?): Folder
    local options: GenerationOptions = {}
    for k, v in pairs(DEFAULT_OPTIONS) do
        (options :: any)[k] = v
    end
    if customOptions then
        for k, v in pairs(customOptions) do
            (options :: any)[k] = v
        end
    end

    local folder = getOrCreateFolder(FOLDER_NAME)
    folder:ClearAllChildren()

    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Include
    rayParams.FilterDescendantsInstances = { Workspace.Terrain }
    rayParams.IgnoreWater = true

    local roads = RoadNetworkData.getAllRoads()
    local selectedRoadIds = options.roadIds

    for rid, r in pairs(roads) do
        if selectedRoadIds and not table.find(selectedRoadIds, rid) then
            continue
        end
        local profile = RoadNetworkData.getClassProfile(r.class)
        local roadFolder = Instance.new("Folder")
        roadFolder.Name = rid .. "_" .. r.class
        roadFolder.Parent = folder

        local pts = r.points
        local numSegments = #pts - 1

        for segIdx = 1, numSegments do
            local p1 = pts[segIdx]
            local p2 = pts[segIdx + 1]
            local segDist = (p2 - p1).Magnitude
            local numSub = math.max(1, math.round(segDist / (options.segmentLengthStuds or 20)))

            for sub = 0, numSub - 1 do
                local tA = sub / numSub
                local tB = (sub + 1) / numSub

                local posA, tanA = RoadNetworkData.evaluateSegment(rid, segIdx, tA)
                local posB, tanB = RoadNetworkData.evaluateSegment(rid, segIdx, tB)

                -- Sample terrain height if requested and terrain exists
                if options.useTerrainRaycast and Workspace.Terrain then
					local rayA = Workspace:Raycast(Vector3.new(posA.X, 512, posA.Z), Vector3.new(0, -1024, 0), rayParams)
                    if rayA then
                        posA = Vector3.new(posA.X, rayA.Position.Y + (options.verticalOffsetStuds or 0.05), posA.Z)
                    end
					local rayB = Workspace:Raycast(Vector3.new(posB.X, 512, posB.Z), Vector3.new(0, -1024, 0), rayParams)
                    if rayB then
                        posB = Vector3.new(posB.X, rayB.Position.Y + (options.verticalOffsetStuds or 0.05), posB.Z)
                    end
                end

                local center = (posA + posB) * 0.5
                local delta = posB - posA
                local length = delta.Magnitude

                if length > 0.01 then
                    local look = delta.Unit
                    local right = look:Cross(Vector3.yAxis).Unit
                    -- Perpendicular to the slope, so hill segments stay square.
                    local up = right:Cross(look).Unit

                    -- 1. Main road surface
                    local roadPart = Instance.new("Part")
                    roadPart.Name = string.format("%s_Seg_%d_%d", rid, segIdx, sub)
                    roadPart.Size = Vector3.new(r.width, 0.4, length)
                    roadPart.CFrame = CFrame.fromMatrix(center, right, up, -look)
                    roadPart.Anchored = true
                    roadPart.CanCollide = options.createCollision ~= false
                    roadPart.CanTouch = false
                    roadPart.CanQuery = true
                    roadPart.CastShadow = options.castShadows == true
                    roadPart.Material = profile.material
                    roadPart.Color = profile.color
                    roadPart.Parent = roadFolder

                    -- 2. Optional shoulders
                    if options.generateShoulders and profile.shoulderWidthStuds > 0 then
                        local shW = profile.shoulderWidthStuds
                        local shDrop = profile.shoulderDropStuds

                        -- Left shoulder
                        local leftOffset = -right * (r.width * 0.5 + shW * 0.5) - Vector3.new(0, shDrop, 0)
                        local leftSh = Instance.new("Part")
                        leftSh.Name = "Shoulder_L"
                        leftSh.Size = Vector3.new(shW, 0.35, length)
                        leftSh.CFrame = CFrame.fromMatrix(center + leftOffset, right, up, -look)
                        leftSh.Anchored = true
                        leftSh.CanCollide = options.createCollision ~= false
                        leftSh.CanTouch = false
                        leftSh.CanQuery = true
                        leftSh.CastShadow = false
                        leftSh.Material = profile.shoulderMaterial
                        leftSh.Color = profile.shoulderColor
                        leftSh.Parent = roadFolder

                        -- Right shoulder
                        local rightOffset = right * (r.width * 0.5 + shW * 0.5) - Vector3.new(0, shDrop, 0)
                        local rightSh = Instance.new("Part")
                        rightSh.Name = "Shoulder_R"
                        rightSh.Size = Vector3.new(shW, 0.35, length)
                        rightSh.CFrame = CFrame.fromMatrix(center + rightOffset, right, up, -look)
                        rightSh.Anchored = true
                        rightSh.CanCollide = options.createCollision ~= false
                        rightSh.CanTouch = false
                        rightSh.CanQuery = true
                        rightSh.CastShadow = false
                        rightSh.Material = profile.shoulderMaterial
                        rightSh.Color = profile.shoulderColor
                        rightSh.Parent = roadFolder
                    end
                end
            end
        end
    end

    print(string.format("[Pamiškė] Road geometry generation complete in Workspace.%s", FOLDER_NAME))
    return folder
end

return table.freeze(RoadGenerator)
