"""Bake in-game interaction cues and audition reels. See retired_action_foley/foley-sources.md for CC0 credits."""
from math import exp, sin, sqrt, tau
from random import Random

from bake_hop_preview import RATE, ROOT, clip, fade, impact, mix, peak, samples, scale, texture, write

OUT = ROOT / 'factory/audio/field'
DEMO = ROOT / '试听/探索与魔法'


def glide(start, end, decay, attack=.004, sweep=.055):
    # Integrate the exponential pitch slide, keeping phase continuous.
    out = []
    for i in range(samples(5 * decay + attack)):
        t = i / RATE
        cycles = end*t + (start-end)*sweep*(1-exp(-t/sweep))
        out.append(sin(tau*cycles) * (1-exp(-t/attack))*exp(-t/decay))
    return fade(out)


def chime(freq, decay=.115):
    return mix((0, .78, glide(freq*1.003, freq, decay)),
               (.003, .23, glide(freq*2.014, freq*2, decay*.67)),
               (0, .085, glide(freq*3.91, freq*3.9, decay*.29)))


def magic():
    rng = Random(305)
    air = texture(rng, 850, 4900, .024, .075)
    wind = texture(rng, 160, 1600, .016, .086)
    shimmer = texture(rng, 3300, 8500, .045, .09)
    bolt = mix((0, .75, glide(1280, 235, .059, .002, .037)),
               (0, .85, air), (.008, .65, glide(553, 92, .047, .001, .046)))
    spells = {
        'perception': mix((0, .26, air), (0, .58, chime(784, .138)),
                          (.092, .36, chime(1175)), (.195, .18, chime(1568))),
        'bolt': bolt,
        'unlock_spell': mix((0, .41, chime(659)), (.047, .35, chime(988)),
                            (.105, .34, chime(1318)), (.125, .99, clip('clasp', 0, .14, 1.04, 480, 7900))),
        'muscle': mix((0, .85, impact(rng, 129, .053)), (0, .54, wind),
                      (.045, .58, glide(140, 392, .132, .025)), (.090, .24, glide(285, 588, .124, .023))),
        'decoy': mix((0, .57, glide(791, 430, .072)), (0, .48, wind),
                     (.126, .39, glide(418, 790, .09)), (.13, .32, air), (.252, .18, chime(790, .067))),
        'invisible': mix((0, .65, air), (0, .47, glide(990, 495, .161, .024, .17)),
                         (0, .26, glide(1480, 742, .153, .025, .17)), (.014, .29, shimmer)),
        'calm': mix((0, .2, wind), (0, .54, chime(523, .171)),
                    (.075, .43, chime(659, .151)), (.166, .36, chime(784, .135))),
        'burst': mix((0, .6, list(reversed(air[:samples(.078)]))), (.068, 1, impact(rng, 92, .065)),
                     (.069, .87, texture(rng, 80, 3600, .0005, .091)), (.071, .68, glide(309, 65, .1)),
                     (.09, .35, shimmer), (.139, .25, chime(988, .074))),
        'blade': mix((0, .58, clip('blade_cut', .018, .26, .98, 680, 8700)), (0, .58, air),
                     (.042, .29, glide(822, 1760, .083, .008, .026)), (.093, .26, chime(1320, .127))),
        'fizzle': mix((0, .36, glide(663, 125, .076)), (0, .48, air),
                      (.042, .48, texture(rng, 480, 7200, .002, .033)), (.085, .26, wind)),
    }
    return {name: mix((0, 1, x), (.046, .17, x), (.103, .087, x), (.166, .051, x))
            for name, x in spells.items()}


def objects():
    rng = Random(558)
    cloth = clip('sit_scoot', .026, .142, 1.21, 360, 4900)
    paper = clip('tube', 0, .15, 1.08, 690, 8200)
    latch = clip('clasp', 0, .15, .95, 315, 7200)
    wire = clip('wire_pick', .005, .16, 1.22, 790, 7100)
    metal = clip('metal', .01, .21, 1.14, 390, 8000)
    return {
        'paper': mix((0, .55, paper), (.053, .69, clip('card', 0, .16, .83, 420, 6500)),
                     (.112, .4, texture(rng, 1600, 7200, .014, .024))),
        'keys': mix((0, .66, metal), (.055, .44, clip('metal', .034, .19, 1.41, 660, 8200)),
                    (.011, .26, chime(1840, .043))),
        'card': mix((0, .7, clip('card', 0, .13, 1.1, 390, 6400)), (.02, .31, cloth)),
        'tool': mix((0, .64, cloth), (.034, .78, latch), (.061, .37, metal)),
        'install': mix((0, .61, wire), (.091, .76, latch), (.085, .42, impact(rng, 211, .026))),
        'drop': mix((0, .81, impact(rng, 156, .029)), (0, .67, clip('land', 0, .16, 1, 220, 5100)),
                    (.083, .38, impact(rng, 228, .016)), (.084, .21, cloth)),
        'grip': mix((0, .42, cloth), (.015, .54, clip('locker_shut', 0, .093, .91, 230, 3100))),
        'release': mix((0, .4, clip('clasp', .012, .083, 1.29, 540, 5500)), (.013, .32, cloth)),
        'pin': mix((0, .7, clip('clasp', .012, .071, 1.53, 630, 8700)), (.014, .24, chime(1512, .023))),
        'scrape': mix((0, .79, clip('wire_pick', 0, .198, .94, 320, 6400)), (.016, .34, glide(380, 167, .051))),
        'unlock': mix((0, .73, clip('key_turn', .015, .39, 1.08, 180, 7800)),
                      (.218, .45, impact(rng, 203, .031)), (.214, .48, latch)),
        'scan': mix((0, .55, clip('reader_ok', 0, .14, 1, 380, 5400)), (.086, .22, chime(1318, .04))),
        'cut': mix((0, .82, clip('blade_cut', 0, .29, 1.06, 260, 7300)), (.097, .53, latch)),
        'oil': mix((0, .69, clip('oil_squeeze', .002, .275, 1, 320, 7100)),
                   (.111, .24, glide(384, 890, .026, .003, .012))),
        'unfasten': mix((0, .62, latch), (.052, .46, clip('lie_scoot', .021, .187, 1.08, 215, 5600)),
                         (.117, .41, cloth)),
    }


def zippers():
    rng = Random(849)
    tooth = texture(rng, 1400, 7200, .00018, .0024)
    # Shortening the gap between teeth gives the slider a natural acceleration.
    teeth = [(.205*(1-(1-i/22)**1.37), rng.uniform(.28, .56), tooth) for i in range(22)]
    slide = mix(*teeth, (0, .32, texture(rng, 600, 4400, .035, .084)),
                (.21, .8, clip('clasp', 0, .126, 1.15, 360, 8100)))
    snap = mix((0, .85, impact(rng, 253, .017)), (0, 1, texture(rng, 570, 9200, .0003, .009)),
               (.008, .9, clip('metal', .01, .16, 1.32, 770, 8400)),
               (.015, .26, glide(2460, 2030, .047, .0005)),
               (.079, .28, tooth), (.128, .16, tooth))
    return {'zip_slide': slide, 'zip_snap': snap}


def bake(label, cues, energy, spacing):
    reel = []
    for i, (name, x) in enumerate(cues.items()):
        gain = min(.76/peak(x), energy*sqrt(samples(.20)/sum(v*v for v in x)))
        if name in ('grip', 'release', 'pin', 'scrape', 'bolt'):
            gain *= .75
        y = scale(fade(x), gain)
        write(OUT/(name+'.wav'), y)
        reel.append((.10+i*spacing, 1, y))
    write(DEMO/(label+'.wav'), mix(*reel))


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    DEMO.mkdir(parents=True, exist_ok=True)
    bake('探索', {**objects(), **zippers()}, .079, .45)
    bake('魔法', magic(), .068, .81)
