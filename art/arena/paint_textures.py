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
    """Heaped clouds with flat feet: R how sunlit, G where the heaps are,
    B thin high streaks, kept apart so a second bank can use them alone."""
    rng = np.random.default_rng(12)
    W, H = 2048, 512
    sun = np.full((H, W), 0.5)
    heaps = np.zeros((H, W))
    yy, xx = np.mgrid[0:H, 0:W].astype(float)

    def grain(size, seed):
        g = np.random.default_rng(seed).normal(0, 1, (H, W))
        g = gaussian_filter(g, size, mode="wrap")
        return g / np.abs(g).max()

    # Edges and tones are pushed about by the same noise a loaded brush makes.
    big_x, big_y, fine = grain((12, 18), 1), grain((12, 18), 2), grain((3, 7), 3)
    px, py = xx + big_x * 20 + fine * 9, yy + big_y * 16 + fine * 5
    for b in range(8):
        cx = (b + rng.uniform(-0.28, 0.28)) / 8 * W
        foot = rng.uniform(330, 440)
        wide, tall = rng.uniform(70, 165), rng.uniform(55, 150)
        lobes = []
        for i in range(int(8 + wide / 9)):
            u = rng.uniform(-1, 1)
            room = (1 - abs(u) ** 1.7) * tall
            r = rng.uniform(0.26, 0.44) * tall * (1 - 0.45 * abs(u))
            lobes.append((cx + u * wide, foot - rng.uniform(0.0, 1.0) * max(room - r, 0) - r * 0.4, r))
        for x, y, r in sorted(lobes, key=lambda s: s[1]):
            dx = (px - x + W / 2) % W - W / 2
            dy = py - y
            m = (np.hypot(dx, dy * 1.1) < r) & (py < foot + fine * 6)
            up = np.clip((foot - yy) / tall, 0, 1)
            sun[m] = np.clip(0.50 - (dx * 0.42 + dy * 0.62) / r * 0.52 + (up - 0.35) * 0.45 + fine * 0.16, 0, 1)[m]
            heaps[m] = 1.0
    heaps, sun = gaussian_filter(heaps, 1.0, mode="wrap"), gaussian_filter(sun, 0.9, mode="wrap")
    streaks = np.zeros((H, W))
    wisps = [stamp((rng.uniform(160, 420), rng.uniform(6, 16)), rng, 5, 0.6) for _ in range(20)]
    for _ in range(9):  # combed into a few long bands, with clear sky between
        x0, y0 = rng.random() * W, rng.uniform(60, 440)
        for i in range(7):
            lay(streaks, wisps[rng.integers(20)], rng.normal(-0.05, 0.03), x0 + rng.normal(0, 190), y0 + rng.normal(0, 15), 1.0, 0.75)
    return np.stack([sun, heaps, np.clip(streaks, 0, 1)], -1)


def save(img, path):
    Image.fromarray((img * 255 + 0.5).astype(np.uint8)).save(path, quality=92, method=6)


if __name__ == "__main__":
    out = sys.argv[1]
    save(brush(), out + "/brush.webp")
    save(clouds(), out + "/clouds.webp")
