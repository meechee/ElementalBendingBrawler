"""Hand-hewn stone, made in code.

Two builders do nearly all the work:

  Kit.pillow(polygon, mapper, ...)  one stone seen from the front: a flat face,
                                    a worn chamfer round it and sides that run
                                    back into the joint. Paving, wall blocks.
  Kit.solid(points, ...)            one free-standing stone: the convex hull of
                                    some points with every edge knocked off.

Every vertex carries what the paint shader (game/arena/paint/stone.gdshader)
needs:

  COLOR.r  tone of this stone, 0 dark to 1 light
  COLOR.g  chamfer: 1 catches the light, 0 falls away from it, 0.5 a face
  COLOR.b  how open this spot is to the sky (baked), 1 open to 0 tucked away
  COLOR.a  growth and damp: moss, tide marks
  UV       where on the brush texture this stone is painted, in metres
  UV2.x    0 at the rim of a face, 1 well inside it
  UV2.y    a number of its own for each stone, 0 to 1
"""
import json
import struct

import numpy as np
from scipy.spatial import ConvexHull
from mapbox_earcut import triangulate_float64

TAU = 2 * np.pi

def flat(u, v, d):
    """Paving: u is x, v is z, d is up."""
    return np.stack([u, d, v], axis=-1)


def ring(radius, start=0.0):
    """A curved wall seen from inside: u metres round, v up, d inwards."""
    def f(u, v, d):
        a = start + np.asarray(u) / radius
        r = radius - np.asarray(d)
        return np.stack([np.sin(a) * r, np.asarray(v) + 0.0 * a, np.cos(a) * r], axis=-1)
    return f


def straight(u, v, d):
    return np.stack([u, v, d], axis=-1)


def resample(poly, step, rng, wobble):
    """Break long edges into short ones and push the new points about."""
    out = []
    n = len(poly)
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        length = np.linalg.norm(b - a)
        out.append(a)
        k = int(length // step)
        if k < 1 or length < 1e-6:
            continue
        side = np.array([-(b - a)[1], (b - a)[0]]) / length
        for j in range(1, k + 1):
            t = j / (k + 1) + rng.uniform(-0.12, 0.12) / (k + 1)
            out.append(a + (b - a) * t + side * rng.uniform(-wobble, wobble))
    return np.array(out)


def inset(poly, amount):
    """Move every edge of a counter-clockwise polygon inwards."""
    prev = np.roll(poly, 1, axis=0)
    nxt = np.roll(poly, -1, axis=0)
    e0 = poly - prev
    e1 = nxt - poly
    n0 = np.stack([-e0[:, 1], e0[:, 0]], 1) / np.maximum(np.linalg.norm(e0, axis=1), 1e-9)[:, None]
    n1 = np.stack([-e1[:, 1], e1[:, 0]], 1) / np.maximum(np.linalg.norm(e1, axis=1), 1e-9)[:, None]
    m = n0 + n1
    l2 = np.maximum((m * m).sum(1), 0.5)
    amount = np.broadcast_to(np.asarray(amount, float), (len(poly),))
    return poly + m * (amount / (l2 * 0.5))[:, None]


def area(poly):
    x, y = poly[:, 0], poly[:, 1]
    return 0.5 * float(np.sum(x * np.roll(y, -1) - np.roll(x, -1) * y))


class Kit:
    def __init__(self, seed):
        self.rng = np.random.default_rng(seed)
        self.soup = []   # per triangle corner: pos3 normal3 color4 uv2 uv2b
        self.lines = []  # (vertices, faces) of convex shells for ink lines

    # -- low level -------------------------------------------------------
    def tri(self, p, facing, col, uv, uv2, normals=None):
        """Triangles p (T,3,3); each is wound to face `facing` (T,3)."""
        p = np.asarray(p, float)
        t = len(p)
        n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
        length = np.linalg.norm(n, axis=1)
        keep = length > 1e-9
        p, n, length = p[keep], n[keep], length[keep]
        facing = np.broadcast_to(facing, (t, 3))[keep]
        col = np.broadcast_to(col, (t, 3, 4))[keep].copy()
        uv = np.broadcast_to(uv, (t, 3, 2))[keep].copy()
        uv2 = np.broadcast_to(uv2, (t, 3, 2))[keep].copy()
        n = n / length[:, None]
        flip = (n * facing).sum(1) < 0
        n[flip] *= -1
        nn = np.repeat(n[:, None, :], 3, axis=1)
        if normals is not None:
            nn = np.broadcast_to(normals, (t, 3, 3))[keep].copy()
        # glTF front faces are counter-clockwise.
        order = np.where(flip[:, None], [0, 2, 1], [0, 1, 2])
        rows = np.arange(len(p))[:, None]
        data = np.concatenate([p, nn, col, uv, uv2], axis=2)[rows, order]
        self.soup.append(data.reshape(-1, 14))

    # -- one stone seen from the front -----------------------------------
    def pillow(self, poly, mapper, tone=0.5, depth=0.12, chamfer=0.035, proud=0.0, step=0.38,
               wobble=0.012, growth=0.0, light=(0.0, 1.0), chip=0.0, face_flat=True, rim=0.13):
        """`poly` is counter-clockwise in (u, v). `light` is the direction in
        (u, v) that chamfers catch the light from."""
        rng = self.rng
        poly = np.asarray(poly, float)
        if area(poly) < 0:
            poly = poly[::-1]
        poly = resample(poly, step, rng, wobble)
        n = len(poly)
        size = np.sqrt(abs(area(poly)))
        c = chamfer * rng.uniform(0.55, 1.5, n)
        if chip > 0.0:
            hit = rng.random(n) < chip
            c[hit] *= rng.uniform(2.0, 3.6, hit.sum())
        c = np.minimum(c, size * 0.12)
        inner = inset(poly, c)
        mid = inset(poly, c + min(rim, size * 0.17))
        ident = rng.random()
        off = rng.random(2) * 40.0
        spin = 1.0 if rng.random() < 0.5 else -1.0
        def uv_of(q):
            return q * spin + off
        drop = c * rng.uniform(0.7, 1.1, n)
        r0 = mapper(poly[:, 0], poly[:, 1], np.full(n, proud - depth))
        r1 = mapper(poly[:, 0], poly[:, 1], proud - drop)
        r2 = mapper(inner[:, 0], inner[:, 1], np.full(n, proud))
        r3 = mapper(mid[:, 0], mid[:, 1], np.full(n, proud))
        up = mapper(poly[:, 0], poly[:, 1], np.full(n, proud + 1.0)) - mapper(poly[:, 0], poly[:, 1], np.full(n, proud))
        centre = r1.mean(0)
        nx = np.roll(np.arange(n), -1)
        edge = poly[nx] - poly
        out2 = np.stack([edge[:, 1], -edge[:, 0]], 1) / np.maximum(np.linalg.norm(edge, axis=1), 1e-9)[:, None]
        catch = 0.5 + 0.5 * np.clip(out2 @ np.asarray(light, float), -1, 1)
        def strip(a, b, facing, g, e_a, e_b, uva, uvb, tone_a=tone):
            tris = np.concatenate([np.stack([a, a[nx], b[nx]], 1), np.stack([a, b[nx], b], 1)])
            col = np.zeros((n, 4)); col[:, 0] = tone_a; col[:, 1] = g; col[:, 2] = 1.0; col[:, 3] = growth
            col = np.repeat(np.concatenate([col, col])[:, None, :], 3, 1)
            u = np.concatenate([np.stack([uva, uva[nx], uvb[nx]], 1), np.stack([uva, uvb[nx], uvb], 1)])
            e = np.zeros((2 * n, 3, 2)); e[..., 1] = ident
            e[:n, 0, 0] = e_a; e[:n, 1, 0] = e_a; e[:n, 2, 0] = e_b
            e[n:, 0, 0] = e_a; e[n:, 1, 0] = e_b; e[n:, 2, 0] = e_b
            self.tri(tris, np.concatenate([facing, facing]), col, u, e)
        outward = (r1 + r1[nx]) * 0.5 - centre
        strip(r0, r1, outward, np.full(n, 0.12), 0.0, 0.0, uv_of(poly), uv_of(poly))
        strip(r1, r2, up + outward * 0.2, 0.5 + (catch - 0.5) * 1.0, 0.0, 0.0, uv_of(poly), uv_of(inner))
        strip(r2, r3, up, np.full(n, 0.5), 0.0, 1.0, uv_of(inner), uv_of(mid))
        idx = triangulate_float64(mid.reshape(-1, 2), np.array([n], dtype=np.uint32)).reshape(-1, 3)
        col = np.array([tone, 0.5, 1.0, growth])
        self.tri(r3[idx], up[idx[:, 0]], col, uv_of(mid)[idx], np.array([1.0, ident]))

    # -- one free-standing stone -----------------------------------------
    def solid(self, points, tone=0.5, chamfer=0.04, growth=0.0, mapper=None, light=(0.0, 1.0, 0.0),
              ink=True, merge=0.985, rim=0.12, vary=0.0):
        """Convex hull of `points` with its edges taken off. Returns nothing;
        also keeps the shell for the ink line."""
        rng = self.rng
        pts = np.asarray(points, float)
        faces = _facets(pts, merge)
        small = []
        kept = []
        for normal, loop in faces:
            basis_u, basis_v = _basis(normal)
            q = np.stack([loop @ basis_u, loop @ basis_v], 1)
            if area(q) < 0:
                loop, q = loop[::-1], q[::-1]
            size = np.sqrt(max(abs(area(q)), 1e-9))
            c = min(chamfer * rng.uniform(0.75, 1.35), size * 0.22)
            qi = inset(q, c)
            if area(qi) < area(q) * 0.25:
                continue
            height = float((loop @ normal).mean())
            back = np.outer(qi[:, 0], basis_u) + np.outer(qi[:, 1], basis_v) + normal * height
            small.append(back)
            kept.append((normal, height, qi, basis_u, basis_v))
        shell = np.concatenate(small)
        ident = rng.random()
        off = rng.random(2) * 40.0
        m = mapper or (lambda a, b, c: np.stack([a, b, c], -1))
        def place(x):
            return m(x[..., 0], x[..., 1], x[..., 2])
        middle = shell.mean(0)
        light = np.asarray(light, float)
        for normal, loop in _facets(shell, 0.9995):
            is_face = any(np.dot(normal, k[0]) > 0.9995 for k in kept)
            basis_u, basis_v = _basis(normal)
            q = np.stack([loop @ basis_u, loop @ basis_v], 1)
            if area(q) < 0:
                loop, q = loop[::-1], q[::-1]
            n = len(q)
            size = np.sqrt(max(abs(area(q)), 1e-9))
            facing = loop.mean(0) - middle
            world = place(loop)
            face_dir = place(loop.mean(0)[None] + normal * 0.01)[0] - place(loop.mean(0)[None])[0]
            tone_here = float(np.clip(tone + (rng.uniform(-vary, vary) if vary else 0.0), 0, 1))
            if is_face:
                g = 0.5
                qi = inset(q, min(rim, size * 0.2))
                height = float((loop @ normal).mean())
                inner = place(np.outer(qi[:, 0], basis_u) + np.outer(qi[:, 1], basis_v) + normal * height)
                nx = np.roll(np.arange(n), -1)
                col = np.array([tone_here, g, 1.0, growth])
                tris = np.concatenate([np.stack([world, world[nx], inner[nx]], 1), np.stack([world, inner[nx], inner], 1)])
                uv = np.concatenate([np.stack([q, q[nx], qi[nx]], 1), np.stack([q, qi[nx], qi], 1)]) + off
                e = np.zeros((2 * n, 3, 2)); e[..., 1] = ident
                e[:n, 2, 0] = 1; e[n:, 1, 0] = 1; e[n:, 2, 0] = 1
                self.tri(tris, face_dir, col, uv, e)
                fan = np.stack([np.zeros(n - 2, int), np.arange(1, n - 1), np.arange(2, n)], 1)
                self.tri(inner[fan], face_dir, col, qi[fan] + off, np.array([1.0, ident]))
            else:
                g = 0.5 + 0.5 * float(np.clip(np.dot(normal, light) * 1.6, -1, 1))
                fan = np.stack([np.zeros(n - 2, int), np.arange(1, n - 1), np.arange(2, n)], 1)
                self.tri(world[fan], face_dir, np.array([tone_here, g, 1.0, growth]), q[fan] + off, np.array([0.0, ident]))
        if ink:
            hull = ConvexHull(shell)
            self.lines.append((place(shell), hull.simplices.copy()))

    def box(self, lo, hi, jitter=0.02, **kw):
        lo, hi = np.asarray(lo, float), np.asarray(hi, float)
        corners = np.array([[x, y, z] for x in (0, 1) for y in (0, 1) for z in (0, 1)], float)
        pts = lo + corners * (hi - lo)
        pts += self.rng.uniform(-jitter, jitter, pts.shape)
        self.solid(pts, merge=0.97, **kw)

    def block(self, lo, hi, tone=0.5, growth=0.0):
        """A plain box with no worn edges: for things far away."""
        lo, hi = np.asarray(lo, float), np.asarray(hi, float)
        ident, off = self.rng.random(), self.rng.random(2) * 40.0
        for axis in range(3):
            for end in (0, 1):
                a, b = (axis + 1) % 3, (axis + 2) % 3
                c = np.zeros((4, 3))
                c[:, axis] = hi[axis] if end else lo[axis]
                c[:, a] = [lo[a], hi[a], hi[a], lo[a]]
                c[:, b] = [lo[b], lo[b], hi[b], hi[b]]
                n = np.zeros(3); n[axis] = 1.0 if end else -1.0
                uv = np.stack([c[:, 0] + c[:, 2], c[:, 1] + (c[:, 2] if axis == 1 else 0)], 1) + off
                self.tri(np.stack([c[[0, 1, 2]], c[[0, 2, 3]]]), n, np.array([tone, 0.5, 1.0, growth]), np.stack([uv[[0, 1, 2]], uv[[0, 2, 3]]]), np.array([1.0, ident]))

    # -- plain shapes, for timber, iron and cloth ------------------------
    def beam(self, a, b, width, depth=None, tone=0.5, up=(0, 1, 0), growth=0.0, taper=1.0, ink=False, chamfer=0.0):
        """A squared timber from a to b."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        depth = depth or width
        w = (b - a) / np.linalg.norm(b - a)
        s = np.cross(w, np.asarray(up, float))
        if np.linalg.norm(s) < 1e-3:
            s = np.cross(w, np.array([1.0, 0, 0]))
        s /= np.linalg.norm(s)
        t = np.cross(s, w)
        pts = []
        for end, k in ((a, 1.0), (b, taper)):
            for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                pts.append(end + s * i * width * 0.5 * k + t * j * depth * 0.5 * k)
        self.solid(np.array(pts), tone=tone, chamfer=chamfer or min(width, depth) * 0.12, growth=growth, ink=ink, merge=0.99,
                   rim=min(width, depth) * 0.25)

    def lathe(self, profile, sides=20, tone=0.5, growth=0.0, wobble=0.0, ink=True, at=(0, 0, 0), smooth=True):
        """A turned shape from (radius, height) pairs, bottom to top."""
        rng = self.rng
        prof = np.asarray(profile, float)
        ang = np.arange(sides) / sides * 2 * np.pi
        jig = 1.0 + rng.uniform(-wobble, wobble, sides)
        at = np.asarray(at, float)
        rings = [np.stack([np.sin(ang) * r * jig, np.full(sides, y), np.cos(ang) * r * jig], 1) + at for r, y in prof]
        ident = rng.random()
        nx = np.roll(np.arange(sides), -1)
        for k in range(len(prof) - 1):
            a, b = rings[k], rings[k + 1]
            dr, dy = prof[k + 1][0] - prof[k][0], prof[k + 1][1] - prof[k][1]
            length = max(np.hypot(dr, dy), 1e-6)
            slope = np.stack([np.sin(ang) * dy / length, np.full(sides, -dr / length), np.cos(ang) * dy / length], 1)
            tris = np.concatenate([np.stack([a, a[nx], b[nx]], 1), np.stack([a, b[nx], b], 1)])
            nrm = np.concatenate([np.stack([slope, slope[nx], slope[nx]], 1), np.stack([slope, slope[nx], slope], 1)])
            facing = nrm.mean(1)
            r = max(prof[k][0], 0.05)
            u0, u1 = ang * r, np.where(nx == 0, 2 * np.pi, ang[nx]) * r
            y0, y1 = prof[k][1], prof[k + 1][1]
            uv = np.concatenate([
                np.stack([np.stack([u0, np.full(sides, y0)], 1), np.stack([u1, np.full(sides, y0)], 1), np.stack([u1, np.full(sides, y1)], 1)], 1),
                np.stack([np.stack([u0, np.full(sides, y0)], 1), np.stack([u1, np.full(sides, y1)], 1), np.stack([u0, np.full(sides, y1)], 1)], 1)])
            g = 0.5 if length > 0.09 else 0.5 + 0.5 * np.clip(-dr / length, -1, 1)
            self.tri(tris, facing, np.array([tone, g, 1.0, growth]), uv + ident * 30, np.array([1.0 if length > 0.09 else 0.0, ident]),
                     normals=nrm if smooth else None)
        if ink:
            v = np.concatenate(rings)
            f = []
            for k in range(len(prof) - 1):
                for i in range(sides):
                    j = nx[i]
                    f += [[k * sides + i, k * sides + j, (k + 1) * sides + j], [k * sides + i, (k + 1) * sides + j, (k + 1) * sides + i]]
            self.lines.append((v, np.array(f), "lathe"))

    def tube(self, points, radii, sides=10, tone=0.5, growth=0.0, ink=True, squash=1.0, up=(0, 1, 0), edge=0.5, cap=True):
        """A round limb along a line of points: ridges, horns, ropes, a dragon.
        `radii` is one number for each point. `squash` flattens it across `up`.
        UV runs along the line and round the limb, both in metres; UV2.x is 1
        on the side turned to `up` and 0 on the side turned away."""
        P = np.asarray(points, float)
        n = len(P)
        R = np.broadcast_to(np.asarray(radii, float), (n,))
        T = np.gradient(P, axis=0)
        T /= np.maximum(np.linalg.norm(T, axis=1), 1e-9)[:, None]
        U = np.broadcast_to(np.asarray(up, float), (n, 3)).copy()
        U -= T * (U * T).sum(1)[:, None]
        for i in range(n):  # where the line runs along `up`, keep the last frame
            if np.linalg.norm(U[i]) < 0.15:
                U[i] = U[i - 1] if i else np.cross(T[i], [1.0, 0.0, 0.0])
        U /= np.maximum(np.linalg.norm(U, axis=1), 1e-9)[:, None]
        S = np.cross(T, U)
        ang = np.arange(sides + 1) / sides * TAU
        c, s = np.cos(ang)[None, :, None], np.sin(ang)[None, :, None]
        N = U[:, None] * c / squash + S[:, None] * s
        N /= np.linalg.norm(N, axis=2)[..., None]
        V = P[:, None] + (U[:, None] * c * squash + S[:, None] * s) * R[:, None, None]
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
        ident = self.rng.random()
        W = np.stack([np.repeat(run[:, None], sides + 1, 1), ang[None] / TAU * np.maximum(R, 0.02)[:, None] * TAU], -1)
        E = np.stack([np.broadcast_to(np.cos(ang) * 0.5 + 0.5, (n, sides + 1)), np.full((n, sides + 1), ident)], -1)
        def quads(A):
            a, b, c_, d = A[:-1, :-1], A[:-1, 1:], A[1:, 1:], A[1:, :-1]
            return np.concatenate([np.stack([a, b, c_], 2).reshape(-1, 3, A.shape[-1]), np.stack([a, c_, d], 2).reshape(-1, 3, A.shape[-1])])
        nor = quads(N)
        self.tri(quads(V), nor.mean(1), np.array([tone, edge, 1.0, growth]), quads(W), quads(E), normals=nor)
        if cap:
            for i, way in ((0, -1.0), (n - 1, 1.0)):
                if R[i] < 0.004:
                    continue
                fan = np.stack([np.zeros(sides - 2, int), np.arange(1, sides - 1), np.arange(2, sides)], 1)
                self.tri(V[i][fan], T[i] * way, np.array([tone, edge, 1.0, growth]), W[i][fan], E[i][fan])
        if ink:
            v = V[:, :-1].reshape(-1, 3)
            i, j = np.meshgrid(np.arange(n - 1), np.arange(sides), indexing="ij")
            i, j, k = i.reshape(-1), j.reshape(-1), (j.reshape(-1) + 1) % sides
            f = np.concatenate([np.stack([i * sides + j, i * sides + k, (i + 1) * sides + k], 1), np.stack([i * sides + j, (i + 1) * sides + k, (i + 1) * sides + j], 1)])
            want = N[:, :-1].reshape(-1, 3)[f].mean(1)
            fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
            bad = (fn * want).sum(1) < 0
            f[bad] = f[bad][:, ::-1]
            self.lines.append((v, f, "tube"))
        return V

    def sheet(self, P, uv, uv2, facing, tone=0.5, edge=0.5, growth=0.0, smooth=True, ink=False):
        """A bent surface from a grid of points (rows, columns, 3), seen from
        the side `facing` points to (one direction, or one for each point)."""
        P = np.asarray(P, float)
        F = np.broadcast_to(np.asarray(facing, float), P.shape)
        N = np.cross(np.gradient(P, axis=0), np.gradient(P, axis=1))
        N /= np.maximum(np.linalg.norm(N, axis=2), 1e-12)[..., None]
        N[(N * F).sum(2) < 0] *= -1
        def quads(A):
            a, b, c, d = A[:-1, :-1], A[:-1, 1:], A[1:, 1:], A[1:, :-1]
            return np.concatenate([np.stack([a, b, c], 2).reshape(-1, 3, A.shape[-1]), np.stack([a, c, d], 2).reshape(-1, 3, A.shape[-1])])
        uv2 = np.broadcast_to(np.asarray(uv2, float), P.shape[:2] + (2,))
        self.tri(quads(P), quads(F).mean(1), np.array([tone, edge, 1.0, growth]), quads(np.asarray(uv, float)), quads(uv2),
                 normals=quads(N) if smooth else None)
        if ink:
            r, c = P.shape[:2]
            i = np.arange(r * c).reshape(r, c)
            f = np.concatenate([np.stack([i[:-1, :-1], i[:-1, 1:], i[1:, 1:]], -1).reshape(-1, 3), np.stack([i[:-1, :-1], i[1:, 1:], i[1:, :-1]], -1).reshape(-1, 3)])
            v = P.reshape(-1, 3)
            fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
            bad = (fn * F.reshape(-1, 3)[f].mean(1)).sum(1) < 0
            f[bad] = f[bad][:, ::-1]
            self.lines.append((v, f, "sheet"))

    # -- output ----------------------------------------------------------
    def arrays(self):
        d = np.concatenate(self.soup)
        return d

    def line_arrays(self):
        """Shells with smooth normals, for the inverted-hull ink line."""
        vs, ns, fs = [], [], []
        base = 0
        for item in self.lines:
            v, f = item[0], item[1]
            keys = np.round(v * 2000).astype(np.int64)
            _, first, inv = np.unique(keys, axis=0, return_index=True, return_inverse=True)
            inv = inv.reshape(-1)
            v = v[first]
            f = inv[f]
            f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]
            fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
            if len(item) == 2:
                mid = v.mean(0)
                flip = ((v[f].mean(1) - mid) * fn).sum(1) < 0
            else:
                flip = np.zeros(len(f), bool)
            f[flip] = f[flip][:, ::-1]
            fn[flip] *= -1
            n = np.zeros_like(v)
            for k in range(3):
                np.add.at(n, f[:, k], fn)
            n /= np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
            vs.append(v); ns.append(n); fs.append(f + base)
            base += len(v)
        return np.concatenate(vs), np.concatenate(ns), np.concatenate(fs)


def _basis(n):
    a = np.array([0.0, 1.0, 0.0]) if abs(n[1]) < 0.9 else np.array([1.0, 0.0, 0.0])
    u = np.cross(a, n)
    u /= np.linalg.norm(u)
    return u, np.cross(n, u)


def _facets(pts, merge):
    """Flat faces of a convex hull: [(outward normal, corner loop)]."""
    hull = ConvexHull(pts)
    eq = hull.equations
    used = np.zeros(len(eq), bool)
    out = []
    order = np.argsort(-_tri_area(pts, hull.simplices))
    for i in order:
        if used[i]:
            continue
        near = (eq[:, :3] @ eq[i, :3] > merge) & ~used
        used |= near
        ids = np.unique(hull.simplices[near])
        weights = _tri_area(pts, hull.simplices[near])
        normal = (eq[near, :3] * weights[:, None]).sum(0)
        normal /= max(np.linalg.norm(normal), 1e-12)
        loop = pts[ids]
        u, v = _basis(normal)
        q = np.stack([loop @ u, loop @ v], 1)
        try:
            h2 = ConvexHull(q)
            loop = loop[h2.vertices]
        except Exception:
            continue
        out.append((normal, loop))
    return out


def _tri_area(p, s):
    return 0.5 * np.linalg.norm(np.cross(p[s[:, 1]] - p[s[:, 0]], p[s[:, 2]] - p[s[:, 0]]), axis=1)


# -- baking and writing --------------------------------------------------
def bake_open_sky(data, extra=None, rays=48, reach=2.5, seed=3, chunk=60000):
    """Writes COLOR.b: the share of short rays from each vertex that get away."""
    import trimesh
    tris = data[:, :3].reshape(-1, 3, 3)
    every = tris if extra is None else np.concatenate([tris, extra.reshape(-1, 3, 3)])
    mesh = trimesh.Trimesh(every.reshape(-1, 3), np.arange(len(every) * 3).reshape(-1, 3), process=False)
    from trimesh.ray.ray_pyembree import RayMeshIntersector
    caster = RayMeshIntersector(mesh)
    rng = np.random.default_rng(seed)
    key = np.round(np.concatenate([data[:, :3] * 500, data[:, 3:6] * 20], 1)).astype(np.int64)
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    inv = inv.reshape(-1)
    pos, nor = data[first, :3], data[first, 3:6]
    # Pull the starting point a little towards the triangle's middle, so a
    # corner does not start inside its neighbour.
    mids = tris.mean(1)[first // 3]
    pos = pos + (mids - pos) * 0.12 + nor * 0.012
    z = rng.random(rays); t = rng.random(rays) * 2 * np.pi
    r = np.sqrt(z); local = np.stack([r * np.cos(t), r * np.sin(t), np.sqrt(1 - z)], 1)
    open_ = np.zeros(len(pos))
    a = np.where(np.abs(nor[:, 1:2]) < 0.9, [[0.0, 1.0, 0.0]], [[1.0, 0.0, 0.0]])
    u = np.cross(a, nor); u /= np.linalg.norm(u, axis=1)[:, None]
    v = np.cross(nor, u)
    for d in local:
        way = u * d[0] + v * d[1] + nor * d[2]
        for s in range(0, len(pos), chunk):
            o, w = pos[s:s + chunk], way[s:s + chunk]
            loc, ray, _ = caster.intersects_location(o, w, multiple_hits=False)
            clear = np.ones(len(o))
            if len(ray):
                dist = np.linalg.norm(loc - o[ray], axis=1)
                clear[ray] = np.clip(dist / reach, 0, 1)
            open_[s:s + chunk] += clear
    data[:, 8] = (open_ / rays)[inv]
    return data


def index(data):
    q = np.concatenate([np.round(data[:, :3] * 20000), np.round(data[:, 3:6] * 500), np.round(data[:, 6:10] * 255),
                        np.round(data[:, 10:14] * 5000)], 1).astype(np.int64)
    _, first, inv = np.unique(q, axis=0, return_index=True, return_inverse=True)
    return data[first], inv.reshape(-1)


class Glb:
    """Just enough of glTF 2.0 to hand meshes to Godot."""

    def __init__(self):
        self.bin = bytearray()
        self.doc = {"asset": {"version": "2.0", "generator": "Elemental Combat art/arena"}, "scene": 0,
                    "scenes": [{"nodes": []}], "nodes": [], "meshes": [], "accessors": [], "bufferViews": [], "buffers": []}
        self.stats = {}

    def _put(self, arr, target, ctype, kind, norm=False, bounds=False):
        while len(self.bin) % 4:
            self.bin.append(0)
        raw = arr.tobytes()
        self.doc["bufferViews"].append({"buffer": 0, "byteOffset": len(self.bin), "byteLength": len(raw), "target": target})
        self.bin += raw
        acc = {"bufferView": len(self.doc["bufferViews"]) - 1, "componentType": ctype, "count": len(arr), "type": kind}
        if norm:
            acc["normalized"] = True
        if bounds:
            acc["min"] = arr.min(0).tolist(); acc["max"] = arr.max(0).tolist()
        self.doc["accessors"].append(acc)
        return len(self.doc["accessors"]) - 1

    def _node(self, name, prim):
        self.doc["meshes"].append({"name": name, "primitives": [prim]})
        self.doc["nodes"].append({"name": name, "mesh": len(self.doc["meshes"]) - 1})
        self.doc["scenes"][0]["nodes"].append(len(self.doc["nodes"]) - 1)

    def add(self, name, data):
        v, idx = index(data)
        n = v[:, 3:6] / np.maximum(np.linalg.norm(v[:, 3:6], axis=1), 1e-9)[:, None]
        attrs = {
            "POSITION": self._put(v[:, :3].astype("<f4"), 34962, 5126, "VEC3", bounds=True),
            "NORMAL": self._put(n.astype("<f4"), 34962, 5126, "VEC3"),
            "COLOR_0": self._put(np.clip(np.round(v[:, 6:10] * 255), 0, 255).astype("u1"), 34962, 5121, "VEC4", norm=True),
            "TEXCOORD_0": self._put(v[:, 10:12].astype("<f4"), 34962, 5126, "VEC2"),
            "TEXCOORD_1": self._put(v[:, 12:14].astype("<f4"), 34962, 5126, "VEC2"),
        }
        i = self._put(idx.astype("<u4").reshape(-1), 34963, 5125, "SCALAR")
        self._node(name, {"attributes": attrs, "indices": i, "mode": 4})
        self.stats[name] = len(idx) // 3

    def add_line(self, name, v, n, f):
        attrs = {"POSITION": self._put(v.astype("<f4"), 34962, 5126, "VEC3", bounds=True),
                 "NORMAL": self._put(n.astype("<f4"), 34962, 5126, "VEC3")}
        i = self._put(f.astype("<u4").reshape(-1), 34963, 5125, "SCALAR")
        self._node(name, {"attributes": attrs, "indices": i, "mode": 4})
        self.stats[name] = len(f)

    def write(self, path):
        while len(self.bin) % 4:
            self.bin.append(0)
        self.doc["buffers"] = [{"byteLength": len(self.bin)}]
        js = json.dumps(self.doc, separators=(",", ":")).encode()
        js += b" " * (-len(js) % 4)
        with open(path, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(self.bin)))
            f.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
            f.write(struct.pack("<II", len(self.bin), 0x004E4942) + bytes(self.bin))
