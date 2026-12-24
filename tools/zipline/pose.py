#!/usr/bin/env python3
"""Makes the hanging pose of d8-zipline (anims/zipline.json): both hands on the bar, the legs swinging a little.

    python3 tools/zipline/pose.py <day8-core checkout>

It reads where the bones of the player are from Day8Core's own table (src/Day8Core/Api/PoseRig.cs), works out the angles and
says where the hands end up, so that they fit the bar of the trolley. Needs nothing but Python.
"""
import json, math, os, re, sys

core = sys.argv[1]
src = open(os.path.join(core, 'src/Day8Core/Api/PoseRig.cs'), encoding='utf-8-sig').read()


def table(name):
    m = re.search(r'\b' + name + r' =\s*\{(.*?)\};', src, re.S)
    return m.group(1)


names = re.findall(r'"([^"]+)"', table('BoneName'))
parent = [int(x) for x in re.findall(r'-?\d+', table('BoneParent'))]
nums = [float(x) for x in re.findall(r'(-?\d+(?:\.\d+)?)f', table('SitPose'))]
pos = {n: nums[i * 7 + 4:i * 7 + 7] for i, n in enumerate(names)}
up = {n: (names[parent[i]] if parent[i] >= 0 else None) for i, n in enumerate(names)}


def mul(a, b):
    ax, ay, az, aw = a; bx, by, bz, bw = b
    return (aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx,
            aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz)


def inv(q): return (-q[0], -q[1], -q[2], q[3])
def turn(q, v):
    r = mul(mul(q, (v[0], v[1], v[2], 0)), inv(q)); return r[:3]
def about(axis, deg):
    n = math.sqrt(sum(x * x for x in axis)); s = math.sin(math.radians(deg) / 2) / n
    return (axis[0] * s, axis[1] * s, axis[2] * s, math.cos(math.radians(deg) / 2))
def norm(v):
    n = math.sqrt(sum(x * x for x in v)); return tuple(x / n for x in v)
def fromto(a, b):
    a, b = norm(a), norm(b); d = sum(x * y for x, y in zip(a, b))
    c = (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
    q = (c[0], c[1], c[2], 1 + d); n = math.sqrt(sum(x * x for x in q)); return tuple(x / n for x in q)


ONE = (0, 0, 0, 1)
HIPS = 0.97


def pose(w):
    """w: -1 to 1, where the body is in its swing."""
    q = {}
    q['Hips'] = about((1, 0, 0), 2 * w)
    for b in ('Spine', 'Spine1', 'Spine2', 'Spine3'): q[b] = about((1, 0, 0), -1.2 - 0.6 * w)
    q['Neck'] = about((1, 0, 0), 4); q['Head'] = about((1, 0, 0), 2)
    legs = {'Left': (-13 - 5 * w, 24 + 6 * w), 'Right': (-4 - 6 * w, 34 + 7 * w)}
    for side, (thigh, knee) in legs.items():
        q[side + 'UpLeg'] = about((1, 0, 0), thigh); q[side + 'Leg'] = about((1, 0, 0), knee)
        q[side + 'Foot'] = about((1, 0, 0), 28); q[side + 'ToeBase'] = ONE
    return q


def world(q, bone):
    chain = []
    while bone: chain.append(bone); bone = up[bone]
    r, p = ONE, (0, HIPS, 0)
    for b in reversed(chain):
        if b != 'Hips':
            d = turn(r, pos[b]); p = tuple(x + y for x, y in zip(p, d))
        r = mul(r, q.get(b, ONE))
    return p, r


SHOULDER = {'Left': (0, -0.06105, 0, 0.99813), 'Right': (0.99813, 0, -0.06105, 0)}
GRIP = {'Left': -0.20, 'Right': 0.20}      # metres beside the middle of the bar


def arms(q, bar):
    for side in ('Left', 'Right'):
        sign = -1 if side == 'Left' else 1
        # the shoulder goes up with the arm
        q[side + 'Shoulder'] = mul(about((0, 0, 1), sign * 16), SHOULDER[side])
        arm, fore, hand = side + 'Arm', side + 'ForeArm', side + 'Hand'
        a, base = world(q, arm)                                   # the shoulder joint; q[arm] is not set yet
        L1 = math.sqrt(sum((x - y) ** 2 for x, y in zip(world({**q, arm: ONE}, fore)[0], a)))
        e0, _ = world({**q, arm: ONE}, fore); h0, _ = world({**q, arm: ONE, fore: ONE}, hand)
        L2 = math.sqrt(sum((x - y) ** 2 for x, y in zip(h0, e0)))
        t = (GRIP[side], bar - 0.085, 0.0)                        # the wrist, a palm under the bar
        d = tuple(x - y for x, y in zip(t, a)); D = min(math.sqrt(sum(x * x for x in d)), (L1 + L2) * 0.995); u = norm(d)
        k = (D * D + L1 * L1 - L2 * L2) / (2 * D); out = math.sqrt(max(0, L1 * L1 - k * k))
        bend = (sign * 0.8, 0, 0.6)                               # the elbows point outward and ahead
        s = sum(x * y for x, y in zip(bend, u)); bend = norm(tuple(x - s * y for x, y in zip(bend, u)))
        elbow = tuple(a[i] + u[i] * k + bend[i] * out for i in range(3)); wrist = tuple(a[i] + u[i] * D for i in range(3))
        # turn the bones so, and the palm to the front in three parts: skin does not like it all at the wrist
        def aim(bone, before, child, goal, twist):
            p, r = world({**q, bone: ONE}, bone); c, _ = world({**q, bone: ONE}, child)
            now = tuple(x - y for x, y in zip(c, p)); want = tuple(x - y for x, y in zip(goal, p))
            wr = mul(about(want, twist), mul(fromto(now, want), r))
            q[bone] = mul(inv(r), wr)
        aim(arm, None, fore, elbow, sign * -35)
        aim(fore, None, hand, wrist, sign * -30)
        # the hand straight up around the bar; turned so that the row of knuckles lies along the bar, the first finger inward
        mid, first, last = side + 'HandMiddle1', side + 'HandIndex1', side + 'HandPinky1'
        up_ = (wrist[0], wrist[1] + 1, wrist[2] - 0.1)
        best = None
        for deg in range(-180, 180, 3):
            aim(hand, None, mid, up_, deg)
            i, p = world(q, first)[0], world(q, last)[0]
            score = -sign * (i[0] - p[0]) - 0.3 * abs(i[2] - p[2])
            if best is None or score > best[0]: best = (score, deg)
        aim(hand, None, mid, up_, best[1])
        if side == 'Left' and not getattr(arms, 'told', None): arms.told = 1; print('the wrist turns', best[1], 'degrees')
        for f in ('Index', 'Middle', 'Ring', 'Pinky'):
            for i, deg in ((1, 62), (2, 80), (3, 48)): q[f'{side}Hand{f}{i}'] = about((0, 0, 1), deg)
    return q


def main():
    T = [0, 0.9, 1.8, 2.7, 3.6]; W = [0, 1, 0, -1, 0]
    bar = float(os.environ.get('BAR', '1.86'))
    keys = [arms(pose(w), bar) for w in W]
    for side in ('Left', 'Right'):
        w, r = world(keys[0], side + 'Hand'); m, _ = world(keys[0], side + 'HandMiddle1'); th, _ = world(keys[0], side + 'HandThumb1')
        print(side, 'wrist', [round(x, 3) for x in w], 'knuckles', [round(x, 3) for x in m], 'thumb', [round(x, 3) for x in th], 'elbow', [round(x, 3) for x in world(keys[0], side + 'ForeArm')[0]])
    for side in ('Left', 'Right'): print(side, {f: [round(x, 3) for x in world(keys[0], side + 'Hand' + f)[0]] for f in ('Index1', 'Index3', 'Pinky1', 'Pinky3')})
    print('head', [round(x, 3) for x in world(keys[0], 'Head')[0]], 'left foot', [round(x, 3) for x in world(keys[0], 'LeftFoot')[0]])
    bones = {b: {'t': T, 'r': [[round(x, 5) for x in k[b]] for k in keys]} for b in keys[0]}
    clip = {'hang': {'length': 3.6, 'loop': True, 'mask': 'full', 'blendIn': 0.25, 'blendOut': 0.25, 'ease': True, 'bones': bones}}
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../resources/d8-zipline/anims/zipline.json')
    open(out, 'w').write(json.dumps(clip, separators=(',', ':')) + '\n')
    print(os.path.getsize(out), 'bytes')


main()
