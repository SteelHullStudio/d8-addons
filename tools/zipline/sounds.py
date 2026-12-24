#!/usr/bin/env python3
"""Makes the sounds of d8-zipline from nothing: WAV files, run.sh turns them into OGG. Needs nothing but Python.

    python3 tools/zipline/sounds.py <output folder>

The loops are sums of waves that all fit a whole number of times in the loop, so they have no seam.
"""
import array, math, os, random, sys, wave

SR = 32000
rng = random.Random(9)


def loop(seconds, level, swell=None):
    """level(hz) gives how loud each wave is; swell(t from 0 to 1) how loud all is at that moment of the loop."""
    n = int(SR * seconds); out = [0.0] * n
    k = 1
    while True:
        hz = k / seconds
        if hz > 7000: break
        a = level(hz)
        if a > 1e-4:
            a *= rng.uniform(0.5, 1.5); w = 2 * math.pi * k / n; p = rng.uniform(0, 2 * math.pi)
            c = 2 * math.cos(w); y1, y2 = math.sin(p - w), math.sin(p - 2 * w)
            for i in range(n):
                y = c * y1 - y2; y2 = y1; y1 = y; out[i] += a * y
        k += 1
    return [v * swell(i / n) for i, v in enumerate(out)] if swell else out


def bump(hz, at, wide): return math.exp(-((hz - at) / wide) ** 2)


def hit(seconds, tones, noise=0.0, fade=30):
    n = int(SR * seconds); out = [0.0] * n; low = 0.0
    for i in range(n):
        t = i / SR
        v = sum(a * math.sin(2 * math.pi * f * t) * math.exp(-t * d) for f, a, d in tones)
        low += (rng.uniform(-1, 1) - low) * 0.45
        out[i] = (v + noise * low * math.exp(-t * fade)) * min(1, t * 1500) * min(1, (seconds - t) * 40)
    return out


def join(*parts):
    n = max(int(at * SR) + len(p) for at, p in parts); out = [0.0] * n
    for at, p in parts:
        i = int(at * SR)
        for k, v in enumerate(p): out[i + k] += v
    return out


def save(name, s, peak):
    top = max(abs(v) for v in s); a = array.array('h', (int(v / top * peak * 32767) for v in s))
    with wave.open(os.path.join(sys.argv[1], name + '.wav'), 'wb') as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(SR); f.writeframes(a.tobytes())
    print(name, round(len(s) / SR, 2), 's')


STEEL = lambda k: [(910 * k, 0.5, 14), (1487 * k, 0.4, 18), (2310 * k, 0.3, 26), (3725 * k, 0.18, 40), (240 * k, 0.6, 24)]

# the wheels over the strands of the cable: a hum with a soft grain
save('slide', loop(1.5, lambda h: 0.5 * bump(h, 260, 130) + 0.8 * bump(h, 620, 150) + 0.45 * bump(h, 1180, 260) + 0.12 * bump(h, 2300, 800),
                   lambda t: 1 + 0.22 * math.sin(2 * math.pi * 36 * t) + 0.08 * math.sin(2 * math.pi * 5 * t)), 0.55)
# at speed: the cable sings, and the wind
save('fast', loop(1.5, lambda h: 0.9 * bump(h, 1640, 60) + 0.5 * bump(h, 3280, 110) + 0.25 * bump(h, 4900, 180) + 0.22 * bump(h, 700, 700),
                  lambda t: 1 + 0.12 * math.sin(2 * math.pi * 9 * t)), 0.45)
# the motor of the winch: harmonics of 48 Hz and a gear
def motor(h):
    m = h / 48
    near = abs(m - round(m)) < 0.01 and 1 <= round(m) <= 26
    return (0.9 / (1 + abs(round(m) - 5) * 0.35) if near else 0) + 0.03 * bump(h, 1400, 900)
save('winch', loop(1.5, motor, lambda t: 1 + 0.25 * max(0, math.sin(2 * math.pi * 18 * t)) ** 6), 0.45)
# the trolley over the cable, the hands open, the buffer at the end
save('hook', join((0, hit(0.35, STEEL(1.0), 0.8, 50)), (0.07, hit(0.4, STEEL(1.23), 0.5, 60))), 0.7)
save('let', join((0, hit(0.3, STEEL(1.4), 0.35, 40)), (0.05, hit(0.5, [(620, 0.25, 7), (1240, 0.15, 9)], 0.1, 12))), 0.45)
save('stop', join((0, hit(0.5, STEEL(0.62), 1.0, 30)), (0.04, hit(0.5, [(110, 1.0, 11), (171, 0.5, 14)], 0.4, 20))), 0.75)
