--!strict

local TerrainPass = {}

local Terrain = workspace.Terrain

local RESOLUTION = 4
local MAP_MIN = -1024
local MAP_SIZE = 2048
local CHUNK_SIZE = 256
local MIN_Y = -40
local MAX_Y = 48

local roads = {
    {
        {-980, -100}, {-750, -90}, {-500, -55},
        {-250, -10}, {0, 30}, {250, 20},
        {500, -30}, {750, -85}, {980, -130},
    },
    {
        {-250, -10}, {-270, 230}, {-130, 430},
        {100, 490}, {350, 430}, {550, 280},
    },
    {
        {-250, -10}, {-100, -220}, {80, -460},
        {100, -710}, {350, -880}, {620, -820},
        {820, -600}, {650, -300}, {500, -30},
    },
    {
        {0, 30}, {65, 145}, {160, 195},
        {300, 185}, {390, 100},
    },
    {
        {350, 430}, {500, 570}, {720, 620}, {930, 480},
    },
    {
        {-750, -90}, {-790, -250}, {-850, -430},
    },
    {
        {350, -880}, {540, -950}, {790, -910},
    },
}

-- Building and landmark footprints. The terrain blends back
-- into the surrounding landscape outside these areas.
local protected = {
    {-20, 120, 125},
    {-120, 250, 90},
    {-450, 250, 55},
    {-360, 480, 55},
    {-100, 600, 55},
    {190, 600, 55},
    {410, 420, 60},
    {190, 315, 140},
    {-790, -290, 75},
    {670, -10, 85},
    {750, -835, 90},
    {770, 680, 190},
    {-325, 15, 45},
}

local function smoothstep(a, b, x)
    local t = math.clamp((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)
end

local function distanceSquaredToSegment(x, z, a, b)
    local dx = b[1] - a[1]
    local dz = b[2] - a[2]
    local denominator = dx * dx + dz * dz

    if denominator < 0.001 then
        local px = x - a[1]
        local pz = z - a[2]
        return px * px + pz * pz
    end

    local t = math.clamp(
        ((x - a[1]) * dx + (z - a[2]) * dz) / denominator,
        0, 1
    )

    local px = x - (a[1] + dx * t)
    local pz = z - (a[2] + dz * t)

    return px * px + pz * pz
end

local function nearestRoadDistance(x, z)
    local nearest = math.huge

    for _, path in ipairs(roads) do
        for i = 1, #path - 1 do
            local distance = distanceSquaredToSegment(
                x, z, path[i], path[i + 1]
            )

            if distance < nearest then
                nearest = distance
            end
        end
    end

    return math.sqrt(nearest)
end

local function nearestBuildingEdgeDistance(x, z)
    local nearest = math.huge

    for _, zone in ipairs(protected) do
        local dx = x - zone[1]
        local dz = z - zone[2]

        local edgeDistance =
            math.sqrt(dx * dx + dz * dz) - zone[3]

        nearest = math.min(nearest, edgeDistance)
    end

    return nearest
end

local function heightAt(x, z, roadDistance, buildingDistance)
    -- Multi-scale noise produces broad rolling landscape
    -- with smaller irregularities.
    local rolling =
        math.noise(x / 430, z / 430, 0.2) * 8
        + math.noise(x / 190, z / 190, 1.7) * 3
        + math.noise(x / 78, z / 78, 3.1) * 1.1

    -- Woodland ridges outside the built-up areas.
    local hillWest =
        13 * math.exp(
            -(((x + 790) / 260)^2 + ((z - 720) / 310)^2)
        )

    local hillSouth =
        10 * math.exp(
            -(((x + 620) / 300)^2 + ((z + 720) / 250)^2)
        )

    local hillEast =
        11 * math.exp(
            -(((x - 870) / 260)^2 + ((z - 350) / 310)^2)
        )

    local rawHeight = 6 + rolling + hillWest + hillSouth + hillEast

    -- Flatten road corridors and building foundations,
    -- then gently blend into the surrounding landscape.
    local roadBlend = smoothstep(30, 180, roadDistance)
    local buildingBlend = smoothstep(0, 100, buildingDistance)

    local blend = math.min(roadBlend, buildingBlend)

    return math.clamp(rawHeight * blend, -5, 36)
end

local function surfaceMaterial(x, z, roadDistance)
    local lakeX = x - 770
    local lakeZ = z - 680
    local lakeDistance = math.sqrt(lakeX * lakeX + lakeZ * lakeZ)

    if lakeDistance < 205 then
        return Enum.Material.Sand
    end

    if roadDistance < 48 then
        return Enum.Material.Ground
    end

    return Enum.Material.Grass
end

local function buildChunk(chunkX, chunkZ)
    local x0 = MAP_MIN + chunkX * CHUNK_SIZE
    local z0 = MAP_MIN + chunkZ * CHUNK_SIZE

    local nx = CHUNK_SIZE / RESOLUTION
    local nz = CHUNK_SIZE / RESOLUTION
    local ny = (MAX_Y - MIN_Y) / RESOLUTION

    local materials = table.create(nx)
    local occupancy = table.create(nx)

    for ix = 1, nx do
        materials[ix] = table.create(ny)
        occupancy[ix] = table.create(ny)

        for iy = 1, ny do
            materials[ix][iy] = table.create(nz, Enum.Material.Air)
            occupancy[ix][iy] = table.create(nz, 0)
        end
    end

    for ix = 1, nx do
        local worldX = x0 + (ix - 0.5) * RESOLUTION

        for iz = 1, nz do
            local worldZ = z0 + (iz - 0.5) * RESOLUTION

            local roadDistance = nearestRoadDistance(worldX, worldZ)
            local buildingDistance =
                nearestBuildingEdgeDistance(worldX, worldZ)

            local height = heightAt(
                worldX,
                worldZ,
                roadDistance,
                buildingDistance
            )

            local topMaterial = surfaceMaterial(
                worldX,
                worldZ,
                roadDistance
            )

            for iy = 1, ny do
                local voxelBottom =
                    MIN_Y + (iy - 1) * RESOLUTION

                local fill = math.clamp(
                    (height - voxelBottom) / RESOLUTION,
                    0, 1
                )

                occupancy[ix][iy][iz] = fill

                if fill <= 0 then
                    materials[ix][iy][iz] = Enum.Material.Air
                elseif voxelBottom + RESOLUTION >= height - 4.01 then
                    materials[ix][iy][iz] = topMaterial
                else
                    materials[ix][iy][iz] = Enum.Material.Ground
                end
            end
        end
    end

    local region = Region3.new(
        Vector3.new(x0, MIN_Y, z0),
        Vector3.new(
            x0 + CHUNK_SIZE,
            MAX_Y,
            z0 + CHUNK_SIZE
        )
    ):ExpandToGrid(RESOLUTION)

    Terrain:WriteVoxels(
        region,
        RESOLUTION,
        materials,
        occupancy
    )
end

function TerrainPass.build()
    print("[SovietBikeDay] Beginning Pamiške terrain pass.")

    local completed = 0
    local chunksPerSide = MAP_SIZE / CHUNK_SIZE

    for chunkX = 0, chunksPerSide - 1 do
        for chunkZ = 0, chunksPerSide - 1 do
            buildChunk(chunkX, chunkZ)
            completed += 1

            if completed % 4 == 0 then
                print(
                    "[SovietBikeDay] Terrain chunks:",
                    completed,
                    "/",
                    chunksPerSide * chunksPerSide
                )
                task.wait()
            end
        end
    end

    print("[SovietBikeDay] Terrain pass completed.")
end

return TerrainPass