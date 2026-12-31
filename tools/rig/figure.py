"""From a generated, rigged model to a fighter the game can draw.

    python3 tools/rig/figure.py <name> <rigged.glb>
    godot --headless --path . -s tools/rig/pack_models.gd -- <name>

What comes in is a photo-like model: a dense mesh with a picture stretched
over it. What goes out is a drawing: flat colours that can each be changed,
borders and creases kept as distances so that the shader can draw them as
lines of any width, calm normals so that a shirt throws one shadow and not
twenty, separate fingers, and limbs that stay round when they fold.

What belongs to one fighter (which colour is which part, what hangs from the
belt) is in figures.py.
"""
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

import figures
from glb import Glb
from skeleton import Skeleton
from surface import *

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "build", "rig")
SIZE = 2048
## Millimetres the distance map reaches from a border.
REACH = 8.0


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
        clock = Clock()
        g = Glb(path)
        at = g.at * [-1, 1, -1]
        self.high, self.high_tri, first, back, whole = weld(at, g.tri)
        corner_uv = g.uv[g.tri][whole]
        n = normals(self.high, self.high_tri)
        clock("read: %d triangles" % len(self.high_tri))
        g.weights = g.weights[first]
        self.bones = Skeleton(g, self.high)
        clock("skeleton: %d bones" % len(self.bones.names))

        # Which part is which, on a mesh fine enough for a narrow hem.
        fine, fine_tri, fine_uv = finer(self.high, self.high_tri, corner_uv)
        fine_n = normals(fine, fine_tri)
        rgb = on_points(look_up(g.pictures["colour"], fine_uv), fine_tri, len(fine))
        regions = self.plan["regions"]
        self.regions = [r["name"] for r in regions]
        label = sort_regions(fine, fine_tri, rgb, fine_n, regions)
        u = soften(label, len(regions), fine_tri, len(fine), 10)
        edge, pair = borders(fine, fine_tri, u)
        clock("regions: " + ", ".join("%s %d" % (r, c) for r, c in zip(self.regions, np.bincount(label, minlength=len(regions)))))

        # Shapes to draw from: calm normals, creases, places light never gets to.
        calm = n.copy()
        m = spread(self.high_tri, len(self.high))
        soft = [calm]
        for k in range(1, 49):
            calm = unit(m @ calm)
            if k in (6, 16, 48):
                soft.append(calm)
        crease = hollow(self.high, self.high_tri, n)
        shut = occlusion(self.high, self.high_tri, n)
        for _ in range(8):
            shut = m @ shut
        clock("creases and hollows")

        # The mesh the game draws.
        head = self.bones.at["head"]
        hands = sum(self.bones.w[b] for b in self.bones.w if b[:-3] in ("thumb", "index", "middle", "ring", "pinky") or b.startswith("hand_") or b[:-2].rstrip("123") in ("thumb", "index", "middle", "ring", "pinky"))
        face = np.clip((self.bones.w["head"] - 0.5) * 2, 0, 1) * np.clip((-n[:, 2] - 0.1) * 3, 0, 1)
        matter = 1.0 + 7.0 * np.clip(hands, 0, 1) + 5.0 * face
        low, low_tri = thin(self.high, self.high_tri, matter, self.plan.get("triangles", 60000))
        t, bary = where_on(self.high, self.high_tri, low)
        clock("thinned to %d triangles" % len(low_tri))

        idx, val, full, lost = self.bones.table()
        full = blend(full, self.high_tri, t, bary)
        order = np.argsort(-full, axis=1)[:, :4]
        weight = np.take_along_axis(full, order, 1)
        weight /= weight.sum(1, keepdims=True)
        hull = normals(low, low_tri)
        calm_low = [unit(blend(s, self.high_tri, t, bary)) for s in soft]
        shut_low = blend(shut[:, None], self.high_tri, t, bary)[:, 0]
        low_u = None

        # Lay it flat.
        chart = xatlas.Atlas()
        chart.add_mesh(low.astype(np.float32), low_tri.astype(np.uint32), hull.astype(np.float32))
        co = xatlas.ChartOptions()
        co.max_iterations = 2
        po = xatlas.PackOptions()
        po.resolution, po.padding, po.bilinear, po.bruteForce = SIZE, 6, True, False
        chart.generate(co, po)
        vmap, uv_tri, uv = chart[0]
        uv_tri = uv_tri.astype(np.int64)
        clock("laid flat: %d charts, %.0f%% of the sheet, %d points" % (chart.chart_count, chart.utilization * 100, len(vmap)))
        self.low = {"v": low[vmap], "n": hull[vmap], "t": uv_tri, "uv": uv, "bi": order[vmap], "bw": weight[vmap],
                    "calm": [c[vmap] for c in calm_low], "shut": shut_low[vmap]}

        # Paint the sheet: which region each texel is in and which one it
        # meets nearest to there, how far away that border is, and how deep a
        # crease it lies in.
        which, inside = lay_flat(uv[uv_tri], SIZE)
        on = which >= 0
        spots = (self.low["v"][uv_tri[which[on]]] * inside[on][..., None]).sum(1)
        ft, fb = where_on(self.high, self.high_tri, spots)
        clock("looked up %d texels" % on.sum())
        # The four small triangles of a big one share its corners.
        fine_u = self._fine_blend(u, ft, fb, fine_tri)
        region = fine_u.argmax(1)
        first_of, second_of = region.copy(), region.copy()
        far = np.full(len(region), REACH / 1000.0)
        if len(edge):
            tree = nearest(edge)
            d, near = tree.query(spots, k=6, distance_upper_bound=REACH / 1000.0, workers=-1)
            pairs = np.concatenate([pair, [[-1, -1]]])[near]
            mine = (pairs == region[:, None, None]).any(2) & np.isfinite(d)
            has = mine.any(1)
            pick = mine.argmax(1)
            r = np.nonzero(has)[0]
            chosen = pairs[r, pick[has]]
            second_of[r] = np.where(chosen[:, 0] == region[r], chosen[:, 1], chosen[:, 0])
            far[r] = d[r, pick[has]]
        clock("borders measured")
        deep = blend(crease[:, None], self.high_tri, ft, fb)[:, 0]
        two = np.zeros((SIZE, SIZE, 2), np.uint8)
        two[on] = np.stack([first_of, second_of], 1)
        field = np.zeros((SIZE, SIZE, 3), np.uint8)
        field[on, 0] = np.clip(np.round(far * 1000.0 / REACH * 255.0), 0, 255)
        field[on, 1] = np.clip(np.round(127.5 + deep * self.plan.get("crease_scale", 1.0)), 0, 255)
        colour = np.zeros((SIZE, SIZE, 3), np.uint8)
        self.two, self.field, colour = bleed([two, field, colour], on, 10)
        self.debug = {"rgb": rgb, "label": label, "fine": fine, "fine_tri": fine_tri}
        clock("painted")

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
        head = {"name": self.name, "chains": [], "bones": [], "parts": [], "regions": self.regions,
                "helpers": s.helpers, "fingers": [], "turns": {k: [round(float(x), 6) for x in v.reshape(-1)] for k, v in s.turn.items()}}
        for f in s.fingers:
            e = dict(f)
            e["curl"], e["fan"] = ([round(float(x), 5) for x in f[k]] for k in ("curl", "fan"))
            head["fingers"].append(e)
        for n, p in zip(s.names, s.parent):
            head["bones"].append({"name": n, "parent": p, "at": [round(float(x), 5) for x in s.at[n]]})
        low = self.low
        c = np.zeros((len(low["v"]), 3))
        c[:, 0] = 1.0
        c[:, 1] = 0.5 - 0.5 * np.clip((low["shut"] - 0.55) * 1.2, 0, 0.6)
        c[:, 2] = 1.0
        head["parts"].append({"mat": "body", "node": "", "group": "", "line": 3.0, "painted": True,
                              "v": put(low["v"], "<f4"), "n": put(low["n"], "<f4"), "t": put(low["t"][:, ::-1], "<i4"),  # Godot's fronts go clockwise
                             
                              "s": put(low["calm"][2], "<f4"), "c": put(c, "<f4"), "uv": put(low["uv"], "<f4"),
                              "bi": put(low["bi"], "<i4"), "bw": put(low["bw"], "<f4")})
        js = json.dumps(head).encode()
        with open(os.path.join(OUT, self.name + ".bin"), "wb") as fh:
            fh.write(struct.pack("<I", len(js)) + js + bytes(blob))
        Image.fromarray(np.dstack([self.two, np.zeros((SIZE, SIZE), np.uint8)])).save(os.path.join(OUT, self.name + "_pairs.png"))
        Image.fromarray(self.field).save(os.path.join(OUT, self.name + "_field.png"))
        return "%s: %d triangles, %d bones" % (self.name, len(low["t"]), len(s.names))


if __name__ == "__main__":
    f = Figure(sys.argv[1], sys.argv[2])
    print(f.save())
