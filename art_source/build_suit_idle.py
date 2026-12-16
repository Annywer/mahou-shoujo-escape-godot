"""Build both Cubism models from the game's unmodified textures.

From project root, using NumPy and py-moc3 0.1.0:
  python art_source/build_suit_idle.py <py-moc3 parent> <scratch>
  node art_source/bake_suit_idle.cjs <scratch> <Cubism Core Web JS>
  godot --headless --script art_source/import_suit_idle.gd -- <scratch>
"""
import sys, json, shutil, itertools, math
from pathlib import Path
import numpy as np
sys.path.insert(0,sys.argv[1])
from moc3 import Moc3
from moc3._core import SECTION_LAYOUT, ElemType
root=Path(sys.argv[2])
# Correct the v3 vertex and index table order in py-moc3 0.1.0.
for a,b in [(41,44),(82,83)]: SECTION_LAYOUT[a],SECTION_LAYOUT[b]=SECTION_LAYOUT[b],SECTION_LAYOUT[a]
ids=['ParamBodyAngleX','ParamHipShift','ParamBreath','ParamHairSwing','ParamEyeBallX','ParamEyeBallY']
names=['肩背转动','重心','呼吸','发梢','视线左右','视线上下']

def ease(x):
    a=np.clip(x,0.,1.)
    return a*a*(3-2*a)

def deform(x,y,back):
    def blob(cx,cy,wx,wy):return np.exp(-((x-cx)/wx)**2-((y-cy)/wy)**2)
    def xy(a,b):return np.stack((a,b),-1)
    if back:
        top=ease((1810-y)/710)
        face=ease((890-y)/250)
        u=(x-660)/420
        # Shorten the receding shoulder, pivot about the far side of the neck.
        turn=xy(top*(18-8*u+7*blob(700,1160,275,360))-face*(10+.014*(y-600)),
                top*(-8*u+face*(.015*(x-545)+2.2)))
        hip=blob(613,2230,930,620)
        pelvis=xy(-16*hip-5*blob(570,1730,660,440), 5*u*hip*ease((3050-y)/440))
        air=xy(3*u*blob(590,1190,640,405),-7.4*blob(600,1080,920,515)-3.3*face)
        hair=xy(-8*blob(1032,1675,100,410)+6*blob(185,885,103,300),4*blob(1030,1720,115,445))
        # Sloped eye, upper lash line and the lower lid. The fringe occludes the outside edge.
        t=x-431
        lid=411-.47*t+.009*t*t
        low=466-.86*t+.001*t*t
        near=ease((x-380)/33)*ease((466-x)/22)*ease((y-lid)/21)*ease((low-y)/21)
        far=ease((x-287)/16)*ease((333-x)/10)*ease((y-532)/12)*ease((576-y)/12)
        ex=xy(8*near+3.5*far,-4.0*near-1.6*far)
        ey=xy(1.0*near,5.2*near+2.9*far)
    else:
        face=ease((506-y)/130)
        u=(x-331)/222
        top=ease((1100-y)/460)
        turn=xy(top*(8+6*blob(328,695,170,260))-face*(4+.014*(y-355)),top*(3.9*u-face*.009*(x-331)))
        hip=blob(333,1160,570,425)*ease((2150-y)/560)
        pelvis=xy(-9.3*hip-2.4*blob(340,1530,530,310)*ease((2160-y)/400), -3.4*u*hip)
        air=xy(2.3*u*blob(331,683,297,201),-4.6*blob(330,605,492,260)-1.4*face)
        hair=xy(7*blob(42,942,80,270)+6*blob(610,954,80,280),2.8*blob(44,975,85,240)-3*blob(621,975,78,250))
        a=y-290-.10*(x-278)
        b=y-316-.24*(x-399)
        mask=ease((37-abs(x-278))/21)*ease((17-abs(a))/9)+ease((37-abs(x-399))/21)*ease((17-abs(b))/9)
        ex=xy(6*mask,1.1*mask)
        ey=xy(0*mask,2.7*mask)
    return np.stack([turn,pelvis,air,hair,ex,ey])

def pose(t):
    q=t*math.tau/14
    return [.71*math.sin(2*q)+.29*math.sin(3*q-.42), .78*math.sin(2*q-.56)+.22*math.sin(q+.39),
            .51-.40*math.cos(3*q+.15)-.09*math.cos(6*q-.52), .76*math.sin(2*q-1.14)+.24*math.sin(3*q-1.8)]

def build(back):
    folder=root/'models'/('Back' if back else 'Front')
    folder.mkdir(exist_ok=True, parents=True)
    W,H=(1200,3076) if back else (662,2410)
    art='hero_latex_suit'+('_back' if back else '')+'.png'
    shutil.copyfile(Path('factory/art')/art,folder/'portrait.png')
    def write(name,**kw): (folder/name).write_text(json.dumps(dict(Version=3,**kw),ensure_ascii=False,indent=1),encoding='utf-8')
    X,Y,A,B=(268,390,216,200) if back else (212,250,248,100)
    xs=np.unique(np.r_[np.linspace(0,W,64),np.linspace(X,X+A,64)])
    ys=np.unique(np.r_[np.linspace(0,H,160),np.linspace(Y,Y+B,64)])
    cols,rows=len(xs),len(ys)
    pts=np.stack(np.meshgrid(xs,ys),-1).reshape(-1,2)
    cells=np.arange(cols*(rows-1)).reshape(rows-1,cols)[:,:-1].ravel()
    idx=np.stack([cells,cells+cols,cells+1,cells+1,cells+cols,cells+cols+1],axis=-1).ravel()
    keys=[[-1.,1.],[-1.,1.],[0.,1.],[-1.,1.],[-1.,1.],[-1.,1.]]
    params=np.array([v[::-1] for v in itertools.product(*reversed(keys))])
    displacements=deform(*pts.T,back)
    base=pts-[W/2,H/2]
    forms=[]
    for v in params:
        p=base+np.tensordot(v,displacements,axes=1)
        g=p.reshape(rows,cols,2)
        for hh in [g,g[::-1,::-1]]:
            a=hh[:-1,1:]-hh[:-1,:-1];b=hh[1:,:-1]-hh[:-1,:-1]
            assert (a[:,:,0]*b[:,:,1]-a[:,:,1]*b[:,:,0]).min()>0
        forms.append((p*.001).ravel())
    n=len(pts)
    m=Moc3();m.header.version=1
    m.canvas.pixels_per_unit=1000
    m.canvas.origin_x=W/2;m.canvas.origin_y=H/2
    m.canvas.canvas_width=W;m.canvas.canvas_height=H
    for j,count in {4:1,5:6,9:64,10:n*128,11:6,12:1,13:6,14:12,15:n*2,16:len(idx),18:1,19:1}.items():m.counts[j]=count
    for e in SECTION_LAYOUT:
        if e.elem_type!=ElemType.RUNTIME:m[e.name]=[("" if e.elem_type==ElemType.STR64 else 0)]*m.counts[e.count_idx]
    def assign(group,**kwargs):
        for k,v in kwargs.items():m[group+"."+k]=v
    assign("art_mesh",ids=["Suit"],keyform_binding_band_indices=[0],parent_part_indices=[-1],parent_deformer_indices=[-1],visibles=[True],enables=[True],keyform_begin_indices=[0],keyform_counts=[64],vertex_counts=[n],position_index_counts=[len(idx)],drawable_flags=[4],uv_begin_indices=[0],position_index_begin_indices=[0])
    assign("art_mesh_keyform",opacities=[1.]*64,draw_orders=[0.]*64,keyform_position_begin_indices=[i*n*2 for i in range(64)])
    m["uv.xys"]=(pts/[W,H]).ravel().tolist();m["keyform_position.xys"]=np.array(forms).ravel().tolist();m["position_index.indices"]=idx.tolist()
    assign("draw_order_group",object_begin_indices=[0],object_counts=[1],object_total_counts=[1],min_draw_orders=[0],max_draw_orders=[0])
    assign("draw_order_group_object",types=[0],indices=[0],group_indices=[-1])
    assign("parameter",ids=ids,min_values=[v[0] for v in keys],max_values=[v[1] for v in keys],default_values=[0.]*6,repeats=[False]*6,decimal_places=[3]*6,keyform_binding_begin_indices=list(range(6)),keyform_binding_counts=[1]*6)
    m["keyform_binding_index.indices"]=list(range(6))
    assign("keyform_binding_band",begin_indices=[0],counts=[6])
    assign("keyform_binding",keys_begin_indices=list(range(0,12,2)),keys_counts=[2]*6)
    m["keys.values"]=sum(keys,[])
    (folder/'portrait.moc3').write_bytes(m.to_bytes())
    curves=[]
    for k in range(4):
        seg=[0.,pose(0)[k]]
        for j in range(1,421):seg.extend([0,j/30,pose(j/30)[k]])
        curves.append(dict(Target="Parameter",Id=ids[k],Segments=[round(z,7) for z in seg]))
    write('idle.motion3.json',Meta=dict(Duration=14,Fps=30,Loop=True,AreBeziersRestricted=True,CurveCount=4,TotalSegmentCount=1680,TotalPointCount=1684,UserDataCount=0,TotalUserDataSize=0),Curves=curves)
    write('portrait.cdi3.json',Parameters=[dict(Id=i,GroupId="",Name=name) for i,name in zip(ids,names)],ParameterGroups=[],Parts=[])
    write('portrait.model3.json',FileReferences=dict(Moc='portrait.moc3',Textures=['portrait.png'],DisplayInfo='portrait.cdi3.json',Motions=dict(Idle=[dict(File='idle.motion3.json',FadeInTime=.3,FadeOutTime=.3)])))
    print(folder,n)
build(False)
build(True)
