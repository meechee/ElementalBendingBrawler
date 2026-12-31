"""Finds a person's joints inside a generated body and works out how much
every point of it follows each bone.

The body stands with its arms 45 degrees out, its legs apart and its fingers
spread, so everything can be measured: a wrist and an elbow are where an arm
is thinnest, a finger is a part of the hand that only its own root joins to
the rest, and what clothes hide (hips, knees) comes from a person's
proportions, along the line of the limb.

Weights are heat: every bone warms the skin it lies under, and the warmth
spreads over the surface (Baran and Popovic, "Automatic Rigging and
Animation of 3D Characters", 2007).
"""
import numpy as np
import scipy.sparse as sp
from scipy.sparse.csgraph import dijkstra
from scipy.sparse.linalg import splu
from scipy.spatial import ConvexHull

from surface import face_normals, spread, unit

TALL = 1.75
FINGERS = ["thumb", "index", "middle", "ring", "pinky"]


class Body:
    """`at` maps every joint to its place, `w` every bone to one weight a
    point. Our space: forward is -z, the left is -x, the floor is 0."""

    def __init__(self, p, tri, n):
        self.p, self.tri = p, tri
        a = np.linalg.norm(face_normals(p, tri), axis=1) / 6
        self.share = sum(np.bincount(tri[:, k], a, len(p)) for k in range(3))
        self.n = n.copy()
        m = spread(tri, len(p))
        for _ in range(10):
            self.n = unit(m @ self.n)
        self.at, self.bones, self.tips = {}, {}, {}
        self._trunk()
        sides = [self._side(s, x) for s, x in (("l", -1.0), ("r", 1.0))]
        # Both halves of a person are the same length.
        for name in sides[0]:
            mean = (sides[0][name] + sides[1][name] * [-1, 1, 1]) / 2
            self.at[name + "_l"], self.at[name + "_r"] = mean, mean * [-1, 1, 1]
        self.fingers = {s: self._fingers(s, x) for s, x in (("l", -1.0), ("r", 1.0))}
        self._segments()
        self.w = self._heat()

    # ---- measuring ---------------------------------------------------------
    def _middle(self, on):
        return (self.p[on] * self.share[on][:, None]).sum(0) / self.share[on].sum()

    def _slab(self, y, half=0.008, x=None):
        on = np.abs(self.p[:, 1] - y) < half
        return on if x is None else on & (np.abs(self.p[:, 0]) < x)

    def _trunk(self):
        z = lambda y: self._middle(self._slab(y, 0.02, 0.14))[2]
        self.at.update({
            "hips": np.array([0, 0.955, z(0.95) * 0.5]), "spine": np.array([0, 1.045, z(1.04) + 0.008]), "chest": np.array([0, 1.190, z(1.20) + 0.004]),
            "neck": np.array([0, 1.432, z(1.44)]), "head": np.array([0, 1.522, z(1.44) - 0.016])})

    def _side(self, s, x):
        p = self.p
        out = {}
        # The leg: one line through the middles of its slices.
        rows = np.array([self._middle(self._slab(y) & (p[:, 0] * x > 0) & (np.abs(p[:, 0]) < 0.34)) for y in np.arange(0.12, 0.62, 0.02)])
        fx, fz = np.polyfit(rows[:, 1], rows[:, 0], 1), np.polyfit(rows[:, 1], rows[:, 2], 1)
        low = np.polyfit(rows[:6, 1], rows[:6, 0], 1)
        ankle = np.array([np.polyval(low, 0.088), 0.088, rows[0, 2] - 0.004])
        hip = np.array([x * np.clip(abs(np.polyval(fx, 0.905)), 0.088, 0.102), 0.905, self.at["hips"][2] + 0.004])
        t = (hip[1] - 0.488) / (hip[1] - ankle[1])
        knee = hip + (ankle - hip) * t
        knee[2] = min(knee[2], np.polyval(fz, 0.488)) - 0.010
        out["thigh"], out["shin"], out["foot"] = hip, knee, ankle
        # The foot: from the heel to the toes.
        sole = p[(p[:, 1] < 0.05) & (p[:, 0] * x > 0)]
        mid = sole.mean(0)
        way = np.linalg.svd((sole - mid)[:, [0, 2]], full_matrices=False)[2][0]
        way = np.array([way[0], 0, way[1]]) * (-1 if way[1] > 0 else 1)
        far = (sole - mid) @ way
        heel, toes = np.percentile(far, 0.5), np.percentile(far, 99.5)
        ball = mid + way * (heel + (toes - heel) * 0.71)
        out["toe"] = np.array([ball[0], 0.022, ball[2]])
        self.tips["toe_" + s] = np.array([*(mid + way * (toes - 0.02))]) * [1, 0, 1] + [0, 0.022, 0]
        self.tips["heel_" + s] = np.array([*(mid + way * (heel + 0.025))]) * [1, 0, 1] + [0, 0.030, 0]
        # The arm: walk down its middle and measure how thick it is.
        d, start = unit(np.array([x * 0.24, -0.38, -0.04])), np.array([x * 0.20, 1.33, 0.03])
        t = (p - start) @ d
        arm = (p[:, 0] * x > 0.2) & (p[:, 1] > 0.7) & (np.linalg.norm(p - start - t[:, None] * d, axis=1) < 0.13)
        u = unit(np.cross(d, [0, 0, 1.0]))
        v = np.cross(d, u)
        steps = np.arange(0.10, 0.52, 0.008)
        thick, line = [], []
        for q in steps:
            on = arm & (np.abs(t - q) < 0.007)
            line.append(self._middle(on))
            thick.append(ConvexHull(np.stack([p[on] @ u, p[on] @ v], 1)).volume)
        thick = np.convolve(np.pad(thick, 2, mode="edge"), np.ones(5) / 5, "valid")
        line = np.array(line)
        k = lambda lo, hi: np.nonzero((steps > lo) & (steps < hi))[0][np.argmin(thick[(steps > lo) & (steps < hi)])]
        elbow, wrist = line[k(0.16, 0.27)], line[k(0.36, 0.48)]
        wide = np.abs(p[self._slab(1.36, 0.01)][:, 0]).max()
        top = p[(np.abs(p[:, 0] - x * (wide - 0.052)) < 0.012) & (p[:, 1] > 1.25)][:, 1].max()
        shoulder = np.array([x * (wide - 0.052), top - 0.050, self._middle(self._slab(1.37) & (p[:, 0] * x > 0.15))[2]])
        out["arm"], out["fore"], out["hand"] = shoulder, elbow - d * 0.004, wrist + d * 0.008
        out["clav"] = np.array([x * 0.035, top - 0.030, self.at["neck"][2] - 0.010])
        return out

    def _fingers(self, s, x):
        """Three joints and the tip of each finger. A finger is what only
        joins the others at its root, so let the hand grow back from its tips
        and watch the parts meet."""
        p, hand, fore = self.p, self.at["hand_" + s], self.at["fore_" + s]
        d = unit(hand - fore)
        own = np.nonzero(((p - hand) @ d > -0.004) & (np.linalg.norm(p - hand, axis=1) < 0.26) & (p[:, 0] * x > 0.33))[0]
        new = np.full(len(p), -1)
        new[own] = np.arange(len(own))
        t = new[self.tri]
        t = t[(t >= 0).all(1)]
        q = p[own]
        e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
        g = sp.coo_matrix((np.linalg.norm(q[e[:, 0]] - q[e[:, 1]], axis=1), (e[:, 0], e[:, 1])), shape=(len(q),) * 2).tocsr()
        ring = np.nonzero((q - hand) @ d < 0.008)[0]
        far = dijkstra(g, directed=False, indices=ring, min_only=True)
        far[~np.isfinite(far)] = 0
        near = g + g.T
        root = np.full(len(q), -1)
        top, meets = {}, {}

        def find(i):
            while root[i] != i:
                root[i] = root[root[i]]
                i = root[i]
            return i
        for i in np.argsort(-far):
            root[i] = i
            top[i] = i
            for j in near.indices[near.indptr[i]:near.indptr[i + 1]]:
                if root[j] < 0:
                    continue
                a, b = find(i), find(j)
                if a == b:
                    continue
                if far[top[a]] < far[top[b]]:
                    a, b = b, a
                meets[top[b]] = far[i]
                root[b] = a
        best = sorted(meets, key=lambda i: far[i] - meets[i], reverse=True)[:4]
        first = int(np.argmax(far))
        ends = {i: meets[i] for i in best}
        ends[first] = max(ends.values())
        parts = {}
        for i, level in ends.items():
            # Everything this end reaches without going below where it joins.
            keep = far > level + 0.002
            sub = np.nonzero(keep)[0]
            small = near[sub][:, sub]
            reach = dijkstra(small, directed=False, indices=[int(np.nonzero(sub == i)[0][0])], min_only=True)
            parts[i] = (sub[np.isfinite(reach)], far[i] - level)
        # The thumb leaves the hand first; the others follow in a row.
        roots = {i: q[k[far[k] < far[k].min() + 0.008]].mean(0) for i, (k, _) in parts.items()}
        thumb = min(roots, key=lambda i: (roots[i] - hand) @ d)
        order = [thumb] + sorted((i for i in roots if i != thumb), key=lambda i: np.linalg.norm(roots[i] - roots[thumb]))
        out = {}
        for f, i in zip(FINGERS, order):
            k, long = parts[i]
            c = q[k]
            mid = c.mean(0)
            axis = np.linalg.svd(c - mid, full_matrices=False)[2][0]
            axis = axis if axis @ (q[i] - mid) > 0 else -axis
            along = (c - mid) @ axis
            end = np.percentile(along, 99.5)

            def centre(h):
                ring = c[np.abs(along - max(h, along.min() + 0.005)) < 0.006]
                off = ring.mean(0) - mid
                off = off - axis * (off @ axis)
                return mid + axis * h + off
            tip = mid + axis * (end - 0.006)
            if f == "thumb":
                knuckle, last = centre(end - long * 1.02), centre(end - long * 0.50)
                lean = unit(knuckle - hand - d * ((knuckle - hand) @ d))
                heel = hand + d * 0.018 + lean * 0.014
                out[f] = [knuckle + unit(heel - knuckle) * min(0.046, np.linalg.norm(heel - knuckle)), knuckle, last, tip]
            else:
                whole = long * 1.36
                out[f] = [centre(end - whole * a) for a in (1.0, 0.54, 0.26)] + [tip]
        return out

    # ---- weights -----------------------------------------------------------
    def _segments(self):
        """Every bone as the lines it warms the skin from."""
        a, b = self.at, self.bones
        line = lambda *points: list(zip(points, points[1:]))
        point = lambda x, y, z: np.array([x, y, z], float)
        up = lambda n, dy: a[n] + [0, dy, 0]
        h, s, c = a["hips"], a["spine"], a["chest"]
        b["hips"] = line(point(-0.065, 0.93, h[2]), point(0.065, 0.93, h[2])) + line(point(0, 0.99, h[2]), point(0, 0.87, h[2])) \
            + [(point(x * 0.075, 0.955, h[2] + 0.045), point(x * 0.075, 0.875, h[2] + 0.045)) for x in (-1, 1)]
        b["spine"] = line(point(0, 1.055, s[2]), point(0, 1.165, c[2])) + line(point(-0.07, 1.08, s[2]), point(0.07, 1.08, s[2]))
        b["chest"] = line(c + [0, 0.02, 0], a["neck"] - [0, 0.03, 0]) + [(point(x * 0.095, 1.20, c[2]), point(x * 0.105, 1.345, c[2])) for x in (-1, 1)]
        b["neck"] = line(up("neck", 0.005), up("head", -0.012))
        top = self.p[:, 1].max()
        b["head"] = line(up("head", 0.02), point(0, top - 0.10, 0.0)) + line(point(0, a["head"][1] - 0.025, -0.075), point(0, 1.60, -0.05)) \
            + line(point(-0.045, 1.60, 0.0), point(0.045, 1.60, 0.0))
        for side in "lr":
            n = lambda name: a["%s_%s" % (name, side)]
            b["clav_" + side] = line(n("clav") + (n("arm") - n("clav")) * 0.35, n("clav") + (n("arm") - n("clav")) * 0.80)
            b["arm_" + side] = line(n("arm") + (n("fore") - n("arm")) * 0.10, n("fore"))
            b["fore_" + side] = line(n("fore"), n("hand"))
            b["thigh_" + side] = line(n("thigh") + (n("shin") - n("thigh")) * 0.12, n("shin"))
            b["shin_" + side] = line(n("shin"), n("foot") + [0, 0.02, 0])
            b["foot_" + side] = line(n("foot") - [0, 0.01, 0], n("toe") + [0, 0.012, 0]) + line(n("foot") - [0, 0.01, 0], self.tips["heel_" + side])
            b["toe_" + side] = line(n("toe") + (self.tips["toe_" + side] - n("toe")) * 0.12, self.tips["toe_" + side])
            spots = self.fingers[side]
            b["hand_" + side] = [(n("hand"), spots[f][0]) for f in FINGERS[1:]]
            for f in FINGERS:
                for k in range(3):
                    b["%s%d_%s" % (f, k + 1, side)] = [(spots[f][k], spots[f][k + 1])]

    def _heat(self):
        p, n, count = self.p, self.n, len(self.p)
        names = list(self.bones)
        best = np.full((count, len(names)), 1e3)
        for i, name in enumerate(names):
            for a, b in self.bones[name]:
                ab = b - a
                t = np.clip((p - a) @ ab / max(ab @ ab, 1e-9), 0, 1)
                to = a + t[:, None] * ab - p
                d = np.linalg.norm(to, axis=1)
                # A bone that lies on the outside of the skin does not warm it.
                hid = (to * n).sum(1) > 0.25 * d
                if name[-2:] in ("_l", "_r") and not name.startswith("clav"):
                    x = -1.0 if name.endswith("_l") else 1.0
                    hid |= p[:, 0] * x < -0.012
                best[:, i] = np.minimum(best[:, i], np.where(hid, d + 1.0, d))
        near = best.min(1)
        near = np.where(near > 1.0, near - 1.0, near)
        near = np.maximum(near, 0.006)
        ties = best <= (best.min(1) * 1.02 + 1e-6)[:, None]
        own = ties / ties.sum(1, keepdims=True)
        heat = self.share / near ** 2
        # How easily warmth passes along each edge.
        i, j, k = self.tri.T
        rows, cols, flow = [], [], []
        for a, b, c in ((i, j, k), (j, k, i), (k, i, j)):
            u, v = p[a] - p[c], p[b] - p[c]
            cot = (u * v).sum(1) / np.maximum(np.linalg.norm(np.cross(u, v), axis=1), 1e-12)
            rows += [a, b]
            cols += [b, a]
            flow += [np.clip(cot, 0.02, 20) / 2] * 2
        f = sp.coo_matrix((np.concatenate(flow), (np.concatenate(rows), np.concatenate(cols))), shape=(count, count)).tocsc()
        whole = sp.diags(np.asarray(f.sum(1)).reshape(-1) + heat) - f
        solve = splu(whole.tocsc(), permc_spec="MMD_AT_PLUS_A", diag_pivot_thresh=0.0, options={"SymmetricMode": True})
        w = np.maximum(solve.solve(own * heat[:, None]), 0)
        w[w < 0.004] = 0
        w /= w.sum(1, keepdims=True)
        return {name: w[:, i] for i, name in enumerate(names)}
