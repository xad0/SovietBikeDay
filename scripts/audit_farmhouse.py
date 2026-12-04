import struct
import zlib
import subprocess
import os

fbx_path = 'assets/Buildings/Farmhouse_Timber/Farmhouse_Timber.fbx'

# 1. Inspect raw binary FBX vertex buffer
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

print('\n=== RAW FBX VERTEX BUFFER AUDIT ===')
print(f'Vertex count: {len(xs)}')
print(f'X bounds (Width):  min={min(xs):7.2f}, max={max(xs):7.2f} -> Span = {max(xs)-min(xs):.2f} studs')
print(f'Y bounds (Height): min={min(ys):7.2f}, max={max(ys):7.2f} -> Span = {max(ys)-min(ys):.2f} studs')
print(f'Z bounds (Depth):  min={min(zs):7.2f}, max={max(zs):7.2f} -> Span = {max(zs)-min(zs):.2f} studs')

print(f'Foundation Base Y: {min(ys):.2f} studs (Expected: 0.00 studs)')
print(f'Front Porch Z:     {min(zs):.2f} studs (Expected: -28.00 studs)')

blender_code = '''
import bpy
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=r"''' + os.path.abspath(fbx_path) + '''")
o = bpy.data.objects[0]
print("Re-imported Object:", o.name)
print(f"  Dimensions: ({o.dimensions.x:.2f}, {o.dimensions.y:.2f}, {o.dimensions.z:.2f})")
print(f"  Scale: {list(o.scale)}")
print(f"  Rotation Euler: {list(o.rotation_euler)}")
print(f"  Color attributes: {len(o.data.color_attributes)}")
print(f"  UV layers: {len(o.data.uv_layers)}")
print(f"  Materials: {[m.name for m in o.data.materials]}")
'''

cmd = [
    r'C:\Program Files\Blender Foundation\Blender 5.2\blender.exe',
    '--background', '--python-expr', blender_code
]
res = subprocess.run(cmd, capture_output=True, text=True)
for l in res.stdout.splitlines():
    if any(k in l for k in ['Re-imported', 'Dimensions:', 'Scale:', 'Rotation Euler:', 'Color attributes:', 'UV layers:', 'Materials:']):
        print('✓ ' + l)
print('===================================\n')
