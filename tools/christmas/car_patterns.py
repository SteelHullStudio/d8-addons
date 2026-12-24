#!/usr/bin/env python3
"""d8-christmas: the patterns of the Christmas cars, drawn from nothing by this script. Each one is seamless: it repeats
without an edge, the way the wrap lays it over a vehicle's body. Writes resources/d8-christmas/data/cars/<look>.png
(512 x 512). Plain Python, no libraries.

    python3 tools/christmas/car_patterns.py [look ...]
"""
import math
import os
import random
import struct
import sys
import zlib

N = 512
PX = 1.0 / N
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, '..', '..', 'resources', 'd8-christmas', 'data', 'cars'))


def write_png(path, rgb):
    raw = bytearray()
    row = N * 3
    for y in range(N):
        raw.append(0)
        raw += rgb[y * row:(y + 1) * row]

    def chunk(kind, data):
        return struct.pack('>I', len(data)) + kind + data + struct.pack('>I', zlib.crc32(kind + data) & 0xffffffff)

    with open(path, 'wb') as f:
        f.write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', N, N, 8, 2, 0, 0, 0))
                + chunk(b'IDAT', zlib.compress(bytes(raw), 9)) + chunk(b'IEND', b''))


class Noise:
    """Value noise on a g x g lattice that wraps round: seamless over the tile."""

    def __init__(self, g, seed):
        r = random.Random(seed)
        self.g = g
        self.v = [r.random() for _ in range(g * g)]

    def at(self, u, v):
        g = self.g
        x, y = u * g, v * g
        i, j = int(math.floor(x)), int(math.floor(y))
        fx, fy = x - i, y - j
        fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        i0, i1, j0, j1 = i % g, (i + 1) % g, (j % g) * g, ((j + 1) % g) * g
        a = self.v[j0 + i0] + (self.v[j0 + i1] - self.v[j0 + i0]) * fx
        b = self.v[j1 + i0] + (self.v[j1 + i1] - self.v[j1 + i0]) * fx
        return a + (b - a) * fy


def fbm(octaves, u, v):
    s = t = 0.0
    w = 1.0
    for n in octaves:
        s += n.at(u, v) * w
        t += w
        w *= 0.5
    return s / t


def mix(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def shade(c, k):
    return (c[0] * k, c[1] * k, c[2] * k)


def ss(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def ink(d, w):
    """1 inside a line of half width w (d = distance), soft over one pixel."""
    return 1.0 - ss(w - PX, w + PX, d)


def wrapd(d):
    return d - math.floor(d + 0.5)


def seg(px, py, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    l = dx * dx + dy * dy
    t = 0.0 if l == 0 else max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / l))
    ex, ey = px - ax - t * dx, py - ay - t * dy
    return math.sqrt(ex * ex + ey * ey)


def scatter(cells, seed, jitter=0.35):
    """One point per cell of a cells x cells grid, moved a little, with its own size and turn."""
    r = random.Random(seed)
    pts = {}
    for j in range(cells):
        for i in range(cells):
            pts[(i, j)] = ((i + 0.5 + r.uniform(-jitter, jitter)) / cells, (j + 0.5 + r.uniform(-jitter, jitter)) / cells, r.random(), r.random())
    return pts


def nearest(pts, cells, u, v, reach=1):
    """The points of the cells around (u, v), as offsets that wrap round the tile."""
    ci, cj = int(u * cells), int(v * cells)
    for dj in range(-reach, reach + 1):
        for di in range(-reach, reach + 1):
            x, y, a, b = pts[((ci + di) % cells, (cj + dj) % cells)]
            yield wrapd(u - x), wrapd(v - y), a, b


# ---------------------------------------------------------------------------------------------------------------
# The looks
# ---------------------------------------------------------------------------------------------------------------

def snowflakes():
    red, white = (0.66, 0.05, 0.08), (0.97, 0.97, 1.0)
    grain = [Noise(8, 1), Noise(16, 2), Noise(32, 3)]
    flakes, fcells = scatter(4, 11, 0.28), 4
    snow, scells = scatter(16, 12, 0.45), 16

    def flake(x, y, size, turn):
        r = math.sqrt(x * x + y * y)
        if r > size * 1.1:
            return 1.0
        a = (math.atan2(y, x) + turn * math.pi) % (math.pi / 3)
        if a > math.pi / 6:
            a = math.pi / 3 - a
        px, py = r * math.cos(a), r * math.sin(a)
        d = seg(px, py, 0, 0, size, 0)
        for at, ln in ((0.42, 0.32), (0.68, 0.22)):
            bx = at * size
            d = min(d, seg(px, py, bx, 0, bx + ln * size * 0.5, ln * size * 0.866))
        return min(d, abs(r - size * 0.16))

    def at(u, v):
        n = fbm(grain, u, v)
        c = shade(red, 0.9 + 0.2 * n)
        w = 0.0
        for x, y, a, _ in nearest(snow, scells, u, v):
            if a < 0.55:
                w = max(w, ink(math.sqrt(x * x + y * y), 0.0028 + 0.002 * a) * 0.85)
        for x, y, a, b in nearest(flakes, fcells, u, v):
            size = 0.05 + 0.03 * a
            w = max(w, ink(flake(x, y, size, b), 0.0042 if size > 0.065 else 0.0034))
        return mix(c, white, w)
    return at


def candy():
    red, white, green = (0.80, 0.06, 0.10), (0.97, 0.95, 0.92), (0.08, 0.50, 0.22)
    grain = [Noise(16, 21), Noise(32, 22)]

    def at(u, v):
        s = ((u + v) * 5.0) % 1.0
        q = 2.0 * PX * 5.0 * 1.4142
        rw = ss(0.46 - q, 0.46 + q, s) * (1.0 - ss(0.96 - q, 0.96 + q, s))   # white band from 0.46 to 0.96
        pin = (1.0 - ss(0.012 - q, 0.012 + q, abs(s - 0.71))) * rw
        c = mix(red, white, rw)
        c = mix(c, green, pin)
        band = (s - 0.46) / 0.5 if rw > 0.5 else (s + 0.04) / 0.5 % 1.0
        return shade(c, (0.88 + 0.12 * math.sin(math.pi * max(0.0, min(1.0, band)))) * (0.96 + 0.06 * fbm(grain, u, v)))
    return at


def jumper():
    red, white, green = (0.66, 0.07, 0.09), (0.94, 0.92, 0.86), (0.09, 0.38, 0.19)
    cols, rows = 32, 40
    yarn = [Noise(64, 31), Noise(128, 32)]

    def star(x, y):
        ax, ay = abs(x), abs(y)
        return (ax == ay and ax <= 4) or (x == 0 and ay <= 5) or (y == 0 and ax <= 5) or (ax + ay <= 2)

    def colour(i, j):
        if j <= 1 or j >= 38:
            return white if (i + j) % 2 == 0 else green
        if 3 <= j <= 6:
            return white if abs((i % 8) - 4) == j - 3 else green
        if 8 <= j <= 18:
            return white if star((i % 16) - 8, j - 13) else red
        if j == 20 or j == 21:
            return white if (i + j) % 4 == 0 else green
        if 23 <= j <= 36:
            x = abs((i % 16) - 8)
            if j <= 33:
                return green if x <= (j - 23) * 0.62 else (white if (i * 5 + j * 3) % 13 == 0 and x > 2 else red)
            return (0.40, 0.22, 0.10) if x == 0 else red
        return red

    table = [[colour(i, j) for i in range(cols)] for j in range(rows)]

    def at(u, v):
        fx, fy = u * cols, v * rows
        i, j = int(fx), int(fy)
        lx, ly = fx - i, fy - j
        c = table[j % rows][i % cols]
        # a stitch: two leaning loops side by side, a V
        x = lx - 0.5
        side = 1.0 if x >= 0 else -1.0
        x = abs(x) - 0.24
        y = ly - 0.5
        ca, sa = math.cos(0.55), math.sin(0.55)
        rx, ry = x * ca - y * sa * side * -1.0, x * sa * side * -1.0 + y * ca
        e = (rx / 0.22) ** 2 + (ry / 0.55) ** 2
        k = max(0.0, 1.0 - e)
        light = 0.45 + 0.55 * math.sqrt(k)
        fuzz = 0.92 + 0.16 * fbm(yarn, u, v)
        return shade(c, light * fuzz)
    return at


def gingerbread():
    dough, dark, icing = (0.62, 0.36, 0.17), (0.47, 0.24, 0.10), (0.98, 0.96, 0.92)
    bake = [Noise(8, 41), Noise(16, 42), Noise(64, 43)]
    specks = scatter(32, 44, 0.45)
    sweets = scatter(6, 45, 0.3)
    men = [(0.25, 0.27), (0.75, 0.77)]

    def man(x, y):
        """Distance to the edge of a gingerbread man (negative inside), his middle at 0, 0, the head up (-y)."""
        d = math.sqrt(x * x + (y + 0.12) ** 2) - 0.062
        d = min(d, seg(x, y, 0, -0.05, 0, 0.07) - 0.072)
        d = min(d, seg(x, y, -0.135, -0.03, 0.135, -0.03) - 0.034)
        d = min(d, seg(x, y, 0, 0.07, -0.085, 0.19) - 0.04)
        d = min(d, seg(x, y, 0, 0.07, 0.085, 0.19) - 0.04)
        return d

    def at(u, v):
        n = fbm(bake, u, v)
        c = shade(dough, 0.88 + 0.22 * n)
        for x, y, a, _ in nearest(specks, 32, u, v):
            if a < 0.5:
                c = mix(c, dark, ink(math.sqrt(x * x + y * y), 0.0025) * 0.6)
        # icing waves between the rows of men
        for base in (0.02, 0.52):
            wy = wrapd(v - base - 0.012 * math.sin(2 * math.pi * 8 * u))
            c = mix(c, icing, ink(abs(wy), 0.0045))
        for mx, my in men:
            x, y = wrapd(u - mx), wrapd(v - my)
            if abs(x) > 0.22 or abs(y) > 0.26:
                continue
            d = man(x, y)
            inside = 1.0 - ss(-PX, PX, d)
            c = mix(c, shade(dark, 0.95 + 0.1 * n), inside)
            c = mix(c, icing, ink(abs(d + 0.014), 0.0032) * inside)          # the icing round him
            for bx, by in ((0, -0.02), (0, 0.025), (0, 0.07)):                  # buttons
                c = mix(c, (0.85, 0.10, 0.12) if by == 0.025 else (0.12, 0.55, 0.25), ink(math.sqrt((x - bx) ** 2 + (y - by) ** 2), 0.011))
            for ex in (-0.022, 0.022):                                           # eyes
                c = mix(c, icing, ink(math.sqrt((x - ex) ** 2 + (y + 0.135) ** 2), 0.0075))
            r = math.sqrt(x * x + (y + 0.125) ** 2)                              # the smile
            if y + 0.125 > 0.012:
                c = mix(c, icing, ink(abs(r - 0.03), 0.0028))
        for x, y, a, b in nearest(sweets, 6, u, v):                               # sweets between them
            if a < 0.45:
                col = (0.85, 0.10, 0.12) if b < 0.5 else (0.12, 0.55, 0.25)
                c = mix(c, col, ink(math.sqrt(x * x + y * y), 0.012))
        return c
    return at


def giftpaper():
    paper, gold, ribbon = (0.05, 0.33, 0.19), (0.95, 0.76, 0.26), (0.80, 0.06, 0.10)
    sheen = [Noise(16, 51), Noise(32, 52)]
    stars = scatter(8, 53, 0.12)
    dots = scatter(16, 54, 0.4)
    W = 0.055

    def star(x, y, R, turn):
        r = math.sqrt(x * x + y * y)
        if r > R * 1.2:
            return 1.0
        a = math.atan2(y, x) + turn
        edge = R * (0.48 + 0.52 * (0.5 + 0.5 * math.cos(5 * a)) ** 2.2)
        return r - edge

    def bow(x, y):
        """1 where the bow is, and how light (0.6 deep in a loop to 1)."""
        best = (0.0, 1.0)
        for side in (-1, 1):
            cx, cy = side * 0.075, -0.035
            ca, sa = math.cos(side * 0.45), math.sin(side * 0.45)
            lx, ly = (x - cx) * ca + (y - cy) * sa, -(x - cx) * sa + (y - cy) * ca
            e = math.sqrt((lx / 0.085) ** 2 + (ly / 0.05) ** 2)
            if e < 1.0 + PX * 20:
                inner = math.sqrt(((lx - side * 0.012) / 0.05) ** 2 + (ly / 0.022) ** 2)
                best = max(best, (1.0 - ss(1.0 - PX * 14, 1.0 + PX * 14, e), 0.62 if inner < 1.0 else 0.85 + 0.15 * e))
            # the tails
            d = seg(x, y, 0, 0.02, side * 0.07, 0.15) - 0.018
            if d < PX * 2:
                best = max(best, (1.0 - ss(-PX, PX, d), 0.8))
        k = math.sqrt(x * x + (y - 0.0) ** 2) - 0.028
        if k < PX * 2:
            best = (1.0, 0.9)
        return best

    def at(u, v):
        c = paper
        for x, y, a, b in nearest(stars, 8, u, v):
            d = star(x, y, 0.024 + 0.006 * a, b * math.pi)
            c = mix(c, gold, 1.0 - ss(-PX, PX, d))
        for x, y, a, _ in nearest(dots, 16, u, v):
            if a < 0.4:
                c = mix(c, (0.95, 0.94, 0.88), ink(math.sqrt(x * x + y * y), 0.0035))
        s = 0.94 + 0.08 * fbm(sheen, u, v)
        x, y = wrapd(u - 0.5), wrapd(v - 0.5)
        for d in (abs(x), abs(y)):
            on = 1.0 - ss(W - PX, W + PX, d)
            if on > 0:
                k = 0.72 + 0.28 * math.cos(d / W * math.pi * 0.5)                # rounder in the middle, satin
                k *= 1.0 + 0.25 * (1.0 - ss(0.0, 0.006, abs(d - W * 0.35)))       # a line of shine
                c = mix(c, shade(ribbon, k * s), on)
        if abs(x) < 0.2 and abs(y) < 0.2:
            on, k = bow(x, y)
            if on > 0:
                c = mix(c, shade(ribbon, k * s * 1.05), on)
        return c
    return at


def frost():
    ice, deep, white = (0.66, 0.83, 0.94), (0.42, 0.62, 0.80), (0.97, 0.99, 1.0)
    base = [Noise(4, 61), Noise(8, 62), Noise(16, 63)]
    veins = [(Noise(g, 70 + g), w) for g, w in ((6, 1.0), (12, 0.6), (24, 0.35), (48, 0.2))]
    glints = scatter(40, 64, 0.45)

    def at(u, v):
        n = fbm(base, u, v)
        c = mix(deep, ice, 0.35 + 0.65 * n)
        f = 0.0
        for nz, w in veins:
            r = 1.0 - abs(2.0 * nz.at(u, v) - 1.0)
            f += w * r ** 7
        c = mix(c, white, min(1.0, f * 0.9))
        for x, y, a, _ in nearest(glints, 40, u, v, 0):
            if a < 0.3:
                c = mix(c, white, ink(math.sqrt(x * x + y * y), 0.0022))
        return c
    return at


LOOKS = {'snowflakes': snowflakes, 'candy': candy, 'jumper': jumper, 'gingerbread': gingerbread, 'giftpaper': giftpaper, 'frost': frost}


def draw(name):
    at = LOOKS[name]()
    rgb = bytearray(N * N * 3)
    k = 0
    for y in range(N):
        v = (y + 0.5) / N
        for x in range(N):
            r, g, b = at((x + 0.5) / N, v)
            rgb[k] = max(0, min(255, int(r * 255 + 0.5)))
            rgb[k + 1] = max(0, min(255, int(g * 255 + 0.5)))
            rgb[k + 2] = max(0, min(255, int(b * 255 + 0.5)))
            k += 3
    path = os.path.join(OUT, name + '.png')
    write_png(path, rgb)
    return path


def main(names):
    os.makedirs(OUT, exist_ok=True)
    for name in names or list(LOOKS):
        if name not in LOOKS:
            sys.exit('no look called ' + name + ': ' + ', '.join(LOOKS))
        path = draw(name)
        print(name, os.path.getsize(path), 'bytes', path)


if __name__ == '__main__':
    main(sys.argv[1:])
