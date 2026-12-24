# d8-christmas models: presents, small ones to find and the big one of the air drop.
import math, random
from mathutils import Matrix, Vector
from lib import *


# A bow of ribbon loops on top of something. n loops round, size = how far a loop reaches.
def bow(at, size, width, mat, n=2, tails=2, turn=0.35, layers=1, seed=1):
    rnd = random.Random(seed); out = []; c = Vector(at)
    for k in range(layers):
        s = size * (1 - 0.28 * k); lift = size * (0.10 + 0.30 * k)
        for i in range(n):
            a = turn + 2 * math.pi * (i + 0.5 * k) / n + rnd.uniform(-0.08, 0.08)
            d = Vector((math.cos(a), math.sin(a), 0)); side = Vector((-math.sin(a), math.cos(a), 0)); u = Vector((0, 0, 1))
            pts = [c, c + d * s * 0.45 + u * (lift + s * 0.30), c + d * s * 0.92 + u * (lift + s * 0.30), c + d * s * 1.0 + u * (lift * 0.5 + s * 0.06), c + d * s * 0.55 + u * s * 0.02, c + u * 0.004]
            out.append(ribbon(pts, width, mat, 0.004 + size * 0.012, side, 5, widths=[width * 0.45, width, width * 1.08, width, width * 0.8, width * 0.45]))
    for i in range(tails):
        a = turn + math.pi / 2 + math.pi * i + rnd.uniform(-0.3, 0.3)
        d = Vector((math.cos(a), math.sin(a), 0)); side = Vector((-math.sin(a), math.cos(a), 0)); u = Vector((0, 0, 1))
        pts = [c + u * 0.01, c + d * size * 0.35 + u * size * 0.13, c + d * size * 0.75 + u * size * 0.03, c + d * size * 1.12 + u * size * 0.07]
        out.append(ribbon(pts, width * 0.9, mat, 0.004 + size * 0.010, side, 5))
    out.append(ball(c + Vector((0, 0, size * 0.10)), (width * 0.55, width * 0.55, size * 0.13), mat, 12))
    return out


# A wrapped box: paper, a crossing ribbon and folds that are not quite straight.
def gift(size, wrap, band, bw=0.05, at=(0, 0, 0), rot=None, loops=2, layers=1, seed=1, bowsize=None, lid=False, knot=True):
    w, d, h = size; out = [box((0, 0, h / 2), (w, d, h), wrap, min(size) * 0.035, seg=3)]
    if lid: out.append(box((0, 0, h * 0.86), (w * 1.035, d * 1.035, h * 0.29), wrap, min(size) * 0.03, seg=3))
    e = 1.045 if lid else 1.012
    out.append(box((0, 0, h / 2), (bw, d * e, h * 1.012), band, 0.002))
    out.append(box((0, 0, h / 2), (w * e, bw, h * 1.012), band, 0.002))
    bs = bowsize or min(w, d) * 0.36
    if knot: out += bow((0, 0, h * 1.004), bs, bw * 1.15, band, loops, 2, 0.5, layers, seed)
    M = Matrix.Translation(at) @ (rot or Matrix.Identity(4))
    for o in out: o.data.transform(M)
    return out


def small():
    a = gift((0.42, 0.34, 0.30), 'paper_stars', 'satin_gold', 0.045, loops=4, seed=2)
    b = gift((0.32, 0.32, 0.38), 'paper_flakes', 'satin_cream', 0.040, loops=4, seed=5, lid=True)
    # a round box
    c = [tube([(0, 0, 0.0), (0, 0, 0.004), (0, 0, 0.20), (0, 0, 0.21)], [0.185, 0.19, 0.19, 0.185], 'paper_trees', 40),
         tube([(0, 0, 0.155), (0, 0, 0.158), (0, 0, 0.248), (0, 0, 0.252)], [0.196, 0.2, 0.2, 0.19], 'satin_red', 40),
         box((0, 0, 0.127), (0.045, 0.405, 0.254), 'satin_cream', 0.002), box((0, 0, 0.127), (0.405, 0.045, 0.254), 'satin_cream', 0.002)]
    c += bow((0, 0, 0.254), 0.135, 0.05, 'satin_cream', 5, 2, 0.2, 1, 9)
    return {'Present_A': join(a, 'Present_A'), 'Present_B': join(b, 'Present_B'), 'Present_C': join(c, 'Present_C')}


# As big as the game's crate (1.1 m), with a lid and a rosette. The parachute hangs above it.
def crate():
    o = gift((1.14, 1.14, 1.02), 'big_stars', 'satin_gold', 0.15, loops=6, layers=2, seed=4, bowsize=0.40, lid=True)
    tag = box((0.37, 0.592, 0.52), (0.26, 0.012, 0.16), 'satin_cream', 0.004, Matrix.Rotation(0.18, 4, 'Y'))
    cord = tube([(0.03, 0.60, 0.74), (0.13, 0.615, 0.66), (0.25, 0.605, 0.575)], 0.006, 'satin_red', 6, 4)
    return join(o + [tag, cord], 'PresentCrate')
