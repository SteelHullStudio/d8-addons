# d8-tv: measures the glass of the TV models in a local 7 Days to Die install and checks shared/models.lua against it.
#
#   python3 -I tests/measure_models.py <7 Days To Die folder> [path to shared/models.lua]
#
# Needs UnityPy (pip install UnityPy). It only reads the game's asset bundles and prints numbers; nothing of the game
# is copied. For every model in D8Tv.Models it finds <model>Prefab.prefab, takes the model's flat screen part (the
# child whose name starts with "screen", its most detailed level), and measures in the prefab's own space:
#   glass  the middle of that part (on a curved glass: the plane through its front-most point), size its width and
#          height, tilt its turn when it does not face +z (Unity Euler angles), curved when it is not flat, and on a
#          curved glass the opening in the bezel around it (opening: width and height)
#   box    the whole model as the game's renderers report it (each renderer's own box, turned and scaled)
# Then it prints each model as a Lua row and the differences to models.lua (exit 1 when one is off by more than
# 0.2 mm or 0.05 degrees).
import json
import math
import os
import re
import sys

import UnityPy

BUNDLES = ('electrical.bundle', 'commercial.bundle')


def qmat(q):
    x, y, z, w = q.x, q.y, q.z, q.w
    return [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
            [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
            [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]


def mmul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(4)) for j in range(4)] for i in range(4)]


def trs(tr):
    p, q, s = tr.m_LocalPosition, tr.m_LocalRotation, tr.m_LocalScale
    r = qmat(q)
    return [[r[0][0] * s.x, r[0][1] * s.y, r[0][2] * s.z, p.x], [r[1][0] * s.x, r[1][1] * s.y, r[1][2] * s.z, p.y],
            [r[2][0] * s.x, r[2][1] * s.y, r[2][2] * s.z, p.z], [0, 0, 0, 1]]


def ap(m, v):
    return [m[i][0] * v[0] + m[i][1] * v[1] + m[i][2] * v[2] + m[i][3] for i in range(3)]


def apd(m, v):
    return [m[i][0] * v[0] + m[i][1] * v[1] + m[i][2] * v[2] for i in range(3)]


def sub(a, b): return [a[i] - b[i] for i in range(3)]
def add(a, b): return [a[i] + b[i] for i in range(3)]
def mul(a, s): return [c * s for c in a]
def dot(a, b): return sum(a[i] * b[i] for i in range(3))
def cross(a, b): return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]


def norm(a):
    n = math.sqrt(dot(a, a)) or 1.0
    return [c / n for c in a]


def normal_matrix(m):
    # the inverse transpose of the upper 3x3: turns mesh normals like the mesh
    a = [[m[i][j] for j in range(3)] for i in range(3)]
    det = (a[0][0] * (a[1][1] * a[2][2] - a[1][2] * a[2][1]) - a[0][1] * (a[1][0] * a[2][2] - a[1][2] * a[2][0])
           + a[0][2] * (a[1][0] * a[2][1] - a[1][1] * a[2][0]))
    cof = [[(a[1][1] * a[2][2] - a[1][2] * a[2][1]), -(a[1][0] * a[2][2] - a[1][2] * a[2][0]), (a[1][0] * a[2][1] - a[1][1] * a[2][0])],
           [-(a[0][1] * a[2][2] - a[0][2] * a[2][1]), (a[0][0] * a[2][2] - a[0][2] * a[2][0]), -(a[0][0] * a[2][1] - a[0][1] * a[2][0])],
           [(a[0][1] * a[1][2] - a[0][2] * a[1][1]), -(a[0][0] * a[1][2] - a[0][2] * a[1][0]), (a[0][0] * a[1][1] - a[0][1] * a[1][0])]]
    return [[cof[i][j] / det for j in range(3)] for i in range(3)]


def components(go):
    out = []
    for c in go.m_Component:
        ptr = c.component if hasattr(c, 'component') else c
        try:
            o = ptr.read()
            out.append((o.object_reader.type.name, o))
        except Exception:
            pass
    return out


def mesh_points(mesh):
    vs, ns = [], []
    for line in mesh.export().splitlines():
        if line.startswith('v '):
            _, x, y, z = line.split()[:4]
            vs.append([-float(x), float(y), float(z)])   # the OBJ export mirrors x
        elif line.startswith('vn '):
            _, x, y, z = line.split()[:4]
            ns.append([-float(x), float(y), float(z)])
    return vs, ns


def euler(f):
    # Unity Quaternion.Euler(x, y, z) = Ry * Rx * Rz; f = the quad's x, y and z axes (columns)
    def m(r, c): return f[c][r]
    x = math.asin(max(-1.0, min(1.0, -m(1, 2))))
    if abs(math.cos(x)) > 1e-6:
        y, z = math.atan2(m(0, 2), m(2, 2)), math.atan2(m(1, 0), m(1, 1))
    else:
        y, z = math.atan2(-m(2, 0), m(0, 0)), 0.0
    return [math.degrees(x), math.degrees(y), math.degrees(z)]


def measure(root_go):
    rs = []

    def walk(tr, pm, active):
        go = tr.m_GameObject.read()
        m = mmul(pm, trs(tr))
        act = active and go.m_IsActive
        cl = components(go)
        mf = next((o for t, o in cl if t == 'MeshFilter'), None)
        mr = next((o for t, o in cl if t == 'MeshRenderer'), None)
        if mf is not None and mr is not None and mf.m_Mesh:
            rs.append((go.m_Name, m, mf.m_Mesh.read(), bool(mr.m_Enabled) and act))
        for ch in tr.m_Children:
            walk(ch.read(), m, act)

    tr = next(o for t, o in components(root_go) if t == 'Transform')
    walk(tr, [[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]], True)
    lo, hi = [1e9] * 3, [-1e9] * 3
    for _, m, mesh, on in rs:
        if not on:
            continue
        c, e = mesh.m_LocalAABB.m_Center, mesh.m_LocalAABB.m_Extent
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    p = ap(m, [c.x + sx * e.x, c.y + sy * e.y, c.z + sz * e.z])
                    lo = [min(lo[i], p[i]) for i in range(3)]
                    hi = [max(hi[i], p[i]) for i in range(3)]
    screens = sorted((r for r in rs if r[0].lower().startswith('screen') and r[3]), key=lambda r: r[0])
    if not screens:
        return None
    gname, gm, gmesh, _ = screens[0]
    vs, ns = mesh_points(gmesh)
    pts = [ap(gm, v) for v in vs]
    nm = normal_matrix(gm)
    ref_up = norm(apd(gm, [0, 1, 0]))
    if len(pts) == 4:
        mesh_n = norm([sum(nm[i][j] * ns[0][j] for j in range(3)) for i in range(3)])
        n = norm(cross(sub(pts[1], pts[0]), sub(pts[2], pts[0])))
        if dot(n, mesh_n) < 0:
            n = mul(n, -1)
        edges = [norm(sub(pts[j], pts[i])) for i in range(4) for j in range(4) if i < j]
        up = max((e for e in edges if abs(dot(e, n)) < 1e-3), key=lambda e: abs(dot(e, ref_up)))
        if dot(up, ref_up) < 0:
            up = mul(up, -1)
    else:
        total = [0.0, 0.0, 0.0]
        for v in ns:
            total = add(total, v)
        n = norm([sum(nm[i][j] * total[j] for j in range(3)) for i in range(3)])
        up = ref_up
    up = norm(sub(up, mul(n, dot(up, n))))
    xax = cross(up, n)
    origin = [sum(p[i] for p in pts) / len(pts) for i in range(3)]
    pu = [dot(sub(p, origin), xax) for p in pts]
    pv = [dot(sub(p, origin), up) for p in pts]
    pn = [dot(sub(p, origin), n) for p in pts]
    center = add(add(origin, mul(xax, (max(pu) + min(pu)) / 2)), mul(up, (max(pv) + min(pv)) / 2))
    center = add(center, mul(n, max(pn)))
    w, h = max(pu) - min(pu), max(pv) - min(pv)
    r = {'glass': center, 'size': [w, h], 'tilt': euler([xax, up, n]), 'curved': len(pts) != 4, 'box': lo + hi}
    if r['curved']:
        # A flat screen cannot lie on a curved glass: it fills the opening in the bezel around the glass instead. The
        # opening: the nearest body points just outside the glass, on its sides and above and below it, that are not
        # behind the glass (the body of the same detail level as the glass).
        lod = re.search(r'(_LOD\d+)$', gname)
        body = [b for b in rs if not b[0].lower().startswith('screen') and b[3] and (not lod or b[0].endswith(lod.group(1)))]
        rim = min(dot(sub(p, center), n) for p in pts)
        side, top, bottom = None, None, None
        for _, m, mesh, _ in body:
            for v in mesh_points(mesh)[0]:
                d = sub(ap(m, v), center)
                u, vv, dn = dot(d, xax), dot(d, up), dot(d, n)
                if dn < rim - 0.002:
                    continue
                if abs(vv) < h / 2 - 0.001 and w / 2 + 0.002 < abs(u) < w / 2 + 0.05:
                    side = abs(u) if side is None else min(side, abs(u))
                if abs(u) < w / 2 - 0.001 and h / 2 + 0.002 < vv < h / 2 + 0.05:
                    top = vv if top is None else min(top, vv)
                if abs(u) < w / 2 - 0.001 and -h / 2 - 0.05 < vv < -h / 2 - 0.002:
                    bottom = vv if bottom is None else max(bottom, vv)
        if side is not None and top is not None and bottom is not None:
            r['opening'] = [2 * side, top - bottom]
            r['opening_shift'] = (top + bottom) / 2
    return r


def lua_row(name, r):
    def f(v):
        s = '%.4f' % v
        return '0.0000' if s == '-0.0000' else s
    extra = ''
    if any(abs(a) > 0.005 for a in r['tilt']):
        extra += ', tilt = { %s }' % ', '.join(('%.2f' % a).replace('-0.00', '0.00') for a in r['tilt'])
    if r['curved']:
        extra += ', curved = true'
    if r.get('opening'):
        extra += ', opening = { %s }' % ', '.join(f(v) for v in r['opening'])
    return '%s = { glass = { %s }, size = { %s }%s, box = { %s } },' % (
        name, ', '.join(f(v) for v in r['glass']), ', '.join(f(v) for v in r['size']), extra, ', '.join(f(v) for v in r['box']))


def read_table(path):
    text = open(path, encoding='utf-8').read()
    body = text.split('D8Tv.Models = {', 1)[1].split('\nD8Tv.Blocks', 1)[0]
    rows = {}
    num = r'(-?[\d.]+)'
    pat = re.compile(r'(\w+)\s*=\s*\{\s*glass = \{\s*' + r',\s*'.join([num] * 3) + r'\s*\},\s*size = \{\s*' + num + r',\s*' + num
                     + r'\s*\}(?:,\s*tilt = \{\s*' + r',\s*'.join([num] * 3) + r'\s*\})?(,\s*curved = true)?'
                     + r'(?:,\s*opening = \{\s*' + num + r',\s*' + num + r'\s*\})?,\s*box = \{\s*'
                     + r',\s*'.join([num] * 6) + r'\s*\}\s*\}')
    for m in pat.finditer(body):
        g = m.groups()
        rows[g[0]] = {'glass': [float(v) for v in g[1:4]], 'size': [float(v) for v in g[4:6]],
                      'tilt': [float(v) for v in g[6:9]] if g[6] else [0.0, 0.0, 0.0], 'curved': bool(g[9]),
                      'opening': [float(v) for v in g[10:12]] if g[10] else None, 'box': [float(v) for v in g[12:18]]}
    return rows


def main():
    if len(sys.argv) < 2:
        print(__doc__ or 'usage: measure_models.py <7 Days To Die folder> [models.lua]')
        return 2
    game = sys.argv[1]
    table_path = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'shared', 'models.lua')
    table = read_table(table_path)
    wanted = {name + 'Prefab': name for name in table}
    found = {}
    base = os.path.join(game, 'Data', 'Addressables', 'Standalone', 'automatic_assets_entities')
    for bundle in BUNDLES:
        env = UnityPy.load(os.path.join(base, bundle))
        for path, obj in env.container.items():
            if obj.type.name != 'GameObject' or not path.endswith('.prefab'):
                continue
            prefab = path.rsplit('/', 1)[-1][:-len('.prefab')]
            if prefab in wanted and wanted[prefab] not in found:
                r = measure(obj.read())
                if r:
                    found[wanted[prefab]] = r
    bad = 0
    for name in sorted(table):
        have = table[name]
        r = found.get(name)
        if not r:
            print('MISSING %s: no %sPrefab with a screen part in the bundles' % (name, name))
            bad += 1
            continue
        d = max([abs(a - b) for a, b in zip(r['glass'] + r['size'] + r['box'], have['glass'] + have['size'] + have['box'])])
        if r.get('opening') or have.get('opening'):
            if not (r.get('opening') and have.get('opening')):
                d = 1.0
            else:
                d = max([d] + [abs(a - b) for a, b in zip(r['opening'], have['opening'])])
        dt = max(abs(((a - b + 180) % 360) - 180) for a, b in zip(r['tilt'], have['tilt']))
        ok = d <= 0.0002 and dt <= 0.05 and r['curved'] == have['curved']
        bad += 0 if ok else 1
        print('%-4s %-30s off by %.5f m, %.3f deg   %s' % ('OK' if ok else 'DIFF', name, d, dt, lua_row(name, r)))
    print(json.dumps({'models': len(table), 'measured': len(found), 'different': bad}))
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
