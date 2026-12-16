"""Bake rear ropes. Supply the plain and taped pair for Japanese, straight,
then prayer in that order. Atlas coordinates match the rear rope shader.
"""
import argparse

import numpy as np
from PIL import Image, ImageChops, ImageFilter

from bake_portrait_layers import ART
from rope_dye import dyed_variants

SIZE = 1076, 1612
BAND = 192, 432, 832, 1584
TAPE_TOP = {"japanese": 608, "straight": 1136, "prayer": 424}
TAPE_HEIGHT = 384


def registered(path):
    with Image.open(path) as source:
        if source.size != (2152, 3224):
            raise ValueError(f"Expected registered 2152 x 3224 rear portrait: {path}")
        return source.convert("RGB")


def silhouette(source, pose=None):
    # The leg matte's shadow cutoff would erase the pale lilac tips. Unmix
    # only along paper contours, keeping the white glints inside the portrait.
    red, green, blue = source.split()
    low = ImageChops.darker(ImageChops.darker(red, green), blue)
    tone = np.asarray(low, dtype=np.float32)
    ink = np.asarray(low.filter(ImageFilter.MinFilter(7)), dtype=np.float32)
    paper = np.asarray(low.filter(ImageFilter.MaxFilter(7))) >= 244
    alpha = np.clip((246 - tone) / (246 - np.minimum(ink, 225)), 0, 1)
    alpha[~paper] = 1
    alpha[ink > 234] = 0
    # Cast shadows along the bottom edge of the paper touch both legs.
    if pose:
        alpha[-20:] = np.minimum(alpha[-20:], np.clip((224 - tone[-20:]) / 100, 0, 1))
    if pose == "japanese":
        alpha[396:830, 750:1240] = 1
        alpha[1410:1520, 500:620] = 1
    elif pose == "straight":
        alpha[240:860, 862:1390] = 1
    elif pose == "prayer":
        alpha[80:460, 1040:1360] = 1
        alpha[540:926, 850:1210] = 1
        alpha[960:1420, 1020:1200] = 1
    rgb = 254 - (254 - np.asarray(source, dtype=np.float32)) / np.maximum(alpha[:, :, None], 1/255)
    return Image.fromarray(np.dstack((rgb, alpha*255)).clip(0, 255).round().astype("uint8"))


def grades(original, pose, taped=False):
    # Keep warm finger creases, nail polish and face shadows out of the dye.
    regions = {
        "japanese": [(946, 1510, 1082, 1696), (1314, 1498, 1428, 1662)],
        "straight": [(1150, 2480, 1280, 2600)],
        "prayer": [(1095, 864, 1210, 944), (1040, 1016, 1196, 1400)],
    }
    # Bound the lower tail separately. Dark garment outlines against paper
    # can pick up the same red cast as the shaded strand.
    limits = {
        "japanese": [(608, 916, 1472, 2040), (860, 2040, 1250, 2630)],
        "straight": [(670, 948, 1590, 2040), (844, 2040, 1350, 2476)],
        "prayer": [(474, 970, 1596, 2480), (966, 2480, 1200, 3120)],
    }
    crop = tuple(v * 2 for v in BAND)
    plate = original.crop(crop)
    brown, red, blue = dyed_variants(plate)
    for dyed in (brown, red, blue):
        image = plate.copy()
        for left, top, right, bottom in limits[pose]:
            rect = left - crop[0], top - crop[1], right - crop[0], bottom - crop[1]
            image.paste(dyed.crop(rect), rect)
        for box in regions[pose]:
            if taped and box[1] >= 1000:
                continue
            image.paste(original.crop(box), (box[0] - crop[0], box[1] - crop[1]))
        yield image.resize((640, 1152), Image.Resampling.LANCZOS)


def delta(base, changed):
    diff = np.abs(np.asarray(base, dtype=np.int16) - np.asarray(changed))
    mask = Image.fromarray((diff.max(axis=2) > 2).astype("uint8") * 255)
    # One-pixel bleed under the mask for bilinear filtering.
    mask = ImageChops.multiply(mask.filter(ImageFilter.MaxFilter(3)), changed.getchannel("A"))
    patch = Image.new("RGBA", base.size)
    patch.paste(changed, mask=mask.point(lambda x: 255 if x else 0))
    patch.putalpha(mask)
    return patch


def bake(pose, bare, taped):
    original = silhouette(registered(bare), pose)
    base = original.resize(SIZE, Image.Resampling.LANCZOS)
    base_grades = list(grades(original, pose))
    # The hand references share the exact same pose. Only the straight-arm
    # tape extends into the little gap below the fingers.
    top = TAPE_TOP[pose]
    replacement = registered(taped)
    area = {
        "japanese": (840, 1416, 1520, 1792),
        "straight": (850, 2390, 1340, 2940),
        "prayer": (860, 880, 1320, 1572),
    }[pose]
    original.paste(replacement.crop(area), area)
    if pose == "straight":
        slit = 1060, 2850, 1150, 2950
        original.paste(silhouette(replacement.crop(slit)), slit)

    atlas = Image.new("RGBA", (1920, 1152))
    atlas.paste(delta(base_grades[1], base_grades[0]), (0, 0))
    atlas.paste(delta(base_grades[1], base_grades[2]), (640, 0))
    # Tape also occludes some of the wrist turns. Store the redrawn edge
    # for each grade so that the original red never leaks onto blue or tan.
    for grade, variant in enumerate(grades(original, pose, taped=True)):
        overlay = delta(base_grades[grade], variant)
        y = top - BAND[1]
        bounds = overlay.getbbox()
        if not bounds or bounds[1] < y + 4 or bounds[3] > y + TAPE_HEIGHT - 4:
            raise ValueError(f"Tape outside the expected {pose} region: {bounds}")
        atlas.paste(overlay.crop((0, y, 640, y + TAPE_HEIGHT)), (1280, grade*TAPE_HEIGHT))
    stem = f"portrait_rope_back_{pose}"
    base.save(ART / (stem + ".png"), optimize=True)
    atlas.save(ART / (stem + "_atlas.png"), optimize=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("references", nargs=6, metavar="REFERENCE")
    paths = parser.parse_args().references
    for index, name in enumerate(TAPE_TOP):
        bake(name, *paths[index*2:index*2+2])
