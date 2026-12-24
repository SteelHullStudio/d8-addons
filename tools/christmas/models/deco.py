# d8-christmas models: decorations to put down. Trees, wreath, snowman, candy cane, stocking, presents and lantern, each
# in two or three steps of detail. Small things (balls, bows, cones) are made once, share one texture and are used often.
import math, os, random
import bpy, bmesh
import numpy as np
from mathutils import Matrix, Vector
import lib
from lib import *
from foliage import PARTS, SIZE

UP = np.array((0, 0, 1.0))


def unit(v): return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


# ------------------------------------------------------------------ geometry in arrays, per material
class Geo:
    def __init__(self): self.m = {}

    def add(self, mat, pos, nor, uv, tri): self.m.setdefault(mat, []).append((np.asarray(pos, float).reshape(-1, 3), np.asarray(nor, float).reshape(-1, 3), np.asarray(uv, float).reshape(-1, 2), np.asarray(tri, int).reshape(-1, 3)))

    def stamp(self, part, M):
        R = np.array(M.to_3x3()); T = np.array(M.translation)
        for mat, (p, n, u, t) in part.items(): self.add(mat, p @ R.T + T, unit(n @ R.T), u, t)

    def eat(self, other):
        for mat, l in other.m.items(): self.m.setdefault(mat, []).extend(l)
        return self

    def merged(self):
        out = {}
        for mat, l in self.m.items():
            o = 0; ts = []
            for p, n, u, t in l: ts.append(t + o); o += len(p)
            out[mat] = (np.concatenate([x[0] for x in l]), np.concatenate([x[1] for x in l]), np.concatenate([x[2] for x in l]), np.concatenate(ts))
        return out

    def tris(self): return sum(len(x[3]) for l in self.m.values() for x in l)

    def json(self, name):
        pos, nor, uv, subs, o = [], [], [], [], 0
        for mat, (p, n, u, t) in self.merged().items(): pos.append(p[:, [0, 2, 1]]); nor.append(n[:, [0, 2, 1]]); uv.append(u); subs.append(dict(mat=mat, tri=(t[:, [0, 2, 1]] + o).ravel().tolist())); o += len(p)
        f = lambda a, d: np.round(np.concatenate(a), d).ravel().tolist()
        print('mesh', name, o, 'points', self.tris(), 'triangles', flush=True)
        return dict(name=name, pos=f(pos, 4), nor=f(nor, 3), uv=f(uv, 5), subs=subs)

    def object(self, name):
        me = bpy.data.meshes.new(name); m = self.merged(); P, N, U, T, I = [], [], [], [], []; o = 0
        for i, (mat, (p, n, u, t)) in enumerate(m.items()): P.append(p); N.append(n); U.append(u); T.append(t + o); I.append(np.full(len(t), i)); o += len(p); me.materials.append(show_mat(mat))
        P, N, U, T, I = [np.concatenate(x) for x in (P, N, U, T, I)]; me.from_pydata(P.tolist(), [], T.tolist()); me.polygons.foreach_set('material_index', I.astype(np.int32)); me.polygons.foreach_set('use_smooth', np.ones(len(T), bool))
        l = me.uv_layers.new(name='UVMap'); l.data.foreach_set('uv', U[T.ravel()].astype(np.float32).ravel()); me.update(); me.normals_split_custom_set_from_vertices(N.tolist())
        ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
        return ob


HALO = 7.5               # a lamp's glow is this many times as big as the lamp


BULB = {'Bulbs': None}
PALETTE = {'warm': 0, 'red': 1, 'green': 2, 'blue': 3}


def show_mat(name):
    m = bpy.data.materials.get('show_' + name)
    if m: return m
    if name == 'Bulbs':
        m = bpy.data.materials.new('show_' + name); m.use_nodes = True; t = m.node_tree; p = t.nodes['Principled BSDF']; r = t.nodes.new('ShaderNodeValToRGB'); r.color_ramp.interpolation = 'CONSTANT'
        e = r.color_ramp.elements; e[0].color = (1, 0.55, 0.18, 1); e[0].position = 0; e[1].position = 0.25; e[1].color = (1, 0.04, 0.02, 1); x = e.new(0.5); x.color = (0.05, 0.8, 0.12, 1); x = e.new(0.75); x.color = (0.06, 0.28, 1, 1)
        uv = t.nodes.new('ShaderNodeUVMap'); s = t.nodes.new('ShaderNodeSeparateXYZ'); t.links.new(uv.outputs[0], s.inputs[0]); t.links.new(s.outputs[0], r.inputs[0]); t.links.new(r.outputs[0], p.inputs['Emission Color']); p.inputs['Emission Strength'].default_value = 5
        return m
    if name == 'Halo':                                                          # only in the game
        m = bpy.data.materials.new('show_' + name); m.use_nodes = True; m.node_tree.nodes['Principled BSDF'].inputs['Alpha'].default_value = 0
        return m
    if name == 'Glass':
        m = bpy.data.materials.new('show_' + name); m.use_nodes = True; p = m.node_tree.nodes['Principled BSDF']; p.inputs['Alpha'].default_value = 0.16; p.inputs['Roughness'].default_value = 0.05
        return m
    m = lib.baked(name); m.name = 'show_' + name
    if name == 'Fir':
        t = m.node_tree; p = t.nodes['Principled BSDF']; a = next(n for n in t.nodes if n.type == 'TEX_IMAGE' and n.image.filepath.endswith('_a.png')); g = t.nodes.new('ShaderNodeMath'); g.operation = 'GREATER_THAN'; g.inputs[1].default_value = 0.38; t.links.new(a.outputs['Alpha'], g.inputs[0]); t.links.new(g.outputs[0], p.inputs['Alpha'])
    return m


# What is in a Blender object, as arrays per material: used after its texture is made.
def grab(o, mats=None, faces=None):
    me = o.data; me.calc_loop_triangles(); n = len(me.loop_triangles); T = np.empty(n * 3, np.int32); me.loop_triangles.foreach_get('loops', T); mi = np.empty(n, np.int32); me.loop_triangles.foreach_get('material_index', mi); pi = np.empty(n, np.int32); me.loop_triangles.foreach_get('polygon_index', pi)
    vi = np.empty(len(me.loops), np.int32); me.loops.foreach_get('vertex_index', vi); co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3); nl = np.empty(len(me.loops) * 3, np.float32); me.corner_normals.foreach_get('vector', nl); nl = nl.reshape(-1, 3)
    uv = np.zeros(len(me.loops) * 2, np.float32); me.uv_layers.active.data.foreach_get('uv', uv); uv = uv.reshape(-1, 2); T = T.reshape(-1, 3); W = np.array(o.matrix_world); names = mats or [m.name for m in me.materials]; out = {}
    for i, name in enumerate(names if not mats else names[:1]):               # with mats: all in one
        keep = (mi == i) if len(names) > 1 and not mats else np.ones(n, bool)
        if faces is not None: keep &= faces[pi]
        if not keep.any(): continue
        t = T[keep].ravel(); key = np.concatenate([co[vi[t]] * 1e4, nl[t] * 1e2, uv[t] * 1e5], 1).round().astype(np.int64); _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); f = t[first]
        out[name] = ((co[vi[f]] @ W[:3, :3].T) + W[:3, 3], unit(nl[f] @ W[:3, :3].T), uv[f].astype(float), inv.reshape(-1, 3))
    return out


# ------------------------------------------------------------------ things that are used often, in one texture
class Kit:
    def __init__(self, name): self.name, self.items, self.part = name, [], {}

    # boost: how much more texture it gets than its size asks for
    def add(self, part, objs, boost=1.0): self.items.append((part, join(objs, part), boost))

    def bake(self, size, **kw):
        off = []
        for i, (n, o, b) in enumerate(self.items):
            a = o.data.attributes.new('part', 'INT', 'FACE'); a.data.foreach_set('value', np.full(len(o.data.polygons), i, np.int32)); T = Vector((i % 6 * 4.0, i // 6 * 4.0, 0)); off.append(T); o.data.transform(Matrix.Translation(T) @ Matrix.Scale(b, 4))
        one = join([o for _, o, _ in self.items], self.name); lib.unwrap(one, 0.003)
        ids = np.empty(len(one.data.polygons), np.int32); one.data.attributes['part'].data.foreach_get('value', ids); co = np.empty(len(one.data.vertices) * 3, np.float32); one.data.vertices.foreach_get('co', co); co = co.reshape(-1, 3); vid = np.zeros(len(co), np.int32)
        for p in one.data.polygons:
            for v in p.vertices: vid[v] = ids[p.index]
        B = np.array([b for _, _, b in self.items])[vid][:, None]; O = np.array([tuple(t) for t in off])[vid]; one.data.vertices.foreach_set('co', ((co - O) / B + O).astype(np.float32).ravel()); one.data.update()
        lib.bake(one, self.name, size, unwrapped=True, **kw)
        for i, (n, _, _) in enumerate(self.items):
            g = grab(one, [self.name], ids == i); ps = list(g.values())[0]; self.part[n] = {self.name: (ps[0] - np.array(off[i]), ps[1], ps[2], ps[3])}
        bpy.data.objects.remove(one); print('kit', {n: len(list(p.values())[0][3]) for n, p in self.part.items()}, flush=True)
        return self

    def light(self, part, n):                  # the same part with at most n triangles, for far away
        g = Geo(); g.stamp(self.part[part], Matrix.Identity(4)); o = g.object('x'); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bm.to_mesh(o.data); bm.free()
        self.part[part + '_low'] = lighter(o, n, self.name).merged(); bpy.data.objects.remove(o)

    def middle(self, part):                    # one spot of the texture, for wires and the like
        p = list(self.part[part].values())[0]; t = p[3][len(p[3]) // 2]
        return p[2][t].mean(0)


def wire(geo, kit, pts, r, seg=3, part='cable'):
    P = np.array(pts, float); n = len(P); d = unit(np.gradient(P, axis=0)); s = unit(np.cross(d, UP) + 1e-6); u = np.cross(s, d); a = 2 * np.pi * np.arange(seg) / seg
    ring_ = s[:, None] * np.cos(a)[None, :, None] + u[:, None] * np.sin(a)[None, :, None]; V = (P[:, None] + ring_ * r).reshape(-1, 3); i = np.arange(n - 1)[:, None] * seg; k = np.arange(seg)[None]; k2 = (k + 1) % seg
    t = np.concatenate([np.stack([i + k, i + seg + k, i + k2], -1).reshape(-1, 3), np.stack([i + k2, i + seg + k, i + seg + k2], -1).reshape(-1, 3)])[:, [0, 2, 1]]; geo.add(kit.name, V, ring_.reshape(-1, 3), np.tile(kit.middle(part), (len(V), 1)), t)


_ico = {}


def bulb(geo, at, r, color, detail=1, stretch=1.25, axis=None, halo=HALO):
    if detail not in _ico:
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=max(1, detail), radius=1); bm.verts.ensure_lookup_table(); _ico[detail] = (np.array([v.co[:] for v in bm.verts]), np.array([[v.index for v in f.verts] for f in bm.faces])); bm.free()
    v, t = _ico[detail]; geo.add('Bulbs', v * (r, r, r * stretch) + np.array(at), v, np.tile(((PALETTE[color] + 0.5) / 4, 0.5), (len(v), 1)), t)
    if not halo: return
    h, u0 = r * halo, PALETTE[color] / 4                                        # two sheets that cross: a glow from every side
    for ax in ((1, 0, 0), (0, 1, 0)):
        a, b = np.array(ax) * h, np.array((0, 0, h)); geo.add('Halo', np.array((-a - b, a - b, a + b, b - a)) + np.array(at), np.tile((0, 0, 1.0), (4, 1)), ((u0, 0), (u0 + 0.25, 0), (u0 + 0.25, 1), (u0, 1)), ((0, 1, 2), (0, 2, 3)))


# ------------------------------------------------------------------ fir from cards
def card(geo, part, foot, az, elev, length, width=1.0, droop=0.0, tip=0.0, roll=0.0, segs=3, fold=0.16, axis=(0, 0), soft=0.5, back=True, out=None):
    x, y, L, W, (u0, v0, u1, v1) = PARTS[part]; c = np.array(foot, float); rows = []; half = 0.5 * length * W / L * width
    for i in range(segs + 1):
        t = i / segs; e = elev + droop * t + tip * max(0, t - 0.55) / 0.45; d = np.array((math.cos(az) * math.cos(e), math.sin(az) * math.cos(e), math.sin(e))); s = np.array((-math.sin(az), math.cos(az), 0)); u = np.cross(d, s) * 1.0; u = u if u[2] >= 0 or abs(e) > 1.4 else -u
        s2 = s * math.cos(roll) + u * math.sin(roll); u2 = u * math.cos(roll) - s * math.sin(roll)
        if i: c = c + d * length / segs
        rows.append((c, s2, u2, t))
    P, N, NB, U = [], [], [], []
    for c, s, u, t in rows:
        o = np.array(out, float) if out is not None else np.array((c[0] - axis[0], c[1] - axis[1], 0.0)); o = o / max(np.linalg.norm(o), 1e-6)
        for k in (-1, 0, 1):
            P.append(c + s * half * k - u * fold * half * abs(k)); n = u * (1 - soft) + o * soft + s * 0.25 * k + UP * 0.12; N.append(n / np.linalg.norm(n)); b = -u * 0.30 + o * 0.80 + s * 0.2 * k - UP * 0.05; NB.append(b / np.linalg.norm(b)); U.append(((x + W * 0.5 * k * 0.995) / SIZE, (y + L * t) / SIZE))
    tri = []
    for i in range(len(rows) - 1):
        for k in range(2): a = i * 3 + k; tri += [(a, a + 1, a + 3), (a + 1, a + 4, a + 3)]
    tri = np.array(tri); q = np.array(P); f = np.cross(q[tri[0][1]] - q[tri[0][0]], q[tri[0][2]] - q[tri[0][0]])
    if np.dot(f, rows[0][2]) < 0: tri = tri[:, [0, 2, 1]]
    geo.add('Fir', P, N, U, tri)
    if back: geo.add('Fir', P, NB, U, tri[:, [0, 2, 1]])
    return rows


# A fir: H high, R wide at the foot. Gives the points where something can hang and the outline for the lights.
def fir(geo, H, R, seed, bare=0.16, lod=0, fat=1.0):
    rnd = random.Random(seed); z0 = H * bare; S = H / 2.0; tips = []; prof = lambda z: (R * max(0.0, 1 - (z - z0) / (H - z0)) ** 0.86 + 0.035 * S); z = z0; k = 0; gap = (0.115 if lod == 0 else 0.20) * S ** 0.55
    while z < H * 0.965:
        f = (z - z0) / (H - z0); r = prof(z); n = max(4, int(round(2 * math.pi * r / ((0.235 if lod == 0 else 0.36) * S ** 0.55 * (1 - 0.35 * f)) + 2)))
        for i in range(n):
            az = 2 * math.pi * (i + rnd.uniform(-0.22, 0.22)) / n + k * 2.399; elev = -0.06 + 0.98 * f ** 1.6 + rnd.uniform(-0.09, 0.09); L = r / max(0.35, math.cos(elev)) * rnd.uniform(0.86, 1.10); part = 'branch' if L > 0.62 else 'fan' if L > 0.30 else ('spray' if rnd.random() < 0.6 else 'tuft')
            w = {'branch': 1.0, 'fan': 0.82, 'spray': 1.15, 'tuft': 1.15}[part] * fat * (1 if lod == 0 else 1.35); zz = z + rnd.uniform(-0.3, 0.3) * gap
            rows = card(geo, part, (0, 0, zz), az, elev + 0.10 * (1 - f), L, w, -0.26 * (1 - f), 0.42 * (1 - f) + 0.1, rnd.uniform(-0.28, 0.28), 3 if lod == 0 else 2, 0.20, soft=0.66); tips.append((rows[-1][0], az, L, f))
        if lod == 0 and f < 0.90:                                               # smaller ones between them, so that no trunk shows
            for i in range(max(3, int(n * 0.55))):
                az = rnd.uniform(0, 2 * math.pi); card(geo, 'fan' if r > 0.3 else 'spray', (0, 0, z + gap * rnd.uniform(0.2, 0.8)), az, 0.32 + 0.6 * f + rnd.uniform(-0.15, 0.15), r * rnd.uniform(0.60, 0.80), 1.0 * fat, -0.25, 0.3, rnd.uniform(-0.6, 0.6), 2, 0.25, soft=0.5)
        z += gap * (1 - 0.42 * f); k += 1
    for i in range(4 if lod == 0 else 2): card(geo, 'tuft' if i % 2 else 'spray', (0, 0, H * 0.90), i * math.pi / (4 if lod == 0 else 2) + 0.3, 1.45, H * 0.115, 1.1, 0.0, 0.0, 0.0, 2, 0.1, out=(math.cos(i), math.sin(i), 0.4), soft=0.6)
    return tips, prof, z0


# Lights round the tree on a wire, warm or in colors.
def string_round(geo, kit, prof, z0, H, turns, step, r, colors, rnd, wire_r=0.0022, detail=1, keep=0.93):
    pts, a, z, since, n = [], 0.0, z0 + 0.02 * H, 0.0, 0; top = H * 0.94
    while z < top:
        rr = prof(z) * keep + 0.012 * math.sin(a * 7) + 0.004; p = np.array((math.cos(a) * rr, math.sin(a) * rr, z - 0.012 * math.sin(a * 7 + 1))); da = (0.085 if rr > 0.25 else 0.055) / max(rr, 0.05)
        if pts: since += np.linalg.norm(p - pts[-1])
        pts.append(p)
        if since >= step: since = 0; o = np.array((math.cos(a), math.sin(a), 0.25)); bulb(geo, p + o * r * 1.3, r, colors[n % len(colors)], detail); n += 1
        a += da; z += (top - z0) / turns * da / (2 * math.pi) * (0.72 + 0.56 * (1 - (z - z0) / (H - z0)))
    if wire_r: wire(geo, kit, pts, wire_r)
    return n


def pick(tips, n, rnd, lo=0.0, hi=0.9, apart=0.16):           # n places, not too close to each other
    out, c = [], [t for t in tips if lo <= t[3] <= hi]; rnd.shuffle(c)
    for t in c:
        if len(out) >= n: break
        if all(np.linalg.norm(t[0] - o[0]) > apart for o in out): out.append(t)
    return out


def turned(at, az=0.0, s=1.0, tilt=0.0): return Matrix.Translation(Vector(at)) @ Matrix.Rotation(az, 4, 'Z') @ Matrix.Rotation(tilt, 4, 'X') @ Matrix.Scale(s, 4)


# The middles of all triangles of the tree where there really are needles in the picture round it, not the empty edge of a sprig.
def needles(f):
    if not hasattr(needles, 'full'):
        img = bpy.data.images.load(os.path.join(lib.TEX, 'Fir_a.png'), check_existing=False); w, h = img.size; a = np.empty(w * h * 4, np.float32); img.pixels.foreach_get(a); a = a.reshape(h, w, 4)[:, :, 3] > 0.4; bpy.data.images.remove(img); k = w // 64; needles.full = a[:h // k * k, :w // k * k].reshape(h // k, k, w // k, k).mean((1, 3))
    q = needles.full; P = np.concatenate([x[0][x[3]].mean(1) for x in f.m['Fir']]); U = np.concatenate([x[2][x[3]].mean(1) for x in f.m['Fir']]); m = q.shape[0]
    ok = q[np.clip((U[:, 1] * m).astype(int), 0, m - 1), np.clip((U[:, 0] * m).astype(int), 0, m - 1)] > 0.72; print('needles', int(ok.sum()), 'of', len(ok), flush=True)
    return P[ok]


# Where something hangs: on the branch itself, a little inside its tip, never beside it.
def on_twig(points, tip):
    tip = np.array(tip, float); d = np.linalg.norm((points - tip * (0.80, 0.80, 1)) * (1, 1, 0.45), axis=1); out = np.hypot(points[:, 0], points[:, 1]) > 0.87 * math.hypot(tip[0], tip[1]); d[out] += 1
    return points[np.argmin(d)]


def tree(kit, name, H, R, seed, stand, balls, ball_r, turns, step, bulb_r, colors, star):
    base = stand[1]; h = H - star * 0.9; lods = []
    for lod in range(3):
        g = Geo(); rnd = random.Random(seed); f = Geo()
        if lod < 2: tips, prof, z0 = fir(f, h, R, seed, base / h + 0.075, lod)
        else:                                                                    # far away: a few big sprigs
            _, prof, z0 = fir(Geo(), h, R, seed, base / h + 0.075, 1); r2 = random.Random(3)
            for i in range(62): t = ((i + 0.5) / 62) ** 1.25; z = z0 + (h - z0) * t * 0.95; card(f, 'fan' if i % 3 else 'branch', (0, 0, z), i * 2.4, 0.02 + 0.95 * t * t + r2.uniform(-0.16, 0.22), prof(z) * r2.uniform(0.92, 1.08), 2.3, -0.2, 0.2, r2.uniform(-0.5, 0.5), 1, 0.0, soft=0.66)
            for i in range(2): card(f, 'spray', (0, 0, h * 0.90), i * 1.57, 1.45, h * 0.115, 1.2, 0, 0, 0, 1, 0, out=(1, 0.3, 0.4))
        g.eat(f)
        if lod == 0: tips0 = tips; hang = needles(f)
        g.stamp(kit.part[stand[0] + ('' if lod == 0 else '_low')], turned((0, 0, 0), 0.3)); g.stamp(kit.part['trunk'], Matrix.Diagonal((h / 2, h / 2, h * 0.93, 1)))
        if lod < 2:
            kinds = ['ball_red', 'ball_gold', 'ball_red', 'ball_snow']; low = '' if lod == 0 else '_low'
            for i, (p, az, L, ft) in enumerate(pick(tips0, balls, random.Random(seed + 1), 0.0, 0.86, 0.15 * (h / 2) ** 0.5)):
                s = ball_r / 0.04 * rnd.uniform(0.82, 1.12); q = on_twig(hang, p); g.stamp(kit.part[kinds[i % 4] + low], turned((q[0], q[1], q[2] - 0.050 * s), rnd.uniform(0, 6), s))
            if lod == 0:
                for i, (p, az, L, ft) in enumerate(pick(tips0, max(4, balls // 4), random.Random(seed + 9), 0.02, 0.75, 0.3)):
                    q = on_twig(hang, p); what = ('canelet', 'cone_low', 'cookie', 'bell')[i % 4]; g.stamp(kit.part[what], turned((q[0], q[1], q[2] - 0.075 * ball_r / 0.04), az + math.pi / 2, ball_r / 0.034))
        n = string_round(g, kit, prof, z0, h, turns, step * (1 if lod == 0 else 2 if lod == 1 else 4), bulb_r * (1 if lod == 0 else 1.35 if lod == 1 else 2.0), colors, rnd, 0.0022 * (h / 2) ** 0.5 if lod == 0 else 0, 1)
        g.stamp(kit.part['star' if lod == 0 else 'star_low'], turned((0, 0, h * 0.975 + star * 0.42), 0, star / 0.22)); bulb(g, (0, 0, h * 0.975 + star * 0.42), star * 0.16, 'warm', 1, 1.0)
        lods.append(g)
        if lod == 0: print(name, 'lights', n, flush=True)
    return dict(name=name, lods=lods, screens=[0.26, 0.085, 0.012], capsules=[[0, h * 0.45, 0, max(0.16, R * 0.42), h * 0.9]], boxes=[[0, base / 2, 0, 0.5 * stand[2], base, 0.5 * stand[2]]])


def wreath(kit, name='Deco_Wreath', R=0.235, seed=3):
    lods = []
    for lod in range(2):
        g = Geo(); rnd = random.Random(seed); n = (62, 22)[lod]
        for ringno, (rr, y, el) in enumerate(((R, 0.055, 0.15), (R * 1.10, 0.040, -0.05), (R * 0.90, 0.045, 0.05))):       # hangs on the wall: y is away from it
            for i in range(n):
                a = 2 * math.pi * (i + ringno * 0.33 + rnd.uniform(-0.3, 0.3)) / n; c = np.array((math.cos(a) * rr, y, math.sin(a) * rr)); d = np.array((-math.sin(a), 0, math.cos(a))); o = np.array((math.cos(a), 0, math.sin(a)))
                turn = (0.62, 0.95, -0.42)[ringno] + rnd.uniform(-0.25, 0.25); dirv = unit(d * math.cos(turn) + o * math.sin(turn) + np.array((0, 1, 0)) * (el + rnd.uniform(-0.05, 0.28))); flat_card(g, rnd.choice(('spray', 'tuft', 'fan')), c, dirv, np.array((0, 1.0, 0)), 0.122 * rnd.uniform(0.85, 1.2) * (1 if lod == 0 else 1.12), 1.25 if lod == 0 else 2.2, 1 if lod else 2, o)
        g.stamp(kit.part['hoop'], Matrix.Translation((0, 0.035, 0)) @ Matrix.Rotation(math.pi / 2, 4, 'X') @ Matrix.Scale(R / 0.27, 4))
        for i in range(9 if lod == 0 else 5): a = 2 * math.pi * (i + 0.35) / 9 + 0.25; g.stamp(kit.part['berries'], Matrix.Translation((math.cos(a) * R * 1.02, 0.105, math.sin(a) * R * 1.02)) @ Matrix.Rotation(a + i, 4, 'Y') @ Matrix.Rotation(-math.pi / 2, 4, 'X'))
        for i in range(4 if lod == 0 else 2): a = 2 * math.pi * (i + 0.12) / 4 + 0.9; g.stamp(kit.part['cone' if lod == 0 else 'cone_low'], Matrix.Translation((math.cos(a) * R, 0.115, math.sin(a) * R)) @ Matrix.Rotation(a * 2, 4, 'Y') @ Matrix.Rotation(-0.9, 4, 'X') @ Matrix.Scale(1.15, 4))
        for i in range(5 if lod == 0 else 3): a = 2 * math.pi * (i + 0.62) / 5 + 0.4; g.stamp(kit.part['ball_gold' if lod == 0 else 'ball_gold_low'], Matrix.Translation((math.cos(a) * R * 1.05, 0.10, math.sin(a) * R * 1.05)) @ Matrix.Scale(0.78, 4))
        g.stamp(kit.part['bow'], Matrix.Translation((0, 0.115, -R * 1.02)) @ Matrix.Scale(1.05, 4)); pts = []; m = 26 if lod == 0 else 14
        for i in range(m * 4 + 1): a = 2 * math.pi * i / (m * 4); q = np.array((math.cos(a) * R * (1.02 + 0.16 * math.sin(a * 9)), 0.118 + 0.012 * math.cos(a * 13), math.sin(a) * R * (1.02 + 0.16 * math.sin(a * 9)))); pts.append(q)
        if lod == 0: wire(g, kit, pts, 0.0016)
        for i in range(m): bulb(g, pts[i * 4] + (0, 0.010, 0), 0.0068 * (1 if lod == 0 else 1.5), 'warm', 1)
        lods.append(g)
    return dict(name=name, lods=lods, screens=[0.12, 0.008], capsules=[], boxes=[[0, 0, 0.07, 0.72, 0.72, 0.14]])


# A flat sprig from c along d, facing f.
def flat_card(geo, part, c, d, f, length, width, segs, out):
    x, y, L, W, _ = PARTS[part]; s = unit(np.cross(d, f)); f = unit(np.cross(s, d)); half = 0.5 * length * W / L * width; P, N, U, tri = [], [], [], []
    for i in range(segs + 1):
        t = i / segs; q = c + d * length * t + f * (0.10 * length * math.sin(t * 2.2))
        for k in (-1, 0, 1): P.append(q + s * half * k - f * half * 0.22 * abs(k)); n = f * 0.62 + out * 0.32 + d * 0.15 + s * 0.3 * k; N.append(n / np.linalg.norm(n)); U.append(((x + W * 0.4975 * k) / SIZE, (y + L * t) / SIZE))
    for i in range(segs):
        for k in range(2): a = i * 3 + k; tri += [(a, a + 1, a + 3), (a + 1, a + 4, a + 3)]
    tri = np.array(tri); q = np.array(P)
    if np.dot(np.cross(q[tri[0][1]] - q[tri[0][0]], q[tri[0][2]] - q[tri[0][0]]), f) < 0: tri = tri[:, [0, 2, 1]]
    geo.add('Fir', P, N, U, tri); geo.add('Fir', P, np.array(N) * (1, -0.4, 1), U, tri[:, [0, 2, 1]])


# ------------------------------------------------------------------ the kit
def leaf_ball(r, mat, low=False):
    o = [ball((0, 0, 0), r, mat, 11 if not low else 7), tube([(0, 0, r * 0.93), (0, 0, r * 1.22)], r * 0.24, 'gold', 8 if not low else 5)]
    if not low: o.append(ring((0, 0, r * 1.38), r * 0.17, r * 0.17, r * 0.030, 'gold', 8, 4, axis='y'))
    return o


def star_shape(r, depth, mat):
    bm = bmesh.new(); f, b = bm.verts.new((0, depth, 0)), bm.verts.new((0, -depth, 0)); ringv = []
    for i in range(10): a = math.pi / 2 + math.pi * i / 5; q = r if i % 2 == 0 else r * 0.42; ringv.append(bm.verts.new((math.cos(a) * q, 0, math.sin(a) * q)))
    for i in range(10): bm.faces.new((f, ringv[i], ringv[(i + 1) % 10])); bm.faces.new((b, ringv[(i + 1) % 10], ringv[i]))
    o = obj('star', bm, mat, False); apply(o, 'BEVEL', width=r * 0.03, segments=2, limit_method='ANGLE'); 
    for p in o.data.polygons: p.use_smooth = False
    return o


def pine_cone(h=0.075, n=46):
    o = [ball((0, 0, 0), (h * 0.22, h * 0.22, h * 0.46), 'cone_core', 6)]
    for i in range(n):
        t = (i + 0.5) / n; z = -h * 0.46 + h * 0.92 * t; r = h * 0.33 * math.sin(math.pi * min(1, 0.16 + 0.80 * t)) ** 0.8; a = i * 2.39996; d = Vector((math.cos(a), math.sin(a), 0)); s = Vector((-math.sin(a), math.cos(a), 0)); lift = 0.25 + 0.9 * t
        bm = bmesh.new(); c = d * r * 0.35 + Vector((0, 0, z)); e = d * r + Vector((0, 0, z + r * lift * 0.75)); w = h * 0.135 * (0.55 + 0.45 * math.sin(math.pi * t)); up = Vector((0, 0, h * 0.020))
        v = [bm.verts.new(q) for q in (c - s * w * 0.4, c + s * w * 0.4, e + s * w * 0.62 - d * r * 0.12, e + d * r * 0.12 + up, e - s * w * 0.62 - d * r * 0.12)]; bm.faces.new(v); x = obj('scale', bm, 'cone_scale')
        if n > 30: apply(x, 'SOLIDIFY', thickness=h * 0.030, offset=1)
        o.append(x)
    return o


def velvet_bow(size=0.20):
    from presents import bow
    b = bow((0, 0, 0), size * 0.5, size * 0.25, 'velvet_red', 2, 0, 0.0, 1, 7); M = Matrix.Rotation(-math.pi / 2, 4, 'X') @ Matrix.Rotation(0.0, 4, 'Z')
    for o in b: o.data.transform(M)
    for s in (-1, 1): b.append(ribbon([(0, 0.012, 0), (s * size * 0.16, 0.030, -size * 0.32), (s * size * 0.24, 0.014, -size * 0.62), (s * size * 0.38, 0.026, -size * 0.98)], size * 0.21, 'velvet_red', 0.004, (1, 0, 0.25 * s), 5))
    return b


def crate_stand(w=0.40, h=0.27):
    o = []; rnd = random.Random(2)
    for s in range(4):
        R = Matrix.Rotation(s * math.pi / 2, 4, 'Z')
        for k in range(3): o.append(box((0, 0, 0), (w * rnd.uniform(0.985, 1.015), 0.018, h / 3 * 0.90), 'crate_wood', 0.003, R @ Matrix.Translation((0, w / 2, h * (k + 0.5) / 3)) @ Matrix.Rotation(rnd.uniform(-0.02, 0.02), 4, 'Y'), 1))
        o.append(box((0, 0, 0), (0.034, 0.034, h * 0.99), 'crate_wood', 0.003, R @ Matrix.Translation((w / 2 - 0.028, w / 2 - 0.028, h / 2)), 1))
    b = sheet(lambda u, v: ((u - 0.5) * (w - 0.03), (v - 0.5) * (w - 0.03), h * 0.93 + 0.018 * math.sin(u * 9 + v * 4) * math.sin(v * 8) + 0.05 * math.exp(-((u - 0.5) ** 2 + (v - 0.5) ** 2) * 18)), 7, 7, 'sack'); o.append(b)
    return o


def barrel_stand(r=0.40, h=0.46):
    from treats import lathe
    pr = [(0, 0.0), (r * 0.98, 0.0), (r, 0.012), (r, h * 0.30), (r * 1.022, h * 0.325), (r * 1.022, h * 0.355), (r, h * 0.38), (r, h * 0.62), (r * 1.022, h * 0.645), (r * 1.022, h * 0.675), (r, h * 0.70), (r, h * 0.975), (r * 1.018, h * 0.99), (r * 1.005, h), (r * 0.965, h * 0.985), (r * 0.955, h * 0.90)]
    return [lathe(pr, 'drum', 30), sheet(lambda u, v: (math.cos(2 * math.pi * u) * r * 0.96 * v, math.sin(2 * math.pi * u) * r * 0.96 * v, h * 0.90 + 0.05 * math.exp(-v * v * 5) + 0.012 * math.sin(u * 31) * math.sin(v * 9)), 20, 4, 'soil')]


def small_cane(h=0.13, r=0.0068):
    from patterns import along
    k = h * 0.17; pts = [(0, 0, z - h * 0.42) for z in np.linspace(0, h - k, 7)] + [(0, k - math.cos(a) * k, h - k + math.sin(a) * k - h * 0.42) for a in np.linspace(0.3, math.pi * 1.05, 8)]
    return along(tube(pts, [r * 0.7] + [r] * (len(pts) - 2) + [r * 0.7], 'candy', 7, up=(1, 0, 0)), 7, 0.044, 1)


def make_kit(size=2048):
    import treats
    k = Kit('XmasKit'); o = ball; r = 0.04
    for n, m in (('red', 'ball_red'), ('gold', 'ball_gold'), ('snow', 'ball_snow')): k.add('ball_' + n, leaf_ball(r, m), 2.2); k.add('ball_' + n + '_low', leaf_ball(r, m, True), 1.0)
    k.add('star', [star_shape(0.11, 0.028, 'gold')], 1.5); k.add('canelet', [small_cane()], 1.8); k.add('cone', pine_cone(), 2.0); k.add('cone_low', pine_cone(0.075, 26), 1.2); k.add('bow', velvet_bow(), 1.4)
    k.add('berries', [ball((math.cos(a) * 0.014, math.sin(a) * 0.014, z), 0.0092, 'berry', 6) for a, z in ((0.2, 0), (1.7, 0.004), (3.1, 0), (4.6, 0.003))] + [ball((0, 0, 0.011), 0.0092, 'berry', 6)], 2.0)
    g = treats.gingerbread(); c = join(g, 'c'); c.data.calc_loop_triangles(); apply(c, 'DECIMATE', ratio=min(1, 420 / len(c.data.loop_triangles))); k.add('cookie', [c], 1.7)
    b = [treats.lathe([(0.0, 0.040), (0.010, 0.039), (0.016, 0.030), (0.019, 0.012), (0.027, 0.0), (0.0255, 0.0), (0.016, 0.012), (0.0, 0.022)], 'gold', 14), ball((0, 0, -0.001), 0.0062, 'iron', 8), ring((0, 0, 0.045), 0.0055, 0.0055, 0.0013, 'gold', 8, 4, axis='y')]; k.add('bell', b, 1.8)
    k.add('crate', crate_stand(), 0.8); k.add('barrel', barrel_stand(), 0.62); k.add('trunk', [tube([(0, 0, 0.03), (0, 0, 0.3), (0, 0, 0.7), (0, 0, 1.0)], [0.036, 0.030, 0.017, 0.006], 'bark', 9)], 0.5)
    k.add('hoop', [ring((0, 0, 0), 0.27, 0.27, 0.022, 'bark', 28, 6)], 0.5); k.add('cable', [box((0, 0, 0), (0.05, 0.05, 0.01), 'cable')], 1.0)
    k.bake(size, ao=0.75, ao_dist=0.10)
    for n, t in (('crate', 150), ('barrel', 220), ('star', 70), ('bow', 380)): k.light(n, t)
    return k


# ------------------------------------------------------------------ bigger things, each with its own texture
def baked_geo(o, name): use_baked(o, name); g = Geo(); g.stamp(grab(o, [name]), Matrix.Identity(4)); return g


def lighter(o, tris_, name):                                    # a copy with fewer triangles that uses the same texture
    c = o.copy(); c.data = o.data.copy(); bpy.context.collection.objects.link(c); n = tris(c); apply(c, 'DECIMATE', ratio=min(1, tris_ / n)); g = Geo(); g.stamp(grab(c, [name]), Matrix.Identity(4)); bpy.data.objects.remove(c)
    return g


def displaced(o, *steps):
    for i, (size, strength) in enumerate(steps):
        t = bpy.data.textures.new('d%d' % i, 'CLOUDS'); t.noise_scale = size; t.noise_depth = 4; apply(o, 'DISPLACE', texture=t, strength=strength, mid_level=0.5, texture_coords='GLOBAL')
    return o


def snowman(size=2048):
    from treats import lathe
    from patterns import along
    parts = [ball((0, 0, 0.40), (0.475, 0.465, 0.425), None, 40), ball((0.012, 0.005, 1.00), (0.345, 0.335, 0.315), None, 40), ball((0.0, 0.015, 1.445), (0.232, 0.232, 0.222), None, 40), ball((0, 0, 0.03), (0.60, 0.58, 0.085), None, 40),
             ring((0.005, 0, 0.735), 0.285, 0.275, 0.052, None, 40, 12), ring((0, 0.01, 1.255), 0.165, 0.165, 0.038, None, 40, 12), ball((0.33, 0.25, 0.09), (0.16, 0.13, 0.09), None, 20), ball((-0.42, 0.10, 0.07), (0.15, 0.17, 0.08), None, 20)]
    hi = melt(parts, 0.0085, 0, 'high', 5); displaced(hi, (0.30, 0.050), (0.085, 0.018), (0.030, 0.0050)); hi.data.materials.clear(); hi.data.materials.append(material('snow'))
    for v in hi.data.vertices: v.co.z = max(v.co.z, 0.0)
    acc = []; T = Matrix.Translation((0.012, 0.0, 1.615)) @ Matrix.Rotation(0.13, 4, 'Y') @ Matrix.Rotation(-0.07, 4, 'X')
    h = [lathe([(0.0, 0.010), (0.140, 0.010), (0.212, 0.004), (0.226, 0.012), (0.224, 0.022), (0.205, 0.018), (0.152, 0.024), (0.143, 0.040), (0.138, 0.110), (0.146, 0.205), (0.150, 0.246), (0.140, 0.258), (0.0, 0.250)], 'felt', 32), lathe([(0.1445, 0.030), (0.1475, 0.034), (0.1450, 0.078), (0.1415, 0.082)], 'velvet_red', 32)]
    for x in h: x.data.transform(T); displaced(x, (0.13, 0.024))
    acc += h
    for a, s in ((0.5, 1), (-0.45, 0.9), (1.5, 0.8)):                                    # holly on the band
        bm = bmesh.new(); pts = []; n = 5
        for i in range(n * 2 + 1): t = i / (n * 2); w = 0.021 * math.sin(math.pi * min(1, t * 0.94 + 0.05)) * (1.28 if i % 2 else 0.72); pts.append((t * 0.085, w))
        L, M, R_ = [], [], []
        for x, w in pts: L.append(bm.verts.new((x, w, 0.006))); M.append(bm.verts.new((x, 0, -0.002 + 0.012 * math.sin(x * 30)))); R_.append(bm.verts.new((x, -w, 0.006)))
        for i in range(len(pts) - 1): bm.faces.new((L[i], M[i], M[i + 1], L[i + 1])); bm.faces.new((M[i], R_[i], R_[i + 1], M[i + 1]))
        x = obj('holly', bm, 'holly'); apply(x, 'SOLIDIFY', thickness=0.002); x.data.transform(T @ Matrix.Translation((0.075, 0.135, 0.052)) @ Matrix.Rotation(-math.pi / 2 + 0.25, 4, 'X') @ Matrix.Rotation(a, 4, 'Z') @ Matrix.Scale(s, 4)); acc.append(x)
    for dx, dz in ((0, 0), (0.017, 0.006), (0.006, 0.018)): b = ball((0, 0, 0), 0.0105, 'berry', 10); b.data.transform(T @ Matrix.Translation((0.072 + dx, 0.152, 0.050 + dz))); acc.append(b)
    c = lathe([(0.0, 0.0), (0.030, 0.0), (0.036, 0.02), (0.034, 0.07), (0.027, 0.13), (0.017, 0.20), (0.007, 0.252), (0.0, 0.262)], 'carrot', 14); c.data.transform(Matrix.Translation((0.0, 0.215, 1.435)) @ Matrix.Rotation(-math.pi / 2 - 0.10, 4, 'X')); displaced(c, (0.05, 0.010)); acc.append(c)
    rnd = random.Random(6)
    def lump(at, r):
        o = ico(at, r, 'coal', 2); displaced(o, (r * 1.3, r * 0.9)); apply(o, 'DECIMATE', ratio=0.32); acc.append(o)
        for p in o.data.polygons: p.use_smooth = False
    for s in (-1, 1): lump((s * 0.082, 0.206, 1.512), 0.0235)
    for i in range(6): a = (i - 2.5) * 0.30; lump((math.sin(a) * 0.118, 0.012 + math.sqrt(max(0, 0.232 ** 2 - (math.sin(a) * 0.118) ** 2 - 0.006)) * 0.965, 1.372 - 0.040 * math.cos(a) + 0.016), 0.0145)
    for z, y in ((1.165, 0.305), (1.035, 0.337), (0.905, 0.318)): lump((0.012 + rnd.uniform(-0.01, 0.01), y + 0.008, z), 0.024)
    def stick(pts, r): acc.append(tube(pts, r, 'bark', 7, 3))
    stick([(0.27, 0.02, 1.07), (0.45, 0.07, 1.15), (0.60, 0.09, 1.31), (0.72, 0.13, 1.40)], [0.017, 0.015, 0.012, 0.008]); stick([(0.60, 0.09, 1.31), (0.645, 0.08, 1.42), (0.65, 0.10, 1.50)], [0.010, 0.007, 0.004]); stick([(0.66, 0.11, 1.355), (0.77, 0.10, 1.345), (0.83, 0.12, 1.37)], [0.009, 0.006, 0.004]); stick([(0.44, 0.07, 1.145), (0.50, 0.03, 1.10), (0.545, 0.04, 1.105)], [0.007, 0.005, 0.003])
    stick([(-0.27, 0.05, 1.06), (-0.42, 0.14, 1.03), (-0.54, 0.24, 1.10), (-0.62, 0.29, 1.12)], [0.017, 0.015, 0.012, 0.008]); stick([(-0.53, 0.235, 1.095), (-0.575, 0.28, 1.19), (-0.60, 0.27, 1.25)], [0.009, 0.006, 0.004]); stick([(-0.50, 0.21, 1.075), (-0.555, 0.265, 1.045), (-0.60, 0.33, 1.05)], [0.008, 0.006, 0.004])
    acc.append(tube([(-0.60, 0.34, 0.10), (-0.585, 0.315, 0.60), (-0.575, 0.295, 1.10), (-0.560, 0.272, 1.62)], 0.0145, 'crate_wood', 8, 2))                                                # a broom in the other hand
    for i in range(46):
        a = rnd.uniform(0, 6.28); q = math.sqrt(rnd.random()); x0, y0 = math.cos(a) * 0.020 * q, math.sin(a) * 0.020 * q; k = 3.4 + rnd.uniform(-0.4, 0.6); acc.append(tube([(-0.5985 + x0, 0.337 + y0, 0.40), (-0.600 + x0 * 1.7, 0.339 + y0 * 1.5, 0.27), (-0.602 + x0 * k, 0.341 + y0 * k * 0.7, 0.045 + rnd.uniform(0, 0.03))], [0.0050, 0.0052, 0.0032], 'straw', 4))
    for z in (0.375, 0.335): acc.append(ring((-0.599, 0.338, z), 0.031, 0.029, 0.0045, 'thread', 14, 5))
    n = 44; pts = [(math.cos(a) * (0.222 + 0.010 * math.sin(3 * a)), math.sin(a) * 0.222 + 0.012, 1.272 + 0.020 * math.sin(a) - 0.014 * math.cos(2 * a)) for a in [2 * math.pi * i / n + 1.2 for i in range(n + 1)]]; acc.append(along(tube(pts, [(0.036, 0.062)] * len(pts), 'scarf', 12), 12, 0.158, 1))
    for q, l in (((0.105, 0.262), 0.42), ((0.045, 0.290), 0.30)):                               # the ends hang down in front, with a fringe
        p = curve([(q[0], q[1] - 0.030, 1.285), (q[0] + 0.012, q[1] + 0.030, 1.235), (q[0] + 0.030, q[1] + 0.075, 1.235 - l * 0.45), (q[0] + 0.022, q[1] + 0.085, 1.235 - l)], 7); w = [(0.040, 0.020)] + [(0.058, 0.0125)] * (len(p) - 1); acc.append(along(tube(p, w, 'scarf', 12, up=(0, 1, 0)), 12, 0.158, 1)); e = p[-1]
        for i in range(9): x = e[0] - 0.050 + i * 0.0125; acc.append(tube([(x, e[1], e[2] + 0.006), (x + rnd.uniform(-0.004, 0.004), e[1] + 0.004, e[2] - 0.026), (x + rnd.uniform(-0.010, 0.010), e[1] + rnd.uniform(-0.006, 0.010), e[2] - 0.055)], [0.0050, 0.0046, 0.0036], 'velvet_red' if i % 2 else 'thread', 4))
    acc = join(acc, 'acc'); lo = hi.copy(); lo.data = hi.data.copy(); bpy.context.collection.objects.link(lo); apply(lo, 'DECIMATE', ratio=3200 / tris(lo)); lo.name = 'low'
    lo.hide_render = True; lib.bake(acc, 'SnowmanKit', size // 2, ao=0.8, ao_dist=0.12); use_baked(acc, 'SnowmanKit'); lo.hide_render = False; bake_down([hi], lo, 'Snowman', size, 0.035, 0.85, 24, 0.22); hi.hide_render = True; bpy.data.objects.remove(hi)
    g = baked_geo(lo, 'Snowman'); g.eat(Geo_of(acc, 'SnowmanKit')); g1 = lighter(lo, 900, 'Snowman').eat(lighter(acc, 1500, 'SnowmanKit')); g2 = lighter(lo, 260, 'Snowman').eat(lighter(acc, 420, 'SnowmanKit'))
    return dict(name='Deco_Snowman', lods=[g, g1, g2], screens=[0.20, 0.07, 0.010], capsules=[[0, 0.88, 0, 0.36, 1.76]], boxes=[])


def Geo_of(o, name): g = Geo(); g.stamp(grab(o, [name]), Matrix.Identity(4)); return g


def big_cane(kit, H=1.55, r=0.048):
    from patterns import along
    from treats import lathe
    k = H * 0.155; z0 = 0.05; pts = [(0, 0, z) for z in np.linspace(z0, H - k, 13)] + [(k - math.cos(a) * k, 0, H - k + math.sin(a) * k) for a in np.linspace(0.18, math.pi * 1.10, 15)]; o = along(tube(pts, [r] * (len(pts) - 1) + [r * 0.93], 'candy', 18, up=(0, 1, 0)), 18, 0.30, 1)
    e = pts[-1]; cap = ball((e[0] + 0.004, 0, e[2]), r * 0.93, 'candy', 14); l = cap.data.uv_layers.new(name='Own'); l.data.foreach_set('uv', np.tile(np.float32((0.0, 0.56)), len(l.data))); base = [lathe([(0, 0), (0.175, 0.0), (0.182, 0.010), (0.178, 0.030), (0.160, 0.040), (0.070, 0.044), (0.066, 0.062), (0.0, 0.062)], 'lantern_iron', 28)]
    for i in range(6): a = i * math.pi / 3; base.append(tube([(math.cos(a) * 0.125, math.sin(a) * 0.125, 0.036), (math.cos(a) * 0.125, math.sin(a) * 0.125, 0.048)], 0.011, 'lantern_iron', 6))
    o = join([o, cap] + base, 'BigCane'); lib.bake(o, 'BigCane', 1024, ao=0.7, ao_dist=0.12); g = baked_geo(o, 'BigCane'); lods = [g, lighter(o, 420, 'BigCane')]
    for lod, q in enumerate(lods):
        rnd = random.Random(4)
        for i in range(12 if lod == 0 else 5): a = 2 * math.pi * i / (12 if lod == 0 else 5) + 0.2; d = unit(np.array((math.cos(a), 0.35, math.sin(a) * 0.9 - 0.25))); flat_card(q, ('spray', 'tuft', 'fan')[i % 3], np.array((0, r * 0.95, H * 0.60)), d, np.array((0, 1.0, 0)), rnd.uniform(0.20, 0.27), 1.2, 2, np.array((math.cos(a), 0.6, math.sin(a))))
        q.stamp(kit.part['bow' if lod == 0 else 'bow_low'], Matrix.Translation((0, r + 0.045, H * 0.60)) @ Matrix.Scale(1.35, 4)); q.stamp(kit.part['bell'], Matrix.Translation((-0.028, r + 0.085, H * 0.60 - 0.085)) @ Matrix.Rotation(0.3, 4, 'Y') @ Matrix.Scale(1.25, 4)); q.stamp(kit.part['bell'], Matrix.Translation((0.032, r + 0.082, H * 0.60 - 0.098)) @ Matrix.Rotation(-0.25, 4, 'Y') @ Matrix.Scale(1.25, 4)); q.stamp(kit.part['berries'], Matrix.Translation((0.05, r + 0.065, H * 0.60 + 0.035)) @ Matrix.Rotation(-1.4, 4, 'X'))
    return dict(name='Deco_CandyCane', lods=lods, screens=[0.13, 0.010], capsules=[[0.0, H / 2, 0, 0.09, H]], boxes=[[k, H - k * 0.6, 0, k * 1.6, k * 1.6, 0.12]])


def stocking(kit):
    from patterns import along
    from treats import gingerbread
    path = curve([(0.0, 0.052, 0.050), (0.0, 0.055, -0.060), (0.0, 0.058, -0.180), (0.004, 0.058, -0.262), (0.040, 0.056, -0.340), (0.105, 0.052, -0.372), (0.170, 0.047, -0.368), (0.215, 0.042, -0.355)], 7); w = np.interp(np.linspace(0, 1, len(path)), [0, 0.2, 0.42, 0.56, 0.68, 0.80, 0.92, 1.0], [0.086, 0.083, 0.078, 0.084, 0.082, 0.070, 0.060, 0.020]); th = np.interp(np.linspace(0, 1, len(path)), [0, 0.3, 0.55, 0.8, 0.95, 1], [0.046, 0.044, 0.046, 0.042, 0.034, 0.012])
    hi = along(tube(path, list(zip(map(float, w), map(float, th))), 'nordic', 56, up=(0, 1, 0)), 56, 0.62, 1); apply(hi, 'SUBSURF', levels=2, render_levels=2); displaced(hi, (0.085, 0.020), (0.032, 0.0055)); extra = []
    cuff = tube([(0, 0.052, 0.074), (0, 0.052, 0.068), (0, 0.054, 0.030), (0, 0.055, -0.012), (0, 0.055, -0.018)], [(0.078, 0.040), (0.097, 0.056), (0.105, 0.063), (0.100, 0.058), (0.080, 0.042)], 'fleece', 40, 4, up=(0, 1, 0)); apply(cuff, 'SUBSURF', levels=2, render_levels=2); displaced(cuff, (0.022, 0.016), (0.009, 0.0075)); extra.append(cuff)
    patch = sheet(lambda u, v: (-0.040 + 0.066 * u + 0.006 * v, 0.16, -0.225 + 0.070 * v), 16, 16, 'burlap'); on_it = lambda o, off: apply(o, 'SHRINKWRAP', target=hi, wrap_method='PROJECT', use_project_y=True, use_negative_direction=True, use_positive_direction=False, offset=off); on_it(patch, 0.0022); apply(patch, 'SOLIDIFY', thickness=0.0022, offset=0); extra.append(patch)
    for i in range(20): s, t = divmod(i, 5); a = (t + 0.5) / 5; x, z = ((a, 0), (1, a), (a, 1), (0, a))[s]; dx, dz = ((0, 1), (1, 0), (0, 1), (1, 0))[s]; c = Vector((-0.040 + 0.066 * x + 0.006 * z, 0.16, -0.225 + 0.070 * z)); d = Vector((dx, 0, dz)) * 0.0065; hit = hi.ray_cast(c, Vector((0, -1, 0))); c = hit[1] + Vector((0, 0.0036, 0)); extra.append(tube([c - d - Vector((0, 0.003, 0)), c + Vector((0, 0.0012, 0)), c + d - Vector((0, 0.003, 0))], 0.0013, 'thread', 5, 2))
    loop = [tube([(-0.070, 0.050, 0.045), (-0.074, 0.040, 0.110), (-0.066, 0.030, 0.160), (-0.058, 0.040, 0.110), (-0.060, 0.050, 0.045)], (0.0085, 0.0022), 'velvet_red', 6, 4, up=(1, 0, 0)), tube([(-0.066, 0.0, 0.152), (-0.066, 0.044, 0.157)], 0.0032, 'lantern_iron', 7), ball((-0.066, 0.046, 0.157), (0.0085, 0.0030, 0.0085), 'lantern_iron', 10)]
    def copy(o, n): c = o.copy(); c.data = o.data.copy(); bpy.context.collection.objects.link(c); apply(c, 'DECIMATE', ratio=min(1, n / tris(c))); return c
    lows = join([copy(hi, 1300), copy(cuff, 420)] + [copy(l, 90) for l in loop], 'low'); high = join([hi] + extra + loop, 'high'); bake_down([high], lows, 'Stocking', 1024, 0.010, 0.85, 24, 0.06); bpy.data.objects.remove(high)
    g = baked_geo(lows, 'Stocking'); lods = [g, lighter(lows, 420, 'Stocking')]
    for q in lods:
        q.stamp(kit.part['canelet'], Matrix.Translation((0.040, 0.050, 0.125)) @ Matrix.Rotation(0.25, 4, 'Y') @ Matrix.Rotation(1.4, 4, 'Z') @ Matrix.Scale(1.35, 4)); q.stamp(kit.part['canelet'], Matrix.Translation((0.066, 0.064, 0.105)) @ Matrix.Rotation(0.48, 4, 'Y') @ Matrix.Rotation(2.0, 4, 'Z') @ Matrix.Scale(1.15, 4)); q.stamp(kit.part['cookie'], Matrix.Translation((-0.026, 0.066, 0.092)) @ Matrix.Rotation(-0.22, 4, 'Y') @ Matrix.Scale(0.92, 4))
        for i in range(4): a = 0.5 + i * 0.6; flat_card(q, ('spray', 'tuft')[i % 2], np.array((0.01 * i - 0.02, 0.040, 0.060)), unit(np.array((math.cos(a) * 0.8, 0.10, 1.0))), np.array((0, 1.0, 0)), 0.15, 1.1, 2, np.array((0, 0.6, 0.6)))
    return dict(name='Deco_Stocking', lods=lods, screens=[0.10, 0.008], capsules=[], boxes=[[0.05, -0.12, 0.055, 0.34, 0.55, 0.11]])


def pile(kit):
    from presents import gift
    R = lambda a: Matrix.Rotation(a, 4, 'Z'); o = gift((0.46, 0.38, 0.26), 'paper_stars', 'satin_gold', 0.045, (-0.14, -0.06, 0), R(0.18), 4, 1, 2, knot=False); o += gift((0.30, 0.30, 0.34), 'paper_flakes', 'satin_cream', 0.040, (0.24, -0.08, 0), R(-0.30), 4, 1, 5, lid=True); o += gift((0.30, 0.24, 0.17), 'paper_plaid', 'satin_red', 0.034, (0.02, 0.25, 0), R(0.45), 4, 1, 8); o += gift((0.27, 0.22, 0.15), 'kraft', 'thread', 0.012, (-0.17, -0.08, 0.262), R(-0.35), 2, 1, 3)
    o += gift((0.17, 0.17, 0.13), 'paper_trees', 'satin_gold', 0.024, (-0.30, 0.24, 0), R(0.9), 4, 1, 6); one = join(o, 'Pile'); lib.bake(one, 'Presents', 2048, ao=0.85, ao_dist=0.14); g = baked_geo(one, 'Presents'); lods = [g, lighter(one, 2200, 'Presents'), lighter(one, 520, 'Presents')]
    for q in lods[:2]:
        for i in range(3): flat_card(q, 'spray', np.array((-0.17, -0.08, 0.420)), unit(np.array((math.cos(i * 2.1), math.sin(i * 2.1), 0.15))), UP, 0.12, 1.1, 2, np.array((0, 0.5, 1.0)))
        q.stamp(kit.part['berries'], Matrix.Translation((-0.17, -0.08, 0.428))); q.stamp(kit.part['cone' if q is g else 'cone_low'], Matrix.Translation((0.27, 0.23, 0.026)) @ Matrix.Rotation(1.35, 4, 'X'))
    return dict(name='Deco_Presents', lods=lods, screens=[0.12, 0.045, 0.008], capsules=[], boxes=[[0.0, 0.17, 0.02, 0.86, 0.34, 0.72]])


def lantern(kit):
    from treats import lathe
    w, h = 0.105, 0.30; o = [box((0, 0, 0.012), (0.27, 0.27, 0.024), 'lantern_iron', 0.004), box((0, 0, 0.036), (0.225, 0.225, 0.026), 'lantern_iron', 0.004), box((0, 0, h + 0.040), (0.250, 0.250, 0.018), 'lantern_iron', 0.004)]
    for x in (-1, 1):
        for y in (-1, 1): o.append(box((x * w * 0.93, y * w * 0.93, 0.04 + h / 2), (0.017, 0.017, h), 'lantern_iron', 0.003))
    for a in range(4):
        R = Matrix.Rotation(a * math.pi / 2, 4, 'Z')
        for z in (0.058, h + 0.026): o.append(box((0, 0, 0), (0.185, 0.009, 0.012), 'lantern_iron', 0.002, R @ Matrix.Translation((0, w * 0.93, z))))
        for x in (-0.034, 0.034): o.append(box((0, 0, 0), (0.0065, 0.0065, h - 0.03), 'lantern_iron', 0, R @ Matrix.Translation((x, w * 0.96, 0.042 + h / 2))))
    bm = bmesh.new(); prof = [(0.142, h + 0.047), (0.138, h + 0.056), (0.092, h + 0.092), (0.058, h + 0.118), (0.052, h + 0.126)]; rows = [[bm.verts.new((sx * r, sy * r, z)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for r, z in prof]
    for a, b in zip(rows, rows[1:]):
        for k in range(4): bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]))
    bm.faces.new(rows[0][::-1]); bm.faces.new(rows[-1]); roof = obj('roof', bm, 'lantern_iron', False); o.append(roof); o.append(lathe([(0.030, h + 0.120), (0.030, h + 0.150), (0.046, h + 0.154), (0.044, h + 0.160), (0.012, h + 0.176), (0.0, h + 0.177)], 'lantern_iron', 16)); o.append(ring((0, 0, h + 0.212), 0.037, 0.037, 0.0042, 'lantern_iron', 24, 6, axis='y'))
    c = lathe([(0.0, 0.049), (0.038, 0.049), (0.038, 0.150), (0.0365, 0.156), (0.030, 0.150), (0.0, 0.147)], 'wax', 20); displaced(c, (0.05, 0.004)); o.append(c); o.append(tube([(0, 0, 0.145), (0.001, 0, 0.166)], 0.0018, 'felt', 5)); rnd = random.Random(2)
    for i in range(5): a = i * 1.3 + 0.4; z = rnd.uniform(0.085, 0.125); o.append(tube([(math.cos(a) * 0.0375, math.sin(a) * 0.0375, 0.153), (math.cos(a) * 0.0395, math.sin(a) * 0.0395, (0.153 + z) / 2), (math.cos(a) * 0.0395, math.sin(a) * 0.0395, z)], [0.0045, 0.0040, 0.0062], 'wax', 6, 2))
    one = join(o, 'Lantern'); lib.bake(one, 'Lantern', 1024, ao=0.75, ao_dist=0.08); g = baked_geo(one, 'Lantern'); lods = [g, lighter(one, 620, 'Lantern')]
    for lod, q in enumerate(lods):
        for a in range(4): R = np.array(Matrix.Rotation(a * math.pi / 2, 3, 'Z')); p = np.array([(-0.092, w * 0.90, 0.055), (0.092, w * 0.90, 0.055), (0.092, w * 0.90, h + 0.03), (-0.092, w * 0.90, h + 0.03)]) @ R.T; n = np.tile(R @ np.array((0, 1.0, 0)), (4, 1)); q.add('Glass', p, n, [(0, 0), (1, 0), (1, 1), (0, 1)], [(0, 2, 1), (0, 3, 2)])
        v, t = flame(); q.add('Bulbs', v * 1.45 + (0.001, 0, 0.163), unit(v - v.mean(0)), np.tile((0.125, 0.5), (len(v), 1)), t); rnd = random.Random(8)
        for i in range(7 if lod == 0 else 4): a = (i - 3) * 0.42 + math.pi / 2; flat_card(q, ('spray', 'tuft')[i % 2], np.array((0, 0.128, h + 0.055)), unit(np.array((math.cos(a) * 1.1, 0.25, math.sin(a) * 0.35 - 0.28))), unit(np.array((0, 1.0, 0.8))), 0.135, 1.15, 2, np.array((0, 1.0, 0.5)))
        q.stamp(kit.part['bow' if lod == 0 else 'bow_low'], Matrix.Translation((0, 0.155, h + 0.064)) @ Matrix.Rotation(-0.25, 4, 'X') @ Matrix.Scale(0.54, 4)); q.stamp(kit.part['berries'], Matrix.Translation((0.036, 0.165, h + 0.075)) @ Matrix.Rotation(-1.2, 4, 'X') @ Matrix.Scale(0.8, 4))
    return dict(name='Deco_Lantern', lods=lods, screens=[0.09, 0.007], capsules=[], boxes=[[0, 0.24, 0, 0.27, 0.48, 0.27]])


def flame():
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=7, radius=0.011); bmesh.ops.triangulate(bm, faces=bm.faces); bm.verts.ensure_lookup_table(); v = np.array([x.co[:] for x in bm.verts]); t = np.array([[q.index for q in f.verts] for f in bm.faces]); bm.free(); z = v[:, 2] / 0.011
    v[:, 2] = np.where(z > 0, z ** 1.0 * 0.034, z * 0.010) + 0.010; s = np.where(z > 0, (1 - z) ** 0.75 / np.maximum(np.sqrt(1 - np.minimum(z, 0.999) ** 2), 0.05), 1); v[:, 0] *= s; v[:, 1] *= s
    return v, t


def everything(kit, only=None):
    many = ['warm', 'red', 'warm', 'green', 'warm', 'blue']; make = {
        'Deco_TreeSmall': lambda: tree(kit, 'Deco_TreeSmall', 1.95, 0.62, 11, ('crate', 0.27, 1.0), 30, 0.036, 8, 0.115, 0.0085, many, 0.20), 'Deco_TreeLarge': lambda: tree(kit, 'Deco_TreeLarge', 4.6, 1.42, 23, ('barrel', 0.46, 2.0), 64, 0.062, 11, 0.215, 0.0165, ['warm'], 0.40),
        'Deco_Wreath': lambda: wreath(kit), 'Deco_Snowman': snowman, 'Deco_CandyCane': lambda: big_cane(kit), 'Deco_Stocking': lambda: stocking(kit), 'Deco_Presents': lambda: pile(kit), 'Deco_Lantern': lambda: lantern(kit)}
    out = []
    for n, f in make.items():
        if only and n not in only: continue
        p = f(); print(n, [g.tris() for g in p['lods']], flush=True); out.append(p)
    return out
