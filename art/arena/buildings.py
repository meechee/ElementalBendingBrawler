"""The town behind the stands: tiled halls, pagodas and the two gatehouses.

Each building is three kits, one for each paint: `red` is lacquered timber
(tone 0 is the dark between the timbers), `tile` the green roofs and `trim`
the ridges, eave edges and stonework.
"""
import numpy as np

from stonekit import Kit, TAU


class Building:
    def __init__(self, seed):
        self.red, self.tile, self.trim = Kit(seed), Kit(seed + 1), Kit(seed + 2)

    def parts(self):
        return {"Red": self.red, "Tile": self.tile, "Trim": self.trim}


def _box(k, x, y, z, w, h, d, tone, chamfer=0.0):
    if chamfer:
        p = np.array([[sx, sy, sz] for sx in (-1, 1) for sy in (0, 1) for sz in (-1, 1)], float)
        k.solid(p * [w / 2, h, d / 2] + [x, y, z], tone=tone, chamfer=chamfer, ink=False, merge=0.99, rim=0.3)
    else:
        k.block((x - w / 2, y, z - d / 2), (x + w / 2, y + h, z + d / 2), tone)


def _profile(t):
    """How a roof climbs from eave to ridge: slack at the foot, steep at the top."""
    return 0.42 * t + 0.58 * t ** 2.1


def roof(b, y, A, B, a, bb, height, lift, fall=0.20, tip=1.0, ridge=True, rows=7, cols=18):
    """A hipped roof with a slack curve and lifted corners. A, B are half the
    eaves' width (x) and depth (z); a, bb half the top's; `lift` is how far
    the corners rise. UV: metres along the eave, metres down the slope."""
    t = np.linspace(0, 1, rows + 1)[:, None]
    u = np.linspace(-1, 1, cols + 1)[None, :]
    # More points towards the corners, where it bends.
    u = np.sign(u) * (1 - (1 - np.abs(u)) ** 1.25)
    X, Z = A + (a - A) * t, B + (bb - B) * t
    bend = np.abs(u) ** 4.0 * (1 - t) ** 2.0
    Y = y + height * _profile(t) + lift * bend + 0.0 * u
    grow = 1 + 0.045 * np.abs(u) ** 5 * (1 - t) ** 2 * tip
    corners = []
    for side in range(4):
        long_ = side < 2
        s = 1.0 if side % 2 == 0 else -1.0
        if long_:
            P = np.stack([u * X * grow, Y, s * Z * grow], -1)
            face = (0, 1.0, s * 0.6)
        else:
            P = np.stack([s * X * grow, Y, u * Z * grow], -1)
            face = (s * 0.6, 1.0, 0)
        flat = u * (X if long_ else Z)
        slope = np.concatenate([[[0.0]], np.cumsum(np.hypot(np.diff(Z if long_ else X, axis=0), np.diff(height * _profile(t), axis=0)), axis=0)])
        uv = np.stack([flat, np.broadcast_to(slope, flat.shape)], -1)
        b.tile.sheet(P, uv, (1.0, 0.5), face, tone=0.55, ink=False)
        # The rounded edge of the lowest tiles, and the dark boards under it.
        low = P[0]
        drop = low - [0, fall, 0]
        out = np.array([0, 0, s]) if long_ else np.array([s, 0, 0])
        band = np.stack([low + out * 0.05, drop + out * 0.03])
        b.trim.sheet(band, np.stack([np.broadcast_to(flat[0], (2, cols + 1)), np.array([[0.0], [fall]]) + 0 * flat[:1]], -1), (0.0, 0.25), out, tone=0.62, smooth=False)
        inner = np.stack([drop, np.stack([drop[:, 0] * (0.74 if long_ else 0.74), np.full(cols + 1, y - fall - 0.02), drop[:, 2] * 0.74], -1)])
        b.red.sheet(inner, np.stack([np.broadcast_to(flat[0], (2, cols + 1)), np.array([[0.0], [1.5]]) + 0 * flat[:1]], -1), (1.0, 0.75), (0, -1.0, 0), tone=0.16, smooth=False)
        if long_:
            corners += [(P[:, 0], (-1, s)), (P[:, -1], (1, s))]
    # One shell for the ink: eave loop and top loop.
    ring_u = np.concatenate([np.stack([u[0] * A * grow[0], Y[0], np.full(cols + 1, B) * grow[0]], 1),
                             np.stack([A * grow[0], Y[0], -u[0] * B * grow[0]], 1)[1:],
                             np.stack([-u[0] * A * grow[0], Y[0], -np.full(cols + 1, B) * grow[0]], 1)[1:],
                             np.stack([-A * grow[0], Y[0], u[0] * B * grow[0]], 1)[1:-1]])
    m = len(ring_u)
    def level(tt):
        s = np.array([(A + (a - A) * tt) / A, (B + (bb - B) * tt) / B])
        yy = ring_u[:, 1] - y
        return np.stack([ring_u[:, 0] * s[0], y + yy * (1 - tt) ** 2 + height * _profile(tt), ring_u[:, 2] * s[1]], 1)
    loops = [ring_u - [0, fall, 0]] + [level(x) for x in (0.0, 0.35, 0.7, 1.0)]
    v = np.concatenate(loops); f = []
    for q in range(len(loops) - 1):
        for i in range(m):
            j = (i + 1) % m
            f += [[q * m + i, q * m + j, (q + 1) * m + j], [q * m + i, (q + 1) * m + j, (q + 1) * m + i]]
    f = np.array(f)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    mid = v[f].mean(1) - [0, y + height * 0.2, 0]
    if (fn * mid).sum() < 0:
        f = f[:, ::-1]
    b.tile.lines.append((v, f, "roof"))
    # Hip ridges, running out past the corner into a lifted horn.
    size = min(1.0, A / 6.0)
    for line, (sx, sz) in corners:
        out = np.array([sx * 0.72, 0, sz * 0.72])
        foot = line[0]
        pts = [line[i] + [0, 0.05 * size, 0] for i in range(rows, -1, -1)]
        pts += [foot + out * 0.30 * size + [0, 0.22 * size, 0], foot + out * 0.46 * size + [0, 0.62 * size, 0], foot + out * 0.36 * size + [0, 0.92 * size, 0]]
        w = [0.13 * size] * (rows + 1) + [0.15 * size, 0.10 * size, 0.015]
        b.trim.tube(pts, w, 6, 0.7, up=(0, 1, 0))
        # Two small guardians sitting on the ridge.
        for q in (1, 2):
            p = line[q] * 0.5 + line[q - 1] * 0.5
            b.trim.tube([p, p + [0, 0.24 * size, 0], p + out * 0.12 * size + [0, 0.42 * size, 0]], [0.10 * size, 0.09 * size, 0.02], 5, 0.62, ink=False)
    if ridge:
        top = y + height
        if bb < 0.6 and a > 0.5:
            w = 0.17 * size
            b.trim.tube([(-a - 0.1, top + 0.05, 0), (-a * 0.5, top + 0.02, 0), (0, top, 0), (a * 0.5, top + 0.02, 0), (a + 0.1, top + 0.05, 0)], w * 1.3, 6, 0.66)
            for s in (-1, 1):  # a curled horn at each end of the ridge
                p = np.array([s * a, top, 0.0]); o = np.array([s, 0, 0.0])
                b.trim.tube([p - o * 0.1, p + o * 0.22 * size + [0, 0.35 * size, 0], p + o * 0.30 * size + [0, 0.85 * size, 0], p + o * 0.02 + [0, 1.22 * size, 0],
                             p - o * 0.24 * size + [0, 1.12 * size, 0], p - o * 0.22 * size + [0, 0.92 * size, 0]],
                            [0.24 * size, 0.26 * size, 0.21 * size, 0.16 * size, 0.11 * size, 0.03], 7, 0.72, up=(0, 0, 1))


def finial(b, y, size):
    b.trim.lathe([(0.42 * size, y - 0.1), (0.46 * size, y + 0.12 * size), (0.22 * size, y + 0.25 * size), (0.30 * size, y + 0.42 * size), (0.33 * size, y + 0.6 * size),
                  (0.14 * size, y + 0.8 * size), (0.20 * size, y + 0.95 * size), (0.10 * size, y + 1.15 * size), (0.0, y + 1.75 * size)], 10, 0.75)


def storey(b, y, W, D, h, bays, rail=True):
    """Lacquered posts with dark lattice between, on a plain band."""
    _box(b.red, 0, y, 0, W, h, D, 0.10)
    for face in range(4):
        long_ = face < 2
        s = 1.0 if face % 2 == 0 else -1.0
        span, off = (W, D) if long_ else (D, W)
        n = bays if long_ else max(2, int(round(bays * D / W)))
        def put(u, yy, uw, hh, tone, proud):
            x, z = (u, s * (off / 2 + proud / 2)) if long_ else (s * (off / 2 + proud / 2), u)
            w, d = (uw, proud) if long_ else (proud, uw)
            _box(b.red, x, yy, z, w, hh, d, tone)
        for i in range(n + 1):
            put((i / n - 0.5) * span, y, 0.26, h, 0.62, 0.16)
        put(0, y + h - 0.34, span, 0.24, 0.85, 0.12)
        put(0, y, span, 0.20, 0.45, 0.12)
        for i in range(n):  # lattice: two upright bars and one across
            c = ((i + 0.5) / n - 0.5) * span
            w = span / n
            for q in (-0.22, 0.22):
                put(c + q * w, y + 0.2, 0.07, h - 0.5, 0.36, 0.05)
            put(c, y + h * 0.42, w * 0.9, 0.08, 0.36, 0.05)
        if rail:  # a gallery round the outside
            out = 0.42
            x = (lambda u: (u, s * (off / 2 + out))) if long_ else (lambda u: (s * (off / 2 + out), u))
            for i in range(n * 2 + 1):
                p = x((i / (n * 2) - 0.5) * (span + out * 2))
                _box(b.red, p[0], y - 0.02, p[1], 0.10, 0.62, 0.10, 0.7)
            c = x(0.0)
            w, d = (span + out * 2, 0.10) if long_ else (0.10, span + out * 2)
            _box(b.red, c[0], y + 0.56, c[1], w, 0.11, d, 0.85)
            _box(b.red, c[0], y + 0.26, c[1], w, 0.07, d, 0.6)


def gatehouse(seed):
    """Two broad roofs over the gate."""
    b = Building(seed)
    _box(b.trim, 0, -0.4, 0, 11.6, 0.7, 6.6, 0.35, 0.08)
    storey(b, 0.3, 9.6, 4.8, 2.0, 7)
    roof(b, 2.15, 6.3, 3.9, 4.3, 2.0, 1.45, 0.85, ridge=False)
    storey(b, 3.45, 8.0, 3.6, 1.65, 5, rail=False)
    roof(b, 5.0, 5.7, 3.35, 3.5, 0.25, 2.25, 0.95)
    finial(b, 7.25, 0.62)
    return b


def pagoda(seed):
    """Three roofs, each smaller than the one below."""
    b = Building(seed)
    _box(b.trim, 0, -3.0, 0, 9.0, 3.2, 9.0, 0.35, 0.08)
    y = 0.1
    for i, (w, h) in enumerate(((6.4, 1.75), (4.9, 1.55), (3.5, 1.4))):
        storey(b, y, w, w, h, 5 - i, rail=i > 0)
        last = i == 2
        e = w / 2 + 1.55 - 0.12 * i
        next_ = (0.35 if last else (4.9, 3.5)[i] / 2 + 0.35)
        roof(b, y + h - 0.1, e, e, next_, next_, 1.75 if last else 1.05, 0.75 - 0.08 * i, ridge=False, cols=14)
        y += h + (1.6 if last else 0.92)
    finial(b, y - 0.08, 0.72)
    return b


def hall(seed):
    """One great sweeping roof, seen from close by at the ends of the ring."""
    b = Building(seed)
    _box(b.trim, 0, -3.0, 0, 15.0, 3.2, 8.4, 0.35, 0.08)
    storey(b, 0.1, 12.6, 6.0, 2.5, 8)
    roof(b, 2.5, 8.6, 5.3, 5.6, 0.25, 3.7, 1.15, cols=22, rows=9)
    return b


def lodge(seed):
    """A small roof far away between the others."""
    b = Building(seed)
    storey(b, 0.0, 6.0, 3.6, 1.6, 4, rail=False)
    roof(b, 1.55, 4.2, 2.9, 2.6, 0.2, 1.7, 0.65, cols=12, rows=5)
    return b
