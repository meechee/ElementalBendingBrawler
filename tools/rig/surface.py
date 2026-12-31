"""Work on the surface of a generated model: which part of it is skin, cloth
or hair, where the drawn borders run, and how to lay it flat as a picture.

Everything is worked out on the surface itself and not in the generator's own
texture, so the seams of that texture never show.
"""
import numpy as np
import scipy.sparse as sp
from numba import njit
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
from skimage.color import rgb2lab


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def weld(at, tri, near=1e-5):
    """The same mesh with every point that is there twice joined up."""
    _, first, back = np.unique(np.round(at / near).astype(np.int64), axis=0, return_index=True, return_inverse=True)
    back = back.reshape(-1)
    t = back[tri]
    whole = (t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 2] != t[:, 0])
    return at[first], t[whole], first, back, whole


def face_normals(at, tri):
    return np.cross(at[tri[:, 1]] - at[tri[:, 0]], at[tri[:, 2]] - at[tri[:, 0]])


def normals(at, tri):
    n = np.zeros_like(at)
    f = face_normals(at, tri)
    for k in range(3):
        np.add.at(n, tri[:, k], f)
    return unit(n)


def finer(at, tri, corner_uv):
    """Every triangle cut into four."""
    e = np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]])
    pairs, which = np.unique(np.sort(e, axis=1), axis=0, return_inverse=True)
    which = which.reshape(-1)
    n, m = len(tri), len(at)
    a, b, c = (m + which[:n], m + which[n:2 * n], m + which[2 * n:])
    out = np.concatenate([at, (at[pairs[:, 0]] + at[pairs[:, 1]]) / 2])
    t = np.concatenate([np.stack(x, 1) for x in ((tri[:, 0], a, c), (a, tri[:, 1], b), (c, b, tri[:, 2]), (a, b, c))])
    u0, u1, u2 = corner_uv[:, 0], corner_uv[:, 1], corner_uv[:, 2]
    ua, ub, uc = (u0 + u1) / 2, (u1 + u2) / 2, (u2 + u0) / 2
    uv = np.concatenate([np.stack(x, 1) for x in ((u0, ua, uc), (ua, u1, ub), (uc, ub, u2), (ua, ub, uc))])
    return out, t, uv


def look_up(picture, uv):
    """Colours of a picture at the given places, smoothly between texels."""
    h, w = picture.shape[:2]
    x, y = uv[..., 0] * w - 0.5, uv[..., 1] * h - 0.5
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = (x - x0)[..., None], (y - y0)[..., None]

    def px(i, j):
        return picture[np.clip(j, 0, h - 1), np.clip(i, 0, w - 1)].astype(np.float64)
    return (px(x0, y0) * (1 - fx) + px(x0 + 1, y0) * fx) * (1 - fy) + (px(x0, y0 + 1) * (1 - fx) + px(x0 + 1, y0 + 1) * fx) * fy


def on_points(corner_values, tri, count):
    """Average what the triangles' corners say at each point."""
    out = np.zeros((count, corner_values.shape[-1]))
    n = np.bincount(tri.reshape(-1), minlength=count).astype(float)
    flat = corner_values.reshape(-1, corner_values.shape[-1])
    for k in range(out.shape[1]):
        out[:, k] = np.bincount(tri.reshape(-1), flat[:, k], minlength=count)
    return out / np.maximum(n, 1)[:, None]


def spread(tri, count, keep=0.5):
    """A matrix that moves every point's value towards its neighbours'."""
    e = np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]])
    g = sp.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(count, count)).tocsr()
    g = ((g + g.T) > 0).astype(np.float64)
    even = sp.diags(1.0 / np.maximum(np.asarray(g.sum(1)).reshape(-1), 1)) @ g
    return (sp.identity(count) * keep + even * (1 - keep)).tocsr()


def lab(rgb):
    return rgb2lab(np.clip(np.asarray(rgb, float).reshape(-1, 1, 3) / 255.0, 0, 1)).reshape(-1, 3)


def hex_rgb(h):
    h = h.lstrip("#")
    return [int(h[i:i + 2], 16) for i in (0, 2, 4)]


def sort_regions(at, tri, rgb, n, regions, area_least=2.5e-4):
    """Which region each point belongs to. A region is {name, like: [hex...],
    where: f(at, n) -> penalty or None, dull: weight of lightness}."""
    here = lab(rgb)
    cost = np.zeros((len(at), len(regions)))
    for r, region in enumerate(regions):
        best = np.full(len(at), 1e9)
        for h in region["like"]:
            d = here - lab([hex_rgb(h)])
            best = np.minimum(best, np.sqrt((d[:, 0] * region.get("dull", 0.55)) ** 2 + d[:, 1] ** 2 + d[:, 2] ** 2))
        if region.get("where") is not None:
            best = best + region["where"](at, n)
        cost[:, r] = best
    # Vote with the neighbours before deciding, so that a stray spot of
    # colour never becomes a region of its own.
    m = spread(tri, len(at))
    say = np.exp(-np.minimum(cost - cost.min(1, keepdims=True), 60.0) / 5.0)
    say /= say.sum(1, keepdims=True)
    for _ in range(5):
        say = m @ say
    label = say.argmax(1)
    areas = np.linalg.norm(face_normals(at, tri), axis=1) / 2
    share = np.zeros(len(at))
    for k in range(3):
        np.add.at(share, tri[:, k], areas / 3)
    e = np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]])
    for _ in range(4):
        same = label[e[:, 0]] == label[e[:, 1]]
        g = sp.coo_matrix((np.ones(same.sum()), (e[same, 0], e[same, 1])), shape=(len(at), len(at)))
        count, piece = connected_components(g, directed=False)
        size = np.bincount(piece, share, minlength=count)
        least = np.array([region.get("least", area_least) for region in regions])[label]
        small = size[piece] < least
        if not small.any():
            break
        # Small islands take the region that surrounds them.
        votes = np.zeros((count, len(regions)))
        edge = piece[e[:, 0]] != piece[e[:, 1]]
        for a, b in ((0, 1), (1, 0)):
            np.add.at(votes, (piece[e[edge, a]], label[e[edge, b]]), 1.0)
        take = votes.argmax(1)
        label = np.where(small, take[piece], label)
    return label


def soften(label, hold, at, n, tri, rounds=5, step=0.004):
    """How much each point belongs to every region once its borders have been
    drawn with a steady hand: small wiggles are gone. A point takes the mean of
    what lies around it, `rounds` times within `step` metres; by length and
    not from point to point, or the border would follow the triangles. `hold`
    is one number a region: more than 1 for a narrow one, which would
    otherwise shrink."""
    u = np.zeros((len(at), len(hold)))
    u[np.arange(len(at)), label] = 1.0
    e = np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]])
    rim = np.unique(e[label[e[:, 0]] != label[e[:, 1]]])
    far, _ = cKDTree(at[rim]).query(at, distance_upper_bound=step * (2.0 * np.sqrt(rounds) + 2.5), workers=-1)
    near = np.nonzero(np.isfinite(far))[0]
    share = np.zeros(len(at))
    for k in range(3):
        np.add.at(share, tri[:, k], np.linalg.norm(face_normals(at, tri), axis=1))
    tree = cKDTree(at[near])
    i, j = tree.query_pairs(step * 2.0, output_type="ndarray").T
    same = (n[near[i]] * n[near[j]]).sum(1) > 0.2
    i, j = i[same], j[same]
    w = np.exp(-((at[near[i]] - at[near[j]]) ** 2).sum(1) / (2 * step * step))
    own = share[near]
    m = sp.coo_matrix((np.concatenate([w * own[j], w * own[i], own]), (np.concatenate([i, j, np.arange(len(near))]), np.concatenate([j, i, np.arange(len(near))]))),
                      shape=(len(near),) * 2).tocsr()
    m = sp.diags(1.0 / np.maximum(np.asarray(m.sum(1)).reshape(-1), 1e-20)) @ m
    part = u[near]
    for _ in range(rounds):
        part = m @ part
    u[near] = part
    return u * np.asarray(hold)


def no_crumbs(tri, count, least=150):
    """The triangles without crumbs: pieces that hang on nothing."""
    e = np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]]])
    _, piece = connected_components(sp.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(count, count)), directed=False)
    return tri[np.bincount(piece[tri[:, 0]], minlength=piece.max() + 1)[piece[tri[:, 0]]] >= least]


def light(rgb):
    return rgb @ [0.299, 0.587, 0.114]


def smooth_step(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def even_tone(value, label, tri, rounds):
    """The tone of each part without what is drawn on it: smoothed, but never
    across a border. A line does not count towards the tone it is drawn on,
    or the cloth beside a pale seam would pass for a dark one."""
    e = np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]])
    e = e[label[e[:, 0]] == label[e[:, 1]]]
    n = len(value)
    g = sp.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(n, n)).tocsr()
    g = ((g + g.T) > 0).astype(np.float64) + sp.identity(n)
    m = (sp.diags(1.0 / np.asarray(g.sum(1)).reshape(-1)) @ g).tocsr()
    count = np.ones(n)
    for _ in range(3):
        both = np.stack([value * count, count], 1)
        for _ in range(rounds):
            both = m @ both
        even = both[:, 0] / np.maximum(both[:, 1], 1e-6)
        count = np.exp(-(np.log((value + 6.0) / (even + 6.0)) / 0.16) ** 2) + 1e-3
    return even


def borders(at, tri, u, step=0.0006):
    """Points along every border between two regions, and which two."""
    label = u.argmax(1)
    ends, pairs = [], []
    corner = label[tri]
    mixed = (corner[:, 0] != corner[:, 1]) | (corner[:, 1] != corner[:, 2])
    t = tri[mixed]
    corner = corner[mixed]
    for a, b in {tuple(sorted(p)) for k in ((0, 1), (1, 2), (2, 0)) for p in np.unique(corner[:, k], axis=0) if p[0] != p[1]}:
        d = u[:, a] - u[:, b]
        has = ((corner == a).any(1)) & ((corner == b).any(1))
        s = t[has]
        v = d[s]
        crossing, valid = [], []
        for i, j in ((0, 1), (1, 2), (2, 0)):
            cut = (v[:, i] > 0) != (v[:, j] > 0)
            f = np.where(cut, v[:, i] / np.where(cut, v[:, i] - v[:, j], 1.0), 0.0)[:, None]
            crossing.append(at[s[:, i]] * (1 - f) + at[s[:, j]] * f)
            valid.append(cut)
        crossing, valid = np.stack(crossing, 1), np.stack(valid, 1)
        two = valid.sum(1) == 2
        crossing, valid = crossing[two], valid[two]
        order = np.argsort(~valid, axis=1, kind="stable")[:, :2]
        p = crossing[np.arange(len(order)), order[:, 0]]
        q = crossing[np.arange(len(order)), order[:, 1]]
        n = np.maximum(np.ceil(np.linalg.norm(q - p, axis=1) / step).astype(int), 1)
        for k in range(int(n.max()) + 1 if len(n) else 0):
            on = k <= n
            f = (k / n[on])[:, None]
            ends.append(p[on] * (1 - f) + q[on] * f)
            pairs.append(np.tile([a, b], (on.sum(), 1)))
    return (np.concatenate(ends), np.concatenate(pairs)) if ends else (np.zeros((0, 3)), np.zeros((0, 2), int))


@njit(cache=True)
def _fill(uv, size, which, inside):
    """Paint every triangle's number and barycentrics into a square map."""
    h = w = size
    for t in range(len(uv)):
        x0, y0, x1, y1, x2, y2 = uv[t, 0, 0], uv[t, 0, 1], uv[t, 1, 0], uv[t, 1, 1], uv[t, 2, 0], uv[t, 2, 1]
        area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if abs(area) < 1e-12:
            continue
        for y in range(max(int(min(y0, y1, y2) - 1.0), 0), min(int(max(y0, y1, y2) + 1.0), h - 1) + 1):
            for x in range(max(int(min(x0, x1, x2) - 1.0), 0), min(int(max(x0, x1, x2) + 1.0), w - 1) + 1):
                px, py = x + 0.5, y + 0.5
                b1 = ((px - x0) * (y2 - y0) - (x2 - x0) * (py - y0)) / area
                b2 = ((x1 - x0) * (py - y0) - (px - x0) * (y1 - y0)) / area
                b0 = 1.0 - b1 - b2
                low = min(b0, b1, b2)
                # Texels just outside an edge belong to it as well.
                if low > -0.02 or (low > -0.75 and which[y, x] < 0):
                    if which[y, x] < 0 or low > inside[y, x, 3]:
                        which[y, x] = t
                        inside[y, x, 0], inside[y, x, 1], inside[y, x, 2], inside[y, x, 3] = b0, b1, b2, low


def lay_flat(uv_tri, size):
    """For every texel the triangle it shows and where on it."""
    which = np.full((size, size), -1, np.int32)
    inside = np.full((size, size, 4), -9.0, np.float32)
    _fill(uv_tri * size, size, which, inside)
    b = np.clip(inside[..., :3], 0, 1)
    return which, b / np.maximum(b.sum(-1, keepdims=True), 1e-9)


def bleed(maps, known, rounds):
    """Carry the edge of every island outwards, so that no filter ever reads
    an empty texel."""
    from scipy.ndimage import distance_transform_edt
    far, (iy, ix) = distance_transform_edt(~known, return_indices=True)
    near = far <= rounds
    out = []
    for m in maps:
        m = m.copy()
        m[near] = m[iy[near], ix[near]]
        out.append(m)
    return out


def nearest(points):
    return cKDTree(points)
