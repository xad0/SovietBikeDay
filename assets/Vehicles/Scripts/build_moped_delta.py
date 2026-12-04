"""
build_moped_delta.py
Procedural Blender 3D asset generator for the Soviet/Baltic 50cc Delta (RMR 24) moped.
Equipped with the Šiauliai V-50 two-stroke engine.
Produces:
- Moped_Delta.blend (Fully editable Blender source with separated components and materials)
- Moped_Delta.fbx (Roblox-compatible FBX with correct axes and hierarchy)
- Individual component FBXs for modular assembly
"""

import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for c in list(bpy.data.collections):
        bpy.data.collections.remove(c)

def add_cylinder(bm, radius, depth, segments=12, matrix=None):
    if matrix is None:
        matrix = Matrix()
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

def add_cone(bm, radius1, radius2, depth, segments=12, matrix=None):
    if matrix is None:
        matrix = Matrix()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius1,
        radius2=radius2,
        depth=depth,
        matrix=matrix
    )

def add_box(bm, size_x, size_y, size_z, matrix=None):
    if matrix is None:
        matrix = Matrix()
    m_scaled = matrix @ Matrix.Diagonal((size_x, size_y, size_z, 1.0))
    bmesh.ops.create_cube(bm, size=1.0, matrix=m_scaled)

def add_sphere(bm, radius, u_segments=14, v_segments=10, matrix=None):
    if matrix is None:
        matrix = Matrix()
    bmesh.ops.create_uvsphere(
        bm,
        u_segments=u_segments,
        v_segments=v_segments,
        radius=radius,
        matrix=matrix
    )

def create_material(name, base_color, metallic=0.0, roughness=0.5, transmission=0.0, alpha=1.0):
    mat = bpy.data.materials.new(name=name)
    nodes = mat.node_tree.nodes
    bsdf = nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs['Base Color'].default_value = base_color
        if 'Metallic' in bsdf.inputs:
            bsdf.inputs['Metallic'].default_value = metallic
        if 'Roughness' in bsdf.inputs:
            bsdf.inputs['Roughness'].default_value = roughness
        if 'Transmission Weight' in bsdf.inputs:
            bsdf.inputs['Transmission Weight'].default_value = transmission
        elif 'Transmission' in bsdf.inputs:
            bsdf.inputs['Transmission'].default_value = transmission
        if 'Alpha' in bsdf.inputs:
            bsdf.inputs['Alpha'].default_value = alpha
    return mat

def create_materials():
    mats = {}
    mats['Body_Red'] = create_material('Mat_Body_Red', (0.71, 0.17, 0.15, 1.0), metallic=0.1, roughness=0.25)
    mats['Frame_Black'] = create_material('Mat_Frame_Black', (0.08, 0.08, 0.08, 1.0), metallic=0.1, roughness=0.35)
    mats['Engine_Alloy'] = create_material('Mat_Engine_Alloy', (0.65, 0.67, 0.68, 1.0), metallic=0.85, roughness=0.4)
    mats['Chrome'] = create_material('Mat_Chrome', (0.9, 0.92, 0.94, 1.0), metallic=0.95, roughness=0.08)
    mats['Rubber_Tire'] = create_material('Mat_Rubber_Tire', (0.05, 0.05, 0.05, 1.0), metallic=0.0, roughness=0.85)
    mats['Seat_Vinyl'] = create_material('Mat_Seat_Vinyl', (0.06, 0.06, 0.07, 1.0), metallic=0.0, roughness=0.65)
    mats['Glass_Clear'] = create_material('Mat_Glass_Clear', (0.95, 0.95, 0.98, 0.6), metallic=0.1, roughness=0.05, transmission=0.85, alpha=0.6)
    mats['Glass_Red'] = create_material('Mat_Glass_Red', (0.85, 0.05, 0.05, 0.8), metallic=0.0, roughness=0.2, transmission=0.7, alpha=0.8)
    mats['Rubber_Grip'] = create_material('Mat_Rubber_Grip', (0.04, 0.04, 0.04, 1.0), metallic=0.0, roughness=0.8)
    mats['Brass_Hardware'] = create_material('Mat_Brass', (0.75, 0.6, 0.25, 1.0), metallic=0.8, roughness=0.3)
    return mats

def make_mesh_object(name, bm, material=None):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if material:
        obj.data.materials.append(material)
    return obj

# -------------------------------------------------------------
# Component Builders
# -------------------------------------------------------------

def build_wheel(name, is_rear, mats):
    bm = bmesh.new()
    rim_r = 0.62
    tire_r = 0.80
    width = 0.26
    segments = 24
    
    mat_rot = Matrix.Rotation(math.radians(90), 4, 'Y')
    
    # Tire
    add_cylinder(bm, radius=tire_r, depth=width, segments=segments, matrix=mat_rot)
    
    # Chrome rim
    add_cylinder(bm, radius=rim_r, depth=width * 0.7, segments=segments, matrix=mat_rot)
    
    # Central Drum Brake Hub
    hub_r = 0.22 if is_rear else 0.18
    hub_w = 0.32 if is_rear else 0.26
    add_cylinder(bm, radius=hub_r, depth=hub_w, segments=16, matrix=mat_rot)
    
    # Axle spindle
    add_cylinder(bm, radius=0.04, depth=hub_w + 0.12, segments=10, matrix=mat_rot)
    
    # Rear drive sprocket
    if is_rear:
        sprocket_matrix = Matrix.Translation(Vector((-hub_w * 0.45, 0, 0))) @ mat_rot
        add_cylinder(bm, radius=0.32, depth=0.03, segments=20, matrix=sprocket_matrix)
        
    # Wire spokes
    for i in range(12):
        angle = (i / 12.0) * math.tau
        cos_a = math.cos(angle)
        sin_a = math.sin(angle)
        spoke_start = Vector((0.08 if i % 2 == 0 else -0.08, cos_a * hub_r * 0.8, sin_a * hub_r * 0.8))
        spoke_end = Vector((0.0, math.cos(angle + 0.2) * rim_r * 0.95, math.sin(angle + 0.2) * rim_r * 0.95))
        delta = spoke_end - spoke_start
        dist = delta.length
        if dist > 0.01:
            mid = (spoke_start + spoke_end) * 0.5
            rot = Vector((0, 0, 1)).rotation_difference(delta.normalized()).to_matrix().to_4x4()
            m = Matrix.Translation(mid) @ rot
            add_cylinder(bm, radius=0.01, depth=dist, segments=4, matrix=m)

    obj = make_mesh_object(name, bm, mats['Rubber_Tire'])
    obj.data.materials.append(mats['Chrome'])
    obj.data.materials.append(mats['Engine_Alloy'])
    return obj

def build_frame(name, mats):
    bm = bmesh.new()
    
    # 1. Steering Head Tube
    rake_rad = math.radians(26)
    head_len = 0.65
    head_center = Vector((0, 2.45, 1.35))
    rot_head = Matrix.Rotation(rake_rad, 4, 'X')
    m_head = Matrix.Translation(head_center) @ rot_head
    add_cylinder(bm, radius=0.09, depth=head_len, segments=12, matrix=m_head)
    
    # 2. Main Backbone Spine Tube
    p_start = head_center - Vector((0, 0.1, 0.15))
    p_mid = Vector((0, 2.15, 0.2))
    p_end = Vector((0, 1.4, -0.6))
    
    for seg_p1, seg_p2, rad in [(p_start, p_mid, 0.08), (p_mid, p_end, 0.08)]:
        delta = seg_p2 - seg_p1
        dist = delta.length
        mid = (seg_p1 + seg_p2) * 0.5
        rot = Vector((0, 0, 1)).rotation_difference(delta.normalized()).to_matrix().to_4x4()
        m = Matrix.Translation(mid) @ rot
        add_cylinder(bm, radius=rad, depth=dist, segments=10, matrix=m)
        
    # 3. Down-tubes / Engine Cradle
    for side in [-1, 1]:
        p_c1 = p_start + Vector((side * 0.12, -0.2, -0.1))
        p_c2 = Vector((side * 0.14, 0.85, 0.75))
        p_c3 = Vector((side * 0.14, 0.75, -0.1))
        p_c4 = Vector((side * 0.12, 1.15, -0.5))
        
        for pa, pb in [(p_c1, p_c2), (p_c2, p_c3), (p_c3, p_c4)]:
            delta = pb - pa
            dist = delta.length
            mid = (pa + pb) * 0.5
            rot = Vector((0, 0, 1)).rotation_difference(delta.normalized()).to_matrix().to_4x4()
            m = Matrix.Translation(mid) @ rot
            add_cylinder(bm, radius=0.05, depth=dist, segments=8, matrix=m)

    # 4. Rear Subframe
    for side in [-1, 1]:
        p_sub1 = Vector((0, 2.05, 0.1))
        p_sub2 = Vector((side * 0.22, 2.1, -0.7))
        p_sub3 = Vector((side * 0.20, 2.05, -1.35))
        p_brace = Vector((side * 0.14, 1.25, -0.55))
        
        for pa, pb in [(p_sub1, p_sub2), (p_sub2, p_sub3), (p_brace, p_sub2)]:
            delta = pb - pa
            dist = delta.length
            mid = (pa + pb) * 0.5
            rot = Vector((0, 0, 1)).rotation_difference(delta.normalized()).to_matrix().to_4x4()
            m = Matrix.Translation(mid) @ rot
            add_cylinder(bm, radius=0.045, depth=dist, segments=8, matrix=m)

    # 5. Footpeg crossbar & rubber pegs
    peg_y = 0.80
    peg_z = 0.25
    m_peg = Matrix.Translation(Vector((0, peg_y, peg_z))) @ Matrix.Rotation(math.radians(90), 4, 'Y')
    add_cylinder(bm, radius=0.05, depth=1.35, segments=10, matrix=m_peg)
    for side in [-1, 1]:
        m_rubber = Matrix.Translation(Vector((side * 0.55, peg_y, peg_z))) @ Matrix.Rotation(math.radians(90), 4, 'Y')
        add_cylinder(bm, radius=0.08, depth=0.3, segments=10, matrix=m_rubber)

    # 6. Center stand
    stand_p1 = Vector((0, 0.78, 0.05))
    for side in [-1, 1]:
        stand_p2 = Vector((side * 0.32, 0.05, 0.0))
        delta = stand_p2 - stand_p1
        dist = delta.length
        mid = (stand_p1 + stand_p2) * 0.5
        rot = Vector((0, 0, 1)).rotation_difference(delta.normalized()).to_matrix().to_4x4()
        m = Matrix.Translation(mid) @ rot
        add_cylinder(bm, radius=0.04, depth=dist, segments=8, matrix=m)

    obj = make_mesh_object(name, bm, mats['Frame_Black'])
    obj.data.materials.append(mats['Rubber_Grip'])
    return obj

def build_engine(name, mats):
    bm = bmesh.new()
    engine_center = Vector((0, 1.05, 0.35))
    
    # 1. Main Crankcase
    m_crank = Matrix.Translation(engine_center)
    add_box(bm, 0.38, 0.35, 0.48, matrix=m_crank)
    
    # Left clutch cover
    m_clutch = Matrix.Translation(engine_center + Vector((-0.21, 0.0, -0.05))) @ Matrix.Rotation(math.radians(90), 4, 'Y')
    add_cylinder(bm, radius=0.18, depth=0.08, segments=16, matrix=m_clutch)
    
    # Right magneto cover
    m_mag = Matrix.Translation(engine_center + Vector((0.21, 0.0, -0.05))) @ Matrix.Rotation(math.radians(90), 4, 'Y')
    add_cylinder(bm, radius=0.17, depth=0.08, segments=16, matrix=m_mag)
    
    # Kickstarter lever on right side
    kick_base = engine_center + Vector((0.25, -0.05, -0.15))
    m_kick1 = Matrix.Translation(kick_base + Vector((0.04, 0.15, 0.05))) @ Matrix.Rotation(math.radians(40), 4, 'X')
    add_cylinder(bm, radius=0.03, depth=0.35, segments=8, matrix=m_kick1)
    m_kpeg = Matrix.Translation(kick_base + Vector((0.10, 0.30, 0.12))) @ Matrix.Rotation(math.radians(90), 4, 'Y')
    add_cylinder(bm, radius=0.04, depth=0.14, segments=8, matrix=m_kpeg)

    # Gear shift pedal on left side
    gear_base = engine_center + Vector((-0.24, -0.12, 0.05))
    m_gear1 = Matrix.Translation(gear_base + Vector((-0.03, 0.0, 0.12))) @ Matrix.Rotation(math.radians(-90), 4, 'X')
    add_cylinder(bm, radius=0.025, depth=0.25, segments=8, matrix=m_gear1)
    m_gpeg = Matrix.Translation(gear_base + Vector((-0.08, 0.0, 0.24))) @ Matrix.Rotation(math.radians(90), 4, 'Y')
    add_cylinder(bm, radius=0.035, depth=0.12, segments=8, matrix=m_gpeg)

    # 2. Forward-Slanted Cylinder Barrel with cooling fins
    cyl_angle = math.radians(45)
    rot_cyl = Matrix.Rotation(-cyl_angle, 4, 'X')
    cyl_center = engine_center + Vector((0, 0.22, 0.25))
    m_cyl = Matrix.Translation(cyl_center) @ rot_cyl
    add_cylinder(bm, radius=0.15, depth=0.36, segments=14, matrix=m_cyl)
    
    # 5 Cooling fins on barrel
    for fin_i in range(5):
        fin_offset = (fin_i - 2) * 0.065
        m_fin = Matrix.Translation(cyl_center) @ rot_cyl @ Matrix.Translation(Vector((0, 0, fin_offset)))
        add_cylinder(bm, radius=0.21, depth=0.015, segments=14, matrix=m_fin)

    # 3. Cylinder Head with cooling fins
    head_center = cyl_center + rot_cyl @ Vector((0, 0, 0.22))
    m_head = Matrix.Translation(head_center) @ rot_cyl
    add_box(bm, 0.36, 0.36, 0.12, matrix=m_head)
    for hf_i in range(4):
        fin_z = (hf_i - 1.5) * 0.035
        m_hfin = m_head @ Matrix.Translation(Vector((0, 0, fin_z)))
        add_box(bm, 0.40, 0.40, 0.012, matrix=m_hfin)

    # 4. Spark Plug
    plug_pos = head_center + rot_cyl @ Vector((0, 0, 0.10))
    m_plug = Matrix.Translation(plug_pos) @ rot_cyl
    add_cylinder(bm, radius=0.04, depth=0.12, segments=8, matrix=m_plug)
    m_boot = Matrix.Translation(plug_pos + rot_cyl @ Vector((0, 0, 0.08))) @ rot_cyl
    add_cylinder(bm, radius=0.05, depth=0.08, segments=8, matrix=m_boot)

    # 5. Carburetor (K60V single barrel on rear intake)
    carb_center = engine_center + Vector((0, 0.18, -0.05))
    m_carb = Matrix.Translation(carb_center)
    add_box(bm, 0.18, 0.20, 0.16, matrix=m_carb)
    m_bowl = Matrix.Translation(carb_center + Vector((0, -0.12, 0)))
    add_cylinder(bm, radius=0.07, depth=0.10, segments=10, matrix=m_bowl)
    m_air = Matrix.Translation(carb_center + Vector((0, -0.02, -0.15))) @ Matrix.Rotation(math.radians(90), 4, 'X')
    add_cylinder(bm, radius=0.10, depth=0.12, segments=12, matrix=m_air)

    obj = make_mesh_object(name, bm, mats['Engine_Alloy'])
    obj.data.materials.append(mats['Frame_Black'])
    obj.data.materials.append(mats['Brass_Hardware'])
    return obj

def build_exhaust(name, mats):
    bm = bmesh.new()
    pts = [
        Vector((0.06, 1.25, 0.55)),
        Vector((0.22, 1.15, 0.65)),
        Vector((0.36, 0.85, 0.55)),
        Vector((0.40, 0.68, 0.20)),
        Vector((0.42, 0.65, -0.30)),
        Vector((0.42, 0.68, -0.90)),
        Vector((0.40, 0.72, -1.35)),
        Vector((0.38, 0.78, -1.95)),
    ]
    radii = [0.045, 0.045, 0.048, 0.055, 0.09, 0.12, 0.075, 0.055]
    
    for i in range(len(pts) - 1):
        p1 = pts[i]
        p2 = pts[i + 1]
        r1 = radii[i]
        r2 = radii[i + 1]
        delta = p2 - p1
        dist = delta.length
        mid = (p1 + p2) * 0.5
        rot = Vector((0, 0, 1)).rotation_difference(delta.normalized()).to_matrix().to_4x4()
        m = Matrix.Translation(mid) @ rot
        add_cone(bm, radius1=r1, radius2=r2, depth=dist, segments=12, matrix=m)

    m_bracket = Matrix.Translation(Vector((0.32, 0.85, -0.65))) @ Matrix.Rotation(math.radians(90), 4, 'Y')
    add_cylinder(bm, radius=0.02, depth=0.20, segments=6, matrix=m_bracket)

    obj = make_mesh_object(name, bm, mats['Chrome'])
    return obj

def build_fuel_tank(name, mats):
    bm = bmesh.new()
    tank_center = Vector((0, 2.30, 0.55))
    m_tank = Matrix.Translation(tank_center) @ Matrix.Rotation(math.radians(-8), 4, 'X')
    
    add_box(bm, 0.48, 0.38, 0.95, matrix=m_tank)
    
    cap_center = tank_center + Vector((0, 0.22, 0.22))
    m_cap = Matrix.Translation(cap_center) @ Matrix.Rotation(math.radians(10), 4, 'X')
    add_cylinder(bm, radius=0.09, depth=0.05, segments=16, matrix=m_cap)
    
    petcock_pos = tank_center + Vector((-0.20, -0.22, -0.28))
    m_pet = Matrix.Translation(petcock_pos)
    add_cylinder(bm, radius=0.03, depth=0.08, segments=8, matrix=m_pet)
    
    for side in [-1, 1]:
        m_recess = Matrix.Translation(tank_center + Vector((side * 0.25, 0.0, 0.05)))
        add_box(bm, 0.04, 0.22, 0.45, matrix=m_recess)

    obj = make_mesh_object(name, bm, mats['Body_Red'])
    obj.data.materials.append(mats['Chrome'])
    obj.data.materials.append(mats['Frame_Black'])
    obj.data.materials.append(mats['Brass_Hardware'])
    return obj

def build_seat(name, mats):
    bm = bmesh.new()
    seat_center = Vector((0, 2.25, -0.55))
    m_seat = Matrix.Translation(seat_center) @ Matrix.Rotation(math.radians(3), 4, 'X')
    
    add_box(bm, 0.42, 0.22, 1.15, matrix=m_seat)
    
    m_base = Matrix.Translation(seat_center + Vector((0, -0.12, 0)))
    add_box(bm, 0.44, 0.04, 1.18, matrix=m_base)
    
    m_strap = Matrix.Translation(seat_center + Vector((0, 0.02, -0.15)))
    add_box(bm, 0.44, 0.24, 0.08, matrix=m_strap)

    obj = make_mesh_object(name, bm, mats['Seat_Vinyl'])
    obj.data.materials.append(mats['Frame_Black'])
    return obj

def build_side_covers(name, mats):
    bm = bmesh.new()
    cover_center = Vector((0, 1.70, -0.40))
    for side in [-1, 1]:
        m_cover = Matrix.Translation(cover_center + Vector((side * 0.22, 0, 0)))
        add_box(bm, 0.05, 0.35, 0.55, matrix=m_cover)
        for lv in range(3):
            lz = (lv - 1) * 0.12
            m_louver = Matrix.Translation(cover_center + Vector((side * 0.25, 0.02, lz)))
            add_box(bm, 0.02, 0.03, 0.25, matrix=m_louver)

    obj = make_mesh_object(name, bm, mats['Body_Red'])
    return obj

def build_fenders(name, mats):
    bm = bmesh.new()
    front_center = Vector((0, 0.8, 1.75))
    f_rad = 0.90
    f_width = 0.28
    f_steps = 10
    f_pts = []
    for step in range(f_steps + 1):
        ang = math.radians(20 + step * (90.0 / f_steps))
        pz = math.sin(ang) * f_rad
        py = math.cos(ang) * f_rad
        f_pts.append(front_center + Vector((0, py, pz)))
    
    for i in range(len(f_pts) - 1):
        p1 = f_pts[i]
        p2 = f_pts[i + 1]
        delta = p2 - p1
        mid = (p1 + p2) * 0.5
        rot = Vector((0, 0, 1)).rotation_difference(delta.normalized()).to_matrix().to_4x4()
        m = Matrix.Translation(mid) @ rot
        add_box(bm, f_width, 0.02, delta.length, matrix=m)

    for side in [-1, 1]:
        p_stay_top = front_center + Vector((side * 0.15, 0.75, 0.45))
        p_stay_bot = front_center + Vector((side * 0.12, 0.0, 0.0))
        delta = p_stay_bot - p_stay_top
        mid = (p_stay_top + p_stay_bot) * 0.5
        rot = Vector((0, 0, 1)).rotation_difference(delta.normalized()).to_matrix().to_4x4()
        m = Matrix.Translation(mid) @ rot
        add_cylinder(bm, radius=0.015, depth=delta.length, segments=6, matrix=m)

    rear_center = Vector((0, 0.8, -1.75))
    r_rad = 0.92
    r_width = 0.30
    r_steps = 12
    r_pts = []
    for step in range(r_steps + 1):
        ang = math.radians(170 - step * (115.0 / r_steps))
        pz = math.sin(ang) * r_rad
        py = math.cos(ang) * r_rad
        r_pts.append(rear_center + Vector((0, py, -pz)))
        
    for i in range(len(r_pts) - 1):
        p1 = r_pts[i]
        p2 = r_pts[i + 1]
        delta = p2 - p1
        mid = (p1 + p2) * 0.5
        rot = Vector((0, 0, 1)).rotation_difference(delta.normalized()).to_matrix().to_4x4()
        m = Matrix.Translation(mid) @ rot
        add_box(bm, r_width, 0.02, delta.length, matrix=m)

    flap_center = rear_center + Vector((0, 0.25, -0.92))
    m_flap = Matrix.Translation(flap_center) @ Matrix.Rotation(math.radians(-20), 4, 'X')
    add_box(bm, 0.28, 0.30, 0.015, matrix=m_flap)

    obj = make_mesh_object(name, bm, mats['Body_Red'])
    obj.data.materials.append(mats['Chrome'])
    obj.data.materials.append(mats['Rubber_Grip'])
    return obj

def build_front_fork_assembly(name, mats):
    bm = bmesh.new()
    rake_rad = math.radians(26)
    rot_fork = Matrix.Rotation(rake_rad, 4, 'X')
    
    for bridge_y, bridge_z in [(2.65, 1.25), (2.25, 1.45)]:
        m_bridge = Matrix.Translation(Vector((0, bridge_y, bridge_z))) @ rot_fork
        add_box(bm, 0.55, 0.05, 0.14, matrix=m_bridge)

    for side in [-1, 1]:
        p_top = Vector((side * 0.22, 2.70, 1.22))
        p_axle = Vector((side * 0.18, 0.80, 1.75))
        delta = p_axle - p_top
        dist = delta.length
        rot = Vector((0, 0, 1)).rotation_difference(delta.normalized()).to_matrix().to_4x4()
        
        p_mid_fork = p_top + delta * 0.45
        m_upper = Matrix.Translation((p_top + p_mid_fork) * 0.5) @ rot
        add_cylinder(bm, radius=0.04, depth=dist * 0.45, segments=10, matrix=m_upper)
        
        m_gaiter = Matrix.Translation(p_mid_fork) @ rot
        for gi in range(5):
            gz = (gi - 2) * 0.04
            m_gring = m_gaiter @ Matrix.Translation(Vector((0, 0, gz)))
            add_cylinder(bm, radius=0.065, depth=0.025, segments=10, matrix=m_gring)
            
        m_lower = Matrix.Translation((p_mid_fork + p_axle) * 0.5) @ rot
        add_cylinder(bm, radius=0.055, depth=dist * 0.55, segments=10, matrix=m_lower)
        
        m_lug = Matrix.Translation(p_axle)
        add_box(bm, 0.08, 0.10, 0.09, matrix=m_lug)

    obj = make_mesh_object(name, bm, mats['Chrome'])
    obj.data.materials.append(mats['Frame_Black'])
    obj.data.materials.append(mats['Rubber_Grip'])
    return obj

def build_handlebars_and_controls(name, mats):
    bm = bmesh.new()
    
    pts = [
        Vector((-0.85, 2.92, 1.05)),
        Vector((-0.45, 2.88, 1.15)),
        Vector((0.0, 2.80, 1.22)),
        Vector((0.45, 2.88, 1.15)),
        Vector((0.85, 2.92, 1.05)),
    ]
    for i in range(len(pts) - 1):
        p1 = pts[i]
        p2 = pts[i + 1]
        delta = p2 - p1
        mid = (p1 + p2) * 0.5
        rot = Vector((0, 0, 1)).rotation_difference(delta.normalized()).to_matrix().to_4x4()
        m = Matrix.Translation(mid) @ rot
        add_cylinder(bm, radius=0.03, depth=delta.length, segments=8, matrix=m)

    m_cross = Matrix.Translation(Vector((0, 2.86, 1.18))) @ Matrix.Rotation(math.radians(90), 4, 'Y')
    add_cylinder(bm, radius=0.02, depth=0.65, segments=8, matrix=m_cross)

    for side in [-1, 1]:
        grip_pos = Vector((side * 0.72, 2.91, 1.08))
        rot = Vector((0, 0, 1)).rotation_difference(Vector((side, 0.05, -0.1)).normalized()).to_matrix().to_4x4()
        m_grip = Matrix.Translation(grip_pos) @ rot
        add_cylinder(bm, radius=0.048, depth=0.24, segments=10, matrix=m_grip)
        
        lever_pivot = Vector((side * 0.58, 2.93, 1.12))
        lever_tip = Vector((side * 0.75, 2.96, 1.22))
        delta_l = lever_tip - lever_pivot
        rot_l = Vector((0, 0, 1)).rotation_difference(delta_l.normalized()).to_matrix().to_4x4()
        m_lever = Matrix.Translation((lever_pivot + lever_tip) * 0.5) @ rot_l
        add_box(bm, 0.02, 0.04, delta_l.length, matrix=m_lever)

    speedo_center = Vector((-0.14, 2.98, 1.26))
    m_speedo = Matrix.Translation(speedo_center) @ Matrix.Rotation(math.radians(35), 4, 'X')
    add_cylinder(bm, radius=0.10, depth=0.12, segments=12, matrix=m_speedo)
    m_glass = m_speedo @ Matrix.Translation(Vector((0, 0, 0.065)))
    add_cylinder(bm, radius=0.09, depth=0.01, segments=12, matrix=m_glass)

    obj = make_mesh_object(name, bm, mats['Chrome'])
    obj.data.materials.append(mats['Rubber_Grip'])
    obj.data.materials.append(mats['Frame_Black'])
    obj.data.materials.append(mats['Glass_Clear'])
    return obj

def build_headlight_and_tail(name, mats):
    bm = bmesh.new()
    hl_center = Vector((0, 2.45, 1.62))
    rot_hl = Matrix.Rotation(math.radians(-90), 4, 'X')
    m_hl = Matrix.Translation(hl_center) @ rot_hl
    
    add_sphere(bm, radius=0.20, u_segments=14, v_segments=10, matrix=m_hl @ Matrix.Diagonal((1.0, 1.0, 0.65, 1.0)))
    m_bezel = m_hl @ Matrix.Translation(Vector((0, 0, 0.08)))
    add_cylinder(bm, radius=0.21, depth=0.04, segments=16, matrix=m_bezel)
    m_lens = m_hl @ Matrix.Translation(Vector((0, 0, 0.10)))
    add_cylinder(bm, radius=0.19, depth=0.02, segments=16, matrix=m_lens)
    
    for side in [-1, 1]:
        m_ear = Matrix.Translation(hl_center + Vector((side * 0.22, 0, -0.08))) @ Matrix.Rotation(math.radians(90), 4, 'Y')
        add_box(bm, 0.03, 0.06, 0.18, matrix=m_ear)

    tail_center = Vector((0, 1.45, -2.48))
    m_tail = Matrix.Translation(tail_center) @ Matrix.Rotation(math.radians(-15), 4, 'X')
    add_box(bm, 0.22, 0.14, 0.10, matrix=m_tail)
    m_red = m_tail @ Matrix.Translation(Vector((0, 0, -0.06)))
    add_box(bm, 0.20, 0.12, 0.04, matrix=m_red)
    m_plate = m_tail @ Matrix.Translation(Vector((0, -0.16, 0.02)))
    add_box(bm, 0.28, 0.18, 0.015, matrix=m_plate)

    obj = make_mesh_object(name, bm, mats['Frame_Black'])
    obj.data.materials.append(mats['Chrome'])
    obj.data.materials.append(mats['Glass_Clear'])
    obj.data.materials.append(mats['Glass_Red'])
    return obj

def build_swingarm_and_shocks(name, mats):
    bm = bmesh.new()
    pivot_pos = Vector((0, 1.05, -0.45))
    axle_pos = Vector((0, 0.80, -1.75))
    
    m_pivot = Matrix.Translation(pivot_pos) @ Matrix.Rotation(math.radians(90), 4, 'Y')
    add_cylinder(bm, radius=0.06, depth=0.42, segments=10, matrix=m_pivot)
    
    for side in [-1, 1]:
        arm_start = pivot_pos + Vector((side * 0.18, 0, 0))
        arm_end = axle_pos + Vector((side * 0.17, 0, 0))
        delta = arm_end - arm_start
        mid = (arm_start + arm_end) * 0.5
        rot = Vector((0, 0, 1)).rotation_difference(delta.normalized()).to_matrix().to_4x4()
        m = Matrix.Translation(mid) @ rot
        add_box(bm, 0.05, 0.09, delta.length, matrix=m)
        
        m_slot = Matrix.Translation(arm_end)
        add_box(bm, 0.07, 0.10, 0.12, matrix=m_slot)

    for side in [-1, 1]:
        shock_top = Vector((side * 0.22, 1.95, -1.20))
        shock_bot = Vector((side * 0.20, 0.88, -1.65))
        delta_s = shock_bot - shock_top
        dist_s = delta_s.length
        rot_s = Vector((0, 0, 1)).rotation_difference(delta_s.normalized()).to_matrix().to_4x4()
        
        m_damper = Matrix.Translation(shock_bot - delta_s.normalized() * (dist_s * 0.3)) @ rot_s
        add_cylinder(bm, radius=0.055, depth=dist_s * 0.6, segments=8, matrix=m_damper)
        m_shaft = Matrix.Translation(shock_top + delta_s.normalized() * (dist_s * 0.25)) @ rot_s
        add_cylinder(bm, radius=0.03, depth=dist_s * 0.5, segments=8, matrix=m_shaft)
        for ring_i in range(8):
            ring_pos = shock_top + delta_s.normalized() * (dist_s * 0.15 + ring_i * (dist_s * 0.7 / 8.0))
            m_ring = Matrix.Translation(ring_pos) @ rot_s
            add_cylinder(bm, radius=0.075, depth=0.03, segments=8, matrix=m_ring)

    obj = make_mesh_object(name, bm, mats['Frame_Black'])
    obj.data.materials.append(mats['Chrome'])
    return obj

def build_luggage_rack(name, mats):
    bm = bmesh.new()
    rack_center = Vector((0, 2.22, -1.45))
    w = 0.42
    l = 0.65
    pts = [
        Vector((-w * 0.5, rack_center.y, rack_center.z + l * 0.5)),
        Vector((w * 0.5, rack_center.y, rack_center.z + l * 0.5)),
        Vector((w * 0.5, rack_center.y, rack_center.z - l * 0.5)),
        Vector((-w * 0.5, rack_center.y, rack_center.z - l * 0.5)),
        Vector((-w * 0.5, rack_center.y, rack_center.z + l * 0.5)),
    ]
    for i in range(4):
        p1 = pts[i]
        p2 = pts[i + 1]
        delta = p2 - p1
        mid = (p1 + p2) * 0.5
        rot = Vector((0, 0, 1)).rotation_difference(delta.normalized()).to_matrix().to_4x4()
        m = Matrix.Translation(mid) @ rot
        add_cylinder(bm, radius=0.02, depth=delta.length, segments=6, matrix=m)

    for ci in [-0.18, 0, 0.18]:
        m_cb = Matrix.Translation(Vector((0, rack_center.y, rack_center.z + ci))) @ Matrix.Rotation(math.radians(90), 4, 'Y')
        add_cylinder(bm, radius=0.015, depth=w, segments=6, matrix=m_cb)

    for side in [-1, 1]:
        p_top = Vector((side * w * 0.45, rack_center.y, rack_center.z - 0.2))
        p_bot = Vector((side * 0.18, 0.85, -1.75))
        delta = p_bot - p_top
        mid = (p_top + p_bot) * 0.5
        rot = Vector((0, 0, 1)).rotation_difference(delta.normalized()).to_matrix().to_4x4()
        m = Matrix.Translation(mid) @ rot
        add_cylinder(bm, radius=0.018, depth=delta.length, segments=6, matrix=m)

    obj = make_mesh_object(name, bm, mats['Chrome'])
    return obj

def build_chain_drive(name, mats):
    bm = bmesh.new()
    p_front = Vector((0.18, 0.95, 0.20))
    p_rear = Vector((0.18, 0.80, -1.75))
    
    p_top_start = p_front + Vector((0, 0.12, 0))
    p_top_end = p_rear + Vector((0, 0.16, 0))
    delta_top = p_top_end - p_top_start
    m_top = Matrix.Translation((p_top_start + p_top_end) * 0.5) @ Vector((0, 0, 1)).rotation_difference(delta_top.normalized()).to_matrix().to_4x4()
    add_box(bm, 0.03, 0.04, delta_top.length, matrix=m_top)

    p_bot_start = p_front - Vector((0, 0.12, 0))
    p_bot_end = p_rear - Vector((0, 0.16, 0))
    delta_bot = p_bot_end - p_bot_start
    m_bot = Matrix.Translation((p_bot_start + p_bot_end) * 0.5) @ Vector((0, 0, 1)).rotation_difference(delta_bot.normalized()).to_matrix().to_4x4()
    add_box(bm, 0.03, 0.04, delta_bot.length, matrix=m_bot)

    p_cg_start = p_front + Vector((0, 0.18, -0.1))
    p_cg_end = p_rear + Vector((0, 0.22, 0.2))
    delta_cg = p_cg_end - p_cg_start
    m_cg = Matrix.Translation((p_cg_start + p_cg_end) * 0.5) @ Vector((0, 0, 1)).rotation_difference(delta_cg.normalized()).to_matrix().to_4x4()
    add_box(bm, 0.06, 0.07, delta_cg.length, matrix=m_cg)

    obj = make_mesh_object(name, bm, mats['Frame_Black'])
    return obj

# -------------------------------------------------------------
# Main Assembly & Export
# -------------------------------------------------------------

def main():
    clear_scene()
    mats = create_materials()
    
    print("[Delta Moped] Generating detailed components...")
    
    components = {}
    
    fw = build_wheel('Delta_FrontWheel', is_rear=False, mats=mats)
    fw.location = Vector((0, 0.80, 1.75))
    components['FrontWheel'] = fw
    
    rw = build_wheel('Delta_RearWheel', is_rear=True, mats=mats)
    rw.location = Vector((0, 0.80, -1.75))
    components['RearWheel'] = rw
    
    components['Frame'] = build_frame('Delta_Frame', mats)
    components['Engine'] = build_engine('Delta_Engine', mats)
    components['Exhaust'] = build_exhaust('Delta_Exhaust', mats)
    components['FuelTank'] = build_fuel_tank('Delta_FuelTank', mats)
    components['Seat'] = build_seat('Delta_Seat', mats)
    components['SideCovers'] = build_side_covers('Delta_SideCovers', mats)
    components['Fenders'] = build_fenders('Delta_Fenders', mats)
    components['FrontFork'] = build_front_fork_assembly('Delta_FrontFork', mats)
    components['Handlebars'] = build_handlebars_and_controls('Delta_Handlebars', mats)
    components['Lights'] = build_headlight_and_tail('Delta_Lights', mats)
    components['Swingarm'] = build_swingarm_and_shocks('Delta_Swingarm', mats)
    components['LuggageRack'] = build_luggage_rack('Delta_LuggageRack', mats)
    components['ChainDrive'] = build_chain_drive('Delta_ChainDrive', mats)
    
    root = components['Frame']
    for name, obj in components.items():
        if obj != root:
            obj.parent = root
            
    for obj in components.values():
        for poly in obj.data.polygons:
            poly.use_smooth = True
        
    out_dir = os.path.abspath('assets/Vehicles/Moped_Delta')
    os.makedirs(out_dir, exist_ok=True)
    
    blend_path = os.path.join(out_dir, 'Moped_Delta.blend')
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"[Delta Moped] Saved .blend source to: {blend_path}")
    
    fbx_path = os.path.join(out_dir, 'Moped_Delta.fbx')
    bpy.ops.export_scene.fbx(
        filepath=fbx_path,
        use_selection=False,
        axis_forward='-Z',
        axis_up='Y',
        apply_unit_scale=True,
        bake_space_transform=True,
        mesh_smooth_type='FACE',
    )
    print(f"[Delta Moped] Exported Roblox FBX to: {fbx_path}")
    
    for comp_name, obj in components.items():
        bpy.ops.object.select_all(action='DESELECT')
        obj.select_set(True)
        comp_fbx_path = os.path.join(out_dir, f'{comp_name}.fbx')
        bpy.ops.export_scene.fbx(
            filepath=comp_fbx_path,
            use_selection=True,
            axis_forward='-Z',
            axis_up='Y',
            apply_unit_scale=True,
            mesh_smooth_type='FACE',
        )
    print(f"[Delta Moped] Exported {len(components)} component FBXs to {out_dir}")

if __name__ == '__main__':
    main()
