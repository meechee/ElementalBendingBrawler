"""Collects a fighter's parts, and the garment shapes the trades share."""
import json
import os
import struct

import hands as hand_shapes
from body import *
from ink import *

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "build", "rig")
CORE = ["hips", "spine", "chest", "clav_l", "clav_r"]
CORE_ARMS = CORE + ["arm_l", "arm_r"]
LEGS = ["hips", "thigh_l", "shin_l", "thigh_r", "shin_r"]


class Fighter:
    def __init__(self, name, body):
        self.name, self.b, self.parts = name, body, []

    def add(self, mat, f, lo, hi, bones=None, node=None, group="", voxel=0.007, keep=0.3, line=3.0, soft=0.022,
            shade=None, calm=0.020, weight=1.0, dark=0.0):
        """Mesh a solid and add it. `shade` is a simpler solid to take the
        drawing normals from (its own shape if left out) and `calm` the size
        in metres of the bumps they leave out. `weight` (line) and `dark`
        (0 none, 1 always in shadow, negative always lit) are numbers or
        functions of the points."""
        v, n, t = mesh(f, lo, hi, voxel, keep)
        self.raw(mat, v, n, t, bones, node, group, line, soft, drawing_normals(shade or f, v, n, calm), weight, dark)

    def raw(self, mat, v, n, t, bones=None, node=None, group="", line=0.0, soft=0.022, s=None, weight=1.0, dark=0.0, rim=1.0):
        p = {"mat": mat, "node": node or "", "group": group, "line": line, "v": v, "n": n, "t": t, "s": n if s is None else s}
        c = np.zeros((len(v), 3))
        c[:, 0] = weight(v) if callable(weight) else weight
        c[:, 1] = np.clip(0.5 - 0.5 * (dark(v) if callable(dark) else dark), 0, 1)
        c[:, 2] = rim
        p["c"] = c
        if bones:
            idx, w = self.b.weights(v, bones, soft)
            p["bones"], p["bi"], p["bw"] = bones, idx, w
        self.parts.append(p)

    def draw(self, marks, bones=None, node=None, group="", soft=0.022):
        """Add drawn marks, [(material, v, n, t), ...] from ink.py. Give the
        bones and softness of the part they are drawn on, or they slide."""
        for mat, v, n, t in marks:
            self.raw(mat, v, n, t, bones, node, group, 0.0, soft)

    def head(self, f, **face):
        v, n, t = mesh(f, (-0.13, -0.04, -0.15), (0.13, 0.27, 0.14), 0.0045, 0.35)
        self.raw("skin", v, n, t, node="head", line=2.4, s=egg_normals(v, n))
        for expr, parts in faces(f, **face).items():
            for mat, v, n, t in parts:
                self.raw(mat, v, n, t, node="head", group="face_" + expr)

    def hands(self, size=1.1, mat="skin", mats=None):
        for shape in hand_shapes.SHAPES:
            f, marks = hand_shapes.build(shape, size)
            v, n, t = mesh(f, V(-0.125, -0.205, -0.105) * size, V(0.085, 0.045, 0.045) * size, 0.0036 * size, 0.40, 0.002)
            s_n = drawing_normals(f, v, n, 0.009 * size)
            # The modelled hand is a left hand; the right is its mirror.
            for s, sx in (("l", 1.0), ("r", -1.0)):
                m = V(sx, 1, 1)
                group = "hand_%s_%s" % (s, shape)
                self.raw((mats or {}).get(s, mat), v * m, n * m, t if sx > 0 else t[:, ::-1], node="hand_" + s, group=group, line=2.4, s=s_n * m)
                for mat_, mv, mn, mt in marks:
                    self.raw(mat_, mv * m, mn * m, mt if sx > 0 else mt[:, ::-1], node="hand_" + s, group=group)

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
            e["s"], e["c"] = put(p["s"], "<f4"), put(p["c"], "<f4")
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
