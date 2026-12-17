"""Bake the three 小跳蛙 motor clips and print their rows for vibration/patterns.gd."""
from math import cos, exp, sin, sqrt, tau

from bake_hop_preview import ROOT, scale, write

OUT = ROOT / 'player/vibration'
RATE = 48000
MS = RATE // 1000

# Harmonic number, strength and phase offset fitted to the three motor bands.
HARMONICS = {
    1: [(2, .160, .20), (3, .145, .13), (4, .024, .25), (5, .030, .46)],
    2: [(2, .094, .07), (3, .066, -.47), (7, .012, .05), (8, .055, -2.23), (9, .018, 2.15)],
    3: [(2, .098, .00), (3, .048, .04), (4, .012, -1.52), (5, .025, -.73)],
}

# 80 bpm, two bars. Onsets are in sixteenth notes, lengths in milliseconds.
LOW = [(0, 300), (2, 300), (4, 300), (6, 300), (8, 970)]
QUICK = [(0, 300), (2, 150), (3, 150), (4, 300), (6, 300), (8, 300), (10, 300), (12, 460)]


def bar(index, rhythm, pitches):
    assert len(rhythm) == len(pitches)
    for (step, length), midi in zip(rhythm, pitches):
        start = 3000 * index + round(step * 750 / 4)
        yield start, start + length, midi


SCORES = [
    [*bar(0, LOW, [51, 53, 51, 53, 49]),
     *bar(1, LOW, [51, 53, 51, 53, 46])],
    [*bar(0, QUICK, [57, 57, 57, 57, 54, 52, 52, 54]),
     *bar(1, QUICK, [47, 47, 50, 52, 50, 52, 57, 54])],
    [*bar(0, QUICK, [61, 61, 61, 61, 58, 56, 56, 58]),
     *bar(1, QUICK[:-1] + [(12, 650)], [51, 51, 54, 56, 54, 56, 58, 54])],
]


def tone(length, midi, band):
    freq = 440 * 2**((midi - 69) / 12)
    for i in range(length):
        t = i / RATE
        # Mild motor wobble, with a fresh attack for each note.
        wobble = tau * 5.5 * t
        phase = tau * freq * (t - .00011 * cos(wobble - .9))
        signal = sin(phase) + sum(a * sin(n * phase + p) for n, a, p in HARMONICS[band])
        edge = min(1, i / (12 * MS), (length - 1 - i) / (32 * MS))
        gain = 1 + .11 * exp(-13*t) + .04 * sin(wobble + .8)
        yield signal * gain * sin(tau * .25 * edge)**2


def bake(clip, score, target):
    samples = [0.] * (6000 * MS)
    spans, ticks = [], []
    total = 0
    for start, end, midi in score:
        assert 0 <= start < end <= 6000 and (not spans or spans[-1][1] <= start)
        band = 1 if midi < 54 else 2 if midi < 59 else 3
        spans.append([start, end, band])
        pulses = range(start, end, 500)
        ticks.extend(pulses)
        total += band * len(pulses)
        samples[start*MS:end*MS] = tone((end - start)*MS, midi, band)
    assert total == target
    rms = sqrt(sum(z*z for z in samples) / len(samples))
    write(OUT / clip, scale(samples, 10**(-18.6/20) / rms), RATE)
    print(f'\t[preload("res://player/vibration/{clip}"), {spans}, {ticks}],')


if __name__ == '__main__':
    for tier, score in enumerate(SCORES, 1):
        bake('abc'[tier - 1] + '15.wav', score, tier * 12)
