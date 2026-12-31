#!/usr/bin/env python3
"""Find what is suddenly there, or suddenly gone, in a recorded fight.

Reads the pictures of a run with one picture a tick and lists the steps where
a patch of the picture changes much more than in the step before and the step
after: an effect that starts at full size, a pool that vanishes, a stone that
flashes. Movement and camera turns change every step alike and are not listed.

    xvfb-run -a godot --path . --fixed-fps 60 -s tools/duel_shots.gd -- \\
        out/fight trades=water,fire seed=11 clip=380-740 step=1 --window=854x480
    python3 tools/find_pops.py out/fight [--top 20] [--sheet pops.jpg]

--sheet saves four pictures round each of the worst places: two before the
step and two after. Needs numpy and Pillow.
"""
import argparse
import glob
import os

import numpy as np
from PIL import Image

WIDE, HIGH, BLOCK = 640, 360, 16
# How much a patch has to change (of 255) beyond its neighbours in time, and
# how many patches of the picture have to.
JUMP, PATCHES = 14.0, 3
# The bars at the top change at once on purpose.
BARS = 4


def patches(a: np.ndarray, b: np.ndarray) -> np.ndarray:
    d = np.abs(a - b).mean(2)
    rows, cols = HIGH // BLOCK, WIDE // BLOCK
    return d[:rows * BLOCK, :cols * BLOCK].reshape(rows, BLOCK, cols, BLOCK).mean((1, 3))


def find(files: list) -> list:
    pictures = (np.asarray(Image.open(f).convert("RGB").resize((WIDE, HIGH), Image.BILINEAR), np.float32) for f in files)
    before = next(pictures)
    steps = []
    for now in pictures:
        steps.append(patches(before, now))
        before = now
    found = []
    for i in range(1, len(steps) - 1):
        over = steps[i] - 1.3 * np.maximum(steps[i - 1], steps[i + 1])
        over[:BARS] = 0.0
        where = over > JUMP
        if where.sum() >= PATCHES:
            y, x = np.nonzero(where)
            found.append((float(over[where].sum()), i, (x.mean() + 0.5) * BLOCK / WIDE, (y.mean() + 0.5) * BLOCK / HIGH))
    return sorted(found, reverse=True)


def sheet(files: list, found: list, out: str) -> None:
    wide, high = 520, 330
    page = Image.new("RGB", (wide * 4, high * len(found)))
    for row, (_, i, x, y) in enumerate(found):
        for col, k in enumerate(range(i - 1, i + 3)):
            im = Image.open(files[k])
            w, h = int(im.width * 0.4), int(im.width * 0.4 * high / wide)
            left = min(max(int(x * im.width) - w // 2, 0), im.width - w)
            top = min(max(int(y * im.height) - h // 2, 0), im.height - h)
            page.paste(im.crop((left, top, left + w, top + h)).resize((wide, high)), (wide * col, high * row))
    page.save(out, quality=88)


def main() -> None:
    ask = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ask.add_argument("pictures", help="folder with the pictures, in the order of their names")
    ask.add_argument("--top", type=int, default=20)
    ask.add_argument("--sheet", default="")
    args = ask.parse_args()
    files = sorted(glob.glob(os.path.join(args.pictures, "*.jpg")) + glob.glob(os.path.join(args.pictures, "*.png")))
    if len(files) < 4:
        ask.error("needs at least four pictures")
    found = find(files)
    for size, i, x, y in found[:args.top]:
        print("%s  size %5.0f  at %2.0f%% across, %2.0f%% down" % (os.path.basename(files[i + 1]), size, x * 100, y * 100))
    print("POPS steps=%d with=%d worst=%.0f" % (len(files) - 1, len(found), found[0][0] if found else 0.0))
    if args.sheet and found:
        sheet(files, found[:min(args.top, 12)], args.sheet)


if __name__ == "__main__":
    main()
