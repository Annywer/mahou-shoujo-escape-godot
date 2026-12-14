"""Bake registered footwear plates. Inputs: spread, closed, closed with black strap."""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

from bake_ankle_cuffs import matte
from bake_portrait_layers import ART, ORIGIN

WIDTH = 662
TOP = 1936
BAND = 496


def plate(path, spread=False):
    with Image.open(path) as image:
        if image.size != (1472, 2432):
            raise ValueError("Expected 1472 x 2432 registered portrait")
        crop = image.convert("RGB").crop((ORIGIN[0], TOP, ORIGIN[0] + WIDTH, 2432))
    cutout = matte(crop, toes_from=2350 - TOP)
    if not spread:
        # The reference ends across the very tip of the left shoe. Continue
        # its two converging edges before fitting both shoes to the canvas.
        tail = np.array(cutout)[-1, :, :]
        ink = np.flatnonzero((tail[:, 3] > 120) & (np.arange(WIDTH) < 350))
        lo, hi = ink[0] - 1, ink[-1] + 2
        tip = Image.new("RGBA", (WIDTH, cutout.height + 19))
        tip.paste(cutout)
        for i in range(1, 19):
            fraction = i / 19
            left = round(lo + (hi-lo)*0.37 * fraction)
            right = round(hi - (hi-lo)*0.63 * fraction)
            strip = tail[lo:hi].copy()
            strip[:, :3] = (strip[:, :3] * (1 - 0.35 * fraction)).astype("uint8")
            row = Image.fromarray(strip[None, :, :]).resize((max(1, right-left), 1), Image.Resampling.LANCZOS)
            tip.paste(row, (left, cutout.height + i - 1))
        cutout = tip
    # The closed toes reach the reference canvas edge. Fit them inside the HUD baseline.
    pivot = 2176 - TOP
    end = 2410 if spread else TOP + cutout.height
    foot = cutout.crop((0, pivot, WIDTH, end - TOP))
    foot = foot.resize((WIDTH, 2404 - 2176), Image.Resampling.LANCZOS)
    cutout.paste((0, 0, 0, 0), (0, pivot, WIDTH, cutout.height))
    cutout.paste(foot, (0, pivot))
    return cutout.crop((0, 0, WIDTH, BAND))


def red_strap(black):
    # Fourfold tracing coordinates are registered to this crop of the finished plate.
    # Use a filled silhouette: differencing against the unbelted shoe leaves dark
    # streaks wherever the black strap crosses cloth of the same brightness.
    x, y, width, height = 235, 278, 230, 60
    region = (x, y, x + width, y + height)
    trace = Image.new("L", (width * 4, height * 4))
    ink = ImageDraw.Draw(trace)
    ink.polygon([(68,129),(70,120),(79,114),(148,116),(214,116),(305,112),
                 (338,109),(346,104),(427,92),(496,81),(509,85),(585,70),
                 (648,62),(688,59),(699,55),(707,61),(710,70),(736,72),
                 (754,78),(769,89),(777,100),(780,113),(777,128),(767,139),
                 (753,146),(728,150),(615,158),(521,176),(507,186),(492,195),
                 (449,198),(405,200),(388,199),(372,204),(355,200),(342,197),
                 (174,201),(110,205),(87,203),(78,196),(74,184)], fill=255)
    hardware = Image.new("L", trace.size)
    steel = ImageDraw.Draw(hardware)
    steel.polygon([(338,112),(346,105),(495,81),(504,84),(508,96),(520,177),
                   (509,187),(487,194),(405,200),(374,202),(353,197),(343,191)], fill=255)
    steel.polygon([(375,123),(418,120),(466,108),(476,103),(490,171),
                   (470,180),(435,185),(394,186),(385,183)], fill=0)
    steel.polygon([(362,158),(388,149),(403,151),(410,157),(403,165),
                   (376,170),(364,168)], fill=255)
    pixels = np.array(black.crop(region)).astype(float)
    shade = pixels[:, :, :3] @ [0.24, 0.62, 0.14]

    def coverage(mask):
        return np.asarray(mask.resize((width, height), Image.Resampling.LANCZOS)) / 255.0

    # Keep the silver glints. Deep reflected shades by the inner bevel take
    # a little of the leather colour, including the narrow folded keeper below the pin.
    silver = coverage(hardware) * np.clip((shade - 24) / 48, 0, 1)
    dye = coverage(trace) * (1 - silver)
    dyed = np.stack((72 + 1.14*shade, 11 + 0.61*shade, 24 + 0.64*shade), axis=-1)
    pixels[:, :, :3] += dye[:, :, None] * (dyed.clip(0, 255) - pixels[:, :, :3])
    result = black.copy()
    result.paste(Image.fromarray(pixels.round().astype("uint8")), (x, y))
    return result


def bake(spread, closed, belted):
    bare = plate(closed)
    black = plate(belted)
    atlas = Image.new("RGBA", (WIDTH, BAND * 4))
    for i, image in enumerate([plate(spread, True), bare, black, red_strap(black)]):
        atlas.paste(image, (0, BAND * i))
    atlas.save(ART / "portrait_high_heels.png")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("spread", "closed", "belted"):
        parser.add_argument(name, type=Path)
    args = parser.parse_args()
    bake(args.spread, args.closed, args.belted)
