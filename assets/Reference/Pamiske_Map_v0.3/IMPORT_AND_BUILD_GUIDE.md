# Pamiškė District — Terrain Import and Environment Guide (Revision 0.3)

## Package files
- `Pamiske_Heightmap_2560.png`: 2560 × 2560, 8-bit grayscale heightmap.
- `Pamiske_Regional_Layout.png`: top-down road, district and landmark layout.
- `Pamiske_Shaded_Relief.png`: directional hillshade preview of the heightmap.
- `Pamiske_Terrain_Contours.png`: conceptual 5-stud contour preview.
- `Pamiske_World_Plan.json`: coordinates, road paths, site extents, design rules and build sequence.
- `Pamiske_Road_Centerlines.csv`: machine-readable road alignments and nominal widths.
- `ASSET_BIBLE.md`: architecture, vegetation, road, material and performance standards.

## Scale and coordinate system
- World footprint: **10,240 × 10,240 studs** (about **2.87 km square** using the common approximate 0.28 m/stud convention).
- Heightmap: **2,560 × 2,560 pixels**; **1 pixel = 4 × 4 studs**.
- Coordinates: origin at world center; X east-positive; Z north-positive; top image edge is north (+Z).
- Terrain import selection size: **10,240 × 144 × 10,240 studs**.
- Terrain import selection center: **(0, 132, 0)**.
- Selection vertical bounds: **Y 60 to 204**.
- Generated land surface: **85.5 to 168.6 studs**.

Roblox Creator Hub specifies that one heightmap pixel represents 4 studs and accepts PNG/JPG heightmaps up to 4096 × 4096 pixels. Black and white map to the bottom/top of the selected import volume. Documentation: https://create.roblox.com/docs/parts/terrain

## Import into Roblox Studio
1. Save a separate copy of your place first. Do not overwrite the only copy of the existing prototype.
2. Open **Terrain Editor** from the Studio Home tab or **Window → 3D**.
3. Select **Create → Import**.
4. Choose `Pamiske_Heightmap_2560.png` as the heightmap.
5. Set a temporary default material such as Grass. Habitat-specific painting comes later.
6. In Selection Settings, set Size to `10240, 144, 10240` and Position to `0, 132, 0`.
7. Inspect the import preview. Check orientation and vertical scale before generating.
8. Generate the terrain, inspect it from multiple camera angles, then save a new place version.

## Important separation of passes
This PNG defines terrain elevation only. It does not contain roads, buildings, terrain materials, water, trees or props. That separation is intentional: first approve the landform; then create water and materials; then build terrain-following roads; only then commit the building and vegetation layout.

Lake and stream are depressions in the heightmap. They need separate water surfaces/terrain water painting after import. Suggested initial water levels are lake Y≈112 and stream Y≈105; inspect actual bank intersections in Studio and adjust before finalizing. Wet meadow should be painted as a material mix rather than a flat blue fill.

## Landform intent
This is a fictional Lithuanian/Baltic district with low glacial relief: elongated moraine ridges, scattered low hummocks, kettle depressions, wet meadow and a winding stream. It should feel distinctly rolling and locally irregular, but not alpine. The village sits on a broad stable terrace; the farm is on a more open agricultural bench; the timber yard is at the forest edge; the garage cooperative is tied into a service-road loop.

## The next build passes
1. Approve terrain silhouette.
2. Sculpt/paint lake banks, stream, wet meadow, ditches and drainage crossings.
3. Build the regional and village roads as terrain-conforming splines using the centerline CSV/JSON.
4. Create original Blender kits: houses, apartment estate, garages, petrol station, repair workshop, sawmill and farm.
5. Make species-specific pine, birch, alder/willow and mixed deciduous assets with LODs.
6. Add field edges, hedges, fences, utility lines, road signs, bus stops, yards and clutter.
7. Enable streaming and profile on the minimum target laptop before increasing density.

## Do not do
- Do not run the old `WorldBuilder` or `TerrainPass` modules. They belong to the old 2,048-stud blockout and have incompatible coordinates.
- Do not place hundreds of generic Parts to simulate detail.
- Do not use repeated sphere trees or identical cloned houses.
- Do not add mountains or alpine cliffs; the intended geography is glacial lowland.
