"""Register the mouth detail from the full-size bit reference."""
import argparse
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

from bake_portrait_layers import ART, ORIGIN, write_sheet


def bake(reference):
    # The reference has a different gaze, fringe and cheek shading. Trace the
    # straps behind the hair and stop below the lips, before the collar.
    bounds = (620, 340, 820, 430)
    with Image.open(reference) as image:
        if image.size != (1472, 2432):
            raise ValueError(f"Expected registered 1472 × 2432 artwork: {reference}")
        art = image.crop(bounds).convert("RGBA")
    mask = Image.new("L", art.size)
    ImageDraw.Draw(mask).polygon([
        (11, 10), (34, 24), (39, 19), (47, 18), (55, 25), (60, 24),
        (93, 30), (111, 36), (126, 34), (167, 41), (173, 38), (179, 39),
        (183, 45), (191, 45), (187, 57), (163, 73), (119, 64),
        (114, 84), (105, 84), (103, 66), (92, 65), (89, 71), (81, 70),
        (80, 60), (54, 59), (50, 56), (43, 55), (33, 43), (17, 34),
    ], fill=255)
    art.putalpha(mask.filter(ImageFilter.GaussianBlur(1)))
    origin = (bounds[0] - ORIGIN[0], bounds[1] - ORIGIN[1])
    with Image.open(ART / "hero_base.png") as base:
        write_sheet("portrait_bit", {"Bit": (art, origin)}, [("bit", ["Bit"])], *base.size)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("reference", type=Path)
    bake(parser.parse_args().reference)
