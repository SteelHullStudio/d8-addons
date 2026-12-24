#!/usr/bin/env python3
"""Makes every sound of d8-christmas from nothing: our own arrangements of old songs in the public domain, and the
sound effects. Needs numpy; writes WAV files, run.sh turns them into OGG.

    python carols.py <output folder> [name ...]

A song is a melody and chords in a small notation ("G4:1.5" = the note G4 for one and a half beats, "-" = a rest).
The band: a music box (lead and broken chords), a warm choir pad, a soft plucked bass, sleigh bells.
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


def chord(name):
    root = name[:2] if len(name) > 1 and name[1] in '#b' else name[:1]
    kind = name[len(root):]
    steps = {'': (0, 4, 7), 'm': (0, 3, 7), '7': (0, 4, 7, 10), 'm7': (0, 3, 7, 10), 'maj7': (0, 4, 7, 11),
             'dim': (0, 3, 6), 'sus4': (0, 5, 7)}[kind]
    r = midi(root + '3') % 12
    return r, steps


def parse(text):
    out, t = [], 0.0
    for tok in text.replace('|', ' ').split():
        n, d = tok.split(':')
        d = float(d)
        if n != '-':
            out.append((t, d, midi(n)))
        t += d
    return out, t


def parse_chords(text):
    out, t = [], 0.0
    for tok in text.replace('|', ' ').split():
        n, d = tok.split(':')
        out.append((t, float(d), n))
        t += float(d)
    return out, t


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


def bass(m):
    key = ('bass', m)
    if key in _cache:
        return _cache[key]
    f = hz(m)
    t = np.arange(int(1.8 * SR)) / SR
    s = sum(a * np.sin(2 * np.pi * f * k * t) * np.exp(-t * d) for k, a, d in ((1, 1, 2.2), (2, .45, 3.4), (3, .2, 5), (4, .08, 7)))
    s[:300] *= np.linspace(0, 1, 300)
    s[-2000:] *= np.linspace(1, 0, 2000)
    _cache[key] = s * .8
    return _cache[key]


def pad(m, dur):
    """A soft choir on "oo": a few slightly detuned voices with vibrato, few overtones, slow in and out."""
    n = int((dur + .9) * SR)
    t = np.arange(n) / SR
    f = hz(m)
    s = np.zeros(n)
    for v in range(4):
        det = 1 + (v - 1.5) * .0022 + rng.normal(0, .0004)
        vib = .0035 * np.sin(2 * np.pi * (4.6 + .35 * v) * t + rng.uniform(0, 6.28)) * np.clip(t / .8, 0, 1)
        ph = 2 * np.pi * np.cumsum(f * det * (1 + vib)) / SR + rng.uniform(0, 6.28)
        for k, a in ((1, 1.0), (2, .34), (3, .13), (4, .05), (5, .02)):
            fk = f * k
            form = 1.0 / (1 + (fk / 900.0) ** 2.2) + .10 * np.exp(-((fk - 2700) / 500) ** 2)
            s += a * form * np.sin(ph * k)
    a, r = int(min(.45, dur * .4) * SR), int(.85 * SR)
    env = np.ones(n)
    env[:a] = np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    env[-r:] *= np.cos(np.linspace(0, np.pi / 2, r)) ** 2
    return s * env * .12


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
SONGS = {
    'silent_night': dict(key=0, bpm=88, meter=3, style='waltz', verses=('box', 'full'), melody='''
        G4:1.5 A4:.5 G4:1 | E4:3 | G4:1.5 A4:.5 G4:1 | E4:3 | D5:2 D5:1 | B4:3 | C5:2 C5:1 | G4:3 |
        A4:2 A4:1 | C5:1.5 B4:.5 A4:1 | G4:1.5 A4:.5 G4:1 | E4:3 | A4:2 A4:1 | C5:1.5 B4:.5 A4:1 | G4:1.5 A4:.5 G4:1 | E4:3 |
        D5:2 D5:1 | F5:1.5 D5:.5 B4:1 | C5:3 | E5:3 | C5:1.5 G4:.5 E4:1 | G4:1.5 F4:.5 D4:1 | C4:3 | -:3''',
        chords='''C:3 C:3 C:3 C:3 G:3 G7:3 C:3 C:3 F:3 F:3 C:3 C:3 F:3 F:3 C:3 C:3 G7:3 G7:3 C:3 C:3 C:3 G7:3 C:3 C:3'''),

    'jingle_bells': dict(key=5, bpm=176, meter=4, style='march', bells=True, verses=('box', 'full'), melody='''
        G4:1 E5:1 D5:1 C5:1 | G4:3 G4:.5 G4:.5 | G4:1 E5:1 D5:1 C5:1 | A4:4 | A4:1 F5:1 E5:1 D5:1 | B4:4 | G5:1 G5:1 F5:1 D5:1 | E5:4 |
        G4:1 E5:1 D5:1 C5:1 | G4:4 | G4:1 E5:1 D5:1 C5:1 | A4:3 A4:1 | A4:1 F5:1 E5:1 D5:1 | G5:1 G5:1 G5:1 G5:1 | A5:1 G5:1 F5:1 D5:1 | C5:2 G5:2 |
        E5:1 E5:1 E5:2 | E5:1 E5:1 E5:2 | E5:1 G5:1 C5:1.5 D5:.5 | E5:4 | F5:1 F5:1 F5:1.5 F5:.5 | F5:1 E5:1 E5:1 E5:.5 E5:.5 | E5:1 D5:1 D5:1 E5:1 | D5:2 G5:2 |
        E5:1 E5:1 E5:2 | E5:1 E5:1 E5:2 | E5:1 G5:1 C5:1.5 D5:.5 | E5:4 | F5:1 F5:1 F5:1.5 F5:.5 | F5:1 E5:1 E5:1 E5:.5 E5:.5 | G5:1 G5:1 F5:1 D5:1 | C5:4''',
        chords='''C:4 C:4 C:4 F:4 F:4 G7:4 G7:4 C:4 C:4 C:4 C:4 F:4 F:4 G7:4 G7:4 C:2 G7:2
        C:4 C:4 C:4 C:4 F:4 C:4 D7:4 G7:4 C:4 C:4 C:4 C:4 F:4 C:4 G7:4 C:4'''),

    'deck_the_halls': dict(key=5, bpm=164, meter=4, style='march', bells=True, verses=('box', 'full'), melody='''
        G5:1.5 F5:.5 E5:1 D5:1 | C5:1 D5:1 E5:1 C5:1 | D5:.5 E5:.5 F5:.5 D5:.5 E5:1.5 D5:.5 | C5:1 B4:1 C5:2 |
        G5:1.5 F5:.5 E5:1 D5:1 | C5:1 D5:1 E5:1 C5:1 | D5:.5 E5:.5 F5:.5 D5:.5 E5:1.5 D5:.5 | C5:1 B4:1 C5:2 |
        D5:1.5 E5:.5 F5:1 D5:1 | E5:1.5 F5:.5 G5:1 D5:1 | E5:.5 F#5:.5 G5:1 A5:.5 B5:.5 C6:1 | B5:1 A5:1 G5:2 |
        G5:1.5 F5:.5 E5:1 D5:1 | C5:1 D5:1 E5:1 C5:1 | A5:.5 A5:.5 A5:.5 A5:.5 G5:1.5 F5:.5 | E5:1 D5:1 C5:2''',
        chords='''C:4 C:4 G7:2 C:2 G7:2 C:2 C:4 C:4 G7:2 C:2 G7:2 C:2 G7:4 C:2 G:2 C:2 D7:2 G:4 C:4 C:4 F:2 C:2 G7:2 C:2'''),

    'o_tannenbaum': dict(key=0, bpm=96, meter=3, pickup=1, style='waltz', verses=('box', 'full'), melody='''
        C4:1 | F4:.75 F4:.25 F4:1.5 G4:.5 | A4:.75 A4:.25 A4:1.5 A4:.5 | G4:.5 A4:.5 Bb4:1 E4:1 | G4:1 F4:1 C4:1 |
        F4:.75 F4:.25 F4:1.5 G4:.5 | A4:.75 A4:.25 A4:1.5 A4:.5 | G4:.5 A4:.5 Bb4:1 E4:1 | G4:1 F4:1 -:.5 C5:.5 |
        C5:.5 A4:.5 D5:1.5 C5:.5 | C5:.75 Bb4:.25 Bb4:1.5 Bb4:.5 | Bb4:.5 G4:.5 C5:1.5 Bb4:.5 | Bb4:.75 A4:.25 A4:1 C4:1 |
        F4:.75 F4:.25 F4:1.5 G4:.5 | A4:.75 A4:.25 A4:1.5 A4:.5 | G4:.5 A4:.5 Bb4:1 E4:1 | G4:1 F4:1''',
        chords='''F:1 F:3 F:3 C7:3 C7:1 F:2 F:3 F:3 C7:3 C7:1 F:2 F:1 Bb:1 F:1 C7:3 C7:3 C7:1 F:2 F:3 F:3 C7:3 C7:1 F:1'''),

    'we_wish_you': dict(key=0, bpm=168, meter=3, pickup=1, style='waltz', bells=True, verses=('box', 'full'), melody='''
        D4:1 | G4:1 G4:.5 A4:.5 G4:.5 F#4:.5 | E4:1 E4:1 E4:1 | A4:1 A4:.5 B4:.5 A4:.5 G4:.5 | F#4:1 D4:1 D4:1 |
        B4:1 B4:.5 C5:.5 B4:.5 A4:.5 | G4:1 E4:1 D4:.5 D4:.5 | E4:1 A4:1 F#4:1 | G4:2 D4:1 |
        G4:1 G4:1 G4:1 | F#4:2 F#4:1 | G4:1 F#4:1 E4:1 | D4:2 A4:1 | B4:1 A4:1 G4:1 | D5:1 D4:1 D4:.5 D4:.5 | E4:1 A4:1 F#4:1 | G4:2 D4:1 |
        G4:1 G4:.5 A4:.5 G4:.5 F#4:.5 | E4:1 E4:1 E4:1 | A4:1 A4:.5 B4:.5 A4:.5 G4:.5 | F#4:1 D4:1 D4:1 |
        B4:1 B4:.5 C5:.5 B4:.5 A4:.5 | G4:1 E4:1 D4:.5 D4:.5 | E4:1 A4:1 F#4:1 | G4:2''',
        chords='''G:1 G:3 C:3 A7:3 D:3 B7:3 Em:3 Am:1 D7:2 G:3 G:3 D:3 A7:3 D:3 G:3 G:3 Am:1 D7:2 G:3
        G:3 C:3 A7:3 D:3 B7:3 Em:3 Am:1 D7:2 G:2'''),

    'god_rest_ye': dict(key=0, bpm=132, meter=4, pickup=1, style='march', verses=('box', 'full'), melody='''
        E4:1 | E4:1 B4:1 B4:1 A4:1 | G4:1 F#4:1 E4:1 D4:1 | E4:1 F#4:1 G4:1 A4:1 | B4:3 E4:1 |
        E4:1 B4:1 B4:1 A4:1 | G4:1 F#4:1 E4:1 D4:1 | E4:1 F#4:1 G4:1 A4:1 | B4:3 B4:1 |
        C5:1 A4:1 B4:1 C5:1 | D5:1 E5:1 B4:1 A4:1 | G4:1 E4:1 F#4:1 G4:1 | A4:2 G4:1 A4:1 |
        B4:2 C5:1 B4:1 | B4:1 A4:1 G4:1 F#4:1 | E4:2 G4:.5 F#4:.5 E4:1 | A4:2 G4:1 A4:1 |
        B4:1 C5:1 D5:1 E5:1 | B4:1 A4:1 G4:1 F#4:1 | E4:3''',
        chords='''Em:1 Em:4 C:2 B7:2 C:2 Am:2 B7:4 Em:4 C:2 B7:2 C:2 Am:2 B7:4 Am:4 G:4 Em:4 D:4
        G:4 B7:4 Em:4 D:4 G:4 B7:4 Em:3'''),

    'joy_to_the_world': dict(key=0, bpm=126, meter=4, style='march', verses=('box', 'full'), melody='''
        D5:2 C#5:1.5 B4:.5 | A4:3 G4:1 | F#4:2 E4:2 | D4:3 A4:1 | B4:3 B4:1 | C#5:3 C#5:1 | D5:3 D5:1 |
        D5:1 C#5:1 B4:1 A4:1 | A4:1.5 G4:.5 F#4:1 D5:1 | D5:1 C#5:1 B4:1 A4:1 | A4:1.5 G4:.5 F#4:1 F#4:1 |
        F#4:1 F#4:1 F#4:1 F#4:.5 G4:.5 | A4:3 G4:.5 F#4:.5 | E4:1 E4:1 E4:1 E4:.5 F#4:.5 | G4:3 F#4:.5 E4:.5 |
        D4:1 D5:2 B4:1 | A4:1.5 G4:.5 F#4:1 G4:1 | F#4:2 E4:2 | D4:4''',
        chords='''D:4 D:4 D:2 A7:2 D:4 G:4 A7:4 D:4 D:4 D:4 D:4 D:4 D:4 D:4 A7:4 A7:4 D:2 G:2 D:4 D:2 A7:2 D:4'''),

    'auld_lang_syne': dict(key=0, bpm=92, meter=4, pickup=1, style='waltz', verses=('box', 'full'), melody='''
        C4:1 | F4:1.5 F4:.5 F4:1 A4:1 | G4:1.5 F4:.5 G4:1 A4:1 | F4:1.5 F4:.5 A4:1 C5:1 | D5:3 D5:1 |
        C5:1.5 A4:.5 A4:1 F4:1 | G4:1.5 F4:.5 G4:1 A4:1 | F4:1.5 D4:.5 D4:1 C4:1 | F4:3 D5:1 |
        C5:1.5 A4:.5 A4:1 F4:1 | G4:1.5 F4:.5 G4:1 D5:1 | C5:1.5 A4:.5 A4:1 C5:1 | D5:3 D5:1 |
        C5:1.5 A4:.5 A4:1 F4:1 | G4:1.5 F4:.5 G4:1 A4:1 | F4:1.5 D4:.5 D4:1 C4:1 | F4:3''',
        chords='''F:1 F:4 C7:4 F:4 Bb:4 F:4 C7:4 Dm:2 C7:2 F:4 F:4 C7:4 F:4 Bb:4 F:4 C7:4 Dm:2 C7:2 F:3'''),
}


def render_song(name):
    s = SONGS[name]
    mel, beats = parse(s['melody'])
    ch, cbeats = parse_chords(s['chords'])
    assert abs(beats - cbeats) < 1e-6, f'{name}: melody {beats} beats, chords {cbeats}'
    spb = 60 / s['bpm']
    meter, pick, tr = s['meter'], s.get('pickup', 0), s['key']
    gap = meter * 1.0
    verse = beats + gap
    total = (len(s['verses']) * verse + 2) * spb + 3.5
    out = np.zeros(int(total * SR))
    hum = np.random.default_rng(sum(map(ord, name)))
    for v, kind in enumerate(s['verses']):
        t0 = .25 + v * verse * spb
        full = kind == 'full'
        # the melody: music box; in the second verse also an octave higher, softly
        for at, d, m in mel:
            on_beat = abs((at - pick) % meter) < 1e-6
            g = .92 if on_beat else .78
            j = hum.normal(0, .005)
            add(out, t0 + at * spb + j, musicbox(m + 12 + tr), g * hum.uniform(.94, 1.04))
            if full:
                add(out, t0 + at * spb + j + .004, musicbox(m + 24 + tr, .5), .22)
        for at, d, name_ in ch:
            root, steps = chord(name_)
            tones = [root + tr + st for st in steps]
            # broken chords, one or two notes to a beat
            low = 60 + ((tones[0]) % 12)
            if low > 67:
                low -= 12
            pattern = [low + (st - steps[0]) for st in steps[:3]]
            pattern = [pattern[0], pattern[1], pattern[2], pattern[1]]
            n = int(round(d))
            for b in range(n):
                beat = (at + b - pick) % meter
                if s['style'] == 'waltz':
                    if beat < .5:
                        notes = [(0, pattern[0] - 12, .42)]
                    else:
                        notes = [(0, pattern[1], .26), (0, pattern[2], .26)]
                    if full:
                        notes += [(.5, pattern[(b * 2 + 1) % 4] + 12, .13)]
                else:
                    if beat % 2 < .5:
                        notes = [(0, pattern[0] - 12, .40), (.5, pattern[1], .20)]
                    else:
                        notes = [(0, pattern[2], .28), (.5, pattern[1], .18)]
                for off, m, g in notes:
                    add(out, t0 + (at + b + off) * spb + hum.normal(0, .006), musicbox(m, .6), g * hum.uniform(.9, 1.05))
            if full:
                bm = 36 + (tones[0] % 12)
                if bm < 40:
                    bm += 12
                for b in range(0, n, 2 if s['style'] == 'march' else 3):
                    add(out, t0 + (at + b) * spb, bass(bm), .30)
                for k, st in enumerate(steps[:3]):
                    m = 55 + ((tones[0] + st - 55) % 12)
                    add(out, t0 + at * spb - .10, pad(m, d * spb), .62)
        if s.get('bells') and full:
            for b in range(int(beats)):
                strong = (b - pick) % (2 if meter == 4 else 3) == 0
                add(out, t0 + b * spb, bells(1.0 if strong else .55, b % 5), .15)
                if meter == 4:
                    add(out, t0 + (b + .5) * spb, bells(.4, (b + 2) % 5), .11)
    # the last chord rings out
    end = .25 + (len(s['verses']) * verse - gap) * spb
    root, steps = chord(ch[-1][2])
    for k, st in enumerate((0, *steps[1:3], 12)):
        add(out, end + .06 * k, musicbox(60 + ((root + tr) % 12) + st + (12 if k == 3 else 0), .7), .34)
    out = reverb(out, 2.1, .22)
    out = fft_filter(out, 45, 15500)
    # stop when it has died away
    lvl = np.abs(out)
    last = np.nonzero(lvl > np.max(lvl) * .004)[0][-1]
    out = out[:min(len(out), last + int(.4 * SR))]
    out[-int(.35 * SR):] *= np.linspace(1, 0, int(.35 * SR))
    return master(out)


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
    for name in list(SONGS) + list(SFX):
        if want and name not in want:
            continue
        x = render_song(name) if name in SONGS else SFX[name]()
        write(os.path.join(out, name + '.wav'), x)
        rms = np.sqrt(np.mean(x ** 2))
        print(f'{name:20s} {len(x) / SR:6.1f} s  peak {np.max(np.abs(x)):.2f}  rms {20 * np.log10(rms):6.1f} dB', flush=True)
