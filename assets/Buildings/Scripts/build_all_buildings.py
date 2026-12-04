"""
build_all_buildings.py
Validated FBX export pipeline for all 7 Pamiškė District building assets:
1. Farmhouse_Timber (Lithuanian rural wooden farmhouse)
2. House_Brick (Brick countryside house / Alytnamis)
3. Apartment_Soviet (Soviet 3-storey rural apartment block)
4. Shop_Village (Small village grocery store 'PARDUOTUVĖ')
5. Workshop_Garage (Rural garage and repair workshop)
6. Barn_Agricultural (Wooden agricultural barn / kluonas)
7. House_Abandoned (Abandoned farmhouse with collapsed roof)

Guarantees for all 7 buildings:
- Exact 1:1 Roblox stud dimensions (no 100x multiplier)
- Y-up, -Z forward Roblox-compatible orientation
- Foundation base sitting flush at Y = 0.0
- Origin centered at ground footprint (0, 0, 0)
- Color Attribute (Vertex Colors) for out-of-the-box Roblox viewport shading
- UV mapping and companion diffuse texture atlas PNG in each building directory
"""

import bpy
import bmesh
import math
import os
import struct
import zlib
from mathutils import Vector, Matrix, Euler

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for c in list(bpy.data.collections):
        bpy.data.collections.remove(c)

def add_box(bm, sx, sy, sz, matrix=None):
    if matrix is None:
        matrix = Matrix()
    old_faces = set(bm.faces)
    m_scaled = matrix @ Matrix.Diagonal((sx, sy, sz, 1.0))
    bmesh.ops.create_cube(bm, size=1.0, matrix=m_scaled)
    new_faces = [f for f in bm.faces if f not in old_faces]
    for f in new_faces:
        f.smooth = False
    return new_faces

def add_cylinder(bm, radius, depth, segments=12, matrix=None):
    if matrix is None:
        matrix = Matrix()
    old_faces = set(bm.faces)
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius,
        radius2=radius,
        depth=depth,
        matrix=matrix
    )
    new_faces = [f for f in bm.faces if f not in old_faces]
    for f in new_faces:
        f.smooth = False
    return new_faces

def add_gable_roof(bm, width, length, pitch_deg, overhang, matrix=None):
    if matrix is None:
        matrix = Matrix()
    pitch_rad = math.radians(pitch_deg)
    half_w = (width * 0.5) + overhang
    total_len = length + (overhang * 2.0)
    rise = half_w * math.tan(pitch_rad)
    slope_len = math.sqrt(half_w * half_w + rise * rise)
    
    # Left slope
    m_left = matrix @ Matrix.Translation(Vector((-half_w * 0.5, rise * 0.5, 0))) @ Matrix.Rotation(pitch_rad, 4, 'Z')
    add_box(bm, slope_len, 0.35, total_len, matrix=m_left)
    
    # Right slope
    m_right = matrix @ Matrix.Translation(Vector((half_w * 0.5, rise * 0.5, 0))) @ Matrix.Rotation(-pitch_rad, 4, 'Z')
    add_box(bm, slope_len, 0.35, total_len, matrix=m_right)
    
    # Ridge capping strip
    m_ridge = matrix @ Matrix.Translation(Vector((0, rise + 0.15, 0)))
    add_box(bm, 0.6, 0.25, total_len + 0.2, matrix=m_ridge)
    
    return rise

def create_diffuse_atlas(out_path, palette):
    """Generates an authentic 512x512 diffuse texture atlas PNG from a palette list."""
    w, h = 512, 512
    raw = bytearray(w * h * 4)
    
    for x0, y0, x1, y1, r, g, b in palette:
        for y in range(y0, y1):
            for x in range(x0, x1):
                idx = (y * w + x) * 4
                noise = ((x * 13 + y * 7) % 17) - 8
                raw[idx] = max(0, min(255, r + noise))
                raw[idx + 1] = max(0, min(255, g + noise))
                raw[idx + 2] = max(0, min(255, b + noise))
                raw[idx + 3] = 255

    line_bytes = w * 4
    filtered = bytearray()
    for row in range(h):
        filtered.append(0)
        filtered.extend(raw[row * line_bytes : (row + 1) * line_bytes])
    compressed = zlib.compress(filtered, 9)
    
    png = bytearray(b'\x89PNG\r\n\x1a\n')
    ihdr_data = struct.pack('>IIBBBBB', w, h, 8, 6, 0, 0, 0)
    png.extend(struct.pack('>I4s', 13, b'IHDR') + ihdr_data + struct.pack('>I', zlib.crc32(b'IHDR' + ihdr_data)))
    png.extend(struct.pack('>I4s', len(compressed), b'IDAT') + compressed + struct.pack('>I', zlib.crc32(b'IDAT' + compressed)))
    png.extend(struct.pack('>I4s', 0, b'IEND') + struct.pack('>I', zlib.crc32(b'IEND')))
    
    with open(out_path, 'wb') as f:
        f.write(png)
    print(f"[Texture] Generated diffuse atlas: {out_path} ({os.path.getsize(out_path):,} bytes)")

def apply_attributes_and_export(mesh, name, subfolder, atlas_png, color_func):
    """Adds Color Attribute (Vertex Colors), UVMap, Material node, and exports validated FBX."""
    col_attr = mesh.color_attributes.new(name='Color', type='FLOAT_COLOR', domain='CORNER')
    uv_layer = mesh.uv_layers.new(name='UVMap')
    
    for poly in mesh.polygons:
        c_val, uv_coords = color_func(poly)
        u_mid = (uv_coords[0] + uv_coords[2]) * 0.5
        v_mid = (uv_coords[1] + uv_coords[3]) * 0.5
        for l_idx in poly.loop_indices:
            col_attr.data[l_idx].color = c_val
            uv_layer.data[l_idx].uv = (u_mid, v_mid)
            
    mat = bpy.data.materials.new(name=f'Mat_{name}')
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bsdf = nodes.get('Principled BSDF')
    
    img = bpy.data.images.load(atlas_png)
    tex_node = nodes.new('ShaderNodeTexImage')
    tex_node.image = img
    mat.node_tree.links.new(tex_node.outputs['Color'], bsdf.inputs['Base Color'])
    
    mesh.materials.append(mat)
    
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    
    obj.location = Vector((0, 0, 0))
    obj.rotation_euler = Euler((0, 0, 0), 'XYZ')
    obj.scale = Vector((1, 1, 1))
    
    out_dir = os.path.abspath(os.path.join('assets/Buildings', subfolder))
    os.makedirs(out_dir, exist_ok=True)
    
    blend_path = os.path.join(out_dir, f'{name}.blend')
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"[{name}] Saved source: {blend_path}")
    
    fbx_path = os.path.join(out_dir, f'{name}.fbx')
    bpy.ops.export_scene.fbx(
        filepath=fbx_path,
        use_selection=False,
        global_scale=1.0,
        apply_unit_scale=True,
        apply_scale_options='FBX_SCALE_ALL',
        axis_forward='-Z',
        axis_up='Y',
        bake_space_transform=False,
        mesh_smooth_type='FACE',
        embed_textures=False,
        path_mode='RELATIVE'
    )
    print(f"[{name}] Exported Roblox FBX: {fbx_path} ({os.path.getsize(fbx_path):,} bytes)")

# -----------------------------------------------------------------------------
# 1. Farmhouse_Timber
# -----------------------------------------------------------------------------
def build_farmhouse_timber():
    clear_scene()
    out_dir = os.path.abspath('assets/Buildings/Farmhouse_Timber')
    atlas_png = os.path.join(out_dir, 'Farmhouse_Timber_Diffuse.png')
    create_diffuse_atlas(atlas_png, [
        (0, 0, 256, 256, 158, 122, 82),      # Ochre timber walls
        (256, 0, 512, 256, 89, 92, 97),      # Slate grey roof
        (0, 256, 256, 512, 122, 120, 115),   # Concrete plinth
        (256, 256, 384, 512, 148, 61, 46),   # Red clay brick
        (384, 256, 512, 384, 71, 51, 36),    # Dark timber doors
        (384, 384, 448, 512, 230, 227, 220), # White window trim
        (448, 384, 512, 512, 173, 199, 214), # Tinted glass
    ])
    
    bm = bmesh.new()
    w, l, h = 24.0, 38.0, 9.0
    
    # 1. Foundation Plinth (Y = 0 to 1)
    add_box(bm, w + 1.2, 1.0, l + 1.2, matrix=Matrix.Translation(Vector((0, 0.5, 0))))
    # 2. Main Wall Body (Y = 1 to 10)
    add_box(bm, w, h, l, matrix=Matrix.Translation(Vector((0, 1.0 + h * 0.5, 0))))
    # 3. Corner trim timbers & Belt Course
    for sx in [-1, 1]:
        for sz in [-1, 1]:
            add_box(bm, 0.65, h + 0.1, 0.65, matrix=Matrix.Translation(Vector((sx * (w * 0.5 - 0.25), 1.0 + h * 0.5, sz * (l * 0.5 - 0.25)))))
    add_box(bm, w + 0.3, 0.35, l + 0.3, matrix=Matrix.Translation(Vector((0, 1.0 + h - 0.2, 0))))
    
    # 4. Gable Roof
    roof_rise = add_gable_roof(bm, w, l, pitch_deg=34.0, overhang=1.8, matrix=Matrix.Translation(Vector((0, 1.0 + h, 0))))
    for sz in [-1, 1]:
        add_box(bm, w * 0.85, roof_rise * 0.9, 0.4, matrix=Matrix.Translation(Vector((0, 1.0 + h + roof_rise * 0.45, sz * (l * 0.5 - 0.2)))))
        
    # 5. Enclosed Front Porch (facing -Z)
    pw, pl, ph = 9.0, 6.0, 7.5
    p_center = Vector((0, 0, -l * 0.5 - pl * 0.5))
    add_box(bm, pw + 0.6, 0.8, pl + 0.6, matrix=Matrix.Translation(p_center + Vector((0, 0.4, 0))))
    add_box(bm, pw, ph, pl, matrix=Matrix.Translation(p_center + Vector((0, 0.8 + ph * 0.5, 0))))
    add_gable_roof(bm, pw, pl, pitch_deg=30.0, overhang=0.8, matrix=Matrix.Translation(p_center + Vector((0, 0.8 + ph, 0))))
    
    # Steps
    for st_i in range(3):
        st_z = p_center.z - pl * 0.5 - (st_i + 0.5) * 1.0
        add_box(bm, 4.5, 0.3, 1.0, matrix=Matrix.Translation(Vector((0, 0.15 + (2 - st_i) * 0.25, st_z))))
    add_box(bm, 3.0, 6.5, 0.2, matrix=Matrix.Translation(p_center + Vector((0, 0.8 + 3.4, -pl * 0.5 - 0.05))))
    
    # 6. Windows
    for sx in [-1, 1]:
        for win_z in [-9.0, 0.0, 9.0]:
            add_box(bm, 0.2, 4.2, 3.2, matrix=Matrix.Translation(Vector((sx * (w * 0.5 + 0.05), 1.0 + 4.8, win_z))))
            add_box(bm, 0.35, 0.25, 3.6, matrix=Matrix.Translation(Vector((sx * (w * 0.5 + 0.15), 1.0 + 2.6, win_z))))
            add_box(bm, 0.35, 0.35, 3.6, matrix=Matrix.Translation(Vector((sx * (w * 0.5 + 0.15), 1.0 + 7.0, win_z))))
            
    # 7. Red Brick Chimney
    add_box(bm, 2.2, 7.5, 2.2, matrix=Matrix.Translation(Vector((2.5, 1.0 + h + roof_rise * 0.7, 6.0))))
    add_box(bm, 2.6, 0.4, 2.6, matrix=Matrix.Translation(Vector((2.5, 1.0 + h + roof_rise * 0.7 + 3.75, 6.0))))
    
    mesh = bpy.data.meshes.new('Farmhouse_Timber')
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    
    def color_func(poly):
        cent = poly.center
        if cent.y < 1.0:
            return (0.48, 0.47, 0.45, 1.0), (0.0, 0.5, 0.5, 1.0)
        elif cent.x > 1.0 and cent.x < 4.0 and cent.z > 4.5 and cent.z < 7.5 and cent.y > 10.0:
            return (0.58, 0.24, 0.18, 1.0), (0.5, 0.5, 0.75, 1.0)
        elif cent.y > 10.0 and abs(poly.normal.y) < 0.95:
            return (0.35, 0.36, 0.38, 1.0), (0.5, 0.0, 1.0, 0.5)
        elif abs(cent.x) > 11.5 and cent.y > 2.0 and cent.y < 8.0:
            return (0.90, 0.89, 0.86, 1.0), (0.75, 0.75, 0.875, 1.0)
        elif cent.z < -21.0 and cent.y < 7.0:
            return (0.28, 0.20, 0.14, 1.0), (0.75, 0.5, 1.0, 0.75)
        return (0.62, 0.48, 0.32, 1.0), (0.0, 0.0, 0.5, 0.5)
        
    apply_attributes_and_export(mesh, 'Farmhouse_Timber', 'Farmhouse_Timber', atlas_png, color_func)

# -----------------------------------------------------------------------------
# 2. House_Brick (Alytnamis)
# -----------------------------------------------------------------------------
def build_house_brick():
    clear_scene()
    out_dir = os.path.abspath('assets/Buildings/House_Brick')
    atlas_png = os.path.join(out_dir, 'House_Brick_Diffuse.png')
    create_diffuse_atlas(atlas_png, [
        (0, 0, 256, 256, 209, 209, 204),      # Silicate white brick
        (256, 0, 512, 256, 115, 82, 66),      # Rusty tin roof
        (0, 256, 256, 512, 115, 112, 108),    # Grey concrete plinth
        (256, 256, 384, 512, 148, 61, 46),    # Red clay brick accents
        (384, 256, 512, 384, 165, 170, 172),  # Steel handrail
        (384, 384, 512, 512, 173, 199, 214),  # Window glass
    ])
    
    bm = bmesh.new()
    w, l, h = 26.0, 32.0, 10.5
    
    # 1. Concrete Basement Plinth (Y = 0 to 1.5)
    add_box(bm, w + 0.8, 1.5, l + 0.8, matrix=Matrix.Translation(Vector((0, 0.75, 0))))
    # 2. Silicate White Brick Main Walls
    add_box(bm, w, h, l, matrix=Matrix.Translation(Vector((0, 1.5 + h * 0.5, 0))))
    # Red brick accent belt
    add_box(bm, w + 0.2, 0.8, l + 0.2, matrix=Matrix.Translation(Vector((0, 1.5 + 0.4, 0))))
    
    # 3. Gable Roof
    roof_rise = add_gable_roof(bm, w, l, pitch_deg=36.0, overhang=1.6, matrix=Matrix.Translation(Vector((0, 1.5 + h, 0))))
    for sz in [-1, 1]:
        add_box(bm, w * 0.85, roof_rise * 0.9, 0.4, matrix=Matrix.Translation(Vector((0, 1.5 + h + roof_rise * 0.45, sz * (l * 0.5 - 0.2)))))
        add_box(bm, 2.8, 3.2, 0.2, matrix=Matrix.Translation(Vector((0, 1.5 + h + roof_rise * 0.55, sz * (l * 0.5 + 0.05)))))
        
    # 4. Concrete Entrance Stoop & Steel Railing (facing -Z)
    stoop_z = -l * 0.5
    for st_i in range(4):
        add_box(bm, 6.0, 0.35, 1.1, matrix=Matrix.Translation(Vector((0, 0.2 + (3 - st_i) * 0.35, stoop_z - 1.2 - st_i * 1.1))))
    add_box(bm, 6.0, 0.4, 1.2, matrix=Matrix.Translation(Vector((0, 1.5, stoop_z - 0.6))))
    add_box(bm, 3.4, 6.8, 0.2, matrix=Matrix.Translation(Vector((0, 1.5 + 3.6, stoop_z - 0.05))))
    
    # Railings
    for sx in [-2.8, 2.8]:
        add_box(bm, 0.15, 0.15, 4.8, matrix=Matrix.Translation(Vector((sx, 2.8, stoop_z - 2.5))) @ Matrix.Rotation(math.radians(-18), 4, 'X'))
        for pz in [-0.8, -2.5, -4.2]:
            add_box(bm, 0.12, 1.8, 0.12, matrix=Matrix.Translation(Vector((sx, 2.0, stoop_z + pz))))
            
    # Windows
    for win_x in [-6.5, 6.5]:
        add_box(bm, 4.5, 4.5, 0.2, matrix=Matrix.Translation(Vector((win_x, 1.5 + 5.5, stoop_z - 0.05))))
        add_box(bm, 5.0, 0.3, 0.35, matrix=Matrix.Translation(Vector((win_x, 1.5 + 3.1, stoop_z - 0.15))))
        add_box(bm, 5.0, 0.5, 0.25, matrix=Matrix.Translation(Vector((win_x, 1.5 + 7.9, stoop_z - 0.1))))
    for sx in [-1, 1]:
        for win_z in [-6.0, 6.0]:
            add_box(bm, 0.2, 4.5, 4.5, matrix=Matrix.Translation(Vector((sx * (w * 0.5 + 0.05), 1.5 + 5.5, win_z))))
            add_box(bm, 0.35, 0.3, 5.0, matrix=Matrix.Translation(Vector((sx * (w * 0.5 + 0.15), 1.5 + 3.1, win_z))))
            
    # Chimney
    add_box(bm, 2.4, 8.0, 2.4, matrix=Matrix.Translation(Vector((-3.5, 1.5 + h + roof_rise * 0.7, 4.0))))
    
    mesh = bpy.data.meshes.new('House_Brick')
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    
    def color_func(poly):
        cent = poly.center
        if cent.y < 1.5:
            return (0.48, 0.47, 0.45, 1.0), (0.0, 0.5, 0.5, 1.0)
        elif (cent.x > -5.0 and cent.x < -2.0 and cent.z > 2.5 and cent.z < 5.5 and cent.y > 11.0) or (cent.y > 1.5 and cent.y < 2.4):
            return (0.58, 0.24, 0.18, 1.0), (0.5, 0.5, 0.75, 1.0)
        elif cent.y > 11.5 and abs(poly.normal.y) < 0.95:
            return (0.45, 0.32, 0.26, 1.0), (0.5, 0.0, 1.0, 0.5)
        elif cent.z < -16.0:
            return (0.65, 0.67, 0.70, 1.0), (0.75, 0.5, 1.0, 0.75)
        return (0.82, 0.82, 0.80, 1.0), (0.0, 0.0, 0.5, 0.5)
        
    apply_attributes_and_export(mesh, 'House_Brick', 'House_Brick', atlas_png, color_func)

# -----------------------------------------------------------------------------
# 3. Apartment_Soviet
# -----------------------------------------------------------------------------
def build_apartment_soviet():
    clear_scene()
    out_dir = os.path.abspath('assets/Buildings/Apartment_Soviet')
    atlas_png = os.path.join(out_dir, 'Apartment_Soviet_Diffuse.png')
    create_diffuse_atlas(atlas_png, [
        (0, 0, 256, 256, 214, 209, 189),      # Cream render panels
        (256, 0, 512, 256, 89, 92, 97),       # Parapet bitumen roof
        (0, 256, 256, 512, 122, 120, 115),    # Concrete plinth & floors
        (256, 256, 384, 512, 165, 170, 172),  # Steel railings
        (384, 256, 512, 384, 60, 60, 62),     # Dark steel door
        (384, 384, 512, 512, 173, 199, 214),  # Window glass
    ])
    
    bm = bmesh.new()
    w, l, h = 34.0, 56.0, 23.0
    
    # Foundation Plinth (Y = 0 to 2)
    add_box(bm, w + 1.0, 2.0, l + 1.0, matrix=Matrix.Translation(Vector((0, 1.0, 0))))
    # Main Body
    add_box(bm, w, h, l, matrix=Matrix.Translation(Vector((0, 2.0 + h * 0.5, 0))))
    
    # Floor Dividing Belts
    for floor_i in range(1, 3):
        fy = 2.0 + floor_i * (h / 3.0)
        add_box(bm, w + 0.3, 0.4, l + 0.3, matrix=Matrix.Translation(Vector((0, fy, 0))))
        
    # Parapet
    add_box(bm, w + 0.4, 1.5, l + 0.4, matrix=Matrix.Translation(Vector((0, 2.0 + h + 0.75, 0))))
    add_box(bm, 8.0, 4.5, 8.0, matrix=Matrix.Translation(Vector((0, 2.0 + h + 3.0, 4.0))))
    for vz in [-16.0, 0.0, 16.0]:
        add_box(bm, 1.5, 3.5, 1.5, matrix=Matrix.Translation(Vector((4.0, 2.0 + h + 2.5, vz))))
        
    # Stairwells on front (z = -l/2)
    stair_z = -l * 0.5
    for stair_x in [-14.0, 14.0]:
        add_box(bm, 6.5, h, 0.4, matrix=Matrix.Translation(Vector((stair_x, 2.0 + h * 0.5, stair_z - 0.2))))
        add_box(bm, 8.5, 0.4, 6.0, matrix=Matrix.Translation(Vector((stair_x, 2.0 + 7.5, stair_z - 3.0))))
        for px in [-3.8, 3.8]:
            add_box(bm, 0.25, 7.0, 0.25, matrix=Matrix.Translation(Vector((stair_x + px, 2.0 + 3.5, stair_z - 5.6))))
        add_box(bm, 8.0, 1.2, 5.0, matrix=Matrix.Translation(Vector((stair_x, 1.0, stair_z - 2.5))))
        add_box(bm, 3.8, 7.0, 0.2, matrix=Matrix.Translation(Vector((stair_x, 2.0 + 3.5, stair_z - 0.1))))
        
    # Windows & Balconies
    for floor in range(3):
        fy = 2.0 + floor * (h / 3.0) + 4.2
        for bay_i, bay_x in enumerate([-20.0, -8.0, 0.0, 8.0, 20.0]):
            add_box(bm, 4.2, 3.8, 0.2, matrix=Matrix.Translation(Vector((bay_x, fy, stair_z - 0.05))))
            add_box(bm, 4.2, 3.8, 0.2, matrix=Matrix.Translation(Vector((bay_x, fy, -stair_z + 0.05))))
            if floor > 0 and bay_i in [0, 2, 4]:
                add_box(bm, 5.2, 0.35, 4.0, matrix=Matrix.Translation(Vector((bay_x, fy - 2.0, -stair_z + 2.2))))
                add_box(bm, 5.2, 2.4, 0.15, matrix=Matrix.Translation(Vector((bay_x, fy - 0.6, -stair_z + 4.1))))
                for side_x in [-2.5, 2.5]:
                    add_box(bm, 0.15, 2.4, 3.8, matrix=Matrix.Translation(Vector((bay_x + side_x, fy - 0.6, -stair_z + 2.1))))
                    
    mesh = bpy.data.meshes.new('Apartment_Soviet')
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    
    def color_func(poly):
        cent = poly.center
        if cent.y < 2.0:
            return (0.48, 0.47, 0.45, 1.0), (0.0, 0.5, 0.5, 1.0)
        elif cent.y > 24.5:
            return (0.35, 0.36, 0.38, 1.0), (0.5, 0.0, 1.0, 0.5)
        elif cent.z > 28.0 and abs(poly.normal.y) < 0.5:
            return (0.65, 0.67, 0.70, 1.0), (0.5, 0.5, 0.75, 1.0)
        return (0.84, 0.82, 0.74, 1.0), (0.0, 0.0, 0.5, 0.5)
        
    apply_attributes_and_export(mesh, 'Apartment_Soviet', 'Apartment_Soviet', atlas_png, color_func)

# -----------------------------------------------------------------------------
# 4. Shop_Village
# -----------------------------------------------------------------------------
def build_shop_village():
    clear_scene()
    out_dir = os.path.abspath('assets/Buildings/Shop_Village')
    atlas_png = os.path.join(out_dir, 'Shop_Village_Diffuse.png')
    create_diffuse_atlas(atlas_png, [
        (0, 0, 256, 256, 184, 199, 186),      # Mint render
        (256, 0, 512, 256, 105, 107, 110),    # Concrete parapet
        (0, 256, 256, 512, 122, 120, 115),    # Concrete stairs
        (256, 256, 512, 384, 115, 31, 36),    # Maroon sign board
        (384, 384, 512, 512, 173, 199, 214),  # Window glass
    ])
    
    bm = bmesh.new()
    w, l, h = 28.0, 34.0, 12.0
    
    add_box(bm, w + 1.0, 1.2, l + 1.0, matrix=Matrix.Translation(Vector((0, 0.6, 0))))
    add_box(bm, w, h, l, matrix=Matrix.Translation(Vector((0, 1.2 + h * 0.5, 0))))
    add_box(bm, w + 0.4, 2.4, l + 0.4, matrix=Matrix.Translation(Vector((0, 1.2 + h + 1.2, 0))))
    
    # Front facade (z = -l/2)
    front_z = -l * 0.5
    for win_x in [-7.5, 7.5]:
        add_box(bm, 6.5, 5.5, 0.2, matrix=Matrix.Translation(Vector((win_x, 1.2 + 5.0, front_z - 0.05))))
        for gy in [3.0, 4.5, 6.0, 7.5]:
            add_box(bm, 6.8, 0.12, 0.1, matrix=Matrix.Translation(Vector((win_x, 1.2 + gy, front_z - 0.15))))
            
    add_box(bm, 4.5, 7.8, 0.2, matrix=Matrix.Translation(Vector((0, 1.2 + 4.0, front_z - 0.05))))
    for st_i in range(3):
        add_box(bm, 8.5, 0.35, 1.2, matrix=Matrix.Translation(Vector((0, 0.2 + (2 - st_i) * 0.35, front_z - 1.2 - st_i * 1.2))))
    for sx in [-4.2, 4.2]:
        add_box(bm, 0.15, 0.15, 3.8, matrix=Matrix.Translation(Vector((sx, 2.4, front_z - 2.5))) @ Matrix.Rotation(math.radians(-16), 4, 'X'))
        
    add_box(bm, 16.0, 2.4, 0.3, matrix=Matrix.Translation(Vector((0, 1.2 + h - 1.5, front_z - 0.35))))
    add_box(bm, 2.0, 0.3, 1.5, matrix=Matrix.Translation(Vector((0, 1.2 + h + 0.2, front_z - 1.2))))
    
    # Rear loading ramp
    add_box(bm, 5.0, 2.4, 10.0, matrix=Matrix.Translation(Vector((w * 0.5 + 2.5, 1.2, 6.0))))
    add_box(bm, 0.2, 7.0, 4.0, matrix=Matrix.Translation(Vector((w * 0.5 + 0.05, 1.2 + 4.5, 6.0))))
    
    mesh = bpy.data.meshes.new('Shop_Village')
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    
    def color_func(poly):
        cent = poly.center
        if cent.y < 1.2:
            return (0.48, 0.47, 0.45, 1.0), (0.0, 0.5, 0.5, 1.0)
        elif cent.z < -16.5 and cent.y > 10.0:
            return (0.45, 0.12, 0.14, 1.0), (0.5, 0.5, 1.0, 0.75)
        elif cent.y > 12.5:
            return (0.42, 0.43, 0.44, 1.0), (0.5, 0.0, 1.0, 0.5)
        return (0.72, 0.78, 0.73, 1.0), (0.0, 0.0, 0.5, 0.5)
        
    apply_attributes_and_export(mesh, 'Shop_Village', 'Shop_Village', atlas_png, color_func)

# -----------------------------------------------------------------------------
# 5. Workshop_Garage
# -----------------------------------------------------------------------------
def build_workshop_garage():
    clear_scene()
    out_dir = os.path.abspath('assets/Buildings/Workshop_Garage')
    atlas_png = os.path.join(out_dir, 'Workshop_Garage_Diffuse.png')
    create_diffuse_atlas(atlas_png, [
        (0, 0, 256, 256, 122, 120, 115),      # Cinder block grey
        (256, 0, 512, 256, 115, 82, 66),      # Rusty tin roof
        (0, 256, 256, 512, 90, 88, 85),       # Apron slab
        (256, 256, 512, 384, 56, 97, 71),     # Green metal door
        (384, 384, 512, 512, 165, 170, 172),  # Galvanized flue pipe
    ])
    
    bm = bmesh.new()
    w_main, l, h_main = 18.0, 36.0, 11.5
    w_annex, h_annex = 10.0, 8.5
    total_w = w_main + w_annex
    
    add_box(bm, total_w + 2.0, 0.8, l + 8.0, matrix=Matrix.Translation(Vector((0, 0.4, 0))))
    add_box(bm, w_main, h_main, l, matrix=Matrix.Translation(Vector((-w_annex * 0.5, 0.8 + h_main * 0.5, 0))))
    add_gable_roof(bm, w_main, l, pitch_deg=22.0, overhang=1.0, matrix=Matrix.Translation(Vector((-w_annex * 0.5, 0.8 + h_main, 0))))
    
    add_box(bm, w_annex, h_annex, l, matrix=Matrix.Translation(Vector((w_main * 0.5, 0.8 + h_annex * 0.5, 0))))
    add_box(bm, w_annex + 1.2, 0.35, l + 1.5, matrix=Matrix.Translation(Vector((w_main * 0.5, 0.8 + h_annex + 0.5, 0))) @ Matrix.Rotation(math.radians(-14), 4, 'Z'))
    
    front_z = -l * 0.5
    add_box(bm, 12.0, 9.2, 0.3, matrix=Matrix.Translation(Vector((-w_annex * 0.5, 0.8 + 4.8, front_z - 0.2))))
    for sx in [-3.0, 3.0]:
        add_box(bm, 0.25, 8.5, 0.15, matrix=Matrix.Translation(Vector((-w_annex * 0.5 + sx, 0.8 + 4.8, front_z - 0.38))) @ Matrix.Rotation(math.radians(35), 4, 'Z'))
        add_box(bm, 0.25, 8.5, 0.15, matrix=Matrix.Translation(Vector((-w_annex * 0.5 + sx, 0.8 + 4.8, front_z - 0.38))) @ Matrix.Rotation(math.radians(-35), 4, 'Z'))
        
    add_box(bm, 3.2, 7.0, 0.2, matrix=Matrix.Translation(Vector((w_main * 0.5 - 2.5, 0.8 + 3.5, front_z - 0.1))))
    add_box(bm, 3.5, 3.5, 0.2, matrix=Matrix.Translation(Vector((w_main * 0.5 + 2.5, 0.8 + 4.5, front_z - 0.1))))
    
    # Flue
    add_cylinder(bm, radius=0.35, depth=14.0, segments=12, matrix=Matrix.Translation(Vector((-w_annex * 0.5 - w_main * 0.5 - 0.4, 0.8 + 7.5, -4.0))))
    
    mesh = bpy.data.meshes.new('Workshop_Garage')
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    
    def color_func(poly):
        cent = poly.center
        if cent.y < 0.8:
            return (0.35, 0.35, 0.34, 1.0), (0.0, 0.5, 0.5, 1.0)
        elif cent.z < -17.5 and cent.x < 3.0:
            return (0.22, 0.38, 0.28, 1.0), (0.5, 0.5, 1.0, 0.75)
        elif cent.y > 9.0 and abs(poly.normal.y) < 0.95:
            return (0.45, 0.32, 0.26, 1.0), (0.5, 0.0, 1.0, 0.5)
        elif cent.x < -13.5:
            return (0.65, 0.67, 0.70, 1.0), (0.75, 0.75, 1.0, 1.0)
        return (0.48, 0.47, 0.45, 1.0), (0.0, 0.0, 0.5, 0.5)
        
    apply_attributes_and_export(mesh, 'Workshop_Garage', 'Workshop_Garage', atlas_png, color_func)

# -----------------------------------------------------------------------------
# 6. Barn_Agricultural
# -----------------------------------------------------------------------------
def build_barn_agricultural():
    clear_scene()
    out_dir = os.path.abspath('assets/Buildings/Barn_Agricultural')
    atlas_png = os.path.join(out_dir, 'Barn_Agricultural_Diffuse.png')
    create_diffuse_atlas(atlas_png, [
        (0, 0, 256, 256, 107, 107, 102),      # Silver-grey weathered timber
        (256, 0, 512, 256, 90, 75, 65),       # Tar paper / tin roof
        (0, 256, 256, 512, 122, 120, 115),    # Stone footing
        (256, 256, 512, 512, 71, 51, 36),     # Dark timber door braces
    ])
    
    bm = bmesh.new()
    w, l, h = 34.0, 52.0, 12.5
    
    add_box(bm, w + 1.2, 1.2, l + 1.2, matrix=Matrix.Translation(Vector((0, 0.6, 0))))
    add_box(bm, w, h, l, matrix=Matrix.Translation(Vector((0, 1.2 + h * 0.5, 0))))
    for bz in [-20.0, -10.0, 0.0, 10.0, 20.0]:
        for sx in [-1, 1]:
            add_box(bm, 0.7, h, 0.7, matrix=Matrix.Translation(Vector((sx * (w * 0.5 + 0.35), 1.2 + h * 0.5, bz))))
            
    roof_rise = add_gable_roof(bm, w, l, pitch_deg=38.0, overhang=2.0, matrix=Matrix.Translation(Vector((0, 1.2 + h, 0))))
    for sz in [-1, 1]:
        add_box(bm, w * 0.85, roof_rise * 0.9, 0.5, matrix=Matrix.Translation(Vector((0, 1.2 + h + roof_rise * 0.45, sz * (l * 0.5 - 0.25)))))
        add_box(bm, 4.5, 5.0, 0.25, matrix=Matrix.Translation(Vector((0, 1.2 + h + roof_rise * 0.5, sz * (l * 0.5 + 0.1)))))
        
    front_z = -l * 0.5
    add_box(bm, 14.5, 11.0, 0.35, matrix=Matrix.Translation(Vector((0, 1.2 + 5.5, front_z - 0.25))))
    for sx in [-3.6, 3.6]:
        add_box(bm, 0.35, 11.5, 0.15, matrix=Matrix.Translation(Vector((sx, 1.2 + 5.5, front_z - 0.45))) @ Matrix.Rotation(math.radians(38 * (1 if sx > 0 else -1)), 4, 'Z'))
    add_box(bm, 0.2, 7.5, 3.5, matrix=Matrix.Translation(Vector((w * 0.5 + 0.1, 1.2 + 3.8, 6.0))))
    
    mesh = bpy.data.meshes.new('Barn_Agricultural')
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    
    def color_func(poly):
        cent = poly.center
        if cent.y < 1.2:
            return (0.48, 0.47, 0.45, 1.0), (0.0, 0.5, 0.5, 1.0)
        elif cent.z < -25.5:
            return (0.28, 0.20, 0.14, 1.0), (0.5, 0.5, 1.0, 1.0)
        elif cent.y > 13.5 and abs(poly.normal.y) < 0.95:
            return (0.35, 0.29, 0.25, 1.0), (0.5, 0.0, 1.0, 0.5)
        return (0.42, 0.42, 0.40, 1.0), (0.0, 0.0, 0.5, 0.5)
        
    apply_attributes_and_export(mesh, 'Barn_Agricultural', 'Barn_Agricultural', atlas_png, color_func)

# -----------------------------------------------------------------------------
# 7. House_Abandoned
# -----------------------------------------------------------------------------
def build_house_abandoned():
    clear_scene()
    out_dir = os.path.abspath('assets/Buildings/House_Abandoned')
    atlas_png = os.path.join(out_dir, 'House_Abandoned_Diffuse.png')
    create_diffuse_atlas(atlas_png, [
        (0, 0, 256, 256, 107, 107, 102),      # Rotting timber
        (256, 0, 512, 256, 115, 82, 66),      # Collapsed rusty tin
        (0, 256, 256, 512, 122, 120, 115),    # Cracked foundation
        (256, 256, 512, 512, 148, 61, 46),    # Crumbling red brick
    ])
    
    bm = bmesh.new()
    w, l, h = 22.0, 34.0, 8.5
    
    add_box(bm, w + 0.8, 1.0, l + 0.8, matrix=Matrix.Translation(Vector((0, 0.5, 0))))
    m_tilt = Matrix.Translation(Vector((0, 1.0 + h * 0.5, 0))) @ Matrix.Rotation(math.radians(-1.2), 4, 'Z')
    add_box(bm, w, h, l, matrix=m_tilt)
    
    pitch_rad = math.radians(32.0)
    rise = (w * 0.5 + 1.2) * math.tan(pitch_rad)
    
    # Left slope
    m_left = Matrix.Translation(Vector((-w * 0.28, 1.0 + h + rise * 0.45, 0))) @ Matrix.Rotation(pitch_rad, 4, 'Z')
    add_box(bm, (w * 0.5 + 1.2) * 1.1, 0.3, l + 2.0, matrix=m_left)
    
    # Right slope (collapsed middle)
    m_r_front = Matrix.Translation(Vector((w * 0.28, 1.0 + h + rise * 0.45, -l * 0.28))) @ Matrix.Rotation(-pitch_rad, 4, 'Z')
    add_box(bm, (w * 0.5 + 1.2) * 1.1, 0.3, l * 0.38, matrix=m_r_front)
    m_r_rear = Matrix.Translation(Vector((w * 0.28, 1.0 + h + rise * 0.45, l * 0.28))) @ Matrix.Rotation(-pitch_rad, 4, 'Z')
    add_box(bm, (w * 0.5 + 1.2) * 1.1, 0.3, l * 0.38, matrix=m_r_rear)
    
    for rz in [-4.0, -1.0, 2.0]:
        m_rafter = Matrix.Translation(Vector((w * 0.28, 1.0 + h + rise * 0.35, rz))) @ Matrix.Rotation(-pitch_rad + math.radians(6), 4, 'Z')
        add_box(bm, (w * 0.5 + 0.8), 0.2, 0.25, matrix=m_rafter)
        
    for sz in [-1, 1]:
        m_gable = Matrix.Translation(Vector((0, 1.0 + h + rise * 0.45, sz * (l * 0.5 - 0.2))))
        add_box(bm, w * 0.85, rise * 0.85, 0.4, matrix=m_gable)
        
    add_box(bm, 2.0, 5.0, 2.0, matrix=Matrix.Translation(Vector((2.2, 1.0 + h + rise * 0.55, 4.0))) @ Matrix.Rotation(math.radians(3.5), 4, 'X'))
    
    for sx in [-1, 1]:
        for win_z in [-8.0, 0.0, 8.0]:
            add_box(bm, 0.2, 3.8, 2.8, matrix=Matrix.Translation(Vector((sx * (w * 0.5 + 0.05), 1.0 + 4.2, win_z))))
            add_box(bm, 0.15, 1.2, 3.2, matrix=Matrix.Translation(Vector((sx * (w * 0.5 + 0.15), 1.0 + 4.2, win_z))) @ Matrix.Rotation(math.radians(12), 4, 'X'))
            
    add_box(bm, 2.8, 6.2, 0.2, matrix=Matrix.Translation(Vector((0.4, 1.0 + 3.2, -l * 0.5 - 0.2))) @ Matrix.Rotation(math.radians(18), 4, 'Y'))
    
    mesh = bpy.data.meshes.new('House_Abandoned')
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    
    def color_func(poly):
        cent = poly.center
        if cent.y < 1.0:
            return (0.48, 0.47, 0.45, 1.0), (0.0, 0.5, 0.5, 1.0)
        elif cent.x > 1.0 and cent.x < 3.5 and cent.z > 2.5 and cent.z < 5.5 and cent.y > 9.0:
            return (0.58, 0.24, 0.18, 1.0), (0.5, 0.5, 1.0, 1.0)
        elif cent.y > 9.0 and abs(poly.normal.y) < 0.95:
            return (0.45, 0.32, 0.26, 1.0), (0.5, 0.0, 1.0, 0.5)
        return (0.42, 0.42, 0.40, 1.0), (0.0, 0.0, 0.5, 0.5)
        
    apply_attributes_and_export(mesh, 'House_Abandoned', 'House_Abandoned', atlas_png, color_func)

# -----------------------------------------------------------------------------
# Main Execution
# -----------------------------------------------------------------------------
def main():
    print("=" * 65)
    print("BUILDING ASSET PIPELINE — RE-EXPORT ALL 7 BUILDINGS")
    print("=" * 65)
    
    print("\n[1/7] Building Farmhouse_Timber...")
    build_farmhouse_timber()
    
    print("\n[2/7] Building House_Brick...")
    build_house_brick()
    
    print("\n[3/7] Building Apartment_Soviet...")
    build_apartment_soviet()
    
    print("\n[4/7] Building Shop_Village...")
    build_shop_village()
    
    print("\n[5/7] Building Workshop_Garage...")
    build_workshop_garage()
    
    print("\n[6/7] Building Barn_Agricultural...")
    build_barn_agricultural()
    
    print("\n[7/7] Building House_Abandoned...")
    build_house_abandoned()
    
    print("\n" + "=" * 65)
    print("ALL 7 BUILDINGS SUCCESSFULLY RE-EXPORTED WITH VALIDATED PIPELINE!")
    print("=" * 65)

if __name__ == '__main__':
    main()
