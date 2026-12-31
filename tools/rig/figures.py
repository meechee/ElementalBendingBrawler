"""What each generated fighter is made of: the parts to tell apart, by the
colours they were painted in and roughly where they are. Our space: forward
is -z, the fighter's left is -x, the floor is y = 0, metres."""
import os

import numpy as np

import drape
from surface import unit


def both(*rules):
    return lambda p, n: sum(r(p, n) for r in rules)


def off_the_face(x, y0, y1, z, cost=60.0):
    """Eyes, brows and mouth are drawn by the face, not by the sheet."""
    return lambda p, n: np.where((np.abs(p[:, 0]) < x) & (p[:, 1] > y0) & (p[:, 1] < y1) & (p[:, 2] < z), cost, 0.0)


def above(y, cost=40.0):
    return lambda p, n: np.where(p[:, 1] < y, cost, 0.0)


def below(y, cost=40.0):
    return lambda p, n: np.where(p[:, 1] > y, cost, 0.0)


def between(y0, y1, cost=40.0):
    return lambda p, n: np.where((p[:, 1] < y0) | (p[:, 1] > y1), cost, 0.0)


def beyond(x, cost=200.0):
    """Only this far out from the middle: a sleeve and not the chest."""
    return lambda p, n: np.where(np.abs(p[:, 0]) < x, cost, 0.0)


def within(x, cost=200.0):
    return lambda p, n: np.where(np.abs(p[:, 0]) > x, cost, 0.0)


def tail_from(fig):
    """The cord round the hair: its middle, the way the tail leaves it, and
    how wide it is."""
    cord = fig.spots("tie")
    mid = cord.mean(0)
    away = np.linalg.svd(cord - mid, full_matrices=False)[2][2]
    away = away if away[1] + away[2] > 0 else -away
    off = cord - mid
    off = off - np.outer(off @ away, away)
    return mid, away, np.linalg.norm(off, axis=1).mean()


def bob(fig, p):
    """The end of the hair beyond the cord: a tail that swings goes there."""
    mid, away, wide = tail_from(fig)
    d = p - mid
    along = d @ away
    return (along > 0.004) & (np.linalg.norm(d - np.outer(along, away), axis=1) < wide * (2.4 + 70 * np.maximum(along - 0.012, 0)))


def under_the_belt(fig, down):
    """Where the belt ends, and the body from there to `down` metres lower."""
    low = np.percentile(fig.spots("sash")[:, 1], 3)
    trunk = fig.high[fig.limbs("arm_", "fore_", "hand_", "upper_", "elbow_", "pronate_", "wrist_", *drape.FINGERS) < 0.4]
    return low, drape.Round(trunk, low - down, low - 0.004, (0.0, fig.spots("sash")[:, 2].mean()))


def tail(fig, long, locks, up=0.0, rise=1.0, joints=6, stiff=0.085, radius=0.030):
    """A high tail: it leaves the cord as thick as the cord is wide, bulges
    up over it and falls. `long` is how far it falls, `up` how much higher
    than the cord it rises, and `rise` how much of the way the cord points
    up it keeps to."""
    mid, away, wide = tail_from(fig)
    on = away * [1, rise, 1]
    run = [mid - away * 0.010, mid + (away + on) * 0.014 + [0, up * 0.4, 0], mid + on * 0.058 + [0, up, 0.024], mid + [0, up - 0.012, 0.125],
           mid + [0, -0.30 * long, 0.158], mid + [0, -0.63 * long, 0.152], mid + [0, -long, 0.128]]
    for k in locks:
        k["size"] *= wide
    return drape.hair(fig.bones, "tail", "head", run, locks, "hair", joints=joints, stiff=stiff, radius=radius)


def lock(fig, name, combed, steps, locks, joints=3, stiff=0.32, radius=0.004, side=1.0):
    """A loose lock: combed along the hair past the places in `combed`, and
    from the last of them free by `steps`. `side` mirrors it."""
    run = []
    for k, p in enumerate(combed):
        at = fig.near("hair", np.multiply(p, [side, 1, 1]))
        run.append(at + unit(at - [0, 1.60, 0.0]) * (-0.002 if k == 0 else 0.004))
    run += [run[-1] + np.multiply(p, [side, 1, 1]) for p in steps]
    for k in locks:
        for n in ("off", "out", "curl"):
            if n in k:
                k[n] = (k[n][0] * side, k[n][1])
    return drape.hair(fig.bones, name, "head", run, locks, "hair", joints=joints, stiff=stiff, radius=radius, rows=20, ring=8)


def fire_cloth(fig):
    b = fig.bones
    low, skirt = under_the_belt(fig, 0.46)
    out = [
        drape.panel(b, "front", "hips", skirt, 0, 50, low + 0.008, 0.41, "tunic", "trim", 0.026, flare=0.055, widen=7, point=0.02, strands=5),
        drape.panel(b, "back", "hips", skirt, 180, 88, low + 0.008, 0.42, "tunic", "trim", 0.026, flare=0.075, widen=6, point=0.03, strands=7, cols=61, pleats=4.5),
        tail(fig, 0.36, [
            {"to": 1.00, "size": 1.10, "flat": 0.80, "root": 0.76, "tip": 0.42, "wave": 0.006, "curl": (0.004, 0.030)},
            {"to": 0.92, "size": 0.86, "flat": 0.72, "root": 0.70, "tip": 0.40, "off": (0.010, 0.004), "out": (0.030, 0.000), "curl": (0.034, 0.020), "wave": 0.008},
            {"to": 0.82, "size": 0.80, "flat": 0.72, "root": 0.70, "tip": 0.36, "off": (-0.011, 0.003), "out": (-0.032, 0.010), "curl": (-0.030, 0.034), "wave": 0.007, "phase": 1.0},
            {"to": 1.07, "size": 0.56, "flat": 0.75, "root": 0.70, "tip": 0.40, "off": (-0.004, -0.010), "out": (-0.010, -0.022), "curl": (-0.014, -0.024), "wave": 0.010, "phase": 2.0},
            {"to": 0.66, "size": 0.40, "flat": 0.80, "root": 0.80, "tip": 0.30, "split": 0.25, "off": (0.014, 0.012), "out": (0.044, 0.030), "curl": (0.030, 0.026), "phase": 0.6},
            {"to": 0.58, "size": 0.34, "flat": 0.80, "root": 0.80, "tip": 0.30, "split": 0.25, "off": (-0.014, 0.014), "out": (-0.040, 0.034), "curl": (-0.028, 0.030)},
        ]),
        # One lock sweeps from the peak of the hair down to the cheek, the
        # other stands off to its side.
        lock(fig, "temple_l", [[0.020, 1.690, -0.080], [0.034, 1.665, -0.110]], [[0.020, -0.020, -0.012], [0.032, -0.062, -0.002], [0.027, -0.104, 0.006], [0.014, -0.134, 0.004]], [
            {"to": 1.0, "size": 0.0064, "flat": 0.5, "root": 0.2, "tip": 0.24},
            {"to": 0.80, "size": 0.0042, "flat": 0.5, "root": 0.2, "tip": 0.20, "off": (0.003, 0.002), "out": (0.014, 0.004), "curl": (0.006, 0.0)},
        ], joints=4, side=-1.0),
        lock(fig, "temple_r", [[0.030, 1.688, -0.078], [0.048, 1.660, -0.100]], [[0.018, -0.018, -0.008], [0.032, -0.052, 0.000], [0.043, -0.086, 0.004]], [
            {"to": 1.0, "size": 0.0054, "flat": 0.5, "root": 0.2, "tip": 0.20, "curl": (0.012, 0.0)},
            {"to": 0.68, "size": 0.0036, "flat": 0.5, "root": 0.2, "tip": 0.18, "off": (-0.003, 0.0), "out": (-0.012, 0.002)},
        ], joints=3),
    ]
    for s, side in (("l", -1.0), ("r", 1.0)):
        out.append(lock(fig, "nape_" + s, [[0.030, 1.530, 0.080], [0.036, 1.500, 0.060]], [[0.004, -0.016, 0.008], [0.010, -0.034, 0.016], [0.018, -0.050, 0.026]], [
            {"to": 1.0, "size": 0.0052, "flat": 0.5, "root": 0.2, "tip": 0.25},
            {"to": 0.7, "size": 0.0036, "flat": 0.5, "root": 0.2, "tip": 0.20, "off": (0.004, 0), "out": (0.014, 0.004)},
        ], joints=2, side=side))
    return out


def earth_cloth(fig):
    b = fig.bones
    low, skirt = under_the_belt(fig, 0.52)
    # One long wrap, open in front, whose corners hang lowest.
    out = [drape.panel(b, "wrap", "hips", skirt, 186, 170, low + 0.008, 0.36, "tunic", "trim", 0.042, hem=True, flare=0.075, widen=2, corner=0.10,
                       strands=13, cols=121, rows=34, pleats=8.0, pleat=0.007)]
    knot = fig.near("sash", [0.0, 1.0, -0.30])
    for name, side, long, slant in (("sash_a", -1.0, 0.36, 0.030), ("sash_b", 1.0, 0.29, -0.030)):
        run = [knot + [side * 0.006, 0.0, 0.012], knot + [side * 0.022, -0.045, -0.006], knot + [side * 0.040, -0.14, -0.016],
               knot + [side * 0.052, -0.14 - (long - 0.14) * 0.55, -0.022], knot + [side * 0.058, -long, -0.024]]
        out.append(drape.ribbon(b, name, "hips", run, 0.046, "sash", (0, 0, -1), tip=1.35, slant=slant, curl=0.05))
    out.append(tail(fig, 0.42, [
        {"to": 1.00, "size": 1.24, "flat": 0.80, "root": 0.68, "tip": 0.46, "wave": 0.008, "curl": (0.006, 0.034), "ridge": 0.03},
        {"to": 1.06, "size": 0.92, "flat": 0.74, "root": 0.62, "tip": 0.46, "off": (0.012, 0.004), "out": (0.034, 0.000), "curl": (0.040, 0.022), "wave": 0.010},
        {"to": 0.92, "size": 0.90, "flat": 0.74, "root": 0.62, "tip": 0.42, "off": (-0.013, 0.004), "out": (-0.036, 0.010), "curl": (-0.036, 0.040), "wave": 0.010, "phase": 1.1},
        {"to": 0.78, "size": 0.54, "flat": 0.80, "root": 0.70, "tip": 0.38, "split": 0.3, "off": (0.002, 0.014), "out": (0.008, 0.046), "curl": (0.010, 0.044), "phase": 2.0},
    ], stiff=0.08))
    return out


def fringe(fig, falls):
    """Hair parted in the middle: on each side a broad lock runs along the
    wave over the forehead and falls past the temple, and a few wisps stand
    off at the nape. `falls` is how far down each side hangs, left and right."""
    out = []
    for name, side, fall in (("l", -1.0, falls[0]), ("r", 1.0, falls[1])):
        out.append(lock(fig, "temple_" + name, [[0.010, 1.690, -0.110], [0.030, 1.705, -0.115], [0.060, 1.690, -0.100]],
                        [[0.020, -0.020 * fall, -0.010], [0.029, -0.055 * fall, -0.002], [0.027, -0.092 * fall, 0.006], [0.016, -0.124 * fall, 0.006]], [
            {"to": 1.0, "size": 0.0135, "flat": 0.42, "root": 0.25, "tip": 0.40},
            {"to": 0.86, "size": 0.0090, "flat": 0.45, "root": 0.2, "tip": 0.36, "off": (0.004, 0.003), "out": (0.018, 0.006), "curl": (0.012, 0.002)},
            {"to": 0.74, "size": 0.0062, "flat": 0.5, "root": 0.2, "tip": 0.34, "off": (-0.005, 0.002), "out": (-0.017, 0.002), "split": 0.3},
        ], joints=4, side=side, stiff=0.36))
        out.append(lock(fig, "nape_" + name, [[0.028, 1.560, 0.080], [0.034, 1.520, 0.060]], [[0.004, -0.018, 0.008], [0.009, -0.036, 0.016], [0.016, -0.052, 0.026]], [
            {"to": 1.0, "size": 0.0058, "flat": 0.5, "root": 0.2, "tip": 0.25},
            {"to": 0.7, "size": 0.0040, "flat": 0.5, "root": 0.2, "tip": 0.20, "off": (0.004, 0), "out": (0.014, 0.004)},
        ], joints=2, side=side))
    return out


def water_cloth(fig):
    b = fig.bones
    low, skirt = under_the_belt(fig, 0.44)
    return [
        # A wrap that opens over the right thigh, with rounded corners.
        drape.panel(b, "wrap", "hips", skirt, 158, 166, low + 0.008, 0.33, "tunic", "trim", 0.016, hem=True, flare=0.065, widen=3, corner=-0.075,
                    strands=12, cols=113, rows=32, pleats=7.0, pleat=0.006),
        tail(fig, 0.27, [
            {"to": 1.00, "size": 1.26, "flat": 0.80, "root": 0.66, "tip": 0.40, "wave": 0.006, "curl": (0.006, 0.040)},
            {"to": 1.08, "size": 0.94, "flat": 0.74, "root": 0.62, "tip": 0.42, "off": (0.012, 0.004), "out": (0.030, -0.004), "curl": (0.034, 0.020), "wave": 0.008},
            {"to": 0.86, "size": 0.92, "flat": 0.74, "root": 0.62, "tip": 0.36, "off": (-0.013, 0.004), "out": (-0.034, 0.008), "curl": (-0.040, 0.038), "wave": 0.008, "phase": 1.1},
            {"to": 0.66, "size": 0.60, "flat": 0.80, "root": 0.70, "tip": 0.34, "split": 0.25, "off": (0.004, 0.016), "out": (0.012, 0.050), "curl": (0.016, 0.050), "phase": 2.0},
            {"to": 0.50, "size": 0.40, "flat": 0.80, "root": 0.70, "tip": 0.30, "split": 0.20, "off": (-0.010, 0.018), "out": (-0.030, 0.044), "curl": (-0.026, 0.052)},
        ], joints=5, stiff=0.10),
    ] + fringe(fig, (1.05, 0.90))


def air_cloth(fig):
    b = fig.bones
    low, skirt = under_the_belt(fig, 0.44)
    return [
        # Light panels before and behind, banded down both sides.
        drape.panel(b, "front", "hips", skirt, 0, 47, low + 0.008, 0.34, "tunic", "trim", 0.024, flare=0.060, widen=6, point=0.0, strands=5, folds=30),
        drape.panel(b, "back", "hips", skirt, 180, 72, low + 0.008, 0.36, "tunic", "trim", 0.024, flare=0.070, widen=8, point=0.02, strands=7, cols=61, pleats=4.0, folds=26),
        tail(fig, 0.31, [
            {"to": 1.00, "size": 1.16, "flat": 0.80, "root": 0.70, "tip": 0.36, "wave": 0.016, "curl": (0.006, 0.044)},
            {"to": 1.10, "size": 0.86, "flat": 0.74, "root": 0.64, "tip": 0.36, "off": (0.012, 0.004), "out": (0.034, -0.002), "curl": (0.044, 0.024), "wave": 0.018, "phase": 0.5},
            {"to": 0.92, "size": 0.84, "flat": 0.74, "root": 0.64, "tip": 0.32, "off": (-0.013, 0.004), "out": (-0.036, 0.010), "curl": (-0.046, 0.042), "wave": 0.018, "phase": 1.6},
            {"to": 0.74, "size": 0.52, "flat": 0.80, "root": 0.72, "tip": 0.30, "split": 0.22, "off": (0.004, 0.016), "out": (0.016, 0.054), "curl": (0.026, 0.056), "wave": 0.012, "phase": 2.2},
            {"to": 0.56, "size": 0.30, "flat": 0.80, "root": 0.80, "tip": 0.28, "split": 0.16, "off": (-0.012, 0.018), "out": (-0.040, 0.050), "curl": (-0.036, 0.054)},
            {"to": 1.20, "size": 0.26, "flat": 0.80, "root": 0.80, "tip": 0.30, "split": 0.20, "off": (0.014, 0.010), "out": (0.056, 0.026), "curl": (0.050, 0.030), "wave": 0.020, "phase": 1.0},
        ], rise=0.30, joints=6, stiff=0.095),
    ] + fringe(fig, (0.86, 1.0))


## Where the drawings are that the faces are read from: the project's shared
## files, or wherever a copy of them has been put.
ART = os.path.join(os.environ.get("FIGHTER_ART", "/mnt/project-files/animation/model3d"), "")

PLANS = {
    # Mitch's red fighter: a wine-red wrap with black bands.
    "fire": {
        "triangles": 60000,
        "cut": bob,
        "drape": fire_cloth,
        "face": {"sheet": ART + "fire_faces.png", "render": ART + "fire_head.png", "eyes": (0.0395, 1.589), "mouth": (0.034, 1.508),
                 "face": (0.0715, 0.058, 1.556, 0.079, 1.632), "blink": 1.6035},
        "regions": [
            {"name": "skin", "like": ["ecbba0", "e3ad8e", "cc9679", "f0c08f", "b18268"], "marks": 0.6},
            {"name": "hair", "like": ["26201b", "17100c", "3a332d"], "shines": 0.20, "where": both(above(1.512, 200), off_the_face(0.068, 1.50, 1.648, -0.02))},
            {"name": "tie", "like": ["8a1418", "6a1216", "5a1014"], "where": above(1.665, 200), "hold": 1.5},
            {"name": "tunic", "like": ["732221", "63191b", "6f1f20", "4f1213"], "where": between(1.050, 1.50, 200)},
            {"name": "trim", "like": ["221b16", "17100c", "2a231d"], "where": between(1.050, 1.512, 200)},
            {"name": "sash", "like": ["221b16", "17120e", "2a231d"], "where": between(0.985, 1.085, 200)},
            {"name": "trousers", "like": ["732221", "63191b", "6f1f20", "4f1213"], "where": between(0.374, 1.030, 200)},
            {"name": "wraps", "like": ["221b16", "17120e", "2a231d"], "where": between(0.095, 0.400, 200)},
            {"name": "band", "like": ["6d1d21", "4c1012", "5d1417"], "where": between(0.310, 0.374, 200), "hold": 1.2},
            {"name": "shoes", "like": ["221b16", "17120e", "2a231d"], "where": below(0.090, 200)},
        ],
    },
    # The ochre one: a wrap with wide brown bands, a knotted sash and boots.
    "earth": {
        "triangles": 60000,
        "cut": bob,
        "drape": earth_cloth,
        "face": {"sheet": ART + "earth_faces.png", "render": ART + "earth_head.png", "eyes": (0.0412, 1.5918), "mouth": (0.036, 1.510),
                 "face": (0.0715, 0.058, 1.556, 0.0795, 1.632), "blink": 1.5995},
        "regions": [
            {"name": "skin", "like": ["f8c39b", "f3bb8f", "e8ac82", "edb386", "d9a27a"], "where": above(0.70, 200), "marks": 0.6},
            {"name": "hair", "like": ["1f1b16", "1c1a16", "2a2720"], "shines": 0.20, "where": both(above(1.500, 200), off_the_face(0.068, 1.50, 1.648, -0.02))},
            {"name": "tie", "like": ["cb9550", "af7e40", "a87231", "8a5c28"], "where": above(1.625, 200), "hold": 1.4},
            {"name": "tunic", "like": ["dba14d", "dfa44c", "d19746", "e0a851"], "where": between(1.060, 1.50, 200)},
            {"name": "trim", "like": ["583411", "5b3815", "563010"], "where": between(1.060, 1.50, 200)},
            {"name": "sash", "like": ["552f10", "4f2c0e", "593212", "43250b"], "where": between(0.950, 1.092, 200)},
            {"name": "trousers", "like": ["dfa954", "dfa349", "d59f4e", "c98c3e"], "where": between(0.362, 1.020, 200)},
            # The pale seams are drawn on the boot and are no part of their own.
            {"name": "boots", "like": ["573413", "5f3b19", "533012", "dcab6b", "e3af78"], "shines": 0.30, "where": both(below(0.405, 200), above(0.022, 200))},
            {"name": "soles", "like": ["2b2520", "3b2311"], "where": below(0.035, 200)},
        ],
    },
    # The navy one: blue sleeves with pale cuffs under a wrap edged in pale
    # blue, a black sash, dark trousers and boots.
    "water": {
        "tall": 1.81,
        "triangles": 60000,
        "cut": bob,
        "drape": water_cloth,
        "face": {"sheet": ART + "water_faces.png", "render": ART + "water_head.png", "eyes": (0.0465, 1.6130), "mouth": (0.037, 1.5285),
                 "face": (0.0810, 0.060, 1.5775, 0.085, 1.653), "blink": 1.6240},
        "regions": [
            {"name": "skin", "like": ["d4b29d", "dab097", "d1ac95", "cfa890", "dbad90", "ac846c"], "where": above(0.72, 200), "marks": 0.6},
            {"name": "hair", "like": ["2d2821", "373028", "332b23", "231f19", "3b3229"], "shines": 0.20,
             "where": both(above(1.541, 200), off_the_face(0.070, 1.55, 1.690, -0.02))},
            {"name": "tie", "like": ["2d4462", "253c5c", "32508a", "1f3f7a"], "where": above(1.696, 200), "hold": 1.4},
            {"name": "tunic", "like": ["1f3a4f", "16334a", "294358", "243f53", "1d384d"], "where": both(between(1.086, 1.51, 200), within(0.196))},
            {"name": "trim", "like": ["8b9aa6", "95a0ab", "98a0a9", "a3a7ac"], "where": both(between(1.086, 1.551, 200), within(0.233)), "hold": 1.2, "marks": 0.0},
            {"name": "sleeves", "like": ["364f6a", "3a5a86", "2c4a73"], "where": both(between(1.034, 1.468, 200), beyond(0.155))},
            {"name": "cuffs", "like": ["8a98a5", "95a0ab", "7f8d99"], "where": both(between(1.034, 1.344, 200), beyond(0.233)), "marks": 0.0},
            {"name": "sash", "like": ["1e1f1a", "25251f", "2e2f28"], "where": between(0.987, 1.129, 200)},
            {"name": "trousers", "like": ["5f4a3c", "604e3f", "684e3e", "5d4b3d"], "where": between(0.362, 1.055, 200)},
            {"name": "band", "like": ["1f3649", "213747", "293c4c"], "where": between(0.310, 0.405, 200), "hold": 1.4},
            {"name": "boots", "like": ["20201e", "232220", "2a2927"], "where": both(below(0.364, 200), above(0.0165, 200))},
            {"name": "soles", "like": ["a0a1a3", "9a9896", "676563"], "where": below(0.035, 200)},
        ],
    },
    # The white one: short wide sleeves with pale blue cuffs, a slate sash,
    # light blue trousers and white boots.
    "air": {
        "tall": 1.77,
        "triangles": 60000,
        "cut": bob,
        "drape": air_cloth,
        "face": {"sheet": ART + "air_faces.png", "render": ART + "air_head.png", "eyes": (0.0430, 1.5872), "mouth": (0.036, 1.5105),
                 "face": (0.0725, 0.060, 1.567, 0.091, 1.6240), "blink": 1.5992, "iris": "6b4131"},
        "quiet": [(0.180, 1.215, -0.01, 0.085), (0.170, 1.215, 0.070, 0.075)],
        "piping": {"on": "tunic", "by": "skin", "with": "trim", "half": 0.0036,
                   "where": lambda p: (np.abs(p[:, 0]) < 0.135) & (p[:, 1] > 1.08) & (p[:, 1] < 1.52) & (p[:, 2] < 0.10)},
        "regions": [
            {"name": "skin", "like": ["e5b898", "e9b896", "e8b38b", "e2ab88", "ddae92", "c49474"], "where": above(0.72, 200), "marks": 0.6},
            {"name": "hair", "like": ["20130a", "1b0e07", "281a10", "26160d", "3a2a1c"], "shines": 0.34, "marks": 0.75,
             "where": both(above(1.480, 200), off_the_face(0.068, 1.50, 1.632, -0.02), off_the_face(0.054, 1.50, 1.656, -0.02))},
            {"name": "tie", "like": ["2d6ea3", "3e7fb2", "295070"], "where": above(1.665, 200), "hold": 1.4},
            {"name": "tunic", "like": ["f9faf8", "fafbf9", "eeeeed", "d0d5db", "c2c6cb"], "where": between(1.050, 1.520, 200)},
            {"name": "trim", "like": ["85a9c0", "89acc2", "7c9fb4"], "where": both(between(1.222, 1.435, 200), within(0.255)), "hold": 1.2, "marks": 0.0},
            {"name": "cuffs", "like": ["84aac2", "7ea4bf", "6d92ab"], "where": both(between(1.035, 1.222, 200), beyond(0.222)), "marks": 0.0},
            {"name": "sash", "like": ["203b55", "122d46", "213d58", "0a273f"], "where": between(0.950, 1.090, 200)},
            {"name": "trousers", "like": ["82a2ba", "80a8c3", "799eba", "85b1cb", "89b7cc"], "where": between(0.322, 1.000, 200)},
            {"name": "boots", "like": ["f6f6f4", "d5d6d3", "ebebe9", "d4cec6"], "where": both(below(0.358, 200), above(0.016, 200))},
            {"name": "soles", "like": ["baaa94", "a89a86", "968e86"], "where": below(0.036, 200)},
        ],
    },
}
