"""The two small jobs between a drawn sheet and a model.

    python3 tools/rig/sheets.py views <sheet.png> <folder>
        A sheet with one figure drawn from the front, the left and the back,
        side by side: gives front.png, left.png and back.png, each square
        with the figure in the middle, at one scale.

    python3 tools/rig/sheets.py faces <head.png> <grid.png>
        The model's own head from straight ahead, laid out six times, three
        across and two down, for six expressions to be drawn on.

See docs/FIGHTER_BODIES.md.
"""
import os
import sys

import numpy as np
from PIL import Image

SIDE = 2048
## Pixels: a gap wider than this parts two figures.
GAP = 60


def views(sheet, folder):
    im = Image.open(sheet).convert("RGB")
    a = np.array(im).astype(int)
    paper = np.median(np.concatenate([a[:60].reshape(-1, 3), a[-60:].reshape(-1, 3)]), axis=0)
    drawn = np.abs(a - paper).sum(2) > 60
    cols = np.nonzero(drawn.sum(0) > 12)[0]
    cuts = np.nonzero(np.diff(cols) > GAP)[0]
    spans = [(int(r[0]), int(r[-1])) for r in np.split(cols, cuts + 1) if r[-1] - r[0] > 150]
    if len(spans) != 3:
        sys.exit("found %d figures in a row and not three: %s" % (len(spans), spans))
    rows = np.nonzero(drawn.sum(1) > 12)[0]
    side = int((rows[-1] - rows[0]) * 1.10)
    os.makedirs(folder, exist_ok=True)
    for name, (x0, x1) in zip(("front", "left", "back"), spans):
        one = im.crop((x0 - 20, max(rows[0] - 20, 0), x1 + 20, min(rows[-1] + 20, im.height)))
        out = Image.new("RGB", (side, side), tuple(int(v) for v in paper))
        out.paste(one, ((side - one.width) // 2, (side - one.height) // 2))
        out.resize((SIDE, SIDE), Image.LANCZOS).save(os.path.join(folder, name + ".png"))


def faces(head, grid):
    one = Image.open(head).convert("RGB").resize((906, 765), Image.LANCZOS)
    out = Image.new("RGB", (906 * 3, 765 * 2))
    for i in range(6):
        out.paste(one, (i % 3 * 906, i // 3 * 765))
    out.save(grid)


if __name__ == "__main__":
    {"views": views, "faces": faces}[sys.argv[1]](*sys.argv[2:4])
