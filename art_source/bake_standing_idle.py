"""Bake shared deformation fields in standing-portrait pixel coordinates."""
from pathlib import Path
import numpy as np
from PIL import Image

ART = Path(__file__).resolve().parents[1] / "factory" / "art"
SIZE = np.array([662., 2410.])
EYE_RECT = (212, 250, 248, 100)
# Rest, turn, hold, and release. Times are seconds in a 42-second idle loop.
TORSO_TURN = [
    (0, 0), (4.2, 0), (4.86, .94), (5.09, .90), (6.03, 0),
    (12.35, 0), (13.18, -.79), (13.41, -.77), (14.38, 0),
    (25.1, 0), (25.65, .73), (25.84, .70), (26.65, 0),
    (35.4, 0), (36.14, -.91), (36.37, -.87), (37.32, 0), (42, 0),
]
CALF_SHIFT = [
    (0, 0), (1.15, -.35), (2.65, .92), (3.08, .96), (4.42, .08),
    (5.55, -.73), (6.03, -.76), (7.28, 0), (8.1, .05), (9.4, .62),
    (9.83, .58), (11.52, -.49), (12.27, -.40), (14, 0),
]
# Unbound, base, then the five progressively strained expressions.
EYES = [
    ((262,314,-.23,17),(378,291,-.17,16)),
    ((278,290,.10,17),(399,316,.24,17)),
    ((273,298,.17,13),(400,320,.24,14)),
    ((281,286,.16,18),(402,312,.29,19)),
    ((277,290,.16,16),(400,315,.26,20)),
    ((278,288,.12,14),(403,314,.22,16)),
    ((279,289,.08,15),(400,312,.20,12)),
]

def smooth(x):
    x = np.clip(x,0,1)
    return x*x*(3-2*x)

def pose(x,y):
    upper = smooth((2300-y)/1940)
    upper_y = np.clip((1150-y)/1070, -1, 1)
    side = np.clip((x-333)/300,-1,1)
    sway_x = 15.6*upper + 2.34*smooth((1400-y)/600)*side**2
    sway_y = side*3.77*upper
    rib = np.exp(-((y-665)/357)**2)
    breath_x = 3.24*side*rib
    breath_y = -5.64*rib - 1.56*smooth((820-y)/440)
    return np.stack([sway_x,sway_y,breath_x,breath_y],axis=-1)*smooth((2390-y)/240)[...,None]

def eye_weights(x,y,tier):
    weights=np.zeros_like(x,dtype=float)
    for cx,cy,tilt,height in EYES[tier]:
        h=x-cx
        v=y-cy-tilt*h
        weights=np.maximum(weights,smooth((35-abs(h))/19)*smooth((height-abs(v))/(height*.68)))
    return weights

def chest_weight(x, y, bound):
    lobes = ((245, 735, 108, 112), (446, 723, 115, 115)) if bound else (
        (251, 665, 96, 114), (400, 666, 99, 116))
    weights = []
    for cx, cy, rx, ry in lobes:
        radius = np.hypot((x-cx)/rx, (y-cy)/ry)
        weights.append(smooth((1.26-radius)/.72))
    return np.maximum(*weights) * (.87 if bound else 1.)

def turn_fields(x, y):
    side = np.clip((x-331)/245, -1, 1)
    depth = 1-.68*side**2
    upper = smooth((y-410)/135)*smooth((1010-y)/265)
    hips = smooth((y-854)/204)*smooth((1540-y)/320)
    return np.stack([16*depth*upper, 6.8*side*upper,
                     -11.5*depth*hips, -4.8*side*hips], axis=-1)

def hip_turn(amount):
    return .325*amount + 1.125*np.sign(amount)*np.maximum(0, np.abs(amount)-.4)

def spread_calf_fields(x, y):
    # Both knees can share a strap. Separate the shin motion below that band.
    knee = smooth((y-1470)/170) * smooth((2050-y)/355)
    shin = smooth((y-1740)/280)
    # Below the cuffs the near toes fan toward the middle of the canvas.
    # Keep the blend entirely in the open gap, including a mesh cell of margin.
    below_cuff = smooth((y-2080)/115)
    side = smooth((x-(326+102*below_cuff))/(165-122*below_cuff))
    foot = smooth((y-2025)/130)
    pivot_x = np.clip(x-535, -78, 78)
    pivot_y = np.clip(y-2010, 0, 305)
    # The far heel rises toward the supporting foot. Slack drops between
    # the cuffs, tapering to zero where the links meet the metal rings.
    slack = (4*side*(1-side) * smooth((y-1940)/68) * smooth((2140-y)/65))
    lift_x = -6.5*knee + side*shin*(-13.0 - .027*foot*pivot_y)
    lift_y = 1.8*knee + side*shin*(-18.0 + .027*foot*pivot_x) + 10.0*slack
    settle_x = 4.5*knee + side*shin*(1.0 + .019*foot*pivot_y)
    settle_y = 2.2*knee + side*shin*(4.0 - .019*foot*pivot_x) - 1.2*slack
    return np.stack([lift_x, lift_y, settle_x, settle_y], axis=-1)

def bake_spread_calves():
    x,y = np.meshgrid((np.arange(84)+.5)*662/84, 1468+(np.arange(120)+.5)*942/120)
    Image.fromarray(np.rint(128+4*spread_calf_fields(x,y)).astype("uint8")).save(ART/"standing_calf_field.png")
    points = ", ".join(f"Vector2({t}, {v}), 0.0, 0.0, 0, 0" for t,v in CALF_SHIFT)
    (ART/"standing_calf_shift.tres").write_text(
        '[gd_resource type="Curve" format=3]\n\n[resource]\n'
        f'min_value = -1.0\nmax_domain = {float(CALF_SHIFT[-1][0])}\n'
        f'_data = [{points}]\npoint_count = {len(CALF_SHIFT)}\n', encoding="utf8")

def bake():
    bake_spread_calves()
    x,y=np.meshgrid((np.arange(84)+.5)*SIZE[0]/84,(np.arange(304)+.5)*SIZE[1]/304)
    Image.fromarray(np.uint8(np.rint(128+pose(x,y)*7))).save(ART/"standing_idle_field.png")
    Image.fromarray(np.uint8(np.rint(128+turn_fields(x,y)*7))).save(ART/"standing_turn_field.png")
    points = ", ".join(f"Vector2({t}, {v}), 0.0, 0.0, 0, 0" for t,v in TORSO_TURN)
    (ART/"standing_turn.tres").write_text(
        '[gd_resource type="Curve" format=3]\n\n[resource]\n'
        f'min_value = -1.0\nmax_domain = {float(TORSO_TURN[-1][0])}\n'
        f'_data = [{points}]\npoint_count = {len(TORSO_TURN)}\n', encoding="utf8")
    x,y = np.meshgrid(80+(np.arange(128)+.5)*4, 500+(np.arange(100)+.5)*4)
    weights = np.stack([chest_weight(x,y,False), chest_weight(x,y,True), np.zeros_like(x)],axis=-1)
    Image.fromarray(np.uint8(np.rint(255*weights))).save(ART/"standing_chest_field.png")
    ox,oy,w,h=EYE_RECT
    x,y=np.meshgrid(ox+np.arange(w)+.5,oy+np.arange(h)+.5)
    Image.fromarray(np.uint8(np.rint(255*np.concatenate([eye_weights(x,y,i) for i in range(7)])))).save(ART/"standing_gaze_field.png")
if __name__=="__main__":bake()
