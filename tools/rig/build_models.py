#!/usr/bin/env python3
"""Models the four fighters from scratch and writes build/rig/<trade>.bin.

    pip install numpy scikit-image fast-simplification
    python3 tools/rig/build_models.py [trade ...]
    godot --headless --path . -s tools/rig/pack_models.gd

The second command turns the output into game/characters/rig/models/*.res.
Everything here is this project's own design, made from the shapes and
materials in the design bible's trade table. No outside mesh is used.
"""
import json
import os
import struct
import sys
from concurrent.futures import ProcessPoolExecutor

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from body import *  # noqa: E402,F403

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "build", "rig")
CORE = ["hips", "spine", "chest", "clav_l", "clav_r"]
CORE_ARMS = CORE + ["arm_l", "arm_r"]
LEGS = ["hips", "thigh_l", "shin_l", "thigh_r", "shin_r"]


class Fighter:
    def __init__(self, name, body):
        self.name, self.b, self.parts = name, body, []

    def add(self, mat, f, lo, hi, bones=None, node=None, group="", voxel=0.007, keep=0.3, line=3.0, soft=0.022):
        v, n, t = mesh(f, lo, hi, voxel, keep)
        self.raw(mat, v, n, t, bones, node, group, line, soft)

    def raw(self, mat, v, n, t, bones=None, node=None, group="", line=0.0, soft=0.022):
        p = {"mat": mat, "node": node or "", "group": group, "line": line, "v": v, "n": n, "t": t}
        if bones:
            idx, w = self.b.weights(v, bones, soft)
            p["bones"], p["bi"], p["bw"] = bones, idx, w
        self.parts.append(p)

    def head(self, f, **face):
        self.add("skin", f, (-0.13, -0.04, -0.15), (0.13, 0.27, 0.14), node="head", voxel=0.0045, keep=0.35, line=2.4)
        for expr, parts in faces(f, **face).items():
            for mat, v, n, t in parts:
                self.raw(mat, v, n, t, node="head", group="face_" + expr)

    def hands(self, size=1.1, mat="skin", mats=None):
        for shape in ("fist", "palm", "claw", "loose"):
            v, n, t = mesh(hand(shape, size), (-0.10, -0.22, -0.09), (0.08, 0.04, 0.05), 0.0045, 0.35, 0.002)
            # The modelled hand is a left hand; the right is its mirror.
            for s, sx in (("l", 1.0), ("r", -1.0)):
                m = V(sx, 1, 1)
                self.raw((mats or {}).get(s, mat), v * m, n * m, t if sx > 0 else t[:, ::-1], node="hand_" + s, group="hand_%s_%s" % (s, shape), line=1.8)

    def save(self):
        os.makedirs(OUT, exist_ok=True)
        blob = bytearray()

        def put(a, kind):
            a = np.ascontiguousarray(a, dtype=kind)
            at = len(blob)
            blob.extend(a.tobytes())
            return [at, int(a.size)]
        head = {"name": self.name, "chains": self.b.chains, "bones": [], "parts": []}
        for b in self.b.j:
            head["bones"].append({"name": b, "parent": self.b.parent[b], "at": [round(float(x), 5) for x in self.b.j[b]]})
        tris = 0
        for p in self.parts:
            e = {k: p[k] for k in ("mat", "node", "group", "line")}
            e["v"], e["n"], e["t"] = put(p["v"], "<f4"), put(p["n"], "<f4"), put(p["t"], "<i4")
            if "bones" in p:
                names = list(self.b.j)
                e["bi"] = put(np.array([names.index(b) for b in p["bones"]])[p["bi"]], "<i4")
                e["bw"] = put(p["bw"], "<f4")
            tris += len(p["t"])
            head["parts"].append(e)
        js = json.dumps(head).encode()
        with open(os.path.join(OUT, self.name + ".bin"), "wb") as fh:
            fh.write(struct.pack("<I", len(js)) + js + bytes(blob))
        return "%s: %d parts, %d triangles in total" % (self.name, len(self.parts), tris)


# ---- shared garment shapes ------------------------------------------------
def between(f, y0, y1, k=0.012):
    return lambda p: smax(smax(f(p), p[:, 1] - y1, k), y0 - p[:, 1], k)


def panel(side, z0, bow, half, y0, y1, thick=0.007, x0=0.0, wave=0.0):
    """A hanging cloth panel. z0 and half are functions of height; bow curls
    the edges back towards the body."""
    def f(p):
        x, y, z = p[:, 0] - x0, p[:, 1], p[:, 2]
        surf = side * (z0(y) - bow * p[:, 0] ** 2 + wave * np.sin(p[:, 0] * 70) * np.clip((y1 - y) / (y1 - y0), 0, 1))
        d = np.abs(z - surf) * 0.92 - thick
        return smax(smax(d, np.abs(x) - half(y), 0.01), np.maximum(y - y1, y0 - y), 0.01)
    return f


def ramp(y0, a, y1, b):
    return lambda y: a + (b - a) * np.clip((y - y0) / (y1 - y0), 0, 1)


def folds(f, centre, axis, amp, freq, spread):
    """Big drawn folds around a joint: few and wide, so the shadow edge they
    make reads as an inked shape and not as noise."""
    c, a = np.asarray(centre, float), np.asarray(axis, float)

    def bump(p):
        q = p - c
        h = q @ a
        ang = np.arctan2(q[:, 0], q[:, 2])
        return amp * np.sin(h * freq + 1.6 * np.sin(ang + 0.6)) * np.exp(-(h / spread) ** 2)
    return bumped(f, bump)


def lock(*pts, r=0.02, tip=0.003):
    n = len(pts)
    return chain([V(*p) for p in pts], [lerp(r, tip, (i / (n - 1)) ** 1.4) for i in range(n)], 0.004)


def mirror(p):
    return (-p[0], p[1], p[2])


# ---- the four trades --------------------------------------------------------
def stonewright():
    b = Body(shoulder=1.26, hip=1.18, limb=1.24, chest=1.18, belly=1.32)
    zf = ramp(0.36, 0.205, 1.0, 0.168)
    for s, sx in (("l", -1), ("r", 1)):
        b.add_chain("apron_" + s, "hips", [(sx * 0.085, 0.90, -0.165), (sx * 0.092, 0.64, -0.185), (sx * 0.098, 0.38, -0.20)], 0.012, 0.45)
    b.add_chain("bob", "hips", [(-0.215, 0.905, -0.055), (-0.232, 0.76, -0.06), (-0.234, 0.655, -0.06)], 0.02, 0.25)
    m = Fighter("earth", b)
    torso = b.torso()
    m.add("skin", b.neck(), (-.1, 1.36, -.1), (.1, 1.58, .1), ["chest", "neck"], voxel=0.006)
    # Undyed canvas work shirt, sleeves cut off above the elbow.
    sleeves = []
    for s in "lr":
        a, e = b.j["arm_" + s], b.j["fore_" + s]
        end = a + (e - a) * 0.74
        sl = clip(chain([a, end + (e - a) * .1], [0.092, 0.090], 0.02), plane(end, e - a), 0.012)
        sleeves.append(folds(sl, a + (e - a) * .45, (e - a) / UPPER, 0.0045, 85, 0.09))
        m.add("skin", b.arm(s), (-.75, .85, -.12) if s == "l" else (.1, .85, -.12), (-.1, 1.5, .12) if s == "l" else (.75, 1.5, .12),
              ["clav_" + s, "arm_" + s, "fore_" + s], keep=0.25)
    shirt = union([between(offset(torso, 0.014), 0.955, 1.47)] + sleeves, 0.035)
    collar = lambda p: np.hypot(p[:, 0], (p[:, 2] + 0.060) * 0.9) - 0.074 - np.clip(p[:, 1] - 1.40, 0, 1) * 0.30
    shirt = cut(shirt, lambda p: smax(collar(p), 1.375 - p[:, 1], 0.02), 0.012)
    m.add("cloth_a", shirt, (-.46, .83, -.24), (.46, 1.52, .22), CORE_ARMS, keep=0.22)
    # Canvas trousers, bloused over the shin.
    legs = []
    for s in "lr":
        h, k, f = b.j["thigh_" + s], b.j["shin_" + s], b.j["foot_" + s]
        low = lerp(k, f, 0.62)
        g = clip(chain([h, lerp(h, k, .5), k, lerp(k, f, .36), low], [0.120, 0.118, 0.094, 0.098, 0.066], 0.04), plane(low + V(0, -.02, 0), (0, -1, 0)), 0.02)
        legs.append(folds(g, lerp(k, f, .34), (0, 1, 0), 0.006, 70, 0.10))
    seat = between(offset(torso, 0.020), 0.80, 0.98)
    m.add("cloth_b", union([seat] + legs, 0.03), (-.30, .20, -.22), (.30, 1.0, .22), LEGS, keep=0.22)
    for s, sx in (("l", -1), ("r", 1)):
        k, f = b.j["shin_" + s], b.j["foot_" + s]
        m.add("skin", union([clip(b.leg(s), plane((0, .32, 0), (0, 1, 0))), b.foot(s)], 0.02), (sx * .14 - .12, -.01, -.27), (sx * .14 + .12, .33, .12), ["shin_" + s, "foot_" + s, "toe_" + s], keep=0.3)
        # Knee pad: three staggered courses, the Stonewright's motif.
        blocks = []
        for row in range(3):
            for col in range(2 if row % 2 == 0 else 3):
                n = 2 if row % 2 == 0 else 3
                w = 0.128 / n
                x = (col - (n - 1) / 2) * w
                yy = 0.545 - row * 0.043
                blocks.append(box(k + V(x, yy - k[1], -0.098 + 7 * x * x), (w / 2 - 0.0030, 0.0185, 0.021), 0.011, euler(0, np.degrees(np.arctan(-14 * x)) * 0.9, 0)))
        m.add("pad", union(blocks), k + V(-.10, -.12, -.15), k + V(.10, .11, -.03), ["thigh_" + s, "shin_" + s], voxel=0.0045, keep=0.3, line=1.6, soft=0.05)
        m.add("leather", clip(between(offset(union([legs["lr".index(s)]]), 0.004), 0.475, 0.500, 0.004), lambda p: -p[:, 2] - 0.05), k + V(-.13, -.05, -.13), k + V(.13, .05, .13), ["thigh_" + s, "shin_" + s], voxel=0.006, line=1.5, soft=0.05)
        # Thick sandals: a slab sole, a toe strap and an ankle strap.
        ft, t = b.j["foot_" + s], b.j["toe_" + s]
        foot2 = lambda p, ff=b.foot(s): ff(p * V(1, 0, 1) + V(0, 0.03, 0))
        sole = lambda p, q=foot2: smax(q(p) - 0.010, np.abs(p[:, 1] - 0.004) - 0.024, 0.008)
        m.add("leather", sole, (sx * .14 - .12, -.03, -.29), (sx * .14 + .12, .05, .13), ["foot_" + s, "toe_" + s], voxel=0.006, keep=0.25)
        straps = union([clip(offset(b.foot(s), 0.008), lambda p, z=t[2]: np.abs(p[:, 2] - z - 0.005 + (p[:, 1] - .03) * .4) - 0.021, 0.004),
                        clip(offset(union([b.foot(s), b.leg(s)], .02), 0.009), lambda p, z=ft[1]: np.abs(p[:, 1] - z - 0.012 + p[:, 2] * .25) - 0.015, 0.004)])
        m.add("strap", straps, (sx * .14 - .12, .0, -.27), (sx * .14 + .12, .16, .13), ["shin_" + s, "foot_" + s, "toe_" + s], voxel=0.0055, line=1.6)
        # Rope-bound forearms.
        e, w = b.j["fore_" + s], b.j["hand_" + s]
        d = (w - e) / FORE
        rope = lambda p, e=e, d=d, arm=b.arm(s, 0.009): smax(arm(p) - 0.006 * np.abs(np.sin(((p - e) @ d) * np.pi / 0.0235)), np.maximum(0.082 - (p - e) @ d, (p - e) @ d - 0.246), 0.008)
        m.add("wrap", rope, np.minimum(e, w) - .08, np.maximum(e, w) + .08, ["arm_" + s, "fore_" + s], voxel=0.0045, keep=0.35, line=1.8)
    # Mason's apron: bib, straps and a split skirt weighted with stone-block hems.
    front = lambda p: p[:, 2] + 0.035
    bib = clip(clip(between(offset(torso, 0.030), 0.90, 1.330), front, 0.01), lambda p: np.abs(p[:, 0]) - (0.128 + 0.10 * np.clip(1.16 - p[:, 1], 0, .3)), 0.012)
    st = [clip(clip(offset(torso, 0.026), lambda p, sx=sx: np.abs(p[:, 0] - sx * (0.098 + 0.05 * np.clip(p[:, 1] - 1.30, 0, 1))) - 0.021, 0.006), lambda p: 1.28 - p[:, 1]) for sx in (-1, 1)]
    m.add("apron", union([bib] + st, 0.008), (-.26, .88, -.25), (.26, 1.50, .20), CORE, keep=0.22)
    # A darker facing along the top of the bib, and a chalk pocket below it.
    wide = lambda p: np.abs(p[:, 0]) - (0.128 + 0.10 * np.clip(1.16 - p[:, 1], 0, .3))
    facing = clip(clip(between(offset(torso, 0.034), 1.286, 1.334, 0.004), front, 0.01), wide, 0.012)
    pocket = clip(clip(between(offset(torso, 0.036), 1.075, 1.185, 0.006), front, 0.01), lambda p: np.abs(p[:, 0]) - 0.066, 0.008)
    m.add("trim", union([facing, pocket]), (-.2, 1.04, -.25), (.2, 1.36, .0), CORE, voxel=0.005, keep=0.3, line=1.3)
    for s, sx in (("l", -1), ("r", 1)):
        bn = ["hips", "apron_%s0" % s, "apron_%s1" % s]
        half = ramp(0.36, 0.099, 0.95, 0.086)
        sk = panel(-1, zf, 1.7, half, 0.375, 0.955, 0.008, sx * 0.096)
        m.add("apron", sk, (sx * .1 - .13, .34, -.24), (sx * .1 + .13, .98, -.04), bn, voxel=0.0062, keep=0.22, soft=0.05)
        hem = []
        for row in range(3):
            n = 3 if row % 2 else 2
            for col in range(n):
                w = 0.186 / n
                x = sx * 0.096 + (col - (n - 1) / 2) * w
                y = 0.405 + row * 0.046
                hem.append(box((x, y, -(zf(np.array(y)) - 1.7 * x * x) - 0.008), (w / 2 - 0.0032, 0.0195, 0.0105), 0.007, euler(0, np.degrees(np.arctan(-3.4 * x)), 0)))
        m.add("hem", union(hem), (sx * .1 - .13, .36, -.24), (sx * .1 + .13, .54, -.04), bn, voxel=0.0045, keep=0.3, line=1.4, soft=0.05)
    belt = union([between(offset(torso, 0.040 + 0.0), 0.945, 0.972, 0.012), between(offset(torso, 0.040), 0.972, 0.999, 0.012)])
    belt = bumped(belt, lambda p: 0.004 * np.sin(np.arctan2(p[:, 0], p[:, 2]) * 34 + p[:, 1] * 150))
    knot = union([ball((-0.185, 0.968, -0.105), 0.030), ball((-0.207, 0.945, -0.085), 0.024), cone((-0.19, .96, -.11), (-0.175, 0.86, -0.135), 0.012, 0.011)], 0.012)
    m.add("rope", union([belt, knot], 0.006), (-.27, .84, -.23), (.27, 1.02, .22), ["hips", "spine"], voxel=0.0055, keep=0.3, line=1.8)
    # The plumb bob every Stonewright carries.
    bob = [cone((-0.215, 0.915, -0.06), (-0.232, 0.775, -0.062), 0.0048, 0.0048)]
    m.add("rope", union(bob), (-.26, .75, -.09), (-.18, .94, -.03), ["bob0"], voxel=0.0035, line=1.2)
    m.add("metal", union([cone((-0.232, 0.765, -0.062), (-0.233, 0.745, -0.062), 0.014, 0.027), cone((-0.233, 0.745, -0.062), (-0.234, 0.665, -0.062), 0.028, 0.004)], 0.004),
          (-.29, .64, -.11), (-.18, .80, -.01), ["bob1"], voxel=0.004, line=1.8)
    # Head: square jaw, cropped sides, thick swept top and a trimmed square beard.
    hf = head(jaw=1.16, cheek=1.05, nose=1.18, narrow=1.02)
    m.head(hf, brow=1.45, wide=0.94, lid=0.10)
    sides = clip(offset(hf, 0.0045), lambda p: smax(0.098 - p[:, 1] - 0.45 * np.clip(p[:, 2] - 0.03, 0, 1), -(p[:, 2] + 0.040 - 0.20 * np.clip(p[:, 1] - .13, 0, 1)), 0.01), 0.004)
    sides = cut(sides, union([ellipsoid((sx * 0.090, 0.098, 0.018), (0.030, 0.036, 0.026)) for sx in (-1, 1)]), 0.004)
    m.add("hair_dark", sides, (-.13, .02, -.12), (.13, .27, .15), node="head", voxel=0.0045, line=1.6)
    top = [ellipsoid((0, 0.215, 0.012), (0.078, 0.042, 0.095))]
    for i, x in enumerate((-0.060, -0.030, 0.0, 0.030, 0.060)):
        lift = 0.262 - 0.30 * abs(x) + 0.006 * (i % 2)
        top.append(lock((x, 0.205, -0.080 + abs(x) * .3), (x * 1.05, lift, -0.066 + abs(x) * .3), (x * 1.0, lift + .006, 0.02), (x * 0.8, 0.225, 0.105), r=0.031, tip=0.008))
    m.add("hair", union(top, 0.010), (-.13, .13, -.14), (.13, .32, .16), node="head", voxel=0.0045, line=2.0)
    beard = clip(offset(union([hf, ellipsoid((0, 0.004, -0.066), (0.050, 0.036, 0.034))], 0.02), 0.0085), lambda p: smax(p[:, 1] - 0.060 - 0.55 * np.clip(np.abs(p[:, 0]) - 0.030, 0, 1), p[:, 2] - 0.004, 0.01), 0.008)
    beard = cut(beard, ellipsoid((0, 0.0425, -0.115), (0.0285, 0.0135, 0.040)), 0.006)
    beard = cut(beard, lambda p: -(0.012 - p[:, 1]) * 0 + (np.hypot(p[:, 0] / 1.0, (p[:, 1] - 0.073)) - 0.018), 0.004)
    m.add("hair", beard, (-.12, -.06, -.15), (.12, .16, .03), node="head", voxel=0.004, keep=0.35, line=1.6)
    m.hands(1.22)
    return m


def tidewright():
    b = Body(shoulder=0.94, hip=0.94, limb=0.86, chest=0.92, belly=0.88, tall=0.045)
    t = 0.045
    for s, sx in (("l", -1), ("c", 0), ("r", 1)):
        b.add_chain("cape_" + s, "chest", [(sx * 0.15, 1.36 + t, 0.125 - abs(sx) * .04), (sx * 0.185, 1.20 + t, 0.165 - abs(sx) * .05), (sx * 0.21, 1.02 + t - (0.05 if s == "l" else 0), 0.19 - abs(sx) * .05)], 0.012, 0.4)
    b.add_chain("flask", "hips", [(0.165, 0.955, 0.02), (0.205, 0.80, 0.03), (0.215, 0.665, 0.03)], 0.05, 0.2)
    m = Fighter("water", b)
    torso = b.torso()
    m.add("skin", b.neck(), (-.1, 1.38, -.1), (.1, 1.64, .1), ["chest", "neck"], voxel=0.006)
    sleeves = []
    for s, sx in (("l", -1), ("r", 1)):
        a, e = b.j["arm_" + s], b.j["fore_" + s]
        end = lerp(a, e, 0.86)
        sl = clip(chain([a, lerp(a, e, .6), end + (e - a) * .1], [0.064, 0.062, 0.058], 0.02), plane(end, e - a), 0.008)
        cuff = clip(clip(chain([a, e], [0.070, 0.066], 0.02), plane(end + (e - a) * .03, e - a), 0.008), plane(end - (e - a) * .12, a - e), 0.008)
        sleeves += [sl, cuff]
        m.add("skin", b.arm(s), (-.7, .9, -.12) if s == "l" else (.08, .9, -.12), (-.08, 1.52, .12) if s == "l" else (.7, 1.52, .12),
              ["clav_" + s, "arm_" + s, "fore_" + s], keep=0.25)
    shirt = union([between(offset(torso, 0.010), 0.965, 1.52), between(offset(b.neck(), 0.010), 1.42 + t, 1.480 + t, 0.006)] + sleeves, 0.016)
    m.add("cloth_a", shirt, (-.40, .87, -.2), (.40, 1.56, .2), CORE_ARMS + ["neck"], keep=0.24)
    legs = []
    for s in "lr":
        h, k, f = b.j["thigh_" + s], b.j["shin_" + s], b.j["foot_" + s]
        low = lerp(k, f, 0.16)
        g = clip(chain([h, lerp(h, k, .5), k, lerp(k, f, .25)], [0.098, 0.090, 0.072, 0.070], 0.04), plane(low, (0, -1, 0)), 0.01)
        legs.append(folds(g, lerp(h, k, .8), (0.2, 1, 0), 0.005, 75, 0.09))
        roll = union([torus(lerp(k, f, .17), 0.064, 0.0175), torus(lerp(k, f, .09), 0.066, 0.0165)], 0.004)
        m.add("cuff", roll, k + V(-.12, -.13, -.12), k + V(.12, .03, .12), ["thigh_" + s, "shin_" + s], voxel=0.006, line=1.8)
        m.add("skin", union([clip(b.leg(s), plane((0, .47, 0), (0, 1, 0))), b.foot(s)], 0.02), f + V(-.12, -.10, -.27), f + V(.12, .41, .10), ["shin_" + s, "foot_" + s, "toe_" + s], keep=0.3)
        shoe = clip(offset(b.foot(s), 0.010), lambda p, y=f[1]: p[:, 1] - 0.062 - 0.75 * np.clip(p[:, 2] + 0.02, 0, 1), 0.008)
        m.add("leather", shoe, f + V(-.12, -.11, -.28), f + V(.12, .10, .11), ["shin_" + s, "foot_" + s, "toe_" + s], voxel=0.006)
        sole = lambda p, q=b.foot(s): smax(q(p * V(1, 0, 1) + V(0, .03, 0)) - 0.013, np.abs(p[:, 1] - 0.002) - 0.015, 0.006)
        m.add("cork", sole, f + V(-.12, -.11, -.29), f + V(.12, -.05, .12), ["foot_" + s, "toe_" + s], voxel=0.006, line=1.6)
    m.add("cloth_b", union([between(offset(torso, 0.014), 0.80, 0.985)] + legs, 0.03), (-.26, .36, -.2), (.26, 1.0, .2), LEGS, keep=0.24)
    belt = between(offset(torso, 0.022), 0.962, 1.000, 0.008)
    m.add("strap", belt, (-.24, .94, -.2), (.24, 1.02, .2), ["hips", "spine"], voxel=0.006, line=1.8)
    # Diagonal sling from the left shoulder to the flask on the right hip.
    n = V(0.80, 0.60, 0.0)
    sling = clip(offset(torso, 0.020), lambda p: np.abs((p - V(0.02, 1.20 + t, 0)) @ n) - 0.019, 0.005)
    m.add("strap", sling, (-.24, .92, -.2), (.24, 1.52, .2), CORE, voxel=0.006, line=1.6)
    # Short oilcloth cape, longer on the left, worn over the shoulders.
    def cape(p):
        x, y, z = p[:, 0], p[:, 1] - t, p[:, 2]
        down = np.clip(1.44 - y, 0, 0.6)
        rx = 0.100 + 1.10 * np.minimum(down, 0.10) + 0.40 * np.clip(down - .10, 0, .10) + 0.10 * np.clip(down - .20, 0, 1)
        rz = 0.085 + 0.42 * np.minimum(down, .13) + 0.16 * np.clip(down - .13, 0, 1)
        r = np.hypot(x / rx, (z - 0.012) / rz)
        ang = np.arctan2(x, z)
        d = (r - 1 - 0.022 * np.sin(ang * 9) * np.clip(down * 3 - .3, 0, 1)) * np.minimum(rx, rz)
        d = np.abs(d) - 0.0065
        hem = 1.055 - 0.055 * np.clip(-x / .2, -1, 1) + 0.30 * np.clip(-z + 0.0, 0, 1)
        d = smax(d, np.maximum(hem - y, y - 1.455), 0.008)
        # Open at the front, wider towards the hem.
        return smax(d, (np.abs(ang) - (2.45 - 2.6 * np.clip(down - 0.06, 0, .34)))  , 0.01)
    m.add("cape", cape, (-.36, .94, -.22), (.36, 1.53, .30), ["chest", "clav_l", "clav_r", "arm_l", "arm_r"] + ["cape_%s%d" % (c, i) for c in "lcr" for i in (0, 1)], voxel=0.0065, keep=0.25, soft=0.04)
    collar = clip(lambda p: np.hypot(np.hypot(p[:, 0] / 1.15, p[:, 2] - 0.010) - 0.088, (p[:, 1] - 1.452 - t - .10 * p[:, 2]) * 0.8) - 0.018, lambda p: -p[:, 2] - 0.075, 0.01)
    m.add("cape_trim", collar, (-.15, 1.40, -.14), (.15, 1.56, .16), ["chest", "neck"], voxel=0.0055, line=1.8)
    # Brass clasp shaped like a valve wheel.
    def wheel(c, r, rot, thick=0.006, spokes=5):
        def f(p):
            q = (p - c) @ rot
            ang = np.arctan2(q[:, 1], q[:, 0])
            rad = np.hypot(q[:, 0], q[:, 1])
            ring = np.hypot(rad - r, q[:, 2]) - thick
            sect = (ang + np.pi / spokes) % (2 * np.pi / spokes) - np.pi / spokes
            sp = np.maximum(np.hypot(rad * np.sin(sect), q[:, 2]) - thick * 0.75, rad - r)
            return np.minimum(np.minimum(ring, sp), np.linalg.norm(q, axis=1) - thick * 1.9)
        return f
    m.add("metal", wheel(V(-0.075, 1.375 + t, -0.118), 0.026, euler(-10, 25, 0), 0.0050), (-.13, 1.36, -.17), (-.02, 1.48, -.06), ["chest"], voxel=0.0032, line=1.3)
    # The flask on its loop: the one hanging shape that marks this trade.
    c = V(0.222, 0.745, 0.03)
    loop = torus((0.200, 0.885, 0.028), 0.070, 0.0085, axis=0)
    m.add("strap", loop, (.16, .78, -.07), (.24, .99, .13), ["flask0"], voxel=0.004, line=1.6)
    flask = union([ellipsoid(c + V(0, -.035, 0), (0.052, 0.078, 0.066)), cone(c + V(0, .03, 0), c + V(0, .072, 0), 0.024, 0.020)], 0.03)
    m.add("metal", flask, c - .13, c + .13, ["flask1"], voxel=0.005, line=2.2)
    m.add("cork", cone(c + V(0, .078, 0), c + V(0, .092, 0), 0.018, 0.016), c + V(-.04, .05, -.04), c + V(.04, .13, .04), ["flask1"], voxel=0.004, line=1.4)
    m.add("cape_trim", wheel(c + V(0.050, -.035, 0), 0.034, euler(0, 90, 0), 0.0055, 6), c + V(.02, -.10, -.06), c + V(.08, .03, .06), ["flask1"], voxel=0.0035, line=1.3)
    # Head: long face, blunt chin-length crop pushed behind one ear.
    hf = head(jaw=0.92, cheek=0.95, nose=0.92, narrow=0.97)
    m.head(hf, brow=0.95, wide=1.02, lash=1.35)
    shell = offset(hf, 0.020)
    cap = clip(shell, lambda p: smax(0.150 + 0.30 * np.clip(-p[:, 2] - 0.060, 0, 1) - p[:, 1] - 1.6 * np.clip(p[:, 2] + 0.035, 0, .12), -0.2 - p[:, 1], 0.01), 0.010)
    bob = [cap]
    for i in range(9):
        a = np.radians(-112 + i * 28)
        r = V(np.sin(a), 0, np.cos(a))
        long = 0.040 if i < 5 else 0.018
        base = V(0, .16, .008) + r * V(.090, 0, .102)
        bob.append(lock(base, V(0, .095, .012) + r * V(.108, 0, .118), V(0, long - .012, .010) + r * V(.100, 0, .108), V(0, long - .050, .004) + r * V(.082, 0, .090), r=0.031, tip=0.009))
    bob.append(lock((-0.028, 0.232, -0.055), (-0.070, 0.196, -0.098), (-0.094, 0.130, -0.082), (-0.096, 0.060, -0.052), r=0.026, tip=0.005))
    bob.append(lock((-0.020, 0.236, -0.055), (0.040, 0.214, -0.092), (0.082, 0.170, -0.066), (0.100, 0.130, -0.014), r=0.024, tip=0.006))
    m.add("hair", union(bob, 0.007), (-.16, -.06, -.16), (.16, .29, .17), node="head", voxel=0.0045, keep=0.3, line=2.0)
    m.add("cork", cone((0.098, 0.180, -0.042), (0.118, 0.140, 0.030), 0.0085, 0.0065), (.06, .11, -.08), (.15, .22, .06), node="head", voxel=0.0035, line=1.3)
    m.hands(1.06)
    return m


def galewright():
    b = Body(shoulder=0.98, hip=0.92, limb=0.84, chest=0.90, belly=0.84)
    for s, sx in (("l", -1), ("r", 1)):
        b.add_chain("vane_" + s, "spine", [(sx * 0.085, 1.10, 0.115), (sx * 0.115, 0.95, 0.165), (sx * 0.145, 0.78, 0.205)], 0.012, 0.35)
        b.add_chain("streamer_" + s, "hips", [(sx * 0.03, 0.985, 0.125), (sx * 0.045, 0.80, 0.150), (sx * 0.055, 0.61, 0.155), (sx * 0.06, 0.42, 0.150)], 0.008, 0.16)
    m = Fighter("air", b)
    torso = b.torso()
    m.add("skin", b.neck(), (-.1, 1.34, -.1), (.1, 1.58, .1), ["chest", "neck"], voxel=0.006)
    ribs = lambda p, y0=1.10: 0.0055 * np.abs(np.sin((p[:, 1] - y0) * np.pi / 0.042)) - 0.002
    sleeves = []
    for s, sx in (("l", -1), ("r", 1)):
        a, e, w = b.j["arm_" + s], b.j["fore_" + s], b.j["hand_" + s]
        end = lerp(e, w, 0.50)
        d = (w - a) / np.linalg.norm(w - a)
        sl = clip(chain([a, lerp(a, e, .7), e, end + d * .04], [0.066, 0.070, 0.082, 0.112], 0.03), plane(end, d), 0.008)
        inner = clip(chain([lerp(e, w, .2), end + d * .06], [0.055, 0.100], 0.02), plane(end - d * .055, -d), 0.0)
        sl = cut(sl, inner, 0.004)
        sleeves.append(bumped(sl, lambda p, a=a, d=d: 0.0050 * np.abs(np.sin(((p - a) @ d) * np.pi / 0.046)) - 0.002))
        m.add("skin", b.arm(s), (-.7, .85, -.12) if s == "l" else (.08, .85, -.12), (-.08, 1.48, .12) if s == "l" else (.7, 1.48, .12),
              ["clav_" + s, "arm_" + s, "fore_" + s], keep=0.25)
        m.add("wrap", clip(offset(b.arm(s), 0.006), lambda p, e=e, d=d: 0.180 - (p - e) @ d, 0.004), np.minimum(e, w) - .06, np.maximum(e, w) + .06, ["fore_" + s], voxel=0.005, line=1.4)
    # Cropped jacket ribbed like a sail, flaring at the hem.
    def flare(p):
        return offset(torso, 0.020)(p) - 0.12 * np.clip(1.20 - p[:, 1], 0, .2)
    jacket = bumped(between(flare, 1.085, 1.445, 0.006), ribs)
    openf = lambda p: np.maximum(np.abs(p[:, 0] - 0.035) - 0.010 - 0.42 * np.clip(p[:, 1] - 1.27, 0, 1), p[:, 2])
    jacket = cut(union([jacket] + sleeves, 0.022), openf, 0.006)
    m.add("cloth_a", jacket, (-.56, .98, -.22), (.56, 1.48, .22), CORE_ARMS + ["fore_l", "fore_r"], voxel=0.0058, keep=0.24)
    inner = between(offset(torso, 0.006), 0.965, 1.42)
    # Only the parts that show: the midriff and the open front.
    inner = clip(inner, lambda p: np.minimum(p[:, 1] - 1.125, np.maximum(np.abs(p[:, 0] - 0.035) - 0.015 - 0.42 * np.clip(p[:, 1] - 1.255, 0, 1), p[:, 2])), 0.004)
    m.add("shirt", inner, (-.22, .9, -.18), (.22, 1.44, .18), CORE, keep=0.2, line=2.0)
    # Louvred tails: three slats a side that fan when the body turns.
    for s, sx in (("l", -1), ("r", 1)):
        bn = ["vane_%s0" % s, "vane_%s1" % s, "spine"]
        slats = []
        for i in range(4):
            y = 1.075 - i * 0.080
            u = (1.10 - y) / 0.32
            c = V(sx * (0.090 + 0.052 * u), y - 0.028, 0.122 + 0.088 * u)
            slats.append(box(c, (0.078 + 0.012 * i, 0.047, 0.006), 0.006, euler(16, sx * 28, sx * 7)))
        m.add("cloth_a", union(slats[::2]), (sx * .12 - .17, .70, .03), (sx * .12 + .17, 1.14, .30), bn, voxel=0.0055, keep=0.3, line=2.0, soft=0.04)
        m.add("shirt", union(slats[1::2]), (sx * .12 - .17, .70, .03), (sx * .12 + .17, 1.14, .30), bn, voxel=0.0055, keep=0.3, line=2.0, soft=0.04)
    legs = []
    for s in "lr":
        h, k, f = b.j["thigh_" + s], b.j["shin_" + s], b.j["foot_" + s]
        low = lerp(k, f, 0.66)
        g = chain([h, lerp(h, k, .45), lerp(h, k, .95), lerp(k, f, .36), low], [0.094, 0.098, 0.098, 0.096, 0.050], 0.04)
        legs.append(folds(g, lerp(k, f, .38), (0, 1, 0), 0.0065, 80, 0.10))
        m.add("wrap", clip(clip(offset(b.leg(s), 0.007), plane((0, .235, 0), (0, 1, 0)), .004), plane((0, .085, 0), (0, -1, 0)), .004), f + V(-.08, -.03, -.08), f + V(.08, .19, .08), ["shin_" + s], voxel=0.0055, line=1.8)
        shoe = clip(offset(union([b.foot(s), b.leg(s)], 0.02), 0.012), lambda p: p[:, 1] - 0.100, 0.008)
        m.add("leather", shoe, f + V(-.12, -.11, -.28), f + V(.12, .08, .11), ["shin_" + s, "foot_" + s, "toe_" + s], voxel=0.006)
    m.add("cloth_b", union([between(offset(torso, 0.014), 0.83, 0.985)] + legs, 0.012), (-.28, .18, -.2), (.28, 1.0, .2), LEGS, keep=0.22)
    # One bright patch, square-stitched.
    k = b.j["shin_r"]
    m.add("trade", clip(offset(legs[1], 0.004), lambda p: np.maximum(np.abs(p[:, 0] - k[0] - .012) - 0.040, np.abs(p[:, 1] - 0.640) - 0.045), 0.006), k + V(-.10, .04, -.17), k + V(.12, .24, -.02), ["thigh_r"], voxel=0.005, line=1.3)
    sash = union([between(offset(torso, 0.026), 0.955, 0.990, .01), between(offset(torso, 0.030), 0.985, 1.022, .01), ball((0, 0.985, 0.135), 0.032)], 0.004)
    m.add("trade", sash, (-.24, .93, -.2), (.24, 1.05, .2), ["hips", "spine"], voxel=0.006, line=1.8)
    for s, sx in (("l", -1), ("r", 1)):
        def ribbon(p, sx=sx):
            cx = sx * (0.032 + 0.05 * np.clip(.98 - p[:, 1], 0, .6))
            cz = 0.142 + 0.02 * np.sin((0.98 - p[:, 1]) * 8)
            d = np.maximum(np.abs(p[:, 0] - cx) - 0.021, np.abs(p[:, 2] - cz) - 0.0045)
            notch = 0.415 + 0.9 * (0.021 - np.abs(p[:, 0] - cx))
            return smax(d, np.maximum(p[:, 1] - 0.985, notch - p[:, 1]), 0.004)
        m.add("trade", ribbon, (sx * .05 - .06, .39, .10), (sx * .05 + .06, 1.0, .19), ["streamer_%s%d" % (s, i) for i in range(3)], voxel=0.0045, line=1.6, soft=0.03)
    # Head: narrow and light, a wind-tangled mop of curls tied back off the face.
    hf = head(jaw=0.90, cheek=1.05, nose=0.95, narrow=0.98)
    m.head(hf, brow=1.0, wide=1.08, lash=1.1)
    rng = np.random.default_rng(5)
    curls = [clip(offset(hf, 0.013), lambda p: 0.165 + 0.35 * np.clip(-p[:, 2] - .05, 0, 1) - p[:, 1] - 1.4 * np.clip(p[:, 2] + 0.02, 0, .1), 0.01)]
    for i in range(46):
        u, v = rng.uniform(0, 2 * np.pi), rng.uniform(0.05, 1.0)
        th = np.arccos(1 - v * 1.05)
        d = V(np.sin(th) * np.sin(u), np.cos(th), np.sin(th) * np.cos(u))
        if d[2] < -0.45 and d[1] < 0.62:
            continue
        c = V(0, 0.172, 0.024) + d * V(0.108, 0.105, 0.122)
        curls.append(ball(c, rng.uniform(0.021, 0.034)))
    for x, y in ((-0.045, 0.206), (-0.012, 0.218), (0.026, 0.210), (0.056, 0.196)):
        curls.append(ball((x, y, -0.088 + abs(x) * .25), 0.023))
    m.add("hair", union(curls, 0.006), (-.18, .02, -.17), (.18, .34, .20), node="head", voxel=0.0048, keep=0.28, line=2.0)
    m.add("trade", clip(offset(hf, 0.021), lambda p: np.abs(p[:, 1] - 0.166 - 0.10 * p[:, 2]) - 0.0105, 0.005), (-.14, .10, -.15), (.14, .21, .16), node="head", voxel=0.0042, line=1.4)
    m.hands(1.06)
    return m


def emberwright():
    b = Body(shoulder=1.06, hip=0.98, limb=1.0, chest=1.02, belly=0.96)
    for s, sx in (("l", -1), ("r", 1)):
        b.add_chain("apron_" + s, "hips", [(sx * 0.090, 0.93, -0.125), (sx * 0.112, 0.72, -0.155), (sx * 0.130, 0.52, -0.165)], 0.012, 0.42)
        b.add_chain("tail_" + s, "neck", [(sx * 0.018, 1.445, 0.092), (sx * 0.055, 1.35, 0.155), (sx * 0.075, 1.23, 0.185), (sx * 0.085, 1.10, 0.190)], 0.01, 0.2)
    m = Fighter("fire", b)
    torso = b.torso()
    m.add("skin", b.neck(), (-.1, 1.34, -.1), (.1, 1.58, .1), ["chest", "neck"], voxel=0.006)
    for s in "lr":
        m.add("skin", b.arm(s), (-.7, .85, -.12) if s == "l" else (.08, .85, -.12), (-.08, 1.48, .12) if s == "l" else (.7, 1.48, .12),
              ["clav_" + s, "arm_" + s, "fore_" + s], keep=0.25)
    # Sleeveless close-fitted work vest, wrapped left over right.
    vest = between(offset(torso, 0.013), 0.965, 1.46)
    vest = cut(vest, lambda p: np.abs(p[:, 0]) * -1 + 0.200 + 0.25 * np.clip(1.36 - p[:, 1], 0, .1), 0.008)
    vest = cut(vest, lambda p: smax(np.hypot(p[:, 0] - .01, p[:, 2] + .075) - 0.062 - 0.2 * np.clip(p[:, 1] - 1.40, 0, 1), 1.375 - p[:, 1], .01), 0.008)
    m.add("cloth_a", vest, (-.26, .87, -.2), (.26, 1.48, .2), CORE, keep=0.22)
    lap = clip(clip(offset(torso, 0.0185), lambda p: np.abs((p - V(0.0, 1.20, 0)) @ V(0.62, 0.785, 0)) - 0.011, 0.004), lambda p: p[:, 2] + 0.02, .004)
    m.add("trade", lap, (-.22, .98, -.2), (.22, 1.42, .02), CORE, voxel=0.005, line=1.3)
    # One long gauntlet, glazed plates over leather, on the leading arm.
    a, e, w = b.j["arm_l"], b.j["fore_l"], b.j["hand_l"]
    d = (w - a) / np.linalg.norm(w - a)
    g = clip(clip(chain([lerp(a, e, .25), e, lerp(e, w, .5), w + d * .02], [0.072, 0.064, 0.074, 0.054], 0.03), plane(lerp(a, e, .42), -d), .008), plane(w + d * .010, d), .008)
    m.add("leather", g, np.minimum(a, w) - .09, np.maximum(a, w) + .09, ["arm_l", "fore_l"], voxel=0.006, keep=0.25)
    plates = []
    for i, u in enumerate((0.10, 0.34, 0.58, 0.82)):
        c = lerp(e, w, u)
        plates.append(clip(clip(offset(g, 0.011), lambda p, c=c: np.abs((p - c) @ d) - 0.027, 0.012), lambda p, c=c: ((p - c) @ V(0.75, 0.62, 0.0)) - 0.020, 0.01))
    m.add("glaze", union(plates), np.minimum(e, w) - .10, np.maximum(e, w) + .10, ["fore_l"], voxel=0.005, line=1.6)
    pauld = clip(ellipsoid(a + V(-.020, .020, 0), (0.094, 0.076, 0.096), euler(0, 0, 28)), plane(a + V(0, .0, 0), (0.45, -0.9, 0)), 0.012)
    m.add("glaze", pauld, a - .14, a + .14, ["clav_l", "arm_l"], voxel=0.006, line=2.0, soft=0.05)
    legs = []
    for s, sx in (("l", -1), ("r", 1)):
        h, k, f = b.j["thigh_" + s], b.j["shin_" + s], b.j["foot_" + s]
        low = lerp(k, f, 0.30)
        g2 = chain([h, lerp(h, k, .5), k, low], [0.102, 0.098, 0.080, 0.060], 0.04)
        legs.append(folds(g2, lerp(h, k, .86), (0.15, 1, 0), 0.0055, 78, 0.10))
        wrap = clip(clip(offset(b.leg(s), 0.010), plane((0, .40, 0), (0, 1, 0)), .005), plane((0, .10, 0), (0, -1, 0)), .005)
        wrap = bumped(wrap, lambda p, s_=sx: 0.0042 * np.abs(np.sin((p[:, 1] + s_ * p[:, 0] * .5 + p[:, 2] * .25) * np.pi / 0.040)))
        m.add("wrap", wrap, f + V(-.10, -.03, -.10), f + V(.10, .34, .12), ["shin_" + s], voxel=0.005, keep=0.3, line=1.8)
        shoe = clip(offset(union([b.foot(s), b.leg(s)], .02), 0.013), lambda p: p[:, 1] - 0.128, 0.008)
        m.add("leather", shoe, f + V(-.12, -.11, -.29), f + V(.12, .08, .11), ["shin_" + s, "foot_" + s, "toe_" + s], voxel=0.006)
    m.add("cloth_b", union([between(offset(torso, 0.013), 0.80, 0.985)] + legs, 0.03), (-.26, .30, -.2), (.26, 1.0, .2), LEGS, keep=0.24)
    # Split leather apron: two tails cut like a kiln mouth.
    zf = ramp(0.50, 0.185, 0.98, 0.142)
    for s, sx in (("l", -1), ("r", 1)):
        bn = ["hips", "apron_%s0" % s, "apron_%s1" % s]
        half = lambda y: 0.092 * np.sqrt(np.clip((y - 0.470) / 0.12, 0.0, 1.0)) + 0.008
        p1 = panel(-1, zf, 1.9, half, 0.485, 0.985, 0.0075, sx * 0.112)
        m.add("apron", p1, (sx * .11 - .13, .46, -.22), (sx * .11 + .13, 1.0, .02), bn, voxel=0.006, keep=0.22, soft=0.05)
        trim = clip(offset(p1, 0.0035), lambda p, q=panel(-1, zf, 1.9, lambda y: half(y) - 0.014, 0.503, 1.2, 0.05, sx * 0.112): -q(p), 0.002)
        m.add("trade", clip(trim, lambda p: p[:, 1] - 0.93), (sx * .11 - .13, .46, -.22), (sx * .11 + .13, .95, .02), bn, voxel=0.0045, keep=0.3, line=1.2, soft=0.05)
    m.add("leather", between(offset(torso, 0.026), 0.950, 1.004, .012), (-.24, .93, -.2), (.24, 1.03, .2), ["hips", "spine"], voxel=0.006, line=1.8)
    m.add("metal", box((0.0, 0.977, -0.150), (0.026, 0.021, 0.010), 0.008), (-.05, .94, -.18), (.05, 1.01, -.12), ["hips"], voxel=0.004, line=1.4)
    # Kerchief with two tails that trail the head.
    ker = union([lambda p: np.hypot(np.hypot(p[:, 0] / 1.12, p[:, 2] - 0.010) - 0.078, (p[:, 1] - 1.448 + 0.22 * np.clip(-p[:, 2], 0, 1)) * 0.75) - 0.023,
                 cone((0, 1.425, -0.085), (0, 1.350, -0.122), 0.030, 0.006), ball((0, 1.448, 0.098), 0.022)], 0.012)
    m.add("trade", ker, (-.14, 1.30, -.17), (.14, 1.52, .15), ["chest", "neck"], voxel=0.0055, line=1.8)
    for s, sx in (("l", -1), ("r", 1)):
        pts = [b.seg["tail_%s0" % s][0], b.seg["tail_%s0" % s][1], b.seg["tail_%s1" % s][1], b.seg["tail_%s2" % s][1]]
        def tail(p, pts=pts, sx=sx):
            c = chain(pts, [0.016, 0.030, 0.034, 0.012], 0.02)(p * V(1, 1, 1))
            path = np.interp(p[:, 1], [q[1] for q in pts[::-1]], [q[2] for q in pts[::-1]])
            return smax(c, np.abs(p[:, 2] - path) - 0.0060, 0.004)
        m.add("trade", tail, (sx * .05 - .08, 1.06, .05), (sx * .05 + .08, 1.48, .23), ["tail_%s%d" % (s, i) for i in range(3)], voxel=0.0045, line=1.6, soft=0.03)
    # Head: sharp brows, short hair blown back by kiln draught, goggles pushed up.
    hf = head(jaw=1.0, cheek=0.92, nose=1.02, narrow=0.99)
    m.head(hf, brow=1.25, wide=1.0, lid=0.05, lash=0.9)
    locks = [clip(offset(hf, 0.010), lambda p: 0.158 + 0.40 * np.clip(-p[:, 2] - .055, 0, 1) - p[:, 1] - 1.1 * np.clip(p[:, 2] + 0.02, 0, .13), 0.008)]
    for i in range(7):
        x = (i - 3) * 0.026
        locks.append(lock((x, 0.212 - abs(x) * .35, -0.070 + abs(x) * .4), (x * 1.15, 0.272 - abs(x) * .45, -0.020), (x * 1.25, 0.268 - abs(x) * .5, 0.075), (x * 1.3, 0.236 - abs(x) * .5 + .012 * (i % 2), 0.160 + .014 * (i % 2)), r=0.031, tip=0.003))
    for i in range(5):
        x = (i - 2) * 0.040
        locks.append(lock((x, 0.170, 0.080 - abs(x) * .3), (x * 1.2, 0.145, 0.122 - abs(x) * .3), (x * 1.3, 0.110 + .014 * (i % 2), 0.160 - abs(x) * .3), r=0.034, tip=0.003))
    for sx in (-1, 1):
        locks.append(lock((sx * 0.082, 0.165, -0.035), (sx * 0.098, 0.150, 0.010), (sx * 0.100, 0.150, 0.075), r=0.021, tip=0.003))
        locks.append(lock((sx * 0.080, 0.150, -0.036), (sx * 0.086, 0.112, -0.030), (sx * 0.083, 0.078, -0.036), r=0.012, tip=0.003))
    m.add("hair", union(locks, 0.006), (-.17, .03, -.14), (.17, .33, .21), node="head", voxel=0.0045, keep=0.3, line=2.0)
    m.add("leather", clip(offset(hf, 0.020), lambda p: np.abs(p[:, 1] - 0.176 - 0.10 * p[:, 2]) - 0.0100, 0.004), (-.14, .13, -.15), (.14, .22, .16), node="head", voxel=0.0042, line=1.4)
    for mat, r0, dz in (("metal", 0.0265, 0.0), ("glass", 0.0195, -0.007)):
        gl = [ellipsoid(V(sx * 0.034, 0.176, -0.104 + dz), (r0, r0, 0.0135), euler(14, -sx * 17, 0)) for sx in (-1, 1)]
        m.add(mat, union(gl), (-.08, .12, -.15), (.08, .22, -.06), node="head", voxel=0.0036, line=1.5 if mat == "metal" else 0.0)
    m.hands(1.10, mats={"l": "leather"})
    return m


TRADES = {"earth": stonewright, "water": tidewright, "air": galewright, "fire": emberwright}


def build(name):
    return TRADES[name]().save()


if __name__ == "__main__":
    names = sys.argv[1:] or list(TRADES)
    with ProcessPoolExecutor(min(len(names), os.cpu_count() or 1)) as pool:
        for line in pool.map(build, names):
            print(line, flush=True)
