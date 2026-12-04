"""Re-import and validate every generated roster and refined Delta FBX."""
import bpy, json, os, sys
from mathutils import Vector

ROOT=os.path.abspath(os.path.join(os.path.dirname(__file__),".."))
manifest_path=os.path.join(ROOT,"starter_roster_manifest.json")
if not os.path.isfile(manifest_path): raise SystemExit("Missing starter_roster_manifest.json; build the assets first.")
with open(manifest_path,encoding="utf-8") as f: manifest=json.load(f)
errors=[]
for item in manifest:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    path=os.path.join(ROOT,item["folder"],item["folder"]+".fbx")
    if not os.path.isfile(path):
        errors.append(item["folder"]+": missing FBX")
        continue
    bpy.ops.import_scene.fbx(filepath=path, use_image_search=False)
    meshes=[o for o in bpy.context.scene.objects if o.type=="MESH"]
    materials={m.name for o in meshes for m in o.data.materials}
    face_counts=[len(o.data.polygons) for o in meshes]
    bounds=[o.matrix_world@Vector(c) for o in meshes for c in o.bound_box]
    actual=[max(v[i] for v in bounds)-min(v[i] for v in bounds) for i in range(3)] if bounds else [0,0,0]
    target=item["expected_import_extent_studs"]
    expected=target
    if len(meshes)!=item["export_mesh_objects"]: errors.append(f'{item["folder"]}: mesh count {len(meshes)} != {item["export_mesh_objects"]}')
    if not materials: errors.append(item["folder"]+": no embedded materials")
    if any(v<=0 for v in actual): errors.append(item["folder"]+": zero/non-positive bounds")
    if any(abs(a-e)>.20 for a,e in zip(actual,expected)): errors.append(f'{item["folder"]}: bounds {[round(v,2) for v in actual]} != expected {[round(v,2) for v in expected]}')
    tris=[]
    for o in meshes:
        o.data.calc_loop_triangles(); tris.append(len(o.data.loop_triangles))
    if any(t>20000 for t in tris): errors.append(item["folder"]+f": assembly triangle counts {tris} exceed 20,000")
    if sum(tris)>60000: errors.append(item["folder"]+f": total triangle budget {sum(tris)} exceeds 60,000")
    print(f'{item["folder"]}: meshes={len(meshes)} triangles={sum(tris)} materials={len(materials)} Blender-import bounds={[round(v,2) for v in actual]} expected={[round(v,2) for v in expected]} studs')
if errors:
    print("VALIDATION FAILED")
    for error in errors: print(" -",error)
    raise SystemExit(1)
print(f"VALIDATION PASSED: {len(manifest)} FBX assets re-imported with named assembly counts, materials, budgets, and scale bounds.")
