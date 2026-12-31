"""From a generated model to a fighter the game can draw.

    python3 tools/rig/figure.py <name> <model.glb>
    godot --headless --path . -s tools/rig/pack_models.gd -- <name>

What comes in is a photo-like model: a dense mesh with a picture stretched
over it. What goes out is a drawing: flat colours that can each be changed,
borders and creases kept as distances so that the shader can draw them as
lines of any width, calm normals so that a shirt throws one shadow and not
twenty, separate fingers, and limbs that stay round when they fold.

What belongs to one fighter (which colour is which part, what hangs from the
belt) is in figures.py.
"""
import hashlib
import json
import os
import struct
import sys
import time

import igl
import numpy as np
import pymeshlab
import xatlas
from PIL import Image
from scipy.ndimage import gaussian_filter

import face
import figures
import pen
from glb import Glb
from skeleton import Skeleton
from skin import FINGERS, TALL, Body
from surface import *

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "build", "rig")
SIZE = 2048
## Millimetres the distance map reaches from a border.
REACH = 8.0
## Bones a point can follow.
BONES = 8
## How dark a mark in the picture has to be, and how deep a crease, before it
## is drawn as a line.
MARK_FROM = 0.17
CREASE_FROM = 34.0


def kept(what, of, make):
    """What `make` gives, from the disk if it has been made of the same
    things before: arrays, numbers and the bytes of files."""
    h = hashlib.sha1()
    for x in of:
        h.update(np.ascontiguousarray(x).tobytes() if isinstance(x, np.ndarray) else x if isinstance(x, bytes) else repr(x).encode())
    path = os.path.join(OUT, "kept", "%s_%s.npz" % (what, h.hexdigest()[:16]))
    if not os.path.exists(path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        np.savez(path, *make())
    with np.load(path) as f:
        return [f["arr_%d" % i] for i in range(len(f.files))]


class Clock:
    def __init__(self):
        self.t = time.time()

    def __call__(self, what):
        now = time.time()
        print("  %5.1f s  %s" % (now - self.t, what), flush=True)
        self.t = now


def thin(at, tri, matter, faces):
    """Fewer triangles, spent where they matter."""
    ms = pymeshlab.MeshSet(verbose=False)
    ms.add_mesh(pymeshlab.Mesh(vertex_matrix=at, face_matrix=tri, v_scalar_array=matter))
    ms.meshing_decimation_quadric_edge_collapse(targetfacenum=faces, qualitythr=0.5, preserveboundary=True, preservenormal=True,
                                                preservetopology=True, optimalplacement=True, planarquadric=True, planarweight=0.0005,
                                                qualityweight=True, autoclean=True)
    m = ms.current_mesh()
    return m.vertex_matrix().copy(), m.face_matrix().astype(np.int64).copy()


def where_on(at, tri, points):
    """The nearest triangle to each point, and where on it."""
    _, t, c = igl.point_mesh_squared_distance(np.asfortranarray(points), np.asfortranarray(at), np.asfortranarray(tri))
    t = np.asarray(t).reshape(-1).astype(np.int64)
    a, b, d = at[tri[t, 0]], at[tri[t, 1]], at[tri[t, 2]]
    v0, v1, v2 = b - a, d - a, np.asarray(c) - a
    d00, d01, d11 = (v0 * v0).sum(1), (v0 * v1).sum(1), (v1 * v1).sum(1)
    d20, d21 = (v2 * v0).sum(1), (v2 * v1).sum(1)
    den = np.maximum(d00 * d11 - d01 * d01, 1e-20)
    v, w = (d11 * d20 - d01 * d21) / den, (d00 * d21 - d01 * d20) / den
    bary = np.clip(np.stack([1 - v - w, v, w], 1), 0, 1)
    return t, bary / bary.sum(1, keepdims=True)


def blend(values, tri, t, bary):
    v = values[tri[t]]
    return (v * bary.reshape(bary.shape + (1,) * (v.ndim - 2))).sum(1)


def hollow(at, tri, n, rounds=2):
    """How deep each point lies in a crease: 0 on a flat or a ridge."""
    m = spread(tri, len(at), 0.0)
    e = np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]])
    long = np.linalg.norm(at[e[:, 0]] - at[e[:, 1]], axis=1)
    size = np.bincount(e[:, 0], long, len(at)) / np.maximum(np.bincount(e[:, 0], minlength=len(at)), 1)
    bend = ((m @ at - at) * n).sum(1) / np.maximum(size, 1e-5) ** 2
    for _ in range(rounds):
        bend = m @ bend
    return bend


def occlusion(at, tri, n, rays=96, reach=0.35):
    """The share of the sky each point cannot see because of the body."""
    seen = igl.ambient_occlusion(np.asfortranarray(at), np.asfortranarray(tri.astype(np.int32)), np.asfortranarray(at + n * 0.002), np.asfortranarray(n), rays)
    return np.asarray(seen).reshape(-1)


class Figure:
    def __init__(self, name, path):
        self.name, self.plan = name, figures.PLANS[name]
        self.clock = Clock()
        self._read(path)
        self._sort()
        self._study()
        self._thin()
        self._dress()
        self._lay_flat()
        self._paint()
        self.faces, self.face_box = None, []
        if "face" in self.plan:
            plan = self.plan["face"]
            art = [open(plan[k], "rb").read() for k in ("sheet", "render")] + [open(face.__file__, "rb").read()]
            self.faces, box = kept("face", art + [sorted(plan.items())], lambda: face.build(plan))
            self.face_box = [round(float(x), 5) for x in box]
            self.clock("face drawn")

    def _read(self, path):
        g = Glb(path)
        at = g.at * [-1, 1, -1]
        at -= [0, at[:, 1].min(), 0]
        self.high, self.high_tri, _, _, whole = weld(at * self.plan.get("tall", TALL) / at[:, 1].max(), g.tri)
        self.picture, self.corner_uv = g.pictures["colour"], g.uv[g.tri][whole]
        self.n = normals(self.high, self.high_tri)
        self.clock("read: %d triangles" % len(self.high_tri))
        self.bones = Skeleton(Body(self.high, self.high_tri, self.n))
        self.clock("skeleton: %d bones" % len(self.bones.names))

    def _sort(self):
        """Which part is which, on a mesh fine enough for a narrow hem."""
        self.fine, self.fine_tri, fine_uv = finer(self.high, self.high_tri, self.corner_uv)
        fine_n = normals(self.fine, self.fine_tri)
        self.rgb = on_points(look_up(self.picture, fine_uv), self.fine_tri, len(self.fine))
        regions = self.plan["regions"]
        self.regions = [r["name"] for r in regions]
        label = sort_regions(self.fine, self.fine_tri, self.rgb, fine_n, regions)
        self.u = soften(label, [r.get("hold", 1.0) for r in regions], self.fine, fine_n, self.fine_tri)
        self.label = self.u.argmax(1)
        self.edge, self.pair = borders(self.fine, self.fine_tri, self.u)
        self.tone = even_tone(light(self.rgb), self.label, self.fine_tri, 60)
        self.clock("regions: " + ", ".join("%s %d" % (r, c) for r, c in zip(self.regions, np.bincount(self.label, minlength=len(regions)))))

    def spots(self, *names):
        """Every point of the named regions, to measure from."""
        return self.fine[np.isin(self.label, [self.regions.index(n) for n in names])]

    def near(self, name, where):
        """The point of a region nearest to a place."""
        p = self.spots(name)
        return p[np.argmin(((p - where) ** 2).sum(1))].copy()

    def limbs(self, *starts):
        """How much every point belongs to the bones whose names start so."""
        return sum(self.bones.w[b] for b in self.bones.w if b.startswith(starts))

    def _study(self):
        """Shapes to draw from: calm normals, creases, places light never
        gets to."""
        calm = self.n.copy()
        m = spread(self.high_tri, len(self.high))
        self.soft = []
        for k in range(1, 49):
            calm = unit(m @ calm)
            if k in (6, 16, 48):
                self.soft.append(calm)
        # A face is shaded like the simple shape it is, or the nose and the
        # sockets break its shadow up.
        on = np.clip((self.bones.w["head"] - 0.5) * 4, 0, 1) * np.clip((self.bones.at["head"][2] - self.high[:, 2]) / 0.03, 0, 1)
        head = self.high[self.bones.w["head"] > 0.9]
        mid, half = (head.max(0) + head.min(0)) / 2, (head.max(0) - head.min(0)) / 2
        ball = unit((self.high - mid) / half ** 2)
        self.soft = [unit(s + (ball - s) * 0.62 * on[:, None]) for s in self.soft]
        # And it is what one looks at: it turns to the light sooner.
        self.fair = on * self.plan.get("fair", 0.16)
        self.crease = hollow(self.high, self.high_tri, self.n)
        shut = kept("shut", [self.high, self.high_tri], lambda: [occlusion(self.high, self.high_tri, self.n)])[0]
        for _ in range(8):
            shut = m @ shut
        self.shut = shut
        self.clock("creases and hollows")

    def _thin(self):
        """The mesh the game draws."""
        hands = self.limbs("hand_", *FINGERS)
        face = np.clip((self.bones.w["head"] - 0.5) * 2, 0, 1) * np.clip((-self.n[:, 2] - 0.1) * 3, 0, 1)
        matter = 1.0 + 7.0 * np.clip(hands, 0, 1) + 5.0 * face
        self.low, self.low_tri = thin(self.high, self.high_tri, matter, self.plan.get("triangles", 60000))
        if "cut" in self.plan:
            # What a piece of our own takes the place of.
            gone = self.plan["cut"](self, self.low)
            self.low_tri = no_crumbs(self.low_tri[~gone[self.low_tri].all(1)], len(self.low))
        self.on = where_on(self.high, self.high_tri, self.low)
        self.clock("thinned to %d triangles" % len(self.low_tri))

    def _dress(self):
        """Add what hangs on the body, and give every point its bones."""
        self.pieces = self.plan["drape"](self) if "drape" in self.plan else []
        t, bary = self.on
        full = [blend(self.bones.table(), self.high_tri, t, bary)]
        v, tri = [self.low], [self.low_tri]
        hull = [normals(self.low, self.low_tri)]
        calm = [unit(blend(self.soft[self.plan.get("calm", 2)], self.high_tri, t, bary))]
        # What light seldom gets to is dark sooner, a face later.
        bias = [blend((self.fair - np.clip((self.shut - 0.55) * 1.2, 0, 0.6))[:, None], self.high_tri, t, bary)[:, 0]]
        lift = [np.zeros(len(self.low))]
        owner = [np.full(len(self.low_tri), -1)]
        self.starts = []
        count = len(self.low)
        for k, piece in enumerate(self.pieces):
            self.starts.append(count)
            v.append(piece.v)
            tri.append(piece.t + count)
            hull.append(piece.hull)
            calm.append(piece.calm)
            bias.append(-piece.dark)
            lift.append(piece.lift)
            owner.append(np.full(len(piece.t), k))
            w = np.zeros((len(piece.v), len(self.bones.names)))
            for c, b in enumerate(piece.bones):
                w[:, self.bones.names.index(b)] += piece.w[:, c]
            # Where it is sewn on it moves with what it is sewn to.
            t, bary = where_on(self.high, self.high_tri, piece.v)
            skin = blend(self.bones.table(), self.high_tri, t, bary)
            full.append(w + (skin - w) * piece.sewn[:, None])
            count += len(piece.v)
        self.v, self.tri, self.owner = np.concatenate(v), np.concatenate(tri), np.concatenate(owner)
        self.hull, self.calm, self.bias, self.lift = (np.concatenate(x) for x in (hull, calm, bias, lift))
        full = np.concatenate(full)
        order = np.argsort(-full, axis=1)[:, :BONES + 1]
        weight = np.take_along_axis(full, order, 1)
        # Between the legs a point follows more bones than there is room for.
        # Less the first one left out, the weights fade to nothing as they
        # leave the list, and neighbours with different lists do not part.
        weight = weight[:, :BONES] - weight[:, BONES:]
        self.bone_of = order[:, :BONES]
        self.weight = weight / weight.sum(1, keepdims=True)
        self.clock("dressed: %d pieces, %d more triangles, %d bones" % (len(self.pieces), len(self.tri) - len(self.low_tri), len(self.bones.names)))

    def _lay_flat(self):
        def cut():
            chart = xatlas.Atlas()
            chart.add_mesh(self.v.astype(np.float32), self.tri.astype(np.uint32), self.hull.astype(np.float32))
            co = xatlas.ChartOptions()
            co.max_iterations = 2
            po = xatlas.PackOptions()
            po.resolution, po.padding, po.bilinear, po.bruteForce = SIZE, 6, True, False
            chart.generate(co, po)
            print("         %d charts, %.0f%% of the sheet" % (chart.chart_count, chart.utilization * 100))
            return chart[0]
        self.vmap, uv_tri, self.uv = kept("flat", [self.v.astype(np.float32), self.tri, self.hull.astype(np.float32), SIZE], cut)
        self.uv_tri = uv_tri.astype(np.int64)
        self.clock("laid flat: %d points" % len(self.vmap))

    def _paint(self):
        """The sheet: which region each texel is in and which one it meets
        nearest to there, how far away that border is, and how far the
        nearest drawn line."""
        which, inside = lay_flat(self.uv[self.uv_tri], SIZE)
        on = which >= 0
        t, bary = which[on], inside[on]
        corner = self.vmap[self.uv_tri[t]]
        owner = self.owner[t]
        mine, other = np.zeros(len(t), int), np.zeros(len(t), int)
        far, deep, mark = np.full(len(t), REACH / 1000.0), np.zeros(len(t)), np.zeros(len(t))
        body = owner < 0
        skin = on.copy()
        skin[on] = body
        flat = self.uv[self.uv_tri[self.owner < 0]] * SIZE
        a, b = flat[:, 1] - flat[:, 0], flat[:, 2] - flat[:, 0]
        mm = 1000.0 * np.sqrt(np.linalg.norm(face_normals(self.v, self.tri[self.owner < 0]), axis=1).sum() / np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]).sum())
        mine[body], other[body], far[body], mark[body] = self._paint_body((self.v[corner[body]] * bary[body][..., None]).sum(1), skin, mm)
        for k, piece in enumerate(self.pieces):
            here = owner == k
            c = corner[here] - self.starts[k]
            mine[here], other[here], far[here] = piece.paint((piece.edge[c] * bary[here][..., None]).sum(1), self.regions)
            deep[here] = (piece.fold[c] * bary[here]).sum(1) * 127.5
        two = np.zeros((SIZE, SIZE, 2), np.uint8)
        two[on] = np.stack([mine, other], 1)
        field = np.zeros((SIZE, SIZE, 3), np.uint8)
        field[on, 0] = np.clip(np.round(far * 1000.0 / REACH * 255.0), 0, 255)
        field[on, 1] = np.clip(np.round(127.5 + deep), 0, 255)
        field[on, 2] = np.clip(np.round(127.5 + mark * 127.5), 0, 255)
        self.two, self.field = bleed([two, field], on, 10)
        self.clock("painted %d texels of %.2f mm" % (on.sum(), mm))

    def _paint_body(self, spots, sheet, mm):
        ft, fb = where_on(self.high, self.high_tri, spots)
        mine = self._fine_blend(self.u, ft, fb, self.fine_tri).argmax(1)
        other = mine.copy()
        far = np.full(len(mine), REACH / 1000.0)
        d, near = nearest(self.edge).query(spots, k=6, distance_upper_bound=REACH / 1000.0, workers=-1)
        pairs = np.concatenate([self.pair, [[-1, -1]]])[near]
        fits = (pairs == mine[:, None, None]).any(2) & np.isfinite(d)
        r = np.nonzero(fits.any(1))[0]
        pick = fits.argmax(1)[r]
        chosen = pairs[r, pick]
        other[r] = np.where(chosen[:, 0] == mine[r], chosen[:, 1], chosen[:, 0])
        far[r] = d[r, pick]
        # What the picture has drawn on a part: folds, seams, strands. Dark
        # marks count down from 0 and light ones up.
        here = light(look_up(self.picture, (self.corner_uv[ft] * fb[..., None]).sum(1)))
        even = self._fine_blend(self.tone[:, None], ft, fb, self.fine_tri)[:, 0]
        strong = np.array([r.get("marks", 1.0) for r in self.plan["regions"]])[mine]
        # A border is blurred in the picture. That is not a mark.
        clear = smooth_step((far * 1000.0 - 4.5) / 3.0)
        mark = np.log((here + 6.0) / (even + 6.0)) * strong * clear
        folds = np.array([r.get("creases", 0.60 if r["name"] == "skin" else 1.0) for r in self.plan["regions"]])[mine]
        deep = blend(self.crease[:, None], self.high_tri, ft, fb)[:, 0] * folds * clear
        if "face" in self.plan:
            # The features are drawn by the face, in whatever mood it is.
            head = self.bones.at["head"]
            drawn = ((spots[:, 2] < head[2] - 0.02) & (spots[:, 1] > head[1] - 0.045) & (np.abs(spots[:, 0]) < 0.075) & (mine == self.regions.index("skin"))).astype(float)
            mark, deep = mark * (1 - drawn), deep * (1 - drawn)
        # Hollows the picture has filled with black, on both sides of the body.
        for x, y, z, r in self.plan.get("quiet", []):
            off = np.linalg.norm(np.stack([np.abs(spots[:, 0]) - x, spots[:, 1] - y, spots[:, 2] - z], 1), axis=1)
            keep = smooth_step((off / r - 0.75) * 4)
            mark, deep = mark * keep, deep * keep

        def even_out(values):
            m = np.zeros(sheet.shape)
            m[sheet] = values
            return gaussian_filter(m, 1.1) / np.maximum(gaussian_filter(sheet.astype(float), 1.1), 0.2)
        # Whatever is dark enough or deep enough is drawn, all with one pen.
        n = unit(blend(self.n, self.high_tri, ft, fb))
        lines = pen.Lines(np.maximum(even_out(-mark) / MARK_FROM, even_out(deep) / CREASE_FROM), sheet, spots, n, mm)
        light_up = np.maximum(even_out(mark)[sheet], 0)
        if "piping" in self.plan:
            lines = self._pipe(self.plan["piping"], lines, spots, n, mine, other, far)
        d = lines.far(spots, n)
        return mine, other, far, np.where(d < pen.REACH, d / pen.REACH - 1.0, light_up)

    def _pipe(self, plan, lines, spots, n, mine, other, far):
        """A narrow band along the seams of a part and along its edge next to
        another one: {on, by, with, half: metres, where: f(places)}. A seam is
        long and runs up the body, unlike a fold. Gives the lines that are
        left."""
        on, by, trim = (self.regions.index(plan[k]) for k in ("on", "by", "with"))
        half = plan["half"]
        here = (mine == on) & plan["where"](spots)
        hem = here & (other == by)
        inner, outer = hem & (far < 2 * half), hem & (far >= 2 * half) & (far < REACH / 1000.0)
        mine[inner], other[inner] = trim, np.where(far[inner] < half, by, on)
        far[inner] = np.minimum(far[inner], 2 * half - far[inner])
        other[outer], far[outer] = trim, far[outer] - 2 * half
        seam = plan["where"](lines.p / 1000.0) & (lines.long > 60.0) & (np.abs(lines.way[:, 1]) > 0.5)
        seam &= (np.bincount(lines.piece[seam], minlength=lines.piece.max() + 1) > 60)[lines.piece]
        off = lines.only(seam).far(spots[here], n[here], half * 1000.0 + REACH, True) / 1000.0 - half
        at = np.nonzero(here)[0]
        band = off < 0
        mine[at[band]], other[at[band]], far[at[band]] = trim, on, -off[band]
        beside = ~band & (off < far[at]) & (mine[at] == on)
        other[at[beside]], far[at[beside]] = trim, off[beside]
        return lines.only(~seam)

    def sizes(self):
        """How thick the body is where cloth and hair lie on it: metres at
        both ends of a limb, and the ball the skull fits in."""
        out = {}
        for limb, a, b, bones in (("thigh", "thigh_l", "shin_l", ("ham_l", "thigh_l", "knee_l", "groin_l")), ("shin", "shin_l", "foot_l", ("shin_l", "knee_l")),
                                  ("upper_arm", "arm_l", "fore_l", ("upper_l", "arm_l", "shoulder_l")), ("trunk", "spine", "neck", ("spine", "chest"))):
            p0, p1 = self.bones.at[a], self.bones.at[b]
            along = p1 - p0
            own = self.high[self.limbs(*bones) > 0.5]
            t = (own - p0) @ along / (along @ along)
            off = np.linalg.norm(own - p0 - t[:, None] * along, axis=1)
            out[limb] = [round(float(np.percentile(off[(t > t0) & (t < t0 + 0.3)], 75)), 4) for t0 in (0.12, 0.62)]
        # A pelvis is wider than it is deep. Cloth hangs in front of it and behind.
        hip = self.bones.at["thigh_l"]
        own = self.high[(np.abs(self.high[:, 0]) < 0.08) & (np.abs(self.high[:, 1] - hip[1]) < 0.05)]
        out["pelvis"] = [round(float(np.percentile(np.abs(own[:, 2] - hip[2]), 80)), 4)] * 2
        head = self.high[(self.bones.w["head"] > 0.9) & (self.high[:, 1] > self.bones.at["head"][1] + 0.07) & (self.high[:, 1] < self.bones.at["head"][1] + 0.19)]
        mid = (head.min(0) + head.max(0)) / 2
        out["skull"] = [round(float(np.percentile(np.linalg.norm(head - mid, axis=1), 80)), 4)] + [round(float(x), 4) for x in mid - self.bones.at["head"]]
        return out

    def _fine_blend(self, u, ft, fb, fine_tri):
        """Values kept on the finer mesh, read at places given on the coarse
        one: `finer` puts the four pieces of triangle t at t, n+t, 2n+t, 3n+t."""
        n = len(self.high_tri)
        out = np.zeros((len(ft), u.shape[1]), np.float32)
        a, b, c = fb[:, 0], fb[:, 1], fb[:, 2]
        for k, (hit, bary) in enumerate((
                (a >= 0.5, (2 * a - 1, 2 * b, 2 * c)),
                (b >= 0.5, (2 * a, 2 * b - 1, 2 * c)),
                (c >= 0.5, (2 * a, 2 * b, 2 * c - 1)),
                ((a < 0.5) & (b < 0.5) & (c < 0.5), None))):
            if bary is None:
                # Middle piece: corners are the middles of ab, bc, ca.
                bary = (1 - 2 * c, 1 - 2 * a, 1 - 2 * b)
            t = fine_tri[ft[hit] + k * n]
            w = np.clip(np.stack([x[hit] for x in bary], 1), 0, 1)
            w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
            out[hit] = (u[t] * w[..., None]).sum(1)
        return out

    def save(self):
        os.makedirs(OUT, exist_ok=True)
        blob = bytearray()

        def put(a, kind):
            a = np.ascontiguousarray(a, dtype=kind)
            at = len(blob)
            blob.extend(a.tobytes())
            return [at, int(a.size)]
        s = self.bones
        head = {"name": self.name, "chains": s.chains, "bones": [], "parts": [], "regions": self.regions, "sizes": self.sizes(), "face": self.face_box,
                "shines": [r.get("shines", 9.0) for r in self.plan["regions"]], "helpers": s.helpers, "fingers": [], "turns": {k: [round(float(x), 6) for x in v.reshape(-1)] for k, v in s.turn.items()}}
        for f in s.fingers:
            e = dict(f)
            e.update({k: [round(float(x), 5) for x in f[k]] for k in ("curl", "fan", "along")})
            head["fingers"].append(e)
        for n, p in zip(s.names, s.parent):
            head["bones"].append({"name": n, "parent": p, "at": [round(float(x), 5) for x in s.at[n]]})
        m = self.vmap
        c = np.ones((len(m), 3))
        c[:, 1] = np.clip(0.5 + 0.5 * self.bias[m], 0, 1)
        head["parts"].append({"mat": "body", "node": "", "group": "", "line": 3.0, "painted": True,
                              "v": put(self.v[m], "<f4"), "n": put(self.hull[m], "<f4"), "s": put(self.calm[m], "<f4"), "c": put(c, "<f4"), "up": put(self.lift[m], "<f4"),
                              "uv": put(self.uv, "<f4"), "bi": put(self.bone_of[m], "<i4"), "bw": put(self.weight[m], "<f4"),
                              # Godot's fronts go clockwise.
                              "t": put(self.uv_tri[:, ::-1], "<i4")})
        js = json.dumps(head).encode()
        with open(os.path.join(OUT, self.name + ".bin"), "wb") as fh:
            fh.write(struct.pack("<I", len(js)) + js + bytes(blob))
        Image.fromarray(np.dstack([self.two, np.zeros((SIZE, SIZE), np.uint8)])).save(os.path.join(OUT, self.name + "_pairs.png"))
        Image.fromarray(self.field).save(os.path.join(OUT, self.name + "_field.png"))
        if self.faces is not None:
            Image.fromarray(self.faces, "RGBA").save(os.path.join(OUT, self.name + "_faces.png"))
        return "%s: %d triangles, %d bones" % (self.name, len(self.tri), len(s.names))


if __name__ == "__main__":
    f = Figure(sys.argv[1], sys.argv[2])
    print(f.save())
