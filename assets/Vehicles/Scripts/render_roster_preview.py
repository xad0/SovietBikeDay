"""Render a neutral preview for one model or every model in the manifest."""
import bpy, json, math, os, sys
from mathutils import Matrix, Vector

ROOT=os.path.abspath(os.path.join(os.path.dirname(__file__),".."))

def camera_rotation(origin,target):
    forward=(Vector(target)-Vector(origin)).normalized()
    up=Vector((0,1,0)); right=forward.cross(up).normalized(); up=right.cross(forward).normalized()
    return Matrix((right,up,-forward)).transposed().to_quaternion()

def area(scene,name,loc,power,size):
    d=bpy.data.lights.new(name,"AREA"); d.energy=power; d.shape="DISK"; d.size=size
    o=bpy.data.objects.new(name,d); scene.collection.objects.link(o); o.location=loc
    o.rotation_euler=(Vector((0,.72,0))-o.location).to_track_quat("-Z","Y").to_euler()

def render(blend,out,view="side"):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.wm.open_mainfile(filepath=os.path.abspath(blend))
    scene=bpy.context.scene; scene.render.engine="BLENDER_EEVEE"
    scene.render.resolution_x=1100; scene.render.resolution_y=740; scene.render.resolution_percentage=100
    scene.render.image_settings.file_format="PNG"; scene.render.film_transparent=False
    scene.world=bpy.data.worlds.new("Preview World"); scene.world.color=(.12,.12,.12)
    mat=bpy.data.materials.new("Preview Ground"); mat.diffuse_color=(.12,.14,.13,1)
    bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,0),rotation=(math.pi/2,0,0))
    bpy.context.object.name="Preview Ground"; bpy.context.object.data.materials.append(mat)
    area(scene,"Key",(3.8,4.4,2.2),700,4); area(scene,"Fill",(-3.0,2.8,-2.5),480,3.5); area(scene,"Rim",(-1.0,3.8,3.0),620,2.8)
    camd=bpy.data.cameras.new("Preview Camera"); cam=bpy.data.objects.new("Preview Camera",camd); scene.collection.objects.link(cam)
    cam.location={"side":(5.8,1.9,.15),"front":(4.7,2.0,4.2),"rear":(4.7,2.0,-4.2)}.get(view,(5.8,1.9,.15))
    cam.rotation_mode="QUATERNION"; cam.rotation_quaternion=camera_rotation(cam.location,(0,.70,0))
    camd.type="ORTHO"; camd.ortho_scale=3.35 if view=="side" else 4.2; scene.camera=cam
    scene.view_settings.view_transform="AgX"; scene.render.filepath=os.path.abspath(out)
    bpy.ops.render.render(write_still=True); print("Rendered",out,flush=True)

def main():
    args=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    if not args: raise SystemExit("Pass a .blend path, or --all after Blender's -- separator.")
    if args[0]=="--all":
        with open(os.path.join(ROOT,"starter_roster_manifest.json"),encoding="utf-8") as f: items=json.load(f)
        for item in items:
            folder=os.path.join(ROOT,item["folder"]); stem=item["folder"]
            render(os.path.join(folder,stem+".blend"),os.path.join(folder,stem+"_preview.png"),"side")
    else:
        blend=os.path.abspath(args[0]); out=os.path.abspath(args[1] if len(args)>1 else blend.replace(".blend","_preview.png")); view=args[2] if len(args)>2 else "side"
        render(blend,out,view)

if __name__=="__main__": main()
