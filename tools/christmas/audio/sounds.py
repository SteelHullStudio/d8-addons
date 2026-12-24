#!/usr/bin/env python3
"""Makes every sound of d8-christmas from nothing. Needs numpy; writes WAV files, run.sh turns them into OGG.

    python sounds.py <output folder> [name ...]

The carols are made the same way, in tools/carols, and belong to d8-radio.
"""
import sys, os, wave
import numpy as np

SR = 44100
rng = np.random.default_rng(24)

# ------------------------------------------------------------------------------------------------ helpers
NOTE = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}


def midi(n):
    i = 1
    v = NOTE[n[0]]
    while i < len(n) and n[i] in '#b':
        v += 1 if n[i] == '#' else -1
        i += 1
    return v + 12 * (int(n[i:]) + 1)


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def add(buf, at, s, gain=1.0):
    i = int(at * SR)
    if i < 0:
        s = s[-i:]
        i = 0
    n = min(len(s), len(buf) - i)
    if n > 0:
        buf[i:i + n] += s[:n] * gain


def fft_filter(x, lo=None, hi=None, slope=4.0):
    n = len(x)
    f = np.fft.rfftfreq(n, 1 / SR)
    X = np.fft.rfft(x)
    g = np.ones_like(f)
    if lo:
        g *= 1 / (1 + (lo / np.maximum(f, 1e-3)) ** slope)
    if hi:
        g *= 1 / (1 + (f / hi) ** slope)
    return np.fft.irfft(X * g, n)


# ------------------------------------------------------------------------------------------------ instruments
_cache = {}


def musicbox(m, bright=1.0):
    """A steel tooth of a music box: the note, its bending partials (not harmonic), and the pin letting go."""
    key = ('box', m, bright)
    if key in _cache:
        return _cache[key]
    f = hz(m)
    dur = 3.4 if m < 72 else 2.6
    t = np.arange(int(dur * SR)) / SR
    base = 2.6 * (440 / f) ** 0.35
    s = np.zeros_like(t)
    for ratio, amp, dec in ((1.0, 1.0, base), (2.0, 0.22, base * .55), (3.0, 0.10, base * .4),
                            (4.07, 0.16 * bright, base * .28), (6.27, 0.10 * bright, base * .16),
                            (9.1, 0.05 * bright, base * .08)):
        if f * ratio > 15000:
            continue
        s += amp * np.sin(2 * np.pi * f * ratio * t + rng.uniform(0, 6.28)) * np.exp(-t * 3.2 / dec)
    # a very small beating between two teeth tuned alike
    s += 0.35 * np.sin(2 * np.pi * f * 1.0016 * t) * np.exp(-t * 3.2 / base)
    pin = rng.normal(0, 1, int(.010 * SR)) * np.exp(-np.arange(int(.010 * SR)) / (.0016 * SR))
    s[:len(pin)] += fft_filter(pin, 2500, 9000) * .30 * bright
    att = int(.0015 * SR)
    s[:att] *= np.linspace(0, 1, att)
    s[-2000:] *= np.linspace(1, 0, 2000)
    s = s / 1.6
    _cache[key] = s
    return s


def bells(strength=1.0, seed=0):
    """One shake of a strap of sleigh bells: a dozen small bells, each with a few high partials, not quite together."""
    key = ('bells', round(strength, 2), seed)
    if key in _cache:
        return _cache[key]
    r = np.random.default_rng(900 + seed)
    t = np.arange(int(.42 * SR)) / SR
    s = np.zeros_like(t)
    for _ in range(16):
        f0 = r.uniform(3300, 6100)
        at = r.exponential(.012)
        i = int(at * SR)
        tt = t[:len(t) - i]
        a = r.uniform(.4, 1)
        for k, g, d in ((1, 1, 13), (1.51, .6, 17), (2.03, .5, 21), (2.62, .3, 28)):
            if f0 * k < 16500:
                s[i:] += a * g * np.sin(2 * np.pi * f0 * k * tt + r.uniform(0, 6.28)) * np.exp(-tt * d * r.uniform(.8, 1.3))
    noise = fft_filter(r.normal(0, 1, len(t)), 5200, 14000) * np.exp(-t * 26)
    s = s / 16 + noise * .28
    s[:60] *= np.linspace(0, 1, 60)
    _cache[key] = s * strength
    return _cache[key]


def reverb(x, seconds=1.9, wet=.20, damp=4200):
    n = int(seconds * SR)
    t = np.arange(n) / SR
    ir = rng.normal(0, 1, n) * np.exp(-t * 6.9 / seconds)
    ir[:int(.012 * SR)] = 0
    ir = fft_filter(ir, 220, damp, 3)
    ir /= np.sqrt(np.sum(ir ** 2))
    m = len(x) + n
    size = 1 << (m - 1).bit_length()
    y = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)[:len(x)]
    return x + y * wet


def master(x, peak=.89, drive=1.15):
    x = x - np.mean(x)
    x = x / (np.max(np.abs(x)) + 1e-9)
    x = np.tanh(x * drive) / np.tanh(drive)
    return x / np.max(np.abs(x)) * peak


# ------------------------------------------------------------------------------------------------ the songs


# ------------------------------------------------------------------------------------------------ sound effects
def sleigh_loop():
    """Four seconds of a team at a trot; the end runs into the start."""
    n = 4 * SR
    out = np.zeros(n + SR)
    step = .25
    for i in range(16):
        g = (1.0, .45, .75, .5)[i % 4]
        add(out, i * step + rng.normal(0, .006), bells(1.0, i % 7), g)
        add(out, i * step + .09 + rng.normal(0, .008), bells(.5, (i + 3) % 7), g * .5)
    out[:SR] += out[n:n + SR]
    out = out[:n]
    wet = reverb(np.concatenate([out, out]), 1.4, .25)[n:2 * n]
    return master(wet, .8)


def present_bells():
    """Six seconds of tiny bells that move in the wind, for a present that lies somewhere near."""
    n = 6 * SR
    out = np.zeros(n + 2 * SR)
    notes = (84, 88, 91, 96, 91, 88, 93, 96, 100, 91)
    for i, (at, m) in enumerate(zip((.10, .62, .80, 1.55, 2.60, 2.78, 3.42, 4.05, 4.20, 5.10), notes)):
        add(out, at + rng.normal(0, .02), musicbox(m, .8), .30 + .12 * (i % 3))
        add(out, at + .02, bells(.35, i % 7), .20)
    out[:2 * SR] += out[n:n + 2 * SR]
    out = out[:n]
    return master(reverb(np.concatenate([out, out]), 1.8, .30)[n:2 * n], .7)


def chime(notes, gap=.09, tail=2.2):
    out = np.zeros(int((len(notes) * gap + tail) * SR))
    for i, nn in enumerate(notes):
        add(out, i * gap, musicbox(midi(nn)), .8 - .03 * i)
    return master(reverb(out, 1.8, .28), .8)


def paper(seconds=.9, seed=1):
    r = np.random.default_rng(seed)
    n = int(seconds * SR)
    out = np.zeros(n)
    t = 0
    while t < seconds - .05:
        d = r.uniform(.004, .03)
        k = int(d * SR)
        s = r.normal(0, 1, k) * np.exp(-np.linspace(0, 5, k)) * r.uniform(.15, 1)
        add(out, t, s)
        t += r.exponential(.011)
    out = fft_filter(out, 1400, 9500)
    env = np.interp(np.linspace(0, 1, n), [0, .1, .35, .5, .75, 1], [.2, 1, .5, .95, .6, 0])
    return out * env


def present_open():
    p = paper(.95, 5)
    p = p / np.max(np.abs(p)) * .8
    c = chime(['G5', 'C6', 'E6', 'G6', 'C7'], .065, 1.7)
    out = np.zeros(int(3.0 * SR))
    add(out, 0, p)
    add(out, .55, c, .55)
    return master(out, .85)


def snow_hit():
    n = int(.42 * SR)
    t = np.arange(n) / SR
    thud = np.sin(2 * np.pi * (95 * t - 60 * t ** 2)) * np.exp(-t * 26)
    grain = fft_filter(rng.normal(0, 1, n), 700, 5200) * np.exp(-t * 17) * (.55 + .45 * np.repeat(rng.uniform(0, 1, n // 90 + 1), 90)[:n])
    s = thud * .8 + grain * .55
    s[:80] *= np.linspace(0, 1, 80)
    return master(s, .8)


def snow_step(seed):
    r = np.random.default_rng(300 + seed)
    n = int(.34 * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for start, amp in ((0, 1.0), (.085 + r.uniform(0, .02), .7)):
        k = 0
        while k < 46:
            at = start + r.gamma(1.6, .018)
            d = int(r.uniform(.002, .007) * SR)
            add(out, at, r.normal(0, 1, d) * np.exp(-np.linspace(0, 4, d)), amp * r.uniform(.2, 1))
            k += 1
    out = fft_filter(out, 420, 4200) + .25 * fft_filter(r.normal(0, 1, n) * np.exp(-t * 14), 80, 420)
    out[-600:] *= np.linspace(1, 0, 600)
    return master(out, .55)


def rocket():
    n = int(1.7 * SR)
    t = np.arange(n) / SR
    f = 520 + 1500 * (t / 1.7) ** .8
    whistle = np.sin(2 * np.pi * np.cumsum(f * (1 + .012 * np.sin(2 * np.pi * 17 * t))) / SR) * .35
    hiss = fft_filter(rng.normal(0, 1, n), 1500, 9000) * .5
    env = np.interp(t, [0, .06, .9, 1.55, 1.7], [0, 1, .7, .3, 0])
    return master((whistle + hiss) * env, .6)


def bang(seed, size=1.0, crackle=False):
    r = np.random.default_rng(70 + seed)
    n = int((3.2 if crackle else 2.4) * SR)
    t = np.arange(n) / SR
    boom = np.sin(2 * np.pi * (58 * t + 26 * (1 - np.exp(-t * 9)) / 9 * 9 * .3)) * np.exp(-t * 4.5) * 1.1
    crack = fft_filter(r.normal(0, 1, n), 90, 2600 / size) * np.exp(-t * 9)
    tail = fft_filter(r.normal(0, 1, n), 60, 700) * np.exp(-t * 2.1) * .5
    out = boom * size + crack * 1.2 + tail
    if crackle:
        for _ in range(170):
            at = .35 + r.gamma(2.2, .33)
            d = int(r.uniform(.001, .004) * SR)
            add(out, at, r.normal(0, 1, d) * np.exp(-np.linspace(0, 5, d)), r.uniform(.12, .5))
    out[:30] *= np.linspace(0, 1, 30)
    out = reverb(out, 2.6, .5, 1800)
    out[-SR // 3:] *= np.linspace(1, 0, SR // 3)
    return master(out, .92, 1.8)


def church_bell(f0, dur=6.0):
    t = np.arange(int(dur * SR)) / SR
    s = np.zeros_like(t)
    for k, a, d in ((.5, .55, .45), (1, 1, .75), (1.183, .75, 1.0), (1.506, .5, 1.3), (2, .85, 1.5), (2.514, .35, 2.2), (2.662, .35, 2.4),
                    (3.011, .3, 3.0), (4.166, .22, 4.2), (5.43, .14, 5.5), (6.79, .08, 7)):
        s += a * np.sin(2 * np.pi * f0 * k * t + rng.uniform(0, 6.28)) * np.exp(-t * d)
        s += a * .5 * np.sin(2 * np.pi * f0 * k * 1.0013 * t) * np.exp(-t * d)
    k = int(.02 * SR)
    s[:k] += fft_filter(rng.normal(0, 1, k), 600, 4000) * np.linspace(1, 0, k) * .8
    return s


def midnight():
    out = np.zeros(int(15 * SR))
    b1, b2, b3 = church_bell(196), church_bell(247), church_bell(294)
    for i in range(6):
        add(out, i * 1.75, b1, .9)
        add(out, i * 1.75 + .62, b2, .62)
        add(out, i * 1.75 + 1.2, b3, .5)
    out[-3 * SR:] *= np.linspace(1, 0, 3 * SR)
    return master(reverb(out, 3.0, .3, 3000), .85)


def tick():
    n = int(.25 * SR)
    t = np.arange(n) / SR
    s = np.sin(2 * np.pi * 1850 * t) * np.exp(-t * 90) + .6 * np.sin(2 * np.pi * 920 * t) * np.exp(-t * 55)
    return master(reverb(s, .6, .15), .6)


def whoosh():
    n = int(2.6 * SR)
    t = np.arange(n) / SR
    x = rng.normal(0, 1, n)
    lo, hi = fft_filter(x, 120, 700), fft_filter(x, 700, 3200)
    e = np.exp(-((t - 1.25) / .5) ** 2)
    return master(lo * e + hi * e ** 2 * .8, .7)


SFX = {
    'sleigh_loop': sleigh_loop, 'present_bells': present_bells, 'present_open': present_open, 'snow_hit': snow_hit, 'rocket': rocket,
    'bang_1': lambda: bang(1), 'bang_2': lambda: bang(2, .8, True), 'bang_3': lambda: bang(3, 1.25),
    'midnight': midnight, 'tick': tick, 'whoosh': whoosh,
    'door_open': lambda: chime(['C6', 'G6', 'E6', 'C7'], .075, 1.6),
    'welcome': lambda: chime(['G5', 'E6', 'D6', 'C6', 'G5', 'C6', 'E6', 'G6'], .16, 2.4),
    'snow_step_1': lambda: snow_step(1), 'snow_step_2': lambda: snow_step(2),
    'snow_step_3': lambda: snow_step(3), 'snow_step_4': lambda: snow_step(4),
}


def write(path, x):
    x = np.clip(x, -1, 1)
    x = (x * 32767 + rng.uniform(-.5, .5, len(x))).astype('<i2')
    with wave.open(path, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(x.tobytes())


if __name__ == '__main__':
    out = sys.argv[1]
    want = set(sys.argv[2:])
    os.makedirs(out, exist_ok=True)
    for name in SFX:
        if want and name not in want:
            continue
        x = SFX[name]()
        write(os.path.join(out, name + '.wav'), x)
        rms = np.sqrt(np.mean(x ** 2))
        print(f'{name:20s} {len(x) / SR:6.1f} s  peak {np.max(np.abs(x)):.2f}  rms {20 * np.log10(rms):6.1f} dB', flush=True)
