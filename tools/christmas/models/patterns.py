# d8-christmas models: patterns that follow the thing they are on (stripes, knitting), drawn here. Each gives a color
# picture and a height picture, and a material that uses them by the thing's own coordinates (uv layer "Own").
import os
import numpy as np
import bpy
from lib import MAKERS, TEX, save


def srgb(c): c = np.clip(c, 0, 1); return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(np.maximum(c, 1e-6), 1 / 2.4) - 0.055)


# Stocking stitch: every stitch is a V of two strands, and lies on the one above it.
def knit(chart, palette, px=16, py=11, seed=1):
    chart = np.asarray(chart); R, C = chart.shape; H, W = R * py, C * px; Y, X = np.mgrid[0:H, 0:W].astype(np.float32); rng = np.random.default_rng(seed); pal = np.asarray(palette, np.float32)
    col = (X // px).astype(int); fx = (X % px + 0.5) / px - 0.5; fy = (Y + 0.5) / py; best = np.full((H, W), -1.0, np.float32); tone = np.zeros((H, W, 3), np.float32)
    for k in (0, 1, 2):
        r = np.floor(fy).astype(int) - k; y = fy - r; t = y / 2.25; xc = 0.06 + 0.25 * np.sin(np.clip(t, 0, 1) * 1.75); w = 0.235 * np.sqrt(np.clip(1 - (2 * t - 1) ** 4, 0, 1)) + 1e-4; q = (np.abs(fx) - xc) / w
        h = np.sqrt(np.clip(1 - q * q, 0, 1)) * (0.62 + 0.38 * np.cos((t - 0.30) * 2.2)) * (np.abs(q) < 1) * (t < 1); tw = np.sin((y * 2.6 + np.sign(fx) * q * 0.9) * 2 * np.pi); h = h * (1 + 0.10 * tw); see = h > best
        c = pal[chart[r % R, col % C]] * (0.86 + 0.14 * tw[..., None] * 0.6); best = np.where(see, h, best); tone = np.where(see[..., None], c, tone)
    h = np.clip(best, 0, 1); v = rng.uniform(0.90, 1.06, (R, C))[(np.floor(fy).astype(int)) % R, col][..., None]
    return tone * v * (0.22 + 0.78 * h[..., None] ** 0.8), h


def chart(rows): return np.array([[' .x-o'.index(c) if c in ' .x-o' else 0 for c in r] for r in rows])


FLAKE = ['......x......', '..x...x...x..', '...x.xxx.x...', '....x.x.x....', '.x...xxx...x.', '..xx.xxx.xx..', 'xxxxxxxxxxxxx', '..xx.xxx.xx..', '.x...xxx...x.', '....x.x.x....', '...x.xxx.x...', '..x...x...x..', '......x......']
FIR = ['......x......', '.....xxx.....', '....xxxxx....', '.....xxx.....', '....xxxxx....', '...xxxxxxx...', '....xxxxx....', '...xxxxxxx...', '..xxxxxxxxx..', '......x......', '......x......']
HEART = ['.............', '...xx...xx...', '..xxxx.xxxx..', '..xxxxxxxxx..', '...xxxxxxx...', '....xxxxx....', '.....xxx.....', '......x......']


def nordic(cols, rows, bg=0, fg=1, alt=2):
    a = np.full((rows, cols), bg); n = cols // 17; w = cols / n
    def motif(y, m, c, shift=0.0):
        m = m[::-1]                                             # rows count upwards
        for i in range(n):
            x0 = int(round((i + shift) * w + (w - 13) / 2))
            for r, line in enumerate(m):
                for k, ch in enumerate(line):
                    if ch == 'x' and 0 <= y + r < rows: a[y + r, (x0 + k) % cols] = c
    def zig(y, c):
        for x in range(cols): d = x % 6; a[(y + (d if d < 4 else 6 - d)) % rows, x] = c
    def dots(y, c, s=0):
        for x in range(s, cols, 4): a[y % rows, x] = c
    y = rows - 6
    for step in range(9):
        for m, c in ((FLAKE, fg), (FIR, alt if alt is not None else fg), (HEART, fg)):
            y -= len(m) + 9
            if y < 0: return a
            motif(y, m, c); a[y + len(m) + 2, :] = fg; a[y + len(m) + 6, :] = fg; dots(y + len(m) + 4, fg, step % 4)
    return a


def candy(n=1024):
    Y, X = np.mgrid[0:n, 0:n].astype(np.float32) / n; s = (Y * 1.0 + X) % 1.0; f = lambda a, b: np.clip((s - a) * n / 5, 0, 1) * np.clip((b - s) * n / 5, 0, 1)
    red = f(0.02, 0.46)[..., None]; thin = f(0.66, 0.74)[..., None]; c = np.array([0.80, 0.77, 0.70]) * (1 - red) + np.array([0.50, 0.012, 0.018]) * red
    return c * (1 - thin) + np.array([0.50, 0.012, 0.018]) * thin, None


# ------------------------------------------------------------------ the materials
def own(n, name, repeat=(1, 1)):
    uv = n.new('ShaderNodeUVMap'); uv.uv_map = 'Own'; mp = n.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (repeat[0], repeat[1], 1); n.link(uv.outputs[0], mp.inputs['Vector'])
    t = n.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(os.path.join(TEX, name), check_existing=True); t.interpolation = 'Cubic'; n.link(mp.outputs[0], t.inputs[0])
    return t


def wool(name, repeat, dirt=(0.10, 0.075, 0.05), much=0.35):
    def make(n):
        c = own(n, name + '_c.png', repeat); h = own(n, name + '_h.png', repeat); h.image.colorspace_settings.name = 'Non-Color'; fuzz = n.noise(420, 4); d = n.math('MULTIPLY', n.ramp(n.noise(11, 7), 0.48, 0.78), much)
        return n.done(n.mix(d, n.mix(n.math('MULTIPLY', n.ramp(fuzz, 0.45, 0.75), 0.18), c.outputs['Color'], (0.60, 0.52, 0.45)), dirt), 0.93, 0.0, n.math('ADD', h.outputs['Color'], n.math('MULTIPLY', fuzz, 0.35)), 0.85, 0.0022)
    return make


def striped(name, repeat):
    def make(n):
        c = own(n, name + '_c.png', repeat); chip = n.math('MULTIPLY', n.ramp(n.noise(34, 8, None, 0.7), 0.60, 0.635), n.ramp(n.noise(5, 5), 0.42, 0.62)); d = n.math('MULTIPLY', n.ramp(n.noise(6, 8), 0.40, 0.78), 0.42)
        w = n.mix(d, c.outputs['Color'], (0.13, 0.085, 0.05)); w = n.mix(chip, w, n.mix(n.noise(60, 6), (0.16, 0.105, 0.062), (0.27, 0.185, 0.115)))
        return n.done(w, n.math('ADD', 0.26, n.math('MULTIPLY', n.math('MAXIMUM', chip, d), 0.55)), 0.0, n.math('ADD', n.math('MULTIPLY', chip, -1.0), n.math('MULTIPLY', n.noise(26, 6), 0.35)), 0.55, 0.0022)
    return make


def setup():
    red, cream, green = (0.36, 0.014, 0.020), (0.74, 0.68, 0.56), (0.020, 0.115, 0.050)
    def put(name, c, h):
        save(os.path.join(TEX, name + '_c.png'), srgb(c))
        if h is not None: save(os.path.join(TEX, name + '_h.png'), np.repeat(h[..., None], 3, 2))
    put('nordic', *knit(nordic(68, 176), [red, cream, green], 14, 10, 3)); s = np.zeros((44, 26), int); s[0:22] = 0; s[22:26] = 1; s[26:40] = 2; s[40:44] = 1; put('scarf', *knit(s, [red, cream, green], 16, 11, 5)); put('candy', *candy())
    MAKERS['nordic'] = wool('nordic', (1, 1)); MAKERS['scarf'] = wool('scarf', (1, 1)); MAKERS['candy'] = striped('candy', (1, 1))


# Coordinates for a tube made by lib.tube: once round = 1, along by its length / `every` metres.
def along(o, seg, every, turns=1.0):
    me = o.data; co = np.array([v.co[:] for v in me.vertices]); n = len(co) // seg; mid = co.reshape(n, seg, 3).mean(1); d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(mid, axis=0), axis=1))]) / every; l = me.uv_layers.new(name='Own')
    for p in me.polygons:
        ks = [me.loops[i].vertex_index % seg for i in p.loop_indices]; wrap = 0 in ks and seg - 1 in ks and len(ks) == 4
        for i, k in zip(p.loop_indices, ks): l.data[i].uv = (((seg if wrap and k == 0 else k) / seg) * turns, d[me.loops[i].vertex_index // seg])
    return o
