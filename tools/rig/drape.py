"""What hangs on a generated body and swings: skirt panels, sash ends, a tail
of hair. They are left out of the drawings the model is made from and built
here instead: a generated model comes as one skin, and cloth that is part of
a leg cannot fly.

Every piece is a closed shape hung on its own strands of bones, which RigBody
swings, and it is painted on the same sheet as the body.

Turns round the body are in degrees: 0 is the front, 90 the fighter's left
and 180 the back.
"""
import numpy as np
from scipy.interpolate import CubicSpline

from skeleton import FINGERS
from surface import normals, unit

FAR = 9.0


def smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


class Piece:
    """A shape with its bones and its paint.

    v, t        points and triangles
    calm, hull  the normals it is shaded and outlined by
    bones, w    names, and how much each point follows every one of them
    edge        for every point how many metres it is from each edge that has
                a band of `trim` along it, `width` metres wide
    fold        for every point how deep in a drawn fold it lies, 0 to 1
    sewn        for every point how much it moves with the body under it
    lift        for every point how many metres nearer than it is it counts
                as being, so that a layer never sinks into the one below it
    dark        for every point how deep in the shade of a fold it lies: at 1
                it is dark whichever way the light comes"""

    def __init__(self, v, t, calm, hull, bones, w, fill, edge=None, trim=None, width=0.0, fold=None, sewn=None, lift=0.0, dark=0.0):
        self.v, self.t, self.calm, self.hull, self.bones, self.w = v, t, calm, hull, bones, w
        self.fill, self.trim, self.width = fill, trim, width
        self.edge = np.full((len(v), 1), FAR) if edge is None else edge
        self.fold = np.zeros(len(v)) if fold is None else fold
        self.sewn = np.zeros(len(v)) if sewn is None else sewn
        self.lift = np.zeros(len(v)) + lift
        self.dark = np.zeros(len(v)) + dark

    def paint(self, edge, regions):
        """For places given by their distances to the edges: the region there,
        the one it meets, and how far away that is."""
        near = edge.min(1)
        mine = np.full(len(edge), regions.index(self.fill))
        other = mine.copy()
        far = np.full(len(edge), FAR)
        if self.trim is not None:
            trim = regions.index(self.trim)
            on = near < self.width
            other[~on], mine[on] = trim, trim
            far = np.abs(near - self.width)
        return mine, other, far


class Round:
    """How far out a body reaches at every height, all the way round."""

    def __init__(self, at, y0, y1, centre=(0.0, 0.0), rows=48, turns=120):
        self.y0, self.y1, self.rows, self.turns = y0, y1, rows, turns
        self.c = np.array(centre, float)
        p = at[(at[:, 1] > y0 - 0.02) & (at[:, 1] < y1 + 0.02)]
        d = p[:, [0, 2]] - self.c
        i = np.clip(np.round((p[:, 1] - y0) / (y1 - y0) * (rows - 1)).astype(int), 0, rows - 1)
        j = np.round(np.arctan2(-d[:, 0], -d[:, 1]) / (2 * np.pi) * turns).astype(int) % turns
        r = np.zeros((rows, turns))
        np.maximum.at(r, (i, j), np.hypot(d[:, 0], d[:, 1]))
        for _ in range(6):
            near = np.maximum(np.roll(r, 1, 1), np.roll(r, -1, 1))
            r = np.where(r < 0.02, near, r)
        # Cloth lies over the hollows and hangs straight from what sticks out.
        for s in range(1, 5):
            r = np.maximum(r, np.maximum(np.roll(r, s, 1), np.roll(r, -s, 1)) * np.cos(2 * np.pi * s / turns))
        r = np.maximum.accumulate(r[::-1], 0)[::-1]
        for _ in range(4):
            r = (np.roll(r, 1, 1) + 2 * r + np.roll(r, -1, 1)) / 4
        self.r = r

    def out(self, turn, y):
        a = np.clip((np.asarray(y, float) - self.y0) / (self.y1 - self.y0) * (self.rows - 1), 0, self.rows - 1.001)
        b = np.asarray(turn, float) / (2 * np.pi) * self.turns
        a, b = np.broadcast_arrays(a, b)
        i, j = np.floor(a).astype(int), np.floor(b).astype(int)
        fa, fb = a - i, b - j

        def g(m, n):
            return self.r[m, n % self.turns]
        return (g(i, j) * (1 - fb) + g(i, j + 1) * fb) * (1 - fa) + (g(i + 1, j) * (1 - fb) + g(i + 1, j + 1) * fb) * fa

    def place(self, turn, y, gap):
        r = self.out(turn, y) + gap
        return np.stack([self.c[0] - r * np.sin(turn), np.broadcast_to(y, r.shape), self.c[1] - r * np.cos(turn)], -1)


def _facing(grid, outward):
    n = unit(np.cross(np.gradient(grid, axis=1), np.gradient(grid, axis=0)))
    return np.where((n * outward).sum(-1, keepdims=True) < 0, -n, n)


def sheet(grid, thick, outward, shaded=None):
    """A closed thin shell from a grid of points (down, across). `outward` is
    a grid of rough directions its front faces, `shaded` another grid to take
    the light from, with deeper folds than the cloth really has."""
    rows, cols = grid.shape[:2]
    down, across = np.gradient(grid, axis=0), np.gradient(grid, axis=1)
    n = _facing(grid, outward)
    v = np.concatenate([(grid + n * thick / 2).reshape(-1, 3), (grid - n * thick / 2).reshape(-1, 3)])
    calm = _facing(grid if shaded is None else shaded, outward).reshape(-1, 3)
    calm = np.concatenate([calm, -calm])
    # An outline has to stand out sideways along the rim, not only in front.
    side = np.zeros_like(grid)
    side[:, 0] -= unit(across[:, 0])
    side[:, -1] += unit(across[:, -1])
    side[-1] += unit(down[-1])
    side[0] -= unit(down[0])
    hull = unit(calm * 0.6 + np.concatenate([side.reshape(-1, 3)] * 2) * 1.2)
    r, c = np.meshgrid(np.arange(rows), np.arange(cols), indexing="ij")
    a = (r[:-1, :-1] * cols + c[:-1, :-1]).reshape(-1)
    f = np.concatenate([np.stack([a, a + 1, a + cols + 1], 1), np.stack([a, a + cols + 1, a + cols], 1)])
    if (np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]) * calm[f[:, 0]]).sum() < 0:
        f = f[:, ::-1]
    m = rows * cols
    t = [f, f[:, ::-1] + m]
    # The rim: every open edge of the front, closed to the back.
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    key = np.sort(e, 1) @ [m, 1]
    _, first, many = np.unique(key, return_index=True, return_counts=True)
    p, q = e[first[many == 1]].T
    t += [np.stack([q, p, p + m], 1), np.stack([q, p + m, q + m], 1)]
    return v, np.concatenate(t), calm, hull, np.concatenate([r.reshape(-1)] * 2), np.concatenate([c.reshape(-1)] * 2)


def follow(at, joints, soft=0.5):
    """Which bones of a strand a point `at` bones down it follows, and how
    much: near a joint it shares, so that cloth curves and does not fold like
    a ruler."""
    k = np.clip(np.floor(at).astype(int), 0, joints - 1)
    f = at - k
    up = np.clip((soft - f) / (2 * soft), 0, 0.5) * (k > 0)
    dn = np.clip((f - (1 - soft)) / (2 * soft), 0, 0.5) * (k < joints - 1)
    return [(k, 1 - up - dn), (np.maximum(k - 1, 0), up), (np.minimum(k + 1, joints - 1), dn)]


def tucks(name, u, v, half, every=17.0):
    """The folds drawn on hanging cloth: long thin wedges of shade that start
    under the belt and run out on the way down, no two alike. One about every
    `every` degrees."""
    rng = np.random.default_rng(sum(ord(c) * (k + 1) for k, c in enumerate(name)))
    many = max(int(round(2 * half / every)), 2)
    dark = np.zeros(np.broadcast_shapes(u.shape, v.shape))
    for k in range(many):
        at = (k + 0.5 + rng.uniform(-0.28, 0.28)) / many * 2 - 1
        long, wide, lean = rng.uniform(0.34, 0.86), rng.uniform(2.6, 5.2) / half, rng.uniform(-2.5, 2.5) / half
        s = np.clip(v / long, 0, 1)
        inside = 1 - np.abs(u - at - lean * s) / np.maximum(wide * (1 - s) ** 0.8 * smooth(0.35 + s * 3), 1e-4)
        dark = np.maximum(dark, np.clip(inside, 0, 1) * (v < long))
    return dark


def panel(bones, name, parent, body, turn, half, top, length, fill, trim=None, width=0.0, hem=False, gap=0.004, flare=0.05,
          widen=4.0, point=0.0, corner=0.0, pleats=2.5, pleat=0.006, creased=1.6, folds=17.0, strands=4, joints=5, rows=30, cols=33, thick=0.004, stiff=0.10,
          radius=0.014):
    """A piece of skirt that starts at height `top` and faces `turn`, reaching
    `half` degrees round to either side (`widen` more at the hem). `flare` is
    how far it stands out at the hem, `point` how much longer its middle is
    than its sides, `corner` how far the two ends of the hem hang down, and
    `folds` how many degrees apart the folds drawn on it are."""
    v = np.linspace(0, 1, rows)[:, None]
    u = np.linspace(-1, 1, cols)[None, :]
    a = np.radians(turn + (half + widen * v) * u)
    y = top - (length + point * (1 - u ** 2) + corner * np.abs(u) ** 7) * v
    # Folds fan out from the belt, no two alike.
    wave = np.cos(u * np.pi * pleats + 0.5 * np.sin(u * 5.0 + turn)) * (0.7 + 0.3 * np.cos(u * 7.0 + 1.0))
    # The top edge is tucked in.
    hang = gap - 0.010 * (1 - smooth(v / 0.07)) + flare * v ** 1.2
    outward = np.stack([-np.sin(a), np.zeros_like(a), -np.cos(a)], -1)
    grid = body.place(a, y, hang + pleat * v ** 0.8 * wave)
    p, t, calm, hull, r, c = sheet(grid, thick, outward, body.place(a, y, hang + pleat * creased * smooth(v / 0.12) * (1 - 0.45 * v) * wave))
    across = np.concatenate([np.zeros((rows, 1)), np.cumsum(np.linalg.norm(np.diff(grid, axis=1), axis=2), 1)], 1)
    edge = [across[r, c], across[r, -1] - across[r, c]]
    if hem:
        down = np.concatenate([np.zeros((1, cols)), np.cumsum(np.linalg.norm(np.diff(grid, axis=0), axis=2), 0)], 0)
        edge.append(down[-1, c] - down[r, c])
    where = np.linspace(-0.86, 0.86, strands)
    names, last = [], ""
    for s, at_u in enumerate(where):
        # A narrow piece slips off a leg all one way, a wide one outwards.
        away = np.radians(turn + (half * at_u if half > 100 else 0.0))
        col = (at_u + 1) / 2 * (cols - 1)
        c0 = min(int(col), cols - 2)
        line = grid[:, c0] * (1 - (col - c0)) + grid[:, c0 + 1] * (col - c0)
        stops = np.linspace(0, rows - 1, joints + 1)
        chain = "%s_%s" % (name, "abcdefghijklmnop"[s])
        bones.strand(chain, parent, np.stack([np.interp(stops, np.arange(rows), line[:, k]) for k in range(3)], 1), radius, stiff, last,
                     (-np.sin(away), 0, -np.cos(away)))
        names += ["%s%d" % (chain, k) for k in range(joints)]
        last = chain
    f = np.clip((u[0, c] - where[0]) / (where[1] - where[0]), 0, strands - 1.0)
    s0 = np.minimum(np.floor(f).astype(int), strands - 2)
    w = np.zeros((len(p), strands * joints))
    for s, ws in ((s0, 1 - (f - s0)), (s0 + 1, f - s0)):
        for k, wk in follow(v[r, 0] * joints, joints):
            np.add.at(w, (np.arange(len(p)), s * joints + k), ws * wk)
    return Piece(p, t, calm, hull, names, w, fill, np.stack(edge, 1), trim, width, sewn=1 - smooth(v[r, 0] / 0.14), lift=0.045 * smooth(v[r, 0] / 0.25),
                 dark=np.clip(tucks(name, u, v, half, folds)[r, c] * 1.5, 0, 1))


def ribbon(bones, name, parent, points, wide, fill, outward, trim=None, width=0.0, thick=0.006, joints=4, rows=24, cols=7, tip=1.15,
           slant=0.0, curl=0.0, stiff=0.06, radius=0.014, beside=""):
    """A strip along a line of points, `wide` metres across: a sash end.
    `tip` is how much wider it ends, `slant` how much longer one side is."""
    far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.asarray(points, float), axis=0), axis=1))])
    line = CubicSpline(far / far[-1], np.asarray(points, float), axis=0)
    s = np.linspace(0, 1, rows)
    u = np.linspace(-0.5, 0.5, cols)
    mid, down = line(s), unit(line(s, 1))
    o = np.broadcast_to(np.asarray(outward, float), down.shape)
    side = unit(np.cross(down, o))
    o = np.cross(side, down)
    grow = wide * (1 + (tip - 1) * s)
    grid = mid[:, None] + side[:, None] * (u[None, :, None] * grow[:, None, None])
    grid = grid + down[:, None] * (slant * u[None, :] * (s ** 4)[:, None])[..., None] + o[:, None] * (curl * wide * (u[None, :] * 2) ** 2)[..., None]
    p, t, calm, hull, r, c = sheet(grid, thick, np.broadcast_to(o[:, None], grid.shape))
    edge = np.stack([(0.5 - np.abs(u[c])) * grow[r]], 1)
    bones.strand(name, parent, line(np.linspace(0, 1, joints + 1)), radius, stiff, beside, unit(np.asarray(outward, float)))
    w = np.zeros((len(p), joints))
    for k, wk in follow(s[r] * joints, joints):
        np.add.at(w, (np.arange(len(p)), k), wk)
    return Piece(p, t, calm, hull, ["%s%d" % (name, k) for k in range(joints)], w, fill, edge, trim, width, sewn=1 - smooth(s[r] / 0.12), lift=0.070)


def tube(line, size, across, rows=28, ring=12, ridge=0.0):
    """A shape along a line of points: `size` gives half its width and half
    its thickness at every one of them. Returns points and triangles."""
    down = unit(np.gradient(line, axis=0))
    side = unit(across - down * (across * down).sum(1, keepdims=True))
    up = np.cross(side, down)
    a = np.linspace(0, 2 * np.pi, ring, endpoint=False)
    swell = 1 + ridge * np.cos(a * 4)
    v = line[:, None] + side[:, None] * (np.cos(a) * swell * size[:, :1])[..., None] + up[:, None] * (np.sin(a) * swell * size[:, 1:])[..., None]
    n = len(line)
    i, j = np.meshgrid(np.arange(n - 1), np.arange(ring), indexing="ij")
    p, q = (i * ring + j).reshape(-1), (i * ring + (j + 1) % ring).reshape(-1)
    t = [np.stack([p, q, q + ring], 1), np.stack([p, q + ring, p + ring], 1)]
    j = np.arange(ring)
    t += [np.stack([np.full(ring, n * ring), (j + 1) % ring, j], 1),
          np.stack([np.full(ring, n * ring + 1), (n - 1) * ring + j, (n - 1) * ring + (j + 1) % ring], 1)]
    v, t = np.concatenate([v.reshape(-1, 3), line[[0, -1]]]), np.concatenate(t)
    if ((v[:-2] - np.repeat(line, ring, 0)) * normals(v, t)[:-2]).sum() < 0:
        t = t[:, ::-1]
    return v, t


def hair(bones, name, parent, points, locks, fill, joints=6, stiff=0.10, radius=0.03, rows=36, ring=16):
    """Hair that swings: several locks along one strand. A lock is
    {to: how far down the strand it reaches, size: half its width in metres,
    flat: thickness against width, off: (sideways, outwards) from the strand
    in metres while the locks lie together, out: the same once they have
    parted, split: how far down that begins, curl: (sideways, outwards) that
    its end turns away, root: its width where it starts against its full one,
    tip: how far down it begins to taper, wave, waves, phase}."""
    points = np.asarray(points, float)
    far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=1))])
    curve = CubicSpline(far / far[-1], points, axis=0)
    bones.strand(name, parent, curve(np.linspace(0, 1, joints + 1)), radius, stiff)
    vs, ts, along, count = [], [], [], 0
    end = unit(curve(1.0, 1))
    for k in locks:
        s = np.linspace(0, 1, rows)
        run = k.get("from", 0.0) + s * (k["to"] - k.get("from", 0.0))
        line = curve(np.minimum(run, 1.0)) + end * (np.maximum(run - 1.0, 0) * far[-1])[:, None]
        down = unit(np.gradient(line, axis=0))
        side = unit(np.broadcast_to([1.0, 0, 0], down.shape) - down * down[:, :1])
        up = np.cross(side, down)
        o0, o1, turn = (np.array(k.get(n, d), float) for n, d in (("off", (0, 0)), ("out", k.get("off", (0, 0))), ("curl", (0, 0))))
        part = smooth((s - k.get("split", 0.40)) / (1 - k.get("split", 0.40)))[:, None]
        off = o0 * smooth(s * 3.0)[:, None] * (1 - part) + o1 * part + turn * (np.clip((s - 0.45) / 0.55, 0, 1) ** 2.2)[:, None]
        off = off + np.array([[1.0, 0.35]]) * (k.get("wave", 0.0) * np.sin(s * np.pi * k.get("waves", 1.6) + k.get("phase", 0.0)) * s)[:, None]
        line = line + side * off[:, :1] + up * off[:, 1:]
        root, tip = k.get("root", 0.6), k.get("tip", 0.35)
        wide = k["size"] * (root + (1 - root) * smooth(s / 0.24)) * (1 - np.clip((s - tip) / (1 - tip), 0, 1) ** 1.6) + 0.0005
        v, t = tube(line, np.stack([wide, wide * k.get("flat", 0.6)], 1), side, rows, ring, k.get("ridge", 0.0))
        vs.append(v)
        ts.append(t + count)
        along.append(np.concatenate([np.repeat(run, ring), run[[0, -1]]]))
        count += len(v)
    v, t, along = np.concatenate(vs), np.concatenate(ts), np.clip(np.concatenate(along), 0, 1)
    w = np.zeros((len(v), joints))
    for k, wk in follow(along * joints, joints):
        np.add.at(w, (np.arange(len(v)), k), wk)
    n = normals(v, t)
    return Piece(v, t, n, n, ["%s%d" % (name, k) for k in range(joints)], w, fill, lift=0.012)
