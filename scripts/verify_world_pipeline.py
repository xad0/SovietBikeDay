"""Static safeguards for the authoritative Pamiške runtime world pipeline."""

from pathlib import Path
import re
import sys


ROOT = Path(__file__).resolve().parents[1]


def check(condition: bool, message: str, failures: list[str]) -> None:
    if not condition:
        failures.append(message)


def run() -> int:
    failures: list[str] = []
    building = (ROOT / "src/server/World/BuildingManager.luau").read_text(encoding="utf-8")
    spawning = (ROOT / "src/server/World/PlayerSpawnManager.luau").read_text(encoding="utf-8")
    road_generator = (ROOT / "src/server/World/RoadGenerator.luau").read_text(encoding="utf-8")
    init = (ROOT / "src/server/init.server.luau").read_text(encoding="utf-8")
    bootstrap_path = ROOT / "src/server/World/WorldBootstrap.luau"
    bootstrap = bootstrap_path.read_text(encoding="utf-8") if bootstrap_path.exists() else ""
    catalog = (ROOT / "src/shared/Environment/BuildingCatalog.luau").read_text(encoding="utf-8")
    world_sources = "\n".join(path.read_text(encoding="utf-8") for path in (ROOT / "src/server/World").glob("*.luau"))

    for label, source in (("BuildingManager", building), ("PlayerSpawnManager", spawning), ("RoadGenerator", road_generator)):
        for match in re.finditer(r"Vector3\.new\(0\s*,\s*-?\s*(\d+)\s*,\s*0\)", source):
            check(int(match.group(1)) <= 15000, f"{label} contains an over-limit vertical ray", failures)

    check(bootstrap_path.exists(), "WorldBootstrap is missing", failures)
    check('WorldBootstrap.start()' in init, "server startup does not use WorldBootstrap", failures)
    check('BuildingManager.spawnAllBuildings' not in init, "server startup bypasses the authoritative pipeline", failures)
    check('RoadGenerator.generateGeometry' in bootstrap,
          "WorldBootstrap does not generate the road network", failures)
    check('BuildingManager.spawnAllBuildings' in bootstrap,
          "WorldBootstrap does not place imported buildings", failures)
    check("useFallbackModels" not in building and "makeFallbackBuilding" not in building,
          "primitive fallback building generation is still present", failures)
    check('"Imported"' in bootstrap and '"Fallback"' in bootstrap,
          "startup does not select and report imported or fallback terrain mode", failures)
    check("Workspace:GetAttribute" in bootstrap and "Workspace:SetAttribute" in bootstrap,
          "world mode/startup state is not persisted to prevent duplicate startup", failures)
    check(bool(re.search(r'if\s+generationMode\s*==\s*"Fallback"\s+then[\s\S]*?useTerrainRaycast\s*=\s*false[\s\S]*?else[\s\S]*?useTerrainRaycast\s*=\s*true', bootstrap, re.I)),
          "startup does not isolate terrain-conforming roads from the surveyed fallback path", failures)
    check("FallbackBuilding" not in world_sources and "FillBlock" not in bootstrap,
          "startup contains a primitive building or synthetic terrain fallback", failures)
    check('"Imported"' in bootstrap and '"Fallback"' in bootstrap and '"TerrainMissing"' not in bootstrap,
          "startup does not choose exactly one Imported or Fallback generation mode", failures)
    check(bool(re.search(r"(?i)(?:if|elseif)\s+\w*mode\s*==\s*\"Fallback\"", bootstrap))
          and "RoadGenerator.generateGeometry" in bootstrap,
          "fallback mode does not dispatch its own road generation path", failures)
    check(bool(re.search(r"(?i)(VegetationGenerator|VegetationManager)", bootstrap))
          and "vegetation" in bootstrap.lower(),
          "world modes do not invoke an explicit vegetation generator", failures)
    check("RoadGenerator.clear()" in bootstrap and "BuildingManager.clearLegacyBuildings()" in bootstrap
          and bool(re.search(r"(?i)vegetation.{0,80}(clear|destroy)|(clear|destroy).{0,80}vegetation", bootstrap)),
          "startup does not clear generated world components before rebuilding", failures)
    probe_array = re.search(r"(?i)\b\w*probes?\w*\s*=\s*\{([^}]*)\}", world_sources)
    probe_positions = re.findall(r"Vector3\.new\(([-\d.]+),\s*[-\d.]+,\s*([-\d.]+)\)", probe_array.group(1)) if probe_array else []
    spans_region = (
        len(probe_positions) >= 5
        and min(float(x) for x, _ in probe_positions) <= -4000
        and max(float(x) for x, _ in probe_positions) >= 2500
        and min(float(z) for _, z in probe_positions) <= -1400
        and max(float(z) for _, z in probe_positions) >= 3000
    )
    check(spans_region,
          "imported terrain detection does not sample across the regional footprint", failures)
    check("texturedMeshCount ~= meshCount" in building,
          "untextured imported building meshes are not rejected", failures)
    check("local expectedSize = spec.boundingSize" in building and "dimension.expected" in building,
          "imported model dimensions are not validated against the catalog", failures)
    check('ServerStorage:FindFirstChild("Assets")' in building
          and 'FindFirstChild("Buildings")' in building and "asset:Clone()" in building,
          "building placement does not clone models from ServerStorage.Assets.Buildings", failures)
    check("using its surveyed layout elevation" not in building,
          "building placement can still proceed after a terrain ray miss", failures)
    check("TerrainFallbackPlatform" not in spawning and "groundY = surveyedGroundY" not in spawning,
          "player spawn can substitute a fixed-height platform for walkable terrain", failures)
    check("findGroundY(position)" in spawning and "findGroundY(parkedPosition)" in spawning,
          "player and vehicle spawn do not each sample terrain", failures)
    installer = (ROOT / "scripts/studio/install_imported_buildings.luau").read_text(encoding="utf-8")
    check("texturedCount ~= meshCount" in installer,
          "Studio installer accepts partially untextured building imports", failures)
    vegetation_manager_path = ROOT / "src/server/World/VegetationManager.luau"
    check(vegetation_manager_path.exists(), "VegetationManager is missing", failures)
    vegetation_manager = vegetation_manager_path.read_text(encoding="utf-8") if vegetation_manager_path.exists() else ""
    check("ServerStorage" in vegetation_manager and "Vegetation" in vegetation_manager,
          "VegetationManager does not use imported vegetation models", failures)
    check("Instance.new(\"Part\")" not in vegetation_manager,
          "VegetationManager creates placeholder tree geometry", failures)
    check("VegetationManager.start" in (bootstrap_path.read_text(encoding="utf-8") if bootstrap_path.exists() else ""),
          "WorldBootstrap does not start vegetation placement", failures)
    for name in ("Pine_Tall", "Pine_Young", "Birch_Mature", "Alder_Willow", "Broadleaf_Mixed"):
        folder = ROOT / "assets/Vegetation" / name
        check((folder / f"{name}.blend").is_file(), f"missing vegetation Blender source: {name}", failures)
        check((folder / f"{name}.fbx").is_file(), f"missing vegetation FBX: {name}", failures)
        check((folder / f"{name}_Diffuse.png").is_file(), f"missing vegetation diffuse: {name}", failures)
    check('WorldBuilderFixed.build' not in init and 'TerrainPass.build' not in init,
          "startup calls a legacy world generator", failures)
    for name in ("Farmhouse_Timber", "House_Brick", "Apartment_Soviet", "Shop_Village",
                 "Workshop_Garage", "Barn_Agricultural", "House_Abandoned"):
        folder = ROOT / "assets/Buildings" / name
        check((folder / f"{name}.fbx").is_file(), f"missing Blender FBX: {name}", failures)
        check((folder / f"{name}_Diffuse.png").is_file(), f"missing building diffuse: {name}", failures)
        check(name in catalog, f"catalog entry missing: {name}", failures)

    if failures:
        print("WORLD PIPELINE VERIFICATION FAILED:")
        for failure in failures:
            print(f" - {failure}")
        return 1
    print("World pipeline safeguards passed.")
    return 0


if __name__ == "__main__":
    sys.exit(run())
