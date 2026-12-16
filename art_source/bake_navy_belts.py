"""Bake the navy leather from the registered red and black portrait layers."""
import re

import numpy as np
from PIL import Image, ImageDraw

from bake_portrait_layers import ART, darken_pigment, write_sheet


def navy(red, black):
    pixels = np.array(black)
    dye = np.maximum(0, np.asarray(red)[:, :, 0].astype(float) - pixels[:, :, 0])
    # The existing colour pair isolates the dye from buckles and cloth shadows.
    rgb = pixels[:, :, :3] + dye[:, :, None] * [-0.09, 0.23, 0.67]
    pixels[:, :, :3] = rgb.round().clip(0, 255)
    return Image.fromarray(pixels)


def read_frames(stem):
    text = (ART / (stem + ".tres")).read_text(encoding="utf-8")
    atlas = Image.open(ART / (stem + ".png")).convert("RGBA")
    frames = {}
    for key, region, margin in re.findall(
        r'\[sub_resource type="AtlasTexture" id="(\w+)"\]\s+atlas = [^\n]+\s+'
        r'region = Rect2\(([^)]+)\)\s+margin = Rect2\(([^)]+)\)', text
    ):
        x, y, w, h = map(int, region.split(","))
        dx, dy, _, _ = map(int, margin.split(","))
        frames[key] = atlas.crop((x, y, x+w, y+h)), (dx, dy)
    return frames


def dye_bands(atlas, red_y, black_y, height):
    def band(top):
        return atlas.crop((0, top, atlas.width, top + height))
    blue = navy(band(red_y), band(black_y))
    for top in (red_y, black_y):
        atlas.paste(blue, (0, top))


def bake():
    entries = {}
    animations = []
    for stem, groups in [
        ("portrait_layers", {"arms": ["ArmsLow", "ArmsHigh", "ArmsFull"], "belt": ["Belt", "BeltFull"]}),
        ("portrait_chest", {"chest": ["Chest", "ChestFull"]}),
        ("portrait_face", {"collar": ["Collar"]}),
    ]:
        frames = read_frames(stem)
        for animation, keys in groups.items():
            animations.append((animation, [key + "Navy" for key in keys]))
            for key in keys:
                red, origin = frames[key]
                black, black_origin = frames[key + "Black"]
                assert origin == black_origin and red.size == black.size
                entries[key + "Navy"] = navy(red, black), origin
    size = Image.open(ART / "hero_base.png").size
    write_sheet("portrait_navy", entries, animations, *size)

    def load(stem):
        return Image.open(ART / (stem + ".png")).convert("RGBA")
    navy(load("portrait_legs"), load("portrait_legs_black")).save(ART / "portrait_legs_navy.png")
    heels = load("portrait_high_heels")
    dye_bands(heels, 1488, 992, 496)
    # The spread shoe plate includes both ankle cuffs above the shoe ribbons.
    spread = heels.crop((0, 0, heels.width, 182))
    dark = spread.copy()
    darken_pigment(dark)
    cuff_mask = Image.new("L", spread.size)
    outline = ImageDraw.Draw(cuff_mask)
    outline.rectangle((220, 92, 348, 181), fill=255)
    outline.polygon([(460, 0), (558, 0), (573, 68), (530, 94), (480, 99)], fill=255)
    heels.paste(navy(spread, dark), (0, 0), cuff_mask)
    heels.save(ART / "portrait_high_heels_navy.png")

    bake_ankles()


def bake_ankles():
    ankles = Image.open(ART / "portrait_ankle_cuffs.png").convert("RGBA")
    dye_bands(ankles, 992, 1232, 216)
    dye_bands(ankles, 1744, 1936, 160)
    # Only the raised right cuff starts at row 486. Keep the dye off the other calf.
    for left, top, right, bottom in [(0, 505, 432, 790), (432, 464, ankles.width, 790),
                                     (0, 1472, ankles.width, 1712), (0, 2128, ankles.width, 2384)]:
        red = ankles.crop((left, top, right, bottom))
        black = red.copy()
        darken_pigment(black)
        ankles.paste(navy(red, black), (left, top))
    ankles.save(ART / "portrait_ankle_cuffs_navy.png")


if __name__ == "__main__":
    bake()
