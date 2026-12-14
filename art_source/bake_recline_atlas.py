"""Port the reclining Cubism atlas to the gameplay HUD with a transparent ground."""
import argparse
from pathlib import Path

import cv2
import numpy as np
from PIL import Image


def cutout(tile):
    rgb = np.asarray(tile.convert("RGB")).astype(np.float32)
    dark = rgb.min(axis=2)
    _, labels, stats, _ = cv2.connectedComponentsWithStats((dark >= 245).astype(np.uint8), connectivity=8)
    # Keep isolated specular highlights opaque. Large enclosed paper shapes
    # between overlapping strands need the same treatment as the exterior.
    paper_ids = stats[:, cv2.CC_STAT_AREA] >= 100
    paper_ids[0] = False
    paper = paper_ids[labels]
    fringe = cv2.dilate(paper.astype(np.uint8), np.ones((13, 13), np.uint8)) != 0
    ink = cv2.erode(dark, np.ones((5, 5), np.uint8))
    coverage = np.clip((253.0 - dark) / (253.0 - np.minimum(ink, 193.0)), 0.0, 1.0)
    alpha = np.where(fringe, coverage, 1.0)
    alpha[paper & (dark >= 249)] = 0.0
    # Undo paper mixed into anti-aliased outlines before resampling the atlas.
    color = 254.0 + (rgb - 254.0) / np.maximum(alpha[:, :, None], 1.0 / 255.0)
    # The blue cast shadow in the original belongs to the white floor. The
    # hair crossing it is violet, with the red and green channels reversed.
    shadow_area = np.s_[700:1150, 1240:2040]
    red, green, blue = np.moveaxis(rgb[shadow_area], -1, 0)
    hue = (green - red) / np.maximum(blue - red, 1.0)
    shadow = np.clip((hue - 0.005) / 0.13, 0.0, 1.0) * np.clip((blue - red - 1.0) / 5.0, 0.0, 1.0)
    # At the far edge the original shadow fades almost to neutral gray.
    # Clear the floor there as well, keeping a soft guard around coloured ink.
    floor = np.zeros(red.shape, np.uint8)
    outline = np.array([(460,178), (501,183), (515,211), (504,242), (452,258),
                        (398,270), (349,276), (335,263), (348,235), (417,192)])
    cv2.fillPoly(floor, [(outline * 4 - [1240,700]).astype(np.int32)], 1)
    subject = (red - green > 4.0) & (red < 246.0)
    distance = cv2.distanceTransform((~subject).astype(np.uint8), cv2.DIST_L2, 5)
    shadow = np.maximum(shadow, floor * np.clip((distance - 2.0) / 5.0, 0.0, 1.0))
    alpha[shadow_area] *= 1.0 - shadow
    return Image.fromarray(np.dstack((color, 255.0 * alpha)).clip(0, 255).round().astype(np.uint8))


def bake(source, output):
    with Image.open(source) as raw:
        atlas = raw.convert("RGBA")
    if atlas.size != (4096, 2048):
        raise ValueError("Expected the registered reclining Cubism texture atlas")
    body = (2, 2, 2114, 1730)
    atlas.paste(cutout(atlas.crop(body)), body[:2])
    atlas.resize((2048, 1024), Image.Resampling.LANCZOS).save(output, quality=94, method=6)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    bake(args.source, args.output)
