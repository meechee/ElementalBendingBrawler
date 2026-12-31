"""Marks drawn on the bodies: ink strokes, the shadow inside a fold, patches.

A model shaded in two tones still looks like a model. What makes it look
drawn is the lines a person would put on it: where a sleeve bunches, where a
muscle ends, down the valleys of a hanging apron. Those are laid here as thin
strips on the surface, each swelling and tapering like a pen stroke, and are
carried by the same bones as the surface under them.

A chart turns two numbers into a point on the surface, so a stroke can be
written the way one would draw it: (x, y) seen from the front, or (how far
down the limb, how far round it).
"""
import numpy as np
from sdf import *


def land(f, start, way, far=1.0):
    """Walk from `start` along `way` until the surface is met. A line that
    runs past the shape is dropped onto it from where it came closest, so a
    stroke that overshoots an edge wraps round it."""
    p, d = np.array(start, float), np.asarray(way, float)
    best, near = p.copy(), np.full(len(p), np.inf)
    gone = np.zeros(len(p))
    for _ in range(80):
        dist = f(p)
        closer = np.abs(dist) < near
        best[closer], near[closer] = p[closer], np.abs(dist[closer])
        step = np.where(gone < far, np.clip(dist * 0.85, -0.02, 0.05), 0.0)
        gone += step
        p = p + d * step[:, None]
        if np.abs(step).max() < 2e-5:
            break
    p = best
    for _ in range(12):
        off = f(p)
        if np.abs(off).max() < 2e-5:
            break
        p = p - gradient(f, p, 0.002) * np.clip(off * 0.8, -0.03, 0.03)[:, None]
    return p, gradient(f, p, 0.0035)


def front(f, z=-0.6):
    """(x, y) seen from the front."""
    def at(q):
        s = np.column_stack([q[:, 0], q[:, 1], np.full(len(q), z)])
        return land(f, s, np.tile([0.0, 0.0, 1.0], (len(q), 1)))
    return at


def back(f, z=0.6):
    """(x, y) seen from behind; x is still the fighter's right."""
    def at(q):
        s = np.column_stack([q[:, 0], q[:, 1], np.full(len(q), z)])
        return land(f, s, np.tile([0.0, 0.0, -1.0], (len(q), 1)))
    return at


def flank(f, sx, x=0.6):
    """(z, y) seen from the fighter's side sx."""
    def at(q):
        s = np.column_stack([np.full(len(q), sx * x), q[:, 1], q[:, 0]])
        return land(f, s, np.tile([-sx, 0.0, 0.0], (len(q), 1)))
    return at


def above(f, y=0.6):
    """(x, z) seen from above."""
    def at(q):
        s = np.column_stack([q[:, 0], np.full(len(q), y), q[:, 1]])
        return land(f, s, np.tile([0.0, -1.0, 0.0], (len(q), 1)))
    return at


def below(f, y=-0.6):
    def at(q):
        s = np.column_stack([q[:, 0], np.full(len(q), y), q[:, 1]])
        return land(f, s, np.tile([0.0, 1.0, 0.0], (len(q), 1)))
    return at


def round_limb(f, a, b, zero=(0.0, 0.0, -1.0), reach=0.24):
    """(t, degrees): how far from a to b, and how far round from `zero`,
    turning towards the fighter's right as seen from a."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = (b - a) / np.linalg.norm(b - a)
    z = np.asarray(zero, float)
    z = z - d * (z @ d)
    z /= np.linalg.norm(z)
    x = np.cross(z, d)

    def at(q):
        g = np.radians(q[:, 1])
        out = z * np.cos(g)[:, None] + x * np.sin(g)[:, None]
        s = a + (b - a) * q[:, :1] + out * reach
        return land(f, s, -out)
    # Metres to one unit of each number (a limb is about 0.1 m thick), and to
    # one unit of a fold's width, which is given in degrees here.
    at.unit, at.span = (np.linalg.norm(b - a), 0.00175), 0.00175
    return at


def curve(pts, n):
    """A smooth line through the points, evenly spaced along its length."""
    p = np.asarray(pts, float)
    if len(p) == 2:
        fine = lerp(p[0], p[1], np.linspace(0, 1, 40)[:, None])
    else:
        e = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
        out = []
        for i in range(1, len(e) - 2):
            for u in np.linspace(0, 1, 16, endpoint=False):
                a, b, c, d = e[i - 1], e[i], e[i + 1], e[i + 2]
                out.append(0.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u ** 3))
        out.append(p[-1])
        fine = np.array(out)
    return fine[np.clip(np.round(np.linspace(0, len(fine) - 1, n)).astype(int), 0, len(fine) - 1)]


def swell(u, head=0.35, tail=1.0):
    """Width along a pen stroke: down fast, then off slowly. head is how far
    along the widest point is; tail 0 leaves a blunt end."""
    up = np.clip(u / max(head, 1e-3), 0, 1) ** 0.7
    down = 1.0 - tail * np.clip((u - head) / max(1 - head, 1e-3), 0, 1) ** 1.5
    return np.clip(np.minimum(up, 1.0) * down, 0.04, 1.0)


def strip(p, n, w, lift, off=0.0):
    """A ribbon along the points p, w wide, lying across the normals n."""
    t = np.gradient(p, axis=0)
    t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
    s = np.cross(n, t)
    s /= np.maximum(np.linalg.norm(s, axis=1, keepdims=True), 1e-9)
    w = np.broadcast_to(w, (len(p),))[:, None]
    c = p + n * lift + s * off
    v = np.empty((len(p) * 2, 3))
    v[0::2], v[1::2] = c + s * w * 0.5, c - s * w * 0.5
    nn = np.repeat(n, 2, 0)
    tri = []
    for i in range(len(p) - 1):
        a = i * 2
        tri += [(a, a + 1, a + 2), (a + 1, a + 3, a + 2)]
    return facing(v, nn, np.array(tri))


def facing(v, n, t):
    """Wind the triangles to face along n (Godot: front faces clockwise)."""
    fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    flip = (fn * n[t].mean(1)).sum(1) > 0
    t = t.copy()
    t[flip] = t[flip][:, ::-1]
    return v, n, t


def ink(chart, pts, w=0.0045, n=14, head=0.35, tail=1.0, lift=0.0012, mat="ink"):
    """One pen stroke through pts, w metres wide at its fattest."""
    p, nn = chart(curve(pts, n))
    v, vn, t = strip(p, nn, w * swell(np.linspace(0, 1, n), head, tail), lift)
    return mat, v, vn, t


def fill(chart, edge_a, edge_b, mat, nu=14, nv=4, lift=0.0008):
    """Everything between two edges, each a list of points run the same way.
    Edges that share an end close to a point there: a fold's shadow."""
    a, b = curve(edge_a, nu), curve(edge_b, nu)
    q = np.concatenate([lerp(a, b, k / (nv - 1)) for k in range(nv)])
    p, nn = chart(q)
    t = []
    for k in range(nv - 1):
        for i in range(nu - 1):
            c = k * nu + i
            t += [(c, c + 1, c + nu), (c + 1, c + nu + 1, c + nu)]
    v, vn, t = facing(p + nn * lift, nn, np.array(t))
    return mat, v, vn, t


def fold(chart, pts, wide, cloth, side=1.0, w=0.0045, n=14, line=1.0, head=0.25):
    """A drawn crease: a wedge of shadow running along the stroke and lying to
    one side of it, `wide` across (metres on a flat chart, degrees round a
    limb, a share of the width on a sheet), and the stroke itself."""
    unit = np.asarray(getattr(chart, "unit", (1.0, 1.0)), float)
    c = curve(pts, n)
    d = np.gradient(c * unit, axis=0)
    d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
    across = np.column_stack([-d[:, 1], d[:, 0]]) * side * getattr(chart, "span", 1.0) / unit
    u = np.linspace(0, 1, n)
    grow = (np.clip(u / 0.30, 0, 1) ** 0.8) * (1 - np.clip((u - 0.30) / 0.70, 0, 1) ** 1.3)
    out = [fill(chart, c, c + across * (wide * grow)[:, None], cloth + "~", n, 4)]
    if line > 0:
        m = max(int(n * line), 4)
        out.append(ink(chart, c[:m], w, m, head))
    return out


def hatch(chart, at, way, length, count, gap, w=0.0022, seed=1, bend=0.0):
    """A few quick strokes side by side, none quite the same."""
    rng = np.random.default_rng(seed)
    at, d = np.asarray(at, float), np.asarray(way, float)
    d = d / np.linalg.norm(d)
    s = np.array([-d[1], d[0]])
    out = []
    for i in range(count):
        k = i - (count - 1) / 2
        c = at + s * k * gap + d * rng.uniform(-0.18, 0.18) * length
        half = d * length * 0.5 * rng.uniform(0.65, 1.05)
        out.append(ink(chart, [c - half, c + s * bend, c + half], w, 6, 0.4))
    return out


def patch(chart, corners, mat, nu=6, nv=4, lift=0.0006):
    """A four-cornered patch: two corners along one edge, two along the other."""
    a, b, c, d = [np.asarray(q, float) for q in corners]
    return fill(chart, [a, b], [d, c], mat, nu, nv, lift)


def outline(chart, corners, w=0.0028, close=True, n=8):
    """Ink round a patch, one stroke a side, blunt where they meet."""
    q = [np.asarray(c, float) for c in corners]
    pairs = list(zip(q, q[1:] + q[:1])) if close else list(zip(q, q[1:]))
    return [ink(chart, [a, b], w, n, 0.5, 0.25) for a, b in pairs]


# ---- rope -------------------------------------------------------------------
def tube(path, radii, around=10, closed=False):
    """A round tube along a path. Returns v, n, t and the frame of each ring,
    for drawing the lay of a rope on it."""
    p = np.asarray(path, float)
    r = np.broadcast_to(radii, (len(p),)).astype(float)
    t = np.gradient(p, axis=0) if not closed else np.roll(p, -1, 0) - np.roll(p, 1, 0)
    t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
    up = V(0, 1, 0) if abs(t[0] @ V(0, 1, 0)) < 0.9 else V(0, 0, 1)
    x = np.empty_like(p)
    prev = np.cross(up, t[0])
    for i in range(len(p)):  # carry the frame along without twisting it
        prev = prev - t[i] * (prev @ t[i])
        prev /= max(np.linalg.norm(prev), 1e-9)
        x[i] = prev
    y = np.cross(t, x)
    g = np.linspace(0, 2 * np.pi, around, endpoint=False)
    ring = x[:, None] * np.cos(g)[None, :, None] + y[:, None] * np.sin(g)[None, :, None]
    v = (p[:, None] + ring * r[:, None, None]).reshape(-1, 3)
    n = ring.reshape(-1, 3)
    tri = []
    rows = len(p) if closed else len(p) - 1
    for i in range(rows):
        j = (i + 1) % len(p)
        for k in range(around):
            m = (k + 1) % around
            a, b, c, d = i * around + k, i * around + m, j * around + k, j * around + m
            tri += [(a, b, c), (b, d, c)]
    tri = np.array(tri)
    if not closed:
        # Caps, so the hull has no hole to look through.
        for i, sgn in ((0, -1.0), (len(p) - 1, 1.0)):
            c = len(v)
            v = np.vstack([v, p[i] + t[i] * sgn * r[i] * 0.4])
            n = np.vstack([n, t[i] * sgn])
            tri = np.vstack([tri, [(c, i * around + k, i * around + (k + 1) % around) for k in range(around)]])
    v, n, tri = facing(v, n, tri)
    return (v, n, tri), (p, x, y, r)


def rope_lay(frame, pitch=0.030, turn=150.0, strands=2, w=0.0028, slack=0.0, closed=False):
    """The slanting lines that make a tube read as twisted rope."""
    p, x, y, r = frame
    step = np.linalg.norm(np.diff(p, axis=0), axis=1)
    s = np.concatenate([[0], np.cumsum(step)])
    total = s[-1]
    out = []
    count = max(int(total / pitch), 1)
    for k in range(count):
        for j in range(strands):
            mid = (k + 0.5) * total / count
            u = np.linspace(-0.5, 0.5, 7)
            at = np.clip(mid + u * pitch * 1.25, 0, total)
            g = np.radians(j * 360.0 / strands + k * slack + u * turn)
            pp = np.column_stack([np.interp(at, s, p[:, i]) for i in range(3)])
            xx = np.column_stack([np.interp(at, s, x[:, i]) for i in range(3)])
            yy = np.column_stack([np.interp(at, s, y[:, i]) for i in range(3)])
            rr = np.interp(at, s, r)
            nn = xx * np.cos(g)[:, None] + yy * np.sin(g)[:, None]
            nn /= np.linalg.norm(nn, axis=1, keepdims=True)
            v, vn, t = strip(pp + nn * rr[:, None], nn, w * swell(np.linspace(0, 1, 7), 0.5, 0.8), 0.0010)
            out.append(("ink", v, vn, t))
    return out


# ---- cloth ------------------------------------------------------------------
class Sheet:
    """A hanging cloth given as a function from (u, v) to a point: u from 0 to
    1 across, v from 0 at the top to 1 at the hem. It is made straight from
    that function, front, back and rim, so its folds are exactly as smooth
    as they were written."""

    def __init__(self, at, thick=0.005, outward=(0.0, 0.0, -1.0)):
        self.at, self.thick, self.outward = at, thick, np.asarray(outward, float)

    def normal(self, q, h=0.004):
        du = self.at(np.clip(q + [h, 0], -1, 2)) - self.at(q - [h, 0])
        dv = self.at(q + [0, h]) - self.at(q - [0, h])
        n = np.cross(du, dv)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        way = np.sign((n @ self.outward).sum())
        return n * (way if way != 0 else 1.0)

    def mesh(self, nu, nv):
        u, w = np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, 1, nv), indexing="ij")
        q = np.column_stack([u.ravel(), w.ravel()])
        p, n = self.at(q), self.normal(q)
        count = len(p)
        v = np.vstack([p + n * self.thick, p - n * self.thick])
        vn = np.vstack([n, -n])
        cells = [(i * nv + k, i * nv + k + 1, (i + 1) * nv + k, (i + 1) * nv + k + 1) for i in range(nu - 1) for k in range(nv - 1)]
        t = np.array([x for a, b, c, d in cells for x in ((a, b, c), (b, d, c))])
        v1, n1, t1 = facing(v, vn, np.vstack([t, t + count]))
        # The rim: the edge loop, front to back.
        loop = [k for k in range(nv)] + [i * nv + nv - 1 for i in range(1, nu)] + [(nu - 1) * nv + k for k in range(nv - 2, -1, -1)] + [i * nv for i in range(nu - 2, 0, -1)]
        middle = p.mean(0)
        rim = []
        for a, b in zip(loop, loop[1:] + loop[:1]):
            rim += [(a, b, a + count), (b, b + count, a + count)]
        rim = np.array(rim)
        fn = np.cross(v[rim[:, 1]] - v[rim[:, 0]], v[rim[:, 2]] - v[rim[:, 0]])
        flip = (fn * (v[rim].mean(1) - middle)).sum(1) > 0
        rim[flip] = rim[flip][:, ::-1]
        # Edge normals lean outwards, so the ink hull closes round the rim.
        edge = np.array(sorted(set(loop)))
        for side, sgn in ((0, 1.0), (count, -1.0)):
            away = p[edge] - middle
            away -= n[edge] * (away * n[edge]).sum(1, keepdims=True)
            away /= np.maximum(np.linalg.norm(away, axis=1, keepdims=True), 1e-9)
            mixed = n[edge] * sgn * 0.75 + away * 0.66
            n1[edge + side] = mixed / np.linalg.norm(mixed, axis=1, keepdims=True)
        s = np.vstack([n, -n])
        return v1, n1, np.vstack([t1, rim]), s

    def chart(self, side=1.0):
        """(u, v) on the front, or the back for side -1."""
        def on(q):
            n = self.normal(q) * side
            return self.at(q) + n * self.thick, n
        e = self.at(np.array([[0.0, 0.5], [1.0, 0.5], [0.5, 0.0], [0.5, 1.0]]))
        wide, long = np.linalg.norm(e[1] - e[0]), np.linalg.norm(e[3] - e[2])
        on.unit, on.span = (wide, long), wide
        return on
