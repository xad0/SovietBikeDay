"""Render an import-based five-species contact sheet for visual QA."""

import bpy
import math
import os
from mathutils import Vector

root = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
output = os.environ.get("VEGETATION_PREVIEW_OUT", os.path.join(root, "vegetation_preview.png"))
names = ("Pine_Tall", "Pine_Young", "Birch_Mature", "Alder_Willow", "Broadleaf_Mixed")
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.render.engine = "BLENDER_EEVEE"
bpy.context.scene.eevee.taa_render_samples = 32
bpy.context.scene.render.resolution_x = 1500
bpy.context.scene.render.resolution_y = 850
bpy.context.scene.render.resolution_percentage = 100
bpy.context.scene.render.image_settings.file_format = "PNG"
bpy.context.scene.render.film_transparent = False
bpy.context.scene.view_settings.view_transform = "AgX"
bpy.context.scene.render.filepath = output

positions = [-22, -11, 0, 11, 22]
for name, x in zip(names, positions):
    path = os.path.join(root, "assets", "Vegetation", name, name + ".fbx")
    bpy.ops.import_scene.fbx(filepath=path)
    for obj in list(bpy.context.selected_objects):
        if obj.type == "MESH":
            obj.name = name
            obj.location.x = x
            obj.location.y = 0
            obj.location.z = 0

ground_mesh = bpy.data.meshes.new("PreviewGroundMesh")
ground_mesh.from_pydata([(-36, 0, -18), (36, 0, -18), (36, 0, 18), (-36, 0, 18)], [], [(0, 1, 2, 3)])
ground = bpy.data.objects.new("PreviewGround", ground_mesh)
bpy.context.collection.objects.link(ground)
ground.location.y = -0.08
ground_mat = bpy.data.materials.new("MutedFieldPreview")
ground_mat.diffuse_color = (0.19, 0.22, 0.17, 1)
ground.data.materials.append(ground_mat)

world = bpy.data.worlds.new("OvercastBalticSky")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.35, 0.39, 0.33, 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.6
bpy.context.scene.world = world

sun_data = bpy.data.lights.new("SoftOvercastSun", type="AREA")
sun_data.energy = 4300
sun_data.shape = "DISK"
sun_data.size = 18
sun = bpy.data.objects.new("SoftOvercastSun", sun_data)
bpy.context.collection.objects.link(sun)
sun.location = (-18, 35, -20)
sun.rotation_euler = (math.radians(25), 0, math.radians(-28))

camera_data = bpy.data.cameras.new("VegetationPreviewCamera")
camera = bpy.data.objects.new("VegetationPreviewCamera", camera_data)
bpy.context.collection.objects.link(camera)
camera.location = (0, 18, -48)
target = Vector((0, 12, 0))
camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
camera.data.type = "ORTHO"
camera.data.ortho_scale = 68
bpy.context.scene.camera = camera
bpy.ops.render.render(write_still=True)
print("VEGETATION_PREVIEW " + output)
