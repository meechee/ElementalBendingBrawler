"""Models every stone, timber and cloth of the Quarrelstone.

    python art/arena/build_quarrelstone.py <out.glb>

Then `godot --headless --path . -s tools/pack_arena.gd -- <out.glb>` turns the
result into the packed meshes in game/arena/models/. See art/arena/README.md.

Everything here is our own design, built from the bible: a drained cistern on
the floor of the Basin, repaired by masons for a century, with stands put up
round the rim for the crowd.
"""
import sys

import numpy as np
from shapely.geometry import LineString, Point, Polygon, box as shp_box
from shapely.ops import split, unary_union

from stonekit import Kit, Glb, bake_open_sky, flat, ring, straight

TAU = 2 * np.pi
# The gameplay numbers these must agree with live in game/arena/quarrelstone.gd.
RADIUS = 18.0
WALL_FACE = 18.4
BAY = TAU / 12
BAY_LEN = BAY * WALL_FACE
CHANNEL = (15.6, 16.7)
PIER_HALF = 0.85
WALL_TOP = 6.0


def polar(r, a):
    return np.stack([np.sin(a) * r, np.cos(a) * r], -1)


def rounded(poly, gap, r):
    p = poly.buffer(-(gap + r), join_style="mitre").buffer(r, quad_segs=2)
    if p.is_empty:
        return []
    return list(p.geoms) if p.geom_type == "MultiPolygon" else [p]


def outline(p, tidy=0.012):
    return np.array(p.simplify(tidy).exterior.coords)[:-1]


# ---------------------------------------------------------------- floor ---
def arc_stone(r0, r1, a0, a1):
    n = max(2, int(np.ceil((a1 - a0) * r1 / 0.35)))
    t = np.linspace(a0, a1, n + 1)
    return Polygon(np.concatenate([polar(r0, t), polar(r1, t[::-1])]))


def floor():
    k = Kit(11)
    rng = k.rng
    lay = []  # polygon, tone, chamfer, chip, growth

    def course(r0, r1, count, tone, vary, gap=0.016, chip=0.05, uneven=0.16, growth=0.0, chamfer=0.022):
        cuts = (np.arange(count) + rng.uniform(-uneven, uneven, count)) / count * TAU + rng.random() * TAU
        for i in range(count):
            a0, a1 = cuts[i], cuts[(i + 1) % count] + (TAU if i == count - 1 else 0.0)
            lay.append((arc_stone(r0, r1, a0, a1), tone + rng.uniform(-vary, vary), gap, chamfer, chip, growth))

    # The ring round the brazier, and the raised-looking platform it sits on.
    lay.append((Point(0, 0).buffer(1.25, quad_segs=10), 0.5, 0.014, 0.02, 0.0, 0.0))
    course(1.25, 2.75, 9, 0.60, 0.13)
    course(2.75, 4.35, 15, 0.56, 0.14)
    course(4.35, 5.05, 25, 0.70, 0.10, gap=0.02, chamfer=0.035)

    # Rough paving: slabs laid in rings by eye. Each joint between two rings
    # wanders, slabs differ in length and lean, some were cut in two to fit
    # and some have cracked since.
    radii = [5.05, 6.4, 7.8, 9.15, 10.6, 11.95, 13.45, 15.0]
    waves = []
    for i, r in enumerate(radii):
        swing = 0.0 if i in (0, len(radii) - 1) else 0.085
        parts = [(rng.integers(9, 30), rng.uniform(0.25, 0.6) * swing, rng.random() * TAU) for _ in range(5)]
        waves.append(lambda t, r=r, parts=parts: r + sum(a * np.sin(n * t + p) for n, a, p in parts))
    for i in range(len(radii) - 1):
        lo, hi = waves[i], waves[i + 1]
        r = (radii[i] + radii[i + 1]) / 2
        widths = rng.uniform(0.62, 1.5, int(round(TAU * r / 1.55)))
        cuts = np.cumsum(widths) / widths.sum() * TAU + rng.random() * TAU
        lean = rng.uniform(-0.15, 0.15, len(cuts)) / r
        for j in range(len(cuts)):
            a0, a1 = cuts[j - 1] - (TAU if j == 0 else 0.0), cuts[j]
            l0, l1 = lean[j - 1], lean[j]
            n = max(2, int((a1 - a0) * r / 0.3))
            t = np.linspace(0, 1, n + 1)
            low, high = a0 - l0 + (a1 - l1 - a0 + l0) * t, a0 + l0 + (a1 + l1 - a0 - l0) * t
            slip = rng.uniform(-0.035, 0.035, 2)
            cell = Polygon(np.concatenate([polar(1, low) * (lo(low) + max(slip[0], 0))[:, None], polar(1, high[::-1]) * (hi(high[::-1]) + min(slip[1], 0))[:, None]]))
            tone = 0.52 + rng.uniform(-0.23, 0.23)
            c = np.array(cell.centroid.coords[0])
            out = c / np.linalg.norm(c); along = np.array([out[1], -out[0]])
            roll = rng.random()
            if roll < 0.13:  # cut to fit
                w = along if rng.random() < 0.6 else out
                line = LineString([c - w * 3 + out * rng.uniform(-0.15, 0.15), c + w * 3 + out * rng.uniform(-0.15, 0.15)])
                for q in split(cell, line).geoms:
                    lay.append((q, tone + rng.uniform(-0.15, 0.15), 0.015, 0.024, 0.07, 0.0))
            elif roll < 0.25:  # cracked right across
                a = rng.random() * np.pi
                w = np.array([np.cos(a), np.sin(a)]); s = np.array([-w[1], w[0]])
                line = [c + w * k_ + s * rng.uniform(-0.10, 0.10) for k_ in np.linspace(-2.5, 2.5, 11)]
                for q in split(cell, LineString(line)).geoms:
                    lay.append((q, tone + rng.uniform(-0.03, 0.03), 0.006, 0.011, 0.25, 0.0))
            else:
                lay.append((cell, tone, 0.015, 0.024, 0.07, 0.0))

    # Kerbs either side of the water, and the broken verge at the wall foot.
    course(15.0, CHANNEL[0], 62, 0.68, 0.12, gap=0.018, chip=0.12, chamfer=0.05, growth=0.10)
    course(CHANNEL[1], 17.25, 64, 0.62, 0.12, gap=0.018, chip=0.14, chamfer=0.05, growth=0.16)
    count = 70
    cuts = (np.arange(count) + rng.uniform(-0.3, 0.3, count)) / count * TAU
    for i in range(count):
        a0, a1 = cuts[i], cuts[(i + 1) % count] + (TAU if i == count - 1 else 0.0)
        if rng.random() < 0.24:
            continue
        lay.append((arc_stone(17.25, 17.25 + rng.uniform(0.55, 0.78), a0, a1), 0.42 + rng.uniform(-0.2, 0.2), 0.05, 0.03, 0.3, 0.35))

    for poly, tone, gap, chamfer, chip, growth in lay:
        for p in rounded(poly, gap * rng.uniform(0.7, 1.35), 0.05):
            if p.area < 0.02:
                continue
            c = np.array(p.centroid.coords[0])
            # The sun sits towards -x: that rim of each stone catches it.
            k.pillow(outline(p), flat, tone=float(np.clip(tone, 0, 1)), depth=0.05, chamfer=chamfer, chip=chip, growth=growth,
                     light=(-0.93, 0.36), step=0.45, wobble=0.012, rim=0.16)
    return k.arrays()


# ----------------------------------------------------------------- wall ---
COURSES = [0.90, 0.86, 0.94, 0.82, 0.88, 0.72]  # sums to 5.12


def wall_field(k, mapper, holes, u0=PIER_HALF, u1=BAY_LEN - PIER_HALF, tone=0.5, recess=0.0):
    """Coursed blocks between the piers, cut round `holes` (a shapely shape)."""
    rng = k.rng
    v = 0.0
    top = sum(COURSES)
    for row, h in enumerate(COURSES):
        u = u0 - rng.uniform(0.0, 1.0)
        while u < u1:
            w = rng.uniform(1.05, 2.5)
            a, b = max(u, u0), min(u + w, u1)
            if u1 - b < 0.5:
                b = u1; w = 9.0
            if b - a > 0.12:
                cell = shp_box(a, v, b, v + h)
                roll = rng.random()
                parts = [cell]
                if roll < 0.07 and b - a > 0.9:  # patched with small stones
                    m = a + (b - a) * rng.uniform(0.4, 0.6); hm = v + h * rng.uniform(0.45, 0.58)
                    parts = [shp_box(a, v, m, hm), shp_box(m, v, b, hm), shp_box(a, hm, a + (m - a) * 0.55, v + h),
                             shp_box(a + (m - a) * 0.55, hm, b, v + h)]
                elif roll < 0.13:
                    c = np.array([(a + b) / 2, v + h / 2])
                    line = [(c[0] + s * 0.12 + rng.uniform(-0.05, 0.05), c[1] + s * h * 0.7) for s in np.linspace(-1, 1, 5)]
                    parts = list(split(cell, LineString(line)).geoms)
                base = tone + rng.uniform(-0.20, 0.20)
                proud = rng.uniform(-0.02, 0.025)
                for p in parts:
                    q = p.difference(holes) if holes is not None else p
                    for g in rounded(q, rng.uniform(0.009, 0.02), 0.035):
                        if g.area < 0.02 or g.interiors:
                            continue
                        height = (v + h * 0.5) / top
                        k.pillow(outline(g, 0.008), mapper, tone=float(np.clip(base + rng.uniform(-0.05, 0.05), 0, 1)),
                                 proud=recess + proud, depth=0.1, chamfer=0.032, chip=0.09, step=0.42, wobble=0.012,
                                 growth=float(max(0, 0.34 - height * 0.8) + (0.22 if row == len(COURSES) - 1 and rng.random() < 0.3 else 0)), light=(0.0, 1.0))
            u += w
        v += h


def backing(k, mapper, u0, u1, v0, v1, d, tone=0.05, holes=None, open_=1.0):
    """The dark mortar bed behind the blocks."""
    shape = shp_box(u0, v0, u1, v1)
    if holes is not None:
        shape = shape.difference(holes)
    from mapbox_earcut import triangulate_float64
    for g in (shape.geoms if shape.geom_type == "MultiPolygon" else [shape]):
        # Cut into strips so it follows the curve.
        for a in np.arange(u0, u1, 0.6):
            s = g.intersection(shp_box(a, v0, a + 0.6, v1))
            for p in (s.geoms if hasattr(s, "geoms") else [s]):
                if p.geom_type != "Polygon" or p.is_empty or p.area < 1e-5:
                    continue
                q = np.array(p.exterior.coords)[:-1]
                idx = triangulate_float64(q, np.array([len(q)], dtype=np.uint32)).reshape(-1, 3)
                w = mapper(q[:, 0], q[:, 1], np.full(len(q), d))
                f = mapper(q[:, 0], q[:, 1], np.full(len(q), d + 1.0)) - w
                k.tri(w[idx], f[idx[:, 0]], np.array([tone, 0.5, open_, 0.2]), q[idx] , np.array([0.0, 0.3]))


def stone_uvd(k, mapper, u0, u1, v0, v1, d0, d1, tone, chamfer=0.045, jitter=0.018, growth=0.0, ink=False):
    """A free block given in wall terms: metres round, metres up, metres in."""
    # solid() works in a right-handed space; (u, v, d) of the inside of a ring
    # is mirrored, which tri() puts right because it is told which way to face.
    k.box((u0, v0, d0), (u1, v1, d1), jitter=jitter, tone=float(np.clip(tone, 0, 1)), chamfer=chamfer, growth=growth,
          mapper=mapper, ink=ink)


def pier(k, mapper, u, tone=0.55):
    rng = k.rng
    stone_uvd(k, mapper, u - 1.02, u + 1.02, 0.0, 0.42, -0.1, 0.43, tone - 0.05, 0.06, growth=0.3)
    v = 0.42
    i = 0
    while v < 5.35:
        h = min(rng.uniform(0.74, 1.05), 5.45 - v)
        if 5.45 - (v + h) < 0.5:
            h = 5.45 - v
        g = 0.22 if v < 1.5 else 0.05
        if i % 2 == 0:
            stone_uvd(k, mapper, u - PIER_HALF, u + PIER_HALF, v + 0.008, v + h - 0.008, -0.1, 0.34, tone + rng.uniform(-0.2, 0.2), growth=g)
        else:
            m = u + rng.uniform(-0.25, 0.25)
            stone_uvd(k, mapper, u - PIER_HALF, m - 0.01, v + 0.008, v + h - 0.008, -0.1, 0.34, tone + rng.uniform(-0.2, 0.2), growth=g)
            stone_uvd(k, mapper, m + 0.01, u + PIER_HALF, v + 0.008, v + h - 0.008, -0.1, 0.33, tone + rng.uniform(-0.2, 0.2), growth=g)
        v += h; i += 1
    stone_uvd(k, mapper, u - 0.95, u + 0.95, 5.45, 5.72, -0.2, 0.44, tone + 0.12, 0.05)
    stone_uvd(k, mapper, u - 1.08, u + 1.08, 5.72, 6.24, -0.62, 0.56, tone + 0.2, 0.08)
    # An iron mooring ring from the days there was water to moor on.
    if rng.random() < 2:
        ringmesh(k, mapper, u, 2.35, 0.40)


def ringmesh(k, mapper, u, v, d, r=0.17, thick=0.028):
    n = 14
    a = np.arange(n) / n * TAU
    for i in range(n):
        p, q = a[i], a[(i + 1) % n]
        P = mapper(np.array([u + np.sin(p) * r]), np.array([v - r - np.cos(p) * r + 0.02]), np.array([d + 0.05]))[0]
        Q = mapper(np.array([u + np.sin(q) * r]), np.array([v - r - np.cos(q) * r + 0.02]), np.array([d + 0.05]))[0]
        k.beam(P, Q, thick * 2, tone=0.02)
    P = mapper(np.array([u]), np.array([v]), np.array([d - 0.1]))[0]
    Q = mapper(np.array([u]), np.array([v]), np.array([d + 0.09]))[0]
    k.beam(P, Q, 0.09, tone=0.02)


def parapet(k, mapper, u0=PIER_HALF + 0.1, u1=BAY_LEN - PIER_HALF - 0.1):
    rng = k.rng
    top = sum(COURSES)
    u = u0 - 0.25
    # A string course, then big coping stones that lean out a little.
    while u < u1 + 0.2:
        w = rng.uniform(1.1, 1.9)
        b = min(u + w, u1 + 0.25)
        if u1 + 0.25 - b < 0.5:
            b = u1 + 0.25
        stone_uvd(k, mapper, u + 0.008, b - 0.008, top, top + 0.2, -0.3, 0.12, 0.55 + rng.uniform(-0.15, 0.15), 0.04)
        u = b
        if u >= u1 + 0.24:
            break
    u = u0 - 0.1
    while True:
        w = rng.uniform(1.25, 2.1)
        b = min(u + w, u1 + 0.1)
        if u1 + 0.1 - b < 0.6:
            b = u1 + 0.1
        lift = rng.uniform(-0.03, 0.04)
        stone_uvd(k, mapper, u + 0.012, b - 0.012, top + 0.2, WALL_TOP + 0.06 + lift, -0.55, 0.27, 0.68 + rng.uniform(-0.14, 0.14), 0.075, 0.025,
                  growth=0.25 if rng.random() < 0.2 else 0.0)
        u = b
        if u >= u1 + 0.09:
            break


def arch_shape(mid, half, spring, base=0.0, n=20):
    a = np.linspace(0, np.pi, n)
    pts = [(mid + half, base)] + [(mid + np.cos(t) * half, spring + np.sin(t) * half) for t in a] + [(mid - half, base)]
    return Polygon(pts)


def arch_stones(k, mapper, mid, half, spring, base=0.0, band=0.5, count=11, proud=0.13, tone=0.62):
    """Voussoirs over an opening and quoins up its sides."""
    rng = k.rng
    cuts = np.linspace(0, np.pi, count + 1)
    for i in range(count):
        a0, a1 = cuts[i] + 0.012, cuts[i + 1] - 0.012
        key = i == count // 2
        out = half + band * (1.35 if key else rng.uniform(0.95, 1.08))
        inn = half - (0.05 if key else 0.0)
        pts = []
        for d in (-0.45, proud + (0.09 if key else rng.uniform(-0.02, 0.02))):
            for r in (inn, out):
                for a in (a0, a1):
                    pts.append((mid + np.cos(a) * r, spring + np.sin(a) * r, d))
        k.solid(np.array(pts), tone=float(np.clip(tone + rng.uniform(-0.16, 0.16) + (0.12 if key else 0), 0, 1)), chamfer=0.04, mapper=mapper, ink=False, merge=0.97)
    for side in (-1, 1):
        v = base
        j = 0
        while v < spring - 0.05:
            h = min(rng.uniform(0.45, 0.62), spring - v)
            if spring - v - h < 0.28:
                h = spring - v
            w = band * (1.45 if j % 2 else 0.98)
            a, b = mid + side * half, mid + side * (half + w)
            stone_uvd(k, mapper, min(a, b), max(a, b), v + 0.008, v + h - 0.008, -0.45, proud + rng.uniform(-0.02, 0.02),
                      tone + rng.uniform(-0.16, 0.16), 0.04, growth=0.25 if v < 0.7 else 0.0)
            v += h; j += 1
    return unary_union([arch_shape(mid, half + band * 0.9, spring, base - 0.2)])


def tunnel(k, mapper, mid, half, spring, base, deep, tone=0.1, stop=0.012):
    """The dark inside of an opening: side walls, vault and back."""
    shape = np.array(arch_shape(mid, half, spring, base).exterior.coords)[:-1]
    n = len(shape)
    for i in range(n):
        a, b = shape[i], shape[(i + 1) % n]
        q = mapper(np.array([a[0], b[0], b[0], a[0]]), np.array([a[1], b[1], b[1], a[1]]), np.array([-0.4, -0.4, -deep, -deep]))
        c = mapper(np.array([mid]), np.array([base + (spring - base) * 0.6]), np.array([-deep * 0.5]))[0]
        f = c - q.mean(0)
        col = np.zeros((2, 3, 4)); col[..., 0] = tone; col[..., 1] = 0.5; col[..., 3] = 0.1
        near, far = 0.12, stop
        col[0, :, 2] = [near, near, far]; col[1, :, 2] = [near, far, far]
        uv = np.array([[i * 0.3, 0], [i * 0.3 + 0.3, 0], [i * 0.3 + 0.3, deep], [i * 0.3, deep]])
        k.tri(np.stack([q[[0, 1, 2]], q[[0, 2, 3]]]), f, col, np.stack([uv[[0, 1, 2]], uv[[0, 2, 3]]]), np.array([0.6, 0.2]))
    from mapbox_earcut import triangulate_float64
    idx = triangulate_float64(shape, np.array([n], dtype=np.uint32)).reshape(-1, 3)
    w = mapper(shape[:, 0], shape[:, 1], np.full(n, -deep))
    f = mapper(shape[:, 0], shape[:, 1], np.full(n, 1.0)) - w
    k.tri(w[idx], f[idx[:, 0]], np.array([tone * 0.5, 0.5, stop, 0.0]), shape[idx], np.array([0.6, 0.2]))


KEEP_BAKE = 0.999  # COLOR.b below this before baking is multiplied in, not lost


def common(k, mapper, holes):
    wall_field(k, mapper, holes)
    backing(k, mapper, 0.0, BAY_LEN, 0.0, WALL_TOP - 0.1, -0.07, holes=None if holes is None else holes.buffer(-0.25))
    pier(k, mapper, 0.0)
    parapet(k, mapper)
    # Footing: a low worn step along the bottom, exactly on the edge of play.
    rng = k.rng
    u = PIER_HALF + 0.17
    end = BAY_LEN - PIER_HALF - 0.17
    while u < end - 0.05:
        b = min(u + rng.uniform(0.9, 1.7), end)
        if end - b < 0.45:
            b = end
        mid = (u + b) / 2
        if holes is None or not holes.buffer(-0.45).intersects(LineString([(u, 0.1), (b, 0.1)])):
            stone_uvd(k, mapper, u + 0.01, b - 0.01, -0.02, rng.uniform(0.2, 0.3), -0.05, rng.uniform(0.26, 0.38), 0.4 + rng.uniform(-0.15, 0.15), 0.06, 0.03, growth=0.45)
        u = b


def bay_plain(seed):
    k = Kit(seed); m = ring(WALL_FACE)
    common(k, m, None)
    # Two old drains, stained below.
    for u in (3.2, 6.45):
        k_hole(k, m, u, 3.35)
    return k


def k_hole(k, m, u, v, r=0.2):
    a = np.arange(12) / 12 * TAU
    pts = []
    for d in (-0.05, 0.10):
        for t in a:
            pts.append((u + np.cos(t) * (r + 0.13), v + np.sin(t) * (r + 0.13), d))
    k.solid(np.array(pts), tone=0.66, chamfer=0.035, mapper=m, ink=False, merge=0.995)
    n = 12
    w = m(u + np.cos(a) * r, v + np.sin(a) * r, np.full(n, 0.106))
    fan = np.stack([np.zeros(n - 2, int), np.arange(1, n - 1), np.arange(2, n)], 1)
    f = m(np.array([u]), np.array([v]), np.array([1.0]))[0] - w.mean(0)
    k.tri(w[fan], f, np.array([0.0, 0.5, 0.05, 0.0]), np.zeros((n - 2, 3, 2)), np.array([1.0, 0.1]))


def bay_gate(seed):
    k = Kit(seed); m = ring(WALL_FACE)
    mid, half, spring = BAY_LEN / 2, 1.55, 2.35
    holes = arch_stones(k, m, mid, half, spring, band=0.58, count=13, proud=0.16)
    common(k, m, holes)
    tunnel(k, m, mid, half, spring, 0.0, 3.2)
    # A grille of flat iron, let down.
    for i in range(9):
        u = mid + (i - 4) * 0.35
        top = spring + np.sqrt(max(half ** 2 - (u - mid) ** 2, 0.01))
        a = m(np.array([u]), np.array([0.05]), np.array([-0.3]))[0]; b = m(np.array([u]), np.array([top]), np.array([-0.3]))[0]
        k.beam(a, b, 0.075, 0.05, tone=0.02)
    for v in (0.35, 1.0, 1.65, 2.3, 2.95, 3.5):
        w = half if v < spring else np.sqrt(max(half ** 2 - (v - spring) ** 2, 0.01))
        a = m(np.array([mid - w]), np.array([v]), np.array([-0.27]))[0]; b = m(np.array([mid + w]), np.array([v]), np.array([-0.27]))[0]
        k.beam(a, b, 0.05, 0.085, tone=0.02)
    # Two steps up to it.
    stone_uvd(k, m, mid - 2.3, mid + 2.3, -0.02, 0.13, -0.5, 0.38, 0.6, 0.05, growth=0.1)
    return k


def bay_niche(seed):
    k = Kit(seed); m = ring(WALL_FACE)
    mid, half, spring = BAY_LEN / 2, 1.75, 2.3
    holes = arch_stones(k, m, mid, half, spring, band=0.5, count=13, proud=0.10)
    common(k, m, holes)
    inner = shp_box(-50, -5, 50, 20).difference(arch_shape(mid, half + 0.05, spring, -0.2))
    wall_field(k, m, inner, tone=0.4, recess=-0.36, u0=mid - half - 0.1, u1=mid + half + 0.1)
    backing(k, m, mid - half - 0.2, mid + half + 0.2, 0.0, spring + half + 0.1, -0.45, holes=inner)
    # A stone bench in it.
    for i in range(3):
        a = mid - half + 0.1 + i * (2 * half - 0.2) / 3
        stone_uvd(k, m, a + 0.01, a + (2 * half - 0.2) / 3 - 0.01, 0.0, 0.5, -0.4, 0.05, 0.6 + 0.08 * (i - 1), 0.05, growth=0.2)
    return k


def bay_sluice(seed):
    """Where water still finds its way in: an arched mouth and a long spout."""
    k = Kit(seed); m = ring(WALL_FACE)
    mid, half, spring, base = BAY_LEN / 2, 0.85, 3.05, 2.45
    holes = arch_stones(k, m, mid, half, spring, base=base, band=0.46, count=9, proud=0.15)
    holes = holes.union(shp_box(mid - 1.05, base - 0.55, mid + 1.05, base + 0.1))
    common(k, m, holes)
    tunnel(k, m, mid, half, spring, base, 2.2)
    # The lip the water leaves by, on two corbels.
    stone_uvd(k, m, mid - 1.12, mid + 1.12, base - 0.42, base, -0.45, 0.62, 0.66, 0.06, growth=0.35)
    for s in (-1, 1):
        stone_uvd(k, m, mid + s * 0.72 - 0.17, mid + s * 0.72 + 0.17, base - 0.95, base - 0.42, -0.1, 0.36, 0.5, 0.06, growth=0.5)
        stone_uvd(k, m, mid + s * 0.98 - 0.13, mid + s * 0.98 + 0.13, base - 0.02, base + 0.26, -0.3, 0.60, 0.6, 0.05, growth=0.3)
    return k


# --------------------------------------------------------------- stands ---
ROWS = 4
ROW_R0, ROW_DEEP, ROW_Y0, ROW_H = 19.05, 0.98, 4.95, 0.62
BACK_R = ROW_R0 + ROWS * ROW_DEEP


def stands(seed, ruined=False):
    k = Kit(seed)
    rng = k.rng
    m = ring(BACK_R)
    span = BAY * BACK_R
    # Benches: long curved stones, each row a step up.
    for row in range(ROWS + 1):
        r = ROW_R0 + row * ROW_DEEP
        mr = ring(r)
        length = BAY * r
        n = 5
        for i in range(n):
            a, b = length * i / n, length * (i + 1) / n
            y = ROW_Y0 + row * ROW_H
            if row == 0:
                y -= 0.02
            stone_uvd(k, mr, a + 0.01, b - 0.01, y - ROW_H, y, -ROW_DEEP, 0.0, 0.5 + rng.uniform(-0.13, 0.13), 0.05, 0.012)
    # The rear wall, five courses and a coping, with a pier at each end.
    base = ROW_Y0 + ROWS * ROW_H
    courses = [0.82, 0.74, 0.76]
    top = base + sum(courses)
    broken = None
    if ruined:
        t = np.linspace(0.6, span - 0.2, 14)
        y = top - 0.5 - 1.05 * np.sin((t - t[0]) / (t[-1] - t[0]) * np.pi) ** 0.7 + rng.uniform(-0.16, 0.16, 14)
        broken = Polygon([(t[0], top + 3)] + list(zip(t, y)) + [(t[-1], top + 3)])
    v = base
    for h in courses:
        u = -rng.uniform(0, 0.7)
        while u < span:
            b = u + rng.uniform(1.3, 2.5)
            a, e = max(u, 0.0), min(b, span)
            if e - a > 0.2:
                c = ((a + e) / 2, v + h / 2)
                if broken is None or not broken.contains(Point(c)):
                    stone_uvd(k, m, a + 0.01, e - 0.01, v + 0.008, v + h - 0.008, -0.6, rng.uniform(-0.03, 0.03), 0.5 + rng.uniform(-0.2, 0.2), 0.035, 0.012, growth=0.1)
            u = b
        v += h
    u = 0.5
    while u < span - 0.4:
        b = min(u + rng.uniform(1.2, 1.9), span - 0.4)
        if span - 0.4 - b < 0.6:
            b = span - 0.4
        if broken is None or not broken.contains(Point((u + b) / 2, top - 0.05)):
            stone_uvd(k, m, u + 0.012, b - 0.012, top, top + 0.36 + rng.uniform(-0.03, 0.03), -0.75, 0.14, 0.66 + rng.uniform(-0.12, 0.12), 0.06, 0.02)
        u = b
    stone_uvd(k, m, -0.62, 0.62, base, top + 0.1, -0.8, 0.3, 0.55, 0.05)
    stone_uvd(k, m, -0.76, 0.76, top + 0.1, top + 0.6, -0.95, 0.42, 0.68, 0.07)
    # Outer skin, so the ring is solid from outside and above.
    mo = ring(BACK_R + 0.62)
    n = 6
    for i in range(n):
        a, b = BAY * (BACK_R + 0.62) * i / n, BAY * (BACK_R + 0.62) * (i + 1) / n
        q = mo(np.array([a, b, b, a]), np.array([0, 0, base + 0.2, base + 0.2]), np.zeros(4))
        k.tri(np.stack([q[[0, 1, 2]], q[[0, 2, 3]]]), q.mean(0) * [1, 0, 1], np.array([0.45, 0.5, 1.0, 0.1]),
              np.array([[[a, 0], [b, 0], [b, base]], [[a, 0], [b, base], [a, base]]]), np.array([1.0, 0.4]))
    return k


# --------------------------------------------------------------- awning ---
def awning():
    """One bay of canvas: tied to the rear wall and to a pole at each front
    corner, hanging deep between them, with a loose hem along the front.
    UV2.x is how free the cloth is to move, UV2.y runs 0 at the front to 1 at
    the back."""
    k = Kit(5)
    cols, rows, hem = 40, 14, 3
    a0, a1 = BAY * 0.006, BAY * 0.994
    front_r, back_r = 18.62, BACK_R - 0.05
    front_y, back_y = 8.78, 9.72
    total = rows + hem
    P = np.zeros((total + 1, cols + 1, 3)); W = np.zeros((total + 1, cols + 1)); UV = np.zeros((total + 1, cols + 1, 2))
    def spot(t, s):
        a = a0 + (a1 - a0) * s
        hang = 4 * s * (1 - s)
        r = front_r + (back_r - front_r) * t + (1 - t) * 0.45 * hang
        sag = 1.12 * hang ** 0.8 * (1 - t) ** 0.7 + 0.46 * np.sin(np.pi * t) * hang ** 0.6 + 0.12 * np.sin(np.pi * t)
        y = front_y + (back_y - front_y) * t - sag
        # Folds: pulled tight and deep at the poles, fanning out and fading.
        for dist, flip in ((s, 1.0), (1 - s, -1.0)):
            far = np.hypot(dist * 8.5, t * 4.0)
            turn = np.arctan2(t * 4.0 + 0.05, dist * 8.5 + 0.05)
            y += 0.13 * np.sin(turn * 13.0 + flip) * np.exp(-0.42 * far) * min(far * 1.6, 1.0)
        return a, r, y, hang
    for i in range(total + 1):
        for j in range(cols + 1):
            s = j / cols
            t = max(i - hem, 0) / rows
            a, r, y, hang = spot(t, s)
            free = hang * (1 - t * 0.75)
            v = t * 4.2
            if i < hem:  # the hem hangs straight down, uneven along its foot
                d = (hem - i) / hem
                y -= d * (0.30 + 0.07 * np.sin(s * 31.0) + 0.05 * np.sin(s * 13.0 + 1.0)) * min(1.0, hang * 6.0 + 0.25)
                r -= 0.03 * np.sin(s * 47.0) * d
                v = -d * 0.35
                free = min(1.0, free + 0.15 * d)
            P[i, j] = (np.sin(a) * r, y, np.cos(a) * r)
            W[i, j] = free
            UV[i, j] = (s * 9.0, v)
    # The canvas faces up; the hem below it faces the floor's middle.
    N = np.cross(np.gradient(P[hem:], axis=0), np.gradient(P[hem:], axis=1))
    N /= np.linalg.norm(N, axis=2)[..., None]
    N[N[..., 1] < 0] *= -1
    round_ = np.linspace(a0, a1, cols + 1)
    inward = np.stack([-np.sin(round_), np.zeros(cols + 1), -np.cos(round_)], -1)
    N = np.concatenate([np.repeat(inward[None], hem, 0), N])
    tris, nor, uv, uv2, facing = [], [], [], [], []
    for i in range(total):
        for j in range(cols):
            for tri in (((i, j), (i, j + 1), (i + 1, j + 1)), ((i, j), (i + 1, j + 1), (i + 1, j))):
                facing.append(inward[j] if i < hem else (0.0, 1.0, 0.0))
                tris.append([P[c] for c in tri]); nor.append([inward[c[1]] if i < hem else N[c] for c in tri]); uv.append([UV[c] for c in tri])
                uv2.append([(W[c], c[0] / total) for c in tri])
    k.tri(np.array(tris), np.array(facing), np.array([0.5, 0.5, 1.0, 0.0]), np.array(uv), np.array(uv2), normals=np.array(nor))
    return k


def awning_pole():
    """One pole, standing on a pier cap at angle 0 and leaning out over the
    floor, with its lashings and the rope that holds it back."""
    k = Kit(6)
    foot = np.array([0.0, 6.1, 18.95])
    head = np.array([0.0, 9.12, 18.56])
    k.beam(foot, head, 0.27, tone=0.5, taper=0.82, chamfer=0.05)
    way = (head - foot) / np.linalg.norm(head - foot)
    for t, w in ((0.06, 0.36), (0.88, 0.31), (0.92, 0.33)):
        p = foot + (head - foot) * t
        k.beam(p - way * 0.05, p + way * 0.05, w, tone=0.95, up=(1, 0, 0), chamfer=0.03)
    k.beam(head - way * 0.25, np.array([0.0, 9.9, BACK_R]), 0.045, tone=0.95)
    for s in (-1, 1):
        k.beam(head - way * 0.3, np.array([s * 1.0, 6.1, 19.3]), 0.035, tone=0.95)
    return k


# ---------------------------------------------------------------- cover ---
def cover_pillar(seed, style):
    """4 m tall, 0.75 m radius. Drums on a square foot; the tops differ."""
    k = Kit(seed)
    rng = k.rng
    R, H = 0.75, 4.0
    turn = rng.random() * 0.6
    def turned_box(half, y0, y1, tone, ch=0.05):
        c, s = np.cos(turn), np.sin(turn)
        pts = []
        for y in (y0, y1):
            for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                px, pz = x * half + rng.uniform(-0.02, 0.02), z * half + rng.uniform(-0.02, 0.02)
                pts.append((px * c - pz * s, y, px * s + pz * c))
        k.solid(np.array(pts), tone=tone, chamfer=ch, light=(-0.6, 0.7, 0.2), merge=0.97)
    turned_box(0.93, 0.0, 0.24, 0.5, 0.06)
    k.lathe([(0.60, 0.24), (0.86, 0.24), (0.90, 0.31), (0.86, 0.39), (0.78, 0.43), (0.72, 0.43)], 22, 0.62)
    y, i = 0.43, 0
    top = H - (0.62 if style == 0 else 0.0)
    drums = 4
    each = (top - y) / drums
    for i in range(drums):
        r0, r1 = R - 0.02 - 0.022 * i, R - 0.042 - 0.022 * i
        h = each
        last = i == drums - 1 and style != 0
        n = 16
        ang = np.arange(n) / n * TAU + rng.random()
        shift = rng.uniform(-0.022, 0.022, 2)
        pts = []
        for a in ang:
            pts.append((np.sin(a) * r0 + shift[0], y + 0.012, np.cos(a) * r0 + shift[1]))
            t = y + h - 0.012
            if last:  # snapped off at a slant
                t = y + h * 0.62 + np.sin(a + style) * 0.52 * h + rng.uniform(-0.07, 0.07)
            pts.append((np.sin(a) * r1 + shift[0], t, np.cos(a) * r1 + shift[1]))
        k.solid(np.array(pts), tone=0.55 + rng.uniform(-0.16, 0.16), chamfer=0.045, merge=0.996 if not last else 0.97, light=(-0.6, 0.7, 0.2))
        y += h
    if style == 0:
        k.lathe([(0.55, top), (0.70, top), (0.74, top + 0.07), (0.70, top + 0.13), (0.74, top + 0.18), (0.9, top + 0.36), (0.6, top + 0.36)], 22, 0.62)
        turned_box(0.90, top + 0.36, H, 0.7, 0.06)
    for j in range(4):
        a = 0.6 + j * 1.7 + rng.random()
        s = rng.uniform(0.09, 0.2)
        chunk(k, (np.sin(a) * (1.06 + s * 0.3), 0.0, np.cos(a) * (1.06 + s * 0.3)), s, 0.5)
    return k


def chunk(k, at, size, tone, squash=0.75, points=11, chamfer=None, growth=0.0, ink=True):
    """A broken lump: hull of a few points on a squashed ball."""
    rng = k.rng
    p = rng.normal(size=(points, 3)); p /= np.linalg.norm(p, axis=1)[:, None]
    p *= rng.uniform(0.85, 1.08, (points, 1)) * size
    p[:, 1] *= squash
    low = p[:, 1].min()
    p[:, 1] -= low + 0.18 * size
    p[:, 1] = np.maximum(p[:, 1], -0.02)
    k.solid(p + np.asarray(at), tone=float(np.clip(tone + rng.uniform(-0.12, 0.12), 0, 1)), chamfer=chamfer or size * 0.09, merge=0.94,
            light=(-0.6, 0.7, 0.2), growth=growth, ink=ink)


def cover_wall(seed, state):
    """4 m by 0.8 m by 1.2 m: rough courses, a timber along the top."""
    k = Kit(seed)
    rng = k.rng
    hx, hz, H = 2.0, 0.4, 1.2
    courses = [0.36, 0.33, 0.35]
    y = 0.0
    for row, h in enumerate(courses):
        x = -hx + (0.0 if row % 2 == 0 else 0.0)
        while x < hx - 0.01:
            w = rng.uniform(0.42, 0.86)
            if row % 2 and x == -hx:
                w *= 0.6
            b = min(x + w, hx)
            if hx - b < 0.26:
                b = hx
            mid = (x + b) / 2
            gone = False
            slip = 0.0
            if state == "cracked":
                dip = 1.0 - abs(mid - 0.25) / 1.25
                gone = (row == 2 and dip > 0.12) or (row == 1 and dip > 0.72)
                slip = 0.05 * max(0, dip)
            if not gone:
                two = rng.random() < 0.35 and row < 2
                zs = [(-hz, hz)] if not two else [(-hz, 0.02), (0.03, hz)]
                for z0, z1 in zs:
                    o = rng.uniform(-0.025, 0.025) + rng.uniform(-slip, slip)
                    k.box((x + 0.012, y + 0.006, z0 + o), (b - 0.012, y + h - 0.006, z1 + o), jitter=0.02 + slip * 0.5,
                          tone=float(np.clip(0.5 + rng.uniform(-0.24, 0.24), 0, 1)), chamfer=0.045, light=(-0.5, 0.75, 0.3), growth=0.25 if row == 0 else 0.0)
            x = b
        y += h
    if state == "cracked":
        for j in range(5):
            chunk(k, (rng.uniform(-0.9, 1.3), 0.0, (0.55 + rng.random() * 0.25) * (1 if j % 2 else -1)), rng.uniform(0.12, 0.22), 0.5)
    return k


def wall_timber(state):
    k = Kit(77)
    y = 1.04
    if state == "whole":
        k.beam((-2.14, y + 0.08, -0.14), (2.1, y + 0.085, -0.12), 0.3, 0.16, tone=0.5, ink=True, chamfer=0.025)
        k.beam((-2.05, y + 0.075, 0.19), (2.16, y + 0.08, 0.17), 0.29, 0.15, tone=0.62, ink=True, chamfer=0.025)
    else:
        k.beam((-2.14, y + 0.08, -0.14), (-0.72, y + 0.02, -0.12), 0.3, 0.16, tone=0.5, ink=True, chamfer=0.025)
        k.beam((-2.05, y + 0.075, 0.19), (-0.4, y - 0.1, 0.22), 0.29, 0.15, tone=0.62, ink=True, chamfer=0.025)
        k.beam((0.2, 0.52, -0.5), (1.95, y + 0.05, -0.05), 0.3, 0.16, tone=0.45, ink=True, chamfer=0.025)
    return k


def wall_cloth():
    """A cloth thrown over the timber, longer in front."""
    k = Kit(78)
    cols, rows = 10, 16
    prof = [(-0.47, 0.52), (-0.46, 0.8), (-0.43, 1.08), (-0.33, 1.235), (-0.1, 1.245), (0.12, 1.235), (0.36, 1.225), (0.47, 1.1), (0.51, 0.75), (0.53, 0.38), (0.54, 0.12)]
    prof = np.array(prof)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(prof, axis=0), axis=1))])
    ts = np.linspace(0, s[-1], rows + 1)
    P = np.zeros((rows + 1, cols + 1, 3)); U = np.zeros((rows + 1, cols + 1, 2)); W = np.zeros((rows + 1, cols + 1))
    for i, t in enumerate(ts):
        z, y = np.interp(t, s, prof[:, 0]), np.interp(t, s, prof[:, 1])
        free = max(0.0, (1.1 - y)) / 1.0
        for j in range(cols + 1):
            x = (j / cols - 0.5) * (1.02 - 0.05 * free)
            fold = np.sin(j / cols * TAU * 2.0 + 0.6) * 0.05 * free
            hem = 0.05 * np.sin(j / cols * TAU + 1.0) * (1 if i in (0, rows) else 0)
            P[i, j] = (x + 0.85, y + hem, z + np.sign(z) * abs(fold) + fold * 0.3)
            U[i, j] = (j / cols, t / s[-1]); W[i, j] = free
    tris, uv, uv2 = [], [], []
    for i in range(rows):
        for j in range(cols):
            for tri in (((i, j), (i, j + 1), (i + 1, j + 1)), ((i, j), (i + 1, j + 1), (i + 1, j))):
                tris.append([P[c] for c in tri]); uv.append([U[c] for c in tri]); uv2.append([(W[c], 0.5) for c in tri])
    dj = np.gradient(P, axis=1); di = np.gradient(P, axis=0)
    N = np.cross(dj, di); N /= np.linalg.norm(N, axis=2)[..., None]
    centre = np.array([0.85, 0.7, 0.0])
    flip = ((P - centre) * N).sum(2) < 0
    N[flip] *= -1
    nor = []
    for i in range(rows):
        for j in range(cols):
            for tri in (((i, j), (i, j + 1), (i + 1, j + 1)), ((i, j), (i + 1, j + 1), (i + 1, j))):
                nor.append([N[c] for c in tri])
    tris = np.array(tris)
    k.tri(tris, tris.mean(1) - centre, np.array([0.5, 0.5, 1.0, 0.0]), np.array(uv), np.array(uv2), normals=np.array(nor))
    idx = np.arange((rows + 1) * (cols + 1)).reshape(rows + 1, cols + 1)
    f = np.concatenate([np.stack([idx[:-1, :-1], idx[:-1, 1:], idx[1:, 1:]], -1).reshape(-1, 3), np.stack([idx[:-1, :-1], idx[1:, 1:], idx[1:, :-1]], -1).reshape(-1, 3)])
    v = P.reshape(-1, 3)
    n = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    bad = ((v[f].mean(1) - centre) * n).sum(1) < 0
    f[bad] = f[bad][:, ::-1]
    k.lines.append((v, f, "sheet"))
    return k


def rubble(seed, half_x, half_z, count, size):
    """What is left: low enough to walk over."""
    k = Kit(seed)
    rng = k.rng
    for i in range(count):
        s = size * rng.uniform(0.45, 1.0)
        chunk(k, (rng.uniform(-half_x, half_x), 0.0, rng.uniform(-half_z, half_z)), s, 0.5, squash=0.55)
    return k


def cover_boulder(seed, state):
    """0.95 m radius, 1.8 m tall."""
    k = Kit(seed)
    rng = k.rng
    n = 46
    i = np.arange(n) + 0.5
    ph = np.arccos(1 - 2 * i / n); th = np.pi * (1 + 5 ** 0.5) * i
    p = np.stack([np.cos(th) * np.sin(ph), np.cos(ph), np.sin(th) * np.sin(ph)], 1)
    p += rng.normal(scale=0.10, size=p.shape)
    p *= rng.uniform(0.90, 1.1, (n, 1))
    p = p * [1.04, 1.02, 1.04] + [0, 0.84, 0]
    p[:, 1] = np.clip(p[:, 1], -0.05, 1.84)
    def rock(q, tone):
        k.solid(q, tone=tone, chamfer=0.05, merge=0.93, light=(-0.6, 0.7, 0.2), growth=0.04, vary=0.15)
    if state == "whole":
        rock(p, 0.5)
        spots = [(1.02, 0.55, 0.3), (-0.98, 0.8, 0.22), (0.35, -1.08, 0.2), (-0.7, -0.95, 0.14)]
    else:
        for side in (-1, 1):
            q = p.copy()
            keep = q[:, 0] * side > -0.1
            q = q[keep]
            cut = np.array([[0.05 * side, y, z] for y, z in ((0.0, -0.75), (0.0, 0.75), (1.0, -0.85), (1.0, 0.8), (1.65, -0.25), (1.68, 0.3))])
            q = np.concatenate([q, cut + rng.normal(scale=0.04, size=cut.shape)])
            lean = -side * 0.13
            c, s = np.cos(lean), np.sin(lean)
            x, y = q[:, 0] + side * 0.05, q[:, 1]
            q = np.stack([x * c - y * s, x * s + y * c, q[:, 2]], 1)
            q[:, 1] = np.maximum(q[:, 1], -0.05)
            rock(q, 0.45)
        spots = [(1.05, 0.55, 0.3), (-1.0, 0.85, 0.25), (0.1, 1.1, 0.26), (0.0, -1.1, 0.24), (-0.7, -0.95, 0.16)]
    for x, z, s in spots:
        chunk(k, (x, 0.0, z), s, 0.55)
    return k


def cover_brazier():
    """0.9 m radius, 1.3 m tall: a turned stone bowl on a stepped foot."""
    k = Kit(3)
    k.lathe([(0.3, 0.0), (0.88, 0.0), (0.9, 0.05), (0.88, 0.16), (0.78, 0.2), (0.62, 0.2)], 26, 0.5, wobble=0.012)
    k.lathe([(0.3, 0.2), (0.70, 0.2), (0.71, 0.27), (0.66, 0.33), (0.50, 0.44), (0.42, 0.58), (0.45, 0.68), (0.54, 0.73), (0.55, 0.79), (0.40, 0.79)], 26, 0.6, wobble=0.008)
    k.lathe([(0.35, 0.76), (0.52, 0.76), (0.72, 0.84), (0.86, 0.98), (0.91, 1.10), (0.95, 1.12), (0.97, 1.22), (0.93, 1.29), (0.80, 1.28), (0.74, 1.18), (0.58, 1.08), (0.0, 1.05)], 26, 0.62, wobble=0.012)
    return k


def brazier_coals():
    k = Kit(4)
    rng = k.rng
    for i in range(26):
        a, r = rng.random() * TAU, np.sqrt(rng.random()) * 0.58
        chunk(k, (np.sin(a) * r, 1.06 + rng.random() * 0.08, np.cos(a) * r), rng.uniform(0.09, 0.17), rng.random(), ink=False)
    return k


# --------------------------------------------------------- foot of wall ---
def scatter():
    """Fallen stones and grass on the strip nobody can stand on. Grass is
    flat blades: UV2.x is how far up the blade, UV2.y its own number."""
    k = Kit(21)
    rng = k.rng
    g = Kit(22)
    for i in range(46):
        a = rng.random() * TAU
        if min(abs((a / BAY - round(a / BAY)) * BAY), 9) < 0.055:
            continue
        near_gate = min(abs(np.sin((a - np.pi / 12 * 0) / 1)), 1)
        for j in range(rng.integers(1, 4)):
            r = rng.uniform(17.72, 17.98)
            b = a + rng.uniform(-0.05, 0.05)
            if abs(np.sin(b)) < 0.12:  # keep the two gates clear
                continue
            chunk(k, (np.sin(b) * r, 0.0, np.cos(b) * r), rng.uniform(0.07, 0.26), 0.48, squash=0.8, growth=0.2, ink=False)
    for i in range(230):
        a = rng.random() * TAU
        r = rng.choice([rng.uniform(17.62, 18.0), rng.uniform(17.3, 17.95)])
        if abs(np.sin(a)) < 0.1:
            continue
        tuft(g, np.array([np.sin(a) * r, -0.02, np.cos(a) * r]), rng.uniform(0.14, 0.34), rng.integers(5, 10))
    return k, g


def tuft(g, at, height, blades):
    rng = g.rng
    ident = rng.random()
    for b in range(blades):
        a = rng.random() * TAU
        lean = rng.uniform(0.15, 0.7) * height
        h = height * rng.uniform(0.6, 1.1)
        w = rng.uniform(0.018, 0.034)
        root = at + np.array([np.sin(a), 0, np.cos(a)]) * rng.uniform(0, 0.06)
        side = np.array([np.cos(a), 0, -np.sin(a)]) * w
        mid = root + np.array([np.sin(a) * lean * 0.4, h * 0.6, np.cos(a) * lean * 0.4])
        tip = root + np.array([np.sin(a) * lean, h, np.cos(a) * lean])
        tone = rng.uniform(0.3, 0.8)
        tris = np.array([[root - side, root + side, mid + side * 0.8], [root - side, mid + side * 0.8, mid - side * 0.8], [mid - side * 0.8, mid + side * 0.8, tip]])
        e = np.array([[[0, ident], [0, ident], [0.6, ident]], [[0, ident], [0.6, ident], [0.6, ident]], [[0.6, ident], [0.6, ident], [1, ident]]])
        g.tri(tris, np.array([0.0, 1.0, 0.0]), np.array([tone, 0.5, 1.0, 0.0]), np.zeros((3, 3, 2)), e, normals=np.broadcast_to([0.0, 1.0, 0.0], (3, 3, 3)))


# -------------------------------------------------------------- skyline ---
def quad_box(k, lo, hi, tone, turn=0.0, at=(0, 0, 0), chamfer=0.0):
    lo, hi = np.asarray(lo, float), np.asarray(hi, float)
    c = np.array([[x, y, z] for x in (0, 1) for y in (0, 1) for z in (0, 1)], float)
    p = lo + c * (hi - lo)
    cs, sn = np.cos(turn), np.sin(turn)
    p = np.stack([p[:, 0] * cs + p[:, 2] * sn, p[:, 1], -p[:, 0] * sn + p[:, 2] * cs], 1) + np.asarray(at)
    k.solid(p, tone=tone, chamfer=chamfer or 0.04, ink=False, merge=0.99, rim=0.5)


def aqueduct():
    """A timber trestle carrying a flume, on a long curve behind the rim."""
    k = Kit(31)
    r, y = 44.0, 17.2
    a0, a1 = np.radians(104), np.radians(196)
    n = 17
    ang = np.linspace(a0, a1, n)
    def at(a, h, out=0.0):
        return np.array([np.sin(a) * (r + out), h, np.cos(a) * (r + out)])
    for i, a in enumerate(ang):
        for out in (-1.3, 1.3):
            k.beam(at(a, 0, out * 2.3), at(a, y - 1.0, out), 0.62, tone=0.45 + 0.1 * (i % 2))
        for h, w in ((y - 1.0, 1.7), (y - 5.2, 2.2), (y - 9.6, 2.6)):
            k.beam(at(a, h, -w), at(a, h, w), 0.5, tone=0.5)
        k.beam(at(a, y - 5.2, -2.1), at(a, y - 1.0, 1.5), 0.3, tone=0.4)
        k.beam(at(a, y - 5.2, 2.1), at(a, y - 1.0, -1.5), 0.3, tone=0.4)
        if i < n - 1:
            b = ang[i + 1]
            for out in (-1.5, 1.5):
                k.beam(at(a, y - 0.6, out), at(b, y - 0.6, out), 0.45, 0.6, tone=0.5)
            k.beam(at(a, y + 0.7, -1.55), at(b, y + 0.7, -1.55), 0.18, 1.7, tone=0.62)
            k.beam(at(a, y + 0.7, 1.55), at(b, y + 0.7, 1.55), 0.18, 1.7, tone=0.62)
            k.beam(at(a, y + 1.6, -1.6), at(b, y + 1.6, -1.6), 0.34, 0.2, tone=0.72)
            k.beam(at(a, y - 5.2, -1.7), at(b, y - 5.2, -1.7), 0.32, tone=0.45)
            k.beam(at(a, y - 5.0, -1.6), at(b, y - 1.0, -1.5), 0.26, tone=0.42)
            k.beam(at(a, y - 0.1, 0.0), at(b, y - 0.1, 0.0), 2.9, 0.2, tone=0.35)
    return k


def wind_tower():
    """Stone below, a braced timber head above; the sails are their own mesh."""
    k = Kit(32)
    prof = [(3.6, 0), (3.3, 6), (2.9, 11), (2.6, 14.5), (2.9, 14.6), (2.9, 15.1), (2.2, 15.1)]
    k.lathe(prof, 12, 0.6, ink=False, smooth=False)
    for i in range(8):
        a = i / 8 * TAU
        k.beam((np.sin(a) * 2.3, 15.0, np.cos(a) * 2.3), (np.sin(a) * 2.0, 19.0, np.cos(a) * 2.0), 0.4, tone=0.25)
    k.lathe([(1.9, 15.1), (1.8, 19.0)], 8, 0.42, ink=False, smooth=False)
    k.lathe([(2.9, 18.8), (1.6, 20.4), (0.15, 22.2)], 8, 0.3, ink=False, smooth=False)
    for i in range(3):
        a = 0.5 + i * 2.1
        quad_box(k, (-0.5, 0, -0.2), (0.5, 1.5, 0.35), 0.05, a, (np.sin(a) * 3.0, 6.5 + i * 2.2, np.cos(a) * 3.0))
    s = Kit(33)
    for i in range(6):
        a = i / 6 * TAU
        d = np.array([np.sin(a), np.cos(a), 0]); t = np.array([np.cos(a), -np.sin(a), 0])
        s.beam((0, 0, 0), d * 5.6, 0.22, tone=0.25, up=(0, 0, 1))
        for q in range(6):
            p = d * (1.7 + q * 0.75)
            s.beam(p, p + t * 1.45, 0.1, tone=0.3, up=(0, 0, 1))
        c0, c1 = d * 1.6, d * 5.5
        v = np.array([[c0 + t * 0.12, c0 + t * 1.3, c1 + t * 1.5], [c0 + t * 0.12, c1 + t * 1.5, c1 + t * 0.12]]) + [0, 0, 0.06]
        s.tri(v, np.array([0, 0, 1.0]), np.array([0.95, 0.5, 1, 0]), np.array([[[0, 0], [1, 0], [1, 3]], [[0, 0], [1, 3], [0, 3]]]), np.array([1.0, i / 6]))
        s.tri(v - [0, 0, 0.02], np.array([0, 0, -1.0]), np.array([0.85, 0.5, 1, 0]), np.array([[[0, 0], [1, 0], [1, 3]], [[0, 0], [1, 3], [0, 3]]]), np.array([1.0, i / 6]))
    s.lathe([(0.0, -0.4), (0.45, -0.4), (0.45, 0.4), (0.0, 0.4)], 8, 0.2, ink=False, smooth=False)
    return k, s


def kiln():
    k = Kit(34)
    k.lathe([(5.2, 0), (5.3, 5), (5.0, 9.5), (4.2, 12.5), (2.7, 15.2), (1.75, 17.6), (1.55, 21.0), (1.9, 21.1), (1.9, 21.8), (1.4, 21.8), (1.2, 21.2)], 18, 0.5, ink=False)
    for y, r in ((9.4, 5.08), (12.4, 4.3), (17.5, 1.86)):
        k.lathe([(r - 0.1, y), (r + 0.12, y), (r + 0.12, y + 0.35), (r - 0.1, y + 0.35)], 18, 0.75, ink=False, smooth=False)
    for i in range(6):
        a = i / 6 * TAU
        quad_box(k, (-0.5, 0, -0.4), (0.5, 1.1, 0.2), 0.02, a, (np.sin(a) * 4.8, 10.0, np.cos(a) * 4.8))
    return k


def town(seed, count, spread, base):
    """Stepped terraces of plain houses. Walls and roofs are separate meshes
    so each keeps its own paint."""
    k, roof = Kit(seed), Kit(seed + 1)
    rng = k.rng
    for step in range(3):
        quad_box(k, (-spread / 2 - 3 + step * 2, 0, step * 6.0), (spread / 2 + 3 - step * 2, base + step * 3.2, step * 6.0 + 9), 0.42 + step * 0.05, chamfer=0.25)
    for i in range(count):
        step = i % 3
        x = (i / (count - 1) - 0.5) * (spread - step * 4) + rng.uniform(-1, 1)
        w, d, h = rng.uniform(3.4, 5.6), rng.uniform(3.5, 4.8), rng.uniform(3.0, 5.4)
        y, z = base + step * 3.2, step * 6.0 + 2.6
        turn = rng.uniform(-0.25, 0.25)
        quad_box(k, (-w / 2, 0, -d / 2), (w / 2, h, d / 2), rng.uniform(0.62, 0.95), turn, (x, y, z), 0.08)
        for q in range(rng.integers(1, 4)):
            wx = rng.uniform(-w * 0.34, w * 0.34); wy = rng.uniform(0.8, h - 1.4)
            quad_box(k, (wx - 0.3, wy, -d / 2 - 0.04), (wx + 0.3, wy + 0.85, -d / 2 + 0.1), 0.05, turn, (x, y, z))
        o = 0.45
        cs, sn = np.cos(turn), np.sin(turn)
        if rng.random() < 0.7:
            p = np.array([[-w / 2 - o, 0, -d / 2 - o], [w / 2 + o, 0, -d / 2 - o], [w / 2 + o, 0, d / 2 + o], [-w / 2 - o, 0, d / 2 + o],
                          [-w / 2 - o * 0.6, 1.7, 0], [w / 2 + o * 0.6, 1.7, 0], [-w / 2 - o, -0.22, -d / 2 - o], [w / 2 + o, -0.22, -d / 2 - o], [w / 2 + o, -0.22, d / 2 + o], [-w / 2 - o, -0.22, d / 2 + o]])
        else:
            p = np.array([[a, b, c] for a in (-w / 2 - 0.15, w / 2 + 0.15) for b in (-0.05, 0.35) for c in (-d / 2 - 0.15, d / 2 + 0.15)])
        p = np.stack([p[:, 0] * cs + p[:, 2] * sn, p[:, 1], -p[:, 0] * sn + p[:, 2] * cs], 1) + [x, y + h, z]
        roof.solid(p, tone=rng.uniform(0.25, 0.8), chamfer=0.05, ink=False, merge=0.985, rim=0.4)
    return k, roof


def tree(seed):
    """A round crown built from many small clumps, wide and low."""
    k = Kit(seed)
    rng = k.rng
    k.lathe([(0.32, 0.0), (0.24, 2.6)], 7, 0.0, ink=False)
    n = 40
    for i in range(n):
        y = 1 - 1.35 * (i + 0.5) / n
        a = i * 2.39996
        r = np.sqrt(max(1 - y * y, 0))
        c = np.array([np.cos(a) * r * 2.5, 3.5 + y * 1.5, np.sin(a) * r * 2.5]) * rng.uniform(0.88, 1.08)
        first = len(k.soup)
        chunk(k, c, rng.uniform(0.55, 0.95), 0.2 + 0.55 * (y * 0.5 + 0.5), squash=0.85, points=22, chamfer=0.09, ink=False)
        # Leaves have no facets: light each clump as one soft ball, leaning
        # towards the shape of the whole crown.
        for d in k.soup[first:]:
            n1 = d[:, :3] - (c + [0, 0.3, 0]); n1 /= np.maximum(np.linalg.norm(n1, axis=1), 1e-6)[:, None]
            n2 = d[:, :3] - [0, 3.2, 0]; n2 /= np.maximum(np.linalg.norm(n2, axis=1), 1e-6)[:, None]
            m = n1 + n2 * 0.8
            d[:, 3:6] = m / np.maximum(np.linalg.norm(m, axis=1), 1e-6)[:, None]
            d[:, 7] = 0.5; d[:, 12] = 1.0
    return k


# ---------------------------------------------------------------- crowd ---
def person(kind):
    """A figure cut down to its outline: it is only ever a shape in the
    stands. COLOR.g marks the arms, which the shader swings from the
    shoulder at (+-0.24, 1.30)."""
    k = Kit(50 + kind)
    s = 9
    ang = np.arange(s) / s * TAU
    body = [(0.27, 0.0, 0.19), (0.29, 0.5, 0.2), (0.24, 0.85, 0.17), (0.27, 1.15, 0.18), (0.23, 1.33, 0.15), (0.09, 1.42, 0.09)]
    if kind == 1:
        body = [(0.36, 0.0, 0.26), (0.33, 0.6, 0.24), (0.28, 1.0, 0.2), (0.27, 1.2, 0.19), (0.24, 1.34, 0.17), (0.12, 1.44, 0.12)]
    def loft(rings, g, tone):
        R = [np.stack([np.cos(ang) * a + (o if isinstance(o, float) else 0), np.full(s, y), np.sin(ang) * b], 1) for a, y, b, o in rings]
        nx = np.roll(np.arange(s), -1)
        for i in range(len(R) - 1):
            a, b = R[i], R[i + 1]
            t = np.concatenate([np.stack([a, a[nx], b[nx]], 1), np.stack([a, b[nx], b], 1)])
            c = np.concatenate([a, b]).mean(0)
            k.tri(t, t.mean(1) - c + 1e-4, np.array([tone, g, 1.0, 0.0]), np.zeros((len(t), 3, 2)), np.array([1.0, 0.5]))
        c = R[-1]
        fan = np.stack([np.zeros(s - 2, int), np.arange(1, s - 1), np.arange(2, s)], 1)
        k.tri(c[fan], np.array([0, 1.0, 0]), np.array([tone, g, 1.0, 0.0]), np.zeros((s - 2, 3, 2)), np.array([1.0, 0.5]))
    loft([(a, y, b, 0.0) for a, y, b in body], 0.0, 0.4)
    if kind == 0:
        head = [(0.07, 1.38), (0.115, 1.45), (0.135, 1.55), (0.125, 1.65), (0.07, 1.72)]
    elif kind == 1:  # hood
        head = [(0.17, 1.34), (0.17, 1.45), (0.165, 1.58), (0.13, 1.7), (0.04, 1.8)]
    else:  # wide straw hat
        head = [(0.07, 1.38), (0.12, 1.45), (0.13, 1.58), (0.33, 1.585), (0.3, 1.62), (0.13, 1.70), (0.05, 1.76)]
    loft([(r, y, r * 1.05, 0.0) for r, y in head], 0.0, 0.75)
    for side in (-1.0, 1.0):
        for a, b, r in (((0.24, 1.30, 0.0), (0.33, 0.98, 0.04), 0.06), ((0.33, 0.98, 0.04), (0.27, 0.72, 0.16), 0.05)):
            p, q = np.array(a) * [side, 1, 1], np.array(b) * [side, 1, 1]
            before = len(k.soup)
            k.beam(p, q, r * 2, tone=0.45)
            for d in k.soup[before:]:
                d[:, 7] = 1.0
    return k


# ---------------------------------------------------------------- write ---
def main():
    out = Glb()
    ground = np.array([[[-60, 0, -60], [60, 0, 60], [60, 0, -60]], [[-60, 0, -60], [-60, 0, 60], [60, 0, 60]]], float)
    print("floor"); d = floor(); d[:, 8] = 1.0; out.add("Floor", d)
    bays = {"BayPlain": bay_plain(101), "BayPlainB": bay_plain(105), "BayGate": bay_gate(102), "BayNiche": bay_niche(103), "BaySluice": bay_sluice(104)}
    seats = {"Stands": stands(110), "StandsRuined": stands(111, True)}
    for name, k in bays.items():
        print(name)
        d = k.arrays(); held = d[:, 8].copy()
        next_pier = Kit(9); pier(next_pier, ring(WALL_FACE), BAY_LEN)
        bake_open_sky(d, np.concatenate([ground.reshape(-1, 3), next_pier.arrays()[:, :3]]))
        d[:, 8] = np.where(held < KEEP_BAKE, held, d[:, 8])
        out.add(name, d)
    for name, k in seats.items():
        print(name); out.add(name, bake_open_sky(k.arrays()))
    out.add("Awning", awning().arrays())
    out.add("AwningPole", awning_pole().arrays())

    def cover(name, k):
        d = k.arrays()
        bake_open_sky(d, ground.reshape(-1, 3), reach=1.2)
        out.add(name, d)
        out.add_line(name + "Line", *k.line_arrays())
    for i in range(3):
        cover("Pillar%d" % i, cover_pillar(200 + i, i))
        cover("Boulder%d" % i, cover_boulder(220 + i, "whole"))
        cover("BoulderCracked%d" % i, cover_boulder(220 + i, "cracked"))
    for i in range(3):
        cover("LowWall%d" % i, cover_wall(240 + i, "whole"))
        cover("LowWallCracked%d" % i, cover_wall(240 + i, "cracked"))
    cover("WallTimber", wall_timber("whole")); cover("WallTimberCracked", wall_timber("cracked"))
    c = wall_cloth(); out.add("WallCloth", c.arrays()); out.add_line("WallClothLine", *c.line_arrays())
    cover("WallRubble", rubble(260, 1.75, 0.45, 16, 0.26)); cover("BoulderRubble", rubble(261, 0.8, 0.8, 13, 0.27))
    cover("Brazier", cover_brazier()); out.add("Coals", brazier_coals().arrays())
    print("scatter")
    stones, grass = scatter()
    out.add("Scatter", bake_open_sky(stones.arrays(), ground.reshape(-1, 3), reach=0.8)); out.add("Grass", grass.arrays())
    print("skyline")
    out.add("Aqueduct", aqueduct().arrays())
    t, s = wind_tower(); out.add("WindTower", bake_open_sky(t.arrays(), reach=3.0)); out.add("WindSails", s.arrays())
    out.add("Kiln", kiln().arrays())
    for i, (n, w, b) in enumerate(((13, 34, 8.5), (10, 26, 7.0))):
        h, r = town(300 + i * 10, n, w, b)
        out.add("Town%d" % i, bake_open_sky(h.arrays(), r.arrays()[:, :3], reach=4.0)); out.add("Roofs%d" % i, r.arrays())
    for i in range(2):
        out.add("Tree%d" % i, bake_open_sky(tree(320 + i).arrays(), reach=2.0))
    for i in range(3):
        out.add("Person%d" % i, person(i).arrays())
    out.write(sys.argv[1])
    total = sum(out.stats.values())
    for n, c in out.stats.items():
        print("%-18s %7d triangles" % (n, c))
    print("total", total, "bytes", len(out.bin))


if __name__ == "__main__":
    main()
