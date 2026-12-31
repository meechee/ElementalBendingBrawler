"""Small signed-distance modelling kit used by build_models.py.

Every solid is a function from an (N, 3) array of points to N distances.
Shapes are joined with smooth unions, meshed with marching cubes, snapped to
the exact surface, simplified, and given normals from the distance field
itself. Those normals are perfectly smooth, which is what gives the toon
shader its clean shadow edges and the outline hull its even line.
"""
import numpy as np
import fast_simplification
from skimage import measure

V = lambda *a: np.array(a, dtype=np.float64)


def lerp(a, b, t):
    return a + (b - a) * t


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.clip(k - np.abs(a - b), 0, None) / k
    return np.minimum(a, b) - h * h * k * 0.25


def smax(a, b, k):
    return -smin(-a, -b, k)


def cone(a, b, ra, rb):
    a, b = np.asarray(a, float), np.asarray(b, float)
    ab = b - a
    l2 = max(ab @ ab, 1e-9)

    def f(p):
        t = np.clip((p - a) @ ab / l2, 0, 1)
        return np.linalg.norm(p - a - t[:, None] * ab, axis=1) - lerp(ra, rb, t)
    return f


def chain(pts, rs, k=0.03):
    return union([cone(pts[i], pts[i + 1], rs[i], rs[i + 1]) for i in range(len(pts) - 1)], k)


def ball(c, r):
    c = np.asarray(c, float)
    return lambda p: np.linalg.norm(p - c, axis=1) - r


def ellipsoid(c, r, rot=None):
    c, r = np.asarray(c, float), np.asarray(r, float)

    def f(p):
        q = p - c
        if rot is not None:
            q = q @ rot
        k0 = np.linalg.norm(q / r, axis=1)
        k1 = np.linalg.norm(q / (r * r), axis=1)
        return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)
    return f


def box(c, half, r=0.01, rot=None):
    c, half = np.asarray(c, float), np.asarray(half, float)

    def f(p):
        q = p - c
        if rot is not None:
            q = q @ rot
        d = np.abs(q) - (half - r)
        return np.linalg.norm(np.maximum(d, 0), axis=1) + np.minimum(d.max(axis=1), 0) - r
    return f


def torus(c, big, small, axis=1, squash=1.0):
    c = np.asarray(c, float)
    o = [i for i in range(3) if i != axis]

    def f(p):
        q = p - c
        ring = np.hypot(q[:, o[0]], q[:, o[1]] * squash) - big
        return np.hypot(ring, q[:, axis]) - small
    return f


def union(fs, k=0.0):
    def f(p):
        d = fs[0](p)
        for g in fs[1:]:
            d = smin(d, g(p), k)
        return d
    return f


def cut(f, g, k=0.0):
    """f minus g."""
    return lambda p: smax(f(p), -g(p), k)


def clip(f, g, k=0.0):
    """Keep the part of f where g is negative."""
    return lambda p: smax(f(p), g(p), k)


def offset(f, amount):
    return lambda p: f(p) - amount


def plane(point, normal):
    """Negative on the side the normal points away from."""
    point, n = np.asarray(point, float), np.asarray(normal, float)
    n = n / np.linalg.norm(n)
    return lambda p: (p - point) @ n


def bumped(f, bump):
    return lambda p: f(p) - bump(p)


def rot_to(axis_from, axis_to):
    a = np.asarray(axis_from, float) / np.linalg.norm(axis_from)
    b = np.asarray(axis_to, float) / np.linalg.norm(axis_to)
    v, c = np.cross(a, b), a @ b
    if c < -0.9999:
        return np.diag([1.0, -1.0, -1.0])
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1 + c)


def euler(x=0, y=0, z=0):
    x, y, z = np.radians([x, y, z])
    rx = np.array([[1, 0, 0], [0, np.cos(x), -np.sin(x)], [0, np.sin(x), np.cos(x)]])
    ry = np.array([[np.cos(y), 0, np.sin(y)], [0, 1, 0], [-np.sin(y), 0, np.cos(y)]])
    rz = np.array([[np.cos(z), -np.sin(z), 0], [np.sin(z), np.cos(z), 0], [0, 0, 1]])
    return ry @ rx @ rz


def gradient(f, p, h=0.0015):
    g = np.empty_like(p)
    for i in range(3):
        e = np.zeros(3)
        e[i] = h
        g[:, i] = f(p + e) - f(p - e)
    n = np.linalg.norm(g, axis=1, keepdims=True)
    return g / np.maximum(n, 1e-9)


def drawing_normals(f, v, n, h):
    """Normals of the same form with every bump smaller than about `h` taken
    out: what the paint is shaded by, while the ink line keeps `n`. On a thin
    sheet the wide step reaches out of the other side, so where the two
    disagree the real normal is mixed back in."""
    s = gradient(f, v, h)
    agree = (s * n).sum(1, keepdims=True)
    s = lerp(n, s, smoothstep(0.10, 0.45, agree))
    return s / np.maximum(np.linalg.norm(s, axis=1, keepdims=True), 1e-9)


def mesh(f, lo, hi, voxel=0.007, keep=0.3, normal_h=0.003):
    """Mesh the zero surface of f inside the box. Returns verts, normals, tris."""
    lo, hi = np.asarray(lo, float), np.asarray(hi, float)
    n = np.maximum(np.ceil((hi - lo) / voxel).astype(int), 4) + 1
    axes = [lo[i] + np.arange(n[i]) * voxel for i in range(3)]
    grid = np.stack(np.meshgrid(*axes, indexing="ij"), -1).reshape(-1, 3)
    d = np.concatenate([f(c) for c in np.array_split(grid, max(1, len(grid) // 200000))]).reshape(n)
    d[0], d[-1], d[:, 0], d[:, -1], d[:, :, 0], d[:, :, -1] = [np.maximum(x, 1e-3) for x in (
        d[0], d[-1], d[:, 0], d[:, -1], d[:, :, 0], d[:, :, -1])]
    if d.min() >= 0:
        raise ValueError("empty solid in box %s %s" % (lo, hi))
    v, t, _, _ = measure.marching_cubes(d.astype(np.float32), 0.0, spacing=(voxel,) * 3)
    v = v.astype(np.float64) + lo
    if keep < 1.0 and len(t) > 200:
        v, t = fast_simplification.simplify(v.astype(np.float32), t.astype(np.int32), target_reduction=1 - keep, agg=4)
        v = v.astype(np.float64)
    for _ in range(2):  # snap back to the true surface after simplifying
        v = v - gradient(f, v) * np.clip(f(v), -voxel * 0.5, voxel * 0.5)[:, None]
    nrm = gradient(f, v, normal_h)
    # Godot winds front faces clockwise.
    fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    flip = (fn * nrm[t].mean(axis=1)).sum(axis=1) > 0
    t = t.copy()
    t[flip] = t[flip][:, ::-1]
    return v, nrm, t
