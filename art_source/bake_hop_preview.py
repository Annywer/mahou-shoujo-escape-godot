"""Render a listening test from the local CC0 Foley library and synthesized contact noise."""
from array import array
from functools import lru_cache
from math import cos, exp, log10, pi, sin, sqrt, tanh, tau
from pathlib import Path
from random import Random
import wave

ROOT = Path(__file__).resolve().parents[1]
LIB = ROOT / 'art_source' / 'retired_action_foley' / 'audio'
OUT = ROOT / '试听' / '蹦跳落地'
RATE = 44100
LABELS = ('A-轻软落地', 'B-双脚落地', 'C-高跟鞋落地')

def samples(t):
    return round(t * RATE)

@lru_cache(None)
def source(name):
    with wave.open(str(LIB / (name + '.wav')), 'rb') as w:
        assert w.getparams()[:3] == (1, 2, RATE)
        return [v/32768 for v in array('h', w.readframes(w.getnframes()))]

def band(x, low, high):
    # Two Butterworth biquads.
    for f, sign in [(low, -1), (high, 1)]:
        w = tau*f/RATE
        c, a = cos(w), sin(w)/sqrt(2)
        b = (1-sign*c)*.5/(1+a)
        u, v = 2*c/(1+a), (1-a)/(1+a)
        y = []
        s1 = s2 = 0
        for z in x:
            q = b*z + s1
            s1 = 2*sign*b*z + u*q + s2
            s2 = b*z-v*q
            y.append(q)
        x = y
    return x

def peak(x):
    return max(map(abs, x))

def scale(x, amount):
    return [z*amount for z in x]

def mix(*layers):
    result = [0.0]*max(samples(t)+len(x) for t, _, x in layers)
    for t, volume, x in layers:
        start = samples(t)
        for i, z in enumerate(x, start):
            result[i] += z*volume
    return result

def fade(x, attack=.0006, release=.023):
    return [z*min(1, i/(attack*RATE), (len(x)-i-1)/(release*RATE)) for i,z in enumerate(x)]

def clip(name, start, length, rate, lo, hi):
    x = source(name)
    p = samples(start)
    out = []
    for i in range(samples(length)):
        j = int(p)
        if j+1 >= len(x):
            break
        out.append(x[j]+(x[j+1]-x[j])*(p-j))
        p += rate
    out = fade(band(out,lo,hi),release=length*.32)
    return scale(out,1/peak(out))

def texture(rng, low, high, attack, decay):
    x = [rng.gauss(0,1) for _ in range(samples(6*decay))]
    x = [v*(1-exp(-i/(RATE*attack)))*exp(-i/(RATE*decay)) for i,v in enumerate(band(x,low,high))]
    return scale(x,1/peak(x))

def impact(rng, f, decay):
    # The floor flexes briefly; higher partials die away faster than the low thump.
    x = [0.0]*samples(.19)
    for r, g, d in [(1,1,1),(1.44,.46,.72),(2.26,.33,.65),(3.15,.16,.41),(5.14,.10,.34)]:
        phase = rng.uniform(-1.15,1.15)
        for i in range(len(x)):
            t = i/RATE
            cycles = f*r*(t+.0037*(1-exp(-t/.009)))
            x[i] += g*sin(tau*cycles+phase)*(1-exp(-t/.0015))*exp(-t/(decay*d))
    return scale(x,1/peak(x))

def heel(rng):
    # Short hard cap strike, plus an inharmonic ceramic reflection.
    modes = [(rng.uniform(.97,1.03)*f,g,d) for f,g,d in [(620,.47,.010),(1190,.58,.006),(2055,.37,.008),(3290,.29,.004),(5360,.17,.006)]]
    x = [sum(g*exp(-i/(RATE*d))*sin(tau*i*f/RATE) for f,g,d in modes) for i in range(samples(.08))]
    return mix((0,.7,texture(rng,810,8700,.0002,.0022)),(.0003,.68,fade(x,.00015)))

def render(kind, i):
    rng = Random(617+101*kind+i)
    rate = (1.0,1.045,.97,1.018)[i]
    foot = ('step_right','step_left_alt','step_left','step_right_alt')[i]
    gap = (.029,.025,.034,.022)[i]
    brush = clip('hop_takeoff_alt' if i%2 else 'hop_takeoff', .002 if i%2 else .017,.094,1.1*rate,760,5300)
    scuff = texture(rng,620,4550,.002,.019)
    if kind==0:
        toe = clip(foot,0,.117,1.13*rate,125,2450)
        pad = clip('hop_land_alt',.009,.14,1.09*rate,62,1450)
        layers = [(0,.42,toe),(.002,.15,scuff),(.007,.12,brush),(gap*.57,.48,pad),
                  (gap*.64,.46,impact(rng,122*rate,.021)),(.039,.10,texture(rng,260,2700,.008,.021))]
    else:
        toe = clip(foot,0,.119,.99*rate,115,4500)
        weight = clip('hop_land',.056,.121,1.08*rate,65,2400)
        slap = clip('hop_land_alt',.009,.095,1.13*rate,490,4900)
        layers = [(0,.46,toe),(.003,.33,slap),(.008,.13,scuff),(gap,.53,weight),
                  (gap+.004,.55,impact(rng,93*rate,.033)),(gap+.014,.105,brush)]
        if kind==2:
            layers = [(t, g*.68, x) for t,g,x in layers]
            layers.extend([(.001,.61,heel(rng)),(gap+.012,.83,heel(rng)),
                           (gap+.013,.35,clip('step_left',0,.071,1.39*rate,330,7000))])
    dry = mix(*layers)
    wall = band(dry,250,4500)
    # Short room, not a long corridor echo.
    taps = [(.018,.071),(.026,-.059),(.042,.056),(.058,-.038),(.073,.022),(.088,.019)]
    out = mix((0,1,dry),*((t,g*([.6,1,1.1][kind]),wall) for t,g in taps))
    out = fade(band([tanh(z*1.42) for z in out],52,11600),.00035,.048)
    energy = sqrt(sum(z*z for z in out)/samples(.16))
    volume = min(.86/peak(out), [.10,.129,.117][kind]/energy)
    return scale(out,volume)

def write(path,x,rate=RATE):
    assert peak(x)<.99
    with wave.open(str(path),'wb') as w:
        w.setparams((1,2,rate,0,'NONE','not compressed'))
        w.writeframes(array('h',[round(z*32767) for z in x]).tobytes())

def chain_demo():
    # 12 units at 64 x 0.35 units/sec, rounded to physics ticks. Touchdown at 120 ms.
    seq = []
    folder = OUT / 'D-带踝铐连跳'
    folder.mkdir(exist_ok=True)
    for i, gain in enumerate([.92, .84, 1., .96]):
        rate = [1, .94, 1.045, .98][i]
        up = clip('hop_takeoff_alt' if i%2 else 'hop_takeoff', .001 if i%2 else .014, .108, rate, 360, 5700)
        chain = clip('clasp', .021, .106, rate*1.15, 1700, 11300)
        ring = clip('metal', .014, .165, rate*1.07, 1380, 8900)
        cloth = clip('sit_scoot_alt', .036, .169, .91*rate, 490, 6800)
        touch = render(0,i)
        tap = mix((0,.68,band(touch,65,1270)),(.008,.135,cloth),
                  (.018,.115,chain),(.059,.089,ring),(.003,.16,band(touch,1250,4400)))
        lift = mix((0,.088,up),(.028,.044,ring))
        write(folder/('lift_%02d.wav'%(i+1)),lift)
        write(folder/('landing_%02d.wav'%(i+1)),tap)
        t = .13+i*33/60
        seq.extend([(t,gain,lift),(t+.120,gain,tap)])
    x = mix(*seq)
    write(OUT / 'D-带踝铐连跳.wav',scale(x,.68/peak(x)))

def crisp_heel(i):
    rng = Random(8681+i)
    rate = [1.0,1.037,.958,1.012][i]
    gap = [.038,.033,.040,.035][i]
    def click(pitch):
        # Hard heel cap and a short ceramic floor response.
        modes = [(840,.31,.009),(1440,.41,.007),(2290,.47,.005),
                 (3510,.32,.004),(4780,.17,.004),(7160,.12,.002)]
        ring = [sum(g*exp(-t/d)*sin(tau*t*f*pitch) for f,g,d in modes)
                for t in (j/RATE for j in range(samples(.064)))]
        strike = texture(rng,1750,12500,.00008,.0015)
        return mix((0,.55,ring),(.0001,.95,strike),
                   (.001,.24,texture(rng,850,6600,.00045,.006)))
    tip = clip('step_left_alt',0,.076,1.32*rate,220,3200)
    sole = clip('hop_land_alt',.009,.084,1.26*rate,140,1800)
    dry = mix((0,.62,click(1.07*rate)),(.001,.19,tip),
              (gap,1.04,click(.97*rate)),(gap+.001,.29,sole),
              (gap+.003,.105,impact(rng,168*rate,.015)))
    wall = band(dry,520,7200)
    out = mix((0,1,dry),(.013,.11,wall),(.022,-.075,wall),(.044,.066,wall),
              (.057,-.055,wall),(.078,.041,wall),(.104,.022,wall))
    out = fade(band([tanh(v*1.68) for v in out],120,13700),.00013,.045)
    return scale(out,.83/peak(out))

def game_samples():
    dest = ROOT / 'factory' / 'audio' / 'hop'
    dest.mkdir(exist_ok=True)
    for label, name, stem in [(LABELS[0],'soft','landing'), (LABELS[1],'firm','landing'),
                              ('D-带踝铐连跳','cuff','landing'), ('D-带踝铐连跳','lift','lift')]:
        for i in range(1,5):
            source = OUT/label/f'{stem}_{i:02}.wav'
            (dest/f'{name}_{i:02}.wav').write_bytes(source.read_bytes())

def main():
    OUT.mkdir(exist_ok=True,parents=True)
    chain_demo()
    mixes=[]
    for kind,label in enumerate(LABELS):
        sounds=[render(kind,i) for i in range(4)]
        folder=OUT/label
        folder.mkdir(exist_ok=True)
        for i,x in enumerate(sounds):
            write(folder/('landing_%02d.wav'%(i+1)),x)
        # Compare a single landing followed by three in quick succession.
        demo=mix(*[(t,g,x) for t,g,x in zip([.11,.95,1.32,1.69],[1,.94,.91,1],sounds)])
        write(OUT/(label+'.wav'),demo)
        mixes.append((2.38*kind,1,demo))
    reel=mix(*mixes)+[0.0]*samples(.20)
    write(OUT/'落地声对比.wav',reel)
    game_samples()
    fresh = [crisp_heel(i) for i in range(4)]
    label = 'C2-清脆鞋跟'
    (OUT/label).mkdir(exist_ok=True)
    for i,sound in enumerate(fresh,1):
        write(OUT/label/f'landing_{i:02}.wav',sound)
    demo=mix(*[(t,g,x) for t,g,x in zip([.11,.95,1.32,1.69],[1,.94,.91,1],fresh)])
    write(OUT/(label+'.wav'),demo)
    print('seconds',len(reel)/RATE,'peak dBFS',20*log10(peak(reel)))

if __name__=='__main__':
    main()
