"""What each generated fighter is made of: the parts to tell apart, by the
colours they were painted in and roughly where they are. Our space: forward
is -z, the fighter's left is -x, the floor is y = 0, metres."""
import numpy as np


def above(y, cost=40.0):
    return lambda p, n: np.where(p[:, 1] < y, cost, 0.0)


def below(y, cost=40.0):
    return lambda p, n: np.where(p[:, 1] > y, cost, 0.0)


def between(y0, y1, cost=40.0):
    return lambda p, n: np.where((p[:, 1] < y0) | (p[:, 1] > y1), cost, 0.0)


PLANS = {
    # The first generated body, kept as the test of the whole path.
    "trial": {
        "triangles": 60000,
        "regions": [
            {"name": "skin", "like": ["e3a88c", "d98f75", "c98068"]},
            {"name": "hair", "like": ["4a2c1c", "5d3a26", "3a2116"], "where": above(1.44)},
            {"name": "shirt", "like": ["e8e2d6", "cfc8ba", "f3efe6"]},
            {"name": "tunic", "like": ["2f7a50", "3f7a57", "23593a"]},
            {"name": "sash", "like": ["b7955c", "8a6b3c", "caa96f"], "where": between(0.85, 1.12)},
            {"name": "trousers", "like": ["4a3222", "5a3d2a", "3a2618"], "where": between(0.10, 1.05)},
            {"name": "boots", "like": ["5b4030", "4a3226", "6b4c38"], "where": below(0.16)},
            {"name": "wraps", "like": ["b5ab90", "9d9379", "c9c0a6"], "where": between(0.90, 1.11)},
        ],
    },
}
