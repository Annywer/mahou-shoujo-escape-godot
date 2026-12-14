"""Bake the ankle-cuff atlas from the four registered pose references."""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

from bake_portrait_layers import ART, ORIGIN, darken_pigment


def matte(rgb, toes_from=None):
    # Unmix the white paper only along contours. Interior metal retains its highlights.
    values = np.asarray(rgb.convert("RGB"), dtype=float)
    dark = values.min(axis=2)
    local_ink = np.asarray(Image.fromarray(dark.astype("uint8")).filter(ImageFilter.MinFilter(5)))
    local_light = np.asarray(Image.fromarray(dark.astype("uint8")).filter(ImageFilter.MaxFilter(5)))
    near_paper = local_light > 243
    alpha = np.where(near_paper, np.clip((245-dark) / (245.0-np.minimum(195,local_ink)), 0, 1),
                     np.minimum(1, np.maximum(0, (245-dark)/12)))
    # A pale cast shadow on the paper below the feet has no inked contour.
    alpha[local_ink > 205] = 0
    if toes_from is not None:
        tip = slice(toes_from,None)
        coverage = np.clip((230-dark[tip]) / (230.0-np.minimum(110,local_ink[tip])), 0, 1)
        alpha[tip] = np.where(local_light[tip] > 190, np.minimum(alpha[tip],coverage), alpha[tip])
    pigment = 250 - (250-values) / np.maximum(alpha[:, :, None], 1/255)
    return Image.fromarray(np.dstack((pigment, alpha*255)).clip(0, 255).round().astype("uint8"))


def match_toe_baseline(art):
    # Keep the toe baseline of the existing standing portrait.
    foot = art.crop((0,2176,art.width,2416)).resize((art.width,228),Image.Resampling.LANCZOS)
    art.paste(foot,(0,2176))
    art.paste((0,0,0,0),(0,2404,art.width,art.height))
    return art


def upper_band(base, pose, equipped):
    # Move only the existing above-knee belt and its pressure marks onto the
    # spread thigh. The knee cap, inner seam and shin all come from one pose.
    top, bottom = 1456, 1616
    region = (0, top, base.width, bottom)
    def premult(image):
        pixels = np.array(image, dtype=float)
        pixels[:,:,:3] *= pixels[:,:,3:4]/255
        return pixels
    neutral = premult(base.crop(region))
    spread = premult(pose.crop(region))
    origin_y = base.height-equipped.height
    fitted = premult(equipped.crop((0,top-origin_y,base.width,bottom-origin_y)))
    out = spread.copy()
    x = np.arange(base.width)
    def anchors(row):
        left, right = np.flatnonzero(row[:,3]>127)[[0,-1]]
        center = 302+np.argmin(row[302:360,0])
        return [0,left,center,right,base.width-1]
    for i in range(bottom-top):
        sample_x = np.interp(x,anchors(spread[i]),anchors(neutral[i]))
        def warp(row):
            return np.column_stack([np.interp(sample_x,x,row[:,ch]) for ch in range(4)])
        before, after = warp(neutral[i]), warp(fitted[i])
        delta = after-before
        belt = np.clip(np.abs(delta).max(axis=1,keepdims=True)/38,0,1)
        transferred = after + (spread[i]-before)*(1-belt)
        # The last belt edge is above the first difference between the two
        # spread references (row 1576). Fade residual cloth shading into it.
        amount = np.clip((1576-(top+i))/10,0,1)
        out[i] = spread[i] + amount*(transferred-spread[i])
    out[:,:,3] = np.clip(out[:,:,3],0,255)
    out[:,:,:3] *= 255/np.maximum(1,out[:,:,3:4])
    return Image.fromarray(np.rint(out).clip(0,255).astype("uint8"))


def bake(bare_ref, belted_ref, closed_ref, tight_ref):
    base = Image.open(ART/"hero_base.png").convert("RGBA")
    def registered(path):
        with Image.open(path) as image:
            if image.size != (1472,2432):
                raise ValueError("Expected a registered 1472 x 2432 reference")
            return image.convert("RGB").crop((ORIGIN[0],0,ORIGIN[0]+base.width,image.height))
    bare = match_toe_baseline(matte(registered(bare_ref), toes_from=2180))
    knee = matte(registered(belted_ref).crop((0,1560,base.width,1776)))
    black = knee.copy()
    darken_pigment(black)
    closed = matte(registered(closed_ref).crop((0,1960,base.width,2200)))
    atlas = Image.new("RGBA",(base.width,2400))
    atlas.paste(bare.crop((0,1456,base.width,2410)),(0,0))
    atlas.paste(knee,(0,992))
    atlas.paste(black,(0,1232))
    atlas.paste(closed,(0,1472))
    for name, y in [("portrait_legs.png",1744),("portrait_legs_black.png",1936)]:
        with Image.open(ART/name) as equipped:
            atlas.paste(upper_band(base,bare,equipped),(0,y))
    atlas.paste(matte(registered(tight_ref).crop((0,1960,base.width,2216))),(0,2128))
    atlas.save(ART/"portrait_ankle_cuffs.png")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("spread_without_knee_belt")
    parser.add_argument("spread_with_knee_belt")
    parser.add_argument("together")
    parser.add_argument("double_buckle")
    args = parser.parse_args()
    bake(args.spread_without_knee_belt,args.spread_with_knee_belt,args.together,args.double_buckle)
