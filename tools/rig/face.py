"""From a sheet of drawn expressions to the marks a face is painted with.

The sheet is our own render of the model's head, straight from the front, six
times over (figure_sheet.gd, see docs/FIGHTER_BODIES.md), with the features
redrawn. So a place on the sheet is a place on the head. What is kept is not
the picture but what every spot of it is: white of the eye or tooth, iris,
mouth, or ink. The game paints those over the skin in whatever colours the
fighter has.
"""
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from skimage.registration import phase_cross_correlation

from surface import hex_rgb, lab, light, smooth_step

## In the order of the sheet, three across and two down.
NAMES = ["calm", "fierce", "shout", "grit", "pain", "out"]
## Texels along one side of an expression on the map, and the square of the
## face it shows in metres.
SIZE, SPAN = 512, 0.180

WHITE, IRIS, MOUTH, TONGUE = "f4f1ea", "4a484e", "55262b", "c56a6c"


def _cells(image, across=3, down=2):
    h, w = image.shape[0] / down, image.shape[1] / across
    return [image[round(r * h):round((r + 1) * h), round(c * w):round((c + 1) * w)] for r in range(down) for c in range(across)]


def _classes(cell, eyes, mouth, skin, iris):
    """One expression: how much of every pixel is white, iris, mouth or
    tongue, and how much ink lies over it. `eyes` and `mouth` are where on the
    cell either may be, `skin` and `iris` the colours those have there."""
    here = lab(cell).reshape(cell.shape)
    names = [skin, WHITE, iris, MOUTH, TONGUE]
    want = np.array([lab([hex_rgb(n)])[0] for n in names])
    d = np.linalg.norm(here[:, :, None] - want, axis=3)
    d[..., 1] = np.where(eyes | mouth, d[..., 1], 999)
    chroma = np.hypot(here[..., 1], here[..., 2])
    d[..., 2] = np.where(eyes & (chroma < np.hypot(*want[2, 1:]) + 9), d[..., 2], 999)
    d[..., 3:] = np.where(mouth[..., None], d[..., 3:], 999)
    base = d.argmin(2)
    # Lines say nothing about what they are drawn on. Let what is beside them
    # run on underneath.
    dark = here[..., 0] < np.where(eyes, 21, 13)
    sure = ~dark & (d.min(2) < 24)
    for k in range(1, 5):
        own = nd.binary_opening(sure & (base == k), np.ones((3, 3) if k < 3 else (5, 5)))
        sure &= (base != k) | own
    near = nd.distance_transform_edt(~sure, return_distances=False, return_indices=True)
    base = base[near[0], near[1]]
    tone = light(np.array([hex_rgb(n) for n in names], float))
    ink = tone[0] * 0.10
    over = np.clip((tone[base] * 0.94 - light(cell)) / (tone[base] * 0.94 - ink), 0, 1)
    return base, over


def covers(plan, x, y):
    """How much a place on the head belongs to the drawn features, 0 to 1.
    The outline of the face and the hair are the model's own."""
    wide, low_wide, mid, down, top = plan["face"]
    low = smooth_step((1.0 - np.hypot(x / low_wide, np.minimum(y - mid, 0) / down)) * 14)
    return np.where(y < mid, low, smooth_step((wide - np.abs(x)) / 0.003)) * smooth_step((top - y) / 0.004)


def build(plan):
    """`plan` is {sheet, render: paths, eyes: (x, y), mouth: (half width, y),
    face: (half width at the eyes, half width at the mouth, height that parts
    the two, how far the chin is below that, top), blink: the height under
    the brows, iris: its colour on the sheet if that is no dark grey}, all in
    metres on the head. Returns the map as an RGBA picture
    (white, iris, mouth and tongue, ink) and where it lies: left, top, side,
    the height that parts eyes from mouth, the one under the brows, and how
    far back on the head it goes."""
    sheet = np.array(Image.open(plan["sheet"]).convert("RGB")).astype(float)
    ours = Image.open(plan["render"]).convert("RGB")
    y_mid, tall = plan.get("middle", 1.605), plan.get("tall", 0.30)
    x0, y0, split = SPAN / 2, plan["face"][4] + 0.012, plan["face"][2]
    out = np.zeros((SIZE * 2, SIZE * 3, 4))
    cells = _cells(sheet)
    skin = "%02x%02x%02x" % tuple(int(v) for v in np.median(cells[0][int(cells[0].shape[0] * 0.62):int(cells[0].shape[0] * 0.70), int(cells[0].shape[1] * 0.46):int(cells[0].shape[1] * 0.54)].reshape(-1, 3), axis=0))
    print("  face: skin on the sheet is", skin)
    for i, cell in enumerate(cells):
        h, w = cell.shape[:2]
        still = light(np.array(ours.resize((w, h), Image.LANCZOS)).astype(float))
        shift = phase_cross_correlation(still, light(cell), upsample_factor=10)[0]
        px = tall / h
        yy, xx = np.mgrid[0:h, 0:w]
        # Where on the head every pixel is. The fighter's left is on our right.
        y = y_mid + (0.5 - (yy + shift[0] + 0.5) / h) * tall
        x = -((xx + shift[1] + 0.5) - w / 2) * px
        ex, ey = plan["eyes"]
        eyes = ((np.abs(np.abs(x) - ex) < 0.0225) & (np.abs(y - ey) < 0.0140))
        mx, my = plan["mouth"]
        mouth = (np.abs(x) < mx) & (np.abs(y - my) < 0.027) & (y < split)
        base, over = _classes(cell, eyes, mouth, skin, plan.get("iris", IRIS))
        keep = covers(plan, x, y)
        layers = np.stack([base == 1, base == 2, (base == 3) * 0.5 + (base == 4) * 1.0, over], 2).astype(float) * keep[..., None]
        # On to the square map: one texel is a little finer than a pixel.
        v, u = np.mgrid[0:SIZE, 0:SIZE]
        tx, ty = x0 - (u + 0.5) / SIZE * SPAN, y0 - (v + 0.5) / SIZE * SPAN
        row = (0.5 - (ty - y_mid) / tall) * h - 0.5 - shift[0]
        col = -tx / px + w / 2 - 0.5 - shift[1]
        r, c = divmod(i, 3)
        for k in range(4):
            soft = nd.gaussian_filter(layers[..., k], 0.45)
            out[r * SIZE:(r + 1) * SIZE, c * SIZE:(c + 1) * SIZE, k] = nd.map_coordinates(soft, [row, col], order=1, mode="constant")
        print("  face %-6s moved by %.1f, %.1f px" % (NAMES[i], shift[0], shift[1]))
    return np.clip(np.round(out * 255), 0, 255).astype(np.uint8), [x0, y0, SPAN, split, plan["blink"], plan.get("deep", 0.0)]
