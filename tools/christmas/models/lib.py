# d8-christmas models: small helpers for Blender. Models stand on z = 0, look along +y, x is to the right; Unity gets (x, z, y).
import bpy, bmesh, json, math, os
import numpy as np
from mathutils import Vector, Matrix

OUT = os.environ.get('XMAS_OUT', '/tmp/xmas')
TEX = os.path.join(OUT, 'tex')
os.makedirs(TEX, exist_ok=True)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def obj(name, bm, mat, smooth=True):
    me = bpy.data.meshes.new(name)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons: p.use_smooth = smooth
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    if mat is not None: me.materials.append(mat if not isinstance(mat, str) else material(mat))
    return o


def active(o, others=()):
    bpy.ops.object.select_all(action='DESELECT')
    for x in others: x.select_set(True)
    o.select_set(True)
    bpy.context.view_layer.objects.active = o


def apply(o, kind, **kw):
    m = o.modifiers.new(kind, kind)
    for k, v in kw.items(): setattr(m, k, v)
    active(o)
    bpy.ops.object.modifier_apply(modifier=m.name)
    return o


def join(objs, name):
    objs = [o for o in objs if o]
    active(objs[0], objs)
    if len(objs) > 1: bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = name
    return o


# A smooth curve through points (Catmull-Rom), n steps between two points.
def curve(pts, n=6):
    p = [np.array(q, float) for q in pts]
    p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        for k in range(n):
            t = k / n
            out.append(0.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t * t + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    out.append(p[-2])
    return [tuple(q) for q in out]


# A tube along points. radii: one number, or per point a number or (across, up). up: which way is "up" of the section.
def tube(pts, radii, mat, seg=10, smooth_n=0, up=(0, 0, 1), name='tube', close=False, square=False):
    pts = [tuple(p) for p in pts]
    if not isinstance(radii, (list, tuple)): radii = [radii] * len(pts)
    r = [(q, q) if not isinstance(q, (list, tuple)) else tuple(q) for q in radii]
    if len(r) != len(pts):                                  # spread fewer radii over the points
        src = np.linspace(0, 1, len(r)); dst = np.linspace(0, 1, len(pts))
        r = list(zip(np.interp(dst, src, [q[0] for q in r]), np.interp(dst, src, [q[1] for q in r])))
    if smooth_n:
        both = curve([tuple(p) + tuple(q) for p, q in zip(pts, r)], smooth_n)
        pts, r = [b[:3] for b in both], [b[3:] for b in both]
    P = [Vector(p) for p in pts]
    bm = bmesh.new()
    rings = []
    n = len(P)
    ref = Vector(up)
    for i in range(n):
        a = P[(i - 1) % n] if close or i > 0 else P[i]
        b = P[(i + 1) % n] if close or i < n - 1 else P[i]
        t = (b - a)
        t = t.normalized() if t.length > 1e-9 else Vector((0, 1, 0))
        side = t.cross(ref)
        if side.length < 1e-4: side = t.cross(Vector((0, 1, 0)))
        if side.length < 1e-4: side = Vector((1, 0, 0))
        side.normalize()
        u = side.cross(t).normalized()
        ring = []
        for k in range(seg):
            g = 2 * math.pi * (k + (0.5 if square else 0)) / seg
            f = 1.0
            ring.append(bm.verts.new(P[i] + side * math.cos(g) * r[i][0] * f + u * math.sin(g) * r[i][1] * f))
        rings.append(ring)
    m = n if close else n - 1
    for i in range(m):
        A, B = rings[i], rings[(i + 1) % n]
        for k in range(seg): bm.faces.new((A[k], A[(k + 1) % seg], B[(k + 1) % seg], B[k]))
    if not close:
        bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1])
    return obj(name, bm, mat)


def ring(center, rx, ry, r, mat, n=28, seg=8, tilt=0.0, axis='z', name='ring'):
    c = Vector(center); pts = []
    R = Matrix.Rotation(tilt, 3, 'X')
    for i in range(n):
        a = 2 * math.pi * i / n
        v = Vector((math.cos(a) * rx, math.sin(a) * ry, 0)) if axis == 'z' else Vector((math.cos(a) * rx, 0, math.sin(a) * ry))
        pts.append(c + R @ v)
    return tube(pts, r, mat, seg, close=True, up=(0, 0, 1) if axis == 'z' else (0, 1, 0), name=name)


def ball(center, r, mat, seg=20, name='ball', rot=None):
    r = (r, r, r) if not isinstance(r, (list, tuple)) else r
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=max(6, seg // 2), radius=1)
    M = Matrix.Translation(center) @ (rot or Matrix.Identity(4)) @ Matrix.Diagonal((r[0], r[1], r[2], 1))
    bmesh.ops.transform(bm, matrix=M, verts=bm.verts)
    return obj(name, bm, mat)


def ico(center, r, mat, sub=1, name='bulb'):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    bmesh.ops.translate(bm, vec=center, verts=bm.verts)
    return obj(name, bm, mat)


def box(center, size, mat, bevel=0.0, rot=None, seg=2, name='box'):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    bmesh.ops.transform(bm, matrix=Matrix.Diagonal((size[0], size[1], size[2], 1)), verts=bm.verts)
    if bevel: bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=seg, profile=0.6, affect='EDGES')
    M = Matrix.Translation(center) @ (rot or Matrix.Identity(4))
    bmesh.ops.transform(bm, matrix=M, verts=bm.verts)
    return obj(name, bm, mat, smooth=bool(bevel))


# A sheet from a function f(u, v) -> point, u and v from 0 to 1.
def sheet(f, nu, nv, mat, thick=0.0, name='sheet', offset=0.0):
    bm = bmesh.new()
    g = [[bm.verts.new(f(i / nu, j / nv)) for j in range(nv + 1)] for i in range(nu + 1)]
    for i in range(nu):
        for j in range(nv): bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]))
    o = obj(name, bm, mat)
    if thick: apply(o, 'SOLIDIFY', thickness=thick, offset=offset)
    return o


# A flat ribbon along points, wide across `side`.
def ribbon(pts, width, mat, thick=0.004, side=(1, 0, 0), n=5, name='ribbon', widths=None):
    p = curve(pts, n)
    s = Vector(side).normalized()
    w = [width] * len(p) if widths is None else list(np.interp(np.linspace(0, 1, len(p)), np.linspace(0, 1, len(widths)), widths))
    bm = bmesh.new(); rows = []
    for q, ww in zip(p, w): rows.append((bm.verts.new(Vector(q) - s * ww / 2), bm.verts.new(Vector(q)), bm.verts.new(Vector(q) + s * ww / 2)))
    for a, b in zip(rows, rows[1:]):
        bm.faces.new((a[0], b[0], b[1], a[1])); bm.faces.new((a[1], b[1], b[2], a[2]))
    o = obj(name, bm, mat)
    return apply(o, 'SOLIDIFY', thickness=thick, offset=0)


# One body from many: melted together, smoothed and made lighter.
def melt(objs, voxel, tris, name, smooth=4, mat=None):
    o = join(objs, name)
    o.data.remesh_voxel_size = voxel
    active(o)
    bpy.ops.object.voxel_remesh()
    if smooth: apply(o, 'SMOOTH', factor=0.5, iterations=smooth)
    o.data.calc_loop_triangles()
    n = len(o.data.loop_triangles)
    if tris and n > tris: apply(o, 'DECIMATE', ratio=tris / n)
    for p in o.data.polygons: p.use_smooth = True
    if mat:
        o.data.materials.clear(); o.data.materials.append(material(mat) if isinstance(mat, str) else mat)
    return o


# ---------------------------------------------------------------------------------------------------------------
# Materials, made of nodes so that they can be baked: color, roughness, metal and a bump
# ---------------------------------------------------------------------------------------------------------------
SPEC = {}


class Nodes:
    def __init__(self, name):
        self.m = bpy.data.materials.new(name); self.m.use_nodes = True
        self.t = self.m.node_tree; self.t.nodes.clear()
        self.out = self.t.nodes.new('ShaderNodeOutputMaterial')
        self.emit = self.t.nodes.new('ShaderNodeEmission')
        self.pbr = self.t.nodes.new('ShaderNodeBsdfPrincipled')
        self.co = self.t.nodes.new('ShaderNodeNewGeometry').outputs['Position']

    def new(self, kind, **kw):
        n = self.t.nodes.new(kind)
        for k, v in kw.items(): setattr(n, k, v)
        return n

    def link(self, a, b): self.t.links.new(a, b)

    def put(self, sock, v):
        if hasattr(v, 'links'): self.link(v, sock)
        else: sock.default_value = v

    def noise(self, scale, detail=5.0, stretch=None, rough=0.6):
        n = self.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = scale; n.inputs['Detail'].default_value = detail; n.inputs['Roughness'].default_value = rough
        v = self.co
        if stretch:
            mp = self.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = stretch; self.link(self.co, mp.inputs['Vector']); v = mp.outputs['Vector']
        self.link(v, n.inputs['Vector'])
        return n.outputs['Fac'] if 'Fac' in n.outputs else n.outputs[0]

    def ramp(self, v, lo, hi):
        n = self.new('ShaderNodeMapRange'); n.interpolation_type = 'SMOOTHSTEP'
        n.inputs['From Min'].default_value = lo; n.inputs['From Max'].default_value = hi
        self.link(v, n.inputs['Value'])
        return n.outputs['Result']

    def math(self, op, a, b=0.0):
        n = self.new('ShaderNodeMath'); n.operation = op
        self.put(n.inputs[0], a); self.put(n.inputs[1], b)
        return n.outputs[0]

    def mix(self, f, a, b, blend='MIX'):
        n = self.new('ShaderNodeMix'); n.data_type = 'RGBA'; n.blend_type = blend
        self.put(n.inputs[0], f)
        ins = [s for s in n.inputs if s.type == 'RGBA']
        for s, v in zip(ins, (a, b)): self.put(s, v if hasattr(v, 'links') else (*v[:3], 1))
        return [s for s in n.outputs if s.type == 'RGBA'][0]

    def edges(self, lo=0.52, hi=0.60):
        g = self.new('ShaderNodeNewGeometry')
        return self.ramp(g.outputs['Pointiness'], lo, hi)

    def image(self, path, scale):
        mp = self.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (scale, scale, scale); self.link(self.co, mp.inputs['Vector'])
        n = self.new('ShaderNodeTexImage'); n.image = bpy.data.images.load(path, check_existing=True); n.projection = 'BOX'; n.projection_blend = 0.02
        self.link(mp.outputs['Vector'], n.inputs['Vector'])
        return n.outputs['Color']

    def done(self, color, rough=0.6, metal=0.0, bump=None, strength=0.3, dist=0.01):
        rgb = color if hasattr(color, 'links') else self.rgb(color)
        self.put(self.pbr.inputs['Base Color'], rgb); self.put(self.pbr.inputs['Roughness'], rough); self.put(self.pbr.inputs['Metallic'], metal)
        if bump is not None:
            b = self.new('ShaderNodeBump'); b.inputs['Strength'].default_value = strength; b.inputs['Distance'].default_value = dist
            self.link(bump, b.inputs['Height']); self.link(b.outputs['Normal'], self.pbr.inputs['Normal'])
        self.link(self.pbr.outputs[0], self.out.inputs['Surface'])
        SPEC[self.m.name] = dict(n=self, color=rgb, rough=rough, metal=metal)
        return self.m

    def rgb(self, c):
        n = self.new('ShaderNodeRGB'); n.outputs[0].default_value = (*c[:3], 1)
        return n.outputs[0]


def show(name, channel):
    s = SPEC[name]; n = s['n']; t = n.t
    if channel == 'pbr':
        t.links.new(n.pbr.outputs[0], n.out.inputs['Surface']); return
    v = s[channel]
    for l in list(n.emit.inputs['Color'].links): t.links.remove(l)
    if hasattr(v, 'links'): t.links.new(v, n.emit.inputs['Color'])
    else: n.emit.inputs['Color'].default_value = (v, v, v, 1)
    t.links.new(n.emit.outputs[0], n.out.inputs['Surface'])


MAKERS = {}


def material(name):
    m = bpy.data.materials.get(name)
    if m: return m
    return MAKERS[name](Nodes(name))


# ---------------------------------------------------------------------------------------------------------------
# Baking: everything of an object into one color, normal and metal/smoothness picture
# ---------------------------------------------------------------------------------------------------------------
def cycles(samples=8):
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.device = 'CPU'
    s.cycles.samples = samples
    s.cycles.use_denoising = False
    s.render.threads_mode = 'FIXED'; s.render.threads = int(os.environ.get('XMAS_THREADS', '8'))
    s.view_settings.view_transform = 'Standard'


def unwrap(o, margin=0.004, angle=66):
    active(o)
    for l in [l.name for l in o.data.uv_layers if l.name != 'Own']: o.data.uv_layers.remove(o.data.uv_layers[l])
    o.data.uv_layers.active = o.data.uv_layers.new(name='UVMap'); o.data.uv_layers['UVMap'].active_render = True
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(angle), island_margin=margin, area_weight=0.0, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode='OBJECT')


def bake(o, name, size, ao=0.7, ao_samples=24, ao_dist=0.35, unwrapped=False):
    if not unwrapped: unwrap(o)
    cycles(1)
    mats = [m for m in o.data.materials if m]
    def run(kind, tag, samples, non_color):
        img = bpy.data.images.new(name + tag, size, size, alpha=False, float_buffer=True)
        img.colorspace_settings.name = 'Non-Color'
        added = []
        for m in mats:
            n = m.node_tree.nodes.new('ShaderNodeTexImage'); n.image = img; m.node_tree.nodes.active = n; added.append((m, n))
        bpy.context.scene.cycles.samples = samples
        active(o)
        kw = dict(type=kind, margin=6, use_clear=True)
        if kind == 'NORMAL': kw['normal_space'] = 'TANGENT'
        bpy.ops.object.bake(**kw)
        a = np.empty(size * size * 4, dtype=np.float32); img.pixels.foreach_get(a)
        for m, n in added: m.node_tree.nodes.remove(n)
        bpy.data.images.remove(img)
        return a.reshape(size, size, 4)[:, :, :3]
    res = {}
    for ch in ('color', 'rough', 'metal'):
        for m in mats: show(m.name, ch)
        res[ch] = run('EMIT', '_' + ch, 1, True)
    for m in mats: show(m.name, 'pbr')
    res['normal'] = run('NORMAL', '_n', 1, True)
    if bpy.context.scene.world is None:
        bpy.context.scene.world = bpy.data.worlds.new('w')
    bpy.context.scene.world.light_settings.distance = ao_dist
    occ = run('AO', '_ao', ao_samples, True)[:, :, :1]
    write_maps(name, size, res, np.clip(occ, 0, 1), ao)


def write_maps(name, size, res, occ, ao):
    col = np.clip(res['color'], 0, 1) * (1 - ao + ao * occ)
    srgb = np.where(col <= 0.0031308, col * 12.92, 1.055 * np.power(np.maximum(col, 1e-6), 1 / 2.4) - 0.055)
    save(os.path.join(TEX, name + '_a.png'), srgb)
    save(os.path.join(TEX, name + '_n.png'), res['normal'])
    ms = np.zeros((size, size, 4), dtype=np.float32)
    ms[:, :, :3] = res['metal'][:, :, :1]
    ms[:, :, 3] = 1 - res['rough'][:, :, 0]
    save(os.path.join(TEX, name + '_ms.png'), ms)
    print('baked', name, size, flush=True)


# From a fine model to a light one: the light one gets the color, the shadow and the relief of the fine ones.
def bake_down(high, low, name, size, dist=0.03, ao=0.75, ao_samples=20, ao_dist=0.25, margin=0.006):
    unwrap(low, margin); cycles(1); low.data.materials.clear(); m = bpy.data.materials.new('low'); m.use_nodes = True; low.data.materials.append(m); node = m.node_tree.nodes.new('ShaderNodeTexImage'); m.node_tree.nodes.active = node
    for p in low.data.polygons: p.material_index = 0
    mats = {x.name for h in high for x in h.data.materials if x}; b = bpy.context.scene.render.bake; b.use_selected_to_active = True; b.cage_extrusion = dist; b.max_ray_distance = dist * 2.5
    def run(kind, tag, samples):
        img = bpy.data.images.new(name + tag, size, size, alpha=False, float_buffer=True); img.colorspace_settings.name = 'Non-Color'; node.image = img; bpy.context.scene.cycles.samples = samples; active(low, high)
        kw = dict(type=kind, margin=8, use_clear=True, use_selected_to_active=True, cage_extrusion=dist, max_ray_distance=dist * 2.5)
        if kind == 'NORMAL': kw['normal_space'] = 'TANGENT'
        bpy.ops.object.bake(**kw); a = np.empty(size * size * 4, dtype=np.float32); img.pixels.foreach_get(a); node.image = None; bpy.data.images.remove(img)
        return a.reshape(size, size, 4)[:, :, :3]
    res = {}
    for ch in ('color', 'rough', 'metal'):
        for x in mats: show(x, ch)
        res[ch] = run('EMIT', '_' + ch, 1)
    for x in mats: show(x, 'pbr')
    res['normal'] = run('NORMAL', '_n', 1)
    if bpy.context.scene.world is None: bpy.context.scene.world = bpy.data.worlds.new('w')
    bpy.context.scene.world.light_settings.distance = ao_dist; occ = np.clip(run('AO', '_ao', ao_samples)[:, :, :1], 0, 1); b.use_selected_to_active = False
    write_maps(name, size, res, occ, ao)


# The same for something made of many parts: each light part gets only what belongs to it, and no pixel stays empty.
# parts = [(light, [fine ones], reach in metres, room on the picture)]; a light part with the layer "Own" keeps that unwrapping.
def bake_parts(parts, name, size, ao=0.8, ao_samples=24, ao_dist=0.12, margin=0.003):
    import time; T = time.time(); lows = [p[0] for p in parts]
    for o, _, _, room in parts:
        me = o.data
        if 'Own' in me.uv_layers:
            for l in [x.name for x in me.uv_layers if x.name != 'Own']: me.uv_layers.remove(me.uv_layers[l])
            me.uv_layers['Own'].name = 'UVMap'; flat = None
        else:                                                                 # unwrap a smooth copy of the shape: large pieces
            flat = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', flat); s = o.modifiers.new('s', 'SMOOTH'); s.iterations = 12; s.factor = 0.5; e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); c = np.empty(len(me.vertices) * 3, np.float32); e.data.vertices.foreach_get('co', c); o.modifiers.remove(s); me.vertices.foreach_set('co', c); me.update()
        active(o); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
        if flat is not None: bpy.ops.uv.smart_project(angle_limit=math.radians(78), island_margin=0.001)
        bpy.ops.object.mode_set(mode='OBJECT')
        if flat is not None: me.vertices.foreach_set('co', flat); me.update()
        n = len(me.loops); uv = np.empty(n * 2, np.float32); lay = me.uv_layers.active.data; lay.foreach_get('uv', uv); uv = uv.reshape(-1, 2); me.calc_loop_triangles()      # as many pixels a metre everywhere, times its room
        t = np.empty(len(me.loop_triangles) * 3, np.int32); me.loop_triangles.foreach_get('loops', t); a, b, c = uv[t[0::3]], uv[t[1::3]], uv[t[2::3]]; au = np.abs((b - a)[:, 0] * (c - a)[:, 1] - (b - a)[:, 1] * (c - a)[:, 0]).sum() / 2; aw = sum(p.area for p in me.polygons)
        uv *= math.sqrt(aw * room / max(au, 1e-9)); lay.foreach_set('uv', uv.ravel())
    for o in bpy.data.objects: o.select_set(False)
    for o in lows: o.select_set(True)
    bpy.context.view_layer.objects.active = lows[0]; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.pack_islands(rotate=True, shape_method='AABB', margin_method='ADD', margin=margin * 0.4); bpy.ops.object.mode_set(mode='OBJECT')
    print('packed', round(time.time() - T, 1), flush=True); cycles(1); m = bpy.data.materials.new('low'); m.use_nodes = True; node = m.node_tree.nodes.new('ShaderNodeTexImage'); m.node_tree.nodes.active = node
    for o in lows:
        o.data.materials.clear(); o.data.materials.append(m); o.hide_render = True
        for p in o.data.polygons: p.material_index = 0
    mats = {x.name for _, h, _, _ in parts for y in h for x in y.data.materials if x}; b = bpy.context.scene.render.bake; b.use_selected_to_active = True; res = {}
    if bpy.context.scene.world is None: bpy.context.scene.world = bpy.data.worlds.new('w')
    bpy.context.scene.world.light_settings.distance = ao_dist
    for tag, kind, samples in (('color', 'EMIT', 1), ('rough', 'EMIT', 1), ('metal', 'EMIT', 1), ('normal', 'NORMAL', 1), ('ao', 'AO', ao_samples)):
        for x in mats: show(x, tag if kind == 'EMIT' else 'pbr')
        img = bpy.data.images.new(name + tag, size, size, alpha=False, float_buffer=True); img.colorspace_settings.name = 'Non-Color'; node.image = img; bpy.context.scene.cycles.samples = samples
        for i, (o, high, reach, _) in enumerate(parts):
            o.hide_render = False; active(o, high); kw = dict(type=kind, margin=0, use_clear=i == 0, use_selected_to_active=True, cage_extrusion=reach, max_ray_distance=reach * 3)
            if kind == 'NORMAL': kw['normal_space'] = 'TANGENT'
            bpy.ops.object.bake(**kw); o.hide_render = True
        print(tag, round(time.time() - T, 1), flush=True)
        a = np.empty(size * size * 4, np.float32); img.pixels.foreach_get(a); res[tag] = a.reshape(size, size, 4)[:, :, :3].copy(); node.image = None; bpy.data.images.remove(img)
    b.use_selected_to_active = False
    for o in lows: o.hide_render = False
    got = res['rough'][:, :, 0] > 0.004; print('filled', name, round(float(got.mean()), 3), flush=True)
    res['normal'][~got] = (0.5, 0.5, 1.0); res = {k: v if k == 'normal' else fill(v, got) for k, v in res.items()}; write_maps(name, size, res, np.clip(res['ao'][:, :, :1], 0, 1), ao)


def fill(a, got):              # empty pixels take the average of what is near
    w = got[:, :, None].astype(np.float32); levels = [(a * w, w)]
    while levels[-1][0].shape[0] > 1: x, y = levels[-1]; f = lambda q: q.reshape(q.shape[0] // 2, 2, q.shape[1] // 2, 2, -1).mean((1, 3)); levels.append((f(x), f(y)))
    out = levels[-1][0] / np.maximum(levels[-1][1], 1e-9)
    for x, y in reversed(levels[:-1]): up = out.repeat(2, 0).repeat(2, 1); out = np.where(y > 1e-6, x / np.maximum(y, 1e-9), up)
    return out


def save(path, a):
    h, w, c = a.shape
    rgba = np.ones((h, w, 4), dtype=np.float32); rgba[:, :, :c] = np.clip(a, 0, 1)
    img = bpy.data.images.new('save', w, h, alpha=True, float_buffer=False); img.colorspace_settings.name = 'Non-Color'
    img.alpha_mode = 'CHANNEL_PACKED'
    img.pixels.foreach_set(rgba.reshape(-1)); img.filepath_raw = path; img.file_format = 'PNG'; img.save()
    bpy.data.images.remove(img)


def baked(name):
    m = bpy.data.materials.new(name); m.use_nodes = True
    t = m.node_tree; p = t.nodes['Principled BSDF']
    def tex(tag, non):
        n = t.nodes.new('ShaderNodeTexImage'); n.image = bpy.data.images.load(os.path.join(TEX, name + tag), check_existing=False)
        n.image.alpha_mode = 'CHANNEL_PACKED'
        if non: n.image.colorspace_settings.name = 'Non-Color'
        return n
    t.links.new(tex('_a.png', False).outputs['Color'], p.inputs['Base Color'])
    ms = tex('_ms.png', True)
    inv = t.nodes.new('ShaderNodeMath'); inv.operation = 'SUBTRACT'; inv.inputs[0].default_value = 1; t.links.new(ms.outputs['Alpha'], inv.inputs[1])
    t.links.new(inv.outputs[0], p.inputs['Roughness']); t.links.new(ms.outputs['Color'], p.inputs['Metallic'])
    nm = t.nodes.new('ShaderNodeNormalMap'); t.links.new(tex('_n.png', True).outputs['Color'], nm.inputs['Color']); t.links.new(nm.outputs['Normal'], p.inputs['Normal'])
    return m


def use_baked(o, name):
    if 'Own' in o.data.uv_layers: o.data.uv_layers.remove(o.data.uv_layers['Own'])
    o.data.materials.clear(); o.data.materials.append(baked(name))
    for p in o.data.polygons: p.material_index = 0


# ---------------------------------------------------------------------------------------------------------------
# Out: a mesh as json for the Unity script
# ---------------------------------------------------------------------------------------------------------------
def tris(o):
    o.data.calc_loop_triangles(); return len(o.data.loop_triangles)


def mesh(o, name, weights=None, mats=None):
    me = o.data; me.calc_loop_triangles()
    uvl = me.uv_layers.active.data if me.uv_layers.active else None
    normals = me.corner_normals
    index, pos, nor, uv, wei, subs = {}, [], [], [], [], {}
    names = mats or [m.name for m in me.materials] or ['x']
    for t in me.loop_triangles:
        ids = []
        for li in t.loops:
            vi = me.loops[li].vertex_index
            co = o.matrix_world @ me.vertices[vi].co; n = normals[li].vector
            u = uvl[li].uv if uvl else (0, 0)
            k = (vi, round(n[0], 3), round(n[1], 3), round(n[2], 3), round(u[0], 5), round(u[1], 5))
            i = index.get(k)
            if i is None:
                i = index[k] = len(pos)
                pos.append((round(co.x, 5), round(co.z, 5), round(co.y, 5))); nor.append((round(n[0], 4), round(n[2], 4), round(n[1], 4))); uv.append((round(u[0], 5), round(u[1], 5)))
                if weights is not None: wei.append(weights[vi])
            ids.append(i)
        subs.setdefault(names[min(t.material_index, len(names) - 1)], []).extend((ids[0], ids[2], ids[1]))
    d = dict(name=name, pos=[c for p in pos for c in p], nor=[c for p in nor for c in p], uv=[c for p in uv for c in p], subs=[dict(mat=k, tri=v) for k, v in subs.items()])
    if weights is not None:
        d['bone'] = [b for w in wei for b in (w[0], w[1])]; d['weight'] = [round(w[2], 4) for w in wei]
    print('mesh', name, len(pos), 'points', sum(len(s['tri']) for s in d['subs']) // 3, 'triangles', flush=True)
    return d


def write(name, data):
    with open(os.path.join(OUT, name + '.json'), 'w') as f: json.dump(data, f, separators=(',', ':'))


# ---------------------------------------------------------------------------------------------------------------
# A picture, to see what it looks like
# ---------------------------------------------------------------------------------------------------------------
def picture(path, eye, look, size=(960, 600), lens=50, samples=24, sun=3.0, sky=(0.35, 0.45, 0.6), power=0.8, clear=False, ortho=None):
    s = bpy.context.scene; cycles(samples); s.cycles.use_denoising = False
    try: s.cycles.use_denoising = True
    except Exception: pass
    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); bpy.context.collection.objects.link(cam)
    cam.data.lens = lens; cam.location = eye; cam.rotation_euler = (Vector(look) - Vector(eye)).to_track_quat('-Z', 'Y').to_euler()
    if ortho: cam.data.type = 'ORTHO'; cam.data.ortho_scale = ortho
    s.camera = cam
    li = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN')); li.data.energy = sun; li.data.angle = 0.15; li.rotation_euler = (math.radians(48), math.radians(12), math.radians(35)); bpy.context.collection.objects.link(li)
    w = s.world or bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True
    bg = w.node_tree.nodes.get('Background') or w.node_tree.nodes.new('ShaderNodeBackground'); bg.inputs[0].default_value = (*sky, 1); bg.inputs[1].default_value = power
    s.render.film_transparent = clear
    s.render.resolution_x, s.render.resolution_y = size; s.render.resolution_percentage = 100
    s.render.image_settings.file_format = 'PNG'; s.render.image_settings.color_mode = 'RGBA' if clear else 'RGB'
    s.render.filepath = path
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam); bpy.data.objects.remove(li)
    print('picture', path, flush=True)
