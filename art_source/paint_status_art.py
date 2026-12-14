"""Bake the status illustrations from the supplied costume studies and original painted props.

Run normally to rebuild the atlas. Use --references RED.png BLACK.png FRONT.png to refresh
the small transparent reference studies kept with the other art sources.
"""
import argparse
import math
from pathlib import Path

from PIL import Image, ImageChops, ImageColor, ImageDraw, ImageEnhance, ImageFilter, ImageOps

HERE = Path(__file__).resolve().parent
STUDIES = HERE / "status_studies.webp"
ATLAS = HERE.parent / "factory/art/commands/status_atlas.png"
STUDY = 240
CELL = 96
S = 3
PX = CELL * S
AA = Image.Resampling.LANCZOS
INK = "#201c2b"
SILVER = "#e7e5eb"
CREAM = "#fff1d9"
ROSE = "#db536c"
LAVENDER = "#cba2ed"

# Paths are in the pixel coordinates of the corresponding references.
LEGS = [(529,1070),(536,1137),(552,1175),(576,1215),(594,1254),(615,1292),
        (638,1337),(652,1376),(652,1417),(642,1461),(625,1503),(617,1544),
        (618,1598),(627,1654),(642,1706),(654,1765),(659,1805),(647,1853),
        (649,1905),(640,1962),(630,2034),(623,2088),(626,2132),(643,2155),
        (665,2168),(670,2188),(677,2226),(697,2246),(727,2250),(761,2245),
        (782,2229),(795,2207),(805,2164),(806,2123),(801,2082),(798,2036),
        (801,1976),(808,1926),(822,1883),(829,1852),(848,1803),(867,1761),
        (882,1702),(894,1645),(900,1592),(897,1538),(890,1494),(890,1445),
        (901,1394),(914,1346),(927,1304),(944,1260),(959,1216),(971,1177),
        (979,1138),(975,1099),(965,1070)]
ARMS = [(630,1040),(644,1117),(660,1173),(669,1231),(677,1301),(685,1365),
        (700,1426),(713,1484),(729,1546),(742,1600),(747,1660),(753,1719),
        (750,1783),(749,1847),(753,1894),(767,1935),(801,1973),(833,1994),
        (857,2017),(883,2024),(898,2007),(911,1967),(934,1931),(941,1892),
        (934,1822),(927,1762),(916,1706),(916,1653),(926,1584),(949,1505),
        (967,1419),(981,1341),(989,1251),(1007,1178),(1027,1096),(1050,1038)]
UPPER_ARM = [(567,719),(588,685),(622,658),(661,645),(702,639),(742,651),
             (772,677),(789,714),(793,771),(802,836),(820,908),(824,970),
             (820,1028),(832,1099),(848,1161),(828,1198),(723,1223),(666,1213),
             (650,1174),(635,1131),(619,1077),(593,1018),(566,951),(548,895),
             (538,835),(538,792),(548,749)]
HEAD_SIDE = [(466,352),(474,262),(494,171),(531,113),(591,67),(663,34),(744,25),
             (832,40),(900,75),(956,134),(993,206),(1011,288),(1002,392),(979,457),
             (940,477),(900,494),(871,543),(822,582),(773,609),(729,623),(691,612),
             (651,591),(620,566),(588,537),(558,579),(529,604),(512,545),(515,482),
             (485,467),(469,418)]


def spline(points, closed=False, steps=6):
    pts = list(points)
    result = []
    for i in range(len(pts) if closed else len(pts)-1):
        a = pts[(i-1) % len(pts)] if closed or i else pts[i]
        b = pts[i]
        c = pts[(i+1) % len(pts)]
        d = pts[(i+2) % len(pts)] if closed or i+2 < len(pts) else c
        for j in range(steps):
            t = j / steps
            result.append(tuple(.5*((2*b[k])+(-a[k]+c[k])*t
                +(2*a[k]-5*b[k]+4*c[k]-d[k])*t*t
                +(-a[k]+3*b[k]-3*c[k]+d[k])*t*t*t) for k in (0,1)))
    result.append(pts[0] if closed else pts[-1])
    return result


def refresh_studies(red, black, front):
    red, black, front = (Image.open(p).convert("RGBA") for p in (red, black, front))
    sheet = Image.new("RGBA",(5*STUDY,3*STUDY))
    eyes=[(636,262),(650,254),(666,246),(684,244),(700,247),(710,253),
          (716,267),(720,283),(722,295),(733,298),(746,303),(760,308),
          (770,305),(782,290),(793,268),(804,268),(818,272),(829,278),
          (837,286),(842,301),(842,315),(836,326),(826,336),(812,341),
          (796,339),(780,334),(767,323),(758,314),(746,311),(733,306),
          (719,302),(704,309),(689,315),(673,317),(661,314),(649,307),
          (640,297),(637,285),(635,273)]
    mouthpiece=[(636,354),(647,355),(654,351),(664,352),(673,359),(675,368),
                (702,374),(710,363),(724,358),(737,360),(748,370),(752,380),
                (781,385),(790,375),(798,375),(804,381),(813,378),(816,387),
                (807,396),(798,407),(787,407),(781,402),(778,399),(750,395),
                (743,404),(732,408),(720,407),(709,402),(703,396),(701,390),
                (675,383),(670,389),(662,392),(653,388),(648,379),(644,373),(639,368)]
    # A change of crop changes the anatomical landmark as well as the strap position.
    pieces = [
        (red,LEGS,(510,1071,999,1429),-12), (red,LEGS,(591,1381,939,1828),14),
        (red,LEGS,(596,1770,866,2120),-17), (red,LEGS,(506,1081,1002,1960),-18),
        (black,UPPER_ARM,(525,675,860,1157),20), (black,ARMS,(641,1171,1009,1651),-18),
        (black,ARMS,(700,1522,969,2024),-25), (black,ARMS,(608,1021,1076,2018),-22),
        (front,eyes,(590,189,885,353),-6), (black,HEAD_SIDE,(451,16,1025,633),0),
        (front,None,(611,1978,828,2194),-18), (front,None,(609,2210,828,2414),28),
        (front,None,(612,2315,825,2414),-6), (front,mouthpiece,(645,345,808,414),25),
    ]
    for i,(im,outline,crop,angle) in enumerate(pieces):
        cut = im.crop(crop)
        if i==11:
            # Isolate the instep strap for its single-effect badge.
            toe_band=(689,2345,751,2376)
            x0,y0,x1,y1=toe_band
            patch=im.crop((x0,y0-23,x1,y1-23))
            original=im.crop(toe_band)
            red=ImageChops.subtract(original.getchannel("R"),original.getchannel("G"))
            cut.paste(patch,(x0-crop[0],y0-crop[1]),red.point(lambda v:min(255,max(0,(v-14)*15))))
        if outline is None:
            # The foot studies sit on white. Keep the gap between the two ankles transparent.
            mask = ImageOps.grayscale(cut).point(lambda v: max(0,min(255,(205-v)*8)))
        else:
            mask = Image.new("L",im.size)
            ImageDraw.Draw(mask).polygon(spline(outline,True),fill=255)
            mask = mask.crop(crop)
        cut.putalpha(mask)
        cut = cut.rotate(angle,Image.Resampling.BICUBIC,expand=True)
        cut = cut.crop(cut.getbbox())
        cut.thumbnail((STUDY-8,STUDY-8),AA)
        sheet.alpha_composite(cut,((i%5)*STUDY+(STUDY-cut.width)//2,
                                   (i//5)*STUDY+(STUDY-cut.height)//2))
    sheet.save(STUDIES,lossless=True,method=6)


def coords(points):
    return [(round(x*S),round(y*S)) for x,y in points]


def box(rect):
    return tuple(round(v*S) for v in rect)


class Badge:
    def __init__(self, tone):
        self.im = Image.new("RGBA",(PX,PX))
        self.d = ImageDraw.Draw(self.im)
        self.tone = tone
        mask = Image.new("L",self.im.size)
        ImageDraw.Draw(mask).rounded_rectangle(box((1,1,95,95)),radius=13*S,fill=255)
        base = Image.new("RGB",self.im.size)
        light = ImageColor.getrgb(tone)
        dark = (29,26,39)
        bd = ImageDraw.Draw(base)
        for y in range(PX):
            v=(1-y/PX)**1.65*.36
            rgb=tuple(round(a*(1-v)+b*v) for a,b in zip(dark,light))
            bd.line((0,y,PX,y),fill=rgb)
        self.im.paste(base,(0,0),mask)
        self.d.rounded_rectangle(box((2,2,94,94)),radius=12*S,outline="#706275",width=S)
        self.path([(9,24),(9,13),(15,8),(33,8)],tone,1.4)
        self.path([(68,89),(81,89),(88,83)],tone,1.3)

    def path(self, pts, color, width=2, smooth=False):
        if smooth: pts=spline(pts)
        self.d.line(coords(pts),fill=color,width=max(1,round(width*S)),joint="curve")

    def shape(self, pts, fill, edge=INK, width=2, smooth=True):
        if smooth: pts=spline(pts,True)
        self.d.polygon(coords(pts),fill=fill)
        if edge: self.path(pts+[pts[0]],edge,width)

    def ellipse(self, rect, fill, edge=None, width=2):
        self.d.ellipse(box(rect),fill=fill,outline=edge,width=max(1,round(width*S)))

    def star(self,x,y,r,inner,color):
        pts=[]
        for i in range(8):
            a=i*math.pi/4-math.pi/2
            length=inner if i%2 else r
            pts.append((x+math.cos(a)*length,y+math.sin(a)*length))
        self.shape(pts,color,None,smooth=False)

    def study(self, sheet, index, area=(8,7,88,90)):
        x=(index%5)*STUDY
        y=(index//5)*STUDY
        sprite=sheet.crop((x,y,x+STUDY,y+STUDY))
        sprite=sprite.crop(sprite.getbbox())
        sprite=ImageEnhance.Color(sprite).enhance(1.20)
        sprite=ImageEnhance.Brightness(sprite).enhance(1.12)
        l,t,r,b=box(area)
        sprite=ImageOps.contain(sprite,(r-l,b-t),AA)
        layer=Image.new("RGBA",self.im.size)
        layer.alpha_composite(sprite,((l+r-sprite.width)//2,(t+b-sprite.height)//2))
        alpha=layer.getchannel("A")
        halo=alpha.filter(ImageFilter.MaxFilter(2*S+1))
        self.im.paste("#e1cad2",(0,0),halo)
        self.im.paste("#432d3f",(0,0),alpha.filter(ImageFilter.MaxFilter(3)))
        self.im.alpha_composite(layer)

    def belt(self, a, b, thickness, red=True):
        x,y=a; u,v=b
        length=math.hypot(u-x,v-y)
        tx,ty=(u-x)/length,(v-y)/length
        nx,ny=-ty,tx
        def p(f,h): return (x+(u-x)*f+nx*h,y+(v-y)*f+ny*h)
        w=thickness/2
        self.shape([p(0,-w),p(.44,-w-1.7),p(.83,-w-1),p(1,-w),p(1,w),p(.54,w+1),p(0,w)],
                   "#ad354f" if red else "#47404b",INK,2,False)
        self.path([p(.04,-w+1),p(.44,-w),p(.95,-w+1)],"#ff95a2" if red else "#aaa2ac",1.8)
        self.path([p(.05,w-1),p(.54,w),p(.94,w-1)],"#662b43" if red else "#25222e",1.5)
        clip=[p(.61,-w-1.5),p(.84,-w-1.5),p(.84,w+1.5),p(.61,w+1.5),p(.61,-w-1.5)]
        self.path(clip,"#262431",4.5)
        self.path(clip,SILVER,2.4)
        self.path([p(.57,0),p(.70,0)],CREAM,1.8)
        dot=p(.28,0)
        self.ellipse((dot[0]-1.4,dot[1]-1.4,dot[0]+1.4,dot[1]+1.4),SILVER)

    def linked(self):
        # The joining rings mark a fully bound pair even at HUD size.
        for x,y in [(69,78),(78,72)]:
            ring=[(x-6,y+1),(x-2,y-4),(x+3,y-6),(x+6,y-3),
                  (x+5,y),(x,y+5),(x-4,y+6),(x-6,y+3),(x-6,y+1)]
            self.path(ring,INK,6,True)
            self.path(ring,SILVER,3.2,True)
        self.path([(72,77),(76,73)],CREAM,2.5)

    def leg_level(self, number):
        self.shape([(54,91),(54,61),(62,54),(92,54),(92,82),(83,91)],
                   "#312635","#e9a6af",1.8,False)
        if number == 1:
            self.path([(64,67),(73,62),(73,84)],CREAM,5.4)
            self.path([(65,84),(82,84)],CREAM,5.4)
        else:
            self.path([(63,68),(66,63),(74,61),(80,64),(81,69),
                       (77,74),(65,82),(63,84),(82,84)],CREAM,5.0)

    def tier(self, number):
        # Single/double chevrons survive downsampling and do not imply a lock.
        self.shape([(63,92),(68,69),(90,65),(91,82),(83,91)],"#2a2633",None,smooth=False)
        for j in range(number):
            y=83-j*8
            self.path([(69,y+2),(78,y-2),(85,y-7)],self.tone,3.7)

    def drop(self,x,y,r,color):
        self.shape([(x,y-r*1.3),(x+r*.77,y),(x+r*.70,y+r*.6),(x,y+r*.88),
                    (x-r*.7,y+r*.55),(x-r*.76,y)],color,INK,2)
        self.path([(x-r*.43,y),(x-r*.38,y+r*.32),(x-r*.15,y+r*.48)],"#eafbff",2,True)

    def heart(self,x,y,r,fill):
        self.shape([(x,y+r*.86),(x-r*.83,y+.06*r),(x-r*.88,y-r*.42),
                    (x-r*.57,y-r*.73),(x-r*.23,y-r*.70),(x,y-r*.46),
                    (x+r*.30,y-r*.75),(x+r*.66,y-r*.70),(x+r*.90,y-r*.40),
                    (x+r*.82,y+r*.07)],fill,INK,2.6)
        self.path([(x-r*.68,y-r*.30),(x-r*.57,y-r*.48),(x-r*.39,y-r*.50)],"#ffcad8",2.6,True)

    def hand(self, fingers):
        # Glove construction: separate finger tips, thenar pad, cuff and palm seam.
        contour=[(33,82),(29,65),(20,55),(12,43),(13,37),(18,36),(29,46),
                 (26,32),(22,19),(24,15),(29,16),(37,35),(34,15),(36,9),(41,10),
                 (47,33),(46,12),(50,8),(55,11),(57,34),(61,18),(65,15),(69,20),
                 (66,41),(66,52),(64,60),(63,70),(65,82)]
        self.shape(contour,"#927581","#302737",2.4)
        self.shape([(33,48),(29,21),(33,28),(39,40),(42,40),(38,15),(42,19),(48,37),
                    (53,38),(51,14),(54,19),(56,42),(61,42),(66,22),(64,49),(56,61),
                    (46,69),(36,64),(30,54),(17,42),(27,47)],"#c9a6ab",None)
        self.path([(32,48),(40,53),(44,61)],"#755467",2,True)
        self.path([(52,70),(59,65),(66,55)],"#705466",2,True)
        self.belt((30,77),(64,70),5,False)
        if fingers: self.belt((24,26),(67,18),12,False)
        else: self.belt((26,53),(71,42),16,False)


def sorcery(b):
    # A broken incantation: an open mouth and a broken magic star.
    b.shape([(10,59),(21,48),(29,44),(35,46),(42,42),(51,45),(59,51),
             (51,61),(42,68),(31,71),(20,68)],"#ec859e",INK,2.6)
    b.shape([(16,60),(28,52),(37,54),(47,49),(55,50),(43,60),(32,65),(22,64)],"#663044",None)
    b.path([(20,65),(29,68),(37,66)],"#ffd5d6",2,True)
    b.path([(43,33),(46,24),(57,17),(68,17)],"#e4c075",3,True)
    b.path([(78,22),(84,30),(82,39)],"#edc278",3,True)
    b.shape([(60,17),(62,29),(71,31),(60,38),(58,48),(54,38),(45,36),(55,30)],"#ffe1a2",INK,1.8,False)
    b.shape([(76,44),(71,53),(79,53),(68,69),(70,57),(63,58)],LAVENDER,INK,1.6,False)


def eye_mask(b):
    # A continuous padded mask with a raised nose bridge and rear elastic.
    loop=[(8,51),(12,36),(23,27),(40,23),(58,22),(78,27),(87,39),(87,44)]
    b.path(loop,INK,8,True)
    b.path(loop,"#807287",3.2,True)
    outline=[(8,45),(19,37),(40,33),(64,32),(83,34),(88,41),(85,58),
             (78,65),(69,67),(57,63),(51,58),(47,57),(42,63),(34,70),
             (24,72),(16,68),(11,60)]
    b.shape(outline,"#534957","#eedee6",2.6)
    b.shape([(13,47),(24,40),(43,37),(66,36),(82,38),(82,49),(76,60),
             (68,62),(54,55),(47,52),(39,59),(33,65),(25,67),(18,63)],
            "#302c39","#746976",1.7)
    b.path([(19,46),(34,41),(51,39),(68,39)],"#998996",2,True)


def steel_corner(b):
    b.shape([(9,41),(49,21),(87,32),(53,57)],"#95b2bd",INK,2.5,False)
    b.shape([(9,41),(53,57),(53,73),(10,56)],"#4e697d",INK,2.5,False)
    b.shape([(53,57),(87,32),(86,47),(54,74)],"#394859",INK,2.3,False)
    b.shape([(43,68),(54,71),(64,65),(62,83),(54,88),(44,83)],"#657e89",INK,2,False)
    b.path([(15,41),(51,53),(80,34)],"#d2e2df",2.1)
    b.path([(53,56),(53,70)],CREAM,2.7)
    b.ellipse((22,41,28,45),"#405362")
    b.star(55,47,15,3.2,"#fff0ab")
    b.star(68,19,5,1.5,CREAM)


def oil(b):
    im=Image.open(HERE.parent/"items/squeeze_oil.png").convert("RGBA")
    im=im.crop(im.getbbox()).rotate(-24,Image.Resampling.BICUBIC,expand=True)
    im=ImageOps.contain(im,(61*S,78*S),AA)
    b.im.alpha_composite(im,(8*S,10*S))
    b.drop(72,66,13,"#80c9b5")


def draw(i,sheet):
    tone=("#ec9eb8" if i<2 else "#e78091" if i<8 else "#bcaccf" if i<15
          else "#a4c2db" if i==15 else "#e6a0c6" if i<19 else "#9ed8bc")
    b=Badge(tone)
    if i==0:
        b.study(sheet,13,(5,13,91,82))
    elif i==1:
        sorcery(b)
    elif i in (2,3):
        b.study(sheet,i-2,(6,9,88,86))
        b.leg_level(i-1)
    elif i in (4,5,6):
        b.study(sheet,i+6,(5,8,91,89))
    elif i==7:
        b.study(sheet,3,(4,4,83,91))
        b.linked()
    elif i in (8,9):
        b.study(sheet,i-4,(5,7,90,88))
        b.tier(i-7)
    elif i==10:
        b.study(sheet,6,(7,6,89,90))
    elif i in (11,12):
        b.hand(i==12)
    elif i==13:
        b.study(sheet,7,(4,4,83,92))
        b.linked()
    elif i==14:
        eye_mask(b)
    elif i==15:
        b.study(sheet,9,(4,5,82,85))
        b.drop(73,60,14,"#86bede")
        b.path([(23,81),(50,81),(50,90),(23,90),(23,81)],"#b7cfe4",2.4)
        b.path([(53,83),(53,88)],"#b7cfe4",2)
        b.path([(26,85),(32,85)],"#f2ab8c",4)
    elif i==16:
        b.heart(46,47,32,"#d86482")
        b.path([(10,57),(28,57),(37,49),(44,64),(51,39),(58,53),(83,48)],INK,6)
        b.path([(10,55),(28,55),(37,47),(44,62),(51,37),(58,51),(83,46)],"#ffe1aa",3)
    elif i==17:
        burst=[]
        for k in range(20):
            angle=k*math.pi/10
            radius=42 if k%2==0 else 26
            burst.append((48+math.cos(angle)*radius,47+math.sin(angle)*radius))
        b.shape(burst,"#b86686",INK,2.3,False)
        b.heart(48,47,23,"#fbaabe")
        b.star(72,26,11,2.7,"#ffe7b4")
        b.star(26,69,7,1.7,CREAM)
    elif i==18:
        b.heart(35,33,21,"#997dba")
        for y in (56,66,76):
            b.path([(12,y-2),(28,y+3),(43,y+1),(55,y-4),(69,y-5),(83,y-3)],
                   "#b693c5" if y!=56 else "#f1c1d6",2.8,True)
        b.star(72,30,8,2,CREAM)
    elif i==19:
        steel_corner(b)
    else:
        oil(b)
    return b.im.resize((CELL,CELL),AA)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--references",nargs=3,metavar=("RED","BLACK","FRONT"))
    args=parser.parse_args()
    if args.references:
        refresh_studies(*args.references)
    sheet=Image.open(STUDIES).convert("RGBA")
    atlas=Image.new("RGBA",(7*CELL,3*CELL))
    for i in range(21):
        atlas.alpha_composite(draw(i,sheet),((i%7)*CELL,(i//7)*CELL))
    atlas.save(ATLAS,optimize=True)


if __name__=="__main__":
    main()
