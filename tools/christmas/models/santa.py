# d8-christmas models: Santa on the box of his sleigh. A fine model (face, locks of beard and hair, folds in the cloth, fur,
# stitched leather) whose colors and relief are baked onto a light one.
import math
import random
import numpy as np
import bpy
import bmesh
from mathutils import Matrix, Vector
from lib import apply, ball, bake_parts, box, curve, join, MAKERS, melt, obj, ring, sheet, tris, tube, use_baked
from deco import displaced
from patterns import along

AXIS = (0.0, 0.045)          # the middle of his body, seen from above


# ------------------------------------------------------------------ materials
def near(n, at, lo, hi):      # 1 at the place, 0 further than hi
    d = n.new('ShaderNodeVectorMath'); d.operation = 'DISTANCE'; n.link(n.co, d.inputs[0]); d.inputs[1].default_value = at
    return n.math('SUBTRACT', 1, n.ramp(d.outputs['Value'], lo, hi))


def most(n, l):
    v = l[0]
    for x in l[1:]: v = n.math('MAXIMUM', v, x)
    return v


def santa_skin(n):
    red = most(n, [near(n, (0, 0.175, 1.758), 0.006, 0.034)] + [near(n, (s * 0.050, 0.122, 1.757), 0.008, 0.040) for s in (-1, 1)])
    dark = most(n, [near(n, (s * 0.034, 0.118, 1.790), 0.012, 0.028) for s in (-1, 1)])
    c = n.mix(n.noise(26, 6), (0.40, 0.195, 0.120), (0.56, 0.300, 0.200)); c = n.mix(n.math('MULTIPLY', red, 0.72), c, (0.54, 0.110, 0.070)); c = n.mix(n.math('MULTIPLY', dark, 0.38), c, (0.24, 0.085, 0.060))
    c = n.mix(n.math('MULTIPLY', n.ramp(n.noise(160, 3), 0.62, 0.70), 0.35), c, (0.30, 0.10, 0.06)); c = n.mix(n.math('MULTIPLY', n.ramp(n.noise(9, 7), 0.55, 0.75), 0.30), c, (0.22, 0.12, 0.075))
    return n.done(c, n.math('ADD', 0.42, n.math('MULTIPLY', n.noise(60, 5), 0.22)), 0.0, n.math('ADD', n.math('MULTIPLY', n.noise(420, 4), 0.8), n.math('MULTIPLY', n.noise(1100, 2), 0.5)), 0.5, 0.0009)


def santa_eye(n):
    def d(r): return most(n, [near(n, (s * 0.0335, 0.1215, 1.7885), r * 0.92, r) for s in (-1, 1)])
    c = n.mix(n.ramp(n.noise(140, 6), 0.55, 0.75), (0.72, 0.68, 0.64), (0.62, 0.36, 0.31)); c = n.mix(d(0.0072), c, n.mix(n.noise(900, 3), (0.055, 0.125, 0.205), (0.17, 0.31, 0.42))); c = n.mix(n.math('SUBTRACT', d(0.0074), d(0.0064)), c, (0.02, 0.035, 0.05))
    return n.done(n.mix(d(0.0032), c, (0.004, 0.004, 0.004)), 0.06, 0.0)


def strands(dark, light, across=26.0):
    def make(n):
        uv = n.new('ShaderNodeUVMap'); uv.uv_map = 'Own'; g = n.new('ShaderNodeSeparateXYZ'); n.link(uv.outputs[0], g.inputs[0]); mp = n.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (across, 1.5, 1); n.link(uv.outputs[0], mp.inputs['Vector'])
        t = n.new('ShaderNodeTexNoise'); t.inputs['Scale'].default_value = 1.0; t.inputs['Detail'].default_value = 5; t.inputs['Roughness'].default_value = 0.7; n.link(mp.outputs[0], t.inputs['Vector']); f = t.outputs[0]
        c = n.mix(n.ramp(f, 0.36, 0.62), dark, light); c = n.mix(n.math('MULTIPLY', n.math('SUBTRACT', 1, n.ramp(g.outputs[1], 0.0, 0.055)), 0.55), c, tuple(x * 0.55 for x in dark))
        return n.done(n.mix(n.math('MULTIPLY', n.ramp(n.noise(12, 5), 0.5, 0.75), 0.28), c, (0.42, 0.34, 0.24)), 0.62, 0.0, f, 1.0, 0.0030)
    return make


def santa_suit(n):
    w = n.noise(700, 3); hollow = n.math('SUBTRACT', 1, n.edges(0.42, 0.50)); high = n.edges(0.505, 0.57); c = n.mix(n.noise(7, 6), (0.235, 0.0075, 0.0105), (0.375, 0.0150, 0.0180)); c = n.mix(n.math('MULTIPLY', hollow, 0.62), c, (0.070, 0.003, 0.005)); c = n.mix(n.math('MULTIPLY', high, 0.40), c, (0.50, 0.050, 0.045))
    c = n.mix(n.math('MULTIPLY', n.ramp(n.noise(15, 9, None, 0.7), 0.56, 0.74), 0.38), c, (0.13, 0.070, 0.045)); return n.done(c, 0.90, 0.0, n.math('ADD', n.math('MULTIPLY', w, 0.7), n.math('MULTIPLY', n.noise(170, 5), 0.6)), 0.45, 0.0014)


def santa_leather(n):
    f = n.noise(120, 7, None, 0.66); worn = n.math('MULTIPLY', n.edges(0.505, 0.56), n.ramp(n.noise(22, 7), 0.32, 0.6)); c = n.mix(n.noise(11, 6), (0.014, 0.011, 0.010), (0.040, 0.030, 0.024)); return n.done(n.mix(n.math('MULTIPLY', worn, 0.8), c, (0.165, 0.092, 0.050)), n.math('ADD', 0.36, n.math('MULTIPLY', f, 0.34)), 0.0, f, 0.75, 0.0018)


def setup():
    MAKERS.update(santa_skin=santa_skin, santa_eye=santa_eye, santa_suit=santa_suit, santa_leather=santa_leather, santa_beard=strands((0.44, 0.405, 0.355), (0.88, 0.855, 0.80)), santa_brow=strands((0.36, 0.33, 0.29), (0.80, 0.77, 0.71), 14))


# ------------------------------------------------------------------ shapes
def vertices(o): c = np.empty(len(o.data.vertices) * 3, np.float32); o.data.vertices.foreach_get('co', c); return c.reshape(-1, 3).astype(float)
def normals(o): c = np.empty(len(o.data.vertices) * 3, np.float32); o.data.vertices.foreach_get('normal', c); return c.reshape(-1, 3).astype(float)
def put(o, c): o.data.vertices.foreach_set('co', c.astype(np.float32).ravel()); o.data.update()


def wobble(p, s, seed):       # smooth noise without a texture
    r = np.random.default_rng(seed); v = np.zeros(len(p))
    for i in range(7): k = r.normal(size=3); k *= (0.6 + 0.35 * i) / np.linalg.norm(k); v += np.sin(p @ k / s * 2 * np.pi + r.uniform(0, 6.28)) / (1 + 0.35 * i)
    return v / 3.2


# Folds round a joint: at = the place, d = the way the limb goes there, w = how far they reach, a = how deep, k = folds a metre.
def folds(o, joints):
    p, n = vertices(o), normals(o); h = np.zeros(len(p))
    for i, (at, d, w, a, k) in enumerate(joints):
        q = p - np.array(at); d = np.array(d, float); d /= np.linalg.norm(d); t = q @ d + 0.018 * wobble(p, 0.16, i * 3 + 1) * 1.6; r = np.linalg.norm(q, axis=1); s = np.sin(2 * np.pi * (k * t + 0.9 * wobble(p, 0.11, i * 3 + 2))); h += a * np.exp(-(r / w) ** 2) * (np.abs(s) ** 0.7 * np.sign(s) * 0.5 + 0.1) * (0.65 + 0.5 * wobble(p, 0.09, i * 3 + 3))
    put(o, p + n * h[:, None]); return o


def hit(o, a, d): ok, at, n, _ = o.ray_cast(Vector(a), Vector(d).normalized()); return (at, n) if ok else (None, None)


LIGHT = {}                   # the light shape of each lock


# One lock of hair: starts at p, goes along d, falls, and curls at its end.
def lock(p, d, length, w, rnd, fall=0.5, curl=0.5, mat='santa_beard', flat=0.55, seg=9, n=13):
    p = np.array(p, float); d = np.array(d, float); d /= np.linalg.norm(d); side = np.cross(d, (0, 0, 1.0)); side /= max(1e-6, np.linalg.norm(side)); pts = [p.copy()]; ph = rnd.uniform(0, 6.28); amp = rnd.uniform(0.6, 1.3) * curl
    for i in range(n - 1):
        t = i / (n - 1); v = d * (1 - fall * t) + np.array((0, 0, -1.0)) * fall * t * 1.5 + side * math.sin(ph + t * 6.5) * amp * (0.25 + 0.9 * t) * 0.55; v /= np.linalg.norm(v); p = p + v * length / (n - 1); pts.append(p.copy())
    r = [w * (0.62 + 0.75 * math.sin(math.pi * min(1, (i / (n - 1)) * 0.78 + 0.16))) * (1 - (i / (n - 1)) ** 3.2) + 0.0006 for i in range(n)]
    o = along(tube([tuple(q) for q in pts], [(q, q * flat) for q in r], mat, seg, up=(0.1, 0.9, 0.35)), seg, 0.30, 1); LIGHT[o.name] = ([tuple(pts[i]) for i in np.linspace(0, n - 1, 5).astype(int)], [(r[i] * 1.12, r[i] * flat * 1.12) for i in np.linspace(0, n - 1, 5).astype(int)])
    return o


def head(rnd):
    s_ = (-1, 1); v = [ball((0, 0.012, 1.803), (0.082, 0.098, 0.098), None, 28), ball((0, 0.052, 1.765), (0.071, 0.072, 0.093), None, 28), ball((0, 0.058, 1.705), (0.060, 0.062, 0.045), None, 24), tube([(-0.066, 0.092, 1.809), (-0.032, 0.116, 1.818), (0, 0.119, 1.812), (0.032, 0.116, 1.818), (0.066, 0.092, 1.809)], [(0.010, 0.009), (0.014, 0.011), (0.011, 0.009), (0.014, 0.011), (0.010, 0.009)], None, 12, 5),
         tube([(0, 0.112, 1.812), (0, 0.129, 1.790), (0, 0.148, 1.770), (0, 0.158, 1.758)], [0.0095, 0.0115, 0.0165, 0.0195], None, 14, 5), ball((0, 0.1605, 1.7575), (0.0215, 0.0200, 0.0190), None, 18), tube([(-0.022, 0.108, 1.722), (0, 0.120, 1.7185), (0.022, 0.108, 1.722)], [0.004, 0.0072, 0.004], None, 10, 5)]
    for s in s_:
        v += [ball((s * 0.0178, 0.1455, 1.7535), (0.0118, 0.0150, 0.0112), None, 14), ball((s * 0.048, 0.094, 1.7560), (0.031, 0.029, 0.027), None, 20), ball((s * 0.034, 0.1005, 1.7895), 0.0185, None, 18), ball((s * 0.036, 0.1070, 1.7690), (0.0195, 0.0120, 0.0070), None, 14), ball((s * 0.0835, 0.004, 1.775), (0.012, 0.021, 0.034), None, 14), ball((s * 0.060, 0.055, 1.735), (0.026, 0.048, 0.048), None, 18)]
    h = melt(v, 0.0024, 0, 'head', 4)
    for s in s_:                                                              # room for the eyes
        cut = ball((s * 0.0335, 0.1285, 1.7885), (0.0152, 0.0165, 0.0102), None, 22); apply(h, 'BOOLEAN', operation='DIFFERENCE', object=cut, solver='FLOAT'); bpy.data.objects.remove(cut)
    h.data.materials.clear(); h.data.materials.append(lib_material('santa_skin')); p, n = vertices(h), normals(h); d = np.zeros(len(p))
    for s in s_:                                                              # laughter lines beside the eyes, and folds from the nose
        q = p - np.array((s * 0.050, 0.104, 1.788)); r = np.hypot(q[:, 0], q[:, 2]); a = np.arctan2(q[:, 2], q[:, 0] * s); m = np.clip((r - 0.005) / 0.006, 0, 1) * np.clip((0.032 - r) / 0.012, 0, 1) * (np.abs(a) < 1.0); d -= 0.0011 * m * np.maximum(0, np.cos(a * 11)) ** 2
        for x0, z0, x1, z1, w, k in ((0.024, 1.762, 0.044, 1.728, 0.0034, 0.0022), (0.022, 1.779, 0.052, 1.777, 0.0022, 0.0011)): A = np.array((s * x0, z0)); B = np.array((s * x1, z1)); e = B - A; q2 = p[:, [0, 2]] - A; t = np.clip(q2 @ e / (e @ e), 0, 1); dist = np.linalg.norm(q2 - t[:, None] * e, axis=1); d -= k * np.exp(-(dist / w) ** 2) * (p[:, 1] > 0.06)
    for z in (1.834, 1.842): d -= 0.0009 * np.exp(-((p[:, 2] - z - 0.0025 * np.sin(p[:, 0] * 90)) / 0.0016) ** 2) * (p[:, 1] > 0.07)
    put(h, p + n * d[:, None]); eyes, lids = [], []
    for s in s_:
        c = np.array((s * 0.0335, 0.1065, 1.7885)); eyes.append(ball(tuple(c), 0.0150, 'santa_eye', 24))
        def lid(lo, hi, r):
            def f(u, w): az = (u - 0.5) * 2.5; el = math.radians(lo + (hi - lo) * w) * (1 - 0.20 * (abs(u - 0.5) * 2) ** 2.2); return tuple(c + np.array((math.sin(az) * math.cos(el), math.cos(az) * math.cos(el), math.sin(el))) * r)
            return f
        lids += [sheet(lid(25, 78, 0.0166), 18, 7, 'santa_skin', 0.0016), sheet(lid(-25, -70, 0.0164), 18, 6, 'santa_skin', 0.0016)]
    brows = [lock((s * (0.012 + 0.0060 * i), 0.1265 - 0.00085 * i ** 1.35, 1.8215 + 0.0016 * math.sin(i * 0.5) + 0.004 * (i / 9)), (s * 1.0, 0.45 - 0.04 * i, 0.55 - 0.13 * i), rnd.uniform(0.020, 0.028), 0.0042, rnd, 0.35, 0.3, 'santa_brow', 0.6, 7, 8) for s in s_ for i in range(10)]
    return h, eyes, lids, brows


def lib_material(name):
    from lib import material
    return material(name)


def beard(h, rnd):
    o = []
    def grow(p, d, l, w, fall=0.55, curl=0.5): o.append(lock(p, d, l, w, rnd, fall, curl))
    for row in range(7):                                                      # rows along the jaw, the lowest ones first
        t = row / 6
        for i in range(17 + 2 * (row % 2)):
            a = (i / (16 + 2 * (row % 2)) - 0.5) * 2 * (1.62 - 0.20 * t) + rnd.uniform(-0.05, 0.05); z = 1.690 + 0.050 * t + 0.050 * (abs(a) / 1.6) ** 1.6 * (0.6 + 0.7 * t); r = 0.060 + 0.010 * t; p = (math.sin(a) * (r + 0.018), 0.050 + math.cos(a) * (r + 0.012), z)
            if abs(a) < 0.30 and row > 4: continue                            # the mouth
            f = 1 - abs(a) / 2.1; grow(p, (math.sin(a) * 0.9, math.cos(a) * (0.55 + 0.5 * t) + 0.12, -0.55 - 0.3 * (1 - t)), (0.115 + 0.175 * f ** 1.5) * rnd.uniform(0.82, 1.12), 0.0155 * rnd.uniform(0.85, 1.2), 0.62, 0.55)
    for s in (-1, 1):                                                         # the moustache
        for i in range(15): t = i / 14; grow((s * (0.004 + 0.030 * t), 0.1475 - 0.020 * t ** 1.5 + rnd.uniform(-0.002, 0.003), 1.7365 - 0.004 * t + rnd.uniform(-0.004, 0.004)), (s * 1.0, 0.62 - 0.55 * t, -0.22 - 0.35 * t), rnd.uniform(0.070, 0.092), 0.0098 * rnd.uniform(0.9, 1.15), 0.28 + 0.2 * t, 0.45)
        for i in range(9): t = i / 8; grow((s * (0.082 + 0.004 * math.sin(i)), 0.058 - 0.060 * t, 1.800 - 0.022 * t), (s * 0.55, 0.20 - 0.30 * t, -1.0), rnd.uniform(0.085, 0.120), 0.0150, 0.7, 0.6)
    for i in range(30): a = math.pi + (i / 29 - 0.5) * 2.7; z = 1.815 - (i % 3) * 0.024; grow((math.sin(a) * 0.082, 0.010 + math.cos(a) * 0.092, z), (math.sin(a) * 0.55, math.cos(a) * 0.55, -1.0), rnd.uniform(0.100, 0.145), 0.0165, 0.75, 0.6)
    return o


def hand(s, rnd):                                                             # a gloved fist, thumb up, round the rein
    v = [ball((s * 0.243, 0.488, 1.360), (0.023, 0.042, 0.047), None, 20), tube([(s * 0.238, 0.470, 1.358), (s * 0.243, 0.392, 1.346)], [0.034, 0.038], None, 16), ball((s * 0.230, 0.470, 1.386), (0.024, 0.028, 0.022), None, 14)]
    for i, z in enumerate((1.394, 1.370, 1.346, 1.324)): r = (0.0130, 0.0134, 0.0128, 0.0114)[i]; v.append(tube([(s * 0.250, 0.498, z), (s * 0.249, 0.538, z + 0.002), (s * 0.228, 0.555, z), (s * 0.206, 0.543, z - 0.001), (s * 0.206, 0.519, z - 0.001)], [r * 1.06, r * 1.08, r, r * 0.96, r * 0.8], None, 12, 5)); v.append(ball((s * 0.250, 0.538, z + 0.001), r * 1.14, None, 12))
    v.append(tube([(s * 0.236, 0.462, 1.394), (s * 0.224, 0.498, 1.414), (s * 0.214, 0.528, 1.415), (s * 0.206, 0.546, 1.407)], [0.0150, 0.0145, 0.0138, 0.0105], None, 12, 5)); g = melt(v, 0.0028, 0, 'glove', 2); g.data.materials.clear(); g.data.materials.append(lib_material('santa_leather')); displaced(g, (0.030, 0.0035), (0.010, 0.0014))
    return folds(g, [((s * 0.237, 0.450, 1.356), (0, 1, 0), 0.040, 0.0040, 75), ((s * 0.249, 0.538, 1.36), (0, 1, 0.1), 0.030, 0.0022, 120)])


def fluff(o, a=0.016, b=0.0070): return displaced(o, (0.024, a), (0.0095, b))


def fine():
    setup(); rnd = random.Random(12); out = {}
    v = [ball((0, -0.03, 1.28), (0.27, 0.24, 0.30), None, 40), ball((0, 0.075, 1.225), (0.283, 0.272, 0.245), None, 40), ball((0, -0.03, 1.47), (0.235, 0.172, 0.165), None, 36), ball((0, -0.015, 1.60), (0.105, 0.100, 0.070), None, 24)]
    for s in (-1, 1): v += [ball((s * 0.218, -0.02, 1.515), (0.098, 0.094, 0.092), None, 24), tube([(s * 0.13, 0.04, 1.09), (s * 0.18, 0.26, 1.115), (s * 0.19, 0.46, 1.11)], [0.128, 0.112, 0.092], None, 24, 4), ball((s * 0.19, 0.46, 1.108), 0.093, None, 24), tube([(s * 0.19, 0.46, 1.11), (s * 0.20, 0.62, 0.80)], [0.090, 0.084], None, 22), tube([(s * 0.226, -0.02, 1.51), (s * 0.30, 0.07, 1.39), (s * 0.342, 0.145, 1.295)], [0.093, 0.082, 0.072], None, 20, 4), ball((s * 0.342, 0.145, 1.292), 0.074, None, 20), tube([(s * 0.342, 0.145, 1.292), (s * 0.29, 0.31, 1.325), (s * 0.247, 0.398, 1.345)], [0.072, 0.066, 0.052], None, 20, 4)]
    b = melt(v, 0.0075, 0, 'suit', 6); b.data.materials.clear(); b.data.materials.append(lib_material('santa_suit')); j = []
    for s in (-1, 1): j += [((s * 0.335, 0.150, 1.300), (s * -0.35, 1.0, 0.2), 0.105, 0.030, 19), ((s * 0.255, 0.030, 1.47), (s * 0.7, 0.5, -0.8), 0.110, 0.022, 17), ((s * 0.262, 0.330, 1.335), (s * -0.4, 1.0, 0.1), 0.055, 0.011, 30), ((s * 0.17, 0.200, 1.13), (0.25 * s, 1.0, 0.1), 0.120, 0.024, 17), ((s * 0.19, 0.500, 1.05), (0, 0.45, -1.0), 0.110, 0.030, 19), ((s * 0.16, -0.02, 1.36), (s * 0.5, 0.2, -1.0), 0.130, 0.018, 14)]
    j += [((0, 0.33, 1.13), (0.1, 0, -1), 0.14, 0.018, 20), ((0, 0.25, 1.40), (0.9, 0.1, -0.5), 0.16, 0.013, 13)]; folds(b, j); displaced(b, (0.16, 0.016), (0.050, 0.0045)); out['body'] = b
    # belt, just above his legs, close round his belly
    P, n, BZ = [], 56, 1.238
    def round_him(a):                                                         # the belly and the back without the legs
        best = 0.0
        for (cx, cy, cz), (rx, ry, rz) in (((0, 0.075, 1.225), (0.283, 0.272, 0.245)), ((0, -0.03, 1.28), (0.27, 0.24, 0.30))):
            k = math.sqrt(max(0.0, 1 - ((BZ - cz) / rz) ** 2)); ax, ay = math.sin(a) / (rx * k), math.cos(a) / (ry * k); ox, oy = (AXIS[0] - cx) / (rx * k), (AXIS[1] - cy) / (ry * k); A = ax * ax + ay * ay; B = ox * ax + oy * ay; C = ox * ox + oy * oy - 1; D = B * B - A * C
            if D > 0: best = max(best, (-B + math.sqrt(D)) / A)
        return best
    for i in range(n):
        a = 2 * math.pi * i / n; d = (math.sin(a), math.cos(a), 0); q, _ = hit(b, (AXIS[0] + d[0] * 0.8, AXIS[1] + d[1] * 0.8, BZ), (-d[0], -d[1], 0)); u = round_him(a); P.append(min(u + 0.030, max(u - 0.004, math.hypot(q[0] - AXIS[0], q[1] - AXIS[1]) if q else u)))
    P = np.array(P); P = np.maximum(P, np.roll(P, 1)); P = np.maximum(P, np.roll(P, -1)); P = (np.roll(P, 1) + P + np.roll(P, -1)) / 3 + 0.004; at = lambda i, dz=0.0, o=0.0: (AXIS[0] + math.sin(2 * math.pi * i / n) * (np.interp(i % n, np.arange(n + 1), np.append(P, P[0])) + o), AXIS[1] + math.cos(2 * math.pi * i / n) * (np.interp(i % n, np.arange(n + 1), np.append(P, P[0])) + o), BZ + dz)
    belt = [tube([at(i) for i in range(n)], (0.0055, 0.031), 'santa_leather', 12, close=True)]; front = at(0)[1]
    for i in range(0, n * 3): belt += [tube([at(i / 3 - 0.10, dz, 0.0050), at(i / 3, dz, 0.0068), at(i / 3 + 0.10, dz, 0.0050)], 0.0010, 'thread', 4) for dz in (-0.0250, 0.0250)]
    out['belt'] = belt; w, h = 0.056, 0.045; k = [(-w, -h), (0, -h), (w, -h), (w, 0), (w, h), (0, h), (-w, h), (-w, 0)]; buckle = [tube([(x, front + 0.014 - 0.6 * x * x, BZ + z) for x, z in k], (0.0085, 0.0070), 'gold', 10, close=True), tube([(-w, front + 0.017, BZ), (0, front + 0.022, BZ + 0.001), (w * 0.98, front + 0.018, BZ)], 0.0050, 'gold', 8, 4)]; apply(buckle[0], 'BEVEL', width=0.002, segments=2); out['buckle'] = buckle
    # fur: down the front, round the hem, the wrists, the collar and the boots
    fur = []; pts = []
    for z in np.linspace(1.585, 1.268, 9): q, _ = hit(b, (0, 0.9, z), (0, -1, 0)); pts.append((0, (q[1] if q else 0.2) + 0.004, float(z)))
    fur.append(fluff(tube(pts, (0.043, 0.019), 'fleece', 22, 4, up=(0, 1, 0)), 0.013, 0.006))
    m = 72; ang = [2 * math.pi * i / m for i in range(m)]; hem = np.array([0.318 + 0.105 * max(0.0, math.cos(a)) ** 0.7 for a in ang]); hz = []        # the skirt of his coat falls over his legs
    for a, r in zip(ang, hem): q, _ = hit(b, (AXIS[0] + math.sin(a) * r, AXIS[1] + math.cos(a) * r, 1.30), (0, 0, -1)); hz.append(q[2] + 0.014 if q and q[2] > 1.0 else 1.085)
    hz = np.array(hz); full = hz.copy()
    for _ in range(3): full = np.maximum(full, 0.5 * (np.roll(full, 1) + np.roll(full, -1)) - 0.004)
    for _ in range(4): full = (np.roll(full, 1) + 2 * full + np.roll(full, -1)) / 4
    full = np.maximum(full, hz - 0.004)
    def coat(u, v):
        i = u * m; k = int(i) % m; f = i - int(i); g = lambda x: x[k] * (1 - f) + x[(k + 1) % m] * f; a = 2 * math.pi * u; r0 = np.interp((i * n / m) % n, np.arange(n + 1), np.append(P, P[0])) - 0.004; r1, z1 = g(hem), g(full); w = v ** 0.85; lift = 0.020 * math.sin(math.pi * v) * (1 if math.cos(a) > 0.2 else 0.4); r = r0 + (r1 - r0) * w + 0.006 * v * math.sin(a * 13 + 1.5 * math.sin(a * 3)); return (AXIS[0] + math.sin(a) * r, AXIS[1] + math.cos(a) * r, BZ - 0.012 + (z1 - BZ + 0.012) * v ** 1.25 + lift)
    skirt = sheet(coat, 144, 14, 'santa_suit', 0.006); out['skirt'] = [displaced(folds(skirt, [((s * 0.15, 0.36, 1.21), (s * 0.9, 0.3, 0), 0.13, 0.011, 24) for s in (-1, 1)]), (0.10, 0.009))]
    fur.append(fluff(tube([coat(i / 60, 1.0) for i in range(61)], (0.026, 0.021), 'fleece', 20, 0), 0.014, 0.0065))
    for s in (-1, 1): fur.append(fluff(tube([(s * 0.262, 0.352, 1.335), (s * 0.256, 0.372, 1.338), (s * 0.247, 0.400, 1.344), (s * 0.240, 0.424, 1.349), (s * 0.238, 0.430, 1.350)], [0.064, 0.085, 0.089, 0.083, 0.054], 'fleece', 26, 4), 0.011, 0.006)); fur.append(fluff(ring((s * 0.200, 0.605, 0.835), 0.090, 0.090, 0.030, 'fleece', 34, 14, tilt=-0.35), 0.014, 0.006))
    fur.append(fluff(ring((0, -0.004, 1.612), 0.128, 0.124, 0.036, 'fleece', 40, 16, tilt=-0.22), 0.016, 0.007)); out['fur'] = fur
    boots = []
    for s in (-1, 1): boots += [tube([(s * 0.20, 0.595, 0.85), (s * 0.20, 0.640, 0.70), (s * 0.20, 0.668, 0.60)], [0.082, 0.072, 0.074], 'santa_leather', 20, 5), ball((s * 0.20, 0.755, 0.585), (0.062, 0.150, 0.060), 'santa_leather', 26), box((s * 0.20, 0.735, 0.527), (0.108, 0.290, 0.020), 'santa_leather', 0.006), box((s * 0.20, 0.635, 0.505), (0.098, 0.080, 0.036), 'santa_leather', 0.006)]
    out['boots'] = boots; out['hands'] = [hand(s, rnd) for s in (-1, 1)]; h, eyes, lids, brows = head(rnd); out['head'] = [h] + lids; out['eyes'] = eyes; out['hair'] = brows + beard(h, rnd)
    cap = tube([(0, 0.020, 1.838), (0, 0.010, 1.880), (0.006, -0.012, 1.950), (0.020, -0.060, 2.010), (0.046, -0.130, 2.030), (0.080, -0.205, 1.985), (0.100, -0.250, 1.905), (0.106, -0.262, 1.868)], [0.112, 0.112, 0.094, 0.072, 0.056, 0.042, 0.029, 0.018], 'santa_suit', 44, 9, up=(1, 0, 0)); apply(cap, 'SUBSURF', levels=1, render_levels=1); folds(cap, [((0.020, -0.060, 2.000), (0.15, -0.8, 0.3), 0.075, 0.022, 24), ((0.075, -0.190, 1.985), (0.3, -0.7, -0.7), 0.065, 0.016, 28), ((0, 0.02, 1.90), (0.2, -0.2, 1), 0.10, 0.009, 16)]); displaced(cap, (0.09, 0.008)); out['cap'] = [cap]
    out['band'] = [fluff(ring((0, 0.020, 1.852), 0.104, 0.115, (0.019, 0.029), 'fleece', 48, 18, tilt=0.10), 0.014, 0.0065), fluff(ball((0.108, -0.268, 1.838), 0.036, 'fleece', 36), 0.020, 0.008)]
    g = [ring((s * 0.0315, 0.1490, 1.7750), 0.0190, 0.0165, 0.0011, 'gold', 26, 6, axis='y') for s in (-1, 1)] + [tube([(-0.0125, 0.1490, 1.7785), (0, 0.1525, 1.7815), (0.0125, 0.1490, 1.7785)], 0.0011, 'gold', 6, 4)] + [tube([(s * 0.0505, 0.1490, 1.7775), (s * 0.0700, 0.1000, 1.7860), (s * 0.0870, 0.0200, 1.7900)], 0.0011, 'gold', 6, 4) for s in (-1, 1)]; out['glasses'] = g
    return out


# The light one: every part with as many triangles as it earns, how far it looks for its fine shape, and its room on the picture.
PARTS = dict(body=(2600, 0.010, 0.7), belt=(700, 0.006, 0.7), buckle=(170, 0.003, 1.0), skirt=(620, 0.012, 0.7), fur=(1700, 0.012, 0.8), boots=(420, 0.004, 0.5), hands=(1100, 0.005, 1.3), head=(1500, 0.004, 5.0), eyes=(240, 0.002, 9.0), hair=(0, 0.004, 0.9), cap=(500, 0.008, 0.8), band=(480, 0.010, 1.0), glasses=(2000, 0.0015, 1.0))


def santa(size=2048):
    f = fine(); parts = []
    for part, objs in f.items():
        objs = objs if isinstance(objs, list) else [objs]; budget, reach, room = PARTS[part]; low = []; n = sum(tris(o) for o in objs)
        if part == 'belt': n = tris(objs[0])
        for o in objs[:1] if part == 'belt' else objs:
            if part == 'hair': p, r = LIGHT[o.name]; q = along(tube(p, r, 'santa_beard', 4, up=(0.1, 0.9, 0.35)), 4, 0.30, 1)
            else:
                q = o.copy(); q.data = o.data.copy(); bpy.context.collection.objects.link(q); apply(q, 'DECIMATE', ratio=min(1, budget / n))
                if 'Own' in q.data.uv_layers: q.data.uv_layers.remove(q.data.uv_layers['Own'])
            for p in q.data.polygons: p.use_smooth = True
            low.append(q)
        parts.append((join(low, 'low_' + part), [join(objs, 'fine_' + part)], reach, room))
    print('santa', {p[0].name[4:]: tris(p[0]) for p in parts}, sum(tris(p[0]) for p in parts), flush=True); bake_parts(parts, 'Santa', size, 0.48, 24, 0.07)
    for _, objs, _, _ in parts:
        for o in objs: bpy.data.objects.remove(o)
    low = join([p[0] for p in parts], 'Santa'); use_baked(low, 'Santa')
    return low


# His hat by itself, for zombies: its zero is the crown of the head.
def hat(size=512):
    f = fine(); keep = {k: f[k] for k in ('cap', 'band')}; parts = []
    for k, v in f.items():
        if k not in keep:
            for o in (v if isinstance(v, list) else [v]): bpy.data.objects.remove(o)
    for k, objs in keep.items():
        low, n = [], sum(tris(o) for o in objs)
        for o in objs:
            q = o.copy(); q.data = o.data.copy(); bpy.context.collection.objects.link(q); apply(q, 'DECIMATE', ratio=360 / n)
            for p in q.data.polygons: p.use_smooth = True
            low.append(q)
        parts.append((join(low, 'low_' + k), [join(objs, 'fine_' + k)], PARTS[k][1], 1.0))
    bake_parts(parts, 'SantaHat', size, 0.48, 16, 0.07)
    for _, objs, _, _ in parts:
        for o in objs: bpy.data.objects.remove(o)
    low = join([p[0] for p in parts], 'SantaHat'); use_baked(low, 'SantaHat'); put(low, vertices(low) - np.array((0, 0.012, 1.901)))
    return low


def reins(ends):                                                              # from his hands, over the dash, to where the team holds them
    return [tube([(s * 0.212, 0.520, 1.402), (s * 0.235, 0.95, 1.345), (s * 0.30, 1.50, 1.405)] + [tuple(p) for p in e], (0.0095, 0.0028), 'leather', 6, 6) for s, e in ends]
