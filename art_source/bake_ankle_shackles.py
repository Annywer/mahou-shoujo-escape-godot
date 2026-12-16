"""Extract the three registered silver ankle variants. No other slots are sampled."""
import argparse

import numpy as np
from PIL import Image, ImageDraw

from bake_ankle_cuffs import matte
from bake_portrait_layers import ART, ORIGIN

TOP, END, WIDTH = 1888, 2208, 662
Y, X = np.mgrid[TOP:END, :WIDTH]


def clear_slit(image, source, bounds):
    # In a one-pixel gap, paper seen through anti-aliased inner contours
    # never reaches white. Reconstruct coverage against the adjacent dark ink.
    pixels = np.array(image)
    left, top, right, bottom = bounds
    region = np.s_[top-TOP:bottom-TOP, left:right]
    level = np.asarray(source)[region][:, :, :3].min(axis=2).astype(float)
    coverage = np.clip((228-level)/205, 0, 1)
    pixels[region][:, :, 3] = (coverage * 255).round()
    pixels[region][:, :, :3][level > 23] = [30, 24, 23]
    return Image.fromarray(pixels)


def registered(path, spread=False, link=False):
    with Image.open(path) as image:
        if image.size != (1472, 2432):
            raise ValueError("Expected a registered 1472 x 2432 portrait")
        source = image.crop((ORIGIN[0], TOP, ORIGIN[0] + WIDTH, END)).convert("RGB")
    cut = matte(source)
    # Silver reflections can be as white as paper. Preserve them inside the
    # cuffs and along each solid link without closing the holes in the chain.
    mask = Image.new("L", cut.size)
    pen = ImageDraw.Draw(mask)

    def solid(*points):
        pen.polygon([(x, y - TOP) for x, y in points], 255)

    if spread:
        solid((238, 2039), (243, 2034), (319, 2023), (331, 2027), (335, 2069),
              (324, 2076), (295, 2083), (253, 2084), (242, 2081))
        solid((474, 1993), (485, 1982), (552, 1964), (564, 1964),
              (570, 1979), (577, 2004), (564, 2019), (503, 2041), (489, 2037))
        # Three oblique links, and the front of each interlocking ring.
        solid((347, 2046), (382, 2041), (382, 2048), (347, 2052))
        solid((401, 2038), (428, 2031), (429, 2038), (403, 2047))
        solid((452, 2019), (476, 2012), (477, 2018), (454, 2026))
        solid((335, 2040), (340, 2037), (352, 2037), (358, 2040), (335, 2043))
        solid((339, 2053), (355, 2053), (352, 2057), (341, 2057))
        solid((374, 2037), (380, 2031), (385, 2029), (395, 2028), (403, 2030),
              (409, 2034), (403, 2036), (396, 2033), (385, 2033), (380, 2038))
        solid((421, 2028), (424, 2022), (428, 2018), (435, 2015), (444, 2015),
              (451, 2018), (443, 2020), (435, 2022), (426, 2029))
    else:
        pen.rectangle((262, 2078-TOP, 319, 2144-TOP), 255)
        pen.rectangle((338, 2078-TOP, 390, 2144-TOP), 255)
        pen.rectangle((319, (2082 if link else 2076)-TOP, 338, (2117 if link else 2144)-TOP), 255)
        if link:
            solid((390, 2088), (403, 2088), (395, 2130), (390, 2132))
            cut = clear_slit(cut, source, (324, 2120, 330, 2143))
    cut.paste(source, mask=mask)
    if spread:
        # The rim sits behind the raised ankle and catches white light.
        pixels = np.array(cut)
        for left, right in [
            ([(2032, 244), (2036, 239.2), (2040, 236.7), (2054, 237.5),
              (2078, 240.7), (2082, 242.1), (2084, 245.5)], 249),
            ([(1981, 484.5), (1988, 477), (1992, 474.1), (1995, 473.3),
              (1999, 474.5)], 488),
        ]:
            rows, xs = np.transpose(left)
            edge = np.interp(Y, rows, xs)
            area = (Y >= rows[0]) & (Y <= rows[-1]) & (X >= min(xs)-3) & (X < right)
            pixels[area, :3] = np.asarray(source)[area]
            pixels[area, 3] = (np.clip(X[area] + 1 - edge[area], 0, 1) * 255).round()
        for x, y in [(249, 2086), (493, 2044)]:
            fringe = (X >= x) & (X < x+4) & (Y >= y) & (Y < y+8)
            paper = fringe & (pixels[:, :, :3].min(axis=2) > 170)
            pixels[paper, 3] = 0
        cut = Image.fromarray(pixels)
    return cut


def transition(base, patch, amount):
    amount = np.clip(amount, 0, 1)
    weight = Image.fromarray(np.rint(amount * amount * (3 - 2 * amount) * 255).astype("uint8"))
    return Image.composite(patch.convert("RGBa"), base.convert("RGBa"), weight).convert("RGBA")


def bake(spread, closed, linked):
    feet = Image.open(ART / "portrait_spread_feet.png")
    feet = feet.crop((0, TOP-1752, WIDTH, END-1752))
    original = Image.open(ART / "hero_base.png").crop((0, TOP, WIDTH, END))
    base = clear_slit(matte(original), original, (326, 1918, 332, 1948))
    metal = registered(spread, spread=True)
    open_ankles = transition(feet, metal, np.minimum(Y-1938, 2120-Y)/16)
    # The existing spread shoe drawing includes both leather cuffs and a fine
    # chain. Start each shoe just under its own silver cuff, keeping the straps.
    shoe = Image.open(ART / "portrait_high_heels.png").crop((0, TOP-1936, WIDTH, END-1936))
    # Align the shoe's inner contour with the raised ankle. Keep the toe and
    # heel positions fixed beyond this short join.
    rect = (451, 2015-TOP, 570, 2100-TOP)
    warp = [((0, 0, 119, 30), (-9, 0, -9, 30, 119, 30, 119, 0)),
            ((0, 30, 119, 85), (-9, 30, 0, 85, 119, 85, 119, 30))]
    shoe.paste(shoe.crop(rect).transform((119, 85), Image.Transform.MESH, warp,
                                        Image.Resampling.BICUBIC), rect)
    seam = np.where(X < np.where(Y < 2075, 476, 450), (Y-2111)/np.clip((X-253)*1.8, 1, 30), (Y-2046 + 0.31 * (X-490))/5)
    heels = transition(open_ankles, shoe, seam)
    plates = [open_ankles, heels]
    for path, link in [(closed, False), (linked, True)]:
        closed_art = registered(path, link=link)
        clean = transition(base, closed_art, np.minimum(Y-2050, 2165-Y)/15)
        plates.append(clean)
    atlas = Image.new("RGBA", (WIDTH, len(plates) * (END-TOP)))
    for i, plate in enumerate(plates):
        atlas.paste(plate, (0, i * (END-TOP)))
    atlas.save(ART / "portrait_ankle_shackles.png")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("spread", "closed", "linked"):
        parser.add_argument(name)
    bake(**vars(parser.parse_args()))
