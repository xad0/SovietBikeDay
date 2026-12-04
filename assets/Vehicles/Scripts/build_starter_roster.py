"""Build ten fictionalized Soviet/Eastern-European starter bikes in Blender.

The models are original game-ready interpretations built from low-poly mesh
components. Coordinates use X=width, Y=up, Z=length (front is +Z), with source
units in approximate meters and a meter-to-stud conversion on FBX export. Outputs are isolated under
assets/Vehicles/<InGameName>/ and never touch the existing Delta asset.
"""
import bpy
import math
import os
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
STUDS_PER_METER = 3.5714285714  # Roblox world convention used by this vehicle pack.

MODELS = [
    dict(folder="Moped_Delta_Refined", name="Delta RMR 24", label="DELTA", kind="moped", color=(.73,.13,.10,1), wheel=.33, base=1.45, seat=.86, tank=.29, engine=.15, cylinders=1, exhaust=1, tank_shape="long", rack=True, pedals=False, lamp="round", dualshock=True, enclosed_chain=True, side_panels=True, displacement_badge="V-50", accent=(.86,.84,.77,1)),
    dict(folder="Ring_R13", name="Ring R-13", label="RING", kind="moped", color=(0.72,.10,.08,1), wheel=.30, base=1.32, seat=.79, tank=.25, engine=.13, cylinders=1, exhaust=1, tank_shape="slim", rack=True, pedals=False, lamp="round", accent=(.91,.88,.78,1)),
    dict(folder="Vierh_V6", name="Vierh V-6", label="VIERH", kind="moped", color=(.90,.30,.06,1), wheel=.31, base=1.36, seat=.84, tank=.24, engine=.13, cylinders=1, exhaust=1, tank_shape="step", rack=False, pedals=True, lamp="square", accent=(.88,.12,.07,1)),
    dict(folder="Karp_K2", name="Karp K-2", label="KARP", kind="moped", color=(.88,.22,.05,1), wheel=.32, base=1.40, seat=.87, tank=.29, engine=.15, cylinders=1, exhaust=1, tank_shape="long", rack=True, pedals=False, lamp="square", high_exhaust=True, accent=(.94,.79,.18,1)),
    dict(folder="Misk_M112", name="Misk M-112", label="MISK", kind="lightbike", color=(.10,.33,.62,1), wheel=.34, base=1.50, seat=.91, tank=.34, engine=.20, cylinders=1, exhaust=1, tank_shape="teardrop", rack=True, pedals=False, lamp="round", dualshock=True, displacement_badge="125", accent=(.88,.89,.82,1)),
    dict(folder="Kolhoz_K3M", name="Kolhoz K-3M", label="KOLHOZ", kind="standard", color=(.89,.70,.10,1), wheel=.35, base=1.54, seat=.94, tank=.36, engine=.25, cylinders=1, exhaust=1, tank_shape="classic", rack=False, pedals=False, lamp="round", dualshock=True, displacement_badge="175", accent=(.08,.22,.58,1)),
    dict(folder="Pish_Planeta302", name="Pish Planeta-3.02", label="PLANETA", kind="standard", color=(.08,.35,.68,1), wheel=.36, base=1.58, seat=.96, tank=.38, engine=.29, cylinders=1, exhaust=1, tank_shape="angular", rack=False, pedals=False, lamp="round", dualshock=True, displacement_badge="350", accent=(.88,.87,.82,1)),
    dict(folder="Pish_Jupiter302", name="Pish Jupiter-3.02", label="JUPITER", kind="standard", color=(.17,.40,.62,1), wheel=.36, base=1.60, seat=.96, tank=.38, engine=.27, cylinders=2, exhaust=2, tank_shape="angular", rack=False, pedals=False, lamp="round", dualshock=True, displacement_badge="350", accent=(.86,.16,.11,1)),
    dict(folder="Javo_350Type634", name="Javo 350 Type 634", label="JAVO 350", kind="classic", color=(.72,.055,.045,1), wheel=.36, base=1.62, seat=.95, tank=.39, engine=.27, cylinders=2, exhaust=2, tank_shape="javo", rack=False, pedals=False, lamp="round", dualshock=True, displacement_badge="350", chrome_fenders=True, enclosed_chain=True, accent=(.92,.78,.13,1)),
    dict(folder="Yar_Y6736", name="Yar Y-67/36", label="YAR 650", kind="sidecar", color=(.18,.27,.21,1), wheel=.39, base=1.72, seat=.98, tank=.39, engine=.34, cylinders=2, exhaust=2, tank_shape="utility", rack=False, pedals=False, lamp="round", dualshock=True, displacement_badge="650", sidecar=True, accent=(.72,.72,.63,1)),
    dict(folder="Dipper_D16", name="Dipper D-16", label="DIPPER 16", kind="sidecar", color=(.42,.45,.37,1), wheel=.39, base=1.75, seat=.98, tank=.40, engine=.35, cylinders=2, exhaust=2, tank_shape="utility", rack=False, pedals=False, lamp="round", dualshock=True, displacement_badge="650", sidecar=True, driven_sidecar=True, accent=(.15,.20,.14,1)),
]

def material(name, color, metallic=0.0, rough=.45):
    m=bpy.data.materials.new(name); m.diffuse_color=color
    m.use_nodes=True; p=m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value=color
    p.inputs["Metallic"].default_value=metallic; p.inputs["Roughness"].default_value=rough
    return m

def add_mat(obj, mat):
    obj.data.materials.clear(); obj.data.materials.append(mat)
    for poly in getattr(obj.data,"polygons",[]): poly.material_index=0
    return obj

def finish(obj, name, mat, bevel=0):
    obj.name=name; add_mat(obj,mat)
    if bevel and obj.type=="MESH":
        mod=obj.modifiers.new("Soft machined edges","BEVEL"); mod.width=bevel; mod.segments=2
        bpy.context.view_layer.objects.active=obj; obj.select_set(True); bpy.ops.object.modifier_apply(modifier=mod.name); obj.select_set(False)
    for p in getattr(obj.data,"polygons",[]): p.use_smooth=True
    return obj

def box(name, pos, dims, mat, bevel=.02):
    bpy.ops.mesh.primitive_cube_add(size=1, location=pos); o=bpy.context.object
    o.dimensions=dims; bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return finish(o,name,mat,min(bevel,min(dims)*.22) if bevel else 0)

def sphere(name,pos,scale,mat,segments=20,rings=12):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments,ring_count=rings,radius=1,location=pos)
    o=bpy.context.object; o.scale=scale; bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return finish(o,name,mat)

def cylinder(name,a,b,r,mat,verts=16,r2=None):
    va,vb=Vector(a),Vector(b); d=vb-va
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=(r if r2 is None else r2), depth=d.length, location=(va+vb)/2)
    o=bpy.context.object; o.rotation_mode="QUATERNION"; o.rotation_quaternion=d.to_track_quat("Z","Y")
    return finish(o,name,mat)

def torus(name, center, major, minor, mat, axis="X", major_segments=32, minor_segments=8):
    bpy.ops.mesh.primitive_torus_add(major_segments=major_segments,minor_segments=minor_segments,major_radius=major,minor_radius=minor,location=center)
    o=bpy.context.object
    if axis=="X": o.rotation_euler[1]=math.pi/2
    elif axis=="Y": o.rotation_euler[0]=math.pi/2
    return finish(o,name,mat)

def beam(name,a,b,r,mat): return cylinder(name,a,b,r,mat,12)

def curved_tube(name, points, radius, mat):
    data=bpy.data.curves.new(name,"CURVE"); data.dimensions="3D"; data.resolution_u=1
    data.bevel_depth=radius; data.bevel_resolution=2
    spline=data.splines.new("POLY"); spline.points.add(len(points)-1)
    for p,co in zip(spline.points,points): p.co=(co[0],co[1],co[2],1)
    obj=bpy.data.objects.new(name,data); bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active=obj; obj.select_set(True); bpy.ops.object.convert(target="MESH"); obj=bpy.context.object; obj.select_set(False)
    return finish(obj,name,mat)

def text_mesh(text, name, pos, size, mat, side=1):
    cv=bpy.data.curves.new(name,"FONT"); cv.body=text; cv.size=size; cv.resolution_u=2; cv.extrude=.00035; cv.bevel_depth=0; cv.bevel_resolution=0
    ob=bpy.data.objects.new(name,cv); bpy.context.collection.objects.link(ob)
    ob.location=pos
    # Face outward from each flank; baseline runs along the bike's length.
    axis_x=Vector((0,0,-1 if side>0 else 1)); axis_y=Vector((0,1,0)); axis_z=Vector((1 if side>0 else -1,0,0))
    ob.rotation_mode="QUATERNION"; ob.rotation_quaternion=Matrix((axis_x,axis_y,axis_z)).transposed().to_quaternion()
    bpy.context.view_layer.objects.active=ob; ob.select_set(True); bpy.ops.object.convert(target="MESH"); ob=bpy.context.object; ob.select_set(False)
    return finish(ob,name,mat)

def build_wheel(tag,z,r,front,m):
    y=r+.045; x=0
    torus(tag+" tire",(x,y,z),r*.83,r*.17,m["rubber"])
    torus(tag+" rim bead L",(-.065,y,z),r*.70,.018,m["chrome"])
    torus(tag+" rim bead R",(.065,y,z),r*.70,.018,m["chrome"])
    cylinder(tag+" hub",(-.105,y,z),(.105,y,z),r*.19,m["alloy"],20)
    cylinder(tag+" brake drum",(-.13,y,z),(-.095,y,z),r*.28,m["alloy"],24)
    cylinder(tag+" axle",(-.18,y,z),(.18,y,z),.022,m["steel"],12)
    for side in (-1,1):
        for i in range(12):
            a=i*math.tau/12
            inner=(side*.10,y+math.sin(a)*r*.17,z+math.cos(a)*r*.17)
            outer=(side*.065,y+math.sin(a+.14)*r*.70,z+math.cos(a+.14)*r*.70)
            beam(tag+" spoke",inner,outer,.0045,m["chrome"])
    # Sparse raised tread bars retain the rubber silhouette without excess polygons.
    for i in range(32):
        a=i*math.tau/32; yy=y+math.sin(a)*r*.98; zz=z+math.cos(a)*r*.98
        beam(tag+" tread",(-.065,yy,zz),(.065,yy,zz),.004,m["rubber"])
    return y

def build_engine(tag, cfg, y, m):
    e=cfg["engine"]
    box(tag+" crankcase",(0,y,0),(e*1.7,e*1.35,e*1.25),m["alloy"],e*.15)
    for side in (-1,1):
        cylinder(tag+" clutch cover",(side*e*.88,y,0),(side*e*1.02,y,0),e*.53,m["steel"],24)
        cylinder(tag+" cover boss",(side*e*1.02,y,0),(side*e*1.08,y,0),e*.19,m["chrome"],16)
    count=cfg["cylinders"]
    if cfg["kind"]=="sidecar":
        # Horizontal opposed cylinders distinguish the Ural/Dnepr boxer twins.
        cy=y+.10
        for side in (-1,1):
            start=side*e*.45; end=side*e*1.38
            cylinder(tag+" boxer cylinder barrel",(start,cy,0),(end,cy,0),e*.37,m["alloy"],20)
            for j in range(7):
                x=side*(e*.54+j*e*.105)
                cylinder(tag+" boxer cooling fin",(x,cy-e*.43,0),(x,cy+e*.43,0),e*(.40-j*.008),m["steel"],20)
            box(tag+" boxer cylinder head",(side*e*1.48,cy,0),(e*.22,e*.91,e*.75),m["alloy"],.012)
            cylinder(tag+" boxer plug",(side*e*1.50,cy+.20,.06),(side*e*1.72,cy+.20,.06),.018,m["brass"],10)
    else:
        for i in range(count):
            x=(i-(count-1)/2)*e*.88
            cy=y+e*.95
            cylinder(tag+" cylinder barrel",(x,cy,0),(x,cy+e*.88,0),e*.37,m["alloy"],20)
            for j in range(7):
                fy=cy+e*(.16+j*.105)
                cylinder(tag+" cooling fin",(x-e*.43,fy,0),(x+e*.43,fy,0),e*(.40-j*.008),m["steel"],20)
            box(tag+" cylinder head",(x,cy+e*.98,0),(e*.91,e*.22,e*.75),m["alloy"],.012)
            for j in (-1,1): cylinder(tag+" plug",(x+j*e*.23,cy+e*1.03,.06),(x+j*e*.23,cy+e*1.25,.06),.018,m["brass"],10)
    # carburettor, intake and starter hardware
    box(tag+" carburettor",(.0,y+.15,.25),(e*.35,e*.42,e*.33),m["brass"],.008)
    beam(tag+" intake",(0,y+.34,.18),(0,y+.58,.04),.035,m["steel"])
    beam(tag+" kick lever",(.18,y-.18,.03),(.26,y-.35,.24),.018,m["chrome"])
    box(tag+" kick pad",(.25,y-.36,.23),(.12,.035,.08),m["rubber"],.012)

def build_sidecar(cfg,yf,yr,mats):
    # Sidecar sits to rider's right. Tub has an open visible cockpit, fender,
    # separate suspension and wheel; Dipper adds the driven hub/shaft.
    x=.82; z=-.10; wheelr=cfg["wheel"]*.88; wy=wheelr+.045; wz=z-.30
    box(cfg["name"]+" sidecar chassis",(x,.38,z),(.62,.13,.96),mats["frame"],.05)
    box(cfg["name"]+" sidecar tub",(x,.66,z),(.78,.44,1.13),mats["body"],.12)
    box(cfg["name"]+" tub floor",(x,.49,z),(.66,.035,.96),mats["seat"],.02)
    # Recessed open cockpit rim and padded interior.
    for xx in (x-.38,x+.38): beam(cfg["name"]+" cockpit lip",(xx,.90,z-.52),(xx,.90,z+.52),.035,mats["chrome"])
    for zz in (z-.52,z+.52): beam(cfg["name"]+" cockpit lip",(x-.38,.90,zz),(x+.38,.90,zz),.035,mats["chrome"])
    box(cfg["name"]+" sidecar seat",(x,.68,z-.08),(.48,.14,.43),mats["seat"],.06)
    torus(cfg["name"]+" sidecar tire",(x,wy,wz),wheelr*.83,wheelr*.17,mats["rubber"])
    torus(cfg["name"]+" sidecar rim",(x,wy,wz),wheelr*.66,.018,mats["chrome"])
    cylinder(cfg["name"]+" sidecar hub",(x-.12,wy,wz),(x+.12,wy,wz),wheelr*.22,mats["alloy"],20)
    for i in range(12):
        a=i*math.tau/12
        beam(cfg["name"]+" sidecar spoke",(x-.08,wy,wz),(x+.08,wy+math.sin(a)*wheelr*.65,wz+math.cos(a)*wheelr*.65),.005,mats["chrome"])
    # Continuous curved fender follows the wheel crown.
    fender_points=[]
    for i in range(25):
        a=math.radians(25+i*130/24)
        fender_points.append((x,wy+math.sin(a)*(wheelr+.055),wz+math.cos(a)*(wheelr+.055)))
    curved_tube(cfg["name"]+" sidecar fender",fender_points,.027,mats["body"])
    for attach_z in (-.40,.31):
        beam(cfg["name"]+" sidecar strut",(.30,.43,attach_z),(x-.08,.43,attach_z),.025,mats["chrome"])
    cylinder(cfg["name"]+" sidecar shock",(x-.04,.44,wz),(x-.04,wy+.12,wz),.035,mats["steel"],12)
    for j in range(5): torus(cfg["name"]+" shock spring",(x-.04,wy+.17+j*.035,wz),.045,.008,mats["chrome"],axis="Z",major_segments=12,minor_segments=6)
    sphere(cfg["name"]+" sidecar lamp",(x,.78,z+.58),(.10,.10,.04),mats["lamp"])
    if cfg.get("driven_sidecar"):
        beam(cfg["name"]+" drive shaft",(.34,.39,-.35),(x-.08,.39,wz),.026,mats["steel"])

def build(cfg):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    name=cfg["name"]
    mats={
        "body":material(name+" enamel",cfg["color"],.18,.28),
        "accent":material(name+" accent",cfg["accent"],.20,.30),
        "frame":material(name+" frame",(.065,.075,.07,1),.30,.34),
        "alloy":material(name+" cast alloy",(.40,.43,.42,1),.72,.31),
        "steel":material(name+" steel",(.58,.60,.58,1),.82,.22),
        "chrome":material(name+" chrome",(.80,.82,.79,1),.92,.15),
        "rubber":material(name+" tire rubber",(.035,.037,.034,1),0,.84),
        "seat":material(name+" saddle",(.045,.035,.031,1),0,.68),
        "brass":material(name+" brass",(.59,.39,.13,1),.72,.27),
        "lamp":material(name+" headlamp glass",(.84,.88,.77,1),.10,.18),
        "redlamp":material(name+" tail lamp",(.55,.025,.018,1),.05,.22),
    }
    r=cfg["wheel"]; wb=cfg["base"]; zf=wb*.49; zr=-wb*.51
    yf=build_wheel(name+" front",zf,r,True,mats); yr=build_wheel(name+" rear",zr,r,False,mats)
    # Steering stem, handlebar yoke, telescopic fork and gaiters.
    head=(0,.91,zf-.16); top=(0,1.12,zf+.07)
    beam(name+" head tube",(0,.74,zf-.15),(0,1.12,zf+.09),.065,mats["frame"])
    beam(name+" top backbone",(0,.97,zf-.02),(0,.78,zr+.12),.055,mats["frame"])
    for side in (-1,1):
        beam(name+" down tube",(side*.035,1.00,zf-.02),(side*.18,.47,.02),.035,mats["frame"])
        beam(name+" lower cradle",(side*.18,.47,.02),(side*.12,.45,zr+.03),.03,mats["frame"])
        beam(name+" seat stay",(side*.09,.65,zr+.05),(side*.17,cfg["seat"]-.12,zr+.20),.027,mats["frame"])
        beam(name+" chain stay",(side*.10,.48,zr+.01),(side*.18,yr,zr),.027,mats["frame"])
        beam(name+" fork slider",(side*.09,1.02,zf+.03),(side*.12,yf+.02,zf),.048,mats["chrome"])
        beam(name+" fork lower",(side*.12,yf+.02,zf),(side*.12,yf+.04,zf),.063,mats["body"])
        # Coil-over shock with a clear plated spring.
        if cfg.get("dualshock",True):
            a=(side*.20,cfg["seat"]-.10,zr+.28); b=(side*.20,yr+.08,zr+.04)
            beam(name+" rear damper",a,b,.032,mats["steel"])
            for j in range(7):
                t=(j+.5)/7; p=Vector(a).lerp(Vector(b),t); p.x+=side*.012*(1 if j%2 else -1)
                torus(name+" rear spring",p,.048,.009,mats["chrome"],axis="Z",major_segments=10,minor_segments=6)
    # Rear fork/swingarm and wheel guards.
    beam(name+" swingarm pivot",(-.19,.49,.03),(.19,.49,.03),.037,mats["steel"])
    for side in (-1,1): beam(name+" swingarm",(side*.16,.49,.02),(side*.15,yr,zr),.034,mats["frame"])
    # Continuous fender arches follow the wheel crowns.
    for z,wy,rr,tag in ((zf,yf,r,"front"),(zr,yr,r,"rear")):
        fender_points=[]
        for i in range(25):
            a=math.radians(25+i*130/24)
            fender_points.append((0,wy+math.sin(a)*(rr+.06),z+math.cos(a)*(rr+.06)))
        curved_tube(name+" "+tag+" fender",fender_points,.028,mats["chrome"] if cfg.get("chrome_fenders") else mats["body"])
    # The model-specific fuel tank silhouettes are distinct mesh forms/colors.
    tank_y=cfg["seat"]+.20; tank_z=.16; tw=cfg["tank"]
    shape=cfg["tank_shape"]
    if shape in ("slim","long"):
        sphere(name+" sculpted fuel tank",(0,tank_y,tank_z),(tw*.70,.16,.40 if shape=="long" else .33),mats["body"],24,16)
        if shape=="long":
            sphere(name+" tank rear lobe",(0,tank_y-.01,tank_z-.20),(tw*.65,.125,.22),mats["body"])
    elif shape=="step":
        box(name+" pressed steel step tank",(0,tank_y,tank_z),(tw*1.55,.30,.53),mats["body"],.11)
        box(name+" tank knee panel",(0,tank_y-.08,tank_z-.18),(tw*1.62,.12,.26),mats["accent"],.05)
    elif shape=="javo":
        sphere(name+" teardrop tank",(0,tank_y,tank_z),(tw*.78,.19,.40),mats["body"],24,16)
        sphere(name+" chrome tank crown",(0,tank_y+.095,tank_z+.05),(tw*.50,.025,.24),mats["accent"])
    elif shape=="angular":
        box(name+" pressed angular tank",(0,tank_y,tank_z),(tw*1.55,.31,.56),mats["body"],.08)
        for side in (-1,1): box(name+" tank knee scallop",(side*tw*.69,tank_y-.07,tank_z-.12),(.035,.16,.27),mats["accent"],.018)
    elif shape=="utility":
        sphere(name+" broad utility tank",(0,tank_y,tank_z),(tw*.82,.19,.41),mats["body"],24,16)
        box(name+" tank center rib",(0,tank_y+.15,tank_z),(tw*.12,.025,.53),mats["accent"],.01)
    else:
        sphere(name+" commuter tank",(0,tank_y,tank_z),(tw*.72,.17,.37),mats["body"],24,16)
    cylinder(name+" fuel cap",(0,tank_y+.16,tank_z),(0,tank_y+.19,tank_z),.052,mats["chrome"],24)
    # Legible fictional make badges, baked as lightweight mesh geometry.
    badge_size=.055 if len(cfg["label"])>5 else .075
    for side in (-1,1): text_mesh(cfg["label"],name+" tank badge",(side*(tw*.78+.004),tank_y-.025,tank_z+.10),badge_size,mats["accent"],side)
    # Saddle and rear support frame.
    sphere(name+" saddle",(0,cfg["seat"],zr+.35),(.23,.09,.37),mats["seat"],24,12)
    # Distinctive one/twin cylinder engines and exposed mechanical controls.
    engine_y=.54 if cfg["kind"]=="moped" else .59
    build_engine(name,cfg,engine_y,mats)
    # Exhaust count/routes; high-shielded moped version follows the frame up.
    for i in range(cfg["exhaust"]):
        side=1 if i%2==0 else -1; lift=.28 if cfg.get("high_exhaust") else 0
        start=(side*cfg["engine"]*.44,engine_y+.10,.0)
        elbow=(side*.28,engine_y-.04,-.38)
        end=(side*.34,engine_y-.01 if not lift else .94,zr+.16)
        beam(name+" exhaust header",start,elbow,.035,mats["chrome"])
        beam(name+" exhaust pipe",elbow,end,.043,mats["chrome"])
        beam(name+" muffler",end,(end[0],end[1]+lift,zr-.27),.075,mats["steel"],)
        cylinder(name+" exhaust outlet",(side*.34,end[1]+lift,zr-.27),(side*.34,end[1]+lift,zr-.33),.055,mats["chrome"],20)
        if cfg.get("high_exhaust"):
            box(name+" perforated heat shield",(side*.34,end[1]+lift,zr-.08),(.16,.10,.35),mats["accent"],.025)
            for k in range(5): sphere(name+" shield slot",(side*.425,end[1]+lift-.025,zr-.21+k*.06),(.006,.014,.012),mats["frame"],8,6)
    # Chain and sprockets visible on drive side, with straight upper/lower runs.
    cylinder(name+" engine sprocket",(.20,.54,.04),(.24,.54,.04),.12,mats["steel"],24)
    chain_x=.238; chain_r=.135; front_c=(.54,.04); rear_c=(yr,zr)
    beam(name+" drive chain upper",(chain_x,front_c[0]+chain_r,front_c[1]),(chain_x,rear_c[0]+chain_r,rear_c[1]),.012,mats["frame"])
    beam(name+" drive chain lower",(chain_x,rear_c[0]-chain_r,rear_c[1]),(chain_x,front_c[0]-chain_r,front_c[1]),.012,mats["frame"])
    for center,angles,prefix in ((front_c,range(270,451,15),"front"),(rear_c,range(90,271,15),"rear")):
        for i,deg in enumerate(angles[:-1]):
            a=math.radians(deg); b=math.radians(angles[i+1])
            p1=(chain_x,center[0]+math.sin(a)*chain_r,center[1]+math.cos(a)*chain_r)
            p2=(chain_x,center[0]+math.sin(b)*chain_r,center[1]+math.cos(b)*chain_r)
            beam(name+" drive chain "+prefix,p1,p2,.012,mats["frame"])
    if cfg.get("enclosed_chain"):
        chain_center_y=(front_c[0]+rear_c[0])/2
        chain_center_z=(front_c[1]+rear_c[1])/2
        box(name+" enclosed chain guard",(.255,chain_center_y,chain_center_z),(.045,.075,abs(zr-.04)+.10),mats["steel"],.025)
    # Handlebar with grips, levers, mirrors, and model-specific headlamp.
    beam(name+" handlebar",(-.39,1.17,zf+.12),(.39,1.17,zf+.12),.022,mats["chrome"])
    for side in (-1,1):
        cylinder(name+" rubber grip",(side*.39,1.17,zf+.12),(side*.53,1.17,zf+.12),.036,mats["rubber"],16)
        beam(name+" brake lever",(side*.34,1.17,zf+.12),(side*.53,1.14,zf+.08),.012,mats["chrome"])
        beam(name+" mirror stem",(side*.28,1.18,zf+.11),(side*.34,1.40,zf+.09),.012,mats["chrome"])
        sphere(name+" mirror",(side*.35,1.42,zf+.09),(.075,.052,.022),mats["chrome"],16,8)
    if cfg["lamp"]=="square":
        box(name+" rectangular headlamp",(0,1.11,zf+.20),(.27,.22,.13),mats["steel"],.045)
        box(name+" headlamp glass",(0,1.11,zf+.271),(.22,.17,.015),mats["lamp"],.025)
    else:
        sphere(name+" headlamp shell",(0,1.10,zf+.19),(.17,.17,.12),mats["chrome"],24,16)
        sphere(name+" headlamp glass",(0,1.10,zf+.29),(.13,.13,.025),mats["lamp"],20,12)
    for side in (-1,1):
        sphere(name+" indicator",(side*.22,1.02,zf+.17),(.045,.045,.04),mats["accent"],12,8)
    box(name+" tail lamp",(0,cfg["seat"]-.06,zr-.17),(.12,.09,.055),mats["redlamp"],.02)
    # Model-specific covers and practical luggage hardware.
    for side in (-1,1):
        if cfg["kind"]!="moped" or cfg.get("side_panels"):
            sphere(name+" side cover",(side*.235,.77,zr+.60),(.035,.13,.25),mats["accent"],20,12)
            text_mesh(cfg.get("displacement_badge",str(round(cfg["engine"]*1000))),name+" displacement badge",(side*.27,.75,zr+.58),.055,mats["chrome"],side)
        if cfg.get("rack"):
            beam(name+" rack rail",(side*.17,cfg["seat"]+.13,zr+.48),(side*.17,cfg["seat"]+.13,zr-.36),.018,mats["chrome"])
            for zz in (zr+.45,zr+.05,zr-.32): beam(name+" rack crossbar",(-.18,cfg["seat"]+.13,zz),(.18,cfg["seat"]+.13,zz),.015,mats["chrome"])
        beam(name+" footpeg",(side*.30,.45,-.02),(side*.43,.45,-.02),.027,mats["rubber"])
    if cfg.get("pedals"):
        for side in (-1,1):
            beam(name+" pedal crank",(side*.22,.49,.02),(side*.42,.49,.02),.018,mats["steel"])
            beam(name+" pedal",(side*.42,.49,-.04),(side*.42,.49,.08),.025,mats["rubber"])
    if cfg.get("sidecar"): build_sidecar(cfg,yf,yr,mats)
    # Root marker/camera-free presentation; export selected geometry only.
    root=bpy.data.objects.new(name,None); bpy.context.collection.objects.link(root); root.empty_display_type="PLAIN_AXES"
    root["InGameName"]=name; root["VisualReference"]={"Delta RMR 24":"Existing Delta RMR 24 default","Ring R-13":"Riga-13","Vierh V-6":"Verkhovyna-6","Karp K-2":"Karpaty-2","Misk M-112":"Minsk MMVZ-3.112","Kolhoz K-3M":"Voskhod-3M","Pish Planeta-3.02":"IZH Planeta-3.02","Pish Jupiter-3.02":"IZH Jupiter-3.02","Javo 350 Type 634":"Jawa 350 Type 634","Yar Y-67/36":"Ural M-67-36","Dipper D-16":"Dnepr MT-16"}[name]
    meshes=[o for o in bpy.context.scene.objects if o.type=="MESH"]
    for o in meshes: o.parent=root
    # Preserve the editable, component-level source in .blend. Roblox imports
    # the optimized FBX as one skinned-free MeshPart with material regions.
    bpy.context.view_layer.update()
    bb=[o.matrix_world @ Vector(c) for o in meshes for c in o.bound_box]
    dims=[max(v[i] for v in bb)-min(v[i] for v in bb) for i in range(3)]
    verts=sum(len(o.data.vertices) for o in meshes); faces=sum(len(o.data.polygons) for o in meshes)
    root.select_set(True)
    for o in meshes: o.select_set(True)
    bpy.context.view_layer.objects.active=root
    out=os.path.join(ROOT,cfg["folder"]); os.makedirs(out,exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out,cfg["folder"]+".blend"))
    root.select_set(False)
    def assembly(obj):
        n=obj.name.lower()
        if "sidecar" in n:
            if any(s in n for s in ("tire","rim","hub","spoke","shock","fender")): return "SidecarWheel"
            return "SidecarBody"
        if any(s in n for s in ("front tire","front rim","front hub","front brake drum","front axle","front spoke","front tread")): return "FrontWheel"
        if any(s in n for s in ("rear tire","rear rim","rear hub","rear brake drum","rear axle","rear spoke","rear tread")): return "RearWheel"
        if any(s in n for s in ("fork slider","fork lower","handlebar","rubber grip","brake lever","mirror","headlamp","indicator")): return "SteeringAssembly"
        if any(s in n for s in ("crankcase","cylinder barrel","cooling fin","cylinder head","plug","clutch cover","cover boss","carburettor","intake","kick lever","kick pad","exhaust","engine sprocket","drive chain","enclosed chain guard")): return "PowertrainVisual"
        if any(s in n for s in ("fuel tank","tank ","fuel cap")): return "FuelTank"
        if any(s in n for s in ("saddle","side cover","tail lamp","displacement badge")): return "SeatAndSideCovers"
        if any(s in n for s in ("fender","rack")): return "FendersAndLuggage"
        return "MainFrameAndBody"
    grouped={}
    for o in meshes: grouped.setdefault(assembly(o),[]).append(o)
    exported=[]
    pivots={}
    for key,objects in grouped.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in objects: o.select_set(True)
        bpy.context.view_layer.objects.active=objects[0]
        bpy.ops.object.join()
        merged=bpy.context.object; merged.name=cfg["folder"]+"_"+key
        merged.parent=None
        bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
        pivot=(0,0,0)
        if key=="FrontWheel": pivot=(0,yf,zf)
        elif key=="RearWheel": pivot=(0,yr,zr)
        elif key=="SteeringAssembly": pivot=(0,1.02,zf+.03)
        elif key=="SidecarWheel": pivot=(.82,cfg["wheel"]*.88+.045,-.40)
        bpy.context.scene.cursor.location=pivot
        bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
        pivots[key]=[round(v,3) for v in pivot]
        merged.select_set(True); exported.append(merged)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in exported: obj.select_set(True)
    bpy.context.view_layer.objects.active=exported[0]
    bpy.ops.export_scene.fbx(filepath=os.path.join(out,cfg["folder"]+".fbx"),use_selection=True,object_types={"EMPTY","MESH"},axis_forward="-Z",axis_up="Y",apply_unit_scale=True,global_scale=STUDS_PER_METER,mesh_smooth_type="FACE",add_leaf_bones=False,primary_bone_axis="Y",secondary_bone_axis="X",bake_space_transform=True)
    return dict(folder=cfg["folder"],name=name,source_extent_meters=[round(x,3) for x in dims],expected_import_extent_studs=[round(x*STUDS_PER_METER,2) for x in dims],export_scale=STUDS_PER_METER,source_mesh_objects=len(meshes),export_mesh_objects=len(exported),assemblies=list(grouped),assembly_pivots_m=pivots,vertices=verts,faces=faces)

def main():
    import sys
    results=[]
    requested=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    chosen=[c for c in MODELS if not requested or c["folder"] in requested]
    for cfg in chosen:
        print("Building",cfg["name"],flush=True); results.append(build(cfg))
    import json
    manifest_path=os.path.join(ROOT,"starter_roster_manifest.json")
    if requested and os.path.isfile(manifest_path):
        with open(manifest_path,encoding="utf-8") as f: previous={item["folder"]:item for item in json.load(f)}
        previous.update({item["folder"]:item for item in results})
        results=[previous[c["folder"]] for c in MODELS if c["folder"] in previous]
    with open(manifest_path,"w",encoding="utf-8") as f: json.dump(results,f,indent=2)
    print(json.dumps(results,indent=2))

if __name__=="__main__": main()
