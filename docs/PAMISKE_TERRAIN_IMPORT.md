# Pamiškė District v0.3 — Terrain Import & Setup Guide

This guide details the exact verified parameters and step-by-step workflow for importing the **Pamiškė District v0.3** heightmap and road network into Roblox Studio.

---

## 1. Map Specifications & Geometry

| Parameter | Specification | Studio Setting |
| :--- | :--- | :--- |
| **World Footprint** | 10,240 × 10,240 studs | Approximate real-world 2.87 km × 2.87 km |
| **Heightmap Source** | `assets/Reference/Pamiske_Map_v0.3/Pamiske_Heightmap_2560.png` | 2,560 × 2,560 pixels, 8-bit grayscale |
| **Horizontal Resolution** | 4 studs per pixel | Native Roblox terrain import scale |
| **Selection Size** | `10240, 144, 10240` studs | Width (X), Height (Y), Length (Z) |
| **Selection Center** | `0, 132, 0` studs | World coordinates |
| **Vertical Range** | Y = 60.0 to 204.0 studs | Base to ceiling |
| **Surface Elevation** | Y = 85.5 to 168.6 studs | Actual terrain surface |
| **Height Formula** | `Y = 60.0 + (gray / 255.0) * 144.0` | Verified 8-bit mapping |

---

## 2. Step-by-Step Studio Import Procedure

1. **Backup Your Place**:
   - Save a backup copy of your current `.rbxl` or `.rbxlx` before proceeding.
2. **Open Terrain Editor**:
   - In Roblox Studio, navigate to the **Home** tab and click **Terrain Editor** (or **Window → 3D**).
3. **Select Import Tool**:
   - In Terrain Editor, click **Create → Import**.
4. **Configure Import Parameters**:
   - **Heightmap File**: Browse and select `assets/Reference/Pamiske_Map_v0.3/Pamiske_Heightmap_2560.png`.
   - **Material**: Select `Grass` (or `Ground`) as default base material.
   - **Size**: Set X = `10240`, Y = `144`, Z = `10240`.
   - **Position**: Set X = `0`, Y = `132`, Z = `0`.
5. **Generate Terrain**:
   - Click **Import / Generate**.
   - Inspect the terrain from multiple vantage points (Pamiškė village terrace at `X=-2170, Z=760`, kettle lake basin at `X=3710, Z=3030`).
6. **Water Surface Guidance**:
   - Lake Basin: suggested water surface level Y ≈ `112.0` studs.
   - Stream / Meadow: suggested water surface level Y ≈ `105.0` to `108.0` studs.

---

## 3. Road Network Preview & Generation

The road network code is integrated in:
- `src/shared/World/RoadNetworkData.luau`
- `src/server/World/RoadGenerator.luau`

### Studio Command Bar Usage:

To validate the road network without generating parts:
```luau
local RoadGenerator = require(game.ServerScriptService.Server.World.RoadGenerator)
RoadGenerator.validateNetwork()
```

To display non-destructive waypoint previews and road guide ribbons:
```luau
local RoadGenerator = require(game.ServerScriptService.Server.World.RoadGenerator)
RoadGenerator.preview()
```

To generate terrain-conforming road geometry (anchored ribbons with shoulders):
```luau
local RoadGenerator = require(game.ServerScriptService.Server.World.RoadGenerator)
RoadGenerator.generateGeometry({
    useTerrainRaycast = true,
    segmentLengthStuds = 20,
    generateShoulders = true,
})
```

To clear generated roads or previews:
```luau
local RoadGenerator = require(game.ServerScriptService.Server.World.RoadGenerator)
RoadGenerator.clear()
```
