"""Reimport and validate vegetation FBX scale, ground pivot, attributes, and textures."""

import json
import os
import struct
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
BLENDER = r"C:\Program Files\Blender Foundation\Blender 5.2\blender.exe"
NAMES = ("Pine_Tall", "Pine_Young", "Birch_Mature", "Alder_Willow", "Broadleaf_Mixed")


def png_size(path):
    with open(path, "rb") as image:
        header = image.read(24)
    if len(header) != 24 or header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError(f"Invalid PNG: {path}")
    return struct.unpack(">II", header[16:24])


def reimport_fbx(path):
    path_literal = json.dumps(path)
    expression = f'''
import bpy, json
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath={path_literal})
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
if len(meshes) != 1:
    raise RuntimeError("expected one imported mesh, got {{}}".format(len(meshes)))
obj = meshes[0]
mesh = obj.data
coords = [obj.matrix_world @ v.co for v in mesh.vertices]
mesh.calc_loop_triangles()
images = [i for i in bpy.data.images if i.source == "FILE"]
print("VEGETATION_AUDIT " + json.dumps({{
    "objects": len(meshes), "vertices": len(mesh.vertices), "faces": len(mesh.polygons),
    "triangles": len(mesh.loop_triangles), "uv": len(mesh.uv_layers),
    "colors": len(mesh.color_attributes), "minY": min(v.y for v in coords),
    "maxY": max(v.y for v in coords), "width": max(v.x for v in coords)-min(v.x for v in coords),
    "depth": max(v.z for v in coords)-min(v.z for v in coords), "images": len(images),
    "rotation": list(obj.rotation_euler), "scale": list(obj.scale)
}}))
'''
    result = subprocess.run([BLENDER, "--background", "--python-expr", expression],
                            capture_output=True, text=True, encoding="utf-8", errors="replace")
    if result.returncode:
        raise RuntimeError(result.stderr or result.stdout)
    marker = next((line[len("VEGETATION_AUDIT "):] for line in result.stdout.splitlines()
                   if line.startswith("VEGETATION_AUDIT ")), None)
    if marker is None:
        raise RuntimeError(f"Blender audit marker missing for {path}:\n{result.stdout}\n{result.stderr}")
    return json.loads(marker)


def run():
    if not os.path.isfile(BLENDER):
        raise FileNotFoundError(f"Blender not found: {BLENDER}")
    failures = []
    for name in NAMES:
        folder = os.path.join(ROOT, "assets", "Vegetation", name)
        fbx = os.path.join(folder, name + ".fbx")
        blend = os.path.join(folder, name + ".blend")
        png = os.path.join(folder, name + "_Diffuse.png")
        for path in (fbx, blend, png):
            if not os.path.isfile(path):
                failures.append(f"{name}: missing {os.path.basename(path)}")
        if any(not os.path.isfile(path) for path in (fbx, blend, png)):
            continue
        width_px, height_px = png_size(png)
        audit = reimport_fbx(fbx)
        valid = (
            audit["objects"] == 1 and audit["uv"] >= 1 and audit["colors"] >= 1
            and audit["images"] >= 1 and audit["triangles"] <= 6000
            and -0.01 <= audit["minY"] <= 0.01 and 0 < audit["maxY"] < 40
            and max(audit["width"], audit["depth"]) < 20
            and max(abs(v) for v in audit["rotation"]) < 0.001
            and max(abs(v - 1.0) for v in audit["scale"]) < 0.001
            and width_px == 512 and height_px == 512
        )
        status = "PASS" if valid else "FAIL"
        print("{} {:18s} {} verts={} faces={} tris={} dims=({:.2f},{:.2f},{:.2f}) baseY={:.5f} UV={} color={} linkedImages={} PNG={}x{}".format(
            status, name, "one MeshPart source", audit["vertices"], audit["faces"], audit["triangles"],
            audit["width"], audit["maxY"]-audit["minY"], audit["depth"], audit["minY"],
            audit["uv"], audit["colors"], audit["images"], width_px, height_px))
        if not valid:
            failures.append(f"{name}: exported FBX failed one or more geometry/texture checks")
    if failures:
        for failure in failures:
            print("ERROR:", failure)
        return 1
    print("All five vegetation FBXs passed Blender reimport and atlas checks.")
    return 0


if __name__ == "__main__":
    sys.exit(run())
