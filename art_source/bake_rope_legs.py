"""Bake three registered rope grades and a red spread-leg knee reference."""
import argparse

import numpy as np
from PIL import Image, ImageChops, ImageFilter

from bake_ankle_cuffs import match_toe_baseline, matte, upper_band
from bake_portrait_layers import ART, ORIGIN

TOP = 1168
WIDTH = 662


def registered(path, top=TOP, bottom=2410):
    with Image.open(path) as image:
        if image.size != (1472, 2432):
            raise ValueError("Expected a registered 1472 x 2432 portrait")
        return image.convert("RGB").crop((ORIGIN[0], top, ORIGIN[0] + WIDTH, bottom))


def thigh_edges(layer, base, red):
    # Trace the original dark outline through the lilac hair. Keep the same
    # coverage for every dye, including light brown strands at the two edges.
    source, original, result = red.load(), base.load(), layer.load()
    for y in range(1200 - TOP, 1290 - TOP):
        for start, step in [(66, 1), (586, -1)]:
            edge = next(x for x in range(start, start + 60 * step, step)
                        if source[x, y][1] < 106 and source[x, y][2] < 136)
            ink = min([edge, edge + step], key=lambda x: source[x, y][1])
            dark = source[ink, y][1]
            paper = source[edge - 2 * step, y][1]
            for x in range(start, ink, step):
                # Keep only the pre-existing hair outside the new silhouette.
                backdrop = original[x, y + TOP]
                hair = y + TOP < 1216 and (x < 82 or backdrop[2] > backdrop[0] + 8)
                result[x, y] = backdrop if hair else (0, 0, 0, 0)
                if (edge - x) * step <= 1:
                    coverage = max(0, min(1, (paper - source[x, y][1]) / (paper - dark)))
                    if coverage > 0:
                        result[x, y] = result[ink, y][:3] + (round(255 * coverage),)


def plate(base, reference, red):
    # Keep the original silhouette between slots, including hair outside the first wrap.
    result = base.crop((0, TOP, WIDTH, base.height))
    # Treat the paper shadow between the calves like the shadow underneath the toes.
    fitted = matte(reference, toes_from=1800 - TOP)
    # Preserve isolated specular highlights inside the solid thighs.
    highlight = (398, 100, 505, 124)
    fitted.paste(reference.crop(highlight), highlight)
    for bounds in [(0, 0, 90, 1200-TOP), (560, 0, WIDTH, 1200-TOP)]:
        fitted.paste(result.crop(bounds), bounds)
    thigh_edges(fitted, base, red)
    # Ease each thigh shadow in after its slot cut. Stop above the actual wrap
    # and keep the first transition inside both registered leg outlines.
    for left, right, cut, span in [(90, 560, 1184, 12), (96, 554, 1334, 16)]:
        for i in range(1, span):
            y = cut + i - TOP
            box = left, y, right, y + 1
            weight = i / span
            if cut == 1184:
                weight = weight * weight * (3 - 2 * weight)
            fitted.paste(Image.blend(result.crop(box), fitted.crop(box), weight), box)
    for x, y, right, bottom in [(66, 1185, 587, 1319), (96, 1335, 554, 1466),
                                (140, 1466, 503, 1600), (161, 1668, 508, 1802),
                                (170, 1820, 483, 2155), (214, 2216, 437, 2316),
                                (281, 2334, 375, 2380)]:
        box = x, y - TOP, right, bottom - TOP
        result.paste(fitted.crop(box), box)
    return result


def transfer(art, mask, bounds, size, tilt):
    # Only the shoe insert needs the strands transferred from a different pose.
    piece = art.crop(bounds)
    piece.putalpha(mask.crop(bounds))
    piece = piece.resize(size, Image.Resampling.LANCZOS)
    return piece.transform((size[0], size[1] + tilt), Image.Transform.AFFINE,
                           (1, 0, 0, tilt / size[0], 1, -tilt), Image.Resampling.BICUBIC)


def strand_edges(source, cutout):
    # At the knot and the left turns the soft paper fringe exceeds the normal
    # two-pixel matte. Estimate its coverage from the adjacent dark thread.
    green = source.getchannel("G")
    ink = np.asarray(green.filter(ImageFilter.MinFilter(9)), dtype=float)
    paper = np.asarray(green.filter(ImageFilter.MaxFilter(11)))
    raw = np.asarray(source, dtype=float)
    pixels = np.array(cutout)
    for left, top, right, bottom in [(344, 1703, 382, 1715), (206, 1657, 220, 1725)]:
        area = np.s_[top-1560:bottom-1560, left:right]
        tone = np.clip(ink[area] + 9, 40, 65)
        coverage = np.clip((248 - raw[area][:, :, 1]) / (248 - tone), 0, 1)
        edge = (paper[area] > 235) & (coverage < 0.94) & (pixels[area][:, :, 3] > 0)
        alpha = coverage[edge, None]
        colour = 250 - (250 - raw[area][edge]) / np.maximum(alpha, 1 / 255)
        # Unmix the colour only, preserving the silhouette and the solid knot.
        pixels[area][:, :, :3][edge] = colour.clip(0, 255).round()
    return Image.fromarray(pixels)


def spread_knees(path, spread, references):
    # The registered crop includes the pinched silhouette and the gaps above
    # and below the knot. Its outer rows meet the original calf animation.
    # Carry eight unchanged rows past the cut for mip filtering during motion.
    source = registered(path, 1560, 1776)
    rope = matte(source, toes_from=0)
    neutral = spread.crop((0, 1560, WIDTH, 1776))
    seam = Image.new("L", (1, rope.height))
    for y in range(1560, 1776):
        t = max(0, min(1, (y - 1580) / 22, (1765 - y) / 12))
        seam.putpixel((0, y - 1560), round(255 * t * t * (3 - 2 * t)))
    blended = Image.composite(rope.convert("RGBa"), neutral.convert("RGBa"),
                              seam.resize(rope.size)).convert("RGBA")
    patch = 180, 1581 - 1560, 570, 1765 - 1560
    neutral.paste(strand_edges(source, blended).crop(patch), patch)

    # Recover both dye ramps from the matching opaque turns in the original
    # three references. Use their shared red shade coordinate, including creases.
    def shade(rgb):
        return rgb @ [0.72, 0.40, 0.20]

    base = np.asarray(references[1], dtype=float)
    r, g, b = base.transpose(2, 0, 1)
    sample = (r - g > 0.42 * r) & (r - b > 0.31 * r) & (b > g + 1)
    levels = shade(base[sample]).round()
    keys = np.unique(levels)
    pixels = np.array(neutral)
    rgb = pixels[:, :, :3].astype(float)
    r, g, b = rgb.transpose(2, 0, 1)
    core = (r - g > 0.38 * r) & (r - b > 0.29 * r) & (b > g + 3) & (pixels[:, :, 3] > 180)
    # The pale glint under the knot retains the wine hue even at low saturation.
    glint = np.clip((b - g - 1) / 4, 0, 1) * np.clip((r - g - 18) / 25, 0, 1)
    # The paper edge can contain isolated reddish subpixels. Only dye colour
    # connected to a solid rope strand, never the surrounding cloth.
    mask = Image.fromarray((core | (glint > 0.75)).astype("uint8") * 255)
    near = mask.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(7))
    strength = np.clip(((r - g) / np.maximum(r, 1) - 0.27) / 0.12, 0, 1)
    strength *= np.clip((b - g + 2) / 6, 0, 1)
    strength = np.maximum(strength, glint) * np.asarray(near) / 255
    weight = (strength * strength * (3 - 2 * strength))[:, :, None]

    def dyed(reference):
        samples = np.asarray(reference)[sample]
        ramp = np.array([np.median(samples[levels == k], axis=0) for k in keys])
        value = shade(rgb)
        tone = np.stack([np.interp(value, keys, channel) for channel in ramp.T], axis=-1)
        result = pixels.copy()
        result[:, :, :3] = (rgb + (tone - rgb) * weight).round()
        return Image.fromarray(result)

    return dyed(references[0]), neutral, dyed(references[2])


def spread_feet(path, spread):
    # The uncuffed pose shares the shin with the chained one above the ankles.
    # Use the same registration through the join and the same toe baseline.
    art = Image.new("RGBA", (WIDTH, 2432))
    art.paste(matte(registered(path, 1752, 2432), toes_from=0), (0, 1752))
    art.paste(spread.crop((0, 1752, WIDTH, 1776)), (0, 1752))
    match_toe_baseline(art).crop((0, 1752, WIDTH, 2410)).save(ART / "portrait_spread_feet.png", optimize=True)


def bake(paths, split):
    base = Image.open(ART / "hero_base.png").convert("RGBA")
    cuffs = Image.open(ART / "portrait_ankle_cuffs.png").convert("RGBA")
    heels = Image.open(ART / "portrait_high_heels.png").convert("RGBA")
    spread = Image.new("RGBA", base.size)
    spread.paste(cuffs.crop((0, 0, WIDTH, 954)), (0, 1456))
    references = [registered(path) for path in paths]
    lower = spread_knees(split, spread, references)
    spread_feet(split, spread)
    difference = ImageChops.difference(references[1], references[2]).getchannel("R")
    mask = difference.point(lambda x: min(255, x * 15)).filter(ImageFilter.MaxFilter(3))
    mask = ImageChops.multiply(mask, matte(references[1]).getchannel("A"))
    atlas = Image.new("RGBA", (WIDTH * 3, 1792))
    for grade, image in enumerate(references):
        standard = plate(base, image, references[1])
        offset = grade * WIDTH
        atlas.paste(standard, (offset, 0))
        knee = upper_band(base, spread, standard)
        atlas.paste(knee, (offset, 1280))
        shoe = heels.crop((0, 496 + 264, WIDTH, 496 + 392))
        shoe.alpha_composite(transfer(standard, mask, (231, 2236-TOP, 418, 2298-TOP),
                                      (202, 62), 14), (232, 24))
        atlas.paste(lower[grade], (offset, 1456))
        atlas.paste(shoe.crop((0, 8, WIDTH, 128)), (offset, 1672))
    atlas.save(ART / "portrait_rope_legs.png", optimize=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("references", nargs=3, metavar="REFERENCE")
    parser.add_argument("split", metavar="RED_SPREAD")
    args = parser.parse_args()
    bake(args.references, args.split)
