import struct
import zlib
import subprocess
import os

buildings = [
    ("Farmhouse_Timber", "Farmhouse_Timber"),
    ("House_Brick", "House_Brick"),
    ("Apartment_Soviet", "Apartment_Soviet"),
    ("Shop_Village", "Shop_Village"),
    ("Workshop_Garage", "Workshop_Garage"),
    ("Barn_Agricultural", "Barn_Agricultural"),
    ("House_Abandoned", "House_Abandoned"),
]

print("=" * 75)
print(" AUDITING ALL 7 RE-EXPORTED BUILDING FBX FILES (ROBLOX CONVENTION)")
print("=" * 75)

blender_exe = r"C:\Program Files\Blender Foundation\Blender 5.2\blender.exe"

all_passed = True

for b_name, b_dir in buildings:
    fbx_path = os.path.join("assets/Buildings", b_dir, f"{b_name}.fbx")
    png_path = os.path.join("assets/Buildings", b_dir, f"{b_name}_Diffuse.png")
    blend_path = os.path.join("assets/Buildings", b_dir, f"{b_name}.blend")

    # 1. Raw FBX Binary Buffer Inspection
    with open(fbx_path, 'rb') as f:
        buf = f.read()

    idx = buf.find(b'Vertices')
    arr_len, enc, comp_len = struct.unpack('<III', buf[idx+9:idx+21])
    raw = buf[idx+21:idx+21+comp_len]
    if enc == 1:
        raw = zlib.decompress(raw)
    floats = struct.unpack(f'<{arr_len}d', raw)
    xs = floats[0::3]
    ys = floats[1::3]
    zs = floats[2::3]

    span_x = max(xs) - min(xs)
    span_y = max(ys) - min(ys)
    span_z = max(zs) - min(zs)
    min_y = min(ys)

    # 2. Re-import into Blender to inspect attributes
    b_code = f'''
import bpy
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=r"{os.path.abspath(fbx_path)}")
o = bpy.data.objects[0]
print(f"REIMPORT: cols={{len(o.data.color_attributes)}} uvs={{len(o.data.uv_layers)}} rot={{list(o.rotation_euler)}} sca={{list(o.scale)}}")
'''
    res = subprocess.run([blender_exe, '--background', '--python-expr', b_code], capture_output=True, text=True)
    reimport_info = ""
    for line in res.stdout.splitlines():
        if line.startswith("REIMPORT:"):
            reimport_info = line[9:].strip()

    # Checks
    ok_base = abs(min_y) < 0.01
    ok_scale = (span_x < 100.0) and (span_y < 100.0) and (span_z < 100.0) # Not 100x oversized
    ok_png = os.path.exists(png_path) and os.path.getsize(png_path) > 1000

    status = "✓ PASS" if (ok_base and ok_scale and ok_png) else "✗ FAIL"
    if not (ok_base and ok_scale and ok_png):
        all_passed = False

    print(f"\n{b_name:20s} [{status}]")
    print(f"  Dimensions: Width(X)={span_x:5.1f} st, Height(Y)={span_y:5.1f} st, Depth(Z)={span_z:5.1f} st")
    print(f"  Base Y:     {min_y:5.2f} st (Ground flush)")
    print(f"  Texture:    {os.path.basename(png_path)} ({os.path.getsize(png_path):,} bytes)")
    print(f"  FBX Stats:  {reimport_info}")

print("\n" + "=" * 75)
if all_passed:
    print("ALL 7 BUILDINGS PASSED THE STRICT ROBLOX FBX PIPELINE AUDIT!")
else:
    print("SOME BUILDINGS FAILED THE AUDIT!")
print("=" * 75)
