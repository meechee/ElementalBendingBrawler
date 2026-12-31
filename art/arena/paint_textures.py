"""Paints the arena's textures.

    python art/arena/paint_textures.py game/arena/paint [brush clouds floor cracks crowd]

brush.webp tiles in both directions. Each channel is one kind of mark, laid
down stroke by stroke like paint, not computed as noise:
  R  broad dabs, mostly level      G  thin dry strokes
  B  hairline cracks and pits      A  unused (1)
clouds.webp tiles sideways: R how much sun a dab catches, G cloud or no cloud,
  B  thin high streaks.
floor.webp is the whole sand floor from above, FLOOR_HALF metres each way.
  R, G, B hold the distance to the edge of a painted mark, so the shader can
  cut a clean edge at any size: 0.5 is the edge, more is inside.
  R  skid marks, craters and scorches   G  stones and grit   B  pale scuffs
cracks.webp tiles both ways: R distance to a wide crack, G to a fine one,
  B a tone for each flake.
crowd.webp is made by crowd_figures.py.
"""
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates
from scipy.spatial import cKDTree
from PIL import ImageDraw

N = 1024


def stamp(size, rng, bristle=9, ragged=0.35):
    """One brush mark as a mask, `size` = (length, width) in pixels."""
    L, W = size
    h, w = int(W * 1.6) + 2, int(L * 1.5) + 2
    y, x = np.mgrid[0:h, 0:w].astype(float)
    y = (y - h / 2) / (W / 2)
    x = (x - w / 2) / (L / 2)
    lanes = rng.random(bristle * 3)
    lane = np.interp((y + 1.6) * bristle * 0.9, np.arange(len(lanes)), lanes)
    ends = 1.0 - ragged * lane
    bow = 0.18 * np.sin(x * 1.6 + rng.random() * 3)
    m = np.clip((ends - np.abs(x)) * 7, 0, 1) * np.clip((1 - np.abs(y + bow)) * 5, 0, 1)
    dry = np.clip(1.25 - 0.8 * lane * np.clip(x * 0.5 + 0.5, 0, 1), 0, 1)
    return m * dry


def lay(canvas, mask, angle, cx, cy, value, opacity, cover=None):
    """Turn the mark and paint it, wrapping round the edges of the canvas."""
    H, W = canvas.shape
    h, w = mask.shape
    r = int(np.hypot(h, w) / 2) + 2
    yy, xx = np.mgrid[-r:r, -r:r].astype(float)
    c, s = np.cos(angle), np.sin(angle)
    m = map_coordinates(mask, [(-xx * s + yy * c) + h / 2, (xx * c + yy * s) + w / 2], order=1, mode="constant")
    iy = (np.arange(-r, r) + int(cy)) % H
    ix = (np.arange(-r, r) + int(cx)) % W
    at = np.ix_(iy, ix)
    a = m * opacity
    canvas[at] = canvas[at] * (1 - a) + value * a
    if cover is not None:
        cover[at] = np.maximum(cover[at], m)


def level(img, lo=2, hi=98):
    a, b = np.percentile(img, [lo, hi])
    return np.clip((img - a) / (b - a), 0, 1)


def soft_field(rng, sigma):
    f = gaussian_filter(rng.normal(size=(N, N)), sigma, mode="wrap")
    return level(f, 1, 99)


def brush():
    rng = np.random.default_rng(5)
    guide = soft_field(rng, 70) * 0.65 + soft_field(rng, 26) * 0.35
    dabs = guide.copy()
    marks = [stamp((rng.uniform(90, 230), rng.uniform(34, 80)), rng) for _ in range(40)]
    small = [stamp((rng.uniform(40, 110), rng.uniform(14, 34)), rng) for _ in range(40)]
    for i in range(1500):
        x, y = rng.random(2) * N
        v = guide[int(y), int(x)] + rng.normal(0, 0.16)
        lay(dabs, marks[rng.integers(40)], rng.normal(0, 0.35) + (np.pi if rng.random() < 0.5 else 0), x, y, v, 0.75)
    for i in range(2600):
        x, y = rng.random(2) * N
        v = dabs[int(y), int(x)] + rng.normal(0, 0.12)
        lay(dabs, small[rng.integers(40)], rng.normal(0, 0.5) + (np.pi if rng.random() < 0.5 else 0), x, y, v, 0.6)
    dry = np.zeros((N, N))
    thin = [stamp((rng.uniform(60, 260), rng.uniform(5, 15)), rng, 4, 0.6) for _ in range(40)]
    for i in range(900):
        x, y = rng.random(2) * N
        lay(dry, thin[rng.integers(40)], rng.normal(0, 0.16) + (np.pi if rng.random() < 0.5 else 0), x, y, rng.uniform(0.45, 1), 0.8)
    crack = np.zeros((N, N))
    dot = [stamp((rng.uniform(5, 14), rng.uniform(4, 9)), rng, 3, 0.5) for _ in range(12)]
    for i in range(420):  # pits, in loose drifts
        x, y = rng.random(2) * N
        if guide[int(y), int(x)] < rng.random():
            continue
        lay(crack, dot[rng.integers(12)], rng.random() * 6, x, y, rng.uniform(0.5, 1), 0.9)
    yy, xx = np.mgrid[-6:7, -6:7]
    for i in range(26):  # hairline cracks that wander and fork
        p = rng.random(2) * N
        a = rng.random() * 6.28
        branches = [(p, a, rng.integers(60, 190), 2.2)]
        while branches:
            p, a, left, w = branches.pop()
            p = p.copy(); home = a
            for s in range(left):
                # Straight runs with sudden kinks, always coming back to the
                # way it set out: stone splits, it does not wriggle.
                if rng.random() < 0.13:
                    a = home + rng.uniform(-0.75, 0.75)
                p += np.array([np.cos(a), np.sin(a)]) * 2.0
                width = w * (1 - s / left) + 0.5
                m = np.clip(width + 0.5 - np.hypot(xx, yy), 0, 1)
                at = np.ix_((yy[:, 0] + int(p[1])) % N, (xx[0] + int(p[0])) % N)
                crack[at] = np.maximum(crack[at], m)
                if rng.random() < 0.012 and w > 1.2:
                    branches.append((p, a + rng.choice([-1, 1]) * 0.8, left // 2, w * 0.7))
    return np.stack([level(dabs), np.clip(dry, 0, 1), np.clip(crack, 0, 1)], -1)


def clouds():
    """Heaped clouds: R how sunlit, G where the heaps are, B thin high
    streaks, kept apart so a second bank can use them alone. Every heap is
    built of round lobes, small ones in front of large, so its edge scallops
    like a drawn cloud; the foot is flat and trails off sideways."""
    rng = np.random.default_rng(12)
    W, H = 2048, 512
    sun = np.full((H, W), 0.5)
    heaps = np.zeros((H, W))
    yy, xx = np.mgrid[0:H, 0:W].astype(float)

    def grain(size, seed):
        g = gaussian_filter(np.random.default_rng(seed).normal(0, 1, (H, W)), size, mode="wrap")
        return g / np.abs(g).max()

    fine, soft = grain((3, 6), 3), grain((9, 14), 1)
    px, py = xx + soft * 7 + fine * 2.5, yy + grain((9, 14), 2) * 6 + fine * 2.0
    streaks = np.zeros((H, W))
    trails = [stamp((rng.uniform(150, 330), rng.uniform(9, 20)), rng, 5, 0.75) for _ in range(20)]

    def lobe(x, y, r, foot, tall):
        dx = (px - x + W / 2) % W - W / 2
        dy = py - y
        m = (np.hypot(dx, dy * 1.05) < r) & (py < foot + soft * 9)
        up = np.clip((foot - yy) / tall, 0, 1)
        lit = 0.47 - (dx * 0.50 + dy * 0.70) / r * 0.46 + (up - 0.42) * 0.52 + soft * 0.10
        sun[m] = np.clip(lit, 0, 1)[m]
        heaps[m] = 1.0

    middle = 0.0
    for wide, tall, foot in ((235, 330, 440), (80, 84, 300), (150, 190, 445), (64, 60, 215), (190, 270, 440), (90, 100, 400)):
        middle += W / 6
        cx = middle + rng.uniform(-60, 60)
        for i in range(5):  # the trailing foot, laid first
            side = rng.choice([-1, 1])
            lay(heaps, trails[rng.integers(20)], rng.normal(0, 0.04), cx + side * wide * rng.uniform(0.3, 1.15), foot - rng.uniform(-4, 14), 1.0, 0.95)
        # The skyline of the heap: a few towers of different height.
        towers = [(rng.uniform(-0.55, 0.55), rng.uniform(0.6, 1.0)) for _ in range(3)] + [(0.0, 0.62)]
        lobes = []
        for i in range(int(16 + wide / 5)):
            u = rng.uniform(-1, 1)
            room = max(h * np.exp(-((u - c) / 0.34) ** 2) for c, h in towers) * tall * 0.86 + 10
            v = rng.random() ** 0.8
            r = (0.13 + 0.15 * (1 - v)) * tall * rng.uniform(0.8, 1.25) * (1 - 0.35 * abs(u)) + 5
            lobes.append((cx + u * wide * (1.0 - 0.25 * v), foot - room * v - r * 0.25, r))
        for x, y, r in sorted(lobes, key=lambda s: s[1]):
            lobe(x, y, r, foot, tall)
    heaps, sun = gaussian_filter(heaps, 0.8, mode="wrap"), gaussian_filter(sun, 1.1, mode="wrap")
    wisps = [stamp((rng.uniform(160, 420), rng.uniform(5, 13)), rng, 5, 0.6) for _ in range(20)]
    for _ in range(6):  # combed into a few long bands, with clear sky between
        x0, y0 = rng.random() * W, rng.uniform(60, 440)
        for i in range(6):
            lay(streaks, wisps[rng.integers(20)], rng.normal(-0.08, 0.03), x0 + rng.normal(0, 170), y0 + rng.normal(0, 12), 1.0, 0.75)
    return np.stack([sun, heaps, np.clip(streaks, 0, 1)], -1)


# ----------------------------------------------------------------- floor ---
FLOOR_HALF = 15.9
FLOOR_N = 2048
SPREAD = 0.20  # metres from the edge of a mark to the end of the scale


def to_px(p):
    """Metres (x, z) to pixels of the floor picture at twice its size."""
    return (np.asarray(p, float) / FLOOR_HALF * 0.5 + 0.5) * FLOOR_N * 2


def blob(rng, at, size, long_=1.0, turn=0.0, points=11, rough=0.28):
    a = (np.arange(points) + rng.uniform(-0.3, 0.3, points)) / points * 2 * np.pi
    r = size * rng.uniform(1 - rough, 1 + rough, points)
    p = np.stack([np.cos(a) * r * long_, np.sin(a) * r], 1)
    c, s = np.cos(turn), np.sin(turn)
    return p @ np.array([[c, s], [-s, c]]) + at


def stroke(rng, line, wide, dry=0.35):
    """A dragged mark: a ragged ribbon that starts blunt and tears into dry
    streaks at its end. Returns polygons to fill and polygons to take away."""
    line = np.asarray(line, float)
    n = len(line)
    t = np.linspace(0, 1, n)
    d = np.gradient(line, axis=0); d /= np.linalg.norm(d, axis=1)[:, None]
    side = np.stack([-d[:, 1], d[:, 0]], 1)
    body = wide * np.minimum(1, t * 9 + 0.12) * (1 - t) ** 0.6
    rag = 1 + gaussian_filter(rng.normal(0, 1, (n, 2)), (1.6, 0)) * 0.30
    fill = [np.concatenate([line + side * (body * rag[:, 0])[:, None], (line - side * (body * rag[:, 1])[:, None])[::-1]])]
    holes = []
    for i in range(int(4 + 8 * dry)):  # streaks where the sand was not touched
        a = rng.uniform(0.25, 0.75); b = min(1.0, a + rng.uniform(0.12, 0.42))
        k = (t >= a) & (t <= b)
        if k.sum() < 3:
            continue
        o = rng.uniform(-0.75, 0.75)
        w = wide * rng.uniform(0.04, 0.13) * np.sin(np.linspace(0, np.pi, k.sum()))
        mid = line[k] + side[k] * (body[k] * o)[:, None]
        holes.append(np.concatenate([mid + side[k] * w[:, None], (mid - side[k] * w[:, None])[::-1]]))
    for i in range(3):  # thin strokes flying off beside it
        a = rng.uniform(0.0, 0.5); b = a + rng.uniform(0.2, 0.45)
        k = (t >= a) & (t <= b)
        o = rng.choice([-1, 1]) * rng.uniform(1.25, 1.9)
        w = wide * rng.uniform(0.05, 0.14) * np.sin(np.linspace(0, np.pi, k.sum()))
        mid = line[k] + side[k] * (wide * o)
        fill.append(np.concatenate([mid + side[k] * w[:, None], (mid - side[k] * w[:, None])[::-1]]))
    return fill, holes


def arc(r0, r1, a0, a1, n=60, wobble=0.0, rng=None):
    a = np.radians(np.linspace(a0, a1, n)); r = np.linspace(r0, r1, n)
    if rng is not None:
        r = r + gaussian_filter(rng.normal(0, 1, n), 5) * wobble
    return np.stack([np.sin(a) * r, np.cos(a) * r], 1)


def distance(mask):
    """Signed distance to the mask's edge, scaled so 0.5 is the edge."""
    m = distance_transform_edt(mask) - distance_transform_edt(~mask)
    m = m.reshape(FLOOR_N, 2, FLOOR_N, 2).mean((1, 3)) / 2
    metres = m * 2 * FLOOR_HALF / FLOOR_N
    return np.clip(0.5 + 0.5 * metres / SPREAD, 0, 1)


def floor_marks():
    rng = np.random.default_rng(31)
    big = FLOOR_N * 2
    layers = {}
    def sheet():
        im = Image.new("1", (big, big), 0)
        return im, ImageDraw.Draw(im)
    def poly(d, p, v=1):
        d.polygon([tuple(q) for q in to_px(p)], fill=v)

    dark, d = sheet()
    # Long skids that swing round the middle, laid by feet and by stone.
    # They keep to the open lane between the two rings of cover. Two sweep in
    # on either side of each gate, as in the picture.
    for r0, r1, a0, a1, w in ((8.5, 9.6, 80, 28, 0.42), (8.6, 9.9, 280, 330, 0.38), (8.5, 9.7, 260, 210, 0.42), (8.6, 9.8, 100, 148, 0.38), (12.2, 13.2, 20, 44, 0.24), (12.0, 12.9, 206, 230, 0.24), (12.4, 13.4, 318, 296, 0.22)):
        # A heavy gouge with lighter ones fanning out beside it.
        for off, share, lead, end in ((0.0, 1.0, 0.0, 1.0), (0.62, 0.55, 0.10, 0.82), (1.02, 0.34, 0.24, 0.94), (-0.50, 0.30, 0.16, 0.66)):
            off *= w / 0.42
            line = arc(r0 + off, r1 + off * 1.5, a0 + (a1 - a0) * lead, a0 + (a1 - a0) * end, 90, 0.10, rng)
            f, h = stroke(rng, line, w * share, 0.6)
            for p in f: poly(d, p)
            for p in h: poly(d, p, 0)
    # Places where something landed hard: a ragged star thrown one way.
    for r, a, s in ((10.6, 158, 0.62), (12.8, 44, 0.45), (8.9, 206, 0.36), (13.2, 285, 0.5), (12.2, 226, 0.34), (9.4, 338, 0.40)):
        c = arc(r, r, a, a, 1)[0]
        way = rng.uniform(0, 2 * np.pi)
        for i in range(15):
            b = way + rng.normal(0, 0.95)
            u = np.array([np.cos(b), np.sin(b)]); v = np.array([-u[1], u[0]])
            l = s * rng.uniform(0.7, 1.9) * (1.25 if abs(b - way) < 0.7 else 0.6)
            w = s * rng.uniform(0.10, 0.24)
            poly(d, np.array([c - v * w, c + u * l * 0.5 - v * w * 0.8, c + u * l, c + u * l * 0.45 + v * w * 0.9, c + v * w]))
        poly(d, blob(rng, c, s * 0.42))
        poly(d, blob(rng, c + 0.08 * s, s * 0.20, rough=0.35), 0)
    # Scorches and flecks everywhere else.
    for i in range(150):
        r, a = 6.9 + 8.4 * np.sqrt(rng.random()), rng.uniform(0, 360)
        c = arc(r, r, a, a, 1)[0]
        turn = -np.radians(a) + rng.normal(0, 0.4)
        if rng.random() < 0.8:
            poly(d, blob(rng, c, rng.uniform(0.02, 0.07), rng.uniform(1.4, 3.4), turn, rough=0.3))
            continue
        # A short dry scrape, or a few side by side.
        for j in range(rng.integers(1, 4)):
            l, u = rng.uniform(0.35, 0.95), np.array([np.cos(turn), np.sin(turn)])
            q = c + np.array([-u[1], u[0]]) * (j * rng.uniform(0.10, 0.2)) + u * rng.uniform(-0.2, 0.2)
            t = np.linspace(-0.5, 0.5, 24)[:, None]
            f, h = stroke(rng, q + u * t * l + np.array([-u[1], u[0]]) * (t ** 2) * 0.25, rng.uniform(0.04, 0.10), 0.2)
            for p in f[:2]: poly(d, p)
    layers["dark"] = dark

    stones, d = sheet()
    a = 0.0
    while a < 360:  # the ring of stones round the middle
        s = rng.choice([rng.uniform(0.07, 0.12), rng.uniform(0.12, 0.19), rng.uniform(0.19, 0.27)], p=[0.36, 0.42, 0.22])
        r = 6.16 + s * 0.6 + rng.normal(0, 0.06)
        poly(d, blob(rng, arc(r, r, a, a, 1)[0], s, rng.uniform(1.0, 1.5), -np.radians(a), 8, 0.2))
        if rng.random() < 0.35:
            q = r + rng.uniform(0.18, 0.5)
            poly(d, blob(rng, arc(q, q, a, a, 1)[0], rng.uniform(0.03, 0.08), 1.2, rng.random() * 3, 7, 0.2))
        a += np.degrees((s * 2.0 + rng.uniform(0.05, 0.34)) / r)
    for i in range(420):
        r, a = 6.7 + 8.8 * np.sqrt(rng.random()), rng.uniform(0, 360)
        poly(d, blob(rng, arc(r, r, a, a, 1)[0], rng.uniform(0.016, 0.045), 1.3, rng.random() * 3, 6, 0.2))
    layers["stones"] = stones

    pale, d = sheet()
    for i in range(90):
        r, a = 6.6 + 9.0 * np.sqrt(rng.random()), rng.uniform(0, 360)
        l = rng.uniform(5, 17)
        f, h = stroke(rng, arc(r, r + rng.normal(0, 0.3), a, a + rng.choice([-1, 1]) * l, 40, 0.25, rng), rng.uniform(0.12, 0.42), 0.5)
        for p in f: poly(d, p)
        for p in h: poly(d, p, 0)
    layers["pale"] = pale
    # Rows of the picture are z, columns are x, as the polygons were drawn.
    return np.stack([distance(np.asarray(layers[n])) for n in ("dark", "stones", "pale")], -1)


def cracks():
    """Dried plaster: big flakes, each broken again into small ones."""
    rng = np.random.default_rng(8)
    warp = [gaussian_filter(rng.normal(size=(N, N)), s, mode="wrap") for s in (9, 9, 26, 26)]
    warp = [w / np.abs(w).max() for w in warp]
    yy, xx = np.mgrid[0:N, 0:N].astype(float)
    def edges(cells, push, pinch):
        g = N / cells
        gy, gx = np.mgrid[0:cells, 0:cells]
        p = np.stack([(gx + 0.5 + rng.uniform(-pinch, pinch, gx.shape)) * g, (gy + 0.5 + rng.uniform(-pinch, pinch, gx.shape)) * g], -1).reshape(-1, 2) % N
        q = np.stack([xx + warp[0] * push + warp[2] * push * 1.6, yy + warp[1] * push + warp[3] * push * 1.6], -1) % N
        dist, idx = cKDTree(p, boxsize=N).query(q.reshape(-1, 2), k=2)
        a, b = p[idx[:, 0]], p[idx[:, 1]]
        w = b - a; w -= np.round(w / N) * N
        span = np.maximum(np.linalg.norm(w, axis=1), 1e-6)
        return ((dist[:, 1] ** 2 - dist[:, 0] ** 2) / (2 * span)).reshape(N, N), idx[:, 0].reshape(N, N)
    wide, cell = edges(8, 9, 0.46)
    fine, flake = edges(21, 6, 0.46)
    tone = (rng.random(64)[cell] * 0.55 + rng.random(441)[flake] * 0.45)
    # Cracks open and close along their length.
    vary = 0.5 + 0.5 * warp[2]
    return np.stack([np.clip((wide - vary * 2.2) / 14, 0, 1), np.clip((fine - vary * 2.6 + 0.6) / 10, 0, 1), tone], -1)


def save(img, path):
    im = Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8))
    # Brushwork may lose a little; edges and cut-outs may not.
    soft = path.endswith(("brush.webp", "clouds.webp"))
    im.save(path, quality=92, method=6, lossless=not soft)


if __name__ == "__main__":
    from crowd_figures import crowd
    out = sys.argv[1]
    every = {"brush.webp": brush, "clouds.webp": clouds, "floor.webp": floor_marks, "cracks.webp": cracks, "crowd.webp": crowd}
    wanted = sys.argv[2:]
    for name, paint in every.items():
        if not wanted or name.split(".")[0] in wanted:
            save(paint(), out + "/" + name)
