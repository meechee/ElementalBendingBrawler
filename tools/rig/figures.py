"""What each generated fighter is made of: the parts to tell apart, by the
colours they were painted in and roughly where they are. Our space: forward
is -z, the fighter's left is -x, the floor is y = 0, metres."""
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
    return (along > 0.004) & (np.linalg.norm(d - np.outer(along, away), axis=1) < wide * 2.4)


def under_the_belt(fig, down):
    """Where the belt ends, and the body from there to `down` metres lower."""
    low = np.percentile(fig.spots("sash")[:, 1], 3)
    trunk = fig.high[fig.limbs("arm_", "fore_", "hand_", "upper_", "elbow_", "pronate_", "wrist_", *drape.FINGERS) < 0.4]
    return low, drape.Round(trunk, low - down, low - 0.004, (0.0, fig.spots("sash")[:, 2].mean()))


def fire_cloth(fig):
    b = fig.bones
    low, skirt = under_the_belt(fig, 0.46)
    out = [
        drape.panel(b, "front", "hips", skirt, 0, 50, low + 0.008, 0.41, "tunic", "trim", 0.026, flare=0.055, widen=7, point=0.02, strands=5),
        drape.panel(b, "back", "hips", skirt, 180, 88, low + 0.008, 0.42, "tunic", "trim", 0.026, flare=0.075, widen=6, point=0.03, strands=7, cols=61, pleats=4.5),
    ]
    mid, away, wide = tail_from(fig)
    run = [mid - away * 0.012, mid + away * 0.030, mid + away * 0.055 + [0, 0.0, 0.03], mid + [0, -0.02, 0.125], mid + [0, -0.11, 0.150],
           mid + [0, -0.22, 0.145], mid + [0, -0.35, 0.125]]
    out.append(drape.hair(b, "tail", "head", run, [
        {"to": 0.96, "size": wide * 1.05, "flat": 0.78, "root": 0.86, "tip": 0.30, "wave": 0.004},
        {"to": 1.00, "size": wide * 0.70, "flat": 0.70, "root": 0.62, "tip": 0.35, "off": (0.014, 0.006), "out": (0.030, 0.004), "wave": 0.008},
        {"to": 0.90, "size": wide * 0.66, "flat": 0.70, "root": 0.62, "tip": 0.30, "off": (-0.016, 0.004), "out": (-0.034, 0.010), "wave": 0.007, "phase": 1.0},
        {"to": 1.06, "size": wide * 0.42, "flat": 0.75, "root": 0.70, "tip": 0.30, "off": (-0.006, -0.012), "out": (-0.010, -0.030), "wave": 0.010, "phase": 2.0},
        {"to": 0.78, "size": wide * 0.30, "flat": 0.8, "root": 0.9, "tip": 0.25, "off": (0.020, 0.012), "out": (0.052, 0.020), "wave": 0.006, "phase": 0.6},
        {"to": 0.70, "size": wide * 0.26, "flat": 0.8, "root": 0.9, "tip": 0.25, "off": (-0.022, -0.002), "out": (-0.050, -0.012), "wave": 0.006},
    ], "hair", joints=6, stiff=0.09, radius=0.028))
    for s, side in (("l", -1.0), ("r", 1.0)):
        root = fig.near("hair", [side * 0.060, 1.652, -0.075])
        run = [root + [side * -0.004, 0.006, 0.010], root + [side * 0.008, -0.012, -0.012], root + [side * 0.013, -0.045, -0.014], root + [side * 0.010, -0.085, -0.008], root + [side * 0.004, -0.120, -0.004]]
        out.append(drape.hair(b, "temple_" + s, "head", run, [
            {"to": 1.0, "size": 0.0052, "flat": 0.5, "root": 0.8, "tip": 0.15},
            {"to": 0.72, "size": 0.0034, "flat": 0.5, "root": 0.8, "tip": 0.15, "off": (side * 0.004, 0), "out": (side * 0.012, 0.004)},
        ], "hair", joints=3, stiff=0.30, radius=0.004, rows=20, ring=8))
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
    mid, away, wide = tail_from(fig)
    run = [mid - away * 0.012, mid + away * 0.030, mid + away * 0.060 + [0, 0.004, 0.03], mid + [0, -0.015, 0.140], mid + [0, -0.12, 0.170],
           mid + [0, -0.25, 0.165], mid + [0, -0.40, 0.140]]
    out.append(drape.hair(b, "tail", "head", run, [
        {"to": 1.00, "size": wide * 1.12, "flat": 0.80, "root": 0.84, "tip": 0.34, "wave": 0.010, "ridge": 0.04},
        {"to": 1.06, "size": wide * 0.84, "flat": 0.72, "root": 0.62, "tip": 0.36, "off": (0.018, 0.006), "out": (0.046, 0.012), "wave": 0.014},
        {"to": 0.90, "size": wide * 0.80, "flat": 0.72, "root": 0.62, "tip": 0.32, "off": (-0.018, 0.004), "out": (-0.050, 0.014), "wave": 0.012, "phase": 1.1},
        {"to": 0.74, "size": wide * 0.46, "flat": 0.80, "root": 0.70, "tip": 0.28, "off": (0.004, 0.018), "out": (0.010, 0.050), "wave": 0.010, "phase": 2.0},
    ], "hair", joints=6, stiff=0.08, radius=0.030))
    return out


## Where the drawings are that a model was made from.
ART = "/mnt/project-files/animation/model3d/"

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
            {"name": "hair", "like": ["26201b", "17100c", "3a332d"], "shines": 0.20, "where": both(above(1.512), off_the_face(0.068, 1.50, 1.648, -0.02))},
            {"name": "tie", "like": ["8a1418", "6a1216", "5a1014"], "where": above(1.665), "hold": 1.5},
            {"name": "tunic", "like": ["732221", "63191b", "6f1f20", "4f1213"], "where": between(1.050, 1.50)},
            {"name": "trim", "like": ["221b16", "17100c", "2a231d"], "where": between(1.050, 1.512)},
            {"name": "sash", "like": ["221b16", "17120e", "2a231d"], "where": between(0.985, 1.085)},
            {"name": "trousers", "like": ["732221", "63191b", "6f1f20", "4f1213"], "where": between(0.374, 1.030)},
            {"name": "wraps", "like": ["221b16", "17120e", "2a231d"], "where": between(0.095, 0.400)},
            {"name": "band", "like": ["6d1d21", "4c1012", "5d1417"], "where": between(0.310, 0.374), "hold": 1.2},
            {"name": "shoes", "like": ["221b16", "17120e", "2a231d"], "where": below(0.090)},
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
}
