"""Draws the folds, seams and strands of a generated body again with one pen.

The generator has painted them into its picture as smudges, some thick, some
broken, and its mesh has creases of every depth. Here every such mark is
thinned to the line down its middle, the line is steadied in space, and a
place is told how far it is from the nearest one. The shader draws the line
from that, as thin and as sharp from every distance as the lines along the
borders.
"""
import numpy as np
import scipy.sparse as sp
from scipy.ndimage import convolve, distance_transform_edt
from scipy.sparse.csgraph import connected_components, dijkstra
from scipy.spatial import cKDTree
from skimage.filters import apply_hysteresis_threshold
from skimage.morphology import remove_small_holes, skeletonize

from surface import bleed, unit

## Millimetres a place can be from a line and still know of it.
REACH = 3.0
_ROUND = np.array([[1, 1, 1], [1, 0, 1], [1, 1, 1]])


def _middle(mask, twigs):
    """The line down the middle of every mark, without the twigs that grow
    out of a thick one and without marks that are only dots."""
    around = lambda m: convolve(m.astype(np.uint8), _ROUND, mode="constant")
    line = skeletonize(mask)
    whole = line.copy()
    for _ in range(twigs):
        line &= around(line) > 1
    # The ends that went with the twigs grow back as far as the first fork.
    simple = whole & (around(whole) <= 2)
    for _ in range(twigs):
        ends = line & (around(line) <= 1)
        line |= simple & (around(ends) > 0)
    return line


class Lines:
    """`dark` is a sheet: how dark each texel is, 1 where a mark begins to be
    drawn. `place` and `n` are where the texels in `on` lie on the body, `mm`
    is how much of the body one covers."""

    def __init__(self, dark, on, place, n, mm, least=18.0):
        far = bleed([dark], on, 5)[0]
        # A line that has begun goes on for as long as there is a trace of it.
        mask = remove_small_holes(apply_hysteresis_threshold(far, 0.5, 1.0), max_size=14)
        thick = distance_transform_edt(mask) * mm
        line = _middle(mask, 7) & on
        index = np.cumsum(on.reshape(-1)).reshape(on.shape) - 1
        pick = index[line]
        p, self.n, half = place[pick] * 1000.0, n[pick], thick[line]
        a, b = cKDTree(p).query_pairs(mm * 2.3, output_type="ndarray").T
        apart = np.linalg.norm(p[a] - p[b], axis=1)
        links = sp.coo_matrix((np.maximum(apart, 1e-3), (a, b)), shape=(len(p),) * 2).tocsr()
        _, piece = connected_components(links, directed=False)
        long = np.bincount(piece) * mm * 1.1
        keep = long[piece] >= least
        # A steady hand: every point goes to the middle of its neighbours.
        i, j = cKDTree(p).query_pairs(7.0, output_type="ndarray").T
        same = (piece[i] == piece[j]) & keep[i]
        i, j = i[same], j[same]
        m = sp.coo_matrix((np.ones(len(i)), (i, j)), shape=(len(p),) * 2).tocsr()
        m = m + m.T + sp.identity(len(p))
        m = sp.diags(1.0 / np.asarray(m.sum(1)).reshape(-1)) @ m
        for _ in range(2):
            p, half = m @ p, m @ half
        # Which way the line runs.
        mean = m @ p
        spare = np.stack([m @ (p[:, r] * p[:, c]) - mean[:, r] * mean[:, c] for r in range(3) for c in range(3)], 1).reshape(-1, 3, 3)
        way = np.linalg.eigh(spare)[1][:, :, 2]
        # The pen is lifted at both ends.
        few = np.asarray(((links + links.T) > 0).sum(1)).reshape(-1)
        ends = np.nonzero(few <= 1)[0]
        to_end = dijkstra(links, directed=False, indices=ends, min_only=True, limit=12.0) if len(ends) else np.full(len(p), np.inf)
        press = 0.35 + 0.65 * np.clip(to_end / 9.0, 0, 1)
        wide = np.clip(0.42 + 0.17 * half, 0.48, 1.05) * press
        # Points close enough together to pass for a line.
        a, b = a[keep[a]], b[keep[a]]
        self.p = np.concatenate([p[keep], (p[a] + p[b]) / 2])
        self.n = unit(np.concatenate([self.n[keep], self.n[a] + self.n[b]]))
        self.wide = np.concatenate([wide[keep], (wide[a] + wide[b]) / 2])
        self.long = np.concatenate([long[piece][keep], long[piece][a]])
        self.way = np.concatenate([way[keep], way[a]])
        self.piece = np.concatenate([piece[keep], piece[a]])

    def __len__(self):
        return len(self.p)

    def only(self, those):
        """The same pen, some of its lines."""
        out = object.__new__(Lines)
        for k in ("p", "n", "wide", "long", "way", "piece"):
            setattr(out, k, getattr(self, k)[those])
        return out

    def far(self, place, n, reach=REACH, even=False):
        """Millimetres from each place to the nearest line on its own side of
        the cloth, less for a line the pen has pressed on: 0.85 is an even
        one's half."""
        out = np.full(len(place), reach)
        if len(self.p) == 0:
            return out
        d, near = cKDTree(self.p).query(place * 1000.0, k=4, distance_upper_bound=reach + 0.6, workers=-1)
        hit = np.isfinite(d)
        near = np.where(hit, near, 0)
        fits = hit & ((self.n[near] * n[:, None]).sum(2) > 0.1)
        d = np.where(fits, d - (0.0 if even else self.wide[near] - 0.85), reach)
        return np.clip(d.min(1), 0, reach)
