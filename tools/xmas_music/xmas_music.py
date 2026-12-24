#!/usr/bin/env python3
"""xmas_music: computes gentle Christmas music for the d8-radio resource.

Every sound is calculated here (bells, sleigh bells, music box, strings, bass, a small room).
The carols are traditional public-domain tunes, written out below by hand as notes and beats.

    python3 xmas_music.py                 render everything, write music.lua and CHECK.md
    python3 xmas_music.py --only snow     render only the pieces whose id contains 'snow'
    python3 xmas_music.py --preview 8     render only the first 8 seconds (quick listening test)

Needs numpy and an ffmpeg with libvorbis (set FFMPEG to its path if it is not on PATH).
MIT License, see the LICENSE file in the repository root.
"""
import argparse
import math
import os
import shutil
import subprocess
import sys
import tempfile

import numpy as np

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
RADIO = os.path.join(REPO, 'resources', 'd8-radio')

# ----------------------------------------------------------------------------------------------
# Notes: 'C4' is note number 60, 'A4' (440 Hz) is 69. 'R' is a rest. 'G4:1.5' lasts 1.5 beats.

LETTERS = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}


def note_number(name):
    if name == 'R':
        return None
    pc, i = LETTERS[name[0]], 1
    while name[i] in '#b':
        pc += 1 if name[i] == '#' else -1
        i += 1
    return pc + 12 * (int(name[i:]) + 1)


def melody(text):
    out = []
    for tok in text.split():
        name, _, beats = tok.partition(':')
        out.append((note_number(name), float(beats) if beats else 1.0))
    return out


QUALITY = {'': (0, 4, 7), 'm': (0, 3, 7), '7': (0, 4, 7, 10), 'm7': (0, 3, 7, 10), 'maj7': (0, 4, 7, 11)}


def chord_notes(name):
    pc, i = LETTERS[name[0]], 1
    while i < len(name) and name[i] in '#b':
        pc += 1 if name[i] == '#' else -1
        i += 1
    return pc % 12, QUALITY[name[i:]]


def chords(text):
    out = []
    for tok in text.split():
        name, _, beats = tok.partition(':')
        out.append((name, float(beats) if beats else 1.0))
    return out


def freq(n):
    return 440.0 * 2.0 ** ((n - 69) / 12.0)


# ----------------------------------------------------------------------------------------------
# Instruments. Each returns a mono numpy array that starts at the note's onset.

def music_box(n, rng, ring=2.4):
    f = freq(n)
    length = int(ring * SR)
    t = np.arange(length) / SR
    scale = (523.0 / f) ** 0.35  # higher tines die away sooner
    y = np.zeros(length)
    for ratio, amp, tau in ((1.0, 1.0, 1.15), (2.0, 0.22, 0.42), (3.0, 0.08, 0.22),
                            (5.93, 0.05, 0.05), (8.6, 0.025, 0.025)):
        fr = f * ratio
        if fr > 16000:
            continue
        y += amp * np.sin(2 * np.pi * fr * t + rng.uniform(0, 6.283)) * np.exp(-t / (tau * scale))
    y *= np.minimum(1.0, t / 0.0025)
    return y * np.clip((ring - t) / 0.25, 0, 1)


# church/tubular bell: hum, prime, tierce, quint, nominal and a few upper partials
BELL_PARTIALS = ((0.5, 0.22, 3.2), (1.0, 1.0, 2.4), (1.19, 0.07, 1.5), (1.5, 0.10, 1.3), (2.0, 0.40, 1.1),
                 (2.51, 0.10, 0.65), (3.0, 0.09, 0.55), (4.07, 0.05, 0.32), (5.32, 0.025, 0.2))


def bell(n, rng, ring=3.5):
    f = freq(n)
    length = int(ring * SR)
    t = np.arange(length) / SR
    y = np.zeros(length)
    for ratio, amp, tau in BELL_PARTIALS:
        fr = f * ratio
        if fr > 15000:
            continue
        beat = 1.0 + rng.uniform(0.0004, 0.0012)  # a slightly uneven bell: slow shimmer
        ph = rng.uniform(0, 6.283)
        y += amp * 0.5 * (np.sin(2 * np.pi * fr * t + ph) + np.sin(2 * np.pi * fr * beat * t + ph)) * np.exp(-t / tau)
    strike = rng.standard_normal(length) * np.exp(-t / 0.004)
    y += 0.25 * np.convolve(strike, np.ones(6) / 6, mode='same')
    y *= np.minimum(1.0, t / 0.001)
    return y * np.clip((ring - t) / 0.4, 0, 1)


def sleigh(rng):
    length = int(0.32 * SR)
    t = np.arange(length) / SR
    y = np.zeros(length)
    for _ in range(7):
        off = int(rng.uniform(0, 0.03) * SR)
        f0 = rng.uniform(3800, 7600)
        tau = rng.uniform(0.025, 0.08)
        tt = t[:length - off]
        j = np.zeros(len(tt))
        for ratio, amp in ((1.0, 1.0), (1.48, 0.55), (2.12, 0.3)):
            if f0 * ratio < 19000:
                j += amp * np.sin(2 * np.pi * f0 * ratio * tt + rng.uniform(0, 6.283))
        y[off:] += j * np.exp(-tt / tau) * np.minimum(1.0, tt / 0.0008)
    noise = np.diff(rng.standard_normal(length + 1))
    y += 0.5 * noise * np.exp(-t / 0.018)
    return y / 7.0


def saw(f, length, rng):
    """Band-limited saw (polyBLEP) with a slow, gentle vibrato."""
    t = np.arange(length) / SR
    inst = f * (1.0 + 0.0022 * np.sin(2 * np.pi * rng.uniform(4.6, 5.6) * t + rng.uniform(0, 6.283))
                * np.minimum(1.0, t / 1.0))
    dt = inst / SR
    phase = (rng.random() + np.cumsum(dt)) % 1.0
    y = 2.0 * phase - 1.0
    m = phase < dt
    x = phase[m] / dt[m]
    y[m] -= x + x - x * x - 1.0
    m = phase > 1.0 - dt
    x = (phase[m] - 1.0) / dt[m]
    y[m] -= x * x + x + x + 1.0
    return y


def string_voice(n, dur, rng, attack=0.45, release=0.8, detune=0.0):
    length = int((dur + release) * SR)
    t = np.arange(length) / SR
    y = saw(freq(n) * 2.0 ** (detune / 1200.0), length, rng)
    a = np.where(t < attack, 0.5 - 0.5 * np.cos(np.pi * np.minimum(t, attack) / attack), 1.0)
    r = np.where(t > dur, np.cos(0.5 * np.pi * np.clip((t - dur) / release, 0, 1)), 1.0)
    return y * a * r


def bass(n, dur, rng):
    f = freq(n)
    release = 0.25
    length = int((dur + release) * SR)
    t = np.arange(length) / SR
    ph = rng.uniform(0, 6.283)
    y = np.sin(2 * np.pi * f * t + ph) + 0.25 * np.sin(4 * np.pi * f * t + ph) + 0.06 * np.sin(6 * np.pi * f * t)
    e = np.minimum(1.0, t / 0.03) * (0.55 + 0.45 * np.exp(-t / 0.6))
    e *= np.where(t > dur, np.cos(0.5 * np.pi * np.clip((t - dur) / release, 0, 1)), 1.0)
    return y * e


# ----------------------------------------------------------------------------------------------
# Signal helpers

def fft_filter(x, gain_of_freq):
    n = x.shape[-1]
    spec = np.fft.rfft(x, axis=-1)
    spec *= gain_of_freq(np.fft.rfftfreq(n, 1.0 / SR))
    return np.fft.irfft(spec, n=n, axis=-1)


def lowpass_gain(fc, order=2):
    return lambda f: 1.0 / np.sqrt(1.0 + (f / fc) ** (2 * order))


def highpass_gain(fc, order=2):
    return lambda f: 1.0 / np.sqrt(1.0 + (fc / np.maximum(f, 1e-3)) ** (2 * order))


def comb(x, d, g):
    """Feedback comb y[n] = x[n] + g*y[n-d], computed a delay-length block at a time."""
    y = x.copy()
    for i in range(d, len(y), d):
        j = min(i + d, len(y))
        y[i:j] += g * y[i - d:j - d]
    return y


def allpass(x, d, g):
    y = np.empty_like(x)
    y[:d] = -g * x[:d]
    for i in range(d, len(y), d):
        j = min(i + d, len(y))
        y[i:j] = -g * x[i:j] + x[i - d:j - d] + g * y[i - d:j - d]
    return y


def room(st, wet=0.2, rt=1.7):
    """A small warm room: a few early reflections and a light Schroeder reverb."""
    send = fft_filter(st, lambda f: lowpass_gain(3500)(f) * highpass_gain(180)(f))
    out = st.copy()
    taps = ((0.0113, 0.30, 1), (0.0171, 0.24, 0), (0.0237, 0.18, 1), (0.0307, 0.13, 0), (0.0389, 0.09, 1))
    for delay, g, ch in taps:
        d = int(delay * SR)
        out[ch, d:] += wet * 1.2 * g * send[1 - ch, :-d]
    combs = ((0.0297, 0.0371, 0.0411, 0.0437), (0.0305, 0.0363, 0.0403, 0.0449))
    for ch in range(2):
        acc = np.zeros(st.shape[1])
        for delay in combs[ch]:
            acc += comb(send[ch], int(delay * SR), 10.0 ** (-3.0 * delay / rt))
        acc = allpass(acc, int(0.0050 * SR), 0.7)
        acc = allpass(acc, int(0.0017 * SR), 0.7)
        pre = int(0.012 * SR)
        out[ch, pre:] += wet * 0.25 * acc[:-pre]
    return out


def biquad_mag(b, a, f):
    z = np.exp(-1j * 2 * np.pi * f / SR)
    return np.abs((b[0] + b[1] * z + b[2] * z * z) / (a[0] + a[1] * z + a[2] * z * z))


def k_weight(f):
    # BS.1770 pre-filter (high shelf +4 dB near 1.7 kHz) and RLB high-pass (38 Hz)
    w, q, A = 2 * np.pi * 1681.97 / SR, 0.7072, 10 ** (3.99984 / 40)
    al, c, sa = math.sin(w) / (2 * q), math.cos(w), math.sqrt(A)
    b = (A * ((A + 1) + (A - 1) * c + 2 * sa * al), -2 * A * ((A - 1) + (A + 1) * c), A * ((A + 1) + (A - 1) * c - 2 * sa * al))
    a = ((A + 1) - (A - 1) * c + 2 * sa * al, 2 * ((A - 1) - (A + 1) * c), (A + 1) - (A - 1) * c - 2 * sa * al)
    h1 = biquad_mag(b, a, f)
    w, q = 2 * np.pi * 38.135 / SR, 0.5003
    al, c = math.sin(w) / (2 * q), math.cos(w)
    h2 = biquad_mag(((1 + c) / 2, -(1 + c), (1 + c) / 2), (1 + al, -2 * c, 1 - al), f)
    return h1 * h2


def loudness(st):
    """Integrated loudness in LUFS (K-weighted, 400 ms blocks, absolute and relative gates)."""
    k = fft_filter(st, k_weight)
    block, hop = int(0.4 * SR), int(0.1 * SR)
    if k.shape[1] < block:
        k = np.pad(k, ((0, 0), (0, block - k.shape[1])))
    sq = np.cumsum(np.pad((k ** 2).sum(axis=0), (1, 0)))
    starts = np.arange(0, k.shape[1] - block + 1, hop)
    z = (sq[starts + block] - sq[starts]) / block
    z = z[-0.691 + 10 * np.log10(np.maximum(z, 1e-12)) > -70]
    if len(z) == 0:
        return -99.0
    rel = -0.691 + 10 * np.log10(z.mean()) - 10
    z = z[-0.691 + 10 * np.log10(z) > rel]
    return -0.691 + 10 * np.log10(z.mean())


def limit(st, ceiling_db=-2.0):
    ceiling = 10 ** (ceiling_db / 20)
    a = np.abs(st).max(axis=0)
    blk = 128
    nb = -(-len(a) // blk)
    a = np.pad(a, (0, nb * blk - len(a)))
    g = np.minimum(1.0, ceiling / np.maximum(a.reshape(nb, blk).max(axis=1), 1e-9))
    spread = g.copy()
    for s in (1, 2, 3):
        spread[s:] = np.minimum(spread[s:], g[:-s])
        spread[:-s] = np.minimum(spread[:-s], g[s:])
    g = spread
    rel = math.exp(-blk / (0.15 * SR))
    for i in range(1, nb):  # slow release, instant attack
        g[i] = min(g[i], 1.0 - (1.0 - g[i - 1]) * rel)
    centers = np.arange(nb) * blk + blk / 2
    gain = np.interp(np.arange(st.shape[1]), centers, g)
    return np.clip(st * gain, -ceiling, ceiling)


def db(x):
    return 20 * math.log10(max(x, 1e-12))


# ----------------------------------------------------------------------------------------------
# A mix: instruments placed in time, then strings filtered, the room added and the ends faded

class Mix:
    def __init__(self, seconds, seed):
        self.n = int(seconds * SR) + SR
        self.dry = np.zeros((2, self.n))
        self.pad = np.zeros((2, self.n))
        self.rng = np.random.default_rng(seed)

    def add(self, mono, at, gain, pan, bus=None):
        bus = self.dry if bus is None else bus
        s = int(at * SR)
        if s >= self.n:
            return
        mono = mono[:self.n - s]
        left, right = math.cos((pan + 1) * math.pi / 4), math.sin((pan + 1) * math.pi / 4)
        bus[0, s:s + len(mono)] += gain * left * mono
        bus[1, s:s + len(mono)] += gain * right * mono

    def box(self, n, at, gain=0.30, pan=-0.12):
        self.add(music_box(n, self.rng), at, gain, pan)

    def bell(self, n, at, gain=0.22, pan=0.15, ring=3.5):
        self.add(bell(n, self.rng, ring), at, gain, pan)

    def sleigh(self, at, gain=0.05, pan=0.35):
        self.add(sleigh(self.rng), at + self.rng.uniform(-0.004, 0.004), gain, pan + self.rng.uniform(-0.1, 0.1))

    def strings(self, notes, at, dur, gain=0.05, attack=0.45, release=0.8):
        for n in notes:
            for detune, pan in ((-7, -0.55), (0.0, 0.0), (7, 0.55)):
                self.add(string_voice(n, dur, self.rng, attack, release, detune + self.rng.uniform(-1.5, 1.5)),
                         at, gain, pan, self.pad)

    def bass(self, n, at, dur, gain=0.16):
        self.add(bass(n, dur, self.rng), at, gain, 0.0)

    def finish(self, length, fade_out, wet=0.2):
        pad = fft_filter(self.pad, lambda f: lowpass_gain(1700, 2)(f) * highpass_gain(90)(f))
        st = room(self.dry + pad, wet=wet)
        n = int(length * SR)
        st = st[:, :n]
        t = np.arange(n) / SR
        fade = np.ones(n)
        head = t < 0.010
        fade[head] = 0.5 - 0.5 * np.cos(np.pi * t[head] / 0.010)
        tail = t > length - fade_out
        fade[tail] = 0.5 + 0.5 * np.cos(np.pi * (t[tail] - (length - fade_out)) / fade_out)
        st *= fade
        st[:, 0] = 0.0
        st[:, -1] = 0.0
        return st


def voice_chord(name, low=55):
    root, q = chord_notes(name)
    return sorted(low + (((root + iv) % 12 - low) % 12) for iv in q)


def bass_note(name, fifth=False, low=40):
    root, _ = chord_notes(name)
    pc = (root + (7 if fifth else 0)) % 12
    return low + ((pc - low) % 12)


# ----------------------------------------------------------------------------------------------
# The carols (traditional, public domain)

SONGS = []

SONGS.append(dict(
    id='good-king-wenceslas', title='Good King Wenceslas', bpm=100, meter=4, pickup=0, key='G', wet=0.2,
    sections={
        'a': (melody('''
            G4 G4 G4 A4  G4 G4 D4:2  E4 D4 E4 F#4  G4:2 G4:2
            G4 G4 G4 A4  G4 G4 D4:2  E4 D4 E4 F#4  G4:2 G4:2
            D5 C5 B4 A4  B4 A4 G4:2  E4 D4 E4 F#4  G4:2 G4:2
            D4 D4 E4 F#4  G4 G4 A4:2  D5 C5 B4 A4  G4:2 C5:2  G4:4'''),
            chords('G:4 G:2 D:2 C:2 D:2 G:4 G:4 G:2 D:2 C:2 D:2 G:4 '
                   'G:2 D:2 G:4 C:2 D:2 G:4 G:2 D:2 G:2 D:2 G:2 D:2 Em:2 C:2 G:4')),
    },
    form=[('a', dict(lead='box', strings=0.8, bass=0.7, chimes=True)),
          ('a', dict(lead='both', strings=1.0, bass=1.0, sleigh=1))],
))

SONGS.append(dict(
    id='o-come-all-ye-faithful', title='O Come All Ye Faithful', bpm=96, meter=4, pickup=1, key='G', wet=0.24,
    sections={
        'a': (melody('''
            G4  G4:2 D4 G4  A4:2 D4:2  B4 A4 B4 C5  B4:2 A4 G4
            G4:2 F#4 E4  F#4 G4 A4 B4  F#4:2 E4:1.5 D4:.5  D4:4
            D5:2 C5 B4  C5:2 B4:2  A4 B4 G4 A4  F#4:1.5 E4:.5 D4 G4
            G4 F#4 G4 A4  G4:2 D4 B4  B4 A4 B4 C5  B4:2 A4 B4
            C5 B4 A4 G4  F#4:2 G4 C5  B4:2 A4:1.5 G4:.5  G4:3'''),
            chords('G:1 G:2 D:2 D:4 G:2 C:2 G:2 D:2 Em:4 D:2 G:2 D:2 A7:2 D:4 '
                   'G:4 C:2 G:2 D:2 Em:2 D:4 G:2 D:2 G:4 G:2 C:2 G:2 D:2 C:2 G:2 D:2 C:2 G:2 D:2 G:3')),
    },
    form=[('a', dict(lead='box', strings=0.8, bass=0.7)),
          ('a', dict(lead='bell', strings=1.0, bass=1.0, chimes=True))],
))

SONGS.append(dict(
    id='first-noel', title='The First Noel', bpm=96, meter=3, pickup=1, key='D', wet=0.24,
    sections={
        'a': (melody('''
            F#4:.5 E4:.5  D4:1.5 E4:.5 F#4:.5 G4:.5  A4:2 B4:.5 C#5:.5  D5 C#5 B4  A4:2 B4:.5 C#5:.5
            D5 C#5 B4  A4 B4 C#5  D5 A4 G4  F#4:2 F#4:.5 E4:.5
            D4:1.5 E4:.5 F#4:.5 G4:.5  A4:2 B4:.5 C#5:.5  D5 C#5 B4  A4:2 B4:.5 C#5:.5
            D5 C#5 B4  A4 B4 C#5  D5 A4 G4  F#4:2 F#4:.5 E4:.5
            D4:1.5 E4:.5 F#4:.5 G4:.5  A4:2 D5:.5 C#5:.5  B4:2 B4  A4:2 B4:.5 C#5:.5
            D5 C#5 B4  A4 B4 C#5  D5 A4 G4  F#4:2'''),
            chords('D:1 D:3 D:3 G:3 D:3 G:3 A:3 D:2 A:1 D:3 '
                   'D:3 D:3 G:3 D:3 G:3 A:3 D:2 A:1 D:3 '
                   'D:3 D:3 G:3 D:3 G:3 A:3 D:2 A:1 D:2')),
    },
    form=[('a', dict(lead='box', strings=0.8, bass=0.6)),
          ('a', dict(lead='both', strings=1.0, bass=0.9, chimes=True))],
))

SONGS.append(dict(
    id='angels-we-have-heard', title='Angels We Have Heard on High', bpm=100, meter=4, pickup=0, key='G', wet=0.24,
    sections={
        'a': (melody('''
            B4 B4 B4 D5  D5:1.5 C5:.5 B4:2  B4 A4 B4 D5  B4:1.5 A4:.5 G4:2
            B4 B4 B4 D5  D5:1.5 C5:.5 B4:2  B4 A4 B4 D5  B4:1.5 A4:.5 G4:2
            D5:2 E5:.5 D5:.5 C5:.5 B4:.5  C5:2 D5:.5 C5:.5 B4:.5 A4:.5
            B4:2 C5:.5 B4:.5 A4:.5 G4:.5  A4:1.5 D4:.5 D4:2  G4 A4 B4 C5  B4:2 A4:2
            D5:2 E5:.5 D5:.5 C5:.5 B4:.5  C5:2 D5:.5 C5:.5 B4:.5 A4:.5
            B4:2 C5:.5 B4:.5 A4:.5 G4:.5  A4:1.5 D4:.5 D4:2  G4 A4 B4 C5  A4:2 G4:2'''),
            chords('G:4 D:2 G:2 G:4 D:2 G:2 G:4 D:2 G:2 G:4 D:2 G:2 '
                   'G:4 C:4 G:4 D:4 G:2 C:2 G:2 D:2 G:4 C:4 G:4 D:4 G:2 C:2 D:2 G:2')),
    },
    form=[('a', dict(lead='box', strings=0.8, bass=0.7)),
          ('a', dict(lead='both', strings=1.0, bass=1.0, chimes=True))],
))


def render_song(song, preview=None):
    spb = 60.0 / song['bpm']
    meter = song['meter']
    seed = sum(ord(c) for c in song['id'])
    lead_in = 0.04
    intro_beats = meter - song['pickup'] if song['pickup'] else meter
    total_beats = intro_beats
    for name, _ in song['form']:
        mel, ch = song['sections'][name]
        mb, cb = sum(d for _, d in mel), sum(d for _, d in ch)
        assert abs(mb - cb) < 1e-6, (song['id'], name, mb, cb)
        total_beats += mb
    outro_beats = meter * 2
    tail = 3.5
    length = lead_in + (total_beats + outro_beats) * spb + tail
    mix = Mix(length, seed)
    tonic = song['key']
    top = voice_chord(tonic, 60)

    def downbeat(beat):
        return abs((beat - intro_beats + song['pickup']) % meter) < 1e-6

    # intro: the tonic chord swells in, a music box arpeggio climbs over it
    mix.strings(voice_chord(tonic), lead_in, intro_beats * spb + 0.2, gain=0.04, attack=0.6)
    arp = [n + 12 for n in top] + [top[0] + 24]
    step = intro_beats * spb / len(arp)
    for i, n in enumerate(arp):
        mix.box(n, lead_in + i * step, gain=0.18)
    mix.bell(top[0], lead_in, gain=0.10, pan=0.25)

    beat = intro_beats
    for name, opt in song['form']:
        mel, ch = song['sections'][name]
        start = beat
        for n, d in mel:
            if n is not None:
                at = lead_in + beat * spb
                accent = 1.0 if downbeat(beat) else 0.85
                if opt['lead'] in ('box', 'both'):
                    mix.box(n + 12, at, gain=(0.30 if opt['lead'] == 'box' else 0.22) * accent)
                if opt['lead'] in ('bell', 'both'):
                    mix.bell(n, at, gain=(0.24 if opt['lead'] == 'bell' else 0.16) * accent,
                             ring=min(3.5, d * spb + 1.6))
            beat += d
        b = start
        for cname, d in ch:
            at = lead_in + b * spb
            mix.strings(voice_chord(cname), at, d * spb, gain=0.045 * opt.get('strings', 1.0))
            if opt.get('bass'):
                stepb = 2 if meter == 4 else 3
                k = 0
                while k < d - 1e-6:
                    seg = min(stepb, d - k)
                    mix.bass(bass_note(cname, fifth=(k > 0)), at + k * spb, seg * spb * 0.92, gain=0.15 * opt['bass'])
                    k += seg
            if opt.get('chimes') and downbeat(b):
                mix.bell(bass_note(cname, low=60) + 12, at, gain=0.045, pan=-0.35, ring=2.5)
            b += d
        if opt.get('sleigh'):
            per = opt['sleigh']
            k = start
            while k < beat - 1e-6:
                phase = (k - intro_beats + song['pickup']) % meter
                strong = abs(phase - round(phase)) < 1e-6 and int(round(phase)) % 2 == 1
                mix.sleigh(lead_in + k * spb, gain=0.045 if strong else 0.03)
                k += 1.0 / per

    # outro: the tonic chord held, a low bell and a music box note on top
    at = lead_in + beat * spb
    mix.strings(voice_chord(tonic), at, outro_beats * spb, gain=0.045, release=1.6)
    mix.bass(bass_note(tonic), at, outro_beats * spb, gain=0.12)
    mix.bell(top[0], at, gain=0.14, pan=0.1, ring=5.0)
    mix.box(top[0] + 24, at + spb, gain=0.16)

    if preview:
        length = min(length, preview)
    return mix.finish(length, fade_out=min(3.0, length / 3), wet=song['wet'])


# ----------------------------------------------------------------------------------------------
# Jingles: short station cues made from the same instruments

def jingle_welcome(m):
    m.strings([55, 60, 64], 0.05, 2.2, gain=0.05, attack=0.3)
    for i, n in enumerate((72, 76, 79, 84)):
        m.box(n, 0.05 + i * 0.22, gain=0.3)
    m.bell(72, 0.05 + 0.88, gain=0.2)
    for i in range(6):
        m.sleigh(0.05 + i * 0.22, gain=0.035)
    return 3.6


def jingle_present(m):
    for i, n in enumerate((79, 84, 88, 91, 96)):
        m.box(n, 0.05 + i * 0.12, gain=0.27, pan=-0.4 + 0.2 * i)
    m.bell(84, 0.7, gain=0.22)
    m.strings([60, 64, 67, 72], 0.6, 1.0, gain=0.04, attack=0.15)
    for i in range(4):
        m.sleigh(0.05 + i * 0.12, gain=0.03)
    return 2.8


def jingle_sleigh(m):
    for i in range(16):
        m.sleigh(0.05 + i * 0.125, gain=0.02 + 0.004 * i, pan=-0.6 + 0.08 * i)
    for i, n in enumerate((79, 76, 72, 79)):
        m.bell(n, 0.3 + i * 0.4, gain=0.17, pan=-0.3 + 0.2 * i, ring=2.2)
    m.strings([53, 57, 60, 64], 0.2, 2.2, gain=0.035, attack=0.4)
    return 4.2


def jingle_hour(m):
    for i, n in enumerate((76, 72, 74, 67)):
        m.bell(n, 0.05 + i * 0.6, gain=0.2, ring=2.4)
    m.bell(60, 2.65, gain=0.24, pan=0.0, ring=2.2)
    m.strings([48, 55, 64], 2.65, 1.0, gain=0.035, attack=0.3)
    return 4.8


def jingle_snow(m):
    for i, n in enumerate((91, 88, 84, 86, 79)):
        m.box(n, 0.05 + i * 0.45, gain=0.24, pan=0.5 - 0.25 * i)
    m.strings([57, 60, 64, 67], 0.05, 2.6, gain=0.035, attack=0.8)
    return 4.3


def jingle_cheer(m):
    for i, n in enumerate((67, 71, 74, 79)):
        m.box(n + 12, 0.05 + i * 0.1, gain=0.26)
    m.bell(79, 0.45, gain=0.22)
    m.bell(71, 0.45, gain=0.1, pan=-0.2)
    m.strings([55, 59, 62, 67], 0.4, 1.0, gain=0.045, attack=0.12)
    m.bass(43, 0.45, 0.9, gain=0.14)
    for i in range(8):
        m.sleigh(0.05 + i * 0.1, gain=0.035)
    return 2.9


def jingle_goodnight(m):
    for n, at in ((76, 0.05), (72, 0.6), (67, 1.15), (72, 1.7)):
        m.box(n + 12, at, gain=0.24)
    m.strings([48, 52, 55, 60], 0.05, 2.6, gain=0.04, attack=0.6, release=1.2)
    m.bass(36, 0.05, 2.6, gain=0.1)
    return 4.8


def jingle_newyear(m):
    for i, n in enumerate((60, 64, 67, 72, 76)):
        m.bell(n, 0.05 + i * 0.18, gain=0.16, pan=-0.4 + 0.2 * i, ring=2.5)
    m.box(84, 0.95, gain=0.25)
    m.box(88, 0.95, gain=0.15)
    m.strings([60, 64, 67, 72], 0.85, 1.6, gain=0.045, attack=0.15)
    m.bass(48, 0.9, 1.4, gain=0.14)
    for i in range(12):
        m.sleigh(0.05 + i * 0.15, gain=0.03)
    return 4.4


JINGLES = [('welcome', jingle_welcome), ('present', jingle_present), ('sleigh', jingle_sleigh),
           ('hour', jingle_hour), ('snow', jingle_snow), ('cheer', jingle_cheer),
           ('goodnight', jingle_goodnight), ('newyear', jingle_newyear)]


def render_jingle(fn, seed):
    m = Mix(6.0, seed)
    length = fn(m)
    return m.finish(length, fade_out=min(1.6, length * 0.4), wet=0.22)


# ----------------------------------------------------------------------------------------------
# Encoding and checks

def ffmpeg_cmd():
    if os.environ.get('FFMPEG'):
        return [os.environ['FFMPEG']]
    if shutil.which('ffmpeg'):
        return ['ffmpeg']
    if shutil.which('distrobox-host-exec'):  # inside a container: use the host's ffmpeg
        return ['distrobox-host-exec', 'ffmpeg']
    sys.exit('ffmpeg not found (set FFMPEG)')


_CODEC = []


def codec():
    if not _CODEC:
        probe = subprocess.run(ffmpeg_cmd() + ['-hide_banner', '-encoders'], capture_output=True, text=True).stdout
        _CODEC.extend(['-c:a', 'libvorbis'] if 'libvorbis' in probe else ['-c:a', 'vorbis', '-strict', '-2'])
    return _CODEC


def encode(st, path, quality, tmp):
    raw = os.path.join(tmp, 'in.f32')
    st.T.astype('<f4').tofile(raw)
    subprocess.run(ffmpeg_cmd() + ['-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', raw]
                   + codec() + ['-q:a', str(quality), '-map_metadata', '-1', '-fflags', '+bitexact',
                                '-flags:a', '+bitexact', path], check=True)
    os.remove(raw)


def decode(path, tmp):
    raw = os.path.join(tmp, 'out.f32')
    subprocess.run(ffmpeg_cmd() + ['-v', 'error', '-y', '-i', path, '-f', 'f32le', '-ac', '2', '-ar', str(SR), raw],
                   check=True)
    x = np.fromfile(raw, dtype='<f4').astype(np.float64).reshape(-1, 2).T
    os.remove(raw)
    return x


def measure(path, tmp):
    x = decode(path, tmp)
    n10 = int(0.010 * SR)
    rms = lambda a: math.sqrt(float(np.mean(a ** 2))) if a.size else 0.0
    return dict(
        seconds=x.shape[1] / SR,
        bytes=os.path.getsize(path),
        peak=db(float(np.abs(x).max())),
        lufs=loudness(x),
        rms=db(rms(x)),
        first=float(np.abs(x[:, 0]).max()),
        last=float(np.abs(x[:, -1]).max()),
        head=db(rms(x[:, :n10])),
        end=db(rms(x[:, -n10:])),
    )


CAROL_LUFS, JINGLE_LUFS = -16.0, -15.0


def master(st, target):
    st = limit(st * 10 ** ((target - loudness(st)) / 20), -2.0)
    # the limiter takes a little loudness from the peaks: one more small correction
    return limit(st * 10 ** ((target - loudness(st)) / 20), -2.0)


def check(kind, m, carol_mean):
    problems = []
    if m['peak'] >= -1.0:
        problems.append('peak')
    if kind == 'carol':
        if not 60 <= m['seconds'] <= 120:
            problems.append('length')
        if abs(m['lufs'] - carol_mean) > 1.5 or abs(m['lufs'] - CAROL_LUFS) > 1.5:
            problems.append('loudness')
        if m['end'] > -60:
            problems.append('end not silent')
    else:
        if not 2 <= m['seconds'] <= 5:
            problems.append('length')
        if not CAROL_LUFS - 1.5 <= m['lufs'] <= CAROL_LUFS + 3:
            problems.append('loudness')
        if m['end'] > -55:
            problems.append('end not silent')
    if m['first'] > 1e-3 or m['last'] > 1e-3:
        problems.append('click')
    if m['head'] > -35:
        problems.append('loud start')
    if m['bytes'] >= 2 * 1024 * 1024:
        problems.append('size')
    return problems


def lua_string(s):
    return "'" + s.replace('\\', '\\\\').replace("'", "\\'") + "'"


def write_lua(path, carols, jingles):
    lines = ['-- d8-radio: the music made by tools/xmas_music (generated, do not edit).',
             'D8Radio = D8Radio or {}', 'D8Radio.Music = {', '    carols = {']
    for c in carols:
        lines.append('        { id = %s, title = %s, file = %s, seconds = %.3f },'
                     % (lua_string(c['id']), lua_string(c['title']), lua_string(c['file']), c['seconds']))
    lines += ['    },', '    jingles = {']
    for j in jingles:
        lines.append('        { id = %s, file = %s, seconds = %.3f },'
                     % (lua_string(j['id']), lua_string(j['file']), j['seconds']))
    lines += ['    },', '}', '']
    with open(path, 'w') as f:
        f.write('\n'.join(lines))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--only', help='render only pieces whose id contains this text (skips music.lua)')
    ap.add_argument('--preview', type=float, help='render only the first N seconds into the temp folder')
    ap.add_argument('--out', default=RADIO, help='the d8-radio resource folder')
    ap.add_argument('--copy', help='also copy the .ogg files to this folder')
    ap.add_argument('--carol-quality', type=float, default=1.0, help='Vorbis quality for the carols')
    ap.add_argument('--jingle-quality', type=float, default=3.0, help='Vorbis quality for the jingles')
    args = ap.parse_args()

    tmp = tempfile.mkdtemp(prefix='xmas_music_')
    audio = tmp if args.preview else os.path.join(args.out, 'audio')
    os.makedirs(audio, exist_ok=True)

    work = [('carol', s['id'], s) for s in SONGS] + [('jingle', j[0], j[1]) for j in JINGLES]
    if args.only:
        work = [w for w in work if args.only in w[1]]
    results = []
    for kind, ident, item in work:
        if kind == 'carol':
            st = master(render_song(item, args.preview), CAROL_LUFS)
            name, quality = 'carol-%s.ogg' % ident, args.carol_quality
        else:
            st = master(render_jingle(item, sum(map(ord, ident))), JINGLE_LUFS)
            name, quality = 'jingle-%s.ogg' % ident, args.jingle_quality
        path = os.path.join(audio, name)
        encode(st, path, quality, tmp)
        m = measure(path, tmp)
        m.update(kind=kind, id=ident, name=name, path=path, file='audio/' + name,
                 title=item['title'] if kind == 'carol' else ident)
        results.append(m)
        print('%-36s %6.2f s  %7.1f KB  peak %6.2f dBFS  %6.2f LUFS' % (name, m['seconds'], m['bytes'] / 1024,
                                                                       m['peak'], m['lufs']), flush=True)

    carols = [r for r in results if r['kind'] == 'carol']
    carol_mean = float(np.mean([c['lufs'] for c in carols])) if carols else CAROL_LUFS
    rows, failed = [], 0
    for r in results:
        p = check(r['kind'], r, carol_mean)
        failed += bool(p)
        rows.append('| %s | %.3f | %.0f | %.2f | %.2f | %.2f | %.1e / %.1e | %.1f / %.1f | %s |' % (
            r['name'], r['seconds'], r['bytes'] / 1024, r['peak'], r['lufs'], r['rms'], r['first'], r['last'],
            r['head'], r['end'], 'pass' if not p else 'FAIL: ' + ', '.join(p)))
    table = '\n'.join([
        '| file | seconds | KB | peak dBFS | LUFS | RMS dBFS | first / last sample | first / last 10 ms RMS dB | check |',
        '|---|---|---|---|---|---|---|---|---|'] + rows)
    print()
    print(table)
    print('\n%d of %d pass' % (len(results) - failed, len(results)))

    if not args.only and not args.preview:
        write_lua(os.path.join(args.out, 'shared', 'music.lua'), carols,
                  [r for r in results if r['kind'] == 'jingle'])
        with open(os.path.join(HERE, 'CHECK.md'), 'w') as f:
            f.write('# Check of the rendered music\n\n'
                    'Measured on the decoded .ogg files by `xmas_music.py`.\n\n'
                    'Rules: peak below -1 dBFS; carols at %.0f LUFS and within 1.5 dB of each other, jingles at %.0f LUFS '
                    '(BS.1770 K-weighting with gates); first and last sample near 0 and a quiet first 10 ms (no click); '
                    'the carols end in silence (last 10 ms below -60 dB) so they loop cleanly; carols 60-120 s, '
                    'jingles 2-5 s; every file under 2 MB.\n\n' % (CAROL_LUFS, JINGLE_LUFS))
            f.write(table + '\n\nCarols: mean %.2f LUFS. %d of %d pass.\n'
                    % (carol_mean, len(results) - failed, len(results)))
    if args.copy and not args.preview:
        os.makedirs(args.copy, exist_ok=True)
        for r in results:
            shutil.copy2(r['path'], os.path.join(args.copy, r['name']))
    shutil.rmtree(tmp, ignore_errors=True)
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main())
