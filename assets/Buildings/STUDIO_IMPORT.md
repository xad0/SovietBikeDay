# Import the authored buildings into Studio

Rojo does not turn FBX files into Roblox MeshParts or upload their textures. Import the FBX assets in Studio, then put the imported models in `ServerStorage > Assets > Buildings` with the exact model names below. `BuildingManager` clones these models into the surveyed settlement plots; it deliberately creates no substitute geometry when an asset is missing.

| Model name | FBX | Companion diffuse atlas |
| --- | --- | --- |
| `Farmhouse_Timber` | `Farmhouse_Timber/Farmhouse_Timber.fbx` | `Farmhouse_Timber/Farmhouse_Timber_Diffuse.png` |
| `House_Brick` | `House_Brick/House_Brick.fbx` | `House_Brick/House_Brick_Diffuse.png` |
| `Apartment_Soviet` | `Apartment_Soviet/Apartment_Soviet.fbx` | `Apartment_Soviet/Apartment_Soviet_Diffuse.png` |
| `Shop_Village` | `Shop_Village/Shop_Village.fbx` | `Shop_Village/Shop_Village_Diffuse.png` |
| `Workshop_Garage` | `Workshop_Garage/Workshop_Garage.fbx` | `Workshop_Garage/Workshop_Garage_Diffuse.png` |
| `Barn_Agricultural` | `Barn_Agricultural/Barn_Agricultural.fbx` | `Barn_Agricultural/Barn_Agricultural_Diffuse.png` |
| `House_Abandoned` | `House_Abandoned/House_Abandoned.fbx` | `House_Abandoned/House_Abandoned_Diffuse.png` |

Use Studio's 3D Importer for each FBX. If the importer does not resolve the relative diffuse image, upload the matching PNG and assign it to every imported MeshPart through `MeshPart.TextureID` or a `SurfaceAppearance.ColorMap`. Keep the imported dimensions and source orientation: the exports are already Roblox-scaled, their origin is at ground level, and entrances face local `-Z`. Runtime placement rotates those entrances toward the assigned road and grounds the measured bounding box against terrain. Imported MeshParts are anchored and use Roblox `PreciseConvexDecomposition` collision. The runtime skips imports with missing mesh textures or dimensions more than 4% (minimum 1 stud tolerance) from the catalog.

Importing/publishing the meshes and images is a Studio asset step. Until the seven named models exist under the folder above, startup logs the missing assets and leaves those plots empty; no blockout buildings are generated.

## Studio setup and Play-mode check

1. Import `assets/Reference/Pamiske_Map_v0.3/Pamiske_Heightmap_2560.png` using the dimensions and position in that map package's `IMPORT_AND_BUILD_GUIDE.md`. Select Workspace.Terrain and enable `Decoration` with a modest `GrassLength` (about 0.35); Roblox marks `Terrain.Decoration` as non-scriptable, so this is a Studio Properties step. The runtime deliberately does not fake missing regional terrain.
2. Import the seven FBXs above into Workspace with their companion diffuse PNGs. Preserve the imported scale and names.
3. Run `scripts/studio/install_imported_buildings.luau` once from Studio's Command Bar. It verifies all seven textured MeshPart models before moving any of them to `ServerStorage.Assets.Buildings`; it stops without replacing existing imports.
4. Save the place, start Play, and check server output for 15 generated roads and 20 placed Blender buildings.
5. To verify mesh collision, terrain-relative spawn height, and two respawns, run `scripts/studio/validate_world_playtest.server.luau` from the Server Command Bar during Play.
