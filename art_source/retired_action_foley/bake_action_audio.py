"""Edit the CC0 recordings listed in foley-sources.md. Requires NumPy, SciPy and SoundFile."""
import argparse
from functools import lru_cache
from io import BytesIO
from math import gcd
from pathlib import Path
from zipfile import ZipFile

import numpy as np
import soundfile as sf
from scipy.signal import butter, resample_poly, sosfilt

RATE = 44100
OUT = Path(__file__).resolve().parents[1] / "factory" / "audio"
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("sources", type=Path, help="directory containing the original archives and recordings")
ROOT = parser.parse_args().sources
METAL = "100-CC0-wood-metal-SFX.zip"
ROOM = "100-CC0-SFX_0.zip"
RPG = "rpg_sound_pack.zip"
CLOTH = "footsteps.zip"


@lru_cache(maxsize=None)
def read(name, member=""):
    if member:
        with ZipFile(ROOT / name) as archive:
            source = BytesIO(archive.read(member))
    else:
        source = ROOT / name
    audio, rate = sf.read(source, always_2d=True)
    common = gcd(rate, RATE)
    return resample_poly(audio.mean(axis=1), RATE // common, rate // common)


def cut(name, member="", start=0, stop=None, low=70, high=10000, speed=1):
    wave = read(name, member)[round(start*RATE):None if stop is None else round(stop*RATE)]
    wave = sosfilt(butter(2, [low, high], btype="bandpass", fs=RATE, output="sos"), wave)
    if speed != 1:
        wave = np.interp(np.arange(0, len(wave)-1, speed), np.arange(len(wave)), wave)
    return wave / max(np.max(np.abs(wave)), 1.e-6)


def mix(*layers):
    """Each layer has its own start time and gain, preserving the contact sequence."""
    result = np.zeros(max(round(t*RATE)+len(wave) for t, gain, wave in layers))
    for t, gain, wave in layers:
        begin = round(t*RATE)
        result[begin:begin+len(wave)] += gain * wave
    return result


def save(name, audio, peak=.7, release=.022, loop=False):
    if loop:
        # Overlap the tail with the head; rotate so the file boundary is continuous.
        n = round(.10*RATE)
        ramp = np.linspace(0, 1, n)
        audio = np.concatenate([audio[n:-n], audio[-n:]*(1-ramp) + audio[:n]*ramp])
    else:
        attack = min(round(.002*RATE), len(audio)//2)
        decay = min(round(release*RATE), len(audio)//2)
        audio[:attack] *= np.linspace(0, 1, attack)
        audio[-decay:] *= np.linspace(1, 0, decay)
    sf.write(OUT / (name+".wav"), audio * (peak / np.max(np.abs(audio))), RATE, subtype="PCM_16")


def prop(name, start=0, stop=None, **tone):
    return cut(RPG, "RPG Sound Pack/"+name+".wav", start, stop, **tone)


def room(name, start=0, stop=None, **tone):
    return cut(ROOM, name+".ogg", start, stop, **tone)


def metal(name, start=0, stop=None, **tone):
    return cut(METAL, name+".ogg", start, stop, **tone)


def bake():
    footsteps = ["01-footstep_0.ogg", "02-footstep.ogg", "03-footstep.ogg", "04-footstep.ogg"]
    soles = [cut(CLOTH, f"footsteps/step_cloth{i+1}.ogg", low=65, high=2900) for i in range(4)]
    floor = [cut(n, low=75, high=4200) for n in footsteps]
    cloth = prop("inventory/cloth", .021, .32, high=5500)
    heavy = prop("inventory/cloth-heavy", .023, .34, high=4000)
    for i, name in enumerate(["step_left", "step_right", "step_left_alt", "step_right_alt"]):
        save(name, mix((0, .85, soles[i]), (.012, .36, floor[i])), .56)
    for i, suffix in enumerate(["", "_alt"]):
        push = cut(footsteps[i+2], start=.040, stop=.17, low=320, high=4500, speed=1.04)
        save("hop_takeoff"+suffix, mix((0, .74, push), (.014, .27, cloth[:5650])), .55)
        save("hop_land"+suffix, mix((0, .69, floor[i+2]), (.021, .48, soles[i+2]),
                                    (.044, .22, floor[i])), .80)
        save("sit_scoot"+suffix, mix((0, .72, cloth if i==0 else heavy),
                                     (.032, .26, push)), .46)
        drag = prop("inventory/cloth-heavy", .015, .37, low=90, high=2700, speed=.78+.07*i)
        save("lie_scoot"+suffix, mix((0, .72, drag), (.07, .29, cloth)), .50)

    rail = cut("0336.ogg", start=.53, stop=1.88, low=80, high=5600)
    save("door_rail", rail, .57, loop=True)
    save("door_hinge", room("door_01", .20, 1.64, high=5100), .49, loop=True)
    save("door_shut", mix((0, .75, metal("metal_close_01", .036, .40)),
                          (.035, .32, room("door_close_01", .017, .34))), .73)
    save("locker_shut", mix((0, .66, metal("metal_sheet_05", 0, .20)),
                            (.016, .44, room("switch_01", .008, .11))), .48)
    save("clasp", mix((0, .6, metal("keys_04", .048, .19)),
                      (.022, .45, room("switch_01", .012, .125))), .48)
    save("key_turn", mix((0, .46, metal("keys_01", .029, .21)),
                         (.13, .78, metal("lock_open_01", .385, .70))), .64)
    save("wire_pick", mix((0, .55, metal("tools_03", .025, .26, low=900)),
                          (.16, .34, metal("keys_05", .112, .27, low=750)),
                          (.30, .64, room("key_open_02", .056, .28))), .57)
    save("blade_cut", mix((0, .49, heavy),
                          (.025, .70, prop("battle/sword-unsheathe2", .041, .27, high=5400))), .60)
    save("saw_cut", cut("0017.ogg", start=1.02, stop=1.83, low=220, high=6900), .59)
    save("oil_squeeze", mix((0, .32, room("paper_03", .05, .19, high=2800)),
                            (.067, .65, prop("inventory/bubble2", .035, .25, high=3200)),
                            (.14, .26, room("plop_02", .073, .21))), .53)
    # A reader is an actual electronic beeper. Pair a short piezo tone with the card's contact.
    t = np.arange(round(.108*RATE))/RATE
    piezo = np.sin(2*np.pi*2310*t) + .12*np.sin(2*np.pi*4620*t)
    piezo *= np.minimum(1, t/.004)*np.exp(-t*16)*np.minimum(1,(t[-1]-t)/.016)
    save("reader_ok", mix((0, .24, room("switch_01", .012, .085)),
                          (.036, .54, piezo)), .42, release=.014)
    save("metal", prop("inventory/metal-small3", 0, .30), .54)
    save("card", mix((0, .40, room("paper_01", .02, .16)), (.038, .37, room("switch_01", .018, .10))), .44)
    save("tube", mix((0, .53, room("paper_03", .06, .23, high=2800)), (.03, .20, cloth)), .45)
    save("land", prop("inventory/metal-small2", 0, .16), .66)
    save("body_fall", mix((0, .70, floor[3]), (.036, .78, room("hit_02", high=1050)),
                          (.060, .52, heavy)), .86)


if __name__ == "__main__":
    bake()
