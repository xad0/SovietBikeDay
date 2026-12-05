local WorldBuilder = {}

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

local C = {
    asphalt = Color3.fromRGB(57, 59, 57),
    roadLine = Color3.fromRGB(190, 183, 155),
    gravel = Color3.fromRGB(130, 119, 91),
    concrete = Color3.fromRGB(116, 117, 108),
    cream = Color3.fromRGB(185, 177, 151),
    fadedMint = Color3.fromRGB(134, 155, 139),
    timber = Color3.fromRGB(111, 77, 57),
    roof = Color3.fromRGB(91, 66, 61),
    rust = Color3.fromRGB(126, 72, 54),
    darkMetal = Color3.fromRGB(48, 53, 52),
    glass = Color3.fromRGB(91, 117, 119),
    pine = Color3.fromRGB(57, 82, 65),
    leaf = Color3.fromRGB(91, 112, 73),
    water = Color3.fromRGB(65, 107, 111),
    sand = Color3.fromRGB(167, 150, 119),
}

local function makeFolder(parent, name)
    local object = Instance.new("Folder")
    object.Name = name
    object.Parent = parent
    return object
end

local function makePart(
    parent,
    name,
    size,
    cframe,
    color,
    material,
    canCollide,
    transparency,
    shape
)
    local object = Instance.new("Part")
    object.Name = name
    object.Size = size
    object.CFrame = cframe
    object.Color = color or C.cream
    object.Material = material or Enum.Material.SmoothPlastic
    object.Anchored = true
    object.CanCollide = canCollide == true
    object.CanTouch = false
    object.CanQuery = true
    object.CastShadow = true
    object.TopSurface = Enum.SurfaceType.Smooth
    object.BottomSurface = Enum.SurfaceType.Smooth
    object.Transparency = transparency or 0

    if shape then
        object.Shape = shape
    end

    object.Parent = parent
    return object
end

local function makeSegment(
    parent,
    name,
    a,
    b,
    width,
    height,
    color,
    material,
    canCollide
)
    local difference = b - a
    local length = difference.Magnitude

    if length < 0.1 then
        return nil
    end

    local midpoint = (a + b) * 0.5

    return makePart(
        parent,
        name,
        Vector3.new(width, height, length + 0.5),
        CFrame.lookAt(midpoint, b),
        color,
        material,
        canCollide
    )
end

local function makeRoad(parent, name, points, width, material, color, markings)
    for index = 1, #points - 1 do
        local a = Vector3.new(points[index].X, 0.25, points[index].Z)
        local b = Vector3.new(points[index + 1].X, 0.25, points[index + 1].Z)

        makeSegment(
            parent,
            name,
            a,
            b,
            width,
            0.5,
            color,
            material,
            true
        )

        if markings then
            local direction = (b - a).Unit
            local length = (b - a).Magnitude
            local distance = 8

            while distance < length - 5 do
                local dashLength = math.min(7, length - distance - 2)
                local dashStart = a + direction * distance + Vector3.new(0, 0.28, 0)
                local dashEnd = dashStart + direction * dashLength

                makeSegment(
                    parent,
                    "FadedCentreLine",
                    dashStart,
                    dashEnd,
                    0.55,
                    0.06,
                    C.roadLine,
                    Enum.Material.SmoothPlastic,
                    false
                )

                distance += 20
            end
        end
    end
end

local function makeBusStop(parent, x, z)
    local stop = makeFolder(parent, "VillageBusStop")

    makePart(
        stop, "ShelterRoof",
        Vector3.new(14, 0.8, 5),
        CFrame.new(x, 7, z),
        C.roof, Enum.Material.Wood, true
    )

    for _, dx in ipairs({-6, 6}) do
        makePart(
            stop, "ShelterSupport",
            Vector3.new(0.5, 6, 0.5),
            CFrame.new(x + dx, 3, z),
            C.timber, Enum.Material.Wood, true
        )
    end

    makePart(
        stop, "BenchSeat",
        Vector3.new(9, 0.5, 1.8),
        CFrame.new(x, 2, z + 1),
        C.timber, Enum.Material.Wood, true
    )

    makePart(
        stop, "BusStopSign",
        Vector3.new(0.6, 8, 0.6),
        CFrame.new(x - 9, 4, z - 1),
        C.darkMetal, Enum.Material.Metal, true
    )

    makePart(
        stop, "BusStopBoard",
        Vector3.new(2.5, 2.5, 0.25),
        CFrame.new(x - 9, 7.7, z - 1),
        Color3.fromRGB(183, 184, 169),
        Enum.Material.SmoothPlastic, false
    )

    return stop
end

local function makeSign(parent, x, z, title)
    local sign = makeFolder(parent, "VillageEntranceSign")

    for _, dx in ipairs({-6, 6}) do
        makePart(
            sign, "SignPost",
            Vector3.new(0.6, 9, 0.6),
            CFrame.new(x + dx, 4.5, z),
            C.darkMetal, Enum.Material.Metal, true
        )
    end

    local board = makePart(
        sign, "SignBoard",
        Vector3.new(14, 4.5, 0.5),
        CFrame.new(x, 9, z),
        Color3.fromRGB(183, 181, 159),
        Enum.Material.SmoothPlastic, false
    )

    local gui = Instance.new("SurfaceGui")
    gui.Name = "SignText"
    gui.Face = Enum.NormalId.Front
    gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
    gui.PixelsPerStud = 24
    gui.LightInfluence = 0
    gui.Parent = board

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.Text = title
    label.TextColor3 = Color3.fromRGB(43, 53, 48)
    label.TextScaled = true
    label.Font = Enum.Font.GothamBold
    label.Parent = gui

    return sign
end

local function makeBench(parent, x, z)
    local bench = makeFolder(parent, "WoodenBench")

    makePart(
        bench, "Seat",
        Vector3.new(7, 0.5, 2),
        CFrame.new(x, 1.8, z),
        C.timber, Enum.Material.Wood, true
    )

    makePart(
        bench, "Back",
        Vector3.new(7, 2.8, 0.45),
        CFrame.new(x, 3.2, z + 0.8),
        C.timber, Enum.Material.Wood, true
    )

    for _, dx in ipairs({-2.8, 2.8}) do
        makePart(
            bench, "BenchLeg",
            Vector3.new(0.5, 1.7, 0.5),
            CFrame.new(x + dx, 0.85, z),
            C.darkMetal, Enum.Material.Metal, true
        )
    end

    return bench
end

local function makeTree(parent, x, z, random)
    local tree = makeFolder(parent, "Tree")

    local height = random:NextNumber(11, 17)
    local pine = random:NextNumber() < 0.55
    local trunkColor = Color3.fromRGB(91, 70, 53)

    makePart(
        tree, "Trunk",
        Vector3.new(1.8, height, 1.8),
        CFrame.new(x, height / 2, z),
        trunkColor, Enum.Material.Wood, true
    )

    if pine then
        makePart(
            tree, "LowerPineCrown",
            Vector3.new(12, 13, 12),
            CFrame.new(x, height + 3, z),
            C.pine, Enum.Material.LeafyGrass, false,
            0, Enum.PartType.Ball
        )

        makePart(
            tree, "UpperPineCrown",
            Vector3.new(8.5, 10, 8.5),
            CFrame.new(x, height + 9, z),
            C.pine, Enum.Material.LeafyGrass, false,
            0, Enum.PartType.Ball
        )
    else
        makePart(
            tree, "BroadleafCrown",
            Vector3.new(14, 12, 14),
            CFrame.new(x, height + 4, z),
            C.leaf, Enum.Material.LeafyGrass, false,
            0, Enum.PartType.Ball
        )
    end

    return tree
end

local function distanceToSegment(x, z, a, b)
    local dx = b.X - a.X
    local dz = b.Z - a.Z
    local denominator = dx * dx + dz * dz

    if denominator < 0.001 then
        return math.sqrt((x - a.X)^2 + (z - a.Z)^2)
    end

    local t = math.clamp(
        ((x - a.X) * dx + (z - a.Z) * dz) / denominator,
        0, 1
    )

    local closestX = a.X + dx * t
    local closestZ = a.Z + dz * t

    return math.sqrt((x - closestX)^2 + (z - closestZ)^2)
end

local function makeForest(parent, paths)
    local random = Random.new(1994)

    local zones = {
        {minX = -980, maxX = -650, minZ = -850, maxZ = 850, count = 42},
        {minX = 500, maxX = 980, minZ = 520, maxZ = 970, count = 30},
        {minX = 520, maxX = 980, minZ = -980, maxZ = -650, count = 23},
    }

    local landmarks = {
        {-120, 250, 115},
        {-450, 250, 55},
        {-360, 480, 55},
        {-100, 600, 65},
        {190, 600, 65},
        {410, 420, 65},
        {180, 280, 100},
        {670, -10, 100},
        {-790, -290, 85},
        {750, -835, 100},
        {770, 680, 170},
    }

    local placedTrees = {}
    local count = 0

    for _, zone in ipairs(zones) do
        local placedInZone = 0

        for attempt = 1, zone.count * 45 do
            if placedInZone >= zone.count then
                break
            end

            local x = random:NextNumber(zone.minX, zone.maxX)
            local z = random:NextNumber(zone.minZ, zone.maxZ)
            local clear = true

            for _, path in ipairs(paths) do
                for index = 1, #path - 1 do
                    if distanceToSegment(x, z, path[index], path[index + 1]) < 36 then
                        clear = false
                        break
                    end
                end

                if not clear then
                    break
                end
            end

            if clear then
                for _, landmark in ipairs(landmarks) do
                    local dx = x - landmark[1]
                    local dz = z - landmark[2]

                    if dx * dx + dz * dz < landmark[3] * landmark[3] then
                        clear = false
                        break
                    end
                end
            end

            if clear then
                for _, existing in ipairs(placedTrees) do
                    local dx = x - existing.X
                    local dz = z - existing.Z

                    if dx * dx + dz * dz < 22 * 22 then
                        clear = false
                        break
                    end
                end
            end

            if clear then
                makeTree(parent, x, z, random)
                table.insert(placedTrees, Vector3.new(x, 0, z))
                placedInZone += 1
                count += 1

                if count % 20 == 0 then
                    task.wait()
                end
            end
        end
    end

    print("[SovietBikeDay] Trees generated: " .. tostring(count))
end

local function setupLighting()
    Lighting.ClockTime = 16.4
    Lighting.Brightness = 2.1
    Lighting.GlobalShadows = true
    Lighting.Ambient = Color3.fromRGB(105, 108, 101)
    Lighting.OutdoorAmbient = Color3.fromRGB(147, 151, 136)
    Lighting.FogColor = Color3.fromRGB(183, 190, 177)
    Lighting.FogStart = 350
    Lighting.FogEnd = 1800
    Lighting.EnvironmentDiffuseScale = 0.65
    Lighting.EnvironmentSpecularScale = 0.3

    local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")

    if not atmosphere then
        atmosphere = Instance.new("Atmosphere")
        atmosphere.Parent = Lighting
    end

    atmosphere.Density = 0.22
    atmosphere.Offset = 0.08
    atmosphere.Color = Color3.fromRGB(202, 211, 194)
    atmosphere.Decay = Color3.fromRGB(111, 123, 112)
    atmosphere.Glare = 0.04
    atmosphere.Haze = 1.2

    local correction = Lighting:FindFirstChild("PamiškeColorGrade")

    if not correction then
        correction = Instance.new("ColorCorrectionEffect")
        correction.Name = "PamiškeColorGrade"
        correction.Parent = Lighting
    end

    correction.Brightness = -0.015
    correction.Contrast = 0.045
    correction.Saturation = -0.08
    correction.TintColor = Color3.fromRGB(244, 241, 224)
end

function WorldBuilder.build()
    local previous = Workspace:FindFirstChild("SovietBikeDayWorld")

    if previous then
        previous:Destroy()
    end

    local oldBaseplate = Workspace:FindFirstChild("Baseplate")

    if oldBaseplate then
        oldBaseplate:Destroy()
    end

    local root = makeFolder(Workspace, "SovietBikeDayWorld")
    local roadsFolder = makeFolder(root, "RoadNetwork")
    local propsFolder = makeFolder(root, "Props")
    local vegetationFolder = makeFolder(root, "Vegetation")

    local terrain = Workspace.Terrain

    terrain:FillBlock(
        CFrame.new(0, -16, 0),
        Vector3.new(2048, 32, 2048),
        Enum.Material.Grass
    )

    terrain:FillBall(
        Vector3.new(-900, -85, 850), 110, Enum.Material.Grass
    )

    terrain:FillBall(
        Vector3.new(900, -90, 880), 115, Enum.Material.Grass
    )

    terrain:FillBall(
        Vector3.new(-920, -90, -870), 115, Enum.Material.Grass
    )

    terrain:FillBall(
        Vector3.new(900, -95, -880), 120, Enum.Material.Grass
    )

    terrain.WaterColor = C.water
    terrain.WaterTransparency = 0.24
    terrain.WaterWaveSize = 0.12
    terrain.WaterWaveSpeed = 7
    terrain.WaterReflectance = 0.04

    setupLighting()

    local mainRoad = {
        Vector3.new(-980, 0, -100),
        Vector3.new(-750, 0, -90),
        Vector3.new(-500, 0, -55),
        Vector3.new(-250, 0, -10),
        Vector3.new(0, 0, 30),
        Vector3.new(250, 0, 20),
        Vector3.new(500, 0, -30),
        Vector3.new(750, 0, -85),
        Vector3.new(980, 0, -130),
    }

    local northRoad = {
        Vector3.new(-250, 0, -10),
        Vector3.new(-270, 0, 230),
        Vector3.new(-130, 0, 430),
        Vector3.new(100, 0, 490),
        Vector3.new(350, 0, 430),
        Vector3.new(550, 0, 280),
    }

    local southRoad = {
        Vector3.new(-250, 0, -10),
        Vector3.new(-100, 0, -220),
        Vector3.new(80, 0, -460),
        Vector3.new(100, 0, -710),
        Vector3.new(350, 0, -880),
        Vector3.new(620, 0, -820),
        Vector3.new(820, 0, -600),
        Vector3.new(650, 0, -300),
        Vector3.new(500, 0, -30),
    }

    local garageRoad = {
        Vector3.new(0, 0, 30),
        Vector3.new(65, 0, 145),
        Vector3.new(160, 0, 195),
        Vector3.new(300, 0, 185),
        Vector3.new(390, 0, 100),
    }

    local lakeRoad = {
        Vector3.new(350, 0, 430),
        Vector3.new(500, 0, 570),
        Vector3.new(720, 0, 620),
        Vector3.new(930, 0, 480),
    }

    local workshopRoad = {
        Vector3.new(-750, 0, -90),
        Vector3.new(-790, 0, -250),
        Vector3.new(-850, 0, -430),
    }

    local farmRoad = {
        Vector3.new(350, 0, -880),
        Vector3.new(540, 0, -950),
        Vector3.new(790, 0, -910),
    }

    local roads = {
        mainRoad,
        northRoad,
        southRoad,
        garageRoad,
        lakeRoad,
        workshopRoad,
        farmRoad,
    }

    makeRoad(
        roadsFolder, "MainAsphaltRoad", mainRoad,
        25, Enum.Material.Asphalt, C.asphalt, true
    )

    makeRoad(
        roadsFolder, "NorthernVillageRoad", northRoad,
        16, Enum.Material.Asphalt, C.asphalt, false
    )

    makeRoad(
        roadsFolder, "SouthernVillageRoad", southRoad,
        16, Enum.Material.Asphalt, C.asphalt, false
    )

    makeRoad(
        roadsFolder, "GarageAccessRoad", garageRoad,
        14, Enum.Material.Asphalt, C.asphalt, false
    )

    makeRoad(
        roadsFolder, "LakeGravelRoad", lakeRoad,
        11, Enum.Material.Ground, C.gravel, false
    )

    makeRoad(
        roadsFolder, "WorkshopTrack", workshopRoad,
        11, Enum.Material.Ground, C.gravel, false
    )

    makeRoad(
        roadsFolder, "FarmTrack", farmRoad,
        11, Enum.Material.Ground, C.gravel, false
    )

    -- Village courtyard and spawn plaza.
    makePart(
        propsFolder, "VillageCourtyard",
        Vector3.new(82, 0.65, 58),
        CFrame.new(-20, 0.12, 120),
        C.concrete, Enum.Material.Concrete, true
    )

    for index = 0, 5 do
        makePart(
            propsFolder, "ParkingBayLine",
            Vector3.new(0.35, 0.08, 13),
            CFrame.new(-48 + index * 11, 0.5, 120),
            C.roadLine, Enum.Material.SmoothPlastic, false
        )
    end

    -- Garage row and shared yard.
    makePart(
        propsFolder, "GarageYard",
        Vector3.new(170, 0.55, 80),
        CFrame.new(190, 0.08, 270),
        C.concrete, Enum.Material.Concrete, true
    )

    makeBusStop(propsFolder, -325, 15)
    makeSign(propsFolder, -850, -38, "PAMISKE")

    makeBench(propsFolder, -25, 165)
    makeBench(propsFolder, 55, 165)
    makeBench(propsFolder, 650, 90)

    -- Small lake with a sandy edge and wooden pier.
    makePart(
        propsFolder, "LakeShore",
        Vector3.new(280, 0.65, 205),
        CFrame.new(770, 0.0, 680),
        C.sand, Enum.Material.Sand, false,
        0, Enum.PartType.Ball
    )

    makePart(
        propsFolder, "LakeWater",
        Vector3.new(246, 0.5, 171),
        CFrame.new(770, 0.3, 680),
        C.water, Enum.Material.SmoothPlastic, false,
        0.12, Enum.PartType.Ball
    )

    makePart(
        propsFolder, "WoodenPier",
        Vector3.new(8, 0.8, 42),
        CFrame.new(770, 0.8, 605),
        C.timber, Enum.Material.WoodPlanks, true
    )

    for _, dx in ipairs({-3.5, 3.5}) do
        for _, dz in ipairs({-16, 0, 16}) do
            makePart(
                propsFolder, "PierSupport",
                Vector3.new(0.6, 2.2, 0.6),
                CFrame.new(770 + dx, -0.1, 605 + dz),
                C.timber, Enum.Material.Wood, true
            )
        end

        makePart(
            propsFolder, "PierRail",
            Vector3.new(0.3, 1.5, 42),
            CFrame.new(770 + dx, 1.9, 605),
            C.timber, Enum.Material.Wood, true
        )
    end

    -- Utility poles beside the main road.
    local polePoints = {
        Vector3.new(-850, 0, -68),
        Vector3.new(-580, 0, -32),
        Vector3.new(-310, 0, 8),
        Vector3.new(-40, 0, 58),
        Vector3.new(230, 0, 48),
        Vector3.new(480, 0, -5),
        Vector3.new(730, 0, -60),
        Vector3.new(900, 0, -92),
    }

    for index, position in ipairs(polePoints) do
        makePart(
            propsFolder, "UtilityPole",
            Vector3.new(0.65, 17, 0.65),
            CFrame.new(position.X, 8.5, position.Z),
            C.timber, Enum.Material.Wood, true
        )

        makePart(
            propsFolder, "UtilityCrossArm",
            Vector3.new(6, 0.4, 0.4),
            CFrame.new(position.X, 16.3, position.Z),
            C.darkMetal, Enum.Material.Wood, true
        )

        if polePoints[index + 1] then
            local nextPosition = polePoints[index + 1]

            makeSegment(
                propsFolder, "OverheadUtilityLine",
                Vector3.new(position.X, 16.5, position.Z),
                Vector3.new(nextPosition.X, 16.5, nextPosition.Z),
                0.13, 0.13,
                Color3.fromRGB(43, 46, 44),
                Enum.Material.SmoothPlastic,
                false
            )
        end
    end

    makeForest(vegetationFolder, roads)

    root:SetAttribute("MapName", "Pamiške District")
    root:SetAttribute("MapVersion", "0.1.0")

    print("[SovietBikeDay] Pamiške district generated.")
    print("[SovietBikeDay] Legacy terrain, roads, lake and vegetation generated; settlement buildings are handled by BuildingManager.")

    return root
end

return WorldBuilder
