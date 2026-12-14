"""Original QTE feedback tones. Physical action sounds are edited by bake_action_audio.py."""
import math
import random
import struct
import wave
from pathlib import Path

out = Path(__file__).resolve().parents[1] / "factory" / "audio"
out.mkdir(exist_ok=True)
rate = 24000
for index, (name, duration, notes, scrape) in enumerate([
    ("catch", .34, [(0,820,.24,.058),(.033,1230,.21,.10)], .038),
    ("tighten", .32, [(0,264,.25,.069),(.042,207,.20,.095)], .21),
]):
    rng = random.Random(55 + index)
    content = bytearray()
    prev = 0.
    for i in range(int(rate*duration)):
        t = i/rate
        impulse = 0.
        for start, f, amp, decay in notes:
            u=t-start
            if u>=0:
                impulse+=amp*math.sin(math.tau*(f*u+0.07*math.sin(31*u)))*math.exp(-u/decay)*min(1.,u/.0025)
        raw = rng.uniform(-1,1)
        noise = (raw-prev)*.5
        prev = raw
        envelope = (1-math.exp(-t*410))*math.exp(-t*(26 if name=="tighten" else 51))
        sample = (impulse+scrape*noise*envelope)*min(1.,(duration-t)/.012)
        content.extend(struct.pack("<h",round(max(-1,min(1,sample))*27000)))
    with wave.open(str(out/(name+".wav")),"wb") as fp:
        fp.setparams((1,2,rate,0,"NONE","not compressed"))
        fp.writeframes(content)
