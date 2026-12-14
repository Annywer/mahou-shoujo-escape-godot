"""Factory art master, Blender 4.2+. Run in background with --python this_file -- OUTPUT.
Each Blender scene has an orthographic camera. F12 renders the selected scene.
All geometry and materials are local. No image textures are used.
"""
import bpy
import math
import random
import sys
from pathlib import Path
from mathutils import Vector
from math import sin, cos, pi

OUT = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
OUT.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
SCENE = None
MESHES = {}
MATS = {}

def linear(v):
    v = v / 255
    return v / 12.92 if v < .04045 else ((v + .055) / 1.055) ** 2.4

def color(hexcode):
    return tuple(linear(int(hexcode[i:i+2], 16)) for i in (0, 2, 4)) + (1,)

def material(name, tone, metal=0, rough=.56, grain=.08, glow=0):
    m = bpy.data.materials.new(name)
    m.diffuse_color = color(tone)
    m.use_nodes = True
    ns, links = m.node_tree.nodes, m.node_tree.links
    p = ns.get("Principled BSDF")
    p.inputs["Base Color"].default_value = color(tone)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    if grain:
        noise = ns.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = 19
        noise.inputs["Detail"].default_value = 3
        noise.inputs["Roughness"].default_value = .65
        ramp = ns.new("ShaderNodeValToRGB")
        rgb = color(tone)[:3]
        for point, f in zip(ramp.color_ramp.elements, (1-grain, 1+grain)):
            point.color = tuple(min(1, x*f) for x in rgb) + (1,)
        links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
        links.new(ramp.outputs["Color"], p.inputs["Base Color"])
        bump = ns.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = .12
        bump.inputs["Distance"].default_value = .006
        links.new(noise.outputs["Fac"], bump.inputs["Height"])
        links.new(bump.outputs["Normal"], p.inputs["Normal"])
    if glow:
        p.inputs["Emission Color"].default_value = color(tone)
        p.inputs["Emission Strength"].default_value = glow
    MATS[name] = m

for spec in [
    ("Ink","202c3e",.32,.5), ("Joint","303d50",.45,.42), ("Night","35445b",.5,.45),
    ("Gunmetal","4c6071",.48,.41), ("Blue steel","647e8a",.48,.37), ("Aluminium","a3b8b9",.6,.32),
    ("Galvanized","899eaa",.58,.40), ("Porcelain","c8d1c3",.21,.48), ("Ivory","dfddc5",.09,.52),
    ("Tile A","75898e",.27,.49,.24), ("Tile B","687c85",.26,.54,.24), ("Tile C","828f89",.24,.54,.25),
    ("Bay A","456474",.30,.50,.22), ("Bay B","405969",.30,.50,.22), ("Bay C","506f77",.28,.5,.22),
    ("Tarmac","475a69",.30,.52,.25), ("Rubber","29363e",0,.87), ("Ceramic teal","266268",.30,.39),
    ("Sea glass","73aeaa",.22,.42), ("Enamel red","c2543d",.30,.4), ("Vermilion","e4774d",.23,.39),
    ("Ochre","e5ad57",.32,.4), ("Brass","e1b467",.62,.32), ("Canvas","477d80",0,.91,.33),
    ("Canvas seam","79a19a",0,.89,.22), ("Blanket binding","31535d",0,.91,.22),
    ("Linen","e8e1c8",0,.89,.26), ("Cotton","c7cbba",0,.89,.24),
    ("Cast concrete","afb2ad",0,.91,.075), ("Form joint","858c89",0,.94,.06),
    ("Tie recess","838984",0,.94,.04), ("Lamp ivory","ffdda4",.05,.3,0,2.0)
]:
    material(*spec)

def mesh_data(key, verts, faces):
    data = bpy.data.meshes.new(key)
    data.from_pydata(verts, [], faces)
    data.materials.append(MATS["Ink"])
    data.update()
    return data

def part(label, mesh, xyz, mat, rotation=(0,0,0)):
    ob = bpy.data.objects.new(label, mesh)
    SCENE.collection.objects.link(ob)
    ob.location = xyz
    ob.rotation_euler = rotation
    slot = ob.material_slots[0]
    slot.link = "OBJECT"
    slot.material = MATS[mat]
    return ob

def box(label, xyz, size, mat, bevel=.025, angle=0):
    # A chamfered solid with six planar faces, twelve bevels and eight triangulated corners.
    import itertools
    sizes = tuple(round(float(x),5) for x in size)
    b = min(bevel, min(sizes)*.34)
    key = ("box", sizes, b)
    if key not in MESHES:
        half = tuple(x/2 for x in sizes)
        vs, fs, ids = [], [], {}
        def face(points):
            points = list(points)
            center = sum((Vector(p) for p in points), Vector()) / len(points)
            normal = (Vector(points[1])-Vector(points[0])).cross(Vector(points[2])-Vector(points[0]))
            if normal.dot(center) < 0:
                points.reverse()
            face_ids = []
            for pt in points:
                if pt not in ids:
                    ids[pt] = len(vs)
                    vs.append(pt)
                face_ids.append(ids[pt])
            fs.append(face_ids)
        def vertex(axis, signs):
            return tuple(signs[i]*(half[i] if axis == i else half[i]-b) for i in range(3))
        around = [(-1,-1),(-1,1),(1,1),(1,-1)]
        for axis in range(3):
            j,k = (axis+1)%3, (axis+2)%3
            for side in (-1,1):
                points=[]
                for u,v in around:
                    s=[0,0,0]; s[axis],s[j],s[k]=side,u,v
                    points.append(vertex(axis,s))
                face(points)
        for a,c in ((0,1),(1,2),(0,2)):
            k=3-a-c
            for u,v in itertools.product((-1,1), repeat=2):
                points=[]
                for t,d in ((-1,a),(1,a),(1,c),(-1,c)):
                    s=[0,0,0]; s[a],s[c],s[k]=u,v,t
                    points.append(vertex(d,s))
                face(points)
        for s in itertools.product((-1,1), repeat=3):
            face(vertex(a,s) for a in range(3))
        MESHES[key] = mesh_data(label+" bevel",vs,fs)
    return part(label,MESHES[key],xyz,mat,(0,0,angle))

def disk(label, xyz, radius, depth, mat, sides=24):
    key=("disc", radius, depth, sides)
    if key not in MESHES:
        rim=min(depth*.2,radius*.12)
        vs=[(r*cos(i*2*pi/sides),r*sin(i*2*pi/sides),z) for r,z in
            ((radius-rim,-depth/2),(radius,-depth/2+rim),(radius,depth/2-rim),(radius-rim,depth/2)) for i in range(sides)]
        fs=[list(reversed(range(sides))),list(range(3*sides,4*sides))]
        for ring in range(3):
            for i in range(sides):
                a=ring*sides+i; b=ring*sides+(i+1)%sides
                fs.append([a,b,b+sides,a+sides])
        MESHES[key]=mesh_data(label+" rings",vs,fs)
    return part(label,MESHES[key],xyz,mat)

def tube(label,a,b,r,mat,sides=16):
    vec=Vector(b)-Vector(a)
    ob=disk(label,(Vector(a)+Vector(b))*.5,r,round(vec.length,5),mat,sides)
    ob.rotation_euler=vec.to_track_quat('Z','Y').to_euler()
    return ob

def rivet(x,y,z,r=.022):
    disk("Socket head",(x,y,z),r,.012,"Aluminium",12)
    disk("Hex socket",(x,y,z+.006),r*.43,.004,"Ink",6)

def stripe(x,y,z,length,width,angle,mat="Ochre"):
    return box("Screen printed marking",(x,y,z),(length,width,.003),mat,.0006,angle)

def plaque(text,x,y,z,size,mat="Ivory"):
    curve=bpy.data.curves.new("Stencil "+text,"FONT")
    curve.body=text; curve.size=size; curve.align_x="CENTER";curve.align_y="CENTER"
    curve.materials.append(MATS[mat])
    ob=bpy.data.objects.new("Floor stencil "+text,curve)
    SCENE.collection.objects.link(ob);ob.location=(x,y,z)

def textile(label, xyz, dimensions, mat, pillow=False):
    # Closed, softly squared cloth with a padded profile and stitched channels across the quilt.
    nx,ny=52,28
    w,d,h=dimensions
    vs=[]
    for iy in range(ny+1):
        v=2*iy/ny-1
        for ix in range(nx+1):
            u=2*ix/nx-1
            rim=(max(0,1-abs(u)**7)*max(0,1-abs(v)**7))**.55
            x=w*.5*u*(1-.055*abs(v)**7)
            y=d*.5*v*(1-.065*abs(u)**7)
            if pillow:
                relief=.12*sin(13*v+u*2.8)*(abs(u)**3)+.045*sin(8*u-3*v)
            else:
                relief=.13*cos(19*u+2.8*sin(2*v+.7)+1.15*v)+.09*sin(11*v+5*u)*abs(v)**2+.10*cos(9*u-3*v)
            vs.append((x,y,h*(.14+rim*(.84+relief))))
    fs=[]
    for j in range(ny):
        for i in range(nx):
            a=j*(nx+1)+i; fs.append((a,a+1,a+nx+2,a+nx+1))
    edge=list(range(nx+1))+[j*(nx+1)+nx for j in range(1,ny+1)]+[ny*(nx+1)+i for i in reversed(range(nx))]+[j*(nx+1) for j in reversed(range(1,ny))]
    bottom=[]
    for i in edge:
        bottom.append(len(vs));vs.append((vs[i][0],vs[i][1],0))
    for j,a in enumerate(edge):
        k=(j+1)%len(edge);fs.append((edge[k],a,bottom[j],bottom[k]))
    fs.append(tuple(reversed(bottom)))
    mesh=mesh_data(label,vs,fs)
    for p in mesh.polygons: p.use_smooth=True
    return part(label,mesh,xyz,mat)

def cot():
    box("Underslung steel cradle",(0,0,.28),(1.94,.84,.14),"Night",.05)
    for x in (-.85,.85):
        for y in (-.33,.33):
            box("Tubular foot",(x,y,.13),(.075,.075,.26),"Gunmetal")
    box("Mattress ticking",(0,0,.395),(1.86,.79,.16),"Cotton",.053)
    textile("Cream pillow",(-.68,0,.473),(.42,.65,.115),"Linen",True)
    quilt=textile("Quilt stitched in channels",(.3,0,.462),(1.19,.785,.091),"Canvas")
    # Two woven bands follow the real folds instead of floating above them.
    quilt.data.materials.append(MATS["Blanket binding"])
    quilt.data.materials.append(MATS["Canvas seam"])
    for j in range(28):
        for i in (37,38,39,42):
            quilt.data.polygons[j*52+i].material_index=1 if i!=42 else 2
    textile("Folded quilt hem",(-.245,0,.498),(.12,.80,.050),"Canvas seam")
    for x in (-.956,.956):
        for y in (-.393,.393):
            tube("Bed rail upright",(x,y,.26),(x,y,.57),.026,"Aluminium")
        tube("End rail",(x,-.393,.57),(x,.393,.57),.026,"Aluminium")
    for y in (-.420,.420):
        tube("Enameled bed frame",(-.94,y,.35),(.94,y,.35),.019,"Ceramic teal")
    box("Mattress inspection tag",(.63,-.398,.404),(.082,.013,.059),"Ochre",.004)
    for x in (-.88,.85):
        box("Rail enamel collar",(x,-.419,.35),(.065,.047,.043),"Vermilion",.009)
    for i in range(10):
        stripe(-.267,-.29+i*.065,.561,.026,.005,pi/2,"Ivory")

def fan(x,y,z,r):
    disk("Recessed turbine socket",(x,y,z),r,.06,"Ink",40)
    disk("Rotor rim",(x,y,z+.031),r*.90,.015,"Blue steel",40)
    disk("Intake well",(x,y,z+.044),r*.79,.016,"Rubber",36)
    for j in range(7):
        a=2*pi*j/7
        box("Rotor vane",(x+.48*r*cos(a), y+.48*r*sin(a),z+.062),(r*.52,r*.19,.028),"Galvanized",.012,a+.32)
    disk("Spindle cap",(x,y,z+.083),r*.18,.035,"Brass",12)

def rack():
    box("Parts rack chassis",(0,0,.31),(2.80,.625,.52),"Gunmetal",.045)
    box("Rack bed",(0,0,.58),(2.73,.56,.042),"Ink")
    for y in (-.296,.296):
        box("Folded rim",(0,y,.63),(2.76,.035,.10),"Aluminium",.010)
    for x in (-1.37,-.46,.46,1.37):
        box("Bin divider",(x,0,.66),(.035,.56,.15),"Galvanized",.008)
    for x in (-1.27,1.27):
        for y in (-.24,.24):
            box("Corner cap",(x,y,.659),(.17,.105,.065),"Vermilion")
    fan(.90,0,.63,.238)
    for j in range(4):
        y=-.17+j*.105
        tube("Insulated coil cartridge",(-.26,y,.677),(.23,y,.677),.046,"Ceramic teal")
        tube("Brass connector",(.15,y,.677),(.205,y,.677),.050,"Brass")
    for sx in (-1,1):
        for sy in (-1,1):
            a=(-.91,0,.67); b=(-.91+.26*sx,.16*sy,.69)
            tube("Drone spar",a,b,.033,"Aluminium")
            disk("Motor socket",b,.062,.044,"Night",14)
    box("Drone chassis",(-.91,0,.70),(.23,.16,.10),"Ivory")
    for x in (-.92,0,.9):
        box("Bin label plate",(x,-.318,.41),(.23,.009,.09),"Ochre",.002)

def cargo():
    box("Flight case",(0,0,.27),(1,.85,.52),"Ceramic teal",.075)
    box("Lid gasket",(0,0,.5),(.987,.842,.10),"Ink",.035)
    box("Stacking lid",(0,0,.56),(.995,.846,.105),"Sea glass",.035)
    box("Recessed face",(0,0,.615),(.77,.63,.014),"Ceramic teal",.004)
    for x in (-.32,.32):
        box("Canvas webbing",(x,0,.623),(.077,.85,.04),"Vermilion",.012)
        box("Webbing buckle",(x,-.19,.647),(.111,.115,.027),"Aluminium",.007)
        box("Buckle tongue",(x,-.19,.663),(.062,.065,.008),"Night",.002)
    for x in (-.44,.44):
        for y in (-.361,.361):
            rivet(x,y,.616,.021)
    box("Cargo tag",(-.065,.12,.63),(.24,.11,.009),"Ivory",.002)
    for i in range(7):
        stripe(-.15+.023*i,.12,.639,.067,.005+i%2*.003,pi/2,"Night")

def grip():
    for x in (-.093,.093):
        box("Handle mounting plate",(x,-.015,.012),(.041,.060,.022),"Night",.006)
        rivet(x,-.032,.026,.009)
        tube("Bent handle foot",(x,-.013,.024),(x,.012,.062),.016,"Brass")
    tube("Grip bar",(-.093,.012,.062),(.093,.012,.062),.017,"Brass",20)

def locker(opened=False, plan=False):
    for x in (-.421,.421):
        box("Locker side",(x,0,.52),(.046,.54,1.04),"Blue steel",.012)
    for z in (.035,1.025):
        box("Locker cap",(0,0,z),(.885,.55,.065),"Porcelain",.020)
    box("Inner back",(0,.25,.53),(.85,.033,.99),"Gunmetal",.011)
    box("Middle shelf",(0,-.005,.47),(.825,.49,.043),"Aluminium",.011)
    for x in (-.26,-.14,-.02,.10):
        box("Top louver",(x,.015,1.061),(.047,.215,.015),"Joint",.005)
        box("Vent lip",(x-.011,.015,1.074),(.018,.211,.015),"Galvanized",.004)
    for x in (-.377,.377):
        for y in (-.214,.214): rivet(x,y,1.061,.017)
    stripe(.27,-.155,1.062,.22,.029,-.40,"Vermilion")
    box("Locker asset plate",(-.22,-.18,1.064),(.205,.07,.011),"Joint",.003)
    for i in range(6):
        stripe(-.29+i*.018,-.18,1.073,.038,.005+i%2*.004,pi/2,"Ivory")
    if plan:
        return
    group_start=set(SCENE.objects)
    locker_leaf()
    if opened:
        from mathutils import Matrix
        hinge=Vector((.411,-.249,0))
        transform=Matrix.Translation(hinge) @ Matrix.Rotation(math.radians(103),4,'Z') @ Matrix.Translation(-hinge)
        bpy.context.view_layer.update()
        for ob in set(SCENE.objects)-group_start:
            ob.matrix_world=transform @ ob.matrix_world

def locker_leaf():
    # A folded sheet inside the front return, with a finger well cut into its upper edge.
    y=-.249
    box("Door skin",(0,y,.469),(.822,.030,.806),"Blue steel",.004)
    for left,right in [(-.411,-.360),(-.263,.411)]:
        box("Fold beside inset pull",((left+right)/2,y,.922),(right-left,.030,.100),"Blue steel",.003)
        box("Hemmed upper edge",((left+right)/2,y+.002,.971),(right-left,.034,.008),"Galvanized",.002)
    box("Finger well back",(-.3115,y+.010,.921),(.097,.010,.101),"Joint",.004)
    box("Recessed grip lip",(-.3115,y-.009,.884),(.094,.010,.019),"Brass",.003)
    for z in (.18,.81):
        tube("Inset hinge knuckle",(.406,y+.002,z),(.406,y+.002,z+.072),.011,"Gunmetal")

def tray():
    box("Shelf pan",(0,0,.01),(.79,.32,.025),"Gunmetal",.008)
    box("Shelf interior",(0,0,.026),(.72,.251,.014),"Blue steel",.004)
    for x in (-.38,.38):
        box("Side fold",(x,0,.042),(.023,.31,.058),"Aluminium",.005)
    box("Lip",(0,-.15,.038),(.786,.022,.043),"Aluminium",.005)
    for x in (-.325,.325):
        rivet(x,.095,.037,.012)

def wall():
    box("Continuous concrete core",(0,0,.53),(1.85,.333,1.06),"Form joint",.009)
    box("Board-formed wall",(0,0,.56),(1.818,.326,1.07),"Cast concrete",.009)

def door(opened=False, plan=False):
    offset=.955 if opened else 0
    box("Sliding steel leaf",(offset,0,.55),(1.20,.112,1.10),"Blue steel",.010)
    box("Folded upper edge",(offset,0,1.099),(1.19,.100,.016),"Galvanized",.004)
    box("Leading edge seal",(offset-.593,0,.55),(.014,.104,1.096),"Joint",.003)
    if plan:
        return
    tube("Vertical brass grip",(offset-.437,-.084,.37),(offset-.437,-.084,.69),.017,"Brass")
    for z in (.37,.69):
        tube("Grip anchor",(offset-.437,-.055,z),(offset-.437,-.084,z),.014,"Brass")

def blade():
    shape=[(-.04,-.057),(.24,-.057),(.46,.030),(.50,.071),(-.04,.071)]
    vs=[(x,y,z) for z in (.083,.111) for x,y in shape]
    n=len(shape); fs=[tuple(reversed(range(n))),tuple(range(n,n*2))]
    fs.extend((i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n))
    part("Steel drop-point blade",mesh_data("Blade blank",vs,fs),(0,0,0),"Aluminium")
    bevel=[(-.02,-.055,.112),(.24,-.055,.112),(.465,.042,.112),(.21,-.014,.128),(-.02,-.014,.128)]
    part("Honed edge",mesh_data("Ground bevel",bevel,[(0,1,2,3,4)]),(0,0,0),"Ivory")
    box("Folding handle",(-.225,.004,.1),(.44,.155,.089),"Vermilion",.029)
    box("Grip inset",(-.225,.012,.146),(.28,.064,.015),"Enamel red",.005)
    for x in (-.392,-.062):
        disk("Pivot rivet",(x,.006,.151),.026,.009,"Brass",16)

def grate(x,y,w,d):
    box("Drain channel",(x,y,.002),(w,d,.045),"Rubber",.012)
    for sx in (-1,1):
        box("Grate surround",(x+sx*(w*.5-.016),y,.032),(.021,d,.037),"Aluminium",.006)
    n=max(3,int(d/.085))
    for i in range(n):
        box("Pressed grate bar",(x,y-d/2+(i+.5)*d/n,.032),(w-.055,.029,.033),"Galvanized",.007)

def deck(w,d,kind):
    tile_mats = {"cell":["Tile A","Tile B","Tile C"], "store":["Bay A","Bay B","Bay C"], "hall":["Tarmac","Bay B","Tarmac"]}[kind]
    rng=random.Random({"cell":79,"store":448,"hall":125}[kind])
    box("Deck subframe",(0,0,-.106),(w+.2,d+.2,.16),"Joint")
    nx,ny={"cell":(5,4),"store":(6,4),"hall":(14,3)}[kind]
    dx,dy=w/nx,d/ny
    for j in range(ny):
        for i in range(nx):
            x=-w/2+dx*(i+.5); y=-d/2+dy*(j+.5)
            box("Removable deck plate",(x,y,-.027),(dx-.010,dy-.010,.051),rng.choice(tile_mats),.009)
            for sign in (-1,1):
                rivet(x+sign*(dx/2-.040),y+sign*(dy/2-.043),-.002,.013)
            # Shallow abrasion at the joints, where maintenance boots wear the paint.
            for k in range(rng.randrange(1,4)):
                sx=x+rng.uniform(-.42,.42)*dx
                sy=y+(-1 if k%2 else 1)*rng.uniform(.34,.45)*dy
                stripe(sx,sy,.0015,rng.uniform(.035,.13),.003,rng.uniform(-.32,.32),"Galvanized")
    if kind=="cell":
        grate(-w/2+.13,.10,.19,d-.5)
        stripe(1.52,1.48,.007,1.27,.028,0,"Ivory")
        stripe(2.14,1.21,.007,.55,.028,pi/2,"Ivory")
        for x in [-.81,.81]:
            for y in [-1.42,1.40]:
                stripe(x,y,.003,.22,.021,0,"Ivory")
        box("Flush inspection hatch",(1.28,-.55,.004),(1.03,.60,.024),"Gunmetal",.008)
        box("Hatch enamel",(1.28,-.55,.021),(.97,.54,.017),"Tile B",.005)
        for x in (.86,1.70):
            for y in (-.73,-.37): rivet(x,y,.032,.016)
        box("Recessed lifting eye",(1.28,-.72,.033),(.16,.045,.008),"Joint",.002)
        for i in range(5):
            stripe(-.35+i*.17,-d/2+.13,.006,.173,.048,.83,"Ochre")
    elif kind=="store":
        grate(w/2-.15,0,.19,d-.18)
        for x in (-2.15,-.84,.49,1.76):
            for s in (-1,1):
                stripe(x+s*.45,.97,.005,.20,.043,0,"Ochre")
                stripe(x+s*.54,1.076,.005,.23,.043,pi/2,"Ochre")
        for y in (-1.30,-1.20):
            stripe(-.28,y,.004,3.48,.016,0,"Ivory")
        for x in (-1.50,1.50):
            box("Recessed deck fastener",(x,-.42,.001),(.29,.12,.023),"Gunmetal",.007)
            box("Flush recessed grip",(x,-.42,.013),(.19,.042,.008),"Ink",.002)
        stripe(-2.69,-.2,.006,2.38,.038,pi/2,"Ochre")
        plaque("S1",-2.31,-1.14,.006,.31,"Ivory")
    else:
        for side in (-1,1):
            y=side*(d*.5-.15)
            box("Cable trench",(0,y,.008),(w,.185,.028),"Ink",.006)
            for i in range(94):
                x=-w/2+(i+.5)*w/94
                box("Bridge tread",(x,y,.035),(.031,.159,.032),"Galvanized",.007,.19)
            stripe(0,side*(d*.5-.31),.007,w-.14,.026,0,"Ivory")
        for i in range(19):
            stripe(-w*.48+i*w*.0515,-.04,.004,.43,.042,0,"Ochre")
        for x in (-5.8,-2.2,1.4,5.0):
            for side in (-1,1):
                y=side*(d*.5-.15)
                box("Inset route lamp",(x,y,.05),(.49,.119,.044),"Night",.011)
                box("Safety lens",(x,y,.079),(.36,.052,.022),"Lamp ivory",.006)
        for x in (w*.24,w*.27,w*.30):
            for side in (-1,1):
                stripe(x,side*.088,.007,.23,.042,-side*.78,"Ivory")

def undercroft():
    w,d=16.5,8.25
    box("Service void",(0,0,-.61),(w+.5,d+.3,.18),"Ink")
    for i in range(15):
        x=-8.1+i*1.15
        box("Transverse girder",(x,0,-.37),(.12,d,.26),"Gunmetal",.014)
        box("Girder cap",(x,0,-.26),(.25,d,.062),"Night",.012)
    for y in (-3.5,-2.9,-.35,.32,2.8,3.55):
        radius=.17 if abs(y)>1 else .093
        tube("Service main",(-w/2-.1,y,.10),(w/2+.1,y,.10),radius,"Ceramic teal" if y in (-2.9,.32) else "Blue steel",24)
        for i in range(9):
            x=-7.6+1.89*i
            tube("Flange",(x-.035,y,.10),(x+.035,y,.10),radius*1.29,"Night",16)
            tube("Flange highlight",(x+.035,y,.10),(x+.053,y,.10),radius*1.18,"Galvanized",16)
    for i,(x,y) in enumerate(((-6,1.63),(-2,-1.65),(2,1.63),(6,-1.63))):
        box("Cooling plenum",(x,y,-.14),(2.20,1.91,.36),"Night",.065)
        fan(x,y,.085,.76)
    for x in (-7,-3,1,5):
        box("Service bridge",(x,0,.41),(.155,8.1,.19),"Gunmetal",.029,-.44)
        box("Painted brace",(x+.11,-.12,.4),(.055,8.1,.09),"Enamel red",.014,-.44)

def detail_set():
    box("Inspection floor",(0,0,-.11),(8,7,.20),"Bay B",.016)
    box("Concrete core",(0,1.195,1.19),(8,.21,2.40),"Form joint",.008)
    for x in (-3.38,-1.62,.14,1.90,3.66):
        box("Cast wall section",(x,1.176,1.191),(1.751,.186,2.397),"Cast concrete",.006)
        for dx in (-.58,.58):
            for z in (.55,1.61):
                tie=disk("Recessed form tie",(x+dx,1.081,z),.014,.005,"Tie recess",14)
                tie.rotation_euler.x=pi/2

def area_light(label, loc, power, dims, rgb, target):
    lamp=bpy.data.lights.new(label,"AREA")
    lamp.energy=power;lamp.shape="DISK";lamp.size=dims;lamp.color=rgb
    ob=bpy.data.objects.new(label,lamp);SCENE.collection.objects.link(ob)
    ob.location=loc;ob.rotation_euler=(Vector(target)-Vector(loc)).to_track_quat('-Z','Y').to_euler()

def setup(name,width,height,frame,ortho=True,transparent=True,focus=(0,0,0),view=(.75,-1.7,1.1),dim=False):
    global SCENE
    SCENE=bpy.data.scenes.new(name)
    bpy.context.window.scene=SCENE
    world=bpy.data.worlds.new(name+" ambient")
    world.use_nodes=True
    world.node_tree.nodes["Background"].inputs[0].default_value=(.68,.82,1.0,1)
    world.node_tree.nodes["Background"].inputs[1].default_value=.24 if dim else .39
    SCENE.world=world
    SCENE.render.engine="CYCLES"
    SCENE.cycles.device="GPU" if GPU else "CPU"
    SCENE.cycles.samples=12
    SCENE.cycles.use_denoising=True
    SCENE.cycles.max_bounces=3
    SCENE.render.film_transparent=transparent
    SCENE.render.resolution_x=width;SCENE.render.resolution_y=height;SCENE.render.resolution_percentage=100
    if name[:2].isdigit() or name in {"cot","case","rack","locker","slide_panel","wall_cap","knife"}:
        SCENE.render.use_freestyle=True
        lines=SCENE.view_layers[0].freestyle_settings.linesets.new("Silhouettes and folds")
        ink=lines.linestyle
        ink.color=(.025,.042,.063)
        ink.alpha=.75
        ink.thickness=.85 if name[:2].isdigit() else 1.15
    SCENE.view_settings.view_transform="AgX"
    SCENE.view_settings.look="AgX - Medium High Contrast"
    SCENE.render.image_settings.file_format="PNG"
    SCENE.render.image_settings.color_mode="RGBA"
    SCENE.render.image_settings.color_depth="8"
    camera=bpy.data.cameras.new(name+" lens")
    camera.type="ORTHO";camera.ortho_scale=frame;camera.clip_end=150
    ob=bpy.data.objects.new("Orthographic camera",camera)
    SCENE.collection.objects.link(ob); SCENE.camera=ob
    target=Vector(focus)
    if ortho:
        ob.location=target+Vector((0,0,22));ob.rotation_euler=(0,0,0)
    else:
        ob.location=target+Vector(view).normalized()*9
        ob.rotation_euler=(target-ob.location).to_track_quat('-Z','Y').to_euler()
    span=max(frame,.9)
    # Light comes from screen upper left. The floor and prop renders share this direction.
    if name=="passage_floor":
        for x in (-.36*frame,0,.36*frame):
            area_light("Corridor ceiling panel",(x-.7,.7,2.3),160,2.8,(1,.90,.74),(x,0,0))
    else:
        origin=Vector((-.46,.47,1.04))*span
        area_light("Warm ceiling panel",target+origin,17*span*span,.9*span,(1,.90,.77),target)
    area_light("Cool bounce",target+Vector((.70,-.58,.87))*span,3.1*span*span,1.7*span,(.66,.83,1),target)
    SCENE.render.filepath="//"+name+".png"

def make_scenes():
    for name,w,h,frame,kind in [
        ("cell_floor",1152,864,4.8,"cell"),("storage_floor",1200,720,6,"store"),("passage_floor",1920,320,14.4,"hall")
    ]:
        setup(name,w,h,frame,transparent=False)
        deck(frame,frame*h/w,kind)
    setup("service_void",1536,768,16.5,transparent=False,dim=True)
    undercroft()
    for name,w,h,frame,fn in [
        ("cot",540,235,2.01,cot),("rack",600,142,2.84,rack),("case",320,276,1.012,cargo),
        ("locker",320,205,.92,lambda:locker(plan=True)),("brass_handle",174,50,.237,grip),
        ("locker_shelf",270,115,.80,tray),("wall_cap",536,101,1.825,wall),
        ("slide_panel",360,40,1.22,lambda:door(plan=True)),("knife",180,180,.90,blade)
    ]:
        setup(name,w,h,frame)
        fn()
        if name=="knife":
            cam=SCENE.camera
            cam.rotation_euler.z=-.54
            cam.location.x=.018
    setup("locker_leaf",544,28,.826,focus=(0,-.249,0))
    locker_leaf()
    for name,frame,focus,view in [
        ("01_cot",2.65,(0,0,.35),(.65,-1.8,.96)),
        ("02_wall",2.6,(-.30,1,.94),(.46,-2,.51)),
        ("03_closed_gate",3.04,(0,0,.57),(.48,-1.9,.79)),
        ("04_open_gate",3.04,(0,0,.57),(.48,-1.9,.79)),
        ("05_closed_locker",2.69,(0,0,.54),(.81,-2,.78)),
        ("06_open_locker",2.82,(.12,-.12,.51),(-.98,-2,.84))
    ]:
        setup(name,480,240,frame,False,False,focus,view)
        detail_set()
        if name=="01_cot": cot()
        if "gate" in name:
            is_open="open" in name
            door(opened=is_open)
            for side in (-1,1):
                x=side*1.50
                for y in (-.13,.12):
                    box("Concrete wall flanking door",(x,y,.70),(1.70,.088,1.40),"Cast concrete",.008)
            for x in (-.66,.66):
                box("Door post",(x,0,.58),(.125,.245,1.16),"Night")
                box("Rail cap",(x,-.132,.58),(.074,.026,1.07),"Blue steel",.007)
            box("Overhead rail",(0,0,1.20),(1.65,.23,.11),"Night",.028)
            box("Track",(0,-.018,.030),(1.44,.25,.057),"Aluminium",.012)
            if is_open:
                for i in range(4):
                    stripe(-.48+i*.22,-.33,.015,.20,.046,.9)
        if "locker" in name: locker("open" in name)

prefs=bpy.context.preferences.addons["cycles"].preferences
GPU=False
for backend in ("OPTIX","CUDA","HIP","METAL"):
    try:
        prefs.compute_device_type=backend
        prefs.get_devices()
        if any(dev.type==backend for dev in prefs.devices):
            for dev in prefs.devices: dev.use=dev.type==backend
            GPU=True
            break
    except (TypeError,RuntimeError):
        continue
make_scenes()
scenes=list(bpy.data.scenes)
for scene in scenes:
    if not scene.camera:
        bpy.data.scenes.remove(scene)
bpy.context.window.scene=bpy.data.scenes["01_cot"]
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/"factory.blend"),compress=True)
for scene in bpy.data.scenes:
    bpy.context.window.scene=scene
    scene.render.filepath=str(OUT/(scene.name+".png"))
    print("RENDER",scene.name,flush=True)
    bpy.ops.render.render(write_still=True,scene=scene.name)
print("Finished all factory plates",flush=True)
