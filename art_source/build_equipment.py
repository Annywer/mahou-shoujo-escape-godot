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
    "Brass": ("efbd69", .25, .8), "Crimson": ("a51726", .30, .02)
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


def cuffs(name):
    ankle=name=="leather_ankle_cuffs"
    toe=name=="toe_cuffs"
    center=.83 if ankle else (.459 if toe else .85)
    for s in [-1,1]:
        x=s*center
        if ankle:
            pos=leather(.365,.365,.191,x)
            clasp(x,.399,.146,.105)
            for a in [-1.1,-.68,.68,1.1]:
                gem("Steel",pos(a,0,.003),.027)
            for a in [-.43,.43]:
                grid("Edge",[[pos(t,h,.013) for t in [a-.067,a+.067]] for h in [-.19,.19]])
        else:
            r=.41 if toe else .45
            h=.094 if toe else .057
            for mat,profile in [("Steel",[(-h,-.019),(-h+.018,0),(h-.018,0),(h,-.019)]),
                                ("Gunmetal",[(h,-.019),(h,-.08),(-h,-.08),(-h,-.019)])]:
                grid(mat,[[(x+(r+d)*sin(t),v,(r+d)*cos(t)) for t in np.linspace(0,tau,100)] for v,d in profile])
            for sign in [-1,1]:
                pipe("Steel",[(x+(r-.012)*sin(t),sign*h,(r-.012)*cos(t)) for t in np.linspace(0,tau,100)],.011)
            bx=x-s*(r-.024)
            parts["Gunmetal"].append(tm.creation.box([.14,h*2+.02,.32]).apply_translation([bx,0,0]))
            if not toe:
                for sign in [-1,1]:
                    pipe("Steel",[(x+.474*sin(t),sign*.05,.474*cos(t)) for t in np.linspace(-1.55*s,1.53*s,54)],.032)
                    gem("Steel",(x+s*.45,sign*.043,0),(.076,.044,.075))
            gem("Steel",(bx,h+.009,0),(.061,.012,.079))
            gem("Black",(bx,h+.022,0),(.023,.005,.026))
            pipe("Black",[(bx,h+.024,0),(bx,h+.024,.049)],.009)
    if not toe:
        for i in range(-3,4):
            loop("Steel",i*.124,-.075*(1-(i/3)**2),0,.099,.062 if i%2 else 0,.018,0 if i%2 else .062)
    export(name)


if __name__=="__main__":
    for name,h in [("belt",.142),("fine_belt",.085),("crotch_belt",.14),("collar",.204)]:
        belt(name,h)
    for name in ["handcuffs","toe_cuffs","leather_ankle_cuffs"]:
        cuffs(name)
    mask()
    gag_core()
    gag(False)
    gag(True)
