"""Build the inspection models in Blender. XY is the display face, Z its relief."""
import math
from pathlib import Path

import bpy
from mathutils import Vector

OUT = Path(__file__).resolve().parents[1] / "items" / "models"
OUT.mkdir(exist_ok=True)
TAU = math.tau

def material(name, rgb, metal=0, rough=.42):
    m=bpy.data.materials.new(name)
    m.diffuse_color=(*rgb,1)
    m.use_nodes=True
    p=m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value=(*rgb,1)
    p.inputs["Metallic"].default_value=metal
    p.inputs["Roughness"].default_value=rough
    return m

def finish(obj, name, mat, bevel=0):
    obj.name=name
    obj.data.materials.append(mat)
    if bevel:
        mod=obj.modifiers.new("Rolled edges","BEVEL")
        mod.width=bevel
        mod.segments=3
        mod=obj.modifiers.new("Face highlights","WEIGHTED_NORMAL")
        mod.keep_sharp=True
    return obj

def block(name, xyz, dims, mat, bevel=.015):
    bpy.ops.mesh.primitive_cube_add(size=1,location=xyz)
    o=bpy.context.object
    o.dimensions=dims
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return finish(o,name,mat,bevel)

def disc(name,xyz,r,h,mat):
    bpy.ops.mesh.primitive_cylinder_add(vertices=40,radius=r,depth=h,location=xyz)
    return finish(bpy.context.object,name,mat,min(.012,h*.20))

def route(name,pts,r,mat,closed=False):
    curve=bpy.data.curves.new(name,"CURVE")
    curve.dimensions="3D"
    curve.bevel_depth=r
    curve.bevel_resolution=3
    curve.use_fill_caps=True
    line=curve.splines.new("POLY")
    line.points.add(len(pts)-1)
    for p,v in zip(line.points,pts):
        p.co=(*v,1)
    line.use_cyclic_u=closed
    o=bpy.data.objects.new(name,curve)
    bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active=o
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.ops.object.convert(target="MESH")
    return finish(o,name,mat)

def oval(name,center,radii,tube,mat):
    x,y,z=center
    return route(name,[(x+math.cos(i*TAU/56)*radii[0],y+math.sin(i*TAU/56)*radii[1],z) for i in range(56)],tube,mat,True)

def plate(name,outline,lo,hi,mat,edge=.012):
    # The upper face winds counter-clockwise.
    if sum(a[0]*b[1]-b[0]*a[1] for a,b in zip(outline,outline[1:]+outline[:1]))<0: outline=outline[::-1]
    n=len(outline)
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata([(x,y,z) for z in [lo,hi] for x,y in outline],[],[tuple(reversed(range(n))),tuple(range(n,n*2))]+[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)])
    mesh.update()
    o=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(o)
    return finish(o,name,mat,edge)

def lettering(txt,xyz,scale,mat):
    bpy.ops.object.text_add(location=xyz)
    o=bpy.context.object
    o.data.body=txt
    o.data.size=scale
    o.data.extrude=.0007
    o.data.materials.append(mat)
    bpy.ops.object.convert(target="MESH")

def pin(x,y,z):
    disc("Pin head",(x,y,z),.043,.014,brass)
    block("Driver slot",(x,y,z+.008),(.045,.008,.004),dark,0)

def knife():
    plate("Steel", [(-.11,-.14),(.56,-.14),(1.16,.09),(.71,.18),(-.11,.18)],0,.065,steel)
    plate("Polished bevel",[(-.08,-.14),(.56,-.14),(1.16,.09),(.58,-.065),(-.08,-.065)],.064,.068,light,.001)
    for z in [-.046,.087]: block("Enamel scale",(-.57,.018,z),(1.12,.39,.09),red,.054)
    block("Spine",(-.57,.02,.023),(1.08,.34,.12),steel,.026)
    for i in range(4): block("Grip flute",(-.76+.095*i,.075,.135),(.052,.097,.008),umber,.008).rotation_euler.z=-.35
    for x in [-.99,-.13]: pin(x,.006,.139)

def saw():
    outline=[(-1.17,.13),(1.12,.13),(1.18,.085),(1.18,-.062)]
    for i in range(32):
        x=1.13-i*.071
        outline.extend([(x,-.066),(x-.033,-.14),(x-.066,-.074)])
    outline.extend([(-1.17,-.08),(-1.21,.02)])
    o=plate("Oxidised blade",outline,0,.042,rust,.002)
    for x in [-1.06,1.045]:
        bpy.ops.mesh.primitive_cylinder_add(vertices=36,radius=.048,depth=.24,location=(x,.036,.018))
        hole=bpy.context.object
        mod=o.modifiers.new("Mount", "BOOLEAN"); mod.object=hole
        bpy.context.view_layer.objects.active=o
        bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.data.objects.remove(hole,do_unlink=True)
    import random
    rng=random.Random(37)
    for i in range(35):
        x=rng.uniform(-.95,.96); y=rng.uniform(-.045,.087); w=rng.uniform(.014,.086)
        plate("Oxide fleck",[(x-w,y),(x-.2*w,y+.012),(x+w,y+.003),(x+.4*w,y-.009)],.042,.043,umber if i%3 else steel,0)
    for i in range(25):
        x=-.90+i*.073
        plate("Tooth highlight",[(x,-.076),(x+.019,-.117),(x+.045,-.076)],.042,.044,steel,0)

def wire():
    pts=[(-1.07,.12,.01),(-.99,.16,.06),(-.88,.16,.085),(-.72,.105,.08),(-.52,.03,.055),(-.32,-.008,.035),(.54,-.07,.075),(.73,-.04,.09),(.86,.05,.12),(.91,.18,.13)]
    route("Spring steel",pts,.034,steel)
    for k in range(6):
        x=-.91+k*.028
        route("Grip winding",[(x,.132,.05),(x+.005,.187,.08),(x+.014,.14,.118),(x+.02,.108,.078)],.01,brass)

def key(cell):
    mat=steel if cell else brass
    if cell:
        route("Bow",[(-1,.01,.05),(-.70,.35,.05),(-.37,.02,.05),(-.7,-.31,.05)],.085,teal,True)
    else:
        oval("Bow",(-.68,.03,.05),(.31,.27),.068,mat)
        oval("Shoulder",(-.40,.03,.05),(.07,.10),.025,mat)
    plate("Cut key blank",[(-.42,.104),(.83,.104),(.92,.036),(.86,-.04),(.78,-.04),(.75,-.22),(.62,-.22),(.59,-.08),(.50,-.08),(.45,-.27),(.33,-.23),(.31,-.052),(-.42,-.052)],0,.10,mat)
    block("Milled groove",(.16,.069,.106),(.97,.021,.015),light if cell else bronze,.005)
    block("Collar",(-.33,.026,.059),(.097,.24,.15),mat,.022)

def card():
    block("Laminated pass",(0,0,0),(2.02,1.24,.055),ivory,.027)
    block("Mag stripe",(.54,0,.032),(.40,1.18,.008),dark,.004)
    block("Accent",(.81,0,.034),(.057,1.17,.009),teal,.004)
    for i in range(3):
        for j in range(2): block("Contact",(-.73+i*.125,.12+j*.14,.038),(.117,.133,.012),brass,.011)
    lettering("ACCESS",(-.85,-.15,.039),.142,dark)
    lettering("B1    /    SECURITY",(-.85,-.34,.039),.077,teal)
    for i in range(17): block("Code",(-.85+i*.049,-.48,.035),(.011+(i%3)*.004,.10,.006),dark,0)
    block("Magnetic strip",(0,.26,-.032),(1.98,.23,.008),dark,.005)

def oil():
    # A press-formed bottle with elliptical shoulders and a ribbed cap.
    rings=[(-.71,.30,.16),(-.65,.39,.22),(.23,.39,.22),(.33,.35,.19),(.44,.16,.13),(.48,.14,.12)]
    def shell(name,levels,mat,flute=False):
        n=64; verts=[]
        for z,x,y in levels:
            for i in range(n):
                a=TAU*i/n; k=.94 if flute and i%2 else 1
                verts.append((math.cos(a)*x*k,math.sin(a)*y*k,z))
        faces=[tuple(reversed(range(n))),tuple(range(len(verts)-n,len(verts)))]
        faces += [(j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i) for j in range(len(levels)-1) for i in range(n)]
        mesh=bpy.data.meshes.new(name);mesh.from_pydata(verts,[],faces);mesh.update()
        o=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(o)
        finish(o,name,mat)
        for poly in mesh.polygons[2:]: poly.use_smooth=not flute
    shell("Bottle",rings,amber)
    shell("Paper label",[(-.50,.394,.225),(.15,.394,.225)],teal)
    shell("Foil edge",[(-.47,.397,.227),(-.452,.397,.227)],brass)
    shell("Knurled seal",[(.44,.17,.15),(.62,.17,.15)],dark,True)
    shell("Spout",[(.62,.13,.12),(.68,.10,.10),(1.03,.036,.036)],ivory)
    disc("Opening",(0,0,1.03),.021,.012,dark)
    # Turn the front label to the studio camera.
    bpy.ops.object.text_add(location=(-.13,-.228,-.18),rotation=(math.pi/2,0,0))
    o=bpy.context.object;o.data.body="OIL";o.data.size=.18;o.data.materials.append(ivory)
    bpy.ops.object.convert(target="MESH")

def belt(fine=False, harness=False):
    w=.15 if fine else .31
    def ribbon(name,rx,ry,height):
        n=88; verts=[];faces=[]
        for i in range(n):
            a=i*TAU/n
            for dz,dr in [(-height/2,-.025),(-height/2,.025),(height/2,.025),(height/2,-.025)]:
                verts.append(((rx+dr)*math.cos(a),(ry+dr)*math.sin(a),dz))
        for i in range(n):
            for j in range(4):faces.append((4*i+j,4*((i+1)%n)+j,4*((i+1)%n)+(j+1)%4,4*i+(j+1)%4))
        mesh=bpy.data.meshes.new(name);mesh.from_pydata(verts,[],faces);mesh.update()
        o=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(o);finish(o,name,umber,.008)
        for p in mesh.polygons:p.use_smooth=True
        for i in range(0,n,2):
            a=i*TAU/n;b=a+.037
            for z in [-.35*height,.35*height]:
                route("Waxed stitch",[((rx+.031)*math.cos(t),(ry+.031)*math.sin(t),z) for t in (a,b)],.007,thread)
    ribbon("Sewn leather",.94,.57,w)
    route("Frame",[(-.22,-.625,-w*.65),(.22,-.625,-w*.65),(.22,-.625,w*.65),(-.22,-.625,w*.65)],.034,brass,True)
    route("Tongue",[(0,-.63,-w*.57),(0,-.67,w*.54)],.018,steel)
    if harness:
        route("Lower sling",[(0,-.55,-.05),(0,-.38,-.54),(0,-.10,-.84),(0,.21,-.70),(0,.57,-.05)],.095,umber)

def blindfold():
    belt(True)
    outline=[(-.80,.22),(-.58,.31),(.58,.31),(.82,.21),(.74,-.17),(.53,-.27),(.23,-.24),(0,-.08),(-.23,-.24),(-.53,-.27),(-.75,-.16)]
    o=plate("Padded mask",outline,0,.12,dark,.042);o.rotation_euler.x=math.pi/2;o.location.y=-.53
    route("Top piping",[(-.78,-.658,.205),(-.54,-.658,.286),(.54,-.658,.286),(.78,-.658,.205)],.013,thread)

def gag():
    belt(True)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48,ring_count=24,radius=.32,location=(0,-.58,0))
    o=bpy.context.object;finish(o,"Rubber ball",red)
    for p in o.data.polygons:p.use_smooth=True

def cuffs():
    for sign in [-1,1]:
        x=sign*.64
        oval("Double steel bow",(x,0,0),(.35,.44),.067,steel)
        oval("Edge",(x,0,.039),(.35,.44),.018,light)
        block("Lock body",(x-sign*.26,-.22,.026),(.29,.31,.13),steel,.033)
        disc("Keyway",(x-sign*.25,-.21,.094),.027,.008,dark)
        oval("Link",(sign*.16,-.30,.012),(.115,.068),.024,steel)
    oval("Swivel",(0,-.30,.025),(.075,.044),.022,brass)

builders={"sharp_knife":knife,"rusty_saw":saw,"slender_wire":wire,"cell_door_key":lambda:key(True),"restraint_key":lambda:key(False),"exit_keycard":card,"squeeze_oil":oil,"belt":belt,"fine_belt":lambda:belt(True),"blindfold":blindfold,"ball_gag":gag,"handcuffs":cuffs,"crotch_belt":lambda:belt(harness=True)}
for name,build in builders.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    steel=material("Brushed steel",(.38,.51,.56),.72,.29);light=material("Bright edge",(.80,.87,.87),.58,.23)
    brass=material("Antique brass",(.70,.43,.14),.68,.29);bronze=material("Milled brass",(.33,.18,.07),.58)
    dark=material("Graphite",(.032,.043,.054),.27);teal=material("Petrol enamel",(.045,.23,.26),.30)
    umber=material("Oxblood hide",(.16,.072,.046),.06,.54);red=material("Vermilion",(.51,.074,.045),.1,.34)
    rust=material("Weathered iron",(.26,.13,.071),.37,.62);thread=material("Linen",(.57,.38,.22),.0,.8)
    ivory=material("Ivory",(.85,.83,.72),.1);amber=material("Amber plastic",(.67,.29,.065),.06)
    build()
    meshes=[o for o in bpy.context.scene.objects if o.type=="MESH"]
    for o in meshes:
        bpy.context.view_layer.objects.active=o
        for m in list(o.modifiers):bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active=meshes[0]
    bpy.ops.object.join()
    obj=bpy.context.object
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    coords=[v.co.copy() for v in obj.data.vertices]
    low=Vector([min(p[i] for p in coords) for i in range(3)]);high=Vector([max(p[i] for p in coords) for i in range(3)])
    center=(low+high)/2; scale=2.48/max(high-low)
    for v in obj.data.vertices:v.co=(v.co-center)*scale
    obj.name=name
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+".glb")),export_format="GLB",use_selection=True,export_cameras=False,export_lights=False)
