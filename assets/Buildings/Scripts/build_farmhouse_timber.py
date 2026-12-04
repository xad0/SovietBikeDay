"""
build_farmhouse_timber.py
Validated FBX export pipeline for Farmhouse_Timber (Lithuanian Rural Timber Farmhouse).
Ensures:
- Exact 1:1 Roblox stud scale (no 100x multiplier)
- Y-up, -Z forward Roblox-compatible orientation
- Foundation base sitting flush at Y = 0.0
- Origin centered at ground footprint (0, 0, 0)
- Color Attribute (Vertex Colors) for out-of-the-box Roblox viewport shading
- UV mapping and companion diffuse texture atlas (Farmhouse_Timber_Diffuse.png)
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

def add_box_tagged(bm, sx, sy, sz, color_rgba, matrix=None):
    if matrix is None:
        matrix = Matrix()
    old_faces = set(bm.faces)
    m_scaled = matrix @ Matrix.Diagonal((sx, sy, sz, 1.0))
    bmesh.ops.create_cube(bm, size=1.0, matrix=m_scaled)
    new_faces = [f for f in bm.faces if f not in old_faces]
    for f in new_faces:
        f.smooth = False
    return new_faces

def add_gable_roof_tagged(bm, width, length, pitch_deg, overhang, color_rgba, matrix=None):
    if matrix is None:
        matrix = Matrix()
    pitch_rad = math.radians(pitch_deg)
    half_w = (width * 0.5) + overhang
    total_len = length + (overhang * 2.0)
    rise = half_w * math.tan(pitch_rad)
    slope_len = math.sqrt(half_w * half_w + rise * rise)
    
    # Left slope
    m_left = matrix @ Matrix.Translation(Vector((-half_w * 0.5, rise * 0.5, 0))) @ Matrix.Rotation(pitch_rad, 4, 'Z')
    add_box_tagged(bm, slope_len, 0.35, total_len, color_rgba, matrix=m_left)
        
    # Right slope
    m_right = matrix @ Matrix.Translation(Vector((half_w * 0.5, rise * 0.5, 0))) @ Matrix.Rotation(-pitch_rad, 4, 'Z')
    add_box_tagged(bm, slope_len, 0.35, total_len, color_rgba, matrix=m_right)
        
    # Ridge capping strip
    m_ridge = matrix @ Matrix.Translation(Vector((0, rise + 0.15, 0)))
    add_box_tagged(bm, 0.6, 0.25, total_len + 0.2, color_rgba, matrix=m_ridge)
        
    return rise

def create_diffuse_atlas(out_path):
    """Generates an authentic 512x512 diffuse texture atlas PNG for the timber farmhouse."""
    # Palette regions (each a 128x128 or 256x256 block):
    # (0,0): Weathered Ochre Wood Planks (0.62, 0.48, 0.32)
    # (256,0): Slate Grey Roof (0.35, 0.36, 0.38)
    # (0,256): Concrete Plinth (0.48, 0.47, 0.45)
    # (256,256): Red Clay Brick (0.58, 0.24, 0.18)
    # (384,384): White Trim (0.90, 0.89, 0.86)
    # (448,384): Window Glass (0.68, 0.78, 0.84)
    w, h = 512, 512
    raw = bytearray(w * h * 4)
    
    palette = [
        # x0, y0, x1, y1, R, G, B
        (0, 0, 256, 256, 158, 122, 82),      # Ochre timber walls
        (256, 0, 512, 256, 89, 92, 97),      # Slate grey roof
        (0, 256, 256, 512, 122, 120, 115),   # Concrete plinth
        (256, 256, 384, 512, 148, 61, 46),   # Red clay brick
        (384, 256, 512, 384, 71, 51, 36),    # Dark timber doors
        (384, 384, 448, 512, 230, 227, 220), # White window trim
        (448, 384, 512, 512, 173, 199, 214), # Tinted glass
    ]
    
    for x0, y0, x1, y1, r, g, b in palette:
        for y in range(y0, y1):
            for x in range(x0, x1):
                idx = (y * w + x) * 4
                # Subtle plank / grain modulation
                noise = ((x * 13 + y * 7) % 17) - 8
                raw[idx] = max(0, min(255, r + noise))
                raw[idx + 1] = max(0, min(255, g + noise))
                raw[idx + 2] = max(0, min(255, b + noise))
                raw[idx + 3] = 255

    # Write uncompressed PNG using zlib
    def make_png(width, height, rgba_data):
        line_bytes = width * 4
        filtered = bytearray()
        for row in range(height):
            filtered.append(0) # filter type 0
            filtered.extend(rgba_data[row * line_bytes : (row + 1) * line_bytes])
        compressed = zlib.compress(filtered, 9)
        
        png = bytearray(b'\x89PNG\r\n\x1a\n')
        # IHDR
        ihdr_data = struct.pack('>IIBBBBB', width, height, 8, 6, 0, 0, 0)
        png.extend(struct.pack('>I4s', 13, b'IHDR') + ihdr_data + struct.pack('>I', zlib.crc32(b'IHDR' + ihdr_data)))
        # IDAT
        png.extend(struct.pack('>I4s', len(compressed), b'IDAT') + compressed + struct.pack('>I', zlib.crc32(b'IDAT' + compressed)))
        # IEND
        png.extend(struct.pack('>I4s', 0, b'IEND') + struct.pack('>I', zlib.crc32(b'IEND')))
        return png

    with open(out_path, 'wb') as f:
        f.write(make_png(w, h, raw))
    print(f"[Texture] Generated diffuse atlas: {out_path} ({os.path.getsize(out_path):,} bytes)")

def build_farmhouse():
    clear_scene()
    
    out_dir = os.path.abspath('assets/Buildings/Farmhouse_Timber')
    os.makedirs(out_dir, exist_ok=True)
    atlas_png = os.path.join(out_dir, 'Farmhouse_Timber_Diffuse.png')
    create_diffuse_atlas(atlas_png)
    
    bm = bmesh.new()
    
    w, l, h = 24.0, 38.0, 9.0
    
    # Color definitions (RGBA):
    c_found = (0.48, 0.47, 0.45, 1.0) # Concrete plinth
    c_wall  = (0.62, 0.48, 0.32, 1.0) # Ochre timber
    c_trim  = (0.28, 0.20, 0.14, 1.0) # Dark timber
    c_roof  = (0.35, 0.36, 0.38, 1.0) # Slate grey
    c_brick = (0.58, 0.24, 0.18, 1.0) # Red clay brick
    c_white = (0.90, 0.89, 0.86, 1.0) # White trim
    c_glass = (0.68, 0.78, 0.84, 1.0) # Window glass
    
    # Store face groups for UV & Color assignment:
    face_colors = {}
    
    def tag_faces(faces, color, uv_bounds):
        for f in faces:
            face_colors[f] = (color, uv_bounds)

    # 1. Foundation: Fieldstone / concrete plinth (sitting at Y=0 to Y=1.0)
    m_found = Matrix.Translation(Vector((0, 0.5, 0)))
    f_found = add_box_tagged(bm, w + 1.2, 1.0, l + 1.2, c_found, matrix=m_found)
    tag_faces(f_found, c_found, (0.0, 0.5, 0.5, 1.0))
    
    # 2. Main Wall Body (Y = 1.0 to Y = 10.0)
    m_walls = Matrix.Translation(Vector((0, 1.0 + h * 0.5, 0)))
    f_walls = add_box_tagged(bm, w, h, l, c_wall, matrix=m_walls)
    tag_faces(f_walls, c_wall, (0.0, 0.0, 0.5, 0.5))
    
    # 3. Corner trim timbers & Belt Course
    for sx in [-1, 1]:
        for sz in [-1, 1]:
            m_corner = Matrix.Translation(Vector((sx * (w * 0.5 - 0.25), 1.0 + h * 0.5, sz * (l * 0.5 - 0.25))))
            f_corn = add_box_tagged(bm, 0.65, h + 0.1, 0.65, c_trim, matrix=m_corner)
            tag_faces(f_corn, c_trim, (0.75, 0.5, 1.0, 0.75))
            
    m_belt = Matrix.Translation(Vector((0, 1.0 + h - 0.2, 0)))
    f_belt = add_box_tagged(bm, w + 0.3, 0.35, l + 0.3, c_trim, matrix=m_belt)
    tag_faces(f_belt, c_trim, (0.75, 0.5, 1.0, 0.75))
    
    # 4. Gable Roof (pitch 34 deg)
    roof_rise = add_gable_roof_tagged(bm, w, l, pitch_deg=34.0, overhang=1.8, color_rgba=c_roof, matrix=Matrix.Translation(Vector((0, 1.0 + h, 0))))
    # Tag all current roof faces
    for f in bm.faces:
        if f not in face_colors:
            face_colors[f] = (c_roof, (0.5, 0.0, 1.0, 0.5))
            
    # Triangular gable end walls (front z = -l/2, rear z = +l/2)
    for sz in [-1, 1]:
        m_gable = Matrix.Translation(Vector((0, 1.0 + h + roof_rise * 0.45, sz * (l * 0.5 - 0.2))))
        f_gable = add_box_tagged(bm, w * 0.85, roof_rise * 0.9, 0.4, c_wall, matrix=m_gable)
        tag_faces(f_gable, c_wall, (0.0, 0.0, 0.5, 0.5))
        
    # 5. Enclosed Front Porch / Veranda (Gonkos) at front (-Z direction)
    pw, pl, ph = 9.0, 6.0, 7.5
    porch_center = Vector((0, 0, -l * 0.5 - pl * 0.5))
    m_porch = Matrix.Translation(porch_center + Vector((0, 0.4, 0)))
    f_p_base = add_box_tagged(bm, pw + 0.6, 0.8, pl + 0.6, c_found, matrix=m_porch)
    tag_faces(f_p_base, c_found, (0.0, 0.5, 0.5, 1.0))
    
    m_porch_wall = Matrix.Translation(porch_center + Vector((0, 0.8 + ph * 0.5, 0)))
    f_p_wall = add_box_tagged(bm, pw, ph, pl, c_wall, matrix=m_porch_wall)
    tag_faces(f_p_wall, c_wall, (0.0, 0.0, 0.5, 0.5))
    
    # Porch gable roof
    add_gable_roof_tagged(bm, pw, pl, pitch_deg=30.0, overhang=0.8, color_rgba=c_roof, matrix=Matrix.Translation(porch_center + Vector((0, 0.8 + ph, 0))))
    for f in bm.faces:
        if f not in face_colors:
            face_colors[f] = (c_roof, (0.5, 0.0, 1.0, 0.5))
            
    # Entrance Steps (3 wooden steps descending into -Z)
    for st_i in range(3):
        st_z = porch_center.z - pl * 0.5 - (st_i + 0.5) * 1.0
        m_step = Matrix.Translation(Vector((0, 0.15 + (2 - st_i) * 0.25, st_z)))
        f_step = add_box_tagged(bm, 4.5, 0.3, 1.0, c_trim, matrix=m_step)
        tag_faces(f_step, c_trim, (0.75, 0.5, 1.0, 0.75))
        
    # Entrance Door (facing -Z)
    m_door = Matrix.Translation(porch_center + Vector((0, 0.8 + 3.4, -pl * 0.5 - 0.05)))
    f_door = add_box_tagged(bm, 3.0, 6.5, 0.2, c_trim, matrix=m_door)
    tag_faces(f_door, c_trim, (0.75, 0.5, 1.0, 0.75))
    
    # 6. Windows with frames & carved lintels
    for sx in [-1, 1]:
        for win_z in [-9.0, 0.0, 9.0]:
            m_win = Matrix.Translation(Vector((sx * (w * 0.5 + 0.05), 1.0 + 4.8, win_z)))
            f_win = add_box_tagged(bm, 0.2, 4.2, 3.2, c_glass, matrix=m_win)
            tag_faces(f_win, c_glass, (0.875, 0.75, 1.0, 1.0))
            
            m_sill = Matrix.Translation(Vector((sx * (w * 0.5 + 0.15), 1.0 + 2.6, win_z)))
            f_sill = add_box_tagged(bm, 0.35, 0.25, 3.6, c_white, matrix=m_sill)
            tag_faces(f_sill, c_white, (0.75, 0.75, 0.875, 1.0))
            
            m_crown = Matrix.Translation(Vector((sx * (w * 0.5 + 0.15), 1.0 + 7.0, win_z)))
            f_crown = add_box_tagged(bm, 0.35, 0.35, 3.6, c_white, matrix=m_crown)
            tag_faces(f_crown, c_white, (0.75, 0.75, 0.875, 1.0))

    # 7. Red Brick Chimney
    m_chimney = Matrix.Translation(Vector((2.5, 1.0 + h + roof_rise * 0.7, 6.0)))
    f_chim = add_box_tagged(bm, 2.2, 7.5, 2.2, c_brick, matrix=m_chimney)
    tag_faces(f_chim, c_brick, (0.5, 0.5, 0.75, 1.0))
    
    m_ch_cap = Matrix.Translation(Vector((2.5, 1.0 + h + roof_rise * 0.7 + 3.75, 6.0)))
    f_cap = add_box_tagged(bm, 2.6, 0.4, 2.6, c_brick, matrix=m_ch_cap)
    tag_faces(f_cap, c_brick, (0.5, 0.5, 0.75, 1.0))

    # Convert to mesh
    mesh = bpy.data.meshes.new('Farmhouse_Timber')
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    
    # -------------------------------------------------------------------------
    # Apply Color Attribute (Vertex Colors) & UV Layer
    # -------------------------------------------------------------------------
    col_attr = mesh.color_attributes.new(name='Color', type='FLOAT_COLOR', domain='CORNER')
    uv_layer = mesh.uv_layers.new(name='UVMap')
    
    # Assign UVs and vertex colors per loop
    loop_idx = 0
    for poly_idx, poly in enumerate(mesh.polygons):
        # Find matching face
        # Default to wall
        c_val = c_wall
        uv_u0, uv_v0, uv_u1, uv_v1 = 0.0, 0.0, 0.5, 0.5
        
        # Check center of polygon to match category
        cent = poly.center
        if cent.y < 1.0: # Foundation
            c_val = c_found
            uv_u0, uv_v0, uv_u1, uv_v1 = 0.0, 0.5, 0.5, 1.0
        elif cent.x > 1.0 and cent.x < 4.0 and cent.z > 4.5 and cent.z < 7.5 and cent.y > 10.0: # Chimney
            c_val = c_brick
            uv_u0, uv_v0, uv_u1, uv_v1 = 0.5, 0.5, 0.75, 1.0
        elif cent.y > 10.0 and abs(poly.normal.y) < 0.95: # Roof slope
            c_val = c_roof
            uv_u0, uv_v0, uv_u1, uv_v1 = 0.5, 0.0, 1.0, 0.5
        elif abs(cent.x) > 11.5 and cent.y > 2.0 and cent.y < 8.0: # Window area
            c_val = c_white
            uv_u0, uv_v0, uv_u1, uv_v1 = 0.75, 0.75, 0.875, 1.0
        elif cent.z < -21.0 and cent.y < 7.0: # Front steps / door
            c_val = c_trim
            uv_u0, uv_v0, uv_u1, uv_v1 = 0.75, 0.5, 1.0, 0.75
            
        uv_mid_u = (uv_u0 + uv_u1) * 0.5
        uv_mid_v = (uv_v0 + uv_v1) * 0.5
        
        for l_idx in poly.loop_indices:
            col_attr.data[l_idx].color = c_val
            # Map loop to UV quad center
            uv_layer.data[l_idx].uv = (uv_mid_u, uv_mid_v)
            
    # Create Material linked to the diffuse atlas PNG
    mat = bpy.data.materials.new(name='Mat_Farmhouse_Timber')
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bsdf = nodes.get('Principled BSDF')
    
    img = bpy.data.images.load(atlas_png)
    tex_node = nodes.new('ShaderNodeTexImage')
    tex_node.image = img
    mat.node_tree.links.new(tex_node.outputs['Color'], bsdf.inputs['Base Color'])
    
    mesh.materials.append(mat)
    
    obj = bpy.data.objects.new('Farmhouse_Timber', mesh)
    bpy.context.collection.objects.link(obj)
    
    # Ensure origin is exactly at bottom center (0, 0, 0)
    obj.location = Vector((0, 0, 0))
    obj.rotation_euler = Euler((0, 0, 0), 'XYZ')
    obj.scale = Vector((1, 1, 1))
    
    # Save .blend file
    blend_path = os.path.join(out_dir, 'Farmhouse_Timber.blend')
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"[Blend] Saved source: {blend_path}")
    
    # Export FBX with validated Roblox settings
    fbx_path = os.path.join(out_dir, 'Farmhouse_Timber.fbx')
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
    print(f"[FBX] Exported Roblox FBX: {fbx_path} ({os.path.getsize(fbx_path):,} bytes)")

if __name__ == '__main__':
    build_farmhouse()
