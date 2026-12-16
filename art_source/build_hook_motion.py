"""Create a dedicated two-layer Cubism rig and motion for hook interaction.
Usage with py-moc3 0.1.0: python build_hook_motion.py <library-dir> <armbinder.zip> <output>
Run bake_qte_motion.cjs with the output folder and group Idle, then import_qte_motion.gd.
"""
import itertools
import json
import math
import sys
import zipfile
from pathlib import Path

import numpy as np

sys.path.insert(0, sys.argv[1])
from moc3 import Moc3
from moc3._core import SECTION_LAYOUT, ElemType

# v3 section order, as in build_suit_idle.py.
for a, b in [(41, 44), (82, 83)]:
    SECTION_LAYOUT[a], SECTION_LAYOUT[b] = SECTION_LAYOUT[b], SECTION_LAYOUT[a]

out = Path(sys.argv[3])
out.mkdir(parents=True, exist_ok=True)
with zipfile.ZipFile(sys.argv[2]) as source:
    (out / 'texture.png').write_bytes(source.read('armbinder/texture.png'))

parameters = dict(ParamBalance='重心', ParamBodyAngleX='肩背倾斜', ParamHeadBalance='头部回正',
                  ParamSleeveSwing='手臂跟随', ParamHairSwing='发梢惯性', ParamBreath='呼吸')
layers = [
    ('Body', (0, 0, 1536, 2304), (3, 3), (0, 1, 2, 4, 5)),
    ('Sleeve', (444, 1164, 632, 848), (3, 2314), (0, 1, 3, 5)),
]


def smooth(t):
    t = np.clip(t, 0, 1)
    return t*t*(3-2*t)


def fields(points, sleeve):
    x, y = points.T
    u = x-755
    # Shift over the planted legs, then incline above the pelvis. Both pieces
    # share these fields so the upper edge of the sleeve stays sewn to the body.
    balance = smooth((2304-y)/880)
    torso = smooth((1740-y)/1120)
    neck = smooth((725-y)/190)
    breath = np.exp(-((y-790)/440)**2)
    fringe = smooth((abs(u)-218)/126)*smooth((y-500)/550)*smooth((1870-y)/420)
    arm = smooth((y-1200)/650) if sleeve else y*0
    xy = lambda a, b: np.stack([a, b], axis=1)
    return np.stack([
        xy(16*balance, -0.010*u*balance),
        xy((32+0.024*(870-y))*torso, (0.048-0.022*neck)*u*torso),
        xy(0.030*(640-y)*neck, 0.030*(u-46)*neck),
        xy(23*arm, (0.036*u-1.5)*arm),
        xy(29*fringe, 0.013*u*fringe),
        xy(0.005*u*breath, -5*breath-2.5*neck),
    ])


def build_model():
    m = Moc3()
    m.header.version = 1
    m.canvas.pixels_per_unit = 1000
    m.canvas.origin_x, m.canvas.origin_y = 768, 1152
    m.canvas.canvas_width, m.canvas.canvas_height = 1536, 2304
    uv, faces, positions, offsets, orders = [], [], [], [], []
    counts, starts, sizes, triangles, tex, idx = [], [], [], [], [], []
    for order, (name, (x, y, w, h), (tx, ty), axes) in enumerate(layers):
        cols, rows = (43, 58) if order else (79, 118)
        pts = np.stack(np.meshgrid(np.linspace(x,x+w,cols), np.linspace(y,y+h,rows)), -1).reshape(-1,2)
        cells = np.arange((rows-1)*cols).reshape(-1,cols)[:,:-1].ravel()
        tri = np.stack([cells,cells+cols,cells+1,cells+1,cells+cols,cells+cols+1], -1).ravel()
        starts.append(len(offsets))
        counts.append(2**len(axes))
        sizes.append(len(pts))
        triangles.append(len(tri))
        tex.append(len(uv))
        idx.append(len(faces))
        faces.extend(tri.tolist())
        pixels = [tx+0.5,ty+0.5]+(pts-[x,y])*[(w-1)/w,(h-1)/h]
        uv.extend((pixels/[2048,4096]).ravel().tolist())
        data = fields(pts, order == 1)[list(axes)]
        for keys in itertools.product([-1.,1.], repeat=len(axes)):
            delta = np.tensordot(keys[::-1], data, axes=1)
            # Check both halves of the grid at maximum horizontal gain.
            grid = (pts+delta*[2,1]).reshape(rows,cols,2)
            for g in (grid,grid[::-1,::-1]):
                a, b = g[:-1,1:]-g[:-1,:-1], g[1:,:-1]-g[:-1,:-1]
                assert np.all(a[:,:,0]*b[:,:,1]-a[:,:,1]*b[:,:,0] > 0)
            offsets.append(len(positions))
            orders.append(float(order))
            positions.extend(((pts+delta-[768,1152])*0.001).ravel().tolist())
            positions.extend([0.]*(-len(positions)%16))

    bands = [list(layer[3]) for layer in layers]
    q, n = len(parameters), len(layers)
    for key, value in {4:n,5:q,9:len(offsets),10:len(positions),11:sum(map(len,bands)),12:n,
                       13:q,14:2*q,15:len(uv),16:len(faces),18:1,19:n}.items():
        m.counts[key] = value
    for e in SECTION_LAYOUT:
        if e.elem_type != ElemType.RUNTIME:
            m[e.name] = ["" if e.elem_type == ElemType.STR64 else 0]*m.counts[e.count_idx]

    def assign(group, **kwargs):
        for k,v in kwargs.items():
            m[group+"."+k] = v

    assign("art_mesh", ids=[a[0] for a in layers], keyform_binding_band_indices=list(range(n)),
           parent_part_indices=[-1]*n, parent_deformer_indices=[-1]*n, visibles=[True]*n, enables=[True]*n,
           keyform_begin_indices=starts, keyform_counts=counts, vertex_counts=sizes, position_index_counts=triangles,
           drawable_flags=[4]*n, uv_begin_indices=tex, position_index_begin_indices=idx)
    assign("art_mesh_keyform", opacities=[1.]*len(offsets), draw_orders=orders, keyform_position_begin_indices=offsets)
    m["uv.xys"], m["keyform_position.xys"], m["position_index.indices"] = uv, positions, faces
    assign("draw_order_group", object_begin_indices=[0], object_counts=[n], object_total_counts=[n],
           min_draw_orders=[0], max_draw_orders=[n-1])
    assign("draw_order_group_object", types=[0]*n, indices=list(range(n)), group_indices=[-1]*n)
    assign("parameter", ids=list(parameters), min_values=[-1.]*q, max_values=[1.]*q, default_values=[0.]*q,
           repeats=[False]*q, decimal_places=[3]*q, keyform_binding_begin_indices=list(range(q)), keyform_binding_counts=[1]*q)
    m["keyform_binding_index.indices"] = sum(bands, [])
    assign("keyform_binding_band", begin_indices=[0,len(bands[0])], counts=list(map(len,bands)))
    assign("keyform_binding", keys_begin_indices=list(range(0,2*q,2)), keys_counts=[2]*q)
    m["keys.values"] = [-1.,1.]*q
    (out/'portrait.moc3').write_bytes(m.to_bytes())


def write(name, **fields):
    (out/name).write_text(json.dumps(dict(Version=3, **fields), ensure_ascii=False), encoding='utf-8')


# Half-second controls for two unequal weight transfers. The periodic cubic
# spline keeps position, velocity and acceleration continuous at the seam.
WEIGHT = (0, .72, 1.02, .78, .19, -.48, -.91, -.83, -.43,
          .22, .77, .89, .70, .15, -.58, -.98, -.94, -.72)


def shift(t):
    k = math.floor(2*t)
    s = 2*t-k
    a,b,c,d = (WEIGHT[i % len(WEIGHT)] for i in range(k-1,k+3))
    return (a*(1-s)**3 + b*(4-6*s*s+3*s**3) + c*(1+3*s+3*s*s-3*s**3) + d*s**3)/6


def pose(t):
    # Hips lead. The head counterbalances and the loose ends settle after
    # the shoulders reverse. Inhalation is shorter than exhalation.
    p = math.tau*t/9
    torso = shift(t-.04)
    hips = .86*shift(t+.085)
    head = -.52*shift(t-.17)
    sleeve = .45*shift(t-.19) + .42*(shift(t-.32)-torso)
    hair = 1.14*(shift(t-.38)-torso) + .26*(shift(t-.54)-shift(t-.18))
    air = 3*p + .23*math.sin(p)
    breath = .82*math.sin(air+.18*math.sin(air))
    return [hips,torso,head,sleeve,hair,breath]


build_model()
curves = []
for i, param in enumerate(parameters):
    segments = [0.,round(pose(0)[i],7)]
    for tick in range(1,271):
        value = pose(tick/30)[i]
        assert abs(value) <= 1
        segments.extend([0,round(tick/30,7),round(value,7)])
    curves.append(dict(Target='Parameter', Id=param, Segments=segments))
write('hook.motion3.json', Meta=dict(Duration=9,Fps=30,Loop=True,AreBeziersRestricted=True,CurveCount=len(curves),
      TotalSegmentCount=270*len(curves),TotalPointCount=271*len(curves),UserDataCount=0,TotalUserDataSize=0), Curves=curves)
write('portrait.cdi3.json', Parameters=[dict(Id=k, Name=v, GroupId='') for k,v in parameters.items()], ParameterGroups=[], Parts=[])
write('portrait.model3.json', FileReferences=dict(Moc='portrait.moc3',Textures=['texture.png'],DisplayInfo='portrait.cdi3.json',
      Motions=dict(Idle=[dict(File='hook.motion3.json',FadeInTime=0.25,FadeOutTime=0.25)])))
