"""
verify_project_milestone.py
Automated verification tool for Soviet Bike Day:
- Priority 1: Pamiškė Map v0.3 Audit & Road Network
- Priority 2: 50cc Delta Moped 3D Assets (Blender .blend & FBXs)
- Priority 3: 7 Original Pamiškė Buildings (.blend, FBX, Catalog & Manager)
- Priority 4: Roblox Luau Integration & Rojo Build
"""

import os
import sys
import csv
import json
import subprocess
import shutil
import tempfile
import re

def run():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    if hasattr(sys.stderr, "reconfigure"):
        sys.stderr.reconfigure(encoding="utf-8", errors="replace")
    print("=" * 65)
    print(" SOVIET BIKE DAY — FULL VERIFICATION AUDIT ")
    print("=" * 65)
    errors = []

    # 1. Pamiškė Map Package Audit
    print("\n[1/6] Auditing Pamiškė v0.3 Map Package...")
    ref_dir = "assets/Reference/Pamiske_Map_v0.3"
    expected_files = [
        "ASSET_BIBLE.md",
        "IMPORT_AND_BUILD_GUIDE.md",
        "Pamiske_Heightmap_2560.png",
        "Pamiske_Regional_Layout.png",
        "Pamiske_Road_Centerlines.csv",
        "Pamiske_Shaded_Relief.png",
        "Pamiske_Terrain_Contours.png",
        "Pamiske_World_Plan.json",
        "README.md",
    ]
    for ef in expected_files:
        p = os.path.join(ref_dir, ef)
        if not os.path.exists(p):
            errors.append(f"Missing map package file: {p}")
        else:
            sz = os.path.getsize(p)
            print(f"  ✓ {ef:30s} ({sz:10,d} bytes)")

    # Audit CSV roads
    csv_p = os.path.join(ref_dir, "Pamiske_Road_Centerlines.csv")
    with open(csv_p, 'r', encoding='utf-8') as f:
        csv_rows = list(csv.DictReader(f))
    roads = {}
    for r in csv_rows:
        rid = r['road_id']
        roads.setdefault(rid, []).append(r)
    print(f"  ✓ Road Centerlines CSV: {len(csv_rows)} rows across {len(roads)} distinct roads (R1-R15).")

    # 2. Road Network Luau Implementation
    print("\n[2/6] Auditing Luau Road Network Data & Tooling...")
    luau_road_path = "src/shared/World/RoadNetworkData.luau"
    if not os.path.exists(luau_road_path):
        errors.append(f"Missing Luau road data: {luau_road_path}")
    else:
        with open(luau_road_path, 'r', encoding='utf-8') as f:
            content = f.read()
        for rid in roads.keys():
            if f'["{rid}"]' not in content:
                errors.append(f"Road {rid} missing from RoadNetworkData.luau")
        print(f"  ✓ RoadNetworkData.luau verified: all 15 roads embedded.")

    road_gen_path = "src/server/World/RoadGenerator.luau"
    if not os.path.exists(road_gen_path):
        errors.append(f"Missing RoadGenerator: {road_gen_path}")
    else:
        print(f"  ✓ RoadGenerator.luau verified ({os.path.getsize(road_gen_path):,} bytes)")

    # 3. 50cc Delta Moped 3D Assets Audit
    print("\n[3/6] Auditing Delta Moped 3D Assets (Blender .blend & FBX)...")
    moped_dir = "assets/Vehicles/Moped_Delta"
    blend_file = os.path.join(moped_dir, "Moped_Delta.blend")
    full_fbx = os.path.join(moped_dir, "Moped_Delta.fbx")

    if not os.path.exists(blend_file):
        errors.append(f"Missing .blend source: {blend_file}")
    else:
        print(f"  ✓ Blender Source: {blend_file} ({os.path.getsize(blend_file):,} bytes)")

    if not os.path.exists(full_fbx):
        errors.append(f"Missing main FBX: {full_fbx}")
    else:
        print(f"  ✓ Main Roblox FBX: {full_fbx} ({os.path.getsize(full_fbx):,} bytes)")

    # 4. 7 Original Buildings Audit
    print("\n[4/6] Auditing Original Pamiškė Buildings (.blend & FBX)...")
    building_list = [
        ("Farmhouse_Timber", "Lithuanian rural wooden farmhouse"),
        ("House_Brick", "Brick countryside house / Alytnamis"),
        ("Apartment_Soviet", "Soviet-era 3-storey apartment block"),
        ("Shop_Village", "Village grocery store 'PARDUOTUVĖ'"),
        ("Workshop_Garage", "Rural repair workshop and garage"),
        ("Barn_Agricultural", "Wooden agricultural barn / kluonas"),
        ("House_Abandoned", "Abandoned farmhouse with collapsed roof"),
    ]
    for b_id, b_desc in building_list:
        b_dir = os.path.join("assets/Buildings", b_id)
        b_blend = os.path.join(b_dir, f"{b_id}.blend")
        b_fbx = os.path.join(b_dir, f"{b_id}.fbx")

        if not os.path.exists(b_blend):
            errors.append(f"Missing {b_id}.blend in {b_dir}")
        elif not os.path.exists(b_fbx):
            errors.append(f"Missing {b_id}.fbx in {b_dir}")
        else:
            blend_sz = os.path.getsize(b_blend)
            fbx_sz = os.path.getsize(b_fbx)
            print(f"  ✓ {b_id:20s} | .blend={blend_sz:7,d} B | .fbx={fbx_sz:7,d} B | {b_desc}")

    # Check building catalog & layout Luau modules
    cat_path = "src/shared/Environment/BuildingCatalog.luau"
    layout_path = "src/shared/Environment/SettlementLayout.luau"
    mgr_path = "src/server/World/BuildingManager.luau"
    for bp in [cat_path, layout_path, mgr_path]:
        if not os.path.exists(bp):
            errors.append(f"Missing building Luau module: {bp}")
        else:
            print(f"  ✓ {os.path.basename(bp):25s} ({os.path.getsize(bp):,} bytes)")

    # 5. World pipeline and Blender export safeguards
    print("\n[5/6] Checking the authoritative world pipeline and Blender exports...")
    child_environment = os.environ.copy()
    child_environment["PYTHONIOENCODING"] = "utf-8"
    for command in ([sys.executable, "scripts/verify_world_pipeline.py"],
                    [sys.executable, "scripts/verify_settlement_clearance.py"],
                    [sys.executable, "scripts/audit_all_buildings_fbx.py"]):
        res = subprocess.run(command, capture_output=True, text=True, encoding="utf-8", env=child_environment)
        if res.returncode != 0:
            errors.append(f"{' '.join(command)} failed: {res.stdout}\n{res.stderr}")
        else:
            print(res.stdout.rstrip())

    # 6. Roblox Rojo project build
    print("\n[6/6] Executing Rojo project compilation...")
    def resolve_rojo():
        override = os.environ.get("ROJO_BIN")
        if override and os.path.isfile(override):
            return override
        rokit_toml = open("rokit.toml", "r", encoding="utf-8").read()
        version_match = re.search(r'rojo-rbx/rojo@([0-9.]+)', rokit_toml)
        rokit_home = os.environ.get("ROKIT_HOME") or os.path.join(os.path.expanduser("~"), ".rokit")
        if version_match:
            version = version_match.group(1)
            executable = "rojo.exe" if os.name == "nt" else "rojo"
            managed = os.path.join(rokit_home, "tool-storage", "rojo-rbx", "rojo", version, executable)
            if os.path.isfile(managed):
                return managed
        return shutil.which("rojo")

    rojo = resolve_rojo()
    if not rojo:
        errors.append("Could not find Rojo; install the version pinned in rokit.toml or set ROJO_BIN.")
    else:
        with tempfile.TemporaryDirectory(prefix="sbd-rojo-") as temp_dir:
            place_file = os.path.join(temp_dir, "SovietBikeDay_Verify.rbxlx")
            res = subprocess.run([rojo, "build", "-o", place_file], capture_output=True, text=True)
            if res.returncode != 0:
                errors.append(f"Rojo build failed: {res.stderr}")
            else:
                place_sz = os.path.getsize(place_file)
                print(f"  ✓ Rojo project build succeeded! Generated place ({place_sz:,} bytes)")

    print("\n" + "=" * 65)
    if errors:
        print(f"VERIFICATION FAILED WITH {len(errors)} ERRORS:")
        for e in errors:
            print(f"  ✗ {e}")
        sys.exit(1)
    else:
        print("ALL AUDITS AND VERIFICATIONS PASSED SUCCESSFULLY!")
        print("=" * 65)

if __name__ == '__main__':
    run()
