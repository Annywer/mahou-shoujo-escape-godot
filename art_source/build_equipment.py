"""Rebuild the standalone equipment exhibits with Python, numpy and trimesh."""
from collections import defaultdict
from math import sin, cos, pi, tau
from pathlib import Path

import numpy as np
import trimesh as tm
from trimesh.visual.material import PBRMaterial

ROOT = Path(__file__).resolve().parents[1] / "items/models"
FINISH = {
    "Hide": ("a52339", .39, .04), "Edge": ("64162a", .48, .05),
    "Liner": ("381626", .74, .0), "Cord": ("e59775", .6, 0),
    "Steel": ("d9e2ed", .22, .86), "Gunmetal": ("687485", .3, .71),
    "Jet": ("272130", .39, .03), "Black": ("14111b", .64, 0),
    "Patent": ("bf1935", .21, .07), "Seam": ("827589", .69, 0),
    "Brass": ("efbd69", .25, .8), "Crimson": ("a51726", .30, .02),
    "Fibre": ("90603f", .84, .0)
}
parts = defaultdict(list)


def export(name):
    scene = tm.Scene()
    for mat, pieces in parts.items():
        mesh = tm.util.concatenate(pieces)
        normals = np.zeros_like(mesh.vertices)
        a,b,c = mesh.vertices[mesh.faces].transpose(1,0,2)
        faces = np.cross(b-a,c-a)
        for i in range(3):
            np.add.at(normals, mesh.faces[:,i],faces)
        mesh.vertex_normals = normals/np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1e-10)
        color, rough, metal = FINISH[mat]
        rgb = np.frombuffer(bytes.fromhex(color), dtype=np.uint8)/255.
        linear = np.where(rgb <= .04045, rgb/12.92, ((rgb+.055)/1.055)**2.4)
        material = PBRMaterial(name=mat, baseColorFactor=np.r_[np.round(linear*255),255].astype(np.uint8),
                               metallicFactor=metal, roughnessFactor=rough, doubleSided=True)
        mesh.visual = tm.visual.TextureVisuals(material=material)
        scene.add_geometry(mesh, node_name=mat, geom_name=mat)
    scene.export(ROOT/(name+".glb"), include_normals=True)
    parts.clear()


def grid(mat, vertices):
    v = np.array(vertices)
    rows, cols = v.shape[:2]
    a = np.arange(rows*cols).reshape(rows,cols)[:-1,:-1].reshape(-1)
    f = np.vstack([np.stack([a,a+cols,a+1],1),np.stack([a+1,a+cols,a+cols+1],1)])
    parts[mat].append(tm.Trimesh(v.reshape(-1,3), f, process=False))


def pipe(mat, path, radius, count=8):
    v = np.array(path)
    tangent = np.gradient(v, axis=0)
    normal = np.cross(tangent,np.eye(3)[np.argmin(abs(tangent).max(axis=0))])
    normal /= np.maximum(np.linalg.norm(normal,axis=1)[:,None],1e-10)
    up = np.cross(tangent,normal)
    up /= np.maximum(np.linalg.norm(up,axis=1)[:,None],1e-10)
    a = np.linspace(0,tau,count+1)[None,:,None]
    grid(mat, v[:,None,:]+radius*(np.cos(a)*normal[:,None,:]+np.sin(a)*up[:,None,:]))


def gem(mat, pos, dims, detail=2):
    mesh = tm.creation.icosphere(subdivisions=detail)
    mesh.vertices *= dims
    parts[mat].append(mesh.apply_translation(pos))


def loop(mat,x,y,z,rx,ry,r,depth=0,square=False):
    def shape(v):
        return np.sign(v)*abs(v)**.35 if square else v
    pipe(mat, [(x+rx*shape(cos(a)), y+ry*shape(sin(a)), z+depth*shape(sin(a))) for a in np.linspace(0,tau,49)],r,12)


def clasp(x,z,h,w,mat="Steel"):
    loop(mat,x,0,z,w,h,.022,square=True)
    pipe(mat,[(x-.025,-h,z),(x-.025,h,z)],.014)
    pipe(mat,[(x-.025,0,z),(x+.035,0,z+.024),(x+w,0,z+.01)],.013)


def leather(rx, rz, half, x=0, black=False, dip=0):
    face,lining,edge,thread = ("Jet","Black","Black","Seam") if black else ("Hide","Liner","Edge","Cord")
    def pos(a,h,d=0):
        return (x+(rx+d)*sin(a),h-dip*max(0,cos(a))**6,(rz+d)*cos(a))
    angles=np.linspace(0,tau,113)
    for mat, section in [(face,[(-half,-.009),(-half+.011,0),(half-.011,0),(half,-.009)]),
                         (lining,[(half,-.009),(half,-.04),(-half,-.04),(-half,-.009)])]:
        grid(mat,[[pos(a,h,d) for a in angles] for h,d in section])
    for s in [-1,1]:
        pipe(edge,[pos(a,s*(half-.009)) for a in angles],.008)
        n=int(80*rx)
        for i in range(n):
            pipe(thread,[pos((i+t)*tau/n,s*(half-.029),.001) for t in (.1,.62)],.004,5)
    return pos


def belt(name, half):
    collar=name=="collar"
    drop=name=="crotch_belt"
    rx,rz=(1,.71) if collar else (1.17,.76)
    pos=leather(rx,rz,half,dip=.09 if drop else 0)
    if drop:
        loop("Steel",0,-.14,rz+.017,.115,.114,.023)
        path=[(0,-.18-.51*sin(t),.73*cos(t)) for t in np.linspace(0,pi,55)]
        for mat,dx in [("Hide",.083),("Liner",.073)]:
            grid(mat,[[(s*dx,y+(mat=="Liner")*.02,z) for s in [-1,1]] for _,y,z in path])
        for s in [-1,1]:
            pipe("Edge",[(s*.08,y,z) for _,y,z in path],.012)
        gem("Steel",(0,-.015,.766),(.033,.033,.015))
    else:
        clasp(0,rz+.037,half+.008,.145)
        if collar:
            loop("Steel",0,-half-.075,rz+.057,.134,.13,.021)
            pipe("Gunmetal",[(-.065,-half,rz+.047),(.065,-half,rz+.047)],.031)
    for s in [-1,1]:
        for a in [.32,.5,.68,.86,1.04] if s>0 else [.41,.67]:
            p=pos(s*a,0,.005)
            gem("Steel",p,(.027,.027,.016))
            if s>0:gem("Black",pos(s*a,0,.017),(.016,.016,.011))
        a=-.23 if s<0 else 1.25
        grid("Hide",[[pos(t,h,.02) for t in np.linspace(a-.04,a+.04,6)] for h in [-half,half]])
        for t in [a-.04,a+.04]:
            pipe("Edge",[pos(t,h,.017) for h in [-half,half]],.008)
    export(name)


def mask():
    leather(.93,.63,.086,black=True)
    def p(t,v,d=0):
        x=.93*t
        y=.028+.285*cos(t*1.1)-v*(.54-.14*abs(t)**3-.136*np.exp(-t*t*32))
        z=.78-.43*t*t+.04*sin(v*pi)+d
        return (x,y,z)
    ts=np.linspace(-1,1,81)
    for depth,mat in [(0,"Jet"),(-.062,"Black")]:
        grid(mat,[[p(t,v,depth) for t in ts] for v in np.linspace(0,1,10)])
    for a in [0,1]:
        pipe("Black",[p(t,a) for t in ts],.024)
        grid("Black",[[p(t,a,d) for t in ts] for d in [0,-.062]])
        for t in ts[:-1:2]:
            pipe("Seam",[p(k,.1+.8*a,.004) for k in [t,t+.028]],.005)
    for s in [-1,1]:
        for v in [.26,.72]:
            gem("Steel",p(.9*s,v,.012),(.033,.032,.025))
        grid("Black",[[p(s,v,d) for d in [0,-.062]] for v in np.linspace(0,1,10)])
        pipe("Jet",[(s*.91,0,.025),(s*.9,0,.39)],.064)
    export("blindfold")


def gag_core():
    """Shared insert, centred on the Patent sphere of either strap assembly."""
    # Turn a continuous profile from the recessed front port to the rounded end.
    def turn(material, profile):
        parts[material].append(tm.creation.revolve(np.asarray(profile)[::-1, ::-1], sections=64))

    turn("Black", [(.236, 0), (.236, .080), (.29, .086), (.337, .087)])
    shell = [(.337, .087), (.346, .089), (.353, .094), (.356, .101)]
    shell += [(.37*cos(t), .37*sin(t)) for t in np.linspace(.30, 2.46, 32)]
    shell += [(-.300,.218), (-.312,.209), (-.327,.205), (-.345,.203),
              (-.42,.198), (-.56,.201), (-.69,.209), (-.8,.213), (-.88,.211)]
    shell += [(-.88-.213*sin(t), .211*cos(t)) for t in np.linspace(.08, pi/2, 16)]
    turn("Crimson", shell)
    # The same pair of dark sockets mates with the rings of both harnesses.
    for side in (-1, 1):
        def socket(material, x, r, half):
            gem(material, (side*x, 0, -.071), (half, r, r), 3)
        socket("Black", .351, .105, .041)
        socket("Gunmetal", .379, .072, .024)
        socket("Black", .398, .043, .013)
        socket("Steel", .409, .023, .009)
    export("gag_core")


def gag(harness):
    y=-.39 if harness else 0
    pos=leather(.94,.60,.11,black=True)
    for pieces in parts.values():
        for piece in pieces:piece.apply_translation([0,y,0])
    gem("Patent",(0,y,.63),(.37,.37,.37),4)
    for s in [-1,1]:
        loop("Steel",s*.46,y,.559,.105,.144,.019)
        for i in [.69,.83,1.32]:
            x,_,z=pos(i*s,0,.009)
            gem("Steel",(x,y,z),(.024,.024,.024))
        if harness:
            curve=np.array([(s*(.47+.23*sin(t*pi)),y+.10+1.02*sin(t),.54*cos(t)) for t in np.linspace(0,pi,65)])
            grid("Jet",[[p+[dx,0,0] for dx in [-.073,.073]] for p in curve])
            for dx in [-.07,.07]:pipe("Black",curve+[dx,0,0],.012)
            for p in curve[4:31:6]:gem("Steel",p+[0,0,.009],(.023,.023,.023))
            loop("Steel",s*.52,.63,.17,.089,.07,.014,square=True)
    if harness:
        grid("Jet",[[(x,.725-.12*x*x+d,.01) for x in np.linspace(-.59,.59,20)] for d in [-.078,.078]])
        for d in [-.078,.078]:pipe("Black",[(x,.725-.12*x*x+d,.01) for x in np.linspace(-.59,.59,20)],.01)
    export("harness_gag" if harness else "ball_gag")


def bit_gag():
    clasp(0,-.94,.08,.092)
    for piece in parts["Steel"]:
        piece.apply_translation([0,.22,0])
    # The narrow waist and raised end stops belong to one rubber sleeve.
    # Close the profile underneath so the highlight on the front stays continuous.
    angles = np.linspace(-pi/2, 3*pi/2, 49)
    profile = [(0, .105), (.045, .114), (.15, .126), (.39, .132), (.445, .128),
               (.46, .137), (.49, .137), (.506, .126), (.51, .07), (.51, .005)]
    sleeve = [(-x, r) for x, r in profile[:0:-1]] + profile
    grid("Jet", [[(x, r*sin(t), .69+r*cos(t)) for t in angles] for x, r in sleeve])
    for side in (-1, 1):
        loop("Steel", side*.577, 0, .69, .081, .125, .017)
        gem("Gunmetal", (side*.514, 0, .69), (.038, .06, .065))
        pipe("Black", [(side*.452, .128*sin(t), .69+.128*cos(t)) for t in angles], .007)

    # Leave the front of the strap open between the two metal rings.
    arc = np.linspace(.748, tau-.748, 113)
    def pos(t, h, d=0):
        return ((.95+d)*sin(t), h+.11*(1-cos(t)), (.91+d)*cos(t))
    for mat, section in [("Jet", [(.064,-.008), (.058,0), (-.058,0), (-.064,-.008)]),
                         ("Black", [(-.064,-.008), (-.064,-.03), (.064,-.03), (.064,-.008)])]:
        grid(mat, [[pos(t,h,d) for t in arc] for h,d in section])
    for t in [arc[0], arc[-1]]:
        pipe("Black", [pos(t, h) for h in [-.062,.062]], .024)
    for side in (-1, 1):
        pipe("Black", [pos(t,side*.059,-.006) for t in arc], .007)
        for t in [.88, 1.03]:
            gem("Steel", pos(side*t, 0), (.022,.022,.022))
    export("bit_gag")


# Half the centre spacing, outside radius and half the band height.
CUFF_DIMENSIONS = {
    "handcuffs": (.85, .45, .057),
    "finger_cuffs": (.53, .41, .126),
    "toe_cuffs": (.459, .41, .094),
    "leather_ankle_cuffs": (.83, .365, .191),
    "short_ankle_shackles": (.96, .45, .164),
    "ankle_shackles": (.57, .45, .164),
}


def cuffs(name):
    ankle=name=="leather_ankle_cuffs"
    toe=name=="toe_cuffs"
    finger=name=="finger_cuffs"
    shackle=name in ("short_ankle_shackles","ankle_shackles")
    center,r,h=CUFF_DIMENSIONS[name]
    for s in [-1,1]:
        x=s*center
        if ankle:
            pos=leather(r,r,h,x)
            clasp(x,.399,.146,.105)
            for a in [-1.1,-.68,.68,1.1]:
                gem("Steel",pos(a,0,.003),.027)
            for a in [-.43,.43]:
                grid("Edge",[[pos(t,h,.013) for t in [a-.067,a+.067]] for h in [-.19,.19]])
        else:
            for mat,profile in [("Steel",[(-h,-.019),(-h+.018,0),(h-.018,0),(h,-.019)]),
                                ("Gunmetal",[(h,-.019),(h,-.08),(-h,-.08),(-h,-.019)])]:
                grid(mat,[[(x+(r+d)*sin(t),v,(r+d)*cos(t)) for t in np.linspace(0,tau,100)] for v,d in profile])
            for sign in [-1,1]:
                pipe("Steel",[(x+(r-.012)*sin(t),sign*h,(r-.012)*cos(t)) for t in np.linspace(0,tau,100)],.011)
            if shackle:
                # Keep the ankle bands polished and plain except for the inner link mounts.
                gem("Steel",(x-s*r,0,0),(.054,.083,.098))
                continue
            if finger:
                # Paired finger rings share a rigid lock block, with a hinge at each outer edge.
                pipe("Gunmetal", [(x+s*r,-h,0),(x+s*r,h,0)], .058, 20)
                for sign in [-1,1]:
                    gem("Steel",(x+s*r,sign*h,0),(.054,.015,.054))
                continue
            bx=x-s*(r-.024)
            parts["Gunmetal"].append(tm.creation.box([.14,h*2+.02,.32]).apply_translation([bx,0,0]))
            if not toe:
                for sign in [-1,1]:
                    pipe("Steel",[(x+.474*sin(t),sign*.05,.474*cos(t)) for t in np.linspace(-1.55*s,1.53*s,54)],.032)
                    gem("Steel",(x+s*.45,sign*.043,0),(.076,.044,.075))
            gem("Steel",(bx,h+.009,0),(.061,.012,.079))
            gem("Black",(bx,h+.022,0),(.023,.005,.026))
            pipe("Black",[(bx,h+.024,0),(bx,h+.024,.049)],.009)
    if finger:
        parts["Gunmetal"].append(tm.creation.box([.34,.29,.39]))
        for sign in [-1,1]:
            loop("Steel",0,.145*sign,0,.142,0,.012,.162,square=True)
            gem("Brass",(0,.148*sign,0),(.108,.015,.118))
            gem("Black",(0,.164*sign,-.025),(.041,.005,.041))
            pipe("Black",[(0,.164*sign,-.008),(0,.164*sign,.066)],.018)
    elif name=="short_ankle_shackles":
        for i in range(-2,3):
            loop("Steel",i*.186,-.102*(1-(i/2)**2),0,.144,.098 if i%2 else 0,.031,0 if i%2 else .098)
    elif name=="ankle_shackles":
        loop("Steel",0,0,0,.124,0,.035,.084,square=True)
    elif not toe:
        for i in range(-3,4):
            loop("Steel",i*.124,-.075*(1-(i/3)**2),0,.099,.062 if i%2 else 0,.018,0 if i%2 else .062)
    export(name)


def rope(fine=False):
    # Plied strands around the two limbs and a pair of perpendicular centre wraps.
    radius = .033 if fine else .046
    count = 3 if fine else 4

    def strand(path, turns):
        tangent = np.gradient(path, axis=0)
        axis = np.eye(3)[np.argmin(abs(tangent).max(axis=0))]
        normal = np.cross(tangent, axis)
        normal /= np.linalg.norm(normal, axis=1)[:,None]
        side = np.cross(tangent, normal)
        side /= np.linalg.norm(side, axis=1)[:,None]
        phase = np.linspace(0, tau * turns, len(path))[:,None]
        for ply in range(3):
            a = phase + ply * tau / 3
            centres = path + .37 * radius * (np.cos(a) * normal + np.sin(a) * side)
            pipe("Fibre", centres, .65 * radius, 7)

    for n in range(count):
        a = np.linspace(0, tau, 321)
        x = .97 * np.sin(a)
        y = (n - (count - 1) / 2) * 1.93 * radius * (1 - .22 * np.exp(-x*x*16))
        z = .48 * np.cos(a) * (1 - .50 * np.exp(-x*x*17))
        strand(np.column_stack((x, y, z)), 24)
    for n in [-1, 1]:
        a = np.linspace(0, tau, 121)
        x = radius * (n + .46 * np.sin(a))
        y = (count + .5) * radius * np.sign(np.sin(a)) * abs(np.sin(a))**.64
        z = (.25 + 1.7 * radius) * np.sign(np.cos(a)) * abs(np.cos(a))**.64
        strand(np.column_stack((x, y, z)), 8)
    export("fine_rope" if fine else "rope")


if __name__=="__main__":
    rope()
    rope(True)
    for name,h in [("belt",.142),("fine_belt",.085),("crotch_belt",.14),("collar",.204)]:
        belt(name,h)
    for name in CUFF_DIMENSIONS:
        cuffs(name)
    mask()
    gag_core()
    gag(False)
    gag(True)
    bit_gag()
