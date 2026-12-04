"""Build five single-mesh, Roblox-oriented Baltic vegetation assets.

Run from the repository root:
  blender --background --python assets/Vegetation/Scripts/build_vegetation.py

Each species exports a source .blend, one-mesh .fbx, and linked 512px diffuse PNG.
Meshes use Y-up, local -Z forward, unit-scale Roblox studs, and a ground pivot at
the trunk base. No Blender primitives or placeholder crown parts are used.
"""

import bpy
import math
import os
import random
import struct
import zlib
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
VEGETATION_ROOT = os.path.join(ROOT, "assets", "Vegetation")

SPECIES = [
    {"name": "Pine_Tall", "height": 27.0, "width": 10.5, "depth": 9.0, "kind": "pine", "seed": 1901,
     "bark": (94, 73, 56), "leaf": (48, 76, 55), "leaf_light": (83, 105, 67)},
    {"name": "Pine_Young", "height": 8.2, "width": 4.8, "depth": 4.3, "kind": "young_pine", "seed": 1902,
     "bark": (111, 80, 57), "leaf": (58, 89, 61), "leaf_light": (102, 123, 76)},
    {"name": "Birch_Mature", "height": 20.5, "width": 9.0, "depth": 8.0, "kind": "birch", "seed": 1903,
     "bark": (202, 195, 169), "leaf": (112, 121, 67), "leaf_light": (166, 164, 84)},
    {"name": "Alder_Willow", "height": 15.8, "width": 10.0, "depth": 9.0, "kind": "alder", "seed": 1904,
     "bark": (81, 70, 55), "leaf": (63, 88, 65), "leaf_light": (119, 126, 77)},
    {"name": "Broadleaf_Mixed", "height": 16.8, "width": 12.0, "depth": 10.5, "kind": "broadleaf", "seed": 1905,
     "bark": (102, 91, 75), "leaf": (95, 111, 69), "leaf_light": (157, 146, 78)},
]

ATLAS_W = 512
ATLAS_H = 512
BARK_U = (0.025, 0.295)
LEAF_U = (0.335, 0.98)
V_RANGE = (0.035, 0.965)


def write_rgba_png(path, width, height, pixels):
    rows = bytearray()
    stride = width * 4
    for y in range(height):
        rows.append(0)
        rows.extend(pixels[y * stride:(y + 1) * stride])
    compressed = zlib.compress(bytes(rows), 9)
    png = bytearray(b"\x89PNG\r\n\x1a\n")
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    png.extend(struct.pack(">I4s", len(ihdr), b"IHDR") + ihdr + struct.pack(">I", zlib.crc32(b"IHDR" + ihdr)))
    png.extend(struct.pack(">I4s", len(compressed), b"IDAT") + compressed + struct.pack(">I", zlib.crc32(b"IDAT" + compressed)))
    png.extend(struct.pack(">I4s", 0, b"IEND") + struct.pack(">I", zlib.crc32(b"IEND")))
    with open(path, "wb") as image_file:
        image_file.write(png)


def stable_noise(x, y, seed):
    n = math.sin((x * 127.1 + y * 311.7 + seed * 74.7) * 0.0174533) * 43758.5453
    return (n - math.floor(n)) * 2.0 - 1.0


def generate_atlas(path, spec):
    pixels = bytearray(ATLAS_W * ATLAS_H * 4)
    bark = spec["bark"]
    leaf = spec["leaf"]
    leaf_light = spec["leaf_light"]
    seed = spec["seed"]
    for y in range(ATLAS_H):
        for x in range(ATLAS_W):
            noise = stable_noise(x // 3, y // 3, seed) * 8 + stable_noise(x, y, seed + 11) * 3
            if x < 158:
                grain = 12 * math.sin((x + seed) * 0.13) + 7 * math.sin((x + seed) * 0.045)
                mark = 0
                if spec["kind"] == "birch":
                    scar = (x * 13 + y * 7 + seed) % 89
                    if y % 57 in (8, 9, 10) and scar < 28:
                        mark = -68
                    elif y % 103 in (48, 49) and scar < 17:
                        mark = -43
                rgb = tuple(max(0, min(255, int(c + grain + noise + mark))) for c in bark)
            else:
                cloud = 14 * math.sin(x * 0.041 + y * 0.027) + 10 * math.sin(x * 0.019 - y * 0.052)
                fleck = max(-13, min(13, stable_noise(x // 5, y // 5, seed + 41) * 17))
                mix = max(0.0, min(1.0, 0.42 + (cloud + fleck) / 60.0))
                rgb = tuple(max(0, min(255, int(leaf[i] * (1 - mix) + leaf_light[i] * mix + noise))) for i in range(3))
            offset = (y * ATLAS_W + x) * 4
            pixels[offset:offset + 4] = bytes((*rgb, 255))
    write_rgba_png(path, ATLAS_W, ATLAS_H, pixels)


class MeshBuilder:
    def __init__(self):
        self.vertices = []
        self.faces = []
        self.face_data = []  # (surface, UVs, corner colors, smooth)

    def vertex(self, point):
        self.vertices.append(tuple(point))
        return len(self.vertices) - 1

    def face(self, indices, surface, uvs=None, shade=1.0, smooth=False):
        self.faces.append(tuple(indices))
        self.face_data.append((surface, uvs, shade, smooth))

    def add_branch(self, start, end, radius_start, radius_end, segments=7, seed=0):
        start, end = Vector(start), Vector(end)
        axis = (end - start).normalized()
        guide = Vector((0, 0, 1)) if abs(axis.dot(Vector((0, 1, 0)))) > 0.94 else Vector((0, 1, 0))
        side = axis.cross(guide).normalized()
        other = axis.cross(side).normalized()
        ring_a, ring_b = [], []
        for ring, center, radius in ((ring_a, start, radius_start), (ring_b, end, radius_end)):
            for i in range(segments):
                angle = 2 * math.pi * i / segments + seed * 0.173
                wobble = 1.0 + 0.06 * math.sin(i * 2.17 + seed)
                p = center + (side * math.cos(angle) + other * math.sin(angle)) * radius * wobble
                ring.append(self.vertex(p))
        va, vb = min(start.y, end.y), max(start.y, end.y)
        v0 = V_RANGE[0] + 0.02 * ((seed % 5) / 4)
        v1 = min(V_RANGE[1], v0 + max(0.08, (vb - va) / 22.0))
        for i in range(segments):
            nxt = (i + 1) % segments
            u0 = BARK_U[0] + (BARK_U[1] - BARK_U[0]) * i / segments
            u1 = BARK_U[0] + (BARK_U[1] - BARK_U[0]) * (i + 1) / segments
            self.face((ring_a[i], ring_a[nxt], ring_b[nxt], ring_b[i]), "bark",
                      ((u0, v0), (u1, v0), (u1, v1), (u0, v1)), 0.93 + 0.07 * math.sin(i + seed), True)
        self.face(tuple(reversed(ring_a)), "bark", None, 0.84, False)
        self.face(tuple(ring_b), "bark", None, 1.04, False)

    def add_leaf(self, base, tip, width, seed, tint=1.0):
        """Create a pointed, folded double-sided leaf surface (four triangles)."""
        base, tip = Vector(base), Vector(tip)
        axis = tip - base
        length = axis.length
        if length < 0.04:
            return
        direction = axis.normalized()
        helper = Vector((0, 1, 0)) if abs(direction.y) < 0.88 else Vector((1, 0, 0))
        side = direction.cross(helper).normalized()
        normal = direction.cross(side).normalized()
        side *= width * (0.82 + 0.18 * math.sin(seed * 7.3))
        ridge = normal * min(0.075, length * 0.08)
        mid = base.lerp(tip, 0.48)
        i0 = self.vertex(base)
        i1 = self.vertex(mid + side)
        i2 = self.vertex(tip)
        i3 = self.vertex(mid - side)
        b0 = self.vertex(base - ridge * 0.45)
        b1 = self.vertex(mid + side - ridge)
        b2 = self.vertex(tip - ridge * 0.35)
        b3 = self.vertex(mid - side - ridge)
        u0 = LEAF_U[0] + 0.07 + (seed % 11) * 0.003
        u1 = LEAF_U[1] - 0.02
        v0 = V_RANGE[0] + 0.04
        v1 = V_RANGE[1] - 0.04
        u_mid = (u0 + u1) * 0.5
        v_mid = (v0 + v1) * 0.5
        uvf = ((u0, v_mid), (u_mid, v1), (u1, v_mid), (u_mid, v0))
        uvb = tuple(reversed(uvf))
        shade = tint * (0.86 + 0.25 * ((seed * 0.61803398875) % 1.0))
        self.face((i0, i1, i2), "leaf", (uvf[0], uvf[1], uvf[2]), shade)
        self.face((i0, i2, i3), "leaf", (uvf[0], uvf[2], uvf[3]), shade * 1.04)
        self.face((b0, b2, b1), "leaf", (uvb[0], uvb[2], uvb[1]), shade * 0.82)
        self.face((b0, b3, b2), "leaf", (uvb[0], uvb[3], uvb[2]), shade * 0.86)

    def add_sprig(self, origin, direction, length, seed, leaf_count=5, leaf_scale=1.0):
        origin, direction = Vector(origin), Vector(direction).normalized()
        end = origin + direction * length
        self.add_branch(origin, end, max(0.035, length * 0.026), 0.018, 5, seed)
        helper = Vector((0, 1, 0)) if abs(direction.y) < 0.9 else Vector((1, 0, 0))
        side = direction.cross(helper).normalized()
        up_side = direction.cross(side).normalized()
        for i in range(leaf_count):
            t = 0.12 + 0.76 * (i / max(1, leaf_count - 1))
            center = origin.lerp(end, t)
            sign = -1 if i % 2 else 1
            spread = (0.28 + 0.18 * math.sin(seed + i * 1.9)) * leaf_scale
            blade_dir = (direction * 0.24 + side * sign * 0.9 + up_side * (0.38 + 0.12 * math.sin(i + seed))).normalized()
            self.add_leaf(center, center + blade_dir * spread, spread * 0.38, seed * 17 + i)
        self.add_leaf(origin + direction * (length * 0.52), end + direction * (length * 0.28),
                      length * 0.12 * leaf_scale, seed * 31 + 2)


def ring_point(center, radius, angle, y_offset=0.0):
    return Vector((center.x + math.cos(angle) * radius, center.y + y_offset, center.z + math.sin(angle) * radius))


def build_pine(builder, spec, young=False):
    rng = random.Random(spec["seed"])
    height = spec["height"]
    top_y = height * 0.99
    trunk_radius = 0.34 if young else 0.72
    builder.add_branch((0, 0, 0), (rng.uniform(-0.12, 0.12), top_y, rng.uniform(-0.12, 0.12)),
                       trunk_radius, 0.055 if young else 0.10, 10, spec["seed"])
    tiers = 5 if young else 7
    branches_per_tier = 6
    for tier in range(tiers):
        f = tier / max(1, tiers - 1)
        y = height * (0.2 + 0.73 * f)
        radius = (1.9 if young else 4.8) * (1.0 - f) + (0.28 if young else 0.48)
        for arm in range(branches_per_tier):
            angle = 2 * math.pi * (arm / branches_per_tier + 0.17 * (tier % 2)) + rng.uniform(-0.12, 0.12)
            start = Vector((math.cos(angle) * trunk_radius * 0.35, y, math.sin(angle) * trunk_radius * 0.35))
            end = start + Vector((math.cos(angle) * radius, -radius * (0.34 + 0.18 * f), math.sin(angle) * radius))
            builder.add_branch(start, end, max(0.10, radius * 0.09), 0.035, 6, spec["seed"] + tier * 13 + arm)
            # Short drooping secondary branchlets form an irregular layered pine outline.
            for twig in range(1):
                t = 0.38 + twig * 0.35
                root = start.lerp(end, t)
                twig_dir = Vector((math.cos(angle) * 0.72 + math.cos(angle + 1.2 + twig) * 0.25,
                                   -0.52 - 0.08 * tier / tiers,
                                   math.sin(angle) * 0.72 + math.sin(angle + 1.2 + twig) * 0.25)).normalized()
                builder.add_sprig(root, twig_dir, radius * (0.34 - twig * 0.06), spec["seed"] + tier * 23 + arm * 3 + twig,
                                  leaf_count=2 if young else 3, leaf_scale=0.48 if young else 0.72)
            # Needled terminal spray follows the branch axis, not a ball crown.
            spray_count = 2
            for needle in range(spray_count):
                t = 0.48 + 0.105 * needle
                root = start.lerp(end, t)
                dir_vec = (end - start).normalized() + Vector((0, 0.18 - 0.08 * needle, 0))
                builder.add_sprig(root, dir_vec, radius * (0.32 - 0.035 * needle), spec["seed"] + 1000 + tier * 31 + arm * 7 + needle,
                                  leaf_count=2 if young else 3, leaf_scale=0.36 if young else 0.48)


def build_birch(builder, spec):
    rng = random.Random(spec["seed"])
    h = spec["height"]
    trunk_points = [Vector((0.0, 0.0, 0.0)), Vector((0.05, h * 0.28, -0.04)),
                    Vector((-0.10, h * 0.58, 0.08)), Vector((0.12, h * 0.82, 0.02)),
                    Vector((0.30, h, -0.05))]
    for i in range(len(trunk_points) - 1):
        builder.add_branch(trunk_points[i], trunk_points[i + 1], 0.52 - i * 0.085, 0.35 - i * 0.075, 9, spec["seed"] + i)
    for limb in range(7):
        angle = 2 * math.pi * limb / 7 + 0.14
        y = h * (0.49 + 0.055 * (limb % 3))
        start = Vector((rng.uniform(-0.14, 0.14), y, rng.uniform(-0.1, 0.1)))
        end = start + Vector((math.cos(angle) * rng.uniform(2.4, 3.8), rng.uniform(1.3, 3.1), math.sin(angle) * rng.uniform(2.4, 3.8)))
        builder.add_branch(start, end, 0.22, 0.055, 7, spec["seed"] + 20 + limb)
        for sprig in range(4):
            t = 0.35 + sprig * 0.18
            root = start.lerp(end, t)
            splay = Vector((math.cos(angle + (sprig % 2 - 0.5) * 0.7), rng.uniform(0.45, 0.9), math.sin(angle + (sprig % 2 - 0.5) * 0.7)))
            builder.add_sprig(root, splay, rng.uniform(1.0, 1.8), spec["seed"] + 80 + limb * 7 + sprig, 5, 0.8)
    # Small, offset clusters of individual leaves create a fine birch crown silhouette.
    for cluster in range(13):
        angle = 2 * math.pi * cluster / 13 + rng.uniform(-0.25, 0.25)
        center = Vector((math.cos(angle) * rng.uniform(1.5, 3.1), h * rng.uniform(0.63, 0.91), math.sin(angle) * rng.uniform(1.4, 2.8)))
        for leaf in range(7):
            base = center + Vector((rng.uniform(-0.8, 0.8), rng.uniform(-0.65, 0.65), rng.uniform(-0.8, 0.8)))
            direction = Vector((rng.uniform(-0.8, 0.8), rng.uniform(-0.15, 0.95), rng.uniform(-0.8, 0.8))).normalized()
            builder.add_leaf(base, base + direction * rng.uniform(0.55, 1.0), rng.uniform(0.15, 0.27), spec["seed"] + 200 + cluster * 11 + leaf)


def build_alder_willow(builder, spec):
    rng = random.Random(spec["seed"])
    h = spec["height"]
    trunk = [Vector((0, 0, 0)), Vector((0.16, h * 0.27, -0.04)), Vector((-0.12, h * 0.56, 0.12)), Vector((0.06, h * 0.82, 0.03)), Vector((0.10, h, 0.02))]
    for i in range(len(trunk) - 1):
        builder.add_branch(trunk[i], trunk[i + 1], 0.56 - i * 0.09, 0.12, 9, spec["seed"] + i)
    for arm in range(9):
        angle = 2 * math.pi * arm / 9 + 0.12
        start = Vector((rng.uniform(-0.15, 0.15), h * rng.uniform(0.56, 0.72), rng.uniform(-0.12, 0.12)))
        reach = rng.uniform(2.6, 4.2)
        mid = start + Vector((math.cos(angle) * reach * 0.58, rng.uniform(0.4, 1.5), math.sin(angle) * reach * 0.58))
        end = start + Vector((math.cos(angle) * reach, -rng.uniform(0.4, 1.2), math.sin(angle) * reach))
        builder.add_branch(start, mid, 0.17, 0.075, 7, spec["seed"] + 30 + arm)
        builder.add_branch(mid, end, 0.075, 0.025, 6, spec["seed"] + 40 + arm)
        for droop in range(4):
            t = 0.18 + droop * 0.21
            root = mid.lerp(end, t)
            direction = Vector((math.cos(angle + 0.18 * (-1) ** droop) * 0.22, -1.0, math.sin(angle + 0.18 * (-1) ** droop) * 0.22))
            builder.add_sprig(root, direction, rng.uniform(0.9, 1.55), spec["seed"] + 100 + arm * 9 + droop, 6, 0.8)
    for cluster in range(11):
        angle = 2 * math.pi * cluster / 11
        center = Vector((math.cos(angle) * rng.uniform(1.7, 3.4), h * rng.uniform(0.60, 0.84), math.sin(angle) * rng.uniform(1.6, 3.1)))
        for leaf in range(6):
            base = center + Vector((rng.uniform(-0.7, 0.7), rng.uniform(-0.6, 0.5), rng.uniform(-0.7, 0.7)))
            direction = Vector((rng.uniform(-0.8, 0.8), rng.uniform(-0.1, 0.6), rng.uniform(-0.8, 0.8))).normalized()
            builder.add_leaf(base, base + direction * rng.uniform(0.55, 0.9), rng.uniform(0.16, 0.28), spec["seed"] + 220 + cluster * 7 + leaf)


def build_broadleaf(builder, spec):
    rng = random.Random(spec["seed"])
    h = spec["height"]
    trunk = [Vector((0, 0, 0)), Vector((0.08, 1.8, -0.04)), Vector((-0.08, h * 0.50, 0.04)), Vector((0.03, h * 0.72, 0.0))]
    for i in range(len(trunk) - 1):
        builder.add_branch(trunk[i], trunk[i + 1], 0.66 - 0.16 * i, 0.27 - 0.07 * i, 9, spec["seed"] + i)
    for limb in range(8):
        angle = 2 * math.pi * limb / 8 + rng.uniform(-0.14, 0.14)
        start = Vector((0, h * rng.uniform(0.48, 0.63), 0))
        reach = rng.uniform(3.0, 4.7)
        end = start + Vector((math.cos(angle) * reach, rng.uniform(2.0, 4.0), math.sin(angle) * reach))
        builder.add_branch(start, end, 0.2, 0.045, 7, spec["seed"] + 30 + limb)
        for sprig in range(3):
            root = start.lerp(end, 0.35 + sprig * 0.22)
            direction = Vector((math.cos(angle + (sprig - 1) * 0.55), rng.uniform(0.45, 0.9), math.sin(angle + (sprig - 1) * 0.55)))
            builder.add_sprig(root, direction, rng.uniform(1.3, 2.0), spec["seed"] + 80 + limb * 5 + sprig, 5, 0.9)
    # Nonuniform, separated foliage masses with visible gaps and irregular outer edges.
    for cluster in range(18):
        angle = 2 * math.pi * cluster / 18 + rng.uniform(-0.16, 0.16)
        center = Vector((math.cos(angle) * rng.uniform(2.1, 4.3), h * rng.uniform(0.62, 0.88), math.sin(angle) * rng.uniform(1.7, 3.6)))
        for leaf in range(8):
            base = center + Vector((rng.uniform(-0.85, 0.85), rng.uniform(-0.55, 0.55), rng.uniform(-0.75, 0.75)))
            direction = Vector((rng.uniform(-0.9, 0.9), rng.uniform(-0.1, 0.85), rng.uniform(-0.8, 0.8))).normalized()
            builder.add_leaf(base, base + direction * rng.uniform(0.65, 1.05), rng.uniform(0.19, 0.34), spec["seed"] + 250 + cluster * 13 + leaf)


def mesh_from_builder(name, builder, spec):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    mesh.from_pydata(builder.vertices, [], builder.faces)
    mesh.update()
    uv = mesh.uv_layers.new(name="UVMap")
    colors = mesh.color_attributes.new(name="Color", type="FLOAT_COLOR", domain="CORNER")
    for poly_index, poly in enumerate(mesh.polygons):
        surface, coordinates, shade, smooth = builder.face_data[poly_index]
        poly.material_index = 0
        poly.use_smooth = smooth
        if coordinates is None:
            coordinates = [(0.05, 0.05)] * len(poly.loop_indices)
        for local_index, loop_index in enumerate(poly.loop_indices):
            u, v = coordinates[local_index]
            uv.data[loop_index].uv = (u, v)
            if surface == "bark":
                value = max(0.55, min(1.0, shade))
                colors.data[loop_index].color = (value, value, value, 1.0)
            else:
                value = max(0.62, min(1.18, shade))
                colors.data[loop_index].color = (value * 0.96, value, value * 0.9, 1.0)
    return mesh


def create_material(name, texture_path):
    material = bpy.data.materials.new(name="Mat_" + name)
    material.use_nodes = True
    nodes = material.node_tree.nodes
    shader = nodes.get("Principled BSDF")
    image = bpy.data.images.load(texture_path, check_existing=False)
    image.pack()
    image.filepath = "//" + os.path.basename(texture_path)
    texture = nodes.new("ShaderNodeTexImage")
    texture.name = name + "_Diffuse"
    texture.image = image
    texture.interpolation = "Linear"
    material.node_tree.links.new(texture.outputs["Color"], shader.inputs["Base Color"])
    material.diffuse_color = (0.23, 0.32, 0.22, 1.0)
    return material


def build_one(spec):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.file_preview_type = "NONE"
    bpy.context.preferences.filepaths.save_version = 0
    out_dir = os.path.join(VEGETATION_ROOT, spec["name"])
    os.makedirs(out_dir, exist_ok=True)
    texture_path = os.path.join(out_dir, spec["name"] + "_Diffuse.png")
    generate_atlas(texture_path, spec)

    builder = MeshBuilder()
    kind = spec["kind"]
    if kind in ("pine", "young_pine"):
        build_pine(builder, spec, kind == "young_pine")
    elif kind == "birch":
        build_birch(builder, spec)
    elif kind == "alder":
        build_alder_willow(builder, spec)
    else:
        build_broadleaf(builder, spec)

    # Put the complete crown/trunk shell above a precise zero-height base pivot.
    base_y = min(point[1] for point in builder.vertices)
    if abs(base_y) > 1e-7:
        builder.vertices = [(x, y - base_y, z) for x, y, z in builder.vertices]
    mesh = mesh_from_builder(spec["name"], builder, spec)
    material = create_material(spec["name"], texture_path)
    mesh.materials.append(material)
    obj = bpy.data.objects.new(spec["name"], mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = (0.0, 0.0, 0.0)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.scale = (1.0, 1.0, 1.0)
    obj.color = (*[c / 255.0 for c in spec["leaf"]], 1.0)
    obj["Species"] = kind
    obj["GroundPivotY"] = 0.0
    obj["ForwardAxis"] = "-Z"
    obj["MeshFaceCount"] = len(mesh.polygons)
    obj["MeshTriangleCount"] = sum(len(poly.vertices) - 2 for poly in mesh.polygons)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)

    # Save the editable source and export only its single mesh object.
    blend_path = os.path.join(out_dir, spec["name"] + ".blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    fbx_path = os.path.join(out_dir, spec["name"] + ".fbx")
    bpy.ops.export_scene.fbx(
        filepath=fbx_path,
        use_selection=True,
        global_scale=1.0,
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_ALL",
        axis_forward="-Z",
        axis_up="Y",
        bake_space_transform=False,
        mesh_smooth_type="FACE",
        use_mesh_modifiers=True,
        add_leaf_bones=False,
        embed_textures=False,
        path_mode="RELATIVE",
    )
    coords = [Vector(co) for co in builder.vertices]
    min_y = min(v.y for v in coords)
    max_y = max(v.y for v in coords)
    extent = (max(v.x for v in coords) - min(v.x for v in coords), max_y - min_y,
              max(v.z for v in coords) - min(v.z for v in coords))
    print("VEGETATION_ASSET {} verts={} faces={} tris={} dimensions=({:.3f},{:.3f},{:.3f}) baseY={:.5f} uv={} color={} fbx={} png={}".format(
        spec["name"], len(mesh.vertices), len(mesh.polygons), obj["MeshTriangleCount"], *extent, min_y,
        len(mesh.uv_layers), len(mesh.color_attributes), os.path.getsize(fbx_path), os.path.getsize(texture_path)))


def main():
    os.makedirs(VEGETATION_ROOT, exist_ok=True)
    for spec in SPECIES:
        build_one(spec)
    print("Built all {} vegetation species.".format(len(SPECIES)))


if __name__ == "__main__":
    main()
