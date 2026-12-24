# d8-christmas models: the materials, and the patterns of the wrapping paper (drawn here, nothing from elsewhere).
import math, os
import numpy as np
from lib import MAKERS, TEX, save


def maker(f):
    MAKERS[f.__name__] = f
    return f


def paint(n, base, worn, rough=0.42):
    wear = n.math('MULTIPLY', n.edges(0.505, 0.56), n.ramp(n.noise(9, 8), 0.42, 0.62))
    dirt = n.ramp(n.noise(2.2, 6), 0.35, 0.75)
    c = n.mix(n.math('MULTIPLY', dirt, 0.35), base, tuple(v * 0.45 for v in base))
    c = n.mix(wear, c, worn)
    return n.done(c, n.math('ADD', n.math('MULTIPLY', n.noise(14, 4), 0.25), rough - 0.1), 0.0, n.noise(26, 5), 0.12, 0.004)


@maker
def paint_red(n): return paint(n, (0.36, 0.015, 0.018), (0.20, 0.10, 0.05))


@maker
def paint_green(n): return paint(n, (0.02, 0.10, 0.045), (0.16, 0.10, 0.05))


@maker
def gold(n):
    d = n.ramp(n.noise(18, 6), 0.35, 0.7)
    return n.done(n.mix(d, (0.80, 0.52, 0.16), (0.38, 0.22, 0.07)), n.math('ADD', n.math('MULTIPLY', d, 0.3), 0.22), 0.92, n.noise(40, 4), 0.1, 0.003)


@maker
def iron(n):
    d = n.ramp(n.noise(12, 7), 0.4, 0.68)
    return n.done(n.mix(d, (0.10, 0.10, 0.11), (0.16, 0.075, 0.035)), n.math('ADD', n.math('MULTIPLY', d, 0.4), 0.38), n.math('SUBTRACT', 0.85, n.math('MULTIPLY', d, 0.7)), n.noise(30, 5), 0.2, 0.003)


@maker
def wood(n):
    g = n.noise(5, 9, (9, 1, 9))
    return n.done(n.mix(g, (0.11, 0.055, 0.025), (0.27, 0.155, 0.075)), 0.62, 0.0, g, 0.35, 0.006)


@maker
def leather(n): return n.done(n.mix(n.noise(16, 6), (0.035, 0.018, 0.010), (0.12, 0.062, 0.032)), 0.5, 0.0, n.noise(60, 4), 0.25, 0.003)


@maker
def black_leather(n): return n.done(n.mix(n.noise(14, 6), (0.010, 0.010, 0.011), (0.045, 0.040, 0.036)), 0.38, 0.0, n.noise(50, 4), 0.2, 0.003)


@maker
def red_leather(n): return n.done(n.mix(n.noise(14, 6), (0.20, 0.010, 0.012), (0.36, 0.025, 0.022)), 0.45, 0.0, n.noise(50, 4), 0.2, 0.003)


def cloth(n, a, b, rough=0.92): return n.done(n.mix(n.ramp(n.noise(7, 8), 0.3, 0.72), a, b), rough, 0.0, n.noise(42, 6), 0.45, 0.006)


@maker
def velvet_red(n): return cloth(n, (0.22, 0.008, 0.012), (0.46, 0.022, 0.026))


@maker
def velvet_green(n): return cloth(n, (0.012, 0.055, 0.030), (0.035, 0.13, 0.065))


@maker
def fur_white(n): return cloth(n, (0.56, 0.53, 0.48), (0.88, 0.86, 0.82), 0.98)


@maker
def beard(n):
    g = n.noise(16, 7, (3.5, 3.5, 0.6))
    return n.done(n.mix(g, (0.52, 0.50, 0.47), (0.92, 0.91, 0.88)), 0.85, 0.0, g, 0.9, 0.014)


@maker
def skin(n): return n.done(n.mix(n.noise(8, 5), (0.52, 0.25, 0.17), (0.66, 0.37, 0.26)), 0.55, 0.0, n.noise(70, 3), 0.1, 0.002)


@maker
def rosy(n): return n.done(n.mix(n.noise(9, 4), (0.60, 0.20, 0.15), (0.70, 0.29, 0.22)), 0.5)


@maker
def eye(n): return n.done((0.012, 0.010, 0.009), 0.12)


@maker
def sack(n):
    w = n.math('MULTIPLY', n.noise(60, 2, (1, 1, 6)), n.noise(60, 2, (6, 6, 1)))
    return n.done(n.mix(n.ramp(n.noise(4, 7), 0.3, 0.7), (0.17, 0.10, 0.048), (0.36, 0.235, 0.12)), 0.95, 0.0, w, 0.7, 0.008)


@maker
def antler(n): return n.done(n.mix(n.noise(20, 6, (1, 1, 0.4)), (0.20, 0.125, 0.070), (0.50, 0.385, 0.25)), 0.6, 0.0, n.noise(40, 5), 0.4, 0.004)


@maker
def hoof(n): return n.done((0.018, 0.014, 0.011), 0.4)


@maker
def enamel(n):
    chip = n.math('MULTIPLY', n.edges(0.52, 0.56), n.ramp(n.noise(90, 5), 0.48, 0.56)); dirt = n.ramp(n.noise(28, 6), 0.45, 0.75)
    c = n.mix(n.math('MULTIPLY', dirt, 0.30), (0.62, 0.045, 0.045), (0.32, 0.03, 0.028))
    return n.done(n.mix(chip, c, (0.035, 0.028, 0.026)), n.math('ADD', 0.16, n.math('MULTIPLY', dirt, 0.25)), 0.0, n.noise(140, 4), 0.05, 0.0005)


@maker
def enamel_rim(n): return n.done(n.mix(n.ramp(n.noise(120, 5), 0.4, 0.6), (0.80, 0.77, 0.70), (0.09, 0.07, 0.06)), 0.25)


@maker
def chocolate(n): return n.done(n.mix(n.ramp(n.noise(90, 6), 0.4, 0.65), (0.10, 0.038, 0.016), (0.24, 0.115, 0.055)), 0.22, 0.0, n.noise(130, 5), 0.25, 0.001)


@maker
def marshmallow(n): return n.done((0.86, 0.80, 0.77), 0.7, 0.0, n.noise(160, 4), 0.15, 0.0006)


@maker
def gingerbread(n):
    c = n.mix(n.ramp(n.noise(110, 8), 0.35, 0.65), (0.21, 0.082, 0.026), (0.40, 0.185, 0.066))
    c = n.mix(n.math('MULTIPLY', n.edges(0.50, 0.55), 0.7), c, (0.17, 0.060, 0.020))
    return n.done(n.mix(n.ramp(n.noise(300, 3), 0.66, 0.72), c, (0.12, 0.045, 0.018)), 0.78, 0.0, n.noise(260, 6), 0.55, 0.0012)


def sugar(c): return lambda n: n.done(c, 0.35, 0.0, n.noise(220, 3), 0.08, 0.0005)


MAKERS['icing'] = sugar((0.90, 0.87, 0.82)); MAKERS['icing_red'] = sugar((0.52, 0.02, 0.022)); MAKERS['icing_green'] = sugar((0.03, 0.23, 0.07)); MAKERS['icing_dark'] = sugar((0.035, 0.016, 0.010))


# ------------------------------------------------------------------ for the decorations
def glass(c, c2, rough=0.10): return lambda n: n.done(n.mix(n.math('MULTIPLY', n.ramp(n.noise(26, 6), 0.45, 0.75), 0.55), c, c2), n.math('ADD', rough, n.math('MULTIPLY', n.ramp(n.noise(40, 6), 0.45, 0.8), 0.22)), 0.72, n.noise(120, 3), 0.02, 0.0005)


MAKERS['ball_red'] = glass((0.42, 0.010, 0.014), (0.20, 0.010, 0.010)); MAKERS['ball_gold'] = glass((0.83, 0.50, 0.12), (0.46, 0.25, 0.06))


@maker
def ball_snow(n):
    f = n.ramp(n.noise(150, 5), 0.50, 0.60)
    return n.done(n.mix(f, (0.50, 0.60, 0.72), (0.88, 0.92, 0.96)), n.math('ADD', 0.18, n.math('MULTIPLY', f, 0.5)), 0.35, f, 0.3, 0.0006)


@maker
def berry(n): return n.done(n.mix(n.ramp(n.noise(180, 4), 0.55, 0.70), (0.42, 0.012, 0.014), (0.16, 0.008, 0.008)), 0.22, 0.0, n.noise(260, 3), 0.1, 0.0004)


@maker
def cone_scale(n): return n.done(n.mix(n.edges(0.50, 0.56), n.mix(n.noise(120, 6), (0.075, 0.036, 0.016), (0.17, 0.088, 0.042)), (0.34, 0.215, 0.12)), 0.75, 0.0, n.noise(200, 5), 0.5, 0.0008)


@maker
def cone_core(n): return n.done((0.045, 0.022, 0.010), 0.85)


@maker
def bark(n):
    g = n.noise(24, 9, (3.2, 3.2, 0.55), 0.7); c = n.mix(n.ramp(g, 0.35, 0.66), (0.038, 0.024, 0.016), (0.175, 0.118, 0.080)); moss = n.ramp(n.noise(9, 6), 0.60, 0.74)
    return n.done(n.mix(n.math('MULTIPLY', moss, 0.5), c, (0.060, 0.070, 0.030)), 0.92, 0.0, g, 0.9, 0.006)


@maker
def crate_wood(n):
    g = n.noise(9, 10, (0.8, 14, 14), 0.65); d = n.ramp(n.noise(3.4, 7), 0.36, 0.70); c = n.mix(n.ramp(g, 0.30, 0.72), (0.115, 0.064, 0.034), (0.335, 0.215, 0.125)); c = n.mix(n.math('MULTIPLY', d, 0.55), c, (0.075, 0.050, 0.034))
    return n.done(n.mix(n.math('MULTIPLY', n.edges(0.51, 0.57), 0.65), c, (0.42, 0.30, 0.19)), 0.80, 0.0, g, 0.55, 0.003)


@maker
def drum(n):
    rust = n.ramp(n.noise(4.5, 9, None, 0.68), 0.46, 0.60); c = n.mix(n.ramp(n.noise(2.5, 5), 0.3, 0.7), (0.020, 0.095, 0.058), (0.032, 0.135, 0.082)); r = n.mix(n.noise(26, 8), (0.105, 0.036, 0.014), (0.270, 0.105, 0.040)); wear = n.math('MULTIPLY', n.edges(0.505, 0.55), n.ramp(n.noise(14, 6), 0.35, 0.6))
    f = n.math('MAXIMUM', rust, wear); return n.done(n.mix(f, c, r), n.math('ADD', 0.40, n.math('MULTIPLY', f, 0.45)), n.math('MULTIPLY', n.math('SUBTRACT', 1, f), 0.15), n.math('ADD', n.math('MULTIPLY', rust, 0.7), n.math('MULTIPLY', n.noise(60, 6), 0.5)), 0.4, 0.003)


@maker
def soil(n): g = n.noise(38, 9, None, 0.7); return n.done(n.mix(g, (0.022, 0.014, 0.009), (0.105, 0.070, 0.044)), 0.95, 0.0, g, 1.0, 0.012)


@maker
def snow(n):
    d = n.ramp(n.noise(3.2, 7), 0.45, 0.80); c = n.mix(d, (0.80, 0.835, 0.875), (0.64, 0.70, 0.785)); c = n.mix(n.math('MULTIPLY', n.math('SUBTRACT', 1, n.edges(0.44, 0.50)), 0.55), c, (0.50, 0.585, 0.70)); g = n.new('ShaderNodeSeparateXYZ'); n.link(n.co, g.inputs[0])
    low = n.math('SUBTRACT', 1, n.ramp(g.outputs[2], 0.05, 0.75)); specks = n.math('MULTIPLY', n.ramp(n.noise(75, 4), 0.655, 0.69), n.math('ADD', 0.12, n.math('MULTIPLY', low, 0.85))); c = n.mix(specks, c, (0.13, 0.085, 0.05)); c = n.mix(n.math('MULTIPLY', n.math('MULTIPLY', low, low), n.math('MULTIPLY', n.ramp(n.noise(7, 6), 0.42, 0.7), 0.45)), c, (0.34, 0.30, 0.26))
    spark = n.ramp(n.noise(900, 1), 0.70, 0.74); return n.done(c, n.math('SUBTRACT', 0.72, n.math('MULTIPLY', spark, 0.5)), 0.0, n.math('ADD', n.math('MULTIPLY', n.noise(38, 9, None, 0.68), 1.0), n.math('MULTIPLY', n.noise(230, 4), 0.35)), 0.8, 0.010)


@maker
def felt(n):
    d = n.ramp(n.noise(7, 8), 0.40, 0.72); c = n.mix(d, (0.016, 0.015, 0.017), (0.070, 0.060, 0.052)); return n.done(n.mix(n.math('MULTIPLY', n.edges(0.505, 0.55), 0.6), c, (0.17, 0.145, 0.12)), 0.90, 0.0, n.noise(330, 5), 0.35, 0.0012)


@maker
def carrot(n):
    r = n.noise(9, 7, (0.6, 14, 0.6)); return n.done(n.mix(n.ramp(r, 0.52, 0.68), n.mix(n.noise(12, 5), (0.62, 0.155, 0.018), (0.80, 0.27, 0.040)), (0.30, 0.085, 0.020)), 0.55, 0.0, r, 0.7, 0.003)


@maker
def coal(n): return n.done(n.mix(n.noise(60, 6), (0.008, 0.008, 0.009), (0.045, 0.043, 0.042)), n.math('ADD', 0.22, n.math('MULTIPLY', n.noise(40, 5), 0.45)), 0.0, n.noise(70, 7), 0.8, 0.004)


@maker
def straw(n): g = n.noise(60, 6, (3, 3, 0.35)); return n.done(n.mix(g, (0.20, 0.125, 0.045), (0.58, 0.42, 0.185)), 0.85, 0.0, g, 0.5, 0.002)


@maker
def holly(n): return n.done(n.mix(n.ramp(n.noise(40, 5), 0.35, 0.7), (0.010, 0.060, 0.022), (0.030, 0.135, 0.045)), 0.28, 0.0, n.noise(90, 5), 0.3, 0.0012)


@maker
def fleece(n):
    f = n.noise(75, 8, None, 0.72); return n.done(n.mix(n.ramp(f, 0.32, 0.62), (0.50, 0.455, 0.385), (0.88, 0.85, 0.78)), 0.96, 0.0, f, 1.0, 0.010)


@maker
def burlap(n):
    w = n.math('ADD', n.math('SINE', n.math('MULTIPLY', split(n)[0], 1250)), n.math('SINE', n.math('MULTIPLY', split(n)[2], 1250))); return n.done(n.mix(n.noise(16, 7), (0.17, 0.105, 0.052), (0.42, 0.29, 0.16)), 0.95, 0.0, w, 0.25, 0.0008)


def split(n): g = n.new('ShaderNodeSeparateXYZ'); n.link(n.co, g.inputs[0]); return g.outputs


@maker
def kraft(n):
    g = n.noise(130, 6, (1, 1, 5)); return n.done(n.mix(n.ramp(n.noise(5, 7), 0.35, 0.72), n.mix(g, (0.30, 0.190, 0.100), (0.44, 0.300, 0.175)), (0.21, 0.125, 0.064)), 0.82, 0.0, n.math('ADD', n.noise(9, 7), n.math('MULTIPLY', g, 0.2)), 0.6, 0.004)


@maker
def thread(n): return n.done(n.mix(n.noise(300, 3), (0.52, 0.45, 0.34), (0.80, 0.73, 0.60)), 0.9)


@maker
def lantern_iron(n):
    rust = n.ramp(n.noise(30, 10, None, 0.72), 0.545, 0.70); wear = n.math('MULTIPLY', n.edges(0.505, 0.55), n.ramp(n.noise(30, 6), 0.35, 0.6)); r = n.mix(n.noise(70, 8), (0.070, 0.028, 0.014), (0.185, 0.078, 0.034)); f = n.math('MAXIMUM', rust, wear)
    return n.done(n.mix(f, n.mix(n.noise(9, 5), (0.020, 0.023, 0.024), (0.046, 0.052, 0.053)), r), n.math('ADD', 0.42, n.math('MULTIPLY', f, 0.42)), n.math('MULTIPLY', n.math('SUBTRACT', 1, f), 0.55), n.math('ADD', n.math('MULTIPLY', rust, 0.8), n.math('MULTIPLY', n.noise(160, 6), 0.5)), 0.45, 0.0015)


@maker
def wax(n): return n.done(n.mix(n.noise(30, 5), (0.72, 0.62, 0.43), (0.88, 0.81, 0.66)), 0.38, 0.0, n.noise(60, 5), 0.15, 0.001)


@maker
def cable(n): return n.done((0.012, 0.030, 0.016), 0.55)


# Fur of the reindeer: the color is painted on the points of the mesh, the hairs come on top.
@maker
def deer_fur(n):
    a = n.new('ShaderNodeVertexColor'); a.layer_name = 'Fur'
    hair = n.noise(22, 8, (1.6, 0.45, 1.0), 0.7)
    dark = n.mix(1.0, a.outputs['Color'], (0.45, 0.42, 0.40), 'MULTIPLY')
    return n.done(n.mix(n.ramp(hair, 0.30, 0.66), dark, a.outputs['Color']), 0.93, 0.0, hair, 0.7, 0.012)


@maker
def white_strip(n):
    a = n.new('ShaderNodeVertexColor'); a.layer_name = 'Fur'
    return n.done(a.outputs['Color'], 0.30, 0.0, n.noise(60, 3), 0.06, 0.002)


# ---------------------------------------------------------------------------------------------------------------
# Wrapping paper: tiles of 512 x 512
# ---------------------------------------------------------------------------------------------------------------
S = 1024
Y, X = np.mgrid[0:S, 0:S] / S


def tile(name, base, marks):
    p = os.path.join(TEX, 'paper_' + name + '.png')
    img = np.ones((S, S, 3), dtype=np.float32) * np.array(base, dtype=np.float32)
    for mask, col in marks: img = img * (1 - mask[..., None]) + np.array(col, dtype=np.float32) * mask[..., None]
    save(p, img)
    return p


def soft(d, w=0.0022): return np.clip(0.5 - d / w, 0, 1).astype(np.float32)


def at(cx, cy):
    dx = (X - cx + 0.5) % 1 - 0.5; dy = (Y - cy + 0.5) % 1 - 0.5
    return dx, dy


def star(cx, cy, r, turn=0.0, points=5, inner=0.42):
    dx, dy = at(cx, cy); a = np.arctan2(dy, dx) + turn; d = np.hypot(dx, dy)
    k = 2 * math.pi / points; m = np.abs((a + k / 2) % k - k / 2) / (k / 2)
    return soft(d - r * ((1 - m) + inner * m) * (1 - 0.10 * np.sin(m * math.pi)))


def dot(cx, cy, r):
    dx, dy = at(cx, cy); return soft(np.hypot(dx, dy) - r)


def flake(cx, cy, r):
    dx, dy = at(cx, cy); m = np.zeros((S, S), dtype=np.float32)
    for i in range(3):
        a = math.pi * i / 3; u = dx * math.cos(a) + dy * math.sin(a); v = -dx * math.sin(a) + dy * math.cos(a)
        m = np.maximum(m, soft(np.maximum(np.abs(v) - r * 0.055, np.abs(u) - r)))
        for s in (0.45, 0.72):
            w = np.abs(np.abs(u) - r * s - np.abs(v) * 0.8)
            m = np.maximum(m, soft(np.maximum(w - r * 0.05, np.abs(v) - r * 0.26)))
    return m


def fir(cx, cy, h):
    dx, dy = at(cx, cy); m = np.zeros((S, S), dtype=np.float32)
    for top, bot, w in ((0.5, 0.10, 0.20), (0.26, -0.16, 0.28), (0.02, -0.40, 0.36)):
        t = (top * h - dy) / ((top - bot) * h)
        m = np.maximum(m, np.where((t > 0) & (t < 1), soft(np.abs(dx) - w * h * t), 0))
    return np.maximum(m, soft(np.maximum(np.abs(dx) - 0.05 * h, np.abs(dy + 0.46 * h) - 0.07 * h)))


CREAM, RED, GREEN, GOLD, BLUE = (0.90, 0.86, 0.77), (0.62, 0.085, 0.10), (0.10, 0.30, 0.19), (0.83, 0.63, 0.25), (0.13, 0.24, 0.37)


def papers():
    u = (X + Y) % 0.25
    big = [star(0.25, 0.25, 0.105, 0.3), star(0.75, 0.75, 0.105, 1.0)]
    small = [star(0.75, 0.25, 0.045, 0.6), star(0.25, 0.75, 0.045, 0.1)] + [dot(a, b, 0.012) for a, b in ((0.5, 0.12), (0.5, 0.5), (0.02, 0.5), (0.5, 0.88), (0.98, 0.02))]
    p = {}
    p['stars'] = tile('stars', RED, [(m, CREAM) for m in big] + [(m, GOLD) for m in small])
    p['stripes'] = tile('stripes', CREAM, [(soft(np.abs(u - 0.0625) - 0.050), RED), (soft(np.abs(u - 0.176) - 0.008), GREEN)])
    p['flakes'] = tile('flakes', BLUE, [(flake(0.25, 0.27, 0.17), CREAM), (flake(0.76, 0.74, 0.12), CREAM), (flake(0.74, 0.20, 0.07), CREAM), (flake(0.22, 0.78, 0.07), CREAM)])
    p['trees'] = tile('trees', CREAM, [(fir(0.25, 0.28, 0.30), GREEN), (fir(0.75, 0.78, 0.30), GREEN), (star(0.75, 0.28, 0.05, 0.3), RED), (star(0.25, 0.78, 0.05, 0.3), RED)])
    bands = np.zeros((S, S), dtype=np.float32)
    p['plaid'] = tile('plaid', GREEN, [(soft(np.abs((X % 0.5) - 0.25) - 0.085) * 0.55, RED), (soft(np.abs((Y % 0.5) - 0.25) - 0.085) * 0.55, RED), (soft(np.abs((X % 0.5) - 0.40) - 0.008), GOLD), (soft(np.abs((Y % 0.5) - 0.40) - 0.008), GOLD), (bands, CREAM)])
    return p


PAPER = {}


def paper(kind, scale):
    def make(n):
        img = n.image(PAPER[kind], scale)
        worn = n.math('MULTIPLY', n.math('MULTIPLY', n.edges(0.53, 0.62), n.ramp(n.noise(70, 5), 0.48, 0.62)), 0.7)
        crease = n.noise(5, 4)
        c = n.mix(n.math('MULTIPLY', n.ramp(crease, 0.60, 0.25), 0.10), img, n.mix(1.0, img, (0.55, 0.52, 0.50), 'MULTIPLY'))
        return n.done(n.mix(worn, c, (0.62, 0.55, 0.45)), n.math('ADD', 0.34, n.math('MULTIPLY', n.noise(260, 3), 0.14)), 0.0, n.math('ADD', crease, n.math('MULTIPLY', n.noise(420, 2), 0.03)), 0.30, 0.02)
    return make


def satin(a, b):
    def make(n):
        g = n.noise(6, 4)
        return n.done(n.mix(n.ramp(g, 0.35, 0.65), a, b), 0.28, 0.15, g, 0.15, 0.01)
    return make


def setup():
    import patterns
    patterns.setup()
    PAPER.update(papers())
    for kind, scale in (('stars', 1.7), ('stripes', 2.2), ('flakes', 1.9), ('trees', 2.0), ('plaid', 1.8)):
        MAKERS['paper_' + kind] = paper(kind, scale)                # for boxes of about half a metre
        MAKERS['big_' + kind] = paper(kind, scale * 0.62)            # for the air drop
    MAKERS['satin_gold'] = satin((0.55, 0.34, 0.09), (0.86, 0.62, 0.24))
    MAKERS['satin_red'] = satin((0.28, 0.012, 0.018), (0.56, 0.035, 0.04))
    MAKERS['satin_cream'] = satin((0.62, 0.55, 0.43), (0.88, 0.83, 0.72))
    MAKERS['satin_green'] = satin((0.02, 0.10, 0.05), (0.06, 0.24, 0.13))
