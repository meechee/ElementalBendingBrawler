"""The red columns and the stone dragons carved round them.

A dragon is one long limb wound round the shaft, with a crest of fins, four
short legs and a head that looks in over the floor. Everything is our own
design: no two scales come from a picture.
"""
import numpy as np

from stonekit import Kit, TAU

SHAFT = 0.46      # radius of the lacquered shaft
HEIGHT = 7.15
BASE_TOP = 0.98


def column(seed=400):
    """Returns (stone, lacquer): the drums and cap, and the shaft."""
    k = Kit(seed)
    k.lathe([(0.0, 0.0), (0.76, 0.0), (0.79, 0.04), (0.79, 0.22), (0.74, 0.27)], 24, 0.45, growth=0.25, wobble=0.012)
    k.lathe([(0.60, 0.27), (0.71, 0.29), (0.75, 0.37), (0.73, 0.47), (0.66, 0.55), (0.58, 0.57)], 24, 0.6, growth=0.15, wobble=0.01)
    k.lathe([(0.52, 0.57), (0.61, 0.59), (0.63, 0.70), (0.60, 0.84), (0.53, 0.94), (0.48, BASE_TOP), (0.30, BASE_TOP)], 24, 0.5, wobble=0.01)
    # Lotus petals cut into the upper drum.
    for i in range(10):
        a = (i + 0.5) / 10 * TAU
        out = np.array([np.sin(a), 0, np.cos(a)]); side = np.array([np.cos(a), 0, -np.sin(a)])
        pts = [out * r + side * w + [0, y, 0] for r, w, y in
               ((0.57, 0.13, 0.60), (0.57, -0.13, 0.60), (0.65, 0.14, 0.70), (0.65, -0.14, 0.70), (0.635, 0.075, 0.82), (0.635, -0.075, 0.82), (0.58, 0.0, 0.92), (0.51, 0.0, 0.75))]
        k.solid(np.array(pts), tone=0.62, chamfer=0.012, ink=False, merge=0.9)
    top = HEIGHT
    k.lathe([(0.42, top - 0.62), (0.53, top - 0.60), (0.55, top - 0.52), (0.53, top - 0.44), (0.47, top - 0.42)], 20, 0.35)
    k.lathe([(0.44, top - 0.14), (0.57, top - 0.10), (0.62, top), (0.57, top + 0.08), (0.34, top + 0.12)], 20, 0.35)
    k.lathe([(0.27, top + 0.12), (0.30, top + 0.22), (0.19, top + 0.32), (0.25, top + 0.44), (0.22, top + 0.56), (0.10, top + 0.72), (0.0, top + 0.90)], 12, 0.3)
    r = Kit(seed + 1)
    ys = np.linspace(BASE_TOP - 0.04, top - 0.1, 9)
    r.lathe([(SHAFT + 0.015 * np.cos(y * 1.3), y) for y in ys], 24, 0.5)
    return k, r


def _path(turns, y0, y1, n, flip):
    """The spine: up round the shaft, swinging out on the bends."""
    t = np.linspace(0, 1, n)
    a = flip * (t * turns * TAU + 0.35 * np.sin(t * turns * TAU * 2.0)) + (0.0 if flip > 0 else 0.0)
    y = y0 + (y1 - y0) * (t + 0.035 * np.sin(t * TAU * turns * 2.0 + 0.6))
    return t, a, y


def dragon(seed=410, flip=1.0):
    """Wound round the shaft from the foot up; the head faces the floor's
    middle, which is -Z here, and leans out from the column."""
    k = Kit(seed)
    rng = k.rng
    turns, n = 2.35, 190
    t, a, y = _path(turns, 1.10, 5.55, n, flip)
    # The spine ends in front, a little to one side.
    a = a - a[-1] + np.pi - flip * 0.42
    girth = np.interp(t, [0, 0.05, 0.25, 0.6, 0.85, 0.94, 1.0], [0.03, 0.08, 0.175, 0.235, 0.215, 0.165, 0.15])
    off = SHAFT + girth * 0.62 + 0.05 * np.maximum(np.sin(t * TAU * turns * 1.5), 0) * (t > 0.15)
    lead = np.clip((t - 0.93) / 0.07, 0, 1)
    off += lead ** 1.5 * 0.40
    P = np.stack([np.sin(a) * off, y + lead * 0.16, np.cos(a) * off], 1)
    radial = np.stack([np.sin(a), np.zeros(n), np.cos(a)], 1)
    T = np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]
    crest = radial * 0.75 + np.cross(T, radial) * (-0.75 * flip)
    k.tube(P, girth, 12, 0.55, growth=1.0, up=crest)
    crest -= T * (crest * T).sum(1)[:, None]; crest /= np.linalg.norm(crest, axis=1)[:, None]
    # A crest of fins, each one leaning back along the body.
    along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    for s in np.arange(0.5, along[-1] - 0.25, 0.19):
        i = min(int(np.searchsorted(along, s)), n - 2)
        g = girth[i]
        foot = P[i] + crest[i] * g * 0.86
        high = (0.09 + g * 0.72) * rng.uniform(0.85, 1.15)
        side = np.cross(T[i], crest[i])
        pts = [foot + T[i] * 0.095, foot - T[i] * 0.085, foot + side * 0.028, foot - side * 0.028,
               foot + crest[i] * high * 0.55 - T[i] * 0.055, foot + crest[i] * high - T[i] * 0.16]
        k.solid(np.array(pts), tone=0.78, chamfer=0.006, ink=False, merge=0.9)
    # Legs: two pairs, gripping the shaft.
    for at, way in ((0.83, 1.0), (0.77, -1.0), (0.45, 1.0), (0.39, -1.0)):
        i = int(at * (n - 1))
        _leg(k, P[i], a[i], y[i], girth[i], way * flip, way)
    _head(k, P[-1], flip)
    return k


def _on_shaft(a, y, r):
    return np.array([np.sin(a) * r, y, np.cos(a) * r])


def _leg(k, root, a, y, girth, way, rise):
    """Thigh, shin and a four-toed foot spread on the lacquer."""
    reach = 0.62 * way
    hip = _on_shaft(a, y, SHAFT + girth * 0.9)
    knee = _on_shaft(a + reach * 0.62, y + 0.17 * rise + 0.05, SHAFT + 0.24)
    ankle = _on_shaft(a + reach * 1.25, y - 0.12 + 0.1 * rise, SHAFT + 0.10)
    mid = [hip, (hip * 0.5 + knee * 0.5) * 1.03, knee, knee * 0.45 + ankle * 0.55, ankle]
    mid = [np.asarray(p) for p in mid]
    k.tube(mid, [girth * 0.62, 0.125, 0.098, 0.066, 0.066], 8, 0.52, growth=1.0, up=np.array([np.sin(a), 0, np.cos(a)]))
    # Tuft at the elbow.
    for j in range(3):
        tip = knee * 1.0 + np.array([0, 0.10 + 0.06 * j, 0]) + (knee - ankle) * (0.35 + 0.2 * j)
        k.tube([knee, knee * 0.5 + tip * 0.5 + [0, 0.03, 0], tip], [0.035, 0.026, 0.002], 5, 0.75, ink=False)
    b = a + reach * 1.25
    for j, spread in enumerate((-0.17, -0.04, 0.09, 0.21)):
        turn = b + way * (0.16 + 0.05 * (j % 2)) if j < 3 else b - way * 0.14
        p1 = _on_shaft(b + spread * 0.35 + way * 0.05, ankle[1] + spread * 0.55 - 0.02, SHAFT + 0.105)
        p2 = _on_shaft(turn + way * 0.05, ankle[1] + spread * 1.0 - 0.03, SHAFT + 0.075)
        p3 = _on_shaft(turn + way * 0.17, ankle[1] + spread * 1.15 - 0.09, SHAFT + 0.012)
        k.tube([ankle, p1, p2, p3], [0.045, 0.040, 0.030, 0.003], 6, 0.62, up=(0, 1, 0))


def _head(k, neck, flip):
    """Long jaws, a heavy brow, back-swept horns and a ragged mane. Built
    looking down -Z, then moved to the end of the neck."""
    first, lines = len(k.soup), len(k.lines)
    S = 1.72
    def lump(pts, tone, ch=0.012, ink=True):
        k.solid(np.array(pts, float), tone=tone, chamfer=ch, ink=ink, merge=0.93)
    # Skull and cheek.
    lump([(x, y, z) for x, y, z in ((-0.13, 0.10, 0.12), (0.13, 0.10, 0.12), (-0.15, -0.06, 0.14), (0.15, -0.06, 0.14), (-0.13, 0.13, -0.08), (0.13, 0.13, -0.08),
          (-0.145, -0.05, -0.10), (0.145, -0.05, -0.10), (0, 0.17, 0.02), (-0.09, 0.07, -0.18), (0.09, 0.07, -0.18))], 0.55)
    # Upper jaw: long, with a lifted nose.
    lump([(-0.10, 0.06, -0.12), (0.10, 0.06, -0.12), (-0.105, -0.045, -0.12), (0.105, -0.045, -0.12), (-0.075, 0.045, -0.34), (0.075, 0.045, -0.34),
          (-0.085, -0.05, -0.36), (0.085, -0.05, -0.36), (-0.06, 0.075, -0.44), (0.06, 0.075, -0.44), (-0.065, -0.045, -0.47), (0.065, -0.045, -0.47)], 0.62)
    for s in (-1, 1):
        lump([(s * 0.035, 0.07, -0.40), (s * 0.075, 0.06, -0.40), (s * 0.055, 0.115, -0.43), (s * 0.05, 0.06, -0.49), (s * 0.03, 0.05, -0.47), (s * 0.08, 0.04, -0.46)], 0.7, 0.006)
        # Brow and eye.
        lump([(s * 0.06, 0.12, -0.02), (s * 0.15, 0.13, 0.02), (s * 0.08, 0.10, -0.20), (s * 0.13, 0.10, -0.17), (s * 0.15, 0.17, 0.06), (s * 0.09, 0.16, -0.10)], 0.78, 0.008)
    # Lower jaw, dropped open.
    c, sn = np.cos(0.42), np.sin(0.42)
    jaw = np.array([(-0.10, -0.03, 0.0), (0.10, -0.03, 0.0), (-0.09, -0.09, 0.0), (0.09, -0.09, 0.0), (-0.06, -0.03, -0.32), (0.06, -0.03, -0.32), (-0.045, -0.085, -0.30), (0.045, -0.085, -0.30)])
    jaw = np.stack([jaw[:, 0], jaw[:, 1] * c + jaw[:, 2] * sn, -jaw[:, 1] * sn + jaw[:, 2] * c], 1) + [0, -0.03, -0.06]
    lump(jaw, 0.5)
    # Teeth, top and bottom.
    for s in (-1, 1):
        for z, h in ((-0.44, 0.075), (-0.36, 0.04), (-0.29, 0.05), (-0.22, 0.035)):
            p = np.array([s * 0.068, -0.04, z])
            k.tube([p, p + [0, -h * 0.6, -0.004], p + [0, -h, 0.008]], [0.013, 0.009, 0.001], 5, 1.0, ink=False)
        for z, h in ((-0.29, 0.06), (-0.22, 0.035)):
            p = np.array([s * 0.052, -0.045 + z * sn, z * c - 0.05])
            k.tube([p, p + [0, h, 0.0]], [0.011, 0.001], 5, 1.0, ink=False)
        # Horn: back, out and up at the tip.
        k.tube([(s * 0.08, 0.14, 0.05), (s * 0.13, 0.25, 0.16), (s * 0.17, 0.31, 0.32), (s * 0.18, 0.42, 0.47)], [0.040, 0.034, 0.022, 0.002], 7, 0.85)
        # Ear and mane, in long locks swept back.
        for j, (ang, long_) in enumerate(((0.1, 0.38), (0.55, 0.46), (1.0, 0.42), (1.45, 0.34), (1.95, 0.26))):
            o = np.array([s * np.cos(ang - 0.35) * 0.13, 0.12 - ang * 0.115, 0.10])
            d = np.array([s * (0.62 - 0.1 * j), 0.62 - ang * 0.62, 0.85]); d /= np.linalg.norm(d)
            m = o + d * long_ * 0.5 + [0, 0.02, 0]
            e = o + d * long_ + [0, 0.05 - 0.02 * j, 0.08]
            k.tube([o, m, e], [0.050, 0.040, 0.002], 6, 0.74, squash=0.45, up=(s * 0.5, 0.8, 0))
        # Whisker.
        k.tube([(s * 0.075, 0.02, -0.43), (s * 0.20, 0.03, -0.50), (s * 0.27, -0.10, -0.42), (s * 0.31, -0.13, -0.22), (s * 0.37, -0.03, -0.10)],
               [0.015, 0.013, 0.011, 0.008, 0.001], 5, 0.8, ink=False)
    # Beard.
    for x in (-0.03, 0.0, 0.035):
        k.tube([(x, -0.20, -0.30), (x * 1.5, -0.29, -0.28), (x * 2.0, -0.38, -0.20)], [0.018, 0.013, 0.001], 5, 0.75, ink=False)
    # Set it on the neck: turned a little back towards the middle, nose down.
    ya, pi_ = flip * 0.30, 0.20
    ry = np.array([[np.cos(ya), 0, np.sin(ya)], [0, 1, 0], [-np.sin(ya), 0, np.cos(ya)]])
    rx = np.array([[1, 0, 0], [0, np.cos(pi_), -np.sin(pi_)], [0, np.sin(pi_), np.cos(pi_)]])
    M = ry @ rx
    at = neck + M @ np.array([0, 0.03, -0.12]) * S
    for d in k.soup[first:]:
        d[:, :3] = d[:, :3] * S @ M.T + at
        d[:, 3:6] = d[:, 3:6] @ M.T
    for j in range(lines, len(k.lines)):
        item = k.lines[j]
        k.lines[j] = (item[0] * S @ M.T + at,) + tuple(item[1:])
    # Where the eyes sit, for the caller to put a glint in.
    k.eyes = [M @ (np.array([s * 0.118, 0.085, -0.125]) * S) + at for s in (-1, 1)]
    for e in k.eyes:
        k.tube([e + M @ [0, 0, 0.03], e, e + M @ [0, 0, -0.03]], [0.004, 0.034, 0.004], 7, 0.0, ink=False, edge=1.0)
