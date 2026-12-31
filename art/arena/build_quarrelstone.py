"""Models every stone, timber and bronze of the Quarrelstone.

    python art/arena/build_quarrelstone.py <out.glb>

Then `godot --headless --path . -s tools/pack_arena.gd -- <out.glb>` turns the
result into the packed meshes in game/arena/models/. See art/arena/README.md.

The look follows the picture Mitch chose on 2026-12-30: a round floor of
packed sand inside a broken stone rim, full stands, red columns with carved
dragons, bronze fire bowls and green-tiled roofs behind. Every shape here is
our own.
"""
import multiprocessing
import sys

import numpy as np
from shapely.geometry import LineString, Point, Polygon, box as shp_box
from shapely.ops import split, unary_union

import buildings
import dragon
from stonekit import Kit, Glb, TAU, bake_open_sky, flat, ring

# The gameplay numbers these must agree with live in game/arena/quarrelstone.gd.
RADIUS = 18.0
WALL_FACE = 18.4
KERB = 15.6          # sand inside, flagstones outside
BAY = TAU / 12
BAY_LEN = BAY * WALL_FACE
MID = BAY_LEN / 2
WALL_TOP = 1.45
COURSES = [0.62, 0.56]
ALCOVE = 1.30        # half the width of the place a fire bowl stands in
DEEP = 1.9           # how far the alcoves and the gates run back

# Stands: the numbers arena_dressing.gd seats people by.
ROWS = 8
ROW_R0, ROW_DEEP, ROW_Y0, ROW_H = 19.0, 0.86, 0.95, 0.43
BACK_R = ROW_R0 + ROWS * ROW_DEEP
AISLE = 0.85         # half the width of the stairs
GATE = 3.1           # half the width of the gate block
GATE_TOP = 3.2

# Where the rim still smoulders: angles in degrees, on the flagstones.
EMBERS = ((22, 17.1), (69, 16.5), (118, 17.2), (161, 16.6), (203, 17.0), (247, 16.6), (293, 17.2), (338, 16.5))


def polar(r, a):
    return np.stack([np.sin(a) * r, np.cos(a) * r], -1)


def rounded(poly, gap, r):
    p = poly.buffer(-(gap + r), join_style="mitre").buffer(r, quad_segs=2)
    if p.is_empty:
        return []
    return list(p.geoms) if p.geom_type == "MultiPolygon" else [p]


def outline(p, tidy=0.012):
    return np.array(p.simplify(tidy).exterior.coords)[:-1]


def clip01(x):
    return float(np.clip(x, 0, 1))


# ------------------------------------------------------------------ rim ---
def arc_stone(r0, r1, a0, a1):
    n = max(2, int(np.ceil((a1 - a0) * r1 / 0.35)))
    t = np.linspace(a0, a1, n + 1)
    return Polygon(np.concatenate([polar(r0, t), polar(r1, t[::-1])]))


def jagged(rng, a, b, wide, steps=9):
    """A crack from a to b: a thin polygon, widest in the middle."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    w = b - a
    side = np.array([-w[1], w[0]]) / np.linalg.norm(w)
    t = np.linspace(0, 1, steps)
    wander = rng.uniform(-0.09, 0.09, steps) * np.linalg.norm(w); wander[0] = wander[-1] = 0
    line = a + w * t[:, None] + side * wander[:, None]
    half = wide * (np.sin(t * np.pi) ** 0.7) * rng.uniform(0.6, 1.2, steps) + 0.006
    return Polygon(np.concatenate([line + side * half[:, None], (line - side * half[:, None])[::-1]])).buffer(0)


def flags():
    """Two rings of big broken flagstones between the sand and the wall. They
    lie flat: feet cross them. Only the joints and cracks are real depth."""
    k = Kit(11)
    rng = k.rng
    splits = [jagged(rng, polar(r - 0.75, np.radians(d - 2.2)), polar(r + 0.7, np.radians(d + 1.6)), 0.078) for d, r in EMBERS]
    splits += [jagged(rng, polar(r - 0.1, np.radians(d - 0.2)), polar(r + 0.5, np.radians(d - 3.4)), 0.050) for d, r in EMBERS]
    burnt = unary_union(splits)
    def course(r0, r1, count, wander):
        cuts = (np.arange(count) + rng.uniform(-0.24, 0.24, count)) / count * TAU + rng.random() * TAU
        for i in range(count):
            a0, a1 = cuts[i], cuts[(i + 1) % count] + (TAU if i == count - 1 else 0.0)
            cell = arc_stone(r0 + rng.uniform(-wander, wander * 0.3), r1, a0, a1)
            tone = 0.5 + rng.uniform(-0.26, 0.26)
            parts = [cell]
            if rng.random() < 0.42:  # split across, or a corner knocked off
                c = np.array(cell.centroid.coords[0]); out = c / np.linalg.norm(c); along = np.array([out[1], -out[0]])
                a = rng.uniform(-0.7, 0.7)
                w = out * np.cos(a) + along * np.sin(a); s = np.array([-w[1], w[0]])
                c = c + along * rng.uniform(-0.5, 0.5)
                line = LineString([c + w * q + s * rng.uniform(-0.07, 0.07) for q in np.linspace(-2.2, 2.2, 12)])
                parts = list(split(cell, line).geoms)
            for p in parts:
                p = p.difference(burnt)
                for g in rounded(p, rng.uniform(0.012, 0.026), 0.03):
                    if g.area < 0.05 or g.interiors or g.buffer(-0.08).is_empty:  # no slivers
                        continue
                    k.pillow(outline(g), flat, tone=clip01(tone + rng.uniform(-0.06, 0.06)), depth=0.085, chamfer=0.036, chip=0.16, step=0.34, wobble=0.018,
                             light=(-0.75, 0.66), rim=0.2, proud=rng.uniform(-0.004, 0.006), growth=0.12)
    course(KERB, 16.95, 52, 0.05)
    course(16.95, 18.5, 47, 0.0)
    return k


# ----------------------------------------------------------------- wall ---
def wall_field(k, mapper, holes, u0=0.76, u1=BAY_LEN - 0.76, tone=0.5, recess=0.0):
    """Coursed blocks between the piers, cut round `holes` (a shapely shape)."""
    rng = k.rng
    v = 0.0
    top = sum(COURSES)
    for row, h in enumerate(COURSES):
        u = u0 - rng.uniform(0.0, 1.0)
        while u < u1:
            w = rng.uniform(1.25, 2.5)
            a, b = max(u, u0), min(u + w, u1)
            if u1 - b < 0.5:
                b = u1; w = 9.0
            if b - a > 0.12:
                cell = shp_box(a, v, b, v + h)
                roll = rng.random()
                parts = [cell]
                if roll < 0.06 and b - a > 0.9:  # patched with small stones
                    m = a + (b - a) * rng.uniform(0.4, 0.6); hm = v + h * rng.uniform(0.45, 0.58)
                    parts = [shp_box(a, v, m, hm), shp_box(m, v, b, hm), shp_box(a, hm, a + (m - a) * 0.55, v + h),
                             shp_box(a + (m - a) * 0.55, hm, b, v + h)]
                elif roll < 0.22:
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


def coping(k, mapper, u0, u1, y, tone=0.66, d0=-0.42, d1=0.13, h=0.27, long_=(0.9, 1.8), ink=True):
    """A row of capstones that lean out a little over the face."""
    rng = k.rng
    u = u0
    while u < u1 - 0.02:
        b = min(u + rng.uniform(*long_), u1)
        if u1 - b < 0.5:
            b = u1
        stone_uvd(k, mapper, u + 0.01, b - 0.01, y, y + h + rng.uniform(-0.02, 0.025), d0, d1 + rng.uniform(-0.02, 0.02), tone + rng.uniform(-0.17, 0.17), 0.05, 0.022,
                  growth=0.3 if rng.random() < 0.25 else 0.05, ink=ink)
        u = b


def footing(k, mapper, u0, u1):
    rng = k.rng
    u = u0
    while u < u1 - 0.05:
        b = min(u + rng.uniform(0.7, 1.5), u1)
        if u1 - b < 0.4:
            b = u1
        stone_uvd(k, mapper, u + 0.01, b - 0.01, -0.03, rng.uniform(0.13, 0.2), -0.1, rng.uniform(0.2, 0.3), 0.42 + rng.uniform(-0.15, 0.15), 0.05, 0.025, growth=0.4, ink=True)
        u = b


def low_wall(k, opening=None):
    """The wall the fight is held in by: three courses and a coping."""
    m = ring(WALL_FACE)
    hole = shp_box(MID - opening, -1, MID + opening, 5) if opening else None
    wall_field(k, m, hole)
    backing(k, m, 0.0, BAY_LEN, 0.0, sum(COURSES) + 0.02, -0.06, holes=None if hole is None else hole.buffer(0.02))
    spans = [(0.80, BAY_LEN - 0.80)] if hole is None else [(0.80, MID - opening), (MID + opening, BAY_LEN - 0.80)]
    for a, b in spans:
        coping(k, m, a, b, sum(COURSES))
        footing(k, m, a + 0.1, b - 0.02)
    # The plinth each column stands on. Its top is PLINTH in arena_dressing.gd.
    stone_uvd(k, m, -0.80, 0.80, 0.0, 0.60, -0.85, 0.30, 0.42, 0.06, growth=0.3, ink=True)
    stone_uvd(k, m, -0.78, 0.78, 0.61, 1.14, -0.85, 0.27, 0.52, 0.05)
    stone_uvd(k, m, -0.90, 0.90, 1.14, 1.40, -1.0, 0.40, 0.64, 0.06, 0.012, ink=True)


def recess(k, half, tone=0.42, top=None):
    """Side walls and floor of an opening that runs back from the wall."""
    m = ring(WALL_FACE)
    rng = k.rng
    top = sum(COURSES) if top is None else top
    for s in (-1, 1):
        v = 0.0
        for h in COURSES:
            for d0, d1 in ((-DEEP, -DEEP * 0.45), (-DEEP * 0.45, 0.06)):
                a, b = MID + s * half, MID + s * (half + 0.42)
                stone_uvd(k, m, min(a, b), max(a, b), v + 0.008, v + h - 0.008, d0 + 0.01, d1 - 0.01, tone + rng.uniform(-0.16, 0.16), 0.035, growth=0.2 if v < 0.3 else 0.0)
            v += h
        stone_uvd(k, m, min(MID + s * (half - 0.07), MID + s * (half + 0.5)), max(MID + s * (half - 0.07), MID + s * (half + 0.5)), v, v + 0.27, -DEEP - 0.1, 0.16, 0.7, 0.05, ink=True)


def recess_floor(k, half, r1, y=0.0):
    a = lambda u: u / WALL_FACE
    cuts = [MID - half, MID - half * 0.2, MID + half]
    for i in range(2):
        for r0, r2 in ((18.5, (18.5 + r1) / 2), ((18.5 + r1) / 2, r1)):
            for g in rounded(arc_stone(r0, r2, a(cuts[i]), a(cuts[i + 1])), 0.014, 0.03):
                k.pillow(outline(g), flat, tone=0.35 + k.rng.uniform(-0.15, 0.15), depth=0.08, chamfer=0.03, light=(-0.75, 0.66), proud=y)


def bay_plain(seed):
    k = Kit(seed)
    low_wall(k)
    return k


def bay_bowl(seed):
    k = Kit(seed)
    low_wall(k, ALCOVE)
    recess(k, ALCOVE)
    recess_floor(k, ALCOVE, WALL_FACE + DEEP)
    m = ring(WALL_FACE + DEEP)
    wide = (ALCOVE + 0.45) * (WALL_FACE + DEEP) / WALL_FACE
    mid = MID * (WALL_FACE + DEEP) / WALL_FACE
    wall_field(k, m, None, u0=mid - wide, u1=mid + wide, tone=0.36)
    backing(k, m, mid - wide, mid + wide, 0.0, sum(COURSES) + 0.1, -0.06)
    coping(k, m, mid - wide, mid + wide, sum(COURSES))
    return k


def bay_gate(seed):
    """Steps up to a pair of doors, and the block they stand in."""
    k, red = Kit(seed), Kit(seed + 50)
    rng = k.rng
    half = 1.62
    low_wall(k, half)
    recess(k, half)
    m = ring(WALL_FACE)
    # Four broad steps.
    for i in range(4):
        d0, d1 = -DEEP, -0.12 - i * 0.30
        for a, b in ((MID - half, MID + rng.uniform(-0.5, 0.5)), (None, MID + half)):
            a = last if a is None else a
            stone_uvd(k, m, a + 0.01, b - 0.01, i * 0.14 - 0.02, (i + 1) * 0.14, d0, d1, 0.55 + rng.uniform(-0.12, 0.12), 0.035, growth=0.1, ink=True)
            last = b
    r = WALL_FACE + DEEP
    mr = ring(r)
    mid = MID * r / WALL_FACE
    # The block: jambs, a deep lintel and big courses either side.
    door = 1.25
    hole = shp_box(mid - door - 0.42, 0.0, mid + door + 0.42, 2.86)
    v = 0.0
    for h in (0.62, 0.66, 0.60, 0.62, 0.70):
        u = mid - GATE - rng.uniform(0, 0.5)
        while u < mid + GATE:
            b = u + rng.uniform(1.0, 1.8)
            a_, b_ = max(u, mid - GATE), min(b, mid + GATE)
            for g in (shp_box(a_, v, b_, v + h).difference(hole),):
                for q in rounded(g, 0.012, 0.03):
                    x0, y0, x1, y1 = q.bounds
                    if x1 - x0 > 0.12 and y1 - y0 > 0.12:
                        stone_uvd(k, mr, x0, x1, y0, y1, -0.6, rng.uniform(-0.02, 0.03), 0.45 + rng.uniform(-0.18, 0.18), 0.04)
            u = b
        v += h
    backing(k, mr, mid - GATE, mid + GATE, 0.0, GATE_TOP, -0.08, holes=shp_box(mid - door - 0.1, 0.5, mid + door + 0.1, 2.7))
    for s in (-1, 1):
        stone_uvd(k, mr, min(mid + s * door, mid + s * (door + 0.42)), max(mid + s * door, mid + s * (door + 0.42)), 0.54, 2.62, -0.5, 0.16, 0.6, 0.05, ink=True)
        # The block's flanks.
        for d0, d1 in ((-2.0, 0.0), (-4.0, -2.0), (-6.0, -4.0)):
            stone_uvd(k, mr, min(mid + s * (GATE - 0.3), mid + s * (GATE + 0.12)), max(mid + s * (GATE - 0.3), mid + s * (GATE + 0.12)), 0.4, GATE_TOP - 0.01, d0 + 0.01, d1 - 0.01, 0.42 + rng.uniform(-0.1, 0.1), 0.05)
    stone_uvd(k, mr, mid - door - 0.62, mid + door + 0.62, 2.62, 2.98, -0.5, 0.26, 0.68, 0.06, ink=True)
    coping(k, mr, mid - GATE - 0.2, mid + GATE + 0.2, GATE_TOP - 0.02, h=0.2, d0=-1.0, d1=0.2)
    stone_uvd(k, mr, mid - GATE, mid + GATE, GATE_TOP - 0.3, GATE_TOP, -3.2, -0.4, 0.4, 0.05)
    balustrade(k, mr, mid - GATE + 0.1, mid + GATE - 0.1, GATE_TOP + 0.16, -0.12, posts=9, h=0.62)
    # Doors: planks, iron bands and studs. The frame is lacquered.
    for i in range(10):
        a = mid - door + i * door * 0.2
        stone_uvd(red, mr, a + 0.008, a + door * 0.2 - 0.008, 0.56, 2.62, -0.42, -0.24 + rng.uniform(-0.008, 0.008), 0.24 + rng.uniform(-0.07, 0.07), 0.015, 0.004)
    for y in (0.92, 1.55, 2.2):
        stone_uvd(red, mr, mid - door, mid + door, y, y + 0.12, -0.3, -0.20, 0.08, 0.015, 0.003)
        for i in range(12):
            a = mid - door + (i + 0.5) * door / 6
            stone_uvd(red, mr, a - 0.03, a + 0.03, y + 0.03, y + 0.09, -0.22, -0.165, 0.95, 0.012, 0.002)
    stone_uvd(red, mr, mid - 0.04, mid + 0.04, 0.56, 2.62, -0.3, -0.19, 0.6, 0.015, 0.003)
    for s in (-1, 1):
        stone_uvd(red, mr, min(mid + s * door, mid + s * (door - 0.16)), max(mid + s * door, mid + s * (door - 0.16)), 0.56, 2.62, -0.35, -0.08, 0.75, 0.02, 0.004)
    stone_uvd(red, mr, mid - door, mid + door, 2.46, 2.62, -0.35, -0.08, 0.8, 0.02, 0.004)
    # A lacquered board over the lintel. It carries our mark, not words.
    stone_uvd(red, mr, mid - 1.0, mid + 1.0, 4.35, 5.15, -0.36, -0.24, 0.7, 0.03, 0.004, ink=True)
    for s in (-1, 1):
        stone_uvd(red, mr, mid + s * 0.8 - 0.05, mid + s * 0.8 + 0.05, GATE_TOP + 0.1, 4.4, -0.36, -0.28, 0.6, 0.02, 0.004)
    return k, red


def balustrade(k, mapper, u0, u1, y, d, posts, h=0.72, gap=()):
    rng = k.rng
    for i in range(posts + 1):
        u = u0 + (u1 - u0) * i / posts
        if any(a < u < b for a, b in gap):
            continue
        stone_uvd(k, mapper, u - 0.09, u + 0.09, y - 0.02, y + h - 0.1, d - 0.09, d + 0.09, 0.55 + rng.uniform(-0.12, 0.12), 0.03, 0.008)
    n = max(2, posts // 3)
    for i in range(n):
        a, b = u0 + (u1 - u0) * i / n, u0 + (u1 - u0) * (i + 1) / n
        if any(a < g1 and b > g0 for g0, g1 in gap):
            continue
        stone_uvd(k, mapper, a - 0.03, b + 0.03, y + h - 0.14, y + h, d - 0.14, d + 0.14, 0.68 + rng.uniform(-0.1, 0.1), 0.035, 0.008, ink=True)


# --------------------------------------------------------------- stands ---
def stands(seed, kind="plain"):
    k = Kit(seed)
    rng = k.rng
    boundary = np.array([0.0, 1.0])  # the stairs run out along angle 0
    for row in range(ROWS):
        r = ROW_R0 + row * ROW_DEEP
        mr = ring(r)
        length = BAY * r
        y = ROW_Y0 + row * ROW_H
        spans = [(AISLE + 0.14, length - AISLE - 0.14)]
        middle = length / 2
        if kind == "bowl" and row < 2:
            w = (ALCOVE + 0.5) * r / WALL_FACE
            spans = [(spans[0][0], middle - w), (middle + w, spans[0][1])]
        if kind == "gate" and y < GATE_TOP + 0.1:
            w = GATE * r / (WALL_FACE + DEEP) + 0.1
            spans = [(spans[0][0], middle - w), (middle + w, spans[0][1])]
        for a, b in spans:
            n = max(1, int(round((b - a) / 2.1)))
            for i in range(n):
                u0, u1 = a + (b - a) * i / n, a + (b - a) * (i + 1) / n
                stone_uvd(k, mr, u0 + 0.01, u1 - 0.01, y - ROW_H - 0.05, y, -ROW_DEEP, rng.uniform(-0.02, 0.02), 0.5 + rng.uniform(-0.15, 0.15), 0.04, 0.012)
        # Dark behind the joints, so no sky shows through them.
        for a, b in [(0.0, spans[0][0] + 0.05)] + spans + [(spans[-1][1] - 0.05, length)]:
            backing(k, mr, a, b, y - ROW_H - 0.3, y - 0.03, -0.25)
        # Stairs: two steps to a row.
        for j in range(2):
            stone_uvd(k, mr, -AISLE, AISLE, y - ROW_H - 0.05, y - ROW_H * 0.5 * (1 - j), -ROW_DEEP, -ROW_DEEP * 0.5 * j, 0.62 + rng.uniform(-0.1, 0.1), 0.03, 0.01)
    # A sloping kerb down either side of the stairs.
    for s in (-1, 1):
        for i in range(4):
            t0, t1 = i / 4, (i + 1) / 4
            p = [np.array([s * (AISLE + 0.12), ROW_Y0 + 0.10 + t * ROWS * ROW_H, ROW_R0 + 0.05 + t * ROWS * ROW_DEEP]) for t in (t0 + 0.002, t1 - 0.002)]
            k.beam(p[0], p[1], 0.30, 0.55, tone=0.68 + rng.uniform(-0.1, 0.1), chamfer=0.04, ink=True)
    # The rear wall.
    m = ring(BACK_R)
    span = BAY * BACK_R
    v = ROW_Y0 + (ROWS - 1) * ROW_H
    base = v
    for h in (0.95, 0.86, 0.84, 0.62):
        u = -rng.uniform(0, 0.9)
        while u < span:
            b = u + rng.uniform(1.3, 2.7)
            a, e = max(u, 0.0), min(b, span)
            if e - a > 0.2:
                stone_uvd(k, m, a + 0.012, e - 0.012, v + 0.01, v + h - 0.01, -0.5, rng.uniform(-0.03, 0.04), 0.45 + rng.uniform(-0.22, 0.22), 0.04, 0.014, growth=0.12)
            u = b
        v += h
    backing(k, m, 0.0, span, base - 0.3, v, -0.08)
    for u in (0.0, span * 0.36, span * 0.64):  # piers
        w = 0.42 if u else 0.62
        stone_uvd(k, m, u - w, u + w, base, v, -0.4, 0.2, 0.58, 0.05)
        stone_uvd(k, m, u - w - 0.1, u + w + 0.1, v - 0.3, v, -0.4, 0.3, 0.66, 0.05)
    coping(k, m, 0.0, span, v, d0=-0.8, d1=0.34, h=0.3, long_=(1.6, 2.8), tone=0.7)
    top = v + 0.3
    gap = ((span * 0.42, span * 0.56),) if kind == "broken" else ()
    balustrade(k, m, 0.35, span - 0.35, top, 0.0, 15, gap=gap)
    stone_uvd(k, m, -0.26, 0.26, top, top + 0.92, -0.24, 0.24, 0.62, 0.05, ink=True)
    # Outer skin, so the ring is solid from outside and above.
    mo = ring(BACK_R + 0.8)
    n = 5
    for i in range(n):
        a, b = BAY * (BACK_R + 0.8) * i / n, BAY * (BACK_R + 0.8) * (i + 1) / n
        q = mo(np.array([a, b, b, a]), np.array([-1, -1, v, v]), np.zeros(4))
        k.tri(np.stack([q[[0, 1, 2]], q[[0, 2, 3]]]), q.mean(0) * [1, 0, 1], np.array([0.45, 0.5, 1.0, 0.1]), np.array([[[a, 0], [b, 0], [b, v]], [[a, 0], [b, v], [a, v]]]), np.array([1.0, 0.4]))
    return k


# ------------------------------------------------------- ropes and flags ---
ROPE_R, ROPE_Y, ROPE_SAG = 18.5, 7.75, 1.35


def pennants(seed):
    """One span of rope from column to column (angle 0 to BAY) with torn
    cloths on it. On cloth UV runs 0 to 1 over each piece, UV2.x is how free
    it is to move and UV2.y a number of its own."""
    k, rope = Kit(seed), Kit(seed + 1)
    rng = k.rng
    a = np.array([0.0, ROPE_Y, ROPE_R]); b = np.array([np.sin(BAY) * ROPE_R, ROPE_Y, np.cos(BAY) * ROPE_R])
    def at(s):
        return a + (b - a) * s - np.array([0, 1, 0]) * ROPE_SAG * 4 * s * (1 - s)
    s = np.linspace(0, 1, 25)
    rope.tube(np.array([at(x) for x in s]), 0.032, 6, 0.5, ink=False)
    inward = -(a + b) / 2; inward[1] = 0; inward /= np.linalg.norm(inward)
    way = (b - a) / np.linalg.norm(b - a)
    count = 5
    rows, cols = 10, 6
    for i in range(count):
        mid = (i + 0.5) / count + rng.uniform(-0.012, 0.012)
        half = rng.uniform(0.064, 0.082)
        long_ = rng.uniform(1.7, 2.75)
        lean = rng.uniform(0.25, 0.72)
        P = np.zeros((rows + 1, cols + 1, 3)); U = np.zeros((rows + 1, cols + 1, 2)); E = np.zeros((rows + 1, cols + 1, 2))
        ident = rng.random()
        for r in range(rows + 1):
            v = r / rows
            for c in range(cols + 1):
                u = c / cols
                top = at(mid + (u - 0.5) * 2 * half)
                P[r, c] = top + np.array([0, -1, 0]) * v * long_ + way * lean * v ** 1.4 * long_ * 0.6 + inward * (0.10 * np.sin(u * 5.0 + ident * 9) * v + 0.02)
                U[r, c] = (u, v); E[r, c] = (v, ident)
        k.sheet(P, U, E, inward)
        for u in (-half, 0.0, half):  # the ties
            p = at(mid + u)
            rope.tube([p + [0, 0.05, 0], p - [0, 0.06, 0]], 0.05, 5, 0.7, ink=False)
    return k, rope


# ---------------------------------------------------------------- cover ---
def cover_pillar(seed, style):
    """4 m tall, 0.75 m radius: what is left of a red column. Returns the
    stone (drums, broken heart) and the lacquered shaft."""
    k, red = Kit(seed), Kit(seed + 40)
    rng = k.rng
    k.lathe([(0.0, 0.0), (0.92, 0.0), (0.95, 0.05), (0.94, 0.25), (0.88, 0.31), (0.7, 0.31)], 26, 0.45, growth=0.3, wobble=0.012)
    k.lathe([(0.7, 0.31), (0.86, 0.33), (0.90, 0.43), (0.88, 0.55), (0.80, 0.63), (0.66, 0.64)], 26, 0.6, growth=0.2, wobble=0.012)
    k.lathe([(0.6, 0.64), (0.76, 0.66), (0.79, 0.78), (0.75, 0.92), (0.69, 1.0), (0.5, 1.0)], 26, 0.52, wobble=0.012)
    n = 26
    ang = np.arange(n) / n * TAU
    foot, r0, r1 = 0.97, 0.665, 0.64
    if style == 0:
        brim = np.full(n, 3.42)
    else:  # snapped: a slant with teeth in it
        brim = (3.28, 2.95)[style - 1] + 0.42 * np.sin(ang + style * 2.0) + rng.uniform(-0.16, 0.16, n) + 0.12 * (np.arange(n) % 2)
    rows = 7
    P = np.zeros((rows + 1, n + 1, 3)); U = np.zeros((rows + 1, n + 1, 2)); F = np.zeros((rows + 1, n + 1, 3)); E = np.ones((rows + 1, n + 1, 2)) * 0.5
    for q in range(n + 1):
        a, top = ang[q % n], brim[q % n]
        for r in range(rows + 1):
            t = r / rows
            R = r0 + (r1 - r0) * t
            P[r, q] = (np.sin(a) * R, foot + (top - foot) * t, np.cos(a) * R)
            U[r, q] = (q / n * TAU * R, P[r, q, 1]); F[r, q] = (np.sin(a), 0, np.cos(a))
            E[r, q, 0] = 0.0 if r == rows else 1.0
    red.sheet(P, U, E, F, tone=0.5, ink=True)
    if style == 0:
        k.lathe([(0.5, 3.36), (0.72, 3.36), (0.76, 3.43), (0.72, 3.50), (0.64, 3.52)], 24, 0.55)
        k.lathe([(0.5, 3.50), (0.66, 3.52), (0.74, 3.62), (0.90, 3.72), (0.92, 3.80), (0.70, 3.80)], 24, 0.62)
        c, s = np.cos(0.4), np.sin(0.4)
        pts = [(x * c - z * s, y, x * s + z * c) for y in (3.80, 4.0) for x, z in ((-0.84, -0.84), (0.84, -0.84), (0.84, 0.80), (-0.62, 0.84), (-0.84, 0.55))]
        k.solid(np.array(pts), tone=0.68, chamfer=0.05, light=(-0.6, 0.7, 0.2), merge=0.97)
    else:
        # The heart of the column: pale splinters inside the broken shell.
        top = P[rows, :n]
        dish = top * [0.86, 1, 0.86] - [0, 0.10, 0]
        core = np.array([0, brim.mean() - 0.32, 0])
        nx = np.roll(np.arange(n), -1)
        for lo, hi, tone in ((top, dish, 0.82),):
            tris = np.concatenate([np.stack([lo, lo[nx], hi[nx]], 1), np.stack([lo, hi[nx], hi], 1)])
            k.tri(tris, np.array([0, 1.0, 0]), np.array([tone, 0.7, 1.0, 0]), np.zeros((len(tris), 3, 2)), np.array([0.0, 0.3]))
        tris = np.stack([dish, dish[nx], np.broadcast_to(core, dish.shape)], 1)
        k.tri(tris, np.array([0, 1.0, 0]), np.array([0.35, 0.4, 1.0, 0]), tris[:, :, [0, 2]] * 3, np.array([0.5, 0.3]))
        for i in range(9):
            a = i / 9 * TAU + rng.uniform(-0.2, 0.2)
            R = rng.uniform(0.22, 0.5)
            foot_ = np.array([np.sin(a) * R, brim.mean() - 0.35, np.cos(a) * R])
            tall = rng.uniform(0.25, 0.62)
            w = 0.05
            pts = [foot_ + [w, 0, w], foot_ + [-w, 0, w], foot_ + [w, 0, -w], foot_ + [-w, 0, -w], foot_ + [0.03, tall, 0], foot_ + [-0.02, tall * 0.8, 0.02]]
            k.solid(np.array(pts), tone=0.8, chamfer=0.01, ink=False, merge=0.9)
    for j in range(5):
        a = 0.6 + j * 1.4 + rng.random()
        s = rng.uniform(0.09, 0.2)
        chunk(k, (np.sin(a) * (1.08 + s * 0.3), 0.0, np.cos(a) * (1.08 + s * 0.3)), s, 0.5)
    return k, red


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
    """4 m by 0.8 m by 1.2 m: a length of the old rim that was left standing.
    Two courses of big rough blocks under slabs that no longer sit square."""
    k = Kit(seed)
    rng = k.rng
    hx, hz, H = 2.0, 0.4, 1.2
    courses = [0.55, 0.43]
    def rough(lo, hi, tone, growth=0.0, slip=0.0):
        """A block with a corner or two knocked off."""
        lo, hi = np.asarray(lo, float), np.asarray(hi, float)
        c = np.array([[x, y, z] for x in (0, 1) for y in (0, 1) for z in (0, 1)], float)
        pts = [lo + q * (hi - lo) + rng.uniform(-0.022, 0.022, 3) + [slip, 0, 0] for q in c]
        for hit in rng.permutation(8)[:rng.integers(1, 4)]:
            q = c[hit]
            if q[1] < 0.5 and rng.random() < 0.6:
                continue
            p = pts[hit]
            way = (0.5 - q) * 2
            cut = rng.uniform(0.06, 0.2, 3)
            pts[hit] = None
            for ax in range(3):
                e = np.zeros(3); e[ax] = way[ax] * cut[ax]
                pts.append(p + e)
        k.solid(np.array([p for p in pts if p is not None]), tone=clip01(tone), chamfer=0.035, light=(-0.5, 0.75, 0.3), growth=growth, merge=0.96)
    y = 0.0
    for row, h in enumerate(courses):
        x = -hx
        while x < hx - 0.01:
            w = rng.uniform(0.75, 1.5) * (0.6 if row and x == -hx else 1.0)
            b = min(x + w, hx)
            if hx - b < 0.45:
                b = hx
            mid = (x + b) / 2
            dip = 1.0 - abs(mid - 0.25) / 1.25 if state == "cracked" else 0.0
            if not (row == 1 and dip > 0.35):
                o = rng.uniform(-0.03, 0.03) * (1 + 2 * max(dip, 0))
                rough((x + 0.012, y + 0.004, -hz + o), (b - 0.012, y + h - 0.006, hz + o), 0.5 + rng.uniform(-0.24, 0.24), 0.3 if row == 0 else 0.0)
            x = b
        y += h
    x = -hx - 0.05
    while x < hx:  # slabs along the top
        b = min(x + rng.uniform(0.8, 1.35), hx + 0.05)
        if hx + 0.05 - b < 0.4:
            b = hx + 0.05
        mid = (x + b) / 2
        dip = 1.0 - abs(mid - 0.25) / 1.45 if state == "cracked" else 0.0
        if dip <= 0.1:
            o, t = rng.uniform(-0.045, 0.045), rng.uniform(-0.012, 0.03)
            rough((x + 0.015, y + 0.002, -hz - 0.045 + o), (b - 0.015, H + t, hz + 0.045 + o), 0.72 + rng.uniform(-0.16, 0.16))
        x = b
    if state == "cracked":
        for j in range(6):
            chunk(k, (rng.uniform(-0.9, 1.3), 0.0, (0.55 + rng.random() * 0.25) * (1 if j % 2 else -1)), rng.uniform(0.14, 0.26), 0.55)
    else:
        for x, z, q in ((-1.75, 0.62, 0.15), (1.45, -0.62, 0.18), (0.4, -0.58, 0.09)):
            chunk(k, (x + rng.uniform(-0.2, 0.2), 0.0, z), q, 0.55)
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
    """0.95 m radius, 1.8 m tall: a fallen lump of the rim, split into big
    faces, with smaller pieces leaning on it."""
    k = Kit(seed)
    rng = k.rng
    def crag(centre, size, count, tone, chamfer=0.045):
        """Few points, so the faces are large and flat like split stone."""
        i = np.arange(count) + 0.5
        ph = np.arccos(1 - 2 * i / count); th = np.pi * (1 + 5 ** 0.5) * i + rng.random() * TAU
        p = np.stack([np.cos(th) * np.sin(ph), np.cos(ph), np.sin(th) * np.sin(ph)], 1)
        p *= rng.uniform(0.86, 1.16, (count, 1))
        return p * size + centre, tone, chamfer
    def lay(parts):
        for p, tone, ch in parts:
            p = p.copy()
            p[:, 1] = np.clip(p[:, 1], -0.05, 1.82)
            r = np.hypot(p[:, 0], p[:, 2])
            p[:, [0, 2]] *= np.minimum(1.0, 1.04 / np.maximum(r, 1e-6))[:, None]
            k.solid(p, tone=tone, chamfer=ch, merge=0.95, light=(-0.6, 0.7, 0.2), growth=0.06, vary=0.13)
    a = rng.random() * TAU
    at = lambda t, r, y: np.array([np.sin(a + t) * r, y, np.cos(a + t) * r])
    body = crag(np.array([0, 0.82, 0]), np.array([0.90, 1.02, 0.86]), 21, 0.55, 0.017)
    side = [crag(at(0.0, 0.52, 0.42), np.array([0.52, 0.66, 0.46]), 13, 0.45, 0.015), crag(at(2.3, 0.55, 0.30), np.array([0.46, 0.46, 0.50]), 12, 0.62, 0.015),
            crag(at(4.1, 0.58, 0.36), np.array([0.44, 0.54, 0.44]), 12, 0.5, 0.015)]
    if state == "whole":
        lay([body] + side)
        spots = [(1.08, 0.55, 0.24), (-1.02, 0.75, 0.18), (0.35, -1.12, 0.2), (-0.8, -0.95, 0.12)]
    else:
        p = body[0]
        for s_ in (-1, 1):
            q = p[p[:, 0] * s_ > -0.12]
            cut = np.array([[0.05 * s_, y, z] for y, z in ((0.0, -0.7), (0.0, 0.7), (1.0, -0.8), (1.0, 0.75), (1.6, -0.25), (1.62, 0.3))])
            q = np.concatenate([q, cut + rng.normal(scale=0.04, size=cut.shape)])
            lean = -s_ * 0.14
            c, sn = np.cos(lean), np.sin(lean)
            x, y = q[:, 0] + s_ * 0.05, q[:, 1]
            lay([(np.stack([x * c - y * sn, x * sn + y * c, q[:, 2]], 1), 0.5 + 0.05 * s_, 0.017)])
        lay(side[:2])
        spots = [(1.08, 0.55, 0.3), (-1.04, 0.85, 0.25), (0.1, 1.14, 0.26), (0.0, -1.14, 0.24), (-0.8, -0.95, 0.16)]
    for x, z, q in spots:
        chunk(k, (x, 0.0, z), q, 0.55)
    return k


def fire_bowl():
    """0.9 m radius, 1.3 m tall: a round-bellied bronze bowl on four clawed
    feet, with a ring at each side. The six on the rim are this one, smaller."""
    k = Kit(3)
    k.lathe([(0.0, 0.29), (0.34, 0.29), (0.60, 0.37), (0.78, 0.52), (0.845, 0.70), (0.83, 0.86), (0.76, 1.0), (0.715, 1.07), (0.72, 1.12), (0.80, 1.17), (0.895, 1.20), (0.915, 1.25),
             (0.90, 1.31), (0.83, 1.32), (0.775, 1.26), (0.70, 1.14), (0.62, 1.06), (0.0, 1.04)], 32, 0.55)
    for y, r, w in ((0.555, 0.80, 0.022), (0.845, 0.84, 0.026), (1.035, 0.745, 0.022)):
        k.lathe([(r - 0.03, y - w), (r + 0.018, y - w * 0.7), (r + 0.030, y), (r + 0.018, y + w * 0.7), (r - 0.03, y + w)], 32, 0.8, ink=False, smooth=True)
    # Raised panels between the bands: a broken ring in each, our own mark.
    for i in range(8):
        a = (i + 0.5) / 8 * TAU
        out = np.array([np.sin(a), 0, np.cos(a)]); side = np.array([np.cos(a), 0, -np.sin(a)])
        for t0 in (0.35, 0.35 + np.pi):
            t = np.linspace(t0, t0 + 2.4, 7)
            pts = [out * (0.858 - 0.05 * np.sin(q) ** 2 * 0.3) + side * np.cos(q) * 0.115 + [0, 0.70 + np.sin(q) * 0.088, 0] for q in t]
            k.tube(pts, [0.010, 0.018, 0.020, 0.020, 0.020, 0.018, 0.010], 5, 0.85, ink=False, up=out)
        for q in (-1, 1):
            c = out * 0.835 + side * q * 0.27 + [0, 0.70, 0]
            k.tube([c - [0, 0.12, 0], c + out * 0.02, c + [0, 0.12, 0]], [0.012, 0.020, 0.012], 5, 0.75, ink=False, up=out)
    for i in range(4):
        a = (i + 0.5) / 4 * TAU
        out = np.array([np.sin(a), 0, np.cos(a)])
        k.tube([out * 0.52 + [0, 0.50, 0], out * 0.68 + [0, 0.42, 0], out * 0.735 + [0, 0.28, 0], out * 0.665 + [0, 0.13, 0], out * 0.70 + [0, 0.055, 0], out * 0.74 + [0, 0.0, 0]],
               [0.15, 0.16, 0.125, 0.085, 0.105, 0.115], 9, 0.5, up=out)
        side = np.array([np.cos(a), 0, -np.sin(a)])
        for q in (-1, 0, 1):
            c = out * 0.80 + side * q * 0.075
            k.tube([c + [0, 0.085, 0] - out * 0.05, c + [0, 0.05, 0] + out * 0.045, c + out * 0.085], [0.036, 0.036, 0.012], 6, 0.65, ink=False)
        # A lug and the ring that hangs from it.
        b = a + TAU / 8
        out = np.array([np.sin(b), 0, np.cos(b)]); side = np.array([np.cos(b), 0, -np.sin(b)])
        c = out * 0.80 + [0, 0.965, 0]
        k.tube([c - out * 0.05, c + out * 0.055, c + out * 0.085], [0.05, 0.05, 0.03], 7, 0.8, ink=False)
        t = np.linspace(0, TAU, 15)
        k.tube([c + out * (0.075 + 0.02 * (1 - np.cos(q)) * 0.5) + side * np.sin(q) * 0.105 + [0, -0.105 + np.cos(q) * 0.105, 0] for q in t], 0.020, 6, 0.85, up=out)
    return k


def brazier_coals():
    k = Kit(4)
    rng = k.rng
    for i in range(22):
        a, r = rng.random() * TAU, np.sqrt(rng.random()) * 0.60
        chunk(k, (np.sin(a) * r, 1.05 + rng.random() * 0.12, np.cos(a) * r), rng.uniform(0.12, 0.2), rng.random(), points=8, ink=False)
    return k


# --------------------------------------------------------- foot of wall ---
def scatter():
    """Fallen stones along the foot of the wall, where nobody can stand, and
    a few dry tufts of grass. On grass UV2.x is how far up the blade."""
    k = Kit(21)
    rng = k.rng
    g = Kit(22)
    def clear(a):
        """Away from the gates, the fire bowls and the columns."""
        d = np.degrees(a) % 360
        gate = min(abs(d - 0), abs(d - 360), abs(d - 180)) < 6.5
        bowl = abs((d - 30 + 30) % 60 - 30) < 4.6
        return not (gate or bowl)
    for i in range(64):
        a = rng.random() * TAU
        if not clear(a):
            continue
        for j in range(rng.integers(1, 4)):
            b = a + rng.uniform(-0.03, 0.03)
            s = rng.uniform(0.07, 0.24)
            r = rng.uniform(18.0, 18.12)
            chunk(k, (np.sin(b) * r, 0.0, np.cos(b) * r), s, 0.55, squash=0.8, growth=0.1, ink=s > 0.13)
    for d, s in ((9.5, 0.42), (44, 0.36), (101, 0.4), (137, 0.44), (171, 0.38), (223, 0.42), (259, 0.36), (316, 0.45)):
        b = np.radians(d)
        chunk(k, (np.sin(b) * 18.18, 0.0, np.cos(b) * 18.18), s, 0.6, squash=0.95, points=9, growth=0.05)
    for i in range(70):
        a = rng.random() * TAU
        if clear(a):
            tuft(g, np.array([np.sin(a) * 18.05, -0.02, np.cos(a) * 18.05]), rng.uniform(0.12, 0.26), rng.integers(4, 8))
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


# ------------------------------------------------------------------ trees ---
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


# ---------------------------------------------------------------- write ---
GROUND = np.array([[[-60, 0, -60], [60, 0, 60], [60, 0, -60]], [[-60, 0, -60], [-60, 0, 60], [60, 0, 60]]], float).reshape(-1, 3)
NOTHING = np.zeros((0, 3))


def done(name, k, over=None, reach=2.5, line=False):
    """A finished mesh, its open sky baked against itself and `over`, and
    its line of ink."""
    d = k.arrays()
    if over is not None:
        bake_open_sky(d, over if len(over) else None, reach=reach)
    return [(name, d, k.line_arrays() if line else None)]


def corners(k):
    return k.arrays()[:, :3]


def make_bay(name, seats, kind, seed):
    k = bay_bowl(seed) if kind == "bowl" else bay_plain(seed)
    return done(name, k, GROUND, 1.4, True) + done(seats, stands(seed + 10, kind), GROUND, 1.6, True)


def make_gate():
    k, red = bay_gate(103)
    return done("BayGate", k, GROUND, 1.4, True) + done("GateRed", red, corners(k), 0.8, True) + done("StandsGate", stands(113, "gate"), GROUND, 1.6, True)


def make_ropes():
    out = []
    for i in range(2):
        cloth, rope = pennants(130 + i * 7)
        out += done("Pennants%d" % i, cloth) + done("Rope%d" % i, rope)
    return out


def make_column(i):
    stone, red = dragon.column()
    out = done("Column", stone, GROUND, 0.7, True) + done("ColumnRed", red, line=True) if i == 0 else []
    return out + done("Dragon%d" % i, dragon.dragon(410 + i, 1.0 - 2.0 * i), corners(red), 0.45, True)


def make_cover(i):
    stone, red = cover_pillar(200 + i, i)
    out = done("Pillar%d" % i, stone, np.concatenate([GROUND, corners(red)]), 1.2, True) + done("PillarRed%d" % i, red, line=True)
    for name, make, seed in (("Boulder", cover_boulder, 220 + i), ("LowWall", cover_wall, 240 + i)):
        for tail, state in (("", "whole"), ("Cracked", "cracked")):
            out += done("%s%s%d" % (name, tail, i), make(seed, state), GROUND, 1.2, True)
    return out


def make_leavings():
    out = done("WallCloth", wall_cloth(), line=True)
    out += done("WallRubble", rubble(260, 1.75, 0.45, 16, 0.26), GROUND, 1.2, True) + done("BoulderRubble", rubble(261, 0.8, 0.8, 13, 0.27), GROUND, 1.2, True)
    stones, grass = scatter()
    return out + done("Scatter", stones, GROUND, 0.8, True) + done("Grass", grass)


def make_bowl():
    return done("FireBowl", fire_bowl(), GROUND, 0.7, True) + done("Coals", brazier_coals())


def make_building(name, make, seed):
    parts = make(seed).parts()
    out = []
    for part, k in parts.items():
        rest = np.concatenate([corners(o) for q, o in parts.items() if q != part])
        out += done(name + part, k, rest, 1.6, bool(k.lines))
    return out


def make_tree(i):
    return done("Tree%d" % i, tree(320 + i), NOTHING, 2.0)


# Slowest first, so the workers finish together. Each has its own seeds: the
# order changes nothing.
JOBS = [
    (make_building, "Pagoda", buildings.pagoda, 310), (make_building, "Gatehouse", buildings.gatehouse, 300), (make_building, "Hall", buildings.hall, 320),
    (make_gate,), (make_bay, "BayBowl", "StandsBowl", "bowl", 102), (make_bay, "BayPlain", "Stands", "plain", 101), (make_bay, "BayPlainB", "StandsBroken", "broken", 105),
    (make_leavings,), (make_column, 0), (make_column, 1), (make_cover, 0), (make_cover, 1), (make_cover, 2), (make_building, "Lodge", buildings.lodge, 330),
    (make_bowl,), (make_tree, 0), (make_tree, 1), (make_ropes,), (lambda: done("Flags", flags()),),
]


def run(i):
    return JOBS[i][0](*JOBS[i][1:])


def main():
    out = Glb()
    with multiprocessing.get_context("fork").Pool() as pool:
        for made in pool.map(run, range(len(JOBS)), chunksize=1):
            for name, data, line in made:
                out.add(name, data)
                if line is not None:
                    out.add_line(name + "Line", *line)
    out.write(sys.argv[1])
    for n, c in out.stats.items():
        print("%-18s %7d triangles" % (n, c))
    print("total", sum(out.stats.values()), "bytes", len(out.bin))


if __name__ == "__main__":
    main()
