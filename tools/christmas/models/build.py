# d8-christmas models: makes everything. blender -b -P build.py -- [names] [--quick]
#   presents  crate  sleigh  traces  deer  deco (or Deco_TreeSmall, Deco_Wreath ...)  icons
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import lib, materials
from lib import *

args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
quick = '--quick' in args
names = [a for a in args if not a.startswith('--')] or ['presents', 'crate', 'sleigh', 'santa', 'hat', 'traces', 'deer']
PIC = os.path.join(OUT, 'pictures'); os.makedirs(PIC, exist_ok=True)
Q = 0.5 if quick else 1


def fresh():
    lib.SPEC.clear(); reset(); materials.setup()


def plain(name, color):
    m = bpy.data.materials.new(name); m.use_nodes = True
    p = m.node_tree.nodes['Principled BSDF']; p.inputs['Emission Color'].default_value = (*color, 1); p.inputs['Emission Strength'].default_value = 4; p.inputs['Base Color'].default_value = (*color, 1)
    return m


BULBS = {'Bulb_Warm': (1, 0.62, 0.22), 'Bulb_Red': (1, 0.05, 0.03), 'Bulb_Green': (0.05, 0.85, 0.16), 'Bulb_Blue': (0.08, 0.32, 1)}

if 'presents' in names:
    fresh(); import presents
    p = presents.small()
    for i, o in enumerate(p.values()): o.location.x = i * 0.7
    out = []
    for n, o in p.items():
        o.location = (0, 0, 0); bake(o, n, int(512 * Q), ao_dist=0.12); use_baked(o, n); out.append(mesh(o, n))
    write('presents', dict(meshes=out))
    for i, o in enumerate(p.values()): o.location.x = (i - 1) * 0.62
    picture(os.path.join(PIC, 'presents.png'), (0.6, 2.4, 1.3), (0, 0, 0.17), (960, 480), 55)

if 'crate' in names:
    fresh(); import presents
    o = presents.crate(); bake(o, 'PresentCrate', int(1024 * Q)); use_baked(o, 'PresentCrate')
    write('crate', dict(meshes=[mesh(o, 'PresentCrate')]))
    picture(os.path.join(PIC, 'crate.png'), (1.9, 3.4, 2.1), (0, 0, 0.6), (720, 640), 50)

if 'sleigh' in names:
    fresh(); import sleigh
    parts, bulbs = sleigh.sleigh()
    parts += sleigh.reins()
    o = join(parts, 'Sleigh'); print('sleigh triangles', tris(o), flush=True)
    groups = {}
    for n, b in bulbs: groups.setdefault(n, []).append(b)
    lights = []
    for n, bs in groups.items():
        for b in bs: b.data.materials.clear(); b.data.materials.append(bpy.data.materials.get(n) or plain(n, BULBS[n]))
        lights.append(join(bs, n))
    for b in lights: b.hide_render = True
    bake(o, 'Sleigh', int(2048 * Q)); use_baked(o, 'Sleigh')
    for b in lights: b.hide_render = False
    b = join(lights, 'Bulbs')
    write('sleigh', dict(meshes=[mesh(o, 'Sleigh'), mesh(b, 'SleighBulbs')]))
    picture(os.path.join(PIC, 'sleigh_side.png'), (6.2, 2.2, 1.9), (0, 0.1, 1.05), (1100, 640), 50)

if 'santa' in names:
    fresh(); import santa
    o = santa.santa(int(2048 * Q)); print('santa triangles', tris(o), flush=True); write('santa', dict(meshes=[mesh(o, 'Santa')]))
    picture(os.path.join(PIC, 'santa.png'), (0.42, 1.35, 1.80), (0, 0.06, 1.735), (760, 760), 70, 16, 3.0, (0.42, 0.50, 0.62), 0.8)

if 'hat' in names:
    fresh(); import santa
    o = santa.hat(int(512 * Q)); print('hat triangles', tris(o), flush=True); write('hat', dict(meshes=[mesh(o, 'SantaHat')]))
    picture(os.path.join(PIC, 'hat.png'), (0.5, 1.0, 0.25), (0, 0, 0), (500, 500), 70, 16, 3.0, (0.42, 0.50, 0.62), 0.8)

if 'traces' in names:
    fresh(); import sleigh
    parts, bulbs = sleigh.traces(); o = join(parts, 'Traces')
    groups = {}
    for n, b in bulbs: groups.setdefault(n, []).append(b)
    lights = []
    for n, bs in groups.items():
        for b in bs: b.data.materials.clear(); b.data.materials.append(bpy.data.materials.get(n) or plain(n, BULBS[n]))
        lights.append(join(bs, n))
    for b in lights: b.hide_render = True
    bake(o, 'Traces', int(1024 * Q)); use_baked(o, 'Traces')
    write('traces', dict(meshes=[mesh(o, 'Traces'), mesh(join(lights, 'Bulbs'), 'TracesBulbs')], team=[c for p in sleigh.TEAM for c in p], aside=sleigh.ASIDE))

if 'deer' in names:
    fresh(); import sleigh
    o, w = sleigh.deer(); print('deer triangles', tris(o), flush=True)
    bake(o, 'Reindeer', int(1024 * Q), ao_dist=0.25); use_baked(o, 'Reindeer')
    write('deer', dict(meshes=[mesh(o, 'Reindeer', w)], bones=[dict(name=b[0], parent=b[1] or '', pos=[b[2][0], b[2][2], b[2][1]]) for b in sleigh.BONES], clip=sleigh.gallop()))
    picture(os.path.join(PIC, 'deer.png'), (3.6, 1.7, 1.6), (0, 0.15, 1.15), (900, 720), 50)

# Decorations: 'deco' for all, or the names of some (Deco_Wreath). Each in a file of its own.
some = [n for n in names if n.startswith('Deco_')]
if 'deco' in names or some:
    import foliage, deco
    if not (os.path.exists(os.path.join(TEX, 'Fir_a.png')) and '--keepfir' in args): fresh(); foliage.picture_of_fir('Fir', int(2048 * Q), 8 if quick else 48)
    fresh(); kit = deco.make_kit(int(2048 * Q))
    from collections import Counter
    for p in deco.everything(kit, some or None):
        print('parts', p['name'], [{m: dict(Counter(len(x[3]) for x in l).most_common(7)) for m, l in g.m.items()} for g in p['lods']], flush=True)
        flat = lambda l: [float(c) for x in l for c in x]
        write('deco_' + p['name'], dict(name=p['name'], lods=[g.json(p['name'] + str(i)) for i, g in enumerate(p['lods'])], screens=p['screens'], boxes=flat(p['boxes']), capsules=flat(p['capsules'])))

# Pictures for the inventory: 160 x 160, seen a little from above.
if 'icons' in names:
    ICONS = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', 'resources', 'd8-christmas', 'icons')
    only = [a[2:] for a in args if a.startswith('--d8xmas')]
    def icon(name, make, eye, look, size):
        if only and name not in only: return
        fresh(); make(); f = os.path.join(PIC, name + '.png')
        picture(f, eye, look, (640, 640), 85, 20 if quick else 90, 3.6, (0.80, 0.84, 0.92), 0.75, True, size)
        img = bpy.data.images.load(f); img.scale(160, 160); img.filepath_raw = os.path.join(ICONS, name + '.png'); img.file_format = 'PNG'; img.save()
    import presents, treats
    icon('d8xmasPresent', lambda: presents.gift((0.42, 0.34, 0.30), 'paper_stars', 'satin_gold', 0.045, loops=4, seed=2), (1.1, 1.9, 1.35), (0, 0, 0.185), 0.62)
    icon('d8xmasCocoa', treats.cocoa, (0.20, 0.42, 0.30), (0.006, 0.004, 0.056), 0.158)
    icon('d8xmasGingerbread', treats.gingerbread, (0.16, 0.60, 0.12), (0, 0, 0.002), 0.186)
    icon('d8xmasCandyCane', treats.cane_big, (0.62, 0.30, 0.16), (0, 0.030, 0.150), 0.335)
