# d8-christmas models: things to eat and drink. For the icons, and to hold.
import math, random
from mathutils import Matrix, Vector
from lib import *
from presents import bow


def lathe(profile, mat, n=48):
    bm = bmesh.new(); rows = []
    for r, z in profile: rows.append([bm.verts.new((math.cos(2 * math.pi * k / n) * r, math.sin(2 * math.pi * k / n) * r, z)) for k in range(n)] if r > 1e-5 else [bm.verts.new((0, 0, z))])
    for a, b in zip(rows, rows[1:]):
        for k in range(n):
            q = (k + 1) % n
            if len(a) == 1: bm.faces.new((a[0], b[q], b[k]))
            elif len(b) == 1: bm.faces.new((a[k], a[q], b[0]))
            else: bm.faces.new((a[k], a[q], b[q], b[k]))
    return obj('lathe', bm, mat)


# An enamel mug, chipped, with cocoa and marshmallows.
def cocoa():
    o = [lathe([(0, 0), (0.040, 0), (0.0425, 0.002), (0.043, 0.006), (0.043, 0.086), (0.0445, 0.0885), (0.0435, 0.0905), (0.0415, 0.0885), (0.041, 0.080), (0.040, 0.010), (0, 0.008)], 'enamel'),
         tube([(math.cos(a) * 0.0437, math.sin(a) * 0.0437, 0.0890) for a in [2 * math.pi * i / 48 for i in range(48)]], 0.0017, 'enamel_rim', 8, close=True),
         tube([(0.0420, 0, 0.072), (0.056, 0, 0.076), (0.071, 0, 0.066), (0.072, 0, 0.044), (0.060, 0, 0.026), (0.0425, 0, 0.020)], (0.0052, 0.0032), 'enamel', 10, 6, up=(0, 1, 0)),
         lathe([(0.0412, 0.0772), (0.030, 0.0778), (0, 0.0780)], 'chocolate')]
    rnd = random.Random(4)
    for i, (x, y) in enumerate(((0.010, 0.012), (-0.016, 0.006), (0.004, -0.017), (0.024, -0.006), (-0.012, 0.026), (-0.022, -0.016))):
        b = tube([(0, 0, -0.0065), (0, 0, -0.0055), (0, 0, 0.0055), (0, 0, 0.0065)], [0.0072, 0.0082, 0.0082, 0.0072], 'marshmallow', 16)
        apply(b, 'SUBSURF', levels=2, render_levels=2)
        b.data.transform(Matrix.Translation((x, y, 0.0815 + 0.002 * (i % 2))) @ Matrix.Rotation(rnd.uniform(-0.7, 0.7), 4, 'X') @ Matrix.Rotation(rnd.uniform(-0.7, 0.7), 4, 'Y')); o.append(b)
    o.append(cane_stick((0.018, 0.020, 0.052), 0.080))
    return o


def cane_stick(at, h):
    from sleigh import cane
    return cane(at, h, 0.0036, Matrix.Rotation(-0.28, 4, 'Y') @ Matrix.Rotation(-0.30, 4, 'X') @ Matrix.Rotation(1.0, 4, 'Z'), 14)


def cane_big():
    from sleigh import cane
    return [cane((0, 0, 0), 0.30, 0.0135, None, 26)] + [x for x in ribbon_bow((0, -0.004, 0.135), 0.052)]


def ribbon_bow(at, size):
    b = bow((0, 0, 0), size, size * 0.36, 'satin_green', 2, 2, 0.0, 1, 7)
    M = Matrix.Translation(at) @ Matrix.Rotation(math.pi / 2, 4, 'Y') @ Matrix.Rotation(math.pi / 2, 4, 'Z')
    for o in b: o.data.transform(M)
    return b + [ring(at, 0.0150, 0.0150, (0.0022, 0.0075), 'satin_green', 24, 8)]


# A man of gingerbread, 16 cm, lying flat with his face up.
def gingerbread():
    t = 0.0065
    def pill(a, b, r): return tube([(a[0], a[1], 0), (b[0], b[1], 0)], [r, r], None, 24)
    p = [ball((0, 0.058, 0), (0.027, 0.028, 0.02), None, 32), pill((0, 0.030), (0, -0.010), 0.020), ball((0, 0.004, 0), (0.0235, 0.036, 0.02), None, 32), pill((0, 0.018), (0.046, 0.026), 0.0135), pill((0, 0.018), (-0.046, 0.026), 0.0135),
         ball((0.049, 0.027, 0), 0.0145, None, 24), ball((-0.049, 0.027, 0), 0.0145, None, 24), pill((0.008, -0.016), (0.026, -0.056), 0.0155), pill((-0.008, -0.016), (-0.026, -0.056), 0.0155), ball((0.028, -0.060, 0), 0.0170, None, 24), ball((-0.028, -0.060, 0), 0.0170, None, 24)]
    b = melt(p, 0.0013, 0, 'man', 10)
    for v in b.data.vertices:                                                   # pressed flat, with a round edge
        z = v.co.z; v.co.z = math.copysign(t * math.tanh(abs(z) / t * 1.15), z)
    apply(b, 'DISPLACE', strength=0.0022, texture=clouds2(0.012)); b.data.materials.clear(); b.data.materials.append(material('gingerbread'))
    top = t * 0.86; o = [b]
    def ice(pts, r=0.0019, close=False): o.append(tube([(x, y, top + 0.0006) for x, y in pts], (r, r * 0.85), 'icing', 10, 0 if close else 5, close=close))
    ice([(-0.012, 0.050), (-0.006, 0.0435), (0.006, 0.0435), (0.012, 0.050)])
    for s in (-1, 1):
        o.append(ball((s * 0.0095, 0.0645, top + 0.0008), (0.0032, 0.0032, 0.0020), 'icing_dark', 14))
        w = [(s * (0.044 + 0.0032 * math.sin(i * 1.9)), 0.0145 + i * 0.0042) for i in range(6)]; ice(w, 0.0017)
        w = [(s * (0.0125 + i * 0.0050), -0.0475 + 0.0030 * math.sin(i * 1.9) - 0.0) for i in range(6)]; ice(w, 0.0017)
    ice([(-0.018, 0.0290), (-0.008, 0.0250), (0.008, 0.0250), (0.018, 0.0290)], 0.0021)
    for y, m in ((0.012, 'icing_red'), (-0.001, 'icing_green'), (-0.014, 'icing_red')): o.append(ball((0, y, top + 0.0010), (0.0042, 0.0042, 0.0028), m, 16))
    for x in o: x.data.transform(Matrix.Rotation(math.pi, 4, 'Z') @ Matrix.Rotation(math.pi / 2, 4, 'X'))         # standing up, facing us
    return o


def clouds2(size):
    t = bpy.data.textures.new('crumb', 'CLOUDS'); t.noise_scale = size; t.noise_depth = 4
    return t
