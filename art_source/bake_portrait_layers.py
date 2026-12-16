"""Build local portrait patches. Pass the clean original followed by reference images 1–5."""
import argparse
from math import exp
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ART = Path(__file__).resolve().parents[1] / "factory" / "art"
# The existing transparent portrait is this crop of the clean original.
ORIGIN = (390, 0)
PADDING = 32
ATLAS_WIDTH = 1280


def patch(before, after, base_matte, extend_mask=True):
    channels = ImageChops.difference(before, after).split()
    delta = ImageChops.lighter(ImageChops.lighter(channels[0], channels[1]), channels[2])
    # Ignore single-level colour drift from clipboard export. Extend the painted
    # region slightly so mipmaps include the reference shading around each strap.
    changed = delta.point(lambda v: 255 if v > 2 else 0)
    x, y, right, bottom = changed.getbbox()
    bounds = (max(0, x-8), max(0, y-8), min(after.width, right+8), min(after.height, bottom+8))
    change = changed.crop(bounds)
    mask = change.filter(ImageFilter.MaxFilter(15)) if extend_mask else change
    art = after.crop(bounds).convert("RGBA")
    matte = base_matte.crop(bounds)
    rgb = art.load()
    alpha = matte.load()
    edited = change.load()
    # New outlines may extend a few pixels beyond the old cutout.
    for cy in range(art.height):
        for cx in range(art.width):
            if alpha[cx, cy] == 255 or not edited[cx, cy]:
                continue
            r, g, b, _ = rgb[cx, cy]
            coverage = min(255, max(0, (250-min(r,g,b))*255//155))
            if coverage > alpha[cx, cy]:
                alpha[cx, cy] = coverage
                if coverage < 255:
                    rgb[cx, cy] = tuple(max(0, 255-(255-c)*255//coverage) for c in (r,g,b)) + (255,)
    art.putalpha(ImageChops.multiply(mask, matte))
    return art, bounds[:2]


# Registered bounds of the painted leather. Multiple bands keep the cloth
# between independent straps out of the pigment mask.
TOE_STRAP = (293, 2340, 365, 2374)
LEATHER_BANDS = {
    "ArmsLow": [(130, 551, 544, 646)],
    "ArmsHigh": [(130, 551, 544, 646), (192, 806, 493, 859)],
    "ArmsFull": [(111, 447, 545, 1011)],
    "Belt": [(132, 947, 539, 1167)],
    "BeltFull": [(309, 969, 373, 1168)],
    "Chest": [(159, 729, 543, 812)],
    "ChestFull": [(153, 730, 539, 825)],
    "Collar": [(265, 419, 376, 469)],
    "Legs": [(92, 1222, 561, 1306), (137, 1357, 529, 1436),
             (185, 1497, 489, 1567), (196, 1690, 473, 1764),
             (189, 1829, 479, 1893), (245, 2062, 412, 2115),
             (233, 2250, 418, 2299), TOE_STRAP],
}


def black_leather(art, origin, name):
    result = art.copy()
    for bounds in LEATHER_BANDS[name]:
        left, top, right, bottom = bounds
        band = (left-origin[0], top-origin[1], right-origin[0], bottom-origin[1])
        original = art.crop(band)
        piece = original.copy()
        darken_pigment(piece, low_arm=bounds == LEATHER_BANDS["ArmsLow"][0],
                       gain=1.40 if bounds == TOE_STRAP else 1.0,
                       buckle_span=(245-left, 415-left) if name == "Legs" and bounds in LEATHER_BANDS["Legs"][:3] else None)
        if name == "Collar":
            # The pink neck shadow shares the leather's red hue above the rim.
            edge = Image.new("L", piece.size)
            rim = [(270,457),(270,432),(273,430),(275,425),(291,429),
                   (309,432),(325,434),(338,432),(353,431),(362,431),
                   (362,434),(367,435),(369,445),(372,450),(371,460),
                   (351,466),(291,465)]
            ImageDraw.Draw(edge).polygon([(x-left, y-top) for x, y in rim], fill=255)
            piece = Image.composite(piece, original, edge.filter(ImageFilter.GaussianBlur(0.6)))
        result.paste(piece, band[:2])
    return result


def silver_toe_finish(piece, original):
    source, out = original.load(), piece.load()
    for x in range(piece.width):
        # Trace the dyed rim on each curved toe, including partial edge pixels.
        core = [y for y in range(piece.height) if source[x, y][0] - source[x, y][1] > 65]
        if not core:
            continue
        top, bottom = core[0], core[-1]
        for y in range(max(0, top-1), min(piece.height, bottom+2)):
            r, g, b, alpha = source[x, y]
            coverage = min(1.0, max(0.0, (r - g - 24) / 70))
            coverage *= coverage * (3 - 2 * coverage)
            height = (y - top + 0.5) / (bottom - top + 1)
            # The two lobes catch the same light at different angles. Keep the
            # contact crease and lower bevel dark enough to read at HUD scale.
            luster = exp(-((x - 30 + 0.8 * height) / 3.1)**2) + exp(-((x - 47 + 1.3 * height) / 4.2)**2)
            light = 120 + 0.86 * (r - 125) + 64 * luster + 22 * exp(-((height - 0.16) / 0.13)**2)
            light -= 43 * exp(-((height - 0.92) / 0.14)**2) + 35 * exp(-((x - 35) / 1.8)**2)
            silver = (light - 3, light + 1, light + 7)
            base = out[x, y]
            out[x, y] = tuple(round(c + coverage * (min(255, v) - c)) for c, v in zip(base[:3], silver)) + (alpha,)


def darken_pigment(piece, low_arm=False, gain=1.0, buckle_span=None):
    pixels = piece.load()
    pigment = Image.new("L", piece.size)
    mask = pigment.load()
    saturated = Image.new("L", piece.size)
    solid = saturated.load()
    for y in range(piece.height):
        for x in range(piece.width):
            r, g, b, a = pixels[x, y]
            # Chest and waist shadows are rusty brown. Only the dyed leather
            # has a wine-coloured highlight, including on its shaded edge.
            dye = b >= g if low_arm else b-g >= max(4, 0.085 * (r-g))
            if a and r - max(g, b) > (37 if low_arm else 24) and dye:
                mask[x, y] = 255
                if r-g > 0.52*r and b-g >= max(5, 0.09*(r-g)):
                    solid[x, y] = 255

    if not low_arm:
        # Retain thin leather connected to a strap, discard isolated red
        # speckles in the cloth and in the shadow beneath the chest belt.
        core = pigment.filter(ImageFilter.MinFilter(7))
        while True:
            grown = ImageChops.darker(core.filter(ImageFilter.MaxFilter(5)), pigment)
            if ImageChops.difference(core, grown).getbbox() is None:
                break
            core = grown
        # The chest overlay also has tiny disconnected tips of the underlying
        # harness. Their saturated pigment remains identifiable at a single pixel.
        pigment = ImageChops.lighter(core, saturated)
    # Keep the leather solid within its outline. At mixed edge pixels, fade
    # the recolour by red chroma so the painted shadow and hardware stay crisp.
    nearby = pigment.filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.GaussianBlur(1)).load()
    interior = pigment.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.65)).load()
    opacity = Image.new("L", piece.size)
    weights = opacity.load()
    for y in range(piece.height):
        for x in range(piece.width):
            r, g, b, a = pixels[x, y]
            if not a or not nearby[x, y]:
                continue
            chroma = (r - max(g, b)) / max(1, r)
            weight = min(1.0, max(0.0, (chroma - 0.17) / 0.27))
            edge = weight * weight * (3 - 2 * weight)
            if not low_arm:
                hue = min(1.0, max(0.0, (b-g+2) / max(5.0, 0.12*(r-g))))
                edge *= hue * hue * (3 - 2 * hue)
            mix = max(interior[x, y], edge * nearby[x, y]) / 255
            if low_arm:
                pixels[x, y] = charcoal_pixel(r, g, b, a, mix, gain)
            else:
                weights[x, y] = round(255 * mix)
    if low_arm:
        return
    weights = opacity.filter(ImageFilter.GaussianBlur(0.65)).load()
    buckle = None
    if buckle_span:
        # The reflected red beside the silver frame can be warmer than the
        # leather seed. Bridge its gaps only inside the painted strap contour.
        filled = Image.new("L", piece.size)
        draw = ImageDraw.Draw(filled)
        for y in range(piece.height):
            row = pigment.crop((buckle_span[0], y, buckle_span[1], y+1)).getbbox()
            if row:
                draw.line((buckle_span[0]+row[0], y, buckle_span[0]+row[2]-1, y), fill=255)
        buckle = filled.filter(ImageFilter.GaussianBlur(0.8)).load()
    for y in range(piece.height):
        for x in range(piece.width):
            strength = max(weights[x, y], solid[x, y])
            if buckle and buckle[x, y]:
                r, g, b, _ = pixels[x, y]
                chroma = (r-max(g,b)) / max(1,r)
                dye = min(1.0, max(0.0, (chroma-0.08)/0.25))
                strength = max(strength, buckle[x, y] * dye * dye * (3-2*dye))
            if strength:
                r, g, b, a = pixels[x, y]
                mix = strength / 255 * min(1, max(0, (r-max(g,b))/24))
                pixels[x, y] = charcoal_pixel(r, g, b, a, mix, gain)


def charcoal_pixel(r, g, b, a, mix, gain):
    light = gain * (8 + 0.19 * r + 0.30 * max(0, r - 135) + 0.5 * max(0, r - 200))
    charcoal = (0.92 * light, 0.94 * light, light)
    return tuple(round(v + (c - v) * mix) for v, c in zip((r, g, b), charcoal)) + (a,)


def bake_legs(before, reference, matte):
    # Align the lower plate to the base mipmap grid. Outside the edited ribbons
    # preserve the existing portrait and its cutout, including the fine hair.
    top = 1184
    bounds = (0,top,before.width,before.height)
    clean = before.crop(bounds)
    painted = reference.crop(bounds)
    cutout = Image.open(ART / "hero_base.png").convert("RGBA").crop(bounds)
    r,g,b = ImageChops.difference(clean,painted).split()
    delta = ImageChops.lighter(r,ImageChops.lighter(g,b))
    # Edge retraction matters at the thighs and knees: the pinched silhouette
    # exposes the panel background where the unbound limb previously extended.
    edge = matte.crop(bounds).filter(ImageFilter.MinFilter(31))
    art = painted.load()
    result = cutout.load()
    opaque = edge.load()
    change = delta.load()
    for y in range(cutout.height):
        for x in range(cutout.width):
            if change[x,y] <= 2:
                continue
            color = art[x,y]
            if opaque[x,y] == 255:
                result[x,y] = color + (255,)
                continue
            alpha = min(255,max(0,(250-min(color))*255//135))
            if alpha == 0:
                result[x,y] = (0,0,0,0)
            else:
                result[x,y] = tuple(max(0,255-(255-c)*255//alpha) for c in color) + (alpha,)
    cutout.save(ART / "portrait_legs.png",optimize=True)
    bake_leg_finishes(cutout, top)


def bake_leg_finishes(red, top):
    black = black_leather(red, (0, top), "Legs")
    black.save(ART / "portrait_legs_black.png", optimize=True)
    # Start on the base mipmap grid, with padding above the toe band boundary.
    plate_top = 2304
    plate = black.crop((0, plate_top - top, red.width, red.height))
    x0, y0, x1, y1 = TOE_STRAP
    bounds = (x0, y0 - top, x1, y1 - top)
    metal = black.crop(bounds)
    silver_toe_finish(metal, red.crop(bounds))
    plate.paste(metal, (x0, y0 - plate_top))
    plate.save(ART / "portrait_toe_cuffs.png", optimize=True)


def bake_chest(clean, arms_high, arms_full, chest, matte):
    w, h = matte.size
    # Both references use the same portrait registration. Only this band
    # contains the new belt and the corresponding change in silhouette.
    top = 665
    band = (0, top, w, 835)
    entries = {}
    for name, before, after in zip(("Chest", "ChestFull"), (arms_high, arms_full), chest):
        before = before.crop(band)
        after = after.crop(band)
        if name == "Chest":
            # Leave the underlying arm belt to its own layer where the two
            # reference outfits differ at the lower edge of the chest patch.
            arm_delta = ImageChops.difference(clean.crop(band), before)
            arm_mask = arm_delta.convert("L").point(lambda v: 255 if v > 8 else 0)
            after = Image.composite(before, after, arm_mask)
        band_matte = matte.crop(band)
        art, (x, y) = patch(before, after, band_matte, extend_mask=False)
        # Keep white from the source backdrop out of the transparent hair edges.
        bounds = (x, y, x + art.width, y + art.height)
        edge = band_matte.filter(ImageFilter.MinFilter(15)).crop(bounds)
        r, g, b, alpha = art.split()
        darkest = ImageChops.darker(r, ImageChops.darker(g, b))
        coverage = darkest.point(lambda v: min(255, max(0, (250-v)*255//135)))
        art.putalpha(ImageChops.darker(alpha, ImageChops.lighter(edge, coverage)))
        entries[name] = (art, (x, top+y))
    write_sheet("portrait_chest", entries, [("chest", ["Chest", "ChestFull"])], w, h)


def trim_harness_face(harness, offset, mouth, mouth_offset):
    # The original harness diff also contains the neutral iris and bangs.
    # Retain the normal gag silhouette and the harness straps and metal ring.
    dx, dy = offset
    mask = Image.new("L", harness.size)
    mask.paste(mouth.getchannel("A"), (mouth_offset[0]-dx, mouth_offset[1]-dy))
    draw = ImageDraw.Draw(mask)
    def polygon(points, fill=255):
        draw.polygon([(x-dx, y-dy) for x, y in points], fill=fill)
    polygon([(208,0),(453,0),(453,175),(394,185),(385,227),(375,265),
             (369,283),(370,294),(376,302),(372,313),(360,315),(354,308),
             (338,312),(333,308),(320,307),(323,293),(329,286),(333,277),
             (345,269),(352,256),(361,222),(367,180),(208,169)])
    polygon([(342,283),(349,282),(363,285),(366,291),(364,300),
             (358,304),(348,302),(342,296)], 0)
    polygon([(326,292),(340,305),(314,324),(288,350),(278,364),
             (260,354),(275,335),(299,312)])
    polygon([(358,306),(374,297),(391,322),(405,348),(416,373),
             (409,383),(399,382),(391,364),(376,338)])
    alpha = ImageChops.multiply(harness.getchannel("A"), mask.filter(ImageFilter.GaussianBlur(0.8)))
    harness.putalpha(alpha)


def bake_expressions(clean, paths, matte):
    w, h = matte.size
    head = (208, 176, 490, 432)
    # Coordinates within the head crop. Keep lips on a separate layer so
    # either facial feature can give way to its own equipment.
    lips = (84, 182, 166, 242)
    neutral = clean.crop(head)
    face_matte = matte.crop(head)
    entries = {}
    animations = {"eyes": [], "mouth": []}
    for index, path in enumerate(paths, start=1):
        with Image.open(path) as image:
            if image.size != (1472, 2432):
                raise ValueError(f"Expected registered 1472 × 2432 artwork: {path}")
            face = image.convert("RGB").crop(tuple(value + ORIGIN[i % 2] for i, value in enumerate(head)))
        mouth = face.crop(lips)
        face.paste(neutral.crop(lips), lips)
        for name, region, before, after, mask in [
            ("eyes", (0, 0), neutral, face, face_matte),
            ("mouth", lips[:2], neutral.crop(lips), mouth, face_matte.crop(lips)),
        ]:
            art, (dx, dy) = patch(before, after, mask)
            key = f"{name}{index}"
            entries[key] = (art, (head[0] + region[0] + dx, head[1] + region[1] + dy))
            animations[name].append(key)
    write_sheet("portrait_expressions", entries, animations.items(), w, h)


def bake(paths, legs=None, face=None, chest=None, expressions=None):
    matte = Image.open(ART / "hero_base.png").getchannel("A")
    w, h = matte.size
    images = []
    for path in paths + ([legs] if legs else []) + (face or []) + (chest or []):
        with Image.open(path) as image:
            if image.size != (1472, 2432):
                raise ValueError(f"Expected registered 1472 × 2432 artwork: {path}")
            x, y = ORIGIN
            images.append(image.convert("RGB").crop((x,y,x+w,y+h)))
    if legs:
        bake_legs(images[5],images[6],matte)
    # Each arm frame replaces the preceding arm state. Both belt frames are
    # isolated from their matching reference arm state before being composited.
    pairs = {"ArmsLow":(0,1), "ArmsHigh":(0,2), "ArmsFull":(0,3),
             "Belt":(2,5), "BeltFull":(3,4)}
    entries = {key:patch(images[a],images[b],matte) for key,(a,b) in pairs.items()}
    animations = [('arms', ['ArmsLow','ArmsHigh','ArmsFull']), ('belt', ['Belt','BeltFull'])]
    write_sheet("portrait_layers", entries, animations, w, h)
    if face:
        head = (0, 0, w, 440)
        clean = images[0].crop(head)
        start = len(paths) + int(legs is not None)
        gag, both, harness, dressed = images[start:start+4]
        eyes = (0, 0, w, 375)
        neck = (0, 398, w, 490)
        # Only copy changed neck pixels: extending the mask here would copy
        # parts of the mouth artwork into the independently worn collar.
        collar, (cx, cy) = patch(harness.crop(neck), dressed.crop(neck), matte.crop(neck), extend_mask=False)
        faces = {
            "Gag": patch(clean, gag.crop(head), matte),
            "Harness": patch(clean, harness.crop(head), matte),
            "Blindfold": patch(gag.crop(eyes), both.crop(eyes), matte),
            "HarnessBlindfold": patch(harness.crop(eyes), dressed.crop(eyes), matte),
            "Collar": (collar, (cx, cy + neck[1])),
        }
        trim_harness_face(*faces["Harness"], *faces["Gag"])
        write_sheet("portrait_face", faces, [('gag', ['Gag', 'Harness']),
                    ('blindfold', ['Blindfold', 'HarnessBlindfold']), ('collar', ['Collar'])], w, h)
    if chest:
        bake_chest(images[0], images[2], images[3], images[-2:], matte)
    if expressions:
        bake_expressions(images[0], expressions, matte)


def separate_waist_shadows(entries):
    # A flat patch includes the fabric around the straps. Unmix that fabric
    # over the matching clean portrait so details below can show through.
    base = Image.open(ART / "hero_base.png").convert("RGBA")
    full = base.copy()
    full.alpha_composite(*entries["ArmsFull"])
    for key, background in [("ArmsFull", base), ("Belt", base), ("BeltFull", full)]:
        red, origin = entries[key]
        black, _ = entries[key + "Black"]
        dx, dy = origin
        left, top = max(dx, 240), max(dy, 992)
        right, bottom = min(dx + red.width, 440), min(dy + red.height, 1114)
        backing = background.crop((left, top, right, bottom))
        bounds = (left-dx, top-dy, right-dx, bottom-dy)
        pieces = [red.crop(bounds), black.crop(bounds)]
        # The two finishes isolate leather. Close the small holes at rivets.
        dye = ImageChops.subtract(*(piece.getchannel("R") for piece in pieces))
        solid = dye.point(lambda v: 255 if v >= 35 else 0)
        solid = solid.filter(ImageFilter.MaxFilter(11)).filter(ImageFilter.MinFilter(11))
        if key == "Belt":
            # The undyed silver rim encloses an opening through to the fabric.
            ring = Image.new("L", solid.size)
            draw = ImageDraw.Draw(ring)
            draw.ellipse((313-left, 1034-top, 356-left, 1076-top), fill=255)
            draw.ellipse((319-left, 1040-top, 349-left, 1070-top), fill=0)
            solid = ImageChops.lighter(solid, ring)
        coverage = ImageChops.lighter(solid, solid.filter(ImageFilter.GaussianBlur(0.85))).load()
        clean = backing.load()
        pixels = [piece.load() for piece in pieces]
        for y in range(backing.height):
            for x in range(backing.width):
                alpha = coverage[x, y]
                if alpha == 255 or not pixels[0][x, y][3]:
                    continue
                # Solve C = a*F + (1-a)*B for both finishes with the same
                # alpha. Keep enough opacity to represent every RGB channel.
                bg = clean[x, y][:3]
                for layer in pixels:
                    for b, c in zip(bg, layer[x, y]):
                        room = 255-b if c > b else b
                        if c != b:
                            # Leave headroom for the navy finish and mipmap filtering.
                            alpha = max(alpha, min(255, (305*abs(c-b) + room-1)//room))
                # Taper into the original opaque fabric before unmixing to
                # avoid a seam under bilinear sampling when the portrait turns.
                edge = min(x, y, backing.width-1-x, backing.height-1-y)
                if edge < 6:
                    alpha = max(alpha, round(255 * (1 - edge/6)**2))
                for layer in pixels:
                    rgb = layer[x, y][:3]
                    if alpha:
                        rgb = tuple(b + round(255*(c-b)/alpha) for b, c in zip(bg, rgb))
                    layer[x, y] = rgb + (alpha,)
        for name, piece in zip((key, key + "Black"), pieces):
            art = entries[name][0].copy()
            art.paste(piece, bounds[:2])
            entries[name] = art, origin


def write_sheet(stem, entries, animations, w, h):
    entries = dict(entries)
    animations = list(animations)
    for name, keys in animations.copy():
        if not all(key in LEATHER_BANDS for key in keys):
            continue
        for key in keys:
            art, origin = entries[key]
            entries[key + "Black"] = (black_leather(art, origin, key), origin)
        animations.append((name + "_black", [key + "Black" for key in keys]))
    if stem == "portrait_layers":
        separate_waist_shadows(entries)
    sheet = Image.new("RGBA",(ATLAS_WIDTH, sum(art.height+2*PADDING for art, _ in entries.values())))
    resources = ['[gd_resource type="SpriteFrames" format=3]', '',
                 f'[ext_resource type="Texture2D" path="res://factory/art/{stem}.png" id="1"]']
    rows = []
    used_height = 0
    for key in sorted(entries, key=lambda k:entries[k][0].height, reverse=True):
        art, (dx,dy) = entries[key]
        tile_width = art.width + 2*PADDING
        row = next((row for row in rows if row[0] + tile_width <= ATLAS_WIDTH), None)
        if row is None:
            row = [0, used_height]
            rows.append(row)
            used_height += art.height + 2*PADDING
        ax, ay = row[0]+PADDING, row[1]+PADDING
        row[0] += tile_width
        sheet.paste(art,(ax,ay))
        resources += ['', f'[sub_resource type="AtlasTexture" id="{key}"]',
                      'atlas = ExtResource("1")',
                      f'region = Rect2({ax}, {ay}, {art.width}, {art.height})',
                      f'margin = Rect2({dx}, {dy}, {w-art.width}, {h-art.height})',
                      'filter_clip = true']
    sheet.crop((0,0,max(row[0] for row in rows),used_height)).save(ART/f"{stem}.png", optimize=True)
    anims = []
    for name, ids in animations:
        frames = ', '.join('{"duration": 1.0, "texture": SubResource("'+key+'")}' for key in ids)
        anims.append('{"name": &"'+name+'", "loop": false, "speed": 1.0, "frames": ['+frames+']}')
    resources += ['', '[resource]', 'animations = [' + ',\n'.join(anims) + ']', '']
    (ART / f"{stem}.tres").write_text('\n'.join(resources),encoding='utf-8',newline='\n')


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("reference", type=Path, nargs=6)
    parser.add_argument("--legs", type=Path, help="Reference 5 with all eight leg and foot slots equipped")
    parser.add_argument("--face", type=Path, nargs=4, metavar=("GAG", "GAG_AND_BLINDFOLD", "HARNESS", "HARNESS_BLINDFOLD_COLLAR"))
    parser.add_argument("--chest", type=Path, nargs=2, metavar=("CHEST", "CHEST_FULL_ARMS"))
    parser.add_argument("--expressions", type=Path, nargs=5, metavar=("ONE", "TWO", "THREE", "FOUR", "CLIMAX"))
    args = parser.parse_args()
    bake(args.reference, args.legs, args.face, args.chest, args.expressions)
