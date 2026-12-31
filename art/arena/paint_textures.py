"""Paints the brush texture and the clouds.

    python art/arena/paint_textures.py game/arena/paint

brush.webp tiles in both directions. Each channel is one kind of mark, laid
down stroke by stroke like paint, not computed as noise:
  R  broad dabs, mostly level      G  thin dry strokes
  B  hairline cracks and pits      A  unused (1)
clouds.webp tiles sideways: R how much sun a dab catches, G cloud or no cloud.
"""
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

N = 1024


def stamp(size, rng, bristle=9, ragged=0.35):
    """One brush mark as a mask, `size` = (length, width) in pixels."""
    L, W = size
    h, w = int(W * 1.6) + 2, int(L * 1.5) + 2
    y, x = np.mgrid[0:h, 0:w].astype(float)
    y = (y - h / 2) / (W / 2)
    x = (x - w / 2) / (L / 2)
    lanes = rng.random(bristle * 3)
    lane = np.interp((y + 1.6) * bristle * 0.9, np.arange(len(lanes)), lanes)
    ends = 1.0 - ragged * lane
    bow = 0.18 * np.sin(x * 1.6 + rng.random() * 3)
    m = np.clip((ends - np.abs(x)) * 7, 0, 1) * np.clip((1 - np.abs(y + bow)) * 5, 0, 1)
    dry = np.clip(1.25 - 0.8 * lane * np.clip(x * 0.5 + 0.5, 0, 1), 0, 1)
    return m * dry


def lay(canvas, mask, angle, cx, cy, value, opacity, cover=None):
    """Turn the mark and paint it, wrapping round the edges of the canvas."""
    H, W = canvas.shape
    h, w = mask.shape
    r = int(np.hypot(h, w) / 2) + 2
    yy, xx = np.mgrid[-r:r, -r:r].astype(float)
    c, s = np.cos(angle), np.sin(angle)
    m = map_coordinates(mask, [(-xx * s + yy * c) + h / 2, (xx * c + yy * s) + w / 2], order=1, mode="constant")
    iy = (np.arange(-r, r) + int(cy)) % H
    ix = (np.arange(-r, r) + int(cx)) % W
    at = np.ix_(iy, ix)
    a = m * opacity
    canvas[at] = canvas[at] * (1 - a) + value * a
    if cover is not None:
        cover[at] = np.maximum(cover[at], m)


def level(img, lo=2, hi=98):
    a, b = np.percentile(img, [lo, hi])
    return np.clip((img - a) / (b - a), 0, 1)


def soft_field(rng, sigma):
    f = gaussian_filter(rng.normal(size=(N, N)), sigma, mode="wrap")
    return level(f, 1, 99)


def brush():
    rng = np.random.default_rng(5)
    guide = soft_field(rng, 70) * 0.65 + soft_field(rng, 26) * 0.35
    dabs = guide.copy()
    marks = [stamp((rng.uniform(90, 230), rng.uniform(34, 80)), rng) for _ in range(40)]
    small = [stamp((rng.uniform(40, 110), rng.uniform(14, 34)), rng) for _ in range(40)]
    for i in range(1500):
        x, y = rng.random(2) * N
        v = guide[int(y), int(x)] + rng.normal(0, 0.16)
        lay(dabs, marks[rng.integers(40)], rng.normal(0, 0.35) + (np.pi if rng.random() < 0.5 else 0), x, y, v, 0.75)
    for i in range(2600):
        x, y = rng.random(2) * N
        v = dabs[int(y), int(x)] + rng.normal(0, 0.12)
        lay(dabs, small[rng.integers(40)], rng.normal(0, 0.5) + (np.pi if rng.random() < 0.5 else 0), x, y, v, 0.6)
    dry = np.zeros((N, N))
    thin = [stamp((rng.uniform(60, 260), rng.uniform(5, 15)), rng, 4, 0.6) for _ in range(40)]
    for i in range(900):
        x, y = rng.random(2) * N
        lay(dry, thin[rng.integers(40)], rng.normal(0, 0.16) + (np.pi if rng.random() < 0.5 else 0), x, y, rng.uniform(0.45, 1), 0.8)
    crack = np.zeros((N, N))
    dot = [stamp((rng.uniform(5, 14), rng.uniform(4, 9)), rng, 3, 0.5) for _ in range(12)]
    for i in range(420):  # pits, in loose drifts
        x, y = rng.random(2) * N
        if guide[int(y), int(x)] < rng.random():
            continue
        lay(crack, dot[rng.integers(12)], rng.random() * 6, x, y, rng.uniform(0.5, 1), 0.9)
    yy, xx = np.mgrid[-6:7, -6:7]
    for i in range(26):  # hairline cracks that wander and fork
        p = rng.random(2) * N
        a = rng.random() * 6.28
        branches = [(p, a, rng.integers(60, 190), 2.2)]
        while branches:
            p, a, left, w = branches.pop()
            p = p.copy(); home = a
            for s in range(left):
                # Straight runs with sudden kinks, always coming back to the
                # way it set out: stone splits, it does not wriggle.
                if rng.random() < 0.13:
                    a = home + rng.uniform(-0.75, 0.75)
                p += np.array([np.cos(a), np.sin(a)]) * 2.0
                width = w * (1 - s / left) + 0.5
                m = np.clip(width + 0.5 - np.hypot(xx, yy), 0, 1)
                at = np.ix_((yy[:, 0] + int(p[1])) % N, (xx[0] + int(p[0])) % N)
                crack[at] = np.maximum(crack[at], m)
                if rng.random() < 0.012 and w > 1.2:
                    branches.append((p, a + rng.choice([-1, 1]) * 0.8, left // 2, w * 0.7))
    return np.stack([level(dabs), np.clip(dry, 0, 1), np.clip(crack, 0, 1)], -1)


def clouds():
    rng = np.random.default_rng(8)
    W, H = 2048, 512
    sun = np.full((H, W), 0.5)
    cover = np.zeros((H, W))
    puffs = [stamp((rng.uniform(50, 105), rng.uniform(40, 80)), rng, 3, 0.10) for _ in range(40)]
    wisps = [stamp((rng.uniform(160, 420), rng.uniform(8, 22)), rng, 5, 0.6) for _ in range(20)]
    for b in range(9):
        cx = (b + rng.uniform(-0.3, 0.3)) / 9 * W
        base = rng.uniform(300, 440)
        wide, tall = rng.uniform(50, 120), rng.uniform(40, 170)
        spots = []
        for i in range(int(wide * 1.1)):
            u = rng.normal(0, 0.45)
            top = tall * np.exp(-u * u * 2.2) * rng.uniform(0.1, 1)
            spots.append((cx + u * wide, base - top, top / tall))
        spots.sort(key=lambda s: s[1], reverse=True)
        for x, y, t in spots:
            v = np.clip(0.25 + 0.75 * t - (x - cx) / wide * 0.22 + rng.normal(0, 0.1), 0, 1)
            m = puffs[rng.integers(40)]
            if y - m.shape[0] < 6:
                continue
            lay(sun, m, rng.normal(0, 0.4), x, y, v, 0.85, cover)
    for i in range(46):
        x, y = rng.random() * W, rng.uniform(60, 250)
        lay(sun, wisps[rng.integers(20)], rng.normal(0, 0.05), x, y, 0.9, 0.8)
        m = wisps[rng.integers(20)] * 0.45
        lay(cover, m, rng.normal(0, 0.05), x, y, 1.0, 1.0)
    return np.stack([sun, np.clip(cover, 0, 1), np.zeros_like(sun)], -1)


def save(img, path):
    Image.fromarray((img * 255 + 0.5).astype(np.uint8)).save(path, quality=92, method=6)


if __name__ == "__main__":
    out = sys.argv[1]
    save(brush(), out + "/brush.webp")
    save(clouds(), out + "/clouds.webp")
