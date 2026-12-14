"""Render interface and alarm cues as mono 16-bit PCM."""
from math import exp, sin, tau
from pathlib import Path
from struct import pack
import wave


RATE = 44100
OUT = Path(__file__).resolve().parents[1] / "factory" / "audio"


def render(name, notes, duration, peak):
    samples = []
    for index in range(round(duration * RATE)):
        t = index / RATE
        sound = 0.0
        for start, frequency, gain, decay in notes:
            u = t - start
            if u >= 0:
                phase = tau * frequency * u
                envelope = min(1, u / .004) * exp(-u / decay)
                sound += gain * envelope * (sin(phase) + .12 * sin(phase * 2))
        samples.append(sound * min(1, (duration - t) / .014))
    scale = peak * 32767 / max(abs(v) for v in samples)
    with wave.open(str(OUT / (name + ".wav")), "wb") as output:
        output.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        output.writeframes(b"".join(pack("<h", round(s * scale)) for s in samples))


def floor_alarm():
    notes = [(t+n*.024, f, .45, .042)
             for t,f in [(0,740),(.215,988),(.435,740),(.65,988)] for n in range(6)]
    render("floor_alarm", notes, .90, .64)


if __name__ == "__main__":
    floor_alarm()
    render("ui_click", [(0, 985, 1, .010), (.002, 1560, .27, .007)], .049, .31)
    render("ui_success", [(0, 698, .78, .032), (.058, 1047, 1, .044)], .224, .43)
    render("ui_failure", [(0, 392, .86, .025), (.055, 294, 1, .037)], .181, .41)
