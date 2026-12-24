# d8-christmas models: fir. Real twigs with thousands of needles are grown once, photographed from above into one picture
# (color with shadow, normals, opacity), and trees, wreaths and sprigs are built from cards with that picture.
import math, os, random
import bpy
import numpy as np
from mathutils import Matrix, Vector
from lib import *

SIZE = 1.2                                     # metres the picture covers, both ways
# name: x, y of the foot of the sprig in metres, length, width, picture part (u0, v0, u1, v1)
PARTS = {
    'branch': (0.30, 0.03, 1.13, 0.58, (0.0, 0.0, 0.5, 1.0)),
    'fan': (0.90, 0.63, 0.54, 0.56, (0.5, 0.5, 1.0, 1.0)),
    'spray': (0.75, 0.03, 0.54, 0.27, (0.5, 0.0, 0.75, 0.5)),
    'tuft': (1.05, 0.03, 0.54, 0.27, (0.75, 0.0, 1.0, 0.5)),
}


# ------------------------------------------------------------------ growing
def bend(a, d, length, rnd, n=9, curl=0.12):
    p = [np.array(a, float)]; ang = math.atan2(d[1], d[0]); step = length / n; turn = rnd.uniform(-curl, curl)
    for i in range(n):
        ang += turn / n + rnd.uniform(-0.04, 0.04); p.append(p[-1] + np.array((math.cos(ang) * step, math.sin(ang) * step, rnd.uniform(-0.002, 0.002))))
    return p


def twigs(foot, length, width, rnd, sides, start=0.10, sub=True, lean=0.95):
    out = []; stem = bend((*foot, 0), (0, 1), length * 0.96, rnd, 16, 0.10); out.append((stem, 0.0042, 1.0))
    P = np.array(stem); s = np.linspace(0, 1, len(P)); at = lambda t: np.array([np.interp(t, s, P[:, k]) for k in range(3)])
    for i in range(sides):
        for side in (-1, 1):
            t = start + (0.97 - start) * (i + (0.5 if side > 0 else 0) + rnd.uniform(-0.18, 0.18)) / sides
            if not 0.02 < t < 0.985: continue
            env = (min(1, (t - start) / 0.16 + 0.45)) * (1 - max(0, (t - 0.30) / 0.72) ** 1.15)
            L = width * 0.5 / math.sin(lean) * env * rnd.uniform(0.86, 1.05)
            if L < 0.018: continue
            a = at(t); z = rnd.uniform(-0.010, 0.012); a = a + (0, 0, z); g = lean * rnd.uniform(0.88, 1.10) * (1 - 0.35 * t)
            d = (math.sin(g) * side, math.cos(g)); tw = bend(a, d, L, rnd, 8, 0.30 * 1); out.append((tw, 0.0024, 0.75))
            if not sub or L < 0.07: continue
            Q = np.array(tw); q = np.linspace(0, 1, len(Q)); m = max(2, int(L / 0.032))
            for k in range(m):
                for w in (-1, 1):
                    u = 0.16 + 0.74 * (k + rnd.uniform(0.1, 0.9)) / m; l2 = (0.30 * L + 0.018) * (1 - 0.70 * u) * rnd.uniform(0.75, 1.1); b = np.array([np.interp(u, q, Q[:, c]) for c in range(3)])
                    g2 = math.atan2(d[0], d[1]) + w * rnd.uniform(0.55, 0.85); out.append((bend(b + (0, 0, rnd.uniform(-0.007, 0.010)), (math.sin(g2), math.cos(g2)), l2, rnd, 5, 0.25), 0.0014, 0.5))
    return out


def needles(all_twigs, rng, per_metre=1250, long=0.0205):
    V, C = [], []
    for pts, r, age in all_twigs:
        P = np.array(pts); seg = np.linalg.norm(np.diff(P, axis=0), axis=1); s = np.concatenate([[0], np.cumsum(seg)]); L = s[-1]; n = max(10, int(L * per_metre))
        t = np.sort(rng.uniform(0.04 if age == 1.0 else 0.0, 1.0, n)) * L
        a = np.stack([np.interp(t, s, P[:, k]) for k in range(3)], 1); b = np.stack([np.interp(np.minimum(t + 0.004, L), s, P[:, k]) - np.interp(np.maximum(t - 0.004, 0), s, P[:, k]) for k in range(3)], 1)
        d = b / np.linalg.norm(b, axis=1, keepdims=True); side = np.stack([d[:, 1], -d[:, 0], np.zeros(n)], 1); side /= np.linalg.norm(side, axis=1, keepdims=True); up = np.cross(side, d)
        phi = np.where(rng.random(n) < 0.72, rng.normal(0, 0.42, n) + np.where(rng.random(n) < 0.5, 0, np.pi), rng.uniform(0.2, np.pi - 0.2, n))
        rad = side * np.cos(phi)[:, None] + up * np.sin(phi)[:, None]
        tip = np.clip((L - t) / 0.03, 0, 1); al = np.radians(rng.normal(58, 7, n)) * (0.42 + 0.58 * tip); nd = d * np.cos(al)[:, None] + rad * np.sin(al)[:, None]
        l = long * rng.uniform(0.74, 1.10, n) * (0.72 + 0.28 * tip) * (0.80 + 0.20 * age); w = 0.00088 * rng.uniform(0.85, 1.2, n)
        across = np.cross(nd, np.array([0, 0, 1.0])); across /= np.maximum(np.linalg.norm(across, axis=1, keepdims=True), 1e-6); lift = np.cross(across, nd); roll = rng.normal(0, 0.6, n)[:, None]
        across = across * np.cos(roll) + lift * np.sin(roll); a = a + rad * r * 0.8; m = a + nd * (l * 0.55)[:, None]; e = a + nd * l[:, None] + np.array([0, 0, -0.0012])
        W = across * w[:, None]; V.append(np.stack([a - W * 0.6, a + W * 0.6, m + W, e + W * 0.25, e - W * 0.25, m - W], 1).reshape(-1, 3))
        # young needles at the tips are lighter; here and there an old brown one
        young = np.clip(1 - (L - t) / (0.05 + 0.25 * L), 0, 1) ** 1.5 * rng.uniform(0.5, 1, n); v = rng.uniform(0.74, 1.18, n)[:, None]
        c = np.array([0.034, 0.094, 0.040])[None] * (1 - young[:, None]) + np.array([0.125, 0.235, 0.070])[None] * young[:, None]; brown = rng.random(n) < 0.012; c = np.where(brown[:, None], np.array([[0.13, 0.066, 0.022]]), c) * v
        c2 = c * 1.25 + 0.006; C.append(np.stack([c * 0.75, c * 0.75, c, c2, c2, c], 1).reshape(-1, 3))
    V = np.concatenate(V); C = np.concatenate(C); n = len(V) // 6
    me = bpy.data.meshes.new('needles'); me.vertices.add(len(V)); me.vertices.foreach_set('co', V.astype(np.float32).ravel())
    me.loops.add(n * 6); me.loops.foreach_set('vertex_index', np.arange(n * 6, dtype=np.int32)); me.polygons.add(n); me.polygons.foreach_set('loop_start', np.arange(0, n * 6, 6, dtype=np.int32)); me.polygons.foreach_set('loop_total', np.full(n, 6, dtype=np.int32))
    at = me.color_attributes.new('Fur', 'FLOAT_COLOR', 'POINT'); at.data.foreach_set('color', np.concatenate([C, np.ones((len(C), 1))], 1).astype(np.float32).ravel()); me.update(); me.validate()
    o = bpy.data.objects.new('needles', me); bpy.context.collection.objects.link(o); print('needles', n, flush=True)
    return o


def stems(all_twigs):
    o = [tube(p, [r, r * 0.45], None, 6) for p, r, _ in all_twigs if r > 0.001]; o = join(o, 'stems'); me = o.data
    at = me.color_attributes.new('Fur', 'FLOAT_COLOR', 'POINT'); at.data.foreach_set('color', np.tile(np.array([0.085, 0.050, 0.026, 1], np.float32), len(me.vertices)))
    return o


# ------------------------------------------------------------------ the picture
def look(objs, what):
    m = bpy.data.materials.new(what); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); out = t.nodes.new('ShaderNodeOutputMaterial'); em = t.nodes.new('ShaderNodeEmission'); t.links.new(em.outputs[0], out.inputs[0])
    if what == 'color':
        a = t.nodes.new('ShaderNodeVertexColor'); a.layer_name = 'Fur'; ao = t.nodes.new('ShaderNodeAmbientOcclusion'); ao.samples = 8; ao.inputs['Distance'].default_value = 0.022
        pw = t.nodes.new('ShaderNodeMath'); pw.operation = 'POWER'; pw.inputs[1].default_value = 0.85; t.links.new(ao.outputs['AO'], pw.inputs[0])
        mu = t.nodes.new('ShaderNodeVectorMath'); mu.operation = 'SCALE'; t.links.new(a.outputs['Color'], mu.inputs[0]); t.links.new(pw.outputs[0], mu.inputs['Scale']); t.links.new(mu.outputs[0], em.inputs['Color'])
    else:
        g = t.nodes.new('ShaderNodeNewGeometry'); mu = t.nodes.new('ShaderNodeVectorMath'); mu.operation = 'MULTIPLY_ADD'; mu.inputs[1].default_value = (0.5, 0.5, 0.5); mu.inputs[2].default_value = (0.5, 0.5, 0.5); t.links.new(g.outputs['Normal'], mu.inputs[0]); t.links.new(mu.outputs[0], em.inputs['Color'])
    for o in objs: o.data.materials.clear(); o.data.materials.append(m)


def shoot(objs, what, px, samples):
    look(objs, what); s = bpy.context.scene; cycles(samples); s.render.film_transparent = True; s.view_settings.view_transform = 'Raw'
    cam = bpy.data.objects.get('top')
    if not cam:
        cam = bpy.data.objects.new('top', bpy.data.cameras.new('top')); bpy.context.collection.objects.link(cam); cam.data.type = 'ORTHO'; cam.data.ortho_scale = SIZE; cam.location = (SIZE / 2, SIZE / 2, 3)
    s.camera = cam; s.render.resolution_x = s.render.resolution_y = px; s.render.resolution_percentage = 100; f = os.path.join(TEX, '_' + what + '.exr')
    s.render.image_settings.file_format = 'OPEN_EXR'; s.render.image_settings.color_mode = 'RGBA'; s.render.image_settings.color_depth = '32'; s.render.filepath = f; bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(f); img.colorspace_settings.name = 'Non-Color'; a = np.empty(px * px * 4, np.float32); img.pixels.foreach_get(a); bpy.data.images.remove(img); os.remove(f)
    s.view_settings.view_transform = 'Standard'; s.render.film_transparent = False
    return a.reshape(px, px, 4)


# Color outside the needles, so that no dark edge appears when the game makes the picture smaller.
def fill(rgb, alpha):
    c, a = [rgb * alpha], [alpha]
    while c[-1].shape[0] > 2:
        x, y = c[-1], a[-1]; c.append((x[::2, ::2] + x[1::2, ::2] + x[::2, 1::2] + x[1::2, 1::2]) / 4); a.append((y[::2, ::2] + y[1::2, ::2] + y[::2, 1::2] + y[1::2, 1::2]) / 4)
    f = c[-1] / np.maximum(a[-1], 1e-5)
    for x, y in zip(c[-2::-1], a[-2::-1]):
        big = np.repeat(np.repeat(f, 2, 0), 2, 1); w = np.clip(y * 1.0, 0, 1); f = np.where(y > 1e-4, x / np.maximum(y, 1e-5), 0) * w + big * (1 - w)
    return f


def picture_of_fir(name='Fir', px=2048, samples=24, seed=5):
    rnd, rng = random.Random(seed), np.random.default_rng(seed); tw = []
    x, y, L, W, _ = PARTS['branch']; tw += twigs((x, y), L, W, rnd, 17)
    x, y, L, W, _ = PARTS['fan']; tw += twigs((x, y), L, W, rnd, 10, 0.03, True, 0.98)
    x, y, L, W, _ = PARTS['spray']; tw += twigs((x, y), L, W, rnd, 10, 0.05, True, 0.70)
    x, y, L, W, _ = PARTS['tuft']; tw += twigs((x, y), L, W, rnd, 12, 0.02, False, 0.60)
    objs = [needles(tw, rng), stems(tw)]
    c = shoot(objs, 'color', px, samples); n = shoot(objs, 'normal', px, 6)
    al = np.clip(c[:, :, 3:], 0, 1); rgb = fill(np.where(al > 1e-3, c[:, :, :3] / np.maximum(al, 1e-3), 0), al); rgb = np.clip(rgb, 0, 1)
    srgb = np.where(rgb <= 0.0031308, rgb * 12.92, 1.055 * np.power(np.maximum(rgb, 1e-6), 1 / 2.4) - 0.055)
    na = np.clip(n[:, :, 3:], 0, 1); v = fill(np.where(na > 1e-3, n[:, :, :3] / np.maximum(na, 1e-3), 0.5), na) * 2 - 1; v = v * (0.75, 0.75, 1) + (0, 0, 0.45); v /= np.maximum(np.linalg.norm(v, axis=2, keepdims=True), 1e-5)
    save(os.path.join(TEX, name + '_a.png'), np.concatenate([srgb, np.clip(al * 1.15, 0, 1)], 2)); save(os.path.join(TEX, name + '_n.png'), v * 0.5 + 0.5)
    ms = np.zeros((8, 8, 4), np.float32); ms[:, :, 3] = 0.24; save(os.path.join(TEX, name + '_ms.png'), ms)
    for o in objs + [bpy.data.objects['top']]: bpy.data.objects.remove(o)
    print('fir picture', px, 'covered %.2f' % float(al.mean()), flush=True)
