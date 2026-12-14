"""Bake the equipment viewer's armbinder and its independently visible fittings."""
from collections import defaultdict
from pathlib import Path
from math import cos, sin, pi, tau
import numpy as np
import trimesh
from trimesh.visual.material import PBRMaterial

OUT = Path(__file__).resolve().parents[1] / "items/models/armbinder.glb"
parts = defaultdict(list)
palette = {
    "Patent": ([156, 29, 59, 255], .22, .10),
    "Piping": ([104, 19, 46, 255], .36, .05),
    "Lining": ([59, 30, 42, 255], .78, .0),
    "Harness": ([42, 35, 42, 255], .42, .06),
    "Lace": ([59, 39, 45, 255], .44, .04),
    "Steel": ([202, 198, 202, 255], .23, .82),
    "Stitch": ([155, 105, 105, 255], .66, .0),
}

def sheet(group, material, rings, reverse=False):
    rings = np.array(rings)
    height, width, _ = rings.shape
    faces = []
    for row in range(height - 1):
        for col in range(width - 1):
            a = row * width + col
            faces.extend([(a, a+1, a+width), (a+1, a+width+1, a+width)])
    if reverse:
        faces = [f[::-1] for f in faces]
    parts[group, material].append(trimesh.Trimesh(vertices=rings.reshape(-1, 3), faces=faces, process=False))

def tube(group, material, points, radius, sides=8):
    pts = np.array(points, dtype=float)
    delta = np.gradient(pts, axis=0)
    axis = delta / np.linalg.norm(delta, axis=1)[:, None]
    guide = np.eye(3)[np.argmin(np.abs(axis).max(axis=0))]
    cross = np.cross(axis, guide)
    cross /= np.linalg.norm(cross, axis=1)[:, None]
    up = np.cross(axis, cross)
    angles = np.linspace(0, tau, sides + 1)
    rings = pts[:, None, :] + radius * (np.cos(angles)[None,:,None]*cross[:,None,:] + np.sin(angles)[None,:,None]*up[:,None,:])
    sheet(group, material, rings)

def loop(group, material, x, y, z, width, height, r):
    # Superellipse makes a rounded keeper frame with an open center.
    pts = []
    for angle in np.linspace(0, tau, 41):
        cx, cy = cos(angle), sin(angle)
        pts.append((x+width*np.sign(cx)*abs(cx)**.52, y+height*np.sign(cy)*abs(cy)**.52, z))
    tube(group, material, pts, r)

stations = [-1.32,-1.27,-1.13,-.96,-.84,-.74,-.60,-.25,.10,.36,.56,.63]
widths = [.04,.13,.225,.253,.236,.202,.246,.318,.395,.455,.505,.515]
depths = [.03,.10,.146,.165,.158,.145,.160,.185,.221,.246,.274,.276]
ys = np.unique(np.r_[stations,np.linspace(stations[0], stations[-1], 72)])

def shell(y, a, inset=0, folded=True):
    rx, rz = np.interp(y,stations,widths), np.interp(y,stations,depths)
    crease = .013*sin(24*y+1.7*sin(2*a))*(.45+.55*cos(a)**2) if folded else 0
    return np.array([(rx+inset+crease)*sin(a), y, (rz+inset+crease)*cos(a)])

def opening(y):
    return .20 if y>-.70 else .058

# A red patent shell with a lined hollow opening, a laced placket and turned hems.
angles = np.linspace(0,1,81)
sheet("Sleeve","Patent",[[shell(y, opening(y)+t*(tau-2*opening(y))) for t in angles] for y in ys])
sheet("Sleeve","Lining",[[shell(y,t*tau,-.020) for t in angles] for y in ys], True)
for y in [stations[0],stations[-1]]:
    lip = [shell(y,t*tau) for t in angles]
    tube("Sleeve","Piping",lip,.014)
    sheet("Sleeve","Piping",[[shell(y,t*tau,d) for t in angles] for d in [-.021,0]])
for side in [-1,1]:
    tube("Sleeve","Piping",[shell(y,side*opening(y),.005) for y in ys],.010)
    tube("Sleeve","Piping",[shell(y,side*1.94,.005) for y in ys],.008)
    for y in np.linspace(-1.19,.60,59):
        a = side*(opening(y)+.084)
        tube("Sleeve","Stitch",[shell(t,a,.005) for t in [y,y+.016]],.003,5)
    for y in [-.72,.48]:
        pts = [shell(y+d,side*.97,r) for d,r in [(-.098,0),(-.074,.058),(.074,.058),(.098,0)]]
        tube("Sleeve","Piping",pts,.019)
        for p in [pts[1],pts[-2]]:
            loop("Sleeve","Steel",*p,.012,.012,.005)
eye_y = np.linspace(-.64,.55,10)
for y in eye_y:
    for side in [-1,1]:
        x, _, z = shell(y,side*.27,.013)
        loop("Sleeve","Steel",x,y,z,.018,.017,.0055)
for lo, hi in zip(eye_y,eye_y[1:]):
    for side in [-1,1]:
        a, b = shell(lo,side*.27,.021), shell(hi,-side*.27,.021)
        pts = [(1-t)*a+t*b+[0,0,.017*sin(t*pi)] for t in np.linspace(0,1,8)]
        tube("Sleeve","Lace",pts,.010)
for y in np.linspace(-1.24,-.76,25):
    tip = shell(y,0,.017)
    tube("Sleeve","Steel",[tip+[-.012,0,0],tip+[.012,0,0]],.0045,6)
loop("Sleeve","Steel",0,-.77,shell(-.77,0,.025)[2],.013,.045,.007)

def cuff(group, h, width):
    # A closed strap casts a lip shadow around the patent sleeve.
    cross = [(-width/2,.014),(-width/2,.036),(-width/2+.008,.043),(width/2-.008,.043),(width/2,.036),(width/2,.014),(-width/2,.014)]
    sheet(group,"Harness",[[shell(h+dy,t*tau,offset,False) for t in angles] for dy,offset in cross])
    x, _, z = shell(h,0,.051,False)
    loop(group,"Steel",x,h,z,.083,width*.53,.012)
    tube(group,"Steel",[(x-.010,h-width*.48,z),(x-.010,h+width*.48,z)],.007)
    tube(group,"Steel",[(x-.010,h,z),(x+.074,h,z+.007)],.006)
    for a in [.37,.57,.77]:
        p = shell(h,a,.048,False)
        loop(group,"Steel",*p,.007,.008,.0025)

    for side in [-1,1]:
        tube(group,"Piping",[shell(h+side*(width/2-.009),t*tau,.044,False) for t in angles],.0045)

cuff("UpperBand",.48,.117)
cuff("WristBand",-.70,.099)

# Each shoulder loop has an arched front, a rear return and two rows of stitching.
def ribbon(points):
    values = np.asarray(points)
    tangents = np.gradient(values,axis=0)
    across = np.cross(tangents,[0,0,1])
    across /= np.linalg.norm(across,axis=1)[:,None]
    edge = across*.043
    sheet("Shoulders","Harness",[[p-e,p+e] for p,e in zip(values,edge)])
    for side in [-1,1]:
        edge_pts = values+side*edge
        tube("Shoulders","Harness",edge_pts,.007)
        inner = values+side*edge*.72+[0,0,.005]
        for i in range(0,len(inner)-1,3):
            tube("Shoulders","Stitch",inner[i:i+2],.0022,5)

def path(anchors):
    # Cubic Hermite interpolation through the shoulder and its return path.
    a = np.array(anchors)
    tangents = np.gradient(a,axis=0)
    result = []
    for i in range(len(a)-1):
        for t in np.linspace(0,1,10,endpoint=False):
            result.append((2*t**3-3*t*t+1)*a[i]+(t**3-2*t*t+t)*tangents[i]+(-2*t**3+3*t*t)*a[i+1]+(t**3-t*t)*tangents[i+1])
    return result+[a[-1]]

for sign in [-1,1]:
    ribbon(path([[sign*.38,.58,.15],[sign*.24,.73,.18],[sign*.042,.87,.175]]))
    strap = path([[sign*.045,.985,.17],[sign*.24,1.15,.14],[sign*.43,1.28,.055],[sign*.51,1.24,-.08],[sign*.46,1.02,-.21],[sign*.31,.62,-.20]])
    ribbon(strap)
    loop("Shoulders","Steel",*(strap[13]+[0,0,.012]),.054,.037,.01)
    for idx in [3,6,9]:
        loop("Shoulders","Steel",*(strap[idx]+[0,0,.006]),.009,.01,.004)
loop("Shoulders","Steel",0,.925,.175,.085,.074,.014)

scene = trimesh.Scene()
for (group, name), meshes in parts.items():
    mesh = trimesh.util.concatenate(meshes)
    triangles = mesh.vertices[mesh.faces]
    face_normals = np.cross(triangles[:,1] - triangles[:,0], triangles[:,2] - triangles[:,0])
    normals = np.zeros_like(mesh.vertices)
    for corner in range(3):
        np.add.at(normals, mesh.faces[:,corner], face_normals)
    mesh.vertex_normals = normals / np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1e-10)
    rgba, rough, metal = palette[name]
    srgb = np.array(rgba[:3]) / 255.0
    linear = np.where(srgb <= .04045, srgb/12.92, ((srgb + .055)/1.055)**2.4)
    material = PBRMaterial(name=name,baseColorFactor=np.r_[np.round(linear*255),255].astype(np.uint8),
                           metallicFactor=metal,roughnessFactor=rough,doubleSided=True)
    mesh.visual = trimesh.visual.TextureVisuals(material=material)
    node = group + "_" + name
    scene.add_geometry(mesh,node_name=node,geom_name=node)
scene.export(OUT, include_normals=True)
