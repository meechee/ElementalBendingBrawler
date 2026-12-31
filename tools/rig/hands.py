"""Hands, drawn five ways. See body.py for the space they are
modelled in: wrist at the origin, fingers along -Y, palm facing -Z, thumb on
-X. This is the left hand; the right one is its mirror image.
"""
import numpy as np
from sdf import *
from ink import ink, hatch, land

XS = (-0.0310, -0.0105, 0.0105, 0.0300)
LENGTHS = (0.076, 0.085, 0.079, 0.063)
KNUCKLE = (-0.088, -0.093, -0.090, -0.081)

# For each hand: how far each finger bends at its three joints (degrees,
# towards the palm), how far the fingers fan out, and the thumb's line.
SHAPES = {
    "fist": {"bend": [(82, 92, 60)] * 4, "fan": 0.0,
             "thumb": [(-0.034, -0.030, -0.010), (-0.045, -0.060, -0.034), (-0.012, -0.079, -0.056)]},
    "palm": {"bend": [(-16, 6, 4), (-10, 5, 4), (-11, 8, 5), (-18, 9, 6)], "fan": 1.0,
             "thumb": [(-0.032, -0.024, -0.006), (-0.070, -0.046, -0.016), (-0.094, -0.074, -0.014)]},
    # Every finger thrown wide, for the drawing where a push lands.
    "spread": {"bend": [(-20, 4, 4), (-13, 3, 3), (-13, 6, 4), (-17, 9, 8)], "fan": 1.8,
               "thumb": [(-0.034, -0.022, -0.006), (-0.078, -0.040, -0.014), (-0.112, -0.060, -0.012)]},
    "claw": {"bend": [(8, 56, 40), (4, 58, 42), (6, 58, 42), (2, 54, 40)], "fan": 0.85,
             "thumb": [(-0.034, -0.026, -0.008), (-0.070, -0.046, -0.024), (-0.070, -0.070, -0.052)]},
    "loose": {"bend": [(24, 34, 22), (28, 38, 24), (32, 40, 26), (34, 42, 28)], "fan": 0.15,
              "thumb": [(-0.032, -0.026, -0.008), (-0.052, -0.056, -0.026), (-0.044, -0.082, -0.038)]},
}


def _finger(i, bend, fan):
    """Joint positions of one finger, knuckle first, and its sideways axis."""
    x, y = XS[i], KNUCKLE[i]
    lean = np.radians((i - 1.35) * 11.0 * fan)
    along = [0.44, 0.31, 0.25]
    p = [V(x, y, 0.004)]
    a = 0.0
    side = V(np.cos(lean), np.sin(lean), 0)
    down = V(np.sin(lean), -np.cos(lean), 0)
    for k in range(3):
        a += np.radians(bend[k])
        p.append(p[-1] + (down * np.cos(a) + V(0, 0, -1) * np.sin(a)) * LENGTHS[i] * along[k])
    return p, side


def build(shape, size=1.0):
    """The solid, and the ink that goes on it."""
    o = SHAPES[shape]
    girth = (0.0142, 0.0148, 0.0142, 0.0126)
    fingers, bones = [], []
    for i in range(4):
        p, side = _finger(i, o["bend"][i], o["fan"])
        bones.append((p, side))
        r = girth[i]
        # Square-ended working fingers: a little thick at each joint.
        parts = [cone(p[0], p[1], r * 1.02, r * 0.96), cone(p[1], p[2], r * 1.00, r * 0.90), cone(p[2], p[3], r * 0.94, r * 0.78),
                 ball(p[1], r * 1.05), ball(p[2], r * 0.99)]
        fingers.append(union(parts, 0.004))
    palm = union([
        box((0.000, -0.056, 0.002), (0.041, 0.036, 0.0175), 0.0165),
        cone((0, 0.014, 0), (0, -0.030, 0), 0.0275, 0.0320),
        ellipsoid((-0.024, -0.040, -0.010), (0.021, 0.032, 0.017), euler(0, 0, 18)),   # ball of the thumb
        ellipsoid((0.028, -0.042, -0.008), (0.016, 0.034, 0.015)),                      # heel of the hand
        ellipsoid((0.000, -0.082, -0.002), (0.041, 0.013, 0.0165)),                     # pads under the fingers
    ], 0.016)
    if shape == "fist":
        palm = union([palm, ellipsoid((0, -0.070, -0.012), (0.036, 0.028, 0.022))], 0.012)
    t = [V(*q) for q in o["thumb"]]
    thumb = union([cone(t[0], t[1], 0.0190, 0.0150), cone(t[1], t[2], 0.0148, 0.0108), ball(t[1], 0.0156)], 0.006)
    solid = union([union([palm, thumb], 0.012), union(fingers, 0.0022)], 0.009)
    f = solid if size == 1.0 else (lambda p: solid(p / size) * size)
    return f, _lines(shape, f, bones, t, size)


def _on(f, points, way):
    """Points near the hand, dropped onto it along `way`."""
    p = np.asarray(points, float)
    d = np.asarray(way, float)
    d = d / np.linalg.norm(d)
    return land(f, p - d * 0.05, np.tile(d, (len(p), 1)))


def _stroke(f, pts, way, w, size, n=9, head=0.4, tail=0.9):
    from ink import curve, strip, swell
    p, nn = _on(f, curve(np.asarray(pts, float) * size, n), way)
    v, vn, t = strip(p, nn, w * size * swell(np.linspace(0, 1, n), head, tail), 0.0008)
    return "ink", v, vn, t


def _lines(shape, f, bones, thumb, size):
    out = []
    palm_way, back_way = V(0, 0, 1), V(0, 0, -1)
    girth = (0.0142, 0.0148, 0.0142, 0.0126)
    for i, (p, side) in enumerate(bones):
        for k in (1, 2):
            along = p[k + 1] - p[k - 1]
            along /= np.linalg.norm(along)
            inner = np.cross(side, along)      # towards the palm side of the finger
            if inner @ V(0, 0, -1) < 0 and shape in ("palm", "spread", "loose"):
                inner = -inner
            r = girth[i]
            if shape != "fist":
                # Two short creases where the finger bends, palm side.
                for off, reach in ((0.0, 0.92), (0.0040, 0.60)):
                    c = p[k] + along * off
                    out.append(_stroke(f, [c - side * r * reach + inner * r, c + inner * r * 1.1, c + side * r * reach + inner * r], -inner, 0.0019, size))
            # A knuckle's wrinkle on the back.
            c = p[k]
            out.append(_stroke(f, [c - side * r * 0.60 - inner * r, c - inner * r * 1.1 + along * 0.0016, c + side * r * 0.60 - inner * r], inner, 0.0018, size))
        # The nail.
        tip = p[3]
        along = p[3] - p[2]
        along /= np.linalg.norm(along)
        inner = np.cross(side, along)
        if inner @ V(0, 0, -1) < 0 and shape in ("palm", "spread", "loose"):
            inner = -inner
        r = girth[i] * 0.72
        c = tip - along * 0.004
        out.append(_stroke(f, [c - side * r * 0.75 + along * 0.007 - inner * r, c - side * r * 0.78 - along * 0.005 - inner * r, c - along * 0.0085 - inner * r * 1.1,
                               c + side * r * 0.78 - along * 0.005 - inner * r, c + side * r * 0.75 + along * 0.007 - inner * r], inner, 0.0019, size, 12, 0.5, 0.3))
    if shape in ("palm", "spread", "claw", "loose"):
        # The three lines of a palm, and the crease round the thumb's ball.
        out.append(_stroke(f, [(-0.030, -0.074, -0.03), (-0.010, -0.066, -0.03), (-0.003, -0.044, -0.03), (-0.010, -0.018, -0.03)], palm_way, 0.0032, size, 14, 0.4))
        out.append(_stroke(f, [(-0.030, -0.078, -0.03), (-0.004, -0.070, -0.03), (0.026, -0.052, -0.03)], palm_way, 0.0028, size, 12, 0.3))
        out.append(_stroke(f, [(0.036, -0.074, -0.03), (0.014, -0.076, -0.03), (-0.010, -0.088, -0.03)], palm_way, 0.0026, size, 12, 0.3))
        out.append(_stroke(f, [(0.024, -0.012, -0.03), (0.018, -0.026, -0.03), (0.019, -0.040, -0.03)], palm_way, 0.0020, size, 8, 0.3))
    # Sinews on the back, running to the knuckles.
    for i in range(4):
        x, y = XS[i], KNUCKLE[i]
        out.append(_stroke(f, [(x * 0.94, y + 0.004, 0.04), (x * 0.74, y + 0.024, 0.04), (x * 0.55, y + 0.046, 0.04)], back_way, 0.0020 if i in (0, 3) else 0.0024, size, 8, 0.15))
    # The thumb's joint and nail.
    d = thumb[2] - thumb[1]
    d /= np.linalg.norm(d)
    side = np.cross(d, V(0, 0, 1))
    side /= np.linalg.norm(side)
    for sgn, way in ((-1.0, palm_way), (1.0, back_way)):
        c = thumb[1] + V(0, 0, sgn * 0.014)
        out.append(_stroke(f, [c - side * 0.009, c + d * 0.001, c + side * 0.009], way, 0.0020, size))
    return out
