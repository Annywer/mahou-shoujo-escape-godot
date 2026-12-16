"""Sample the existing leg rope grades to dye registered upper-body strands."""
from functools import cache

import numpy as np
from PIL import Image, ImageFilter

from bake_portrait_layers import ART


def shade(rgb):
    # Same coordinate as the spread-knee insert in bake_rope_legs.
    return rgb @ [0.72, 0.40, 0.20]


@cache
def dye_ramps():
    with Image.open(ART / "portrait_rope_legs.png") as legs:
        brown, red, blue = np.hsplit(np.asarray(legs.crop((0, 16, legs.width, 180)), dtype=float), 3)
    r, g, b, a = red.transpose(2, 0, 1)
    # Keep only opaque thread that changed in the blue plate.
    sample = (g < .5*r) & (b < .61*r) & (b > g+2) & (a > 248) & (blue[:, :, 2] > blue[:, :, 0]+20)
    levels = shade(red[sample, :3])
    keys = np.arange(42, 239, 4)

    def ramp(reference):
        rgb = reference[sample, :3]
        return np.array([np.median(rgb[abs(levels - k) < 6], axis=0) for k in keys])

    return keys, ramp(brown), ramp(blue)


def dyed_variants(image, *, thin=False):
    """Return light brown, original wine red and blue, preserving the plate alpha."""
    pixels = np.asarray(image)
    rgb = pixels[:, :, :3].astype(float)
    r, g, b = rgb.transpose(2, 0, 1)
    # The straight-arm reference uses warmer red. Detect pigment by saturation,
    # constrained to the vicinity of solid thread so folds do not change colour.
    saturation = 1 - np.maximum(g, b - .08*r) / np.maximum(r, 1)
    core = (saturation > .42) & (b > g-5) & (pixels[:, :, 3] > 180)
    mask = Image.fromarray(core.astype("uint8") * 255)
    near = mask.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(9))
    if thin:
        # On the front, isolated one-pixel turns peek out behind the
        # forearms. Preserve these even when erosion removes the core.
        near = mask.filter(ImageFilter.MaxFilter(5))
    strength = np.clip((saturation - .25) / .16, 0, 1) * np.clip((b - g + 9) / 5, 0, 1)
    strength *= np.asarray(near) / 255
    area = strength > 0
    weight = strength[area, None]
    weight = weight * weight * (3 - 2*weight)
    keys, brown, blue = dye_ramps()
    values = shade(rgb[area])

    def dyed(ramp):
        tone = np.stack([np.interp(values, keys, channel) for channel in ramp.T], axis=-1)
        tone += (values - np.clip(values, keys[0], keys[-1]))[:, None]
        result = pixels.copy()
        result[:, :, :3][area] = (rgb[area] + weight * (tone - rgb[area])).clip(0, 255).round()
        return Image.fromarray(result)

    return dyed(brown), image, dyed(blue)
