# d8-christmas models: Santa, his sleigh and one reindeer. The team is put together in Unity from these.
import math, random
import numpy as np
from mathutils import Matrix, Vector
from lib import *
from presents import gift, bow

BOTTOM = [(-1.62, 1.62), (-1.48, 1.22), (-1.30, 0.84), (-1.00, 0.60), (-0.50, 0.50), (0.20, 0.47), (0.72, 0.52), (1.08, 0.70), (1.32, 0.98), (1.46, 1.28)]
RIM = [(-1.60, 1.68), (-1.22, 1.50), (-0.92, 1.24), (-0.52, 1.02), (0.00, 0.90), (0.42, 0.87), (0.80, 0.94), (1.08, 1.10), (1.30, 1.27), (1.45, 1.34)]


def along(pts, t):
    c = np.array(curve([(0, *p) for p in pts], 12)); d = np.r_[0, np.cumsum(np.hypot(np.diff(c[:, 1]), np.diff(c[:, 2])))]
    s = t * d[-1]
    return float(np.interp(s, d, c[:, 1])), float(np.interp(s, d, c[:, 2]))


# The side of the sleigh swells outward: how wide at t along it and s up it.
def half(t, s): return 0.52 + 0.17 * math.sin(s * math.pi * 0.62) + 0.05 * math.sin(math.pi * t)


def side(sx):
    def f(u, v):
        a, b = along(BOTTOM, u), along(RIM, u)
        return (sx * half(u, v), a[0] + (b[0] - a[0]) * v, a[1] + (b[1] - a[1]) * v)
    return f


def rim(sx, out=0.0, n=40, s=1.0):
    f = side(sx); p = []
    for i in range(n + 1):
        q = f(i / n, s); p.append((q[0] + sx * out, q[1], q[2]))
    return p


def swirl(cx, cy, r, turns, sx, start=0.0, hand=1):
    pts = []
    for i in range(int(turns * 16) + 1):
        a = start + hand * i / 16 * 2 * math.pi; q = r * (1 - 0.86 * i / (turns * 16))
        y, z = cx + math.cos(a) * q, cy + math.sin(a) * q
        t = min(1, max(0, (y + 1.6) / 3.06)); bz, tz = along(BOTTOM, t)[1], along(RIM, t)[1]
        s = min(1, max(0, (z - bz) / max(0.05, tz - bz)))
        pts.append((sx * (half(t, s) + 0.036), y, z))
    return pts


def sleigh():
    o, bulbs = [], []
    for sx in (-1, 1):
        o.append(sheet(side(sx), 36, 8, 'paint_red', 0.045))
        o.append(tube(rim(sx), 0.030, 'gold', 8))
        o.append(tube(rim(sx, 0.012, 40, 0.0), 0.020, 'gold', 8))
        o.append(tube(rim(sx, 0.030, 40, 0.84), 0.009, 'gold', 6))
        o.append(tube(rim(sx, 0.030, 40, 0.14), 0.009, 'gold', 6))
        for cx, cz, r, tr, st, h in ((0.16, 0.69, 0.115, 1.7, math.pi, 1), (-0.16, 0.71, 0.115, 1.7, 0, -1), (-0.62, 0.80, 0.155, 1.8, 0.2, -1), (0.62, 0.72, 0.125, 1.8, 2.6, 1), (-1.02, 1.03, 0.150, 1.8, 0.6, -1), (0.98, 0.90, 0.115, 1.7, 2.8, 1)):
            o.append(tube(swirl(cx, cz, r, tr, sx, st, h), 0.011, 'gold', 6))
        # runner with a curl in front, and what carries the sleigh
        x = sx * 0.60
        o.append(tube([(x, -1.85, 0.14), (x, -1.55, 0.05), (x, -0.9, 0.028), (x, 0.4, 0.028), (x, 1.2, 0.045), (x, 1.62, 0.14), (x, 1.92, 0.38), (x, 2.02, 0.70), (x, 1.90, 0.96), (x, 1.66, 1.00), (x, 1.55, 0.82), (x, 1.66, 0.68), (x, 1.78, 0.75)], (0.020, 0.030), 'iron', 8, 5, up=(1, 0, 0)))
        for y in (-1.0, -0.15, 0.72):
            top = along(BOTTOM, (y + 1.62) / 3.08)[1]
            o.append(tube([(x, y - 0.20, 0.05), (x * 0.97, y - 0.10, 0.22), (sx * 0.52, y, top + 0.02)], 0.020, 'gold', 8, 4))
            o.append(tube([(x, y + 0.20, 0.05), (x * 0.97, y + 0.10, 0.22), (sx * 0.52, y, top + 0.02)], 0.020, 'gold', 8, 4))
        # a lantern on the dash
        L = Vector((sx * 0.68, 1.36, 1.46))
        o.append(tube([(sx * 0.62, 1.40, 1.20), (sx * 0.70, 1.42, 1.32), tuple(L - Vector((0, 0, 0.09)))], 0.014, 'gold', 8, 4))
        o.append(tube([tuple(L + Vector((0, 0, z))) for z in (-0.10, -0.085, -0.07)], [0.05, 0.062, 0.05], 'gold', 8))
        o.append(tube([tuple(L + Vector((0, 0, z))) for z in (0.07, 0.085, 0.14, 0.175)], [0.062, 0.070, 0.030, 0.010], 'gold', 8))
        for k in range(4):
            a = math.pi / 4 + k * math.pi / 2; e = Vector((math.cos(a) * 0.052, math.sin(a) * 0.052, 0))
            o.append(tube([tuple(L + e + Vector((0, 0, -0.075))), tuple(L + e + Vector((0, 0, 0.075)))], 0.006, 'gold', 6))
        bulbs.append(('Bulb_Warm', ball(tuple(L), (0.040, 0.040, 0.062), None, 10)))
    for y in (-1.0, -0.15, 0.72): o.append(tube([(-0.60, y, 0.05), (0.60, y, 0.05)], 0.016, 'iron', 8))
    # floor, back and dash in one bent sheet
    def tub(u, v):
        y, z = along(BOTTOM, u); return ((v * 2 - 1) * half(u, 0), y, z)
    o.append(sheet(tub, 36, 6, 'paint_red', 0.04))
    def back(u, v):
        y, z = along(BOTTOM, u * 0.30); y2, z2 = along(RIM, u * 0.30); s = abs(v * 2 - 1)
        return ((v * 2 - 1) * (half(u * 0.3, 1) - 0.005), y * (1 - s * s) + y2 * s * s, z * (1 - s * s) + z2 * s * s + 0.02)
    # scrolls at the top of the back and of the dash
    for (y, z), hand in ((RIM[0], -1), (RIM[-1], 1)):
        w = half(0 if hand < 0 else 1, 1)
        for sx in (-1, 1): o.append(tube([(sx * w, y + hand * 0.10 * math.sin(a), z + 0.02 + 0.10 - 0.10 * math.cos(a) - 0.0 * a) for a in np.linspace(0, 4.4, 14)], [0.030, 0.026, 0.020], 'gold', 8))
        o.append(tube([(-w, y, z), (0, y + hand * 0.02, z + 0.05), (w, y, z)], 0.032, 'gold', 8, 8))
    # bench
    o.append(box((0, -0.05, 0.70), (1.06, 0.62, 0.36), 'wood', 0.02))
    seat = box((0, -0.04, 0.94), (1.10, 0.62, 0.17), 'velvet_green', 0.07, seg=5); o.append(seat)
    o.append(box((0, -0.40, 1.16), (1.14, 0.14, 0.62), 'velvet_green', 0.06, Matrix.Rotation(0.20, 4, 'X'), 5))
    o.append(tube([(-0.60, -0.49, 1.47), (0, -0.52, 1.53), (0.60, -0.49, 1.47)], 0.028, 'gold', 8, 6))
    for x in (-0.36, -0.12, 0.12, 0.36):
        for z in (1.05, 1.28): o.append(ball((x, -0.34 - (z - 1.05) * 0.2, z), 0.016, 'gold', 8))
    # the sack and what looks out of it
    rnd = random.Random(3)
    bag = [ball((0, -0.98, 1.06), (0.47, 0.37, 0.42), None, 24), ball((0.10, -1.02, 1.42), (0.36, 0.30, 0.32), None, 24), ball((-0.18, -0.92, 1.30), (0.28, 0.26, 0.26), None, 20), ball((0.06, -1.03, 1.70), (0.25, 0.23, 0.13), None, 20)]
    bag = melt(bag, 0.03, 1500, 'bag', 6, 'sack'); apply(bag, 'DISPLACE', strength=0.05, texture=clouds(0.35)); o.append(bag)
    o.append(ring((0.06, -1.03, 1.77), 0.25, 0.23, 0.030, 'sack', 24, 8)); o.append(ring((0.06, -1.03, 1.70), 0.235, 0.215, 0.014, 'satin_gold', 24, 6))
    o += gift((0.26, 0.22, 0.20), 'paper_stripes', 'satin_red', 0.03, (0.14, -1.10, 1.74), Matrix.Rotation(0.35, 4, 'Y') @ Matrix.Rotation(0.5, 4, 'Z'), 4, 1, 3)
    o += gift((0.22, 0.22, 0.24), 'paper_flakes', 'satin_cream', 0.028, (-0.08, -0.98, 1.72), Matrix.Rotation(-0.30, 4, 'X') @ Matrix.Rotation(0.2, 4, 'Z'), 4, 1, 4)
    o += gift((0.34, 0.26, 0.24), 'paper_plaid', 'satin_gold', 0.034, (-0.36, -0.86, 1.22), Matrix.Rotation(0.28, 4, 'Y'), 4, 1, 5)
    o += gift((0.30, 0.30, 0.22), 'paper_trees', 'satin_red', 0.032, (0.40, -0.80, 1.14), Matrix.Rotation(-0.22, 4, 'Y') @ Matrix.Rotation(0.4, 4, 'Z'), 4, 1, 6)
    o.append(cane((0.24, -0.86, 1.62), 0.42, 0.022, Matrix.Rotation(0.25, 4, 'Y')))
    o.append(cane((-0.02, -1.16, 1.66), 0.40, 0.022, Matrix.Rotation(-0.35, 4, 'Y') @ Matrix.Rotation(2.2, 4, 'Z')))
    # little lights along the rim, over the back and over the dash
    k = 0; names = ('Bulb_Warm', 'Bulb_Red', 'Bulb_Warm', 'Bulb_Green', 'Bulb_Warm', 'Bulb_Blue')
    for sx in (-1, 1):
        line = rim(sx, 0.045, 30, 0.93)
        o.append(tube([(p[0], p[1], p[2] - 0.012 * (i % 2)) for i, p in enumerate(line)], 0.004, 'black_leather', 4))
        for p in line[::1]: bulbs.append((names[k % 6], ico((p[0] + sx * 0.012, p[1], p[2] - 0.022), 0.019, None))); k += 1
    for y, z, s in ((-1.66, 1.62, 1), (1.52, 1.26, -1)):
        for x in np.linspace(-0.52, 0.52, 10): bulbs.append((names[k % 6], ico((float(x), y, z + 0.05 * (1 - (x / 0.52) ** 2)), 0.019, None))); k += 1
    return o, bulbs


def clouds(size):
    t = bpy.data.textures.new('clouds', 'CLOUDS'); t.noise_scale = size
    return t


# A candy cane that stands on `at`, h high. The stripes are painted on the points.
def cane(at, h, r, rot=None, seg=18, name='cane'):
    hook = h * 0.20
    pts = [(0, 0, z) for z in np.linspace(0, h - hook, 26)] + [(0, hook - math.cos(a) * hook, h - hook + math.sin(a) * hook) for a in np.linspace(0.12, math.pi * 1.06, 26)]
    pts = [tuple(map(float, p)) for p in pts]
    n = len(pts); d = [0.0]
    for a, b in zip(pts, pts[1:]): d.append(d[-1] + (Vector(b) - Vector(a)).length)
    o = tube(pts, [r * 0.8] + [r] * (n - 2) + [r * 0.8], 'white_strip', seg, name=name, up=(1, 0, 0))
    apply(o, 'SUBSURF', levels=1, render_levels=1)
    c = o.data.color_attributes.new('Fur', 'FLOAT_COLOR', 'POINT'); P = np.array(pts)
    for v in o.data.vertices:
        q = np.array(v.co); i = int(np.argmin(((P - q) ** 2).sum(1)))
        a = P[max(0, i - 1)]; b = P[min(n - 1, i + 1)]; t = (b - a) / max(1e-9, np.linalg.norm(b - a))
        w = q - P[i]; s = d[i] + float(w @ t); e = np.array((1.0, 0, 0)); f = np.cross(t, e)
        ang = math.atan2(float(w @ f), float(w @ e)); u = (s / (r * 5.2) + ang / (2 * math.pi)) % 1
        red = u < 0.46
        c.data[v.index].color = (0.50, 0.012, 0.02, 1) if red else (0.88, 0.85, 0.80, 1)
    o.data.transform(Matrix.Translation(at) @ (rot or Matrix.Identity(4)))
    return o


def santa():
    o = []
    v = [ball((0, -0.03, 1.28), (0.27, 0.24, 0.30), None), ball((0, 0.07, 1.22), (0.285, 0.27, 0.25), None), ball((0, -0.03, 1.47), (0.245, 0.18, 0.17), None)]
    for s in (-1, 1):
        v += [ball((s * 0.23, -0.02, 1.52), 0.105, None), tube([(s * 0.13, 0.04, 1.09), (s * 0.19, 0.46, 1.11)], [0.125, 0.098], None, 14), ball((s * 0.19, 0.46, 1.11), 0.099, None),
              tube([(s * 0.19, 0.46, 1.11), (s * 0.20, 0.62, 0.80)], [0.098, 0.080], None, 14),
              tube([(s * 0.24, -0.02, 1.52), (s * 0.35, 0.15, 1.29)], [0.098, 0.080], None, 12), ball((s * 0.35, 0.15, 1.29), 0.081, None), tube([(s * 0.35, 0.15, 1.29), (s * 0.235, 0.43, 1.35)], [0.080, 0.064], None, 12)]
    body = melt(v, 0.020, 2600, 'suit', 5, 'velvet_red'); apply(body, 'DISPLACE', strength=0.022, texture=clouds(0.12)); o.append(body)
    fur = []
    for s in (-1, 1):
        o.append(tube([(s * 0.20, 0.595, 0.84), (s * 0.20, 0.655, 0.66)], [0.090, 0.082], 'black_leather', 14))
        o.append(ball((s * 0.20, 0.755, 0.595), (0.078, 0.165, 0.070), 'black_leather', 16))
        o.append(ball((s * 0.225, 0.505, 1.365), (0.066, 0.076, 0.062), 'black_leather', 14)); o.append(ball((s * 0.175, 0.485, 1.395), (0.026, 0.040, 0.028), 'black_leather', 10))
        fur.append(ring((s * 0.20, 0.60, 0.835), 0.092, 0.092, 0.036, None, 18, 8, tilt=-0.35))
        fur.append(tube([(s * 0.262, 0.355, 1.335), (s * 0.236, 0.43, 1.352)], [0.080, 0.078], None, 14))
    fur.append(tube([(0, 0.150, 1.60), (0, 0.245, 1.47), (0, 0.325, 1.33), (0, 0.345, 1.20), (0, 0.315, 1.08)], (0.050, 0.030), None, 10, 5))
    fur.append(ring((0, 0.045, 1.045), 0.275, 0.275, 0.050, None, 30, 8))
    fur.append(ring((0, 0.005, 1.60), 0.145, 0.135, 0.042, None, 22, 8))
    f = melt(fur, 0.017, 2400, 'trim', 2, 'fur_white'); apply(f, 'DISPLACE', strength=0.030, texture=clouds(0.05)); o.append(f)
    # belt
    o.append(ring((0, 0.040, 1.185), 0.292, 0.300, (0.014, 0.042), 'black_leather', 34, 8)); o.append(box((0, 0.352, 1.185), (0.120, 0.024, 0.100), 'gold', 0.008)); o.append(box((0, 0.362, 1.185), (0.074, 0.018, 0.058), 'black_leather', 0.004))
    # head
    o.append(ball((0, 0.035, 1.775), (0.108, 0.122, 0.130), 'skin', 24))
    o.append(ball((0, 0.170, 1.765), (0.026, 0.028, 0.025), 'rosy', 12))
    for s in (-1, 1):
        o.append(ball((s * 0.055, 0.128, 1.745), (0.034, 0.026, 0.028), 'rosy', 12)); o.append(ball((s * 0.042, 0.146, 1.798), (0.013, 0.012, 0.014), 'eye', 10)); o.append(ball((s * 0.108, 0.030, 1.775), (0.018, 0.028, 0.034), 'skin', 10))
        o.append(tube([(s * 0.020, 0.158, 1.822), (s * 0.048, 0.152, 1.834), (s * 0.078, 0.130, 1.822)], [0.008, 0.013, 0.006], 'beard', 8, 4))
    b = [ball((0, 0.095, 1.655), (0.118, 0.078, 0.120), None), ball((0, 0.145, 1.560), (0.098, 0.062, 0.110), None), ball((0, 0.175, 1.475), (0.055, 0.042, 0.080), None), ball((0, -0.020, 1.755), (0.120, 0.112, 0.120), None)]
    for s in (-1, 1): b += [ball((s * 0.098, 0.060, 1.720), (0.034, 0.052, 0.082), None), tube([(0, 0.176, 1.738), (s * 0.055, 0.166, 1.722), (s * 0.115, 0.120, 1.700)], [0.024, 0.026, 0.008], None, 10, 4)]
    b = melt(b, 0.014, 2000, 'beard', 2, 'beard'); apply(b, 'DISPLACE', strength=0.026, texture=clouds(0.045)); o.append(b)
    # cap
    o.append(tube([(0, 0.020, 1.835), (0, 0.000, 1.920), (0.015, -0.050, 2.010), (0.045, -0.140, 2.045), (0.085, -0.225, 1.990), (0.105, -0.270, 1.900)], [0.128, 0.118, 0.086, 0.058, 0.036, 0.022], 'velvet_red', 18, 5, up=(1, 0, 0)))
    band = [ring((0, 0.022, 1.850), 0.122, 0.130, 0.032, None, 24, 8, tilt=0.10), ball((0.110, -0.285, 1.862), 0.046, None, 14)]
    band = melt(band, 0.013, 1100, 'band', 1, 'fur_white'); apply(band, 'DISPLACE', strength=0.022, texture=clouds(0.035)); o.append(band)
    # reins from his hands over the dash
    for s in (-1, 1): o.append(tube([(s * 0.225, 0.50, 1.365), (s * 0.24, 0.95, 1.33), (s * 0.30, 1.50, 1.40), (s * 0.44, 2.30, 1.26), (s * 0.62, 3.05, 1.20)], 0.009, 'leather', 6, 6))
    return o


# ---------------------------------------------------------------------------------------------------------------
# One reindeer, with the bones it moves by
# ---------------------------------------------------------------------------------------------------------------
BONES = [('Body', None, (0, 0, 1.03)), ('Neck', 'Body', (0, 0.46, 1.16)), ('Head', 'Neck', (0, 0.80, 1.60)),
         ('FL', 'Body', (-0.13, 0.40, 0.92)), ('FL2', 'FL', (-0.125, 0.38, 0.45)), ('FR', 'Body', (0.13, 0.40, 0.92)), ('FR2', 'FR', (0.125, 0.38, 0.45)),
         ('BL', 'Body', (-0.13, -0.46, 0.98)), ('BL2', 'BL', (-0.125, -0.58, 0.50)), ('BR', 'Body', (0.13, -0.46, 0.98)), ('BR2', 'BR', (0.125, -0.58, 0.50))]
IDS = {b[0]: i for i, b in enumerate(BONES)}


def step(x, a, b):
    t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t)


def bones_of(p):
    x, y, z = p
    if z > 1.24 and y > 0.55 or (z > 1.05 and y > 0.62):
        h = step(y * 0.6 + z * 0.8, 1.72, 1.86)
        if h > 0: return (IDS['Neck'], IDS['Head'], h)
        return (IDS['Body'], IDS['Neck'], step(y * 0.7 + z * 0.7, 1.16, 1.40))
    front = y > -0.05
    side = 'L' if x < 0 else 'R'
    leg = ('F' if front else 'B') + side
    top = 0.92 if front else 0.98
    knee = 0.45 if front else 0.50
    if z < knee + 0.07: return (IDS[leg], IDS[leg + '2'], 1 - step(z, knee - 0.07, knee + 0.07))
    if front and abs(y - 0.40) > 0.24 or not front and abs(y + 0.48) > 0.30: return (0, 0, 0.0)
    return (IDS['Body'], IDS[leg], 1 - step(z, top - 0.24, top + 0.04))


def deer():
    p = [tube([(0, -0.66, 1.04), (0, -0.56, 1.06), (0, -0.30, 1.05), (0, 0.0, 1.015), (0, 0.28, 1.02), (0, 0.48, 1.07), (0, 0.60, 1.13)], [(0.09, 0.13), (0.165, 0.20), (0.20, 0.215), (0.212, 0.23), (0.195, 0.245), (0.145, 0.22), (0.09, 0.14)], None, 22, 5),
         tube([(0, 0.40, 1.12), (0, 0.60, 1.29), (0, 0.74, 1.47), (0, 0.82, 1.60)], [(0.125, 0.20), (0.098, 0.155), (0.078, 0.115), (0.070, 0.088)], None, 18, 5),
         tube([(0, 0.77, 1.62), (0, 0.90, 1.635), (0, 1.02, 1.585), (0, 1.14, 1.525), (0, 1.215, 1.490)], [(0.070, 0.080), (0.076, 0.084), (0.057, 0.063), (0.045, 0.050), (0.040, 0.040)], None, 16, 5),
         tube([(0, 0.58, 0.99), (0, 0.72, 1.13), (0, 0.82, 1.33), (0, 0.86, 1.48)], [(0.035, 0.05), (0.062, 0.085), (0.052, 0.070), (0.035, 0.04)], None, 12, 5),
         tube([(0, -0.66, 1.12), (0, -0.755, 1.06), (0, -0.775, 0.97)], [0.045, 0.050, 0.014], None, 10, 4)]
    for s in (-1, 1):
        p += [tube([(s * 0.11, 0.42, 1.02), (s * 0.135, 0.37, 0.74), (s * 0.125, 0.395, 0.45), (s * 0.122, 0.37, 0.15), (s * 0.122, 0.395, 0.06)], [(0.085, 0.115), (0.058, 0.070), (0.042, 0.046), (0.030, 0.032), (0.038, 0.040)], None, 12, 5),
              tube([(s * 0.10, -0.44, 1.04), (s * 0.140, -0.38, 0.78), (s * 0.128, -0.585, 0.50), (s * 0.122, -0.545, 0.16), (s * 0.122, -0.510, 0.06)], [(0.110, 0.175), (0.075, 0.105), (0.042, 0.050), (0.031, 0.034), (0.038, 0.040)], None, 12, 5),
              tube([(s * 0.055, 0.815, 1.675), (s * 0.135, 0.765, 1.700), (s * 0.200, 0.735, 1.690)], [(0.030, 0.014), (0.040, 0.016), (0.008, 0.006)], None, 10, 4)]
    body = melt(p, 0.0165, 4200, 'deer_body', 4, 'deer_fur')
    c = body.data.color_attributes.new('Fur', 'FLOAT_COLOR', 'POINT')
    brown, dark, pale, cream = np.array((0.155, 0.085, 0.045)), np.array((0.060, 0.034, 0.021)), np.array((0.34, 0.255, 0.175)), np.array((0.62, 0.55, 0.45))
    for v in body.data.vertices:
        x, y, z = v.co
        k = brown.copy()
        k = k + (dark - k) * step(z, 1.16, 1.30) * (1 - step(y, 0.40, 0.62)) * 0.55                          # dark along the back
        k = k + (pale - k) * (1 - step(z, 0.80, 0.98)) * (1 - step(abs(y + 0.05), 0.28, 0.42))                # pale belly
        k = k + (cream - k) * step(y - (z - 1.0) * 0.55, 0.40, 0.56) * (1 - step(z, 1.44, 1.58)) * step(z, 0.86, 1.02)     # white mane
        if y > 0.80 and z > 1.45: k = k + (dark - k) * step(y, 0.98, 1.14) * 0.6
        if z < 0.80: k = k + (dark - k) * (1 - step(z, 0.30, 0.78)) * 0.75
        if z < 0.12: k = k + (np.array((0.02, 0.016, 0.013)) - k) * (1 - step(z, 0.075, 0.105))
        if z < 0.24 and z > 0.10: k = k + (cream - k) * 0.55 * step(z, 0.10, 0.13) * (1 - step(z, 0.17, 0.24))
        if y < -0.60: k = k + (cream - k) * step(-y, 0.63, 0.70)
        c.data[v.index].color = (*map(float, k), 1)
    head, harness = [], []
    for s in (-1, 1):
        head += [tube([(s * 0.040, 0.815, 1.690), (s * 0.120, 0.700, 1.830), (s * 0.255, 0.610, 2.000), (s * 0.325, 0.650, 2.200), (s * 0.275, 0.790, 2.360)], [0.021, 0.020, 0.017, 0.014, 0.004], 'antler', 8, 5),
                 tube([(s * 0.060, 0.780, 1.735), (s * 0.070, 0.920, 1.790), (s * 0.045, 1.020, 1.890)], [0.015, 0.012, 0.004], 'antler', 7, 4),
                 tube([(s * 0.215, 0.635, 1.945), (s * 0.255, 0.780, 2.010), (s * 0.235, 0.900, 2.110)], [0.014, 0.011, 0.004], 'antler', 7, 4),
                 tube([(s * 0.300, 0.620, 2.110), (s * 0.375, 0.520, 2.200), (s * 0.385, 0.520, 2.310)], [0.013, 0.010, 0.004], 'antler', 7, 4),
                 tube([(s * 0.322, 0.690, 2.255), (s * 0.375, 0.760, 2.330), (s * 0.380, 0.850, 2.400)], [0.012, 0.009, 0.003], 'antler', 7, 4),
                 ball((s * 0.068, 0.925, 1.662), 0.0145, 'eye', 10)]
        head.append(tube([(s * 0.070, 0.90, 1.700), (s * 0.083, 0.93, 1.60), (s * 0.052, 1.06, 1.545), (0, 1.075, 1.60)], 0.0085, 'red_leather', 6, 5))
    head.append(ball((0, 1.232, 1.497), (0.033, 0.022, 0.028), 'eye', 12))
    collar = [(math.cos(a) * 0.170, 0.50 - math.sin(a) * 0.115, 1.175 + math.sin(a) * 0.250) for a in np.linspace(0, 2 * math.pi, 26)[:-1]]
    harness.append(tube([tuple(map(float, q)) for q in collar], (0.020, 0.030), 'red_leather', 8, close=True, up=(0, 1, 0)))
    for a in np.linspace(math.pi * 1.10, math.pi * 1.90, 7): harness.append(ball((math.cos(a) * 0.178, 0.525 - math.sin(a) * 0.115, 1.170 + math.sin(a) * 0.262), 0.022, 'gold', 10))
    girth = [(math.cos(a) * 0.222, 0.21, 1.018 + math.sin(a) * 0.250) for a in np.linspace(0, 2 * math.pi, 26)[:-1]]
    harness.append(tube([tuple(map(float, q)) for q in girth], (0.030, 0.010), 'red_leather', 8, close=True, up=(0, 1, 0)))
    def cover(grow):
        def f(u, v):
            a = math.radians(24 + 132 * u); y = -0.27 + 0.40 * v
            return (math.cos(a) * (0.218 + grow), y, 1.030 + math.sin(a) * (0.236 + grow) + 0.012 * math.cos(y * 4))
        return f
    harness.append(sheet(cover(0.006), 16, 6, 'velvet_red', 0.012))
    for v in (0, 1): harness.append(tube([cover(0.012)(u, v) for u in np.linspace(0, 1, 17)], (0.014, 0.008), 'satin_gold', 6))
    for u in (0, 1): harness.append(tube([cover(0.012)(u, v) for v in np.linspace(0, 1, 7)], (0.012, 0.008), 'satin_gold', 6))
    for s in (-1, 1): harness.append(tube([(s * 0.172, 0.47, 1.10), (s * 0.224, 0.21, 1.045), (s * 0.224, -0.20, 1.040), (s * 0.215, -0.62, 1.06)], (0.006, 0.018), 'red_leather', 6, 4))
    o = join([body] + head + harness, 'Reindeer')
    parts = {}
    w = []
    for v in o.data.vertices:
        x, y, z = v.co
        w.append(bones_of((x, y, z)))
    # antlers, eyes and what the head wears stay with the head; the harness with the body
    slots = [m.name for m in o.data.materials]
    for f in o.data.polygons:
        m = slots[f.material_index]
        for vi in f.vertices:
            x, y, z = o.data.vertices[vi].co
            if m in ('antler', 'eye') or (m == 'red_leather' and y > 0.80): w[vi] = (IDS['Head'], IDS['Head'], 0.0)
            elif m in ('gold', 'red_leather', 'velvet_red', 'satin_gold'): w[vi] = (0, 0, 0.0)
    return o, w


# Flying: the front legs reach, the hind legs push off. One round in 0.9 s, 12 keys.
def gallop():
    keys = {}
    def wave(mid, amp, phase): return [mid + amp * math.sin(2 * math.pi * (i / 12) + phase) for i in range(13)]
    # turning about x in Unity: more = the leg swings back
    keys['FL'] = wave(-28, 30, 0.0); keys['FR'] = wave(-28, 30, 0.7)
    keys['FL2'] = wave(46, 34, 0.9); keys['FR2'] = wave(46, 34, 1.6)
    keys['BL'] = wave(16, 30, 3.0); keys['BR'] = wave(16, 30, 3.6)
    keys['BL2'] = wave(-6, 30, 2.0); keys['BR2'] = wave(-6, 30, 2.6)
    keys['Neck'] = wave(4, 5, 1.2); keys['Head'] = wave(-3, 5, 2.4); keys['Body'] = wave(0, 4, 0.4)
    return dict(length=0.9, keys=[dict(bone=k, angle=[round(a, 3) for a in v]) for k, v in keys.items()], lift=[round(0.05 * math.sin(2 * math.pi * i / 12 + 1.9), 4) for i in range(13)])


# ---------------------------------------------------------------------------------------------------------------
# What ties the team together: ropes, cross bars and a string of lights. TEAM is where each pair stands.
# ---------------------------------------------------------------------------------------------------------------
TEAM = [(4.10, 0.00), (6.35, 0.10), (8.60, 0.24), (10.85, 0.42)]        # forward, higher
ASIDE = 0.60


def traces():
    o, bulbs = [], []
    line = [(1.50, 0.62)] + [(y, 1.02 + h) for y, h in TEAM]
    path = curve([(0, a, b) for a, b in line] + [(0, TEAM[-1][0] + 0.45, TEAM[-1][1] + 1.10)], 14)
    for s in (-1, 1): o.append(tube([(s * 0.055, p[1], p[2]) for p in path], 0.016, 'red_leather', 6))
    for y, h in TEAM:
        by, bz = y - 0.98, 1.00 + h
        o.append(tube([(-0.92, by, bz), (0, by - 0.03, bz), (0.92, by, bz)], [0.018, 0.028, 0.018], 'wood', 8, 4))
        for x in (-0.92, 0.92, 0): o.append(ball((x, by - (0.03 if x == 0 else 0), bz), 0.034, 'gold', 10))
        for s in (-1, 1):
            for t in (-1, 1): o.append(tube([(s * ASIDE + t * 0.215, by, bz), (s * ASIDE + t * 0.220, y - 0.60, 1.06 + h)], 0.012, 'red_leather', 6))
            o.append(tube([(0, y + 0.42, 1.06 + h), (s * 0.24, y + 0.46, 1.03 + h), (s * (ASIDE - 0.17), y + 0.50, 1.10 + h)], 0.012, 'red_leather', 6, 4))
    k = 0; names = ('Bulb_Warm', 'Bulb_Red', 'Bulb_Warm', 'Bulb_Green', 'Bulb_Warm', 'Bulb_Blue')
    d = 0.0; last = Vector(path[0])
    for p in path[1:]:
        q = Vector(p); d += (q - last).length; last = q
        if d >= 0.20: bulbs.append((names[k % 6], ico((0.0, q.y, q.z + 0.035), 0.022, None))); k += 1; d = 0.0
    return o, bulbs
