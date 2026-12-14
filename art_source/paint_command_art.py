"""Paint the command rail, enamel ability badges and posture pictograms at 4×."""
from pathlib import Path
import math
import random
from PIL import Image, ImageDraw, ImageFilter

ROOT=Path(__file__).resolve().parents[1]/"factory"/"art"/"commands"
ROOT.mkdir(exist_ok=True)
S=4
def xy(p): return tuple(round(c*S) for c in p)
def poly(p,fill): d.polygon([xy(v) for v in p],fill=fill)
def line(p,fill,w=1):
    d.line([xy(v) for v in p],fill=fill,width=max(1,round(w*S)),joint="curve")
def ellipse(box,fill,outline=None,w=1):
    d.ellipse(xy(box),fill=fill,outline=outline,width=round(w*S))
def rect(box,r,fill,edge=None,w=1):
    d.rounded_rectangle(xy(box),radius=round(r*S),fill=fill,outline=edge,width=round(w*S))
def star(x,y,r,small,color):
    pts=[]
    for i in range(8):
        a=i*math.pi/4
        q=r if i%2==0 else small
        pts.append((x+math.sin(a)*q,y-math.cos(a)*q))
    poly(pts,color)

for name,base,edge in [
    ("rail_tech",(38,35,43),(224,178,119)),("rail_magic",(40,35,51),(178,153,227)),("rail_items",(33,41,44),(137,194,181))]:
    w,h=240,82
    im=Image.new("RGBA",(w*S,h*S))
    d=ImageDraw.Draw(im)
    mask=Image.new("L",im.size); md=ImageDraw.Draw(mask)
    contour=[(1,15),(15,1),(113,1),(118,4),(230,4),(239,12),(239,66),(224,81),(8,81),(1,74)]
    md.polygon([xy(p) for p in contour],fill=231)
    pix=im.load();rng=random.Random(36)
    for y in range(im.height):
        v=y/im.height
        for x in range(im.width):
            u=x/im.width
            lam=(1-v)**3*11+6*math.exp(-8*u)-v*3+rng.uniform(-2,2)
            pix[x,y]=tuple(max(0,min(255,round(c+lam))) for c in base)+(255,)
    im.putalpha(mask);d=ImageDraw.Draw(im)
    line(contour+[contour[0]],"#6e6976",1)
    line([(2,15),(15,2),(78,2)],edge,1.5)
    line([(2,17),(16,4),(62,4)],"#6a626b",.7)
    line([(10,78),(222,78),(235,65)],"#14151d",2)
    line([(228,5),(237,13),(237,30)],"#8c8794",.9)
    line([(223,77),(235,65)],edge,1.5)
    line([(11,28),(34,28),(39,26),(90,26)],(*edge,125),.65)
    for k in range(3):
        line([(220+k*4,11),(217+k*4,16)],(*edge,150),1)
    for x,y in [(8,71),(231,23)]:
        ellipse((x-1.5,y-1.5,x+1.5,y+1.5),"#161721")
        line([(x-.7,y+.3),(x+.7,y-.3)],"#8d8590",.8)
    im.resize((w,h),Image.Resampling.LANCZOS).save(ROOT/(name+".png"))

outlines={"ink":"#292634","shadow":"#785c49","mid":"#d49a62","pale":"#ffe0a7","shine":"#fff1ce"}
for name in ["punch","kick","perception","bolt","unlock","stand","sit","lie","gait","reverse"]:
    im=Image.new("RGBA",(64*S,64*S));d=ImageDraw.Draw(im)
    ink=outlines["ink"];mid=outlines["mid"];gold=outlines["pale"]
    if name=="punch":
        poly([(16,26),(21,18),(43,14),(51,20),(51,34),(46,40),(42,52),(28,55),(18,45)],ink)
        poly([(18,28),(26,18),(44,16),(49,22),(48,32),(41,43),(29,48),(21,41)],mid)
        for i in range(4):
            x=17+i*8;y=20-1.5*i
            rect((x,y,x+9,y+15),3,gold,ink,1.4)
            line([(x+2,y+2),(x+6,y+1.7)],"#fff7db",1.7)
        poly([(19,30),(30,26),(38,29),(37,34),(29,35),(27,40),(22,39)],gold)
        line([(19,30),(30,26),(38,29),(37,34),(29,35)],ink,1.7)
        poly([(23,43),(40,39),(45,49),(28,56)],"#7c6257")
        line([(24,44),(39,41),(42,45),(27,50)],gold,2)
    elif name=="kick":
        poly([(32,12),(47,17),(39,35),(47,33),(53,37),(51,44),(24,51),(13,46),(12,40),(22,34)],ink)
        poly([(33,14),(44,18),(37,35),(28,39),(18,40),(24,34)],mid)
        poly([(16,39),(26,37),(34,33),(39,36),(47,35),(51,38),(49,41),(25,48),(15,45)],gold)
        line([(15,46),(25,50),(51,43)],"#9b7160",2)
        for i in range(3):line([(28+i*2,30-i*4),(34+i*2,33-i*4)],"#fff2ce",1.8)
        for i in range(2):line([(6+i*4,29-i*5),(18+i*3,26-i*5)],mid,1.4)
    elif name=="perception":
        pts=[(5,33),(12,25),(24,19),(35,17),(46,21),(58,31),(49,38),(37,44),(26,46),(14,41)]
        poly(pts,"#d3c3ff");line(pts+[pts[0]],ink,2)
        ellipse((23,21,41,42),"#816da6","#f4e6ff",1.7);ellipse((28,26,36,36),ink)
        star(34,25,5,1.6,"#fff7d0")
        line([(10,23),(20,17),(30,15)],"#a09ac8",1.6);star(49,13,5,1.4,gold)
    elif name=="bolt":
        poly([(6,49),(18,36),(8,39),(30,20),(25,29),(46,14),(41,33),(31,44),(31,38)],"#917bc1")
        poly([(10,44),(33,22),(46,19),(37,34)],"#c6b5f8")
        star(42,24,16,5,"#f6e5ff");star(42,24,8,2,"#fff4c9")
        line([(8,53),(23,44)],"#aea4ed",2);star(22,15,4,1.1,gold)
    elif name=="unlock":
        line([(20,44),(43,22)],ink,9);line([(20,44),(43,22)],gold,5)
        line([(20,44),(26,49),(30,44)],mid,4)
        line([(25,39),(29,43)],gold,4)
        ellipse((34,11,54,31),ink,gold,4);ellipse((40,17,48,25),"#75648f")
        star(15,25,7,2,"#ddd2fa");star(50,37,4,1,gold)
    else:
        color="#f5deae"
        paths={
          "stand":((32,12),[[(32,23),(31,39),(25,53)],[(31,39),(37,53)],[(29,25),(23,35)],[(34,25),(40,34)]]),
          "sit":((29,14),[[(29,24),(28,36),(41,37),(42,50)],[(31,24),(35,31),(42,31)],[(16,41),(29,41)]]),
          "lie":((13,33),[[(23,34),(35,35),(49,34),(55,39)],[(24,35),(32,30),(40,32)],[(8,44),(54,44)]]),
          "gait":((31,11),[[(30,23),(26,35),(17,42)],[(27,35),(38,39),(43,50)],[(30,24),(41,30)],[(28,25),(19,30)]]),
          "reverse":(None,[[(49,23),(30,23),(18,34),(30,44)],[(14,27),(7,34),(14,41)]])
        }
        head,strokes=paths[name]
        if head:ellipse((head[0]-5,head[1]-5,head[0]+5,head[1]+5),color)
        for j,ps in enumerate(strokes):
            thick=5.4 if j<2 else 3.4
            line(ps,color,thick)
            for p in (ps[0],ps[-1]):
                r=thick/2;ellipse((p[0]-r,p[1]-r,p[0]+r,p[1]+r),color)
    im.resize((96,96),Image.Resampling.LANCZOS).save(ROOT/(name+".png"))
