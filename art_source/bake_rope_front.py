"""Register the two front knots, straight arms, chest wraps and separate waist rope."""
import argparse

import numpy as np
from PIL import Image, ImageFilter

from bake_ankle_cuffs import matte
from bake_portrait_layers import ART
from bake_rope_legs import WIDTH, registered
from rope_dye import dyed_variants

TOP, BOTTOM = 400, 944


def front_plate(source):
    base = Image.open(ART / "hero_base.png").convert("RGBA").crop((0, TOP, WIDTH, BOTTOM))

    y, x = np.mgrid[TOP:BOTTOM, :WIDTH]
    fitted = np.array(matte(source))

    # The hair behind the arms has translucent lilac flyaways. The dark
    # shoulder matte cuts holes through them, so unmix their paper separately.
    rgb = np.asarray(source, dtype=float)
    hair = ((y >= 615) & ((x < 180) | (x > 510))) | ((y < 500) & (x < 215))
    hair &= rgb[:, :, 2] > rgb[:, :, 1] + 6
    strand = rgb[hair]
    coverage = np.clip((249 - strand.min(axis=1)) / 46, 1/255, 1)
    fitted[hair, :3] = (252 - (252 - strand) / coverage[:, None]).round().clip(0, 255)
    fitted[hair, 3] = (255*coverage).round()

    # Retain enclosed pale highlights, including those in the fringe.
    core = (x > 180) & (x < 512)
    fitted[core, :3] = rgb[core]
    fitted[core, 3] = 255

    # Both the smaller shoulders and the new gaps between arm and hair must
    # replace the old silhouette. Keep the chin, expression and waist untouched.
    join = np.clip(np.minimum((y - 421) / 24, (930 - y) / 42), 0, 1)
    join[(x >= 267) & (x < 368) & (y < 441)] = 0
    # Return to the original hair outside the new arm and torso outlines.
    left = np.interp(y, [668, 720, 777, 806, 841], [84, 112, 125, 137, 154])
    right = np.interp(y, [671, 770, 800, 844], [588, 570, 554, 537])
    join *= np.clip(np.minimum(x - left, right - x) / 16, 0, 1)
    mask = smooth(join)
    premult = Image.composite(Image.fromarray(fitted).convert("RGBa"), base.convert("RGBa"), mask)
    result = premult.convert("RGBA")
    result.paste(base, mask=mask.point(lambda v: 255 if v == 0 else 0))
    return result


def smooth(values):
    t = np.clip(values, 0, 1)
    return Image.fromarray((255 * t*t * (3 - 2*t)).round().astype("uint8"))


def arm_sides(pose, replacement, box=False):
    # The two Japanese plates differ only below the lower edge of the chest.
    # Use that edge as the top of each transfer, leaving the wraps in front.
    y, x = np.mgrid[TOP:BOTTOM, :WIDTH]
    edge = np.interp(x, [150, 171, 180, 190, 200, 470, 490, 501, 511, 519, 532],
                     [783, 810, 816, 821, 825, 823, 822, 819, 815, 808, 796])
    if box:
        edge -= np.where(x > 483, 2, 0)
    # The two base poses have different waists. Follow the replacement
    # silhouette down to the common join instead of cutting across the waist.
    inner = np.interp(y, [814, 834, 843, 860, 881], [0, 0, 6, 23, 24]) if box else 15
    side = np.maximum(np.minimum(x - 146, 210 + inner - x), np.minimum(x - 480 + inner, 533 - x))
    alpha = np.minimum.reduce([(y - edge + 1.5) / 2, (920 - y) / 18, side / 10])
    return Image.composite(replacement, pose, smooth(alpha))


def remove_waist_knot(chest, box):
    # The waist knot is painted over the middle of the box wrap. Recover
    # that short run of horizontal strands from its waist-free companion.
    y, x = np.mgrid[TOP:BOTTOM, :WIDTH]
    # Fit the four horizontal turns to the gap. Rejoin the waist in the
    # cloth shadow beneath them, leaving the arm silhouettes in place.
    strip = box.crop((277, 822-TOP, 393, 856-TOP))
    strip = strip.resize((strip.width, 45), Image.Resampling.BICUBIC)
    result = chest.copy()
    result.paste(strip, (277, 799-TOP))
    rim = np.interp(x, [310, 325, 330, 359, 375, 390], [817, 804, 799, 799, 804, 816])
    middle = np.minimum((y - rim+2)/3, (np.minimum(x - 314, 380 - x))/11)
    result = Image.composite(result, chest, smooth(middle))
    blend = np.clip((np.minimum(x - 213, 473 - x))/42, 0, 1)
    row = y - TOP + 12 * blend * np.clip((899 - y)/54, 0, 1)
    row = np.minimum(row, box.height - 2)
    i = row.astype(int)
    pixels = np.asarray(box, dtype=float)
    strip = pixels[i, x] + (row - i)[:, :, None] * (pixels[i+1, x] - pixels[i, x])
    edge = np.interp(x, [205, 221, 254, 312, 382, 455, 475, 497], [826, 830, 837, 844, 844, 833, 825, 822])
    weight = (y - edge + 4) / 4
    return Image.composite(Image.fromarray(strip.round().astype("uint8")), result, smooth(weight))


def crotch_rope(path):
    # The top knot crosses the lower chest wrap. Keep just its vertical
    # strands there; the entire wrap still belongs to the selected front.
    source = registered(path, 784, 1184)
    y, x = np.mgrid[784:1184, :WIDTH]
    r, g, b = np.asarray(source, dtype=float).transpose(2, 0, 1)
    pigment = (r-g > .4*r) & (b >= g-8) & (r-b > .3*r)
    pigment &= (y >= 859) & (y < 1158) & (x > 149) & (x < 523)
    pigment &= (y >= 865) | (abs(x-338) < 27)
    pigment &= (y < 1068) | (abs(x-333) < 17)
    rope = Image.fromarray(pigment.astype("uint8") * 255)
    rope = rope.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(11))
    # Keep local pressure marks at the flanks but let the body mark show
    # between strands down the middle of the abdomen.
    flank = np.maximum(np.minimum(x - 126, 233 - x), np.minimum(x - 439, 548 - x))
    join = np.interp(x, [200, 214, 230, 450, 473], [858, 853, 864, 864, 858])
    side = np.minimum.reduce([flank / 24, (y - join) / 6, (999 - y) / 20])
    left = np.interp(y, [799, 803, 816, 841, 842, 858], [336, 333, 330, 332, 320, 319])
    right = np.interp(y, [799, 803, 816, 841, 858], [354, 357, 359, 356, 359])
    knot = np.minimum.reduce([(y-798) / 4, np.minimum(x-left+2, right-x+2) / 3, (868-y)/8])
    mask = np.maximum(np.asarray(rope), np.asarray(smooth(np.maximum(side, knot))))
    alpha = Image.fromarray(mask).filter(ImageFilter.GaussianBlur(1.25))
    alpha.paste(0, (0, 1159-784, WIDTH, 400))
    alpha.paste(smooth(np.asarray(alpha.crop((0, 0, WIDTH, 80))) / 255), (0, 0))
    source.putalpha(alpha)
    source.paste((0, 0, 0, 0), (0, 0, WIDTH, 400), alpha.point(lambda a: 255 if a == 0 else 0))
    atlas = Image.new("RGBA", (WIDTH*3, 400))
    for grade, plate in enumerate(dyed_variants(source, thin=True)):
        atlas.paste(plate, (grade*WIDTH, 0))
    return atlas


def front_atlas(box, japanese, straight, jp_chest, box_chest):
    poses = [registered(path, TOP, BOTTOM) for path in (box, japanese, straight, jp_chest, box_chest)]
    box, japanese, straight, jp_chest, box_chest = poses
    chest = remove_waist_knot(box_chest, box)
    atlas = Image.new("RGBA", (WIDTH*6, (BOTTOM-TOP)*4))
    band = (112, 454 - TOP, 556, 860 - TOP)
    for row, pair in enumerate(((box, japanese), (arm_sides(box, straight, True), straight),
                                (chest, arm_sides(jp_chest, japanese)), (arm_sides(chest, straight, True), jp_chest))):
        for style, pose in enumerate(pair):
            plate = front_plate(pose)
            for grade, dyed in enumerate(dyed_variants(plate.crop(band), thin=True)):
                result = plate.copy()
                result.paste(dyed, band)
                if row >= 2 and style == 0:
                    # This wine-tinted crease in the box reference is cloth.
                    crease = (380, 790-TOP, 395, 808-TOP)
                    result.paste(plate.crop(crease), crease)
                atlas.paste(result, ((style * 3 + grade) * WIDTH, row * plate.height))
    return atlas


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("box", "japanese", "straight", "jp_chest", "box_chest"):
        parser.add_argument(name)
    args = parser.parse_args()
    front_atlas(**vars(args)).save(ART / "portrait_rope_front.png", optimize=True)
    crotch_rope(args.box_chest).save(ART / "portrait_rope_crotch.png", optimize=True)
