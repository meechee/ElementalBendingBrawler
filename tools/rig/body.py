"""The shared skeleton and the pieces every fighter is assembled from.

Metres, Y up, facing -Z, the fighter's right hand is +X. Every bone's rest
rotation is identity, so a bone's rest is just the point it turns around.
Heads and hands are modelled in their own space and carried rigidly.
"""
import numpy as np
from sdf import *

ARM_DIR = V(0.64, -0.768, 0.0)
UPPER, FORE = 0.265, 0.245


class Body:
    """Joint positions plus the thicknesses that give a trade its silhouette."""

    def __init__(self, shoulder=1.0, hip=1.0, limb=1.0, chest=1.0, belly=1.0, tall=0.0, arm=None, neck=None, trap=0.0):
        self.shoulder, self.hip, self.limb, self.chest, self.belly = shoulder, hip, limb, chest, belly
        # Arms and neck follow the legs unless a trade asks for its own.
        self.arm_scale = limb if arm is None else arm
        self.neck_scale = (0.7 + 0.3 * limb) if neck is None else neck
        self.trap = trap
        t = tall
        j = {
            "hips": V(0, 0.93, 0), "spine": V(0, 1.03, 0), "chest": V(0, 1.18 + t * 0.5, 0),
            "neck": V(0, 1.435 + t, 0.012), "head": V(0, 1.505 + t, 0.0),
        }
        parent = {"hips": "", "spine": "hips", "chest": "spine", "neck": "chest", "head": "neck"}
        for s, sx in (("l", -1.0), ("r", 1.0)):
            m = V(sx, 1, 1)
            sh = V(0.185 * shoulder, 1.385 + t, 0.0)
            el = sh + ARM_DIR * UPPER
            wr = el + ARM_DIR * FORE
            j["clav_" + s] = V(0.035, 1.40 + t, 0.0) * m
            j["arm_" + s] = sh * m
            j["fore_" + s] = el * m
            j["hand_" + s] = wr * m
            j["thigh_" + s] = V(0.095 * hip, 0.90, 0) * m
            j["shin_" + s] = V(0.110 * hip, 0.49, -0.008) * m
            j["foot_" + s] = V(0.118 * hip, 0.085, 0.022) * m
            j["toe_" + s] = V(0.122 * hip, 0.030, -0.125) * m
            parent.update({"clav_" + s: "chest", "arm_" + s: "clav_" + s, "fore_" + s: "arm_" + s,
                           "hand_" + s: "fore_" + s, "thigh_" + s: "hips", "shin_" + s: "thigh_" + s,
                           "foot_" + s: "shin_" + s, "toe_" + s: "foot_" + s})
        self.j, self.parent = j, parent
        self.chains = []
        # The stretch of body each bone owns: used only for skin weights.
        self.seg = {
            "hips": (V(0, 0.84, 0), V(0, 1.00, 0)), "spine": (V(0, 1.05, 0), V(0, 1.16 + t * .5, 0)),
            "chest": (V(0, 1.21 + t * .5, 0), V(0, 1.40 + t, 0)), "neck": (V(0, 1.45 + t, 0.01), V(0, 1.50 + t, 0)),
            "head": (V(0, 1.53 + t, 0.06), V(0, 1.70 + t, 0.06)),
        }
        for s in "lr":
            self.seg["clav_" + s] = (j["clav_" + s] * V(2.2, 1, 1), j["arm_" + s] * V(0.80, 1, 1))
            self.seg["arm_" + s] = (j["arm_" + s] + (j["fore_" + s] - j["arm_" + s]) * 0.12, j["fore_" + s])
            self.seg["fore_" + s] = (j["fore_" + s], j["hand_" + s])
            self.seg["thigh_" + s] = (j["thigh_" + s] * V(1, 0.96, 1), j["shin_" + s])
            self.seg["shin_" + s] = (j["shin_" + s], j["foot_" + s])
            self.seg["foot_" + s] = (j["foot_" + s], j["toe_" + s])
            self.seg["toe_" + s] = (j["toe_" + s], j["toe_" + s] + V(0, -0.005, -0.07))

    def add_chain(self, name, parent, pts, radius=0.0, stiff=0.5):
        """A swinging strand (cloth panel, hair tail). Bones name0..nameN-1."""
        prev = parent
        for i in range(len(pts) - 1):
            b = "%s%d" % (name, i)
            self.j[b], self.parent[b] = np.asarray(pts[i], float), prev
            self.seg[b] = (np.asarray(pts[i], float), np.asarray(pts[i + 1], float))
            prev = b
        self.chains.append({"name": name, "parent": parent, "count": len(pts) - 1,
                            "tip": [float(x) for x in pts[-1]], "radius": radius, "stiff": stiff})

    def weights(self, verts, bones, soft=0.022):
        d = []
        for b in bones:
            a, e = self.seg[b]
            ab = e - a
            t = np.clip((verts - a) @ ab / max(ab @ ab, 1e-9), 0, 1)
            d.append(np.linalg.norm(verts - a - t[:, None] * ab, axis=1))
        d = np.stack(d, 1)
        w = np.exp(-(d - d.min(1, keepdims=True)) / soft)
        order = np.argsort(-w, axis=1)[:, :4]
        top = np.take_along_axis(w, order, 1)
        if order.shape[1] < 4:
            pad = 4 - order.shape[1]
            order = np.pad(order, ((0, 0), (0, pad)))
            top = np.pad(top, ((0, 0), (0, pad)))
        top[top < 0.03] = 0
        return order, top / top.sum(1, keepdims=True)

    # ---- anatomy --------------------------------------------------------
    def torso(self):
        s, h, c, b = self.shoulder, self.hip, self.chest, self.belly
        t = self.j["neck"][1] - 1.435
        parts = [
            ellipsoid((0, 0.915, 0.012), (0.158 * h, 0.115, 0.118 * (0.6 + 0.4 * b))),
            ellipsoid((0, 1.045, -0.004), (0.128 * b, 0.125, 0.098 * b)),
            ellipsoid((0, 1.235 + t, 0.0), (0.162 * c, 0.155, 0.112 * c)),
            ellipsoid((0.075 * c, 1.275 + t, -0.055), (0.085, 0.065, 0.058 * c)),
            ellipsoid((-0.075 * c, 1.275 + t, -0.055), (0.085, 0.065, 0.058 * c)),
            cone((-0.155 * s, 1.375 + t, 0.0), (0.155 * s, 1.375 + t, 0.0), 0.058 * self.limb, 0.058 * self.limb),
            cone((0.0, 1.40 + t, 0.012), (0, 1.45 + t, 0.012), 0.085, 0.056),
        ]
        if self.trap > 0:
            # The slope from the neck to the shoulder that a lifter has.
            for sx in (-1, 1):
                parts.append(cone((sx * 0.035, 1.468 + t, 0.022), (sx * 0.165 * s, 1.405 + t, 0.012), 0.046 * self.trap, 0.050 * self.trap))
        return union(parts, 0.075)

    def neck(self):
        t = self.j["neck"][1] - 1.435
        return cone((0, 1.40 + t, 0.016), (0, 1.555 + t, 0.004), 0.056 * self.neck_scale, 0.050 * self.neck_scale)

    def arm(self, s, extra=0.0):
        j, l = self.j, self.arm_scale
        a, e, w = j["arm_" + s], j["fore_" + s], j["hand_" + s]
        d = (w - e) / np.linalg.norm(w - e)
        up = (e - a)
        return union([
            ball(a + up * 0.06, 0.064 * l + extra),
            chain([a, a + up * 0.45, e], [0.053 * l + extra, 0.053 * l + extra, 0.040 * l + extra], 0.02),
            chain([e, e + d * 0.075, w, w + d * 0.012], [0.040 * l + extra, 0.047 * l + extra, 0.031 * l + extra, 0.030 * l + extra], 0.02),
        ], 0.03)

    def leg(self, s, extra=0.0):
        j, l = self.j, self.limb
        a, k, f = j["thigh_" + s], j["shin_" + s], j["foot_" + s]
        calf = lerp(k, f, 0.32) + V(0, 0, 0.018)
        return union([
            chain([a, lerp(a, k, 0.35), k], [0.085 * l + extra, 0.080 * l + extra, 0.054 * l + extra], 0.03),
            chain([k, calf, lerp(k, f, 0.8), f], [0.052 * l + extra, 0.056 * l + extra, 0.036 * l + extra, 0.036 * l + extra], 0.03),
        ], 0.03)

    def foot(self, s, extra=0.0):
        f, t = self.j["foot_" + s], self.j["toe_" + s]
        sx = -1 if s == "l" else 1
        shape = union([
            cone(f + V(0, 0, 0), f + V(0, -0.035, 0.030), 0.036 + extra, 0.038 + extra),
            cone(f + V(0, -0.030, -0.02), t + V(0, 0.012, 0), 0.040 + extra, 0.036 + extra),
            ellipsoid(t + V(0.004 * sx, 0.004, -0.035), (0.046 + extra, 0.030 + extra, 0.062 + extra)),
        ], 0.035)
        return clip(shape, plane((0, 0.004, 0), (0, -1, 0)), 0.012)


# ---- hands ---------------------------------------------------------------
# Hand space: wrist at the origin, fingers along -Y, palm facing -Z. This is
# the left hand, thumb on -X; the right hand is the mirror image.
def hand(shape, size=1.0):
    k = 0.012
    palm = union([ellipsoid((0, -0.052, 0.002), (0.043, 0.052, 0.022)), cone((0, 0.012, 0), (0, -0.03, 0), 0.029, 0.032)], 0.02)
    xs = [-0.030, -0.010, 0.010, 0.029]
    lens = [0.072, 0.080, 0.074, 0.058]
    parts = [palm]
    fist = []
    if shape == "fist":
        for i, x in enumerate(xs):
            y0 = -0.086 + abs(i - 1) * 0.003
            fist.append(chain([V(x, y0 + 0.004, 0.012), V(x, y0 - 0.014, -0.014), V(x, y0 + 0.020, -0.034), V(x, y0 + 0.040, -0.024)],
                              [0.0135, 0.0135, 0.0125, 0.0115], 0.006))
        thumb = chain([V(-0.034, -0.030, -0.008), V(-0.044, -0.062, -0.030), V(-0.010, -0.074, -0.049)], [0.016, 0.0140, 0.0125], 0.01)
    elif shape == "palm":  # open palm, fingers together, slight cup
        for i, x in enumerate(xs):
            a = V(x, -0.088, 0.002)
            fist.append(chain([a, a + V(x * 0.10, -lens[i] * 0.52, 0.000), a + V(x * 0.16, -lens[i], -0.008)], [0.0128, 0.0118, 0.0095], 0.006))
        thumb = chain([V(-0.032, -0.026, -0.004), V(-0.056, -0.056, -0.014), V(-0.058, -0.088, -0.016)], [0.016, 0.0130, 0.0105], 0.01)
    elif shape == "claw":  # tiger claw: spread and hooked
        for i, x in enumerate(xs):
            a = V(x * 1.12, -0.088, 0.002)
            fist.append(chain([a, a + V(x * 0.45, -0.036, 0.010), a + V(x * 0.62, -0.060, -0.018), a + V(x * 0.60, -0.054, -0.042)],
                              [0.0132, 0.0124, 0.0112, 0.0092], 0.006))
        thumb = chain([V(-0.034, -0.026, -0.006), V(-0.064, -0.050, -0.018), V(-0.066, -0.070, -0.044)], [0.016, 0.0132, 0.0100], 0.01)
    else:  # loose: relaxed curl
        for i, x in enumerate(xs):
            a = V(x, -0.086, 0.004)
            fist.append(chain([a, a + V(x * 0.05, -0.032, -0.006), a + V(x * 0.05, -0.050, -0.030)], [0.0130, 0.0120, 0.0100], 0.006))
        thumb = chain([V(-0.032, -0.026, -0.006), V(-0.050, -0.056, -0.024), V(-0.040, -0.080, -0.036)], [0.016, 0.0132, 0.0108], 0.01)
    fingers = union(fist, 0.0035)
    f = union([union([palm, thumb], 0.014), fingers], k)
    if size == 1.0:
        return f
    return lambda p: f(p / size) * size


# ---- head ----------------------------------------------------------------
# Head space: origin at the head joint (base of the skull), chin near y = 0.
def head(jaw=1.0, cheek=1.0, nose=1.0, narrow=1.0, ears=True):
    skull = union([
        ellipsoid((0, 0.148, 0.010), (0.089 * narrow, 0.100, 0.104)),
        ellipsoid((0, 0.070, -0.020), (0.076 * jaw * narrow, 0.076, 0.078)),
        cone((-0.019 * jaw, 0.014, -0.066), (0.019 * jaw, 0.014, -0.066), 0.023 * jaw, 0.023 * jaw),
        ellipsoid((0.040 * narrow, 0.082, -0.054), (0.030 * cheek, 0.028, 0.032)),
        ellipsoid((-0.040 * narrow, 0.082, -0.054), (0.030 * cheek, 0.028, 0.032)),
    ], 0.035)
    # A shallow plane for the eyes keeps the brow and cheek reading as shapes.
    skull = cut(skull, ellipsoid((0, 0.106, -0.118), (0.085, 0.019, 0.026)), 0.03)
    n = union([cone((0, 0.112, -0.090), (0, 0.078, -0.1110 - 0.004 * nose), 0.0060, 0.0100 * nose),
               ellipsoid((0, 0.073, -0.103), (0.0150 * nose, 0.0085, 0.0110))], 0.012)
    if not ears:
        return union([skull, n], 0.016)
    side = [ellipsoid((sx * 0.087 * narrow, 0.098, 0.018), (0.011, 0.030, 0.019), euler(-12, sx * 18, 0)) for sx in (-1, 1)]
    return union([union([skull, n], 0.016)] + side, 0.010)


# A drawn jaw drops more than it swings, so its hinge is put low and far
# behind the head: the whole lower face goes down and only a little back.
# The lips part along the line from the hinge to the mouth. (y, z) in head
# space.
JAW_HINGE = np.array([0.062, 0.150])
JAW_MOUTH = np.array([0.0440, -0.105])


def _below_lips(yz):
    """Metres below the closed mouth line, for (y, z) measured from the hinge."""
    d = JAW_MOUTH - JAW_HINGE
    return yz @ (np.array([d[1], -d[0]]) / np.linalg.norm(d))


def _jaw_back(p, angle):
    """Where each point was before the jaw swung open by `angle`, as (y, z)
    measured from the hinge."""
    yz = p[:, 1:3] - JAW_HINGE
    c, sn = np.cos(angle), np.sin(angle)
    return np.column_stack([yz[:, 0] * c - yz[:, 1] * sn, yz[:, 0] * sn + yz[:, 1] * c])


def _lip_arc(x, width, drop):
    """How far the lower lip rises towards the corners of an open mouth, so
    the opening is flat on top and round below instead of a letterbox."""
    return drop * np.minimum((np.abs(x) / width) ** 2.4, 1.0)


def jaw_drop(degrees):
    """How far the lower lip travels, in metres."""
    return float(np.linalg.norm(JAW_MOUTH - JAW_HINGE) * np.radians(degrees))


def jaw_open(f, degrees, width=0.036, lower=None):
    """A beard or a lower face with the jaw dropped, for a shout: everything
    below the lips goes down with the jaw. Between the corners of the mouth
    the lips part and leave a gap; out on the cheeks the shape stretches
    instead, because cheeks do. `lower` is the shape to use for the part
    that travels, when it should differ from `f`: a beard that goes down
    with the jaw has to start higher on the cheek, or it leaves them bare."""
    a = np.radians(degrees)
    drop = jaw_drop(degrees)
    moved = lower or f

    def g(p):
        below = _below_lips(p[:, 1:3] - JAW_HINGE)
        back = _jaw_back(p, a)
        was_below = _below_lips(back) + _lip_arc(p[:, 0], width, drop)
        parted = np.minimum(smax(f(p), below, 0.003),
                            smax(moved(np.column_stack([p[:, 0], back + JAW_HINGE])), -was_below, 0.003))
        # Cheeks: turn each point back by as much of the swing as it took
        # part in. The top edge stays where it grows; the stretch is lower.
        part = _jaw_back(p, a * smoothstep(0.004, 0.030, below))
        stretched = f(np.column_stack([p[:, 0], part + JAW_HINGE]))
        u = smoothstep(width - 0.004, width + 0.006, np.abs(p[:, 0]))
        return parted * (1 - u) + stretched * u
    return g


def jaw_gap(skin, degrees, width=0.036, proud=0.0070, top=0.0, bottom=None, lip=0.0):
    """The inside of an open mouth as a solid: a thin dark layer on the skin
    between the parted lips, and `lip` metres on down behind the lower one,
    where a gap in a beard would show it. `top` and `bottom` (metres below
    the upper lip) cut a slice of it, for a row of teeth."""
    a = np.radians(degrees)
    drop = jaw_drop(degrees)

    def g(p):
        below = _below_lips(p[:, 1:3] - JAW_HINGE)
        was_below = _below_lips(_jaw_back(p, a)) + _lip_arc(p[:, 0], width, drop) - lip
        d = np.maximum(-below + 0.0006 + top, was_below + 0.0006)
        if bottom is not None:
            d = np.maximum(d, below - bottom)
        s = skin(p)
        return np.maximum(np.maximum(d, np.abs(p[:, 0]) - width), np.maximum(s - proud, -(s + 0.004)))
    return g


def egg_normals(v, n, keep=0.35):
    """Light a face as one smooth egg. A real face has a dozen small planes
    and each one would make its own sliver of shadow; cel animation paints
    one clean shadow shape instead. `keep` is how much of the modelled
    surface still shows through."""
    # Wider than the head, so the front of the face is one plane of light and
    # shadow only takes the far cheek and under the jaw.
    e = (v - V(0, 0.118, 0.004)) / (V(0.150, 0.135, 0.104) ** 2)
    e /= np.linalg.norm(e, axis=1, keepdims=True)
    out = n * keep + e * (1.0 - keep)
    return out / np.linalg.norm(out, axis=1, keepdims=True)


def project(f, xy, lift=0.0014):
    """Drop face-plane points onto the head and lift them just off the skin."""
    p = np.column_stack([xy, np.full(len(xy), -0.2)])
    for _ in range(40):
        p[:, 2] += np.clip(f(p), -0.02, 0.05) * 0.8
    n = gradient(f, p, 0.004)
    return p + n * lift, n


def band(f, x0, x1, top, bottom, nu=14, nv=4, lift=0.0014):
    """A drawn face feature: everything between two curves over u in 0..1."""
    u = np.linspace(0, 1, nu)
    x = lerp(x0, x1, u)
    yt, yb = np.broadcast_to(top(u), u.shape), np.broadcast_to(bottom(u), u.shape)
    w = np.linspace(0, 1, nv)
    xy = np.stack([np.repeat(x, nv), (yt[:, None] + (yb - yt)[:, None] * w).ravel()], 1)
    v, n = project(f, xy, lift)
    t = []
    for i in range(nu - 1):
        for k in range(nv - 1):
            a, b, c, d = i * nv + k, (i + 1) * nv + k, i * nv + k + 1, (i + 1) * nv + k + 1
            t += [(a, b, c), (b, d, c)]
    t = np.array(t)
    fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    flip = (fn * n[t].mean(1)).sum(1) > 0
    t[flip] = t[flip][:, ::-1]
    return v, n, t


def faces(f, brow=1.0, lid=0.0, wide=1.0, lash=1.0, beard=False, solid_mouth=False):
    """Every expression as {name: [(material, v, n, t)...]}. Drawn, not modelled.
    With `solid_mouth` the shout has no drawn mouth: the model has a jaw that
    opens and brings its own."""
    out = {}
    ex, ew, eh, ey = 0.0385, 0.0245 * wide, 0.0152, 0.1035
    for name, o in {
        "calm": dict(open=1.0, tilt=0.0, raise_=0.0, mouth="line"),
        "fierce": dict(open=0.82, tilt=0.0075, raise_=-0.0050, mouth="set"),
        "shout": dict(open=0.92, tilt=0.0090, raise_=-0.0040, mouth="open"),
        "pain": dict(open=0.0, tilt=-0.0060, raise_=0.0010, mouth="grit"),
        "out": dict(open=0.0, tilt=-0.0040, raise_=0.0050, mouth="slack"),
    }.items():
        parts = []
        for sx in (-1, 1):
            # u runs from the inner corner to the outer corner.
            xi, xo = sx * (ex - ew), sx * (ex + ew)
            op = o["open"]
            slant = 0.0035
            tilt = o["tilt"]
            up = lambda u: ey + slant * u + eh * op * np.sin(np.pi * u ** 0.85) ** 0.72 * (1 - lid) - np.maximum(tilt, 0) * 0.35 * (1 - u) * op
            lo = lambda u: ey + slant * u - eh * 0.72 * op * np.sin(np.pi * u ** 1.15) ** 0.8
            if op > 0:
                parts.append(("eye", *band(f, xi, xo, up, lo, 16, 5, 0.0008)))
                r, cx, cy = 0.0122, ex + 0.0008, ey + 0.0015
                for mat, rad, lift, dy in (("iris", r, 0.0014, 0), ("pupil", r * 0.52, 0.0019, 0)):
                    u0, u1 = (cx - rad - (ex - ew)) / (2 * ew), (cx + rad - (ex - ew)) / (2 * ew)
                    g = lambda q: u0 + (u1 - u0) * q
                    circ = lambda q: np.sqrt(np.clip(1 - (2 * q - 1) ** 2, 0, 1)) * rad * 1.12
                    parts.append((mat, *band(f, sx * (cx - rad), sx * (cx + rad),
                                             lambda q: np.maximum(np.minimum(cy + circ(q), up(g(q))), lo(g(q))),
                                             lambda q: np.minimum(np.maximum(cy - circ(q), lo(g(q))), up(g(q))), 14, 4, lift)))
                # One catch light, same side on both eyes.
                parts.append(("glint", *band(f, sx * cx - 0.0060, sx * cx - 0.0014, lambda q: cy + 0.0062 + 0.0022 * np.sin(np.pi * q),
                                             lambda q: cy + 0.0062 - 0.0026 * np.sin(np.pi * q), 8, 3, 0.0024)))
            th = lambda u: 0.0016 + 0.0030 * lash * u ** 0.8
            closed = lambda u: ey - 0.002 + (0.0045 if o["mouth"] == "grit" else -0.0045) * np.sin(np.pi * u)
            lt = up if op > 0 else closed
            parts.append(("line", *band(f, xi - sx * 0.0012, xo + sx * 0.0040, lambda u: lt(u) + th(u), lambda u: lt(u) - 0.0006, 16, 3, 0.0022)))
            if op > 0:
                parts.append(("crease", *band(f, sx * (ex - ew * 0.2), sx * (ex + ew * 0.8), lambda u: lo(0.4 + 0.5 * u) + 0.0004, lambda u: lo(0.4 + 0.5 * u) - 0.0010, 8, 2, 0.0016)))
            by = 0.1310 + o["raise_"]
            bt = 0.0052 * brow
            bc = lambda u: by - tilt * (1 - u) * 1.5 + 0.0055 * np.sin(np.pi * u * 0.8) + (0.003 * u)
            parts.append(("brow", *band(f, sx * 0.0125, sx * 0.0640, lambda u: bc(u) + bt * (1 - 0.75 * u), lambda u: bc(u) - bt * 0.62 * (1 - 0.9 * u), 14, 3, 0.0030)))
        my = 0.0425
        m = o["mouth"]
        if m in ("line", "set"):
            w, c = (0.0175, 0.0012) if m == "line" else (0.0190, -0.0022)
            parts.append(("line", *band(f, -w, w, lambda u: my + c * (2 * u - 1) ** 2 + 0.0013 * np.sin(np.pi * u), lambda u: my + c * (2 * u - 1) ** 2 - 0.0013 * np.sin(np.pi * u) - 0.0002, 16, 2, 0.0018)))
        elif not (m == "open" and solid_mouth):
            w, hi_, lo_ = {"open": (0.0225, 0.0065, 0.0190), "grit": (0.0235, 0.0060, 0.0075), "slack": (0.0130, 0.0040, 0.0085)}[m]
            sq = 0.45 if m != "slack" else 0.8
            arch = lambda u: np.sin(np.pi * np.clip(u, 0, 1)) ** sq
            parts.append(("line", *band(f, -w - 0.0014, w + 0.0014, lambda u: my + hi_ * arch(u) + 0.0014, lambda u: my - lo_ * arch(u) - 0.0014, 20, 4, 0.0016)))
            parts.append(("mouth", *band(f, -w, w, lambda u: my + hi_ * arch(u), lambda u: my - lo_ * arch(u), 20, 4, 0.0022)))
            if m == "open":
                parts.append(("eye", *band(f, -w * 0.82, w * 0.82, lambda u: my + hi_ * arch(0.09 + 0.82 * u) - 0.0002, lambda u: my + hi_ * arch(0.09 + 0.82 * u) - 0.0050, 16, 3, 0.0027)))
            if m == "grit":
                parts.append(("eye", *band(f, -w * 0.90, w * 0.90, lambda u: my + hi_ * arch(0.05 + 0.9 * u) * 0.86, lambda u: my - lo_ * arch(0.05 + 0.9 * u) * 0.84, 18, 3, 0.0027)))
                parts.append(("line", *band(f, -w * 0.88, w * 0.88, lambda u: my + 0.0002 + 0 * u, lambda u: my - 0.0010 + 0 * u, 16, 2, 0.0031)))
        # A small drawn shadow under the nose.
        parts.append(("crease", *band(f, -0.0075, 0.0075, lambda u: 0.0665 + 0.0002 * u, lambda u: 0.0665 - 0.0022 * np.sin(np.pi * u), 8, 2, 0.0018)))
        out[name] = parts
    return out
