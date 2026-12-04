--!strict
-- BuildingCatalog.luau
-- Central catalog for original Pamiškė building assets.
-- Defines dimensions, material palettes, collision rules, and asset references.

export type BuildingSpec = {
    id: string,
    displayName: string,
    lithuanianName: string,
    category: "Residential" | "Commercial" | "Agricultural" | "Industrial" | "Derelict",
    boundingSize: Vector3,
    fbxFileName: string,
    diffuseTextureFileName: string,
    meshId: string?, -- Optional Roblox rbxassetid once uploaded
    primaryColor: Color3,
    trimColor: Color3,
    roofColor: Color3,
    primaryMaterial: Enum.Material,
    roofMaterial: Enum.Material,
    canCollide: boolean,
    castShadow: boolean,
}

local BUILDINGS: { [string]: BuildingSpec } = {
    Farmhouse_Timber = {
        id = "Farmhouse_Timber",
        displayName = "Rural Timber Farmhouse",
        lithuanianName = "Sodybos medinė troba",
        category = "Residential",
        boundingSize = Vector3.new(27.8, 20.5, 48.9),
        fbxFileName = "Farmhouse_Timber.fbx",
        diffuseTextureFileName = "Farmhouse_Timber_Diffuse.png",
        primaryColor = Color3.fromRGB(158, 122, 82), -- Weathered ochre
        trimColor = Color3.fromRGB(71, 51, 36),     -- Dark timber
        roofColor = Color3.fromRGB(89, 92, 97),     -- Slate / asbestos sheet
        primaryMaterial = Enum.Material.WoodPlanks,
        roofMaterial = Enum.Material.Slate,
        canCollide = true,
        castShadow = true,
    },
    House_Brick = {
        id = "House_Brick",
        displayName = "Brick Countryside House",
        lithuanianName = "Mūrinis kaimo namas (Alytnamis)",
        category = "Residential",
        boundingSize = Vector3.new(29.4, 23.4, 38.8),
        fbxFileName = "House_Brick.fbx",
        diffuseTextureFileName = "House_Brick_Diffuse.png",
        primaryColor = Color3.fromRGB(209, 209, 204), -- Silicate white brick
        trimColor = Color3.fromRGB(148, 61, 46),      -- Red clay brick belt
        roofColor = Color3.fromRGB(115, 82, 66),      -- Weathered tin
        primaryMaterial = Enum.Material.Brick,
        roofMaterial = Enum.Material.Metal,
        canCollide = true,
        castShadow = true,
    },
    Apartment_Soviet = {
        id = "Apartment_Soviet",
        displayName = "Soviet Rural Apartment Block",
        lithuanianName = "Kaimo daugiabutis (3 aukštų)",
        category = "Residential",
        boundingSize = Vector3.new(45.2, 30.2, 66.2),
        fbxFileName = "Apartment_Soviet.fbx",
        diffuseTextureFileName = "Apartment_Soviet_Diffuse.png",
        primaryColor = Color3.fromRGB(214, 209, 189), -- Faded cream render
        trimColor = Color3.fromRGB(122, 120, 115),    -- Grey concrete
        roofColor = Color3.fromRGB(89, 92, 97),       -- Bitumen / slate
        primaryMaterial = Enum.Material.Concrete,
        roofMaterial = Enum.Material.Slate,
        canCollide = true,
        castShadow = true,
    },
    Shop_Village = {
        id = "Shop_Village",
        displayName = "Village Grocery Shop",
        lithuanianName = "Kaimo parduotuvė (PARDUOTUVĖ)",
        category = "Commercial",
        boundingSize = Vector3.new(33.5, 15.6, 38.8),
        fbxFileName = "Shop_Village.fbx",
        diffuseTextureFileName = "Shop_Village_Diffuse.png",
        primaryColor = Color3.fromRGB(184, 199, 186), -- Faded mint render
        trimColor = Color3.fromRGB(115, 31, 36),      -- Retro maroon sign
        roofColor = Color3.fromRGB(105, 107, 110),    -- Concrete parapet
        primaryMaterial = Enum.Material.Concrete,
        roofMaterial = Enum.Material.Metal,
        canCollide = true,
        castShadow = true,
    },
    Workshop_Garage = {
        id = "Workshop_Garage",
        displayName = "Rural Repair Workshop & Garage",
        lithuanianName = "Kaimo dirbtuvės ir garažas",
        category = "Industrial",
        boundingSize = Vector3.new(30.1, 16.6, 44.0),
        fbxFileName = "Workshop_Garage.fbx",
        diffuseTextureFileName = "Workshop_Garage_Diffuse.png",
        primaryColor = Color3.fromRGB(122, 120, 115), -- Cinder block grey
        trimColor = Color3.fromRGB(56, 97, 71),       -- Industrial green steel
        roofColor = Color3.fromRGB(115, 82, 66),      -- Corrugated rusty tin
        primaryMaterial = Enum.Material.Concrete,
        roofMaterial = Enum.Material.Metal,
        canCollide = true,
        castShadow = true,
    },
    Barn_Agricultural = {
        id = "Barn_Agricultural",
        displayName = "Wooden Agricultural Barn",
        lithuanianName = "Kluonas / daržinė",
        category = "Agricultural",
        boundingSize = Vector3.new(38.2, 28.8, 56.2),
        fbxFileName = "Barn_Agricultural.fbx",
        diffuseTextureFileName = "Barn_Agricultural_Diffuse.png",
        primaryColor = Color3.fromRGB(107, 107, 102), -- Weathered silver-grey timber
        trimColor = Color3.fromRGB(71, 51, 36),       -- Dark timber braces
        roofColor = Color3.fromRGB(90, 75, 65),       -- Tar paper / tin
        primaryMaterial = Enum.Material.WoodPlanks,
        roofMaterial = Enum.Material.Metal,
        canCollide = true,
        castShadow = true,
    },
    House_Abandoned = {
        id = "House_Abandoned",
        displayName = "Abandoned Countryside Farmhouse",
        lithuanianName = "Apleista sodyba su įlūžusiu stogu",
        category = "Derelict",
        boundingSize = Vector3.new(23.9, 16.6, 36.0),
        fbxFileName = "House_Abandoned.fbx",
        diffuseTextureFileName = "House_Abandoned_Diffuse.png",
        primaryColor = Color3.fromRGB(107, 107, 102), -- Rotting grey timber
        trimColor = Color3.fromRGB(148, 61, 46),      -- Crumbling red brick
        roofColor = Color3.fromRGB(115, 82, 66),      -- Rusted collapsed tin
        primaryMaterial = Enum.Material.WoodPlanks,
        roofMaterial = Enum.Material.Metal,
        canCollide = true,
        castShadow = true,
    },
}

local BuildingCatalog = {}

function BuildingCatalog.get(id: string): BuildingSpec?
    return BUILDINGS[id]
end

function BuildingCatalog.getAll(): { [string]: BuildingSpec }
    return BUILDINGS
end

return table.freeze(BuildingCatalog)
