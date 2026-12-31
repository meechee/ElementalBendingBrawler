"""Paints the people in the stands: sixteen of them, sitting, and the same
sixteen on their feet with their arms up.

The picture holds shares of paint, not colours, so one figure can wear any
cloth: R skin, G the robe, B its trim, each already darkened where the
figure turns from the light. What is left dark is hair and ink. A is the
cut-out.
"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

COLS, ROWS_, W, H = 8, 4, 256, 320
Q = 4  # drawn this many times larger, then brought down


def smooth(points, closed=True, n=10):
    """A soft curve through the points."""
    p = np.asarray(points, float)
    m = len(p)
    out = []
    for i in range(m if closed else m - 1):
        g = [p[(i + j) % m] if closed else p[min(max(i + j, 0), m - 1)] for j in (-1, 0, 1, 2)]
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(0.5 * (2 * g[1] + (g[2] - g[0]) * t + (2 * g[0] - 5 * g[1] + 4 * g[2] - g[3]) * t * t + (3 * g[1] - g[0] - 3 * g[2] + g[3]) * t ** 3))
    if not closed:
        out.append(p[-1])
    return np.array(out)


class Page:
    """Shapes are laid in order; each takes a line of ink round it."""

    def __init__(self):
        self.im = Image.new("RGBA", (W * Q, H * Q), (0, 0, 0, 0))

    def px(self, p):
        p = np.asarray(p, float)
        return [((x + 0.5) * W * Q, (1 - y) * H * Q) for x, y in p]

    def fill(self, points, paint, shade=None, ink=3.4, curve=True, closed=True):
        """`paint` is the (skin, robe, trim) share; `shade` a second outline
        whose overlap with this one is darkened."""
        p = smooth(points, closed) if curve else np.asarray(points, float)
        m = Image.new("L", self.im.size, 0)
        ImageDraw.Draw(m).polygon(self.px(p), fill=255)
        if ink:
            fat = m.copy()
            ImageDraw.Draw(fat).line(self.px(np.concatenate([p, p[:2]])), fill=255, width=int(ink * Q), joint="curve")
            self.im.paste((0, 0, 0, 255), mask=fat)
        self.im.paste(tuple(int(c * 255) for c in paint) + (255,), mask=m)
        if shade is not None:
            s = Image.new("L", self.im.size, 0)
            ImageDraw.Draw(s).polygon(self.px(smooth(shade) if curve else shade), fill=255)
            both = Image.fromarray(np.minimum(np.asarray(m), np.asarray(s)))
            self.im.paste(tuple(int(c * 255 * 0.62) for c in paint) + (255,), mask=both)

    def line(self, points, width=2.0, paint=(0, 0, 0)):
        ImageDraw.Draw(self.im).line(self.px(smooth(points, False)), fill=tuple(int(c * 255) for c in paint) + (255,), width=int(width * Q), joint="curve")


def figure(who, up):
    """One person, facing us. x runs -0.5 to 0.5, y 0 to 1 up the card."""
    r = np.random.default_rng(900 + who)
    pg = Page()
    skin, robe, trim = (1.0, 0, 0), (0, 1.0, 0), (0, 0, 1.0)
    wide = r.uniform(0.92, 1.14)
    tilt = r.uniform(-0.025, 0.025)
    hy = 0.735 + r.uniform(-0.03, 0.02) + (0.03 if up else 0)     # middle of the head
    sh = hy - 0.165                                                # shoulders
    sx = 0.155 * wide
    # Lap and shins: a wide soft heap of cloth.
    lap = 0.30 + r.uniform(-0.02, 0.02)
    k = 0.245 * wide
    pg.fill([(-k, 0.02), (-k * 1.08, lap * 0.55), (-k * 0.86, lap), (0, lap + 0.03), (k * 0.86, lap), (k * 1.08, lap * 0.55), (k, 0.02), (0, -0.02)], robe,
            [(0.02, lap + 0.05), (k * 1.4, lap + 0.1), (k * 1.4, -0.05), (0.06, -0.05), (0.03, 0.15)])
    for x in (-0.55, -0.12, 0.38):
        pg.line([(k * x, lap * 0.86), (k * x * 1.15, lap * 0.45), (k * x * 1.05, 0.05)], 1.8)
    # Body.
    pg.fill([(-sx * 0.95, lap - 0.02), (-sx * 1.06, (sh + lap) / 2), (-sx, sh - 0.02), (-sx * 0.45, sh + 0.045), (sx * 0.45, sh + 0.045), (sx, sh - 0.02), (sx * 1.06, (sh + lap) / 2), (sx * 0.95, lap - 0.02)], robe,
            [(sx * 0.25, sh + 0.08), (sx * 1.6, sh + 0.05), (sx * 1.6, lap - 0.1), (sx * 0.15, lap - 0.1), (sx * 0.38, (sh + lap) / 2)])
    # Sash.
    y = lap + 0.055
    pg.fill([(-sx, y - 0.025), (sx, y - 0.025), (sx, y + 0.03), (-sx, y + 0.03)], trim, [(sx * 0.2, y + 0.05), (sx * 1.3, y + 0.05), (sx * 1.3, y - 0.05), (sx * 0.2, y - 0.05)], 2.4, curve=False)
    # Crossed collar.
    pg.fill([(-0.075, sh + 0.05), (-0.04, sh + 0.06), (0.065, y + 0.05), (0.02, y + 0.04)], trim, ink=2.0, curve=False)
    pg.fill([(0.075, sh + 0.05), (0.04, sh + 0.06), (-0.035, sh - 0.075), (0.005, sh - 0.10)], trim, ink=2.0, curve=False)
    # Arms.
    pose = r.integers(0, 3)
    if up:
        for s in (-1, 1):
            a = r.uniform(0.10, 0.42) * s
            top = np.array([s * sx * 0.95 + np.sin(a) * 0.28, sh + 0.255 + r.uniform(-0.06, 0.04)])
            root = np.array([s * sx * 0.86, sh - 0.01])
            elbow = (root + top) / 2 + np.array([s * 0.05, -0.02])
            pg.fill([top + [-0.028, -0.02], top + [0.028, -0.02], top + [0.034, 0.045], top + [0, 0.07], top + [-0.034, 0.045]], skin, ink=2.8)
            pg.fill([root + [-0.05 * s, -0.06], elbow + [s * 0.075, -0.075], top + [s * 0.065, -0.075], top + [-s * 0.045, -0.045], elbow + [-s * 0.035, 0.02], root + [-0.03 * s, 0.05]], robe,
                    [root + [0.02, -0.1], elbow + [s * 0.12, -0.12], top + [s * 0.1, -0.1], elbow + [s * 0.03, -0.02]])
    elif pose == 0:  # hands folded in the lap
        for s in (-1, 1):
            pg.fill([(s * sx * 0.95, sh), (s * sx * 1.35, sh - 0.12), (s * sx * 1.28, lap + 0.04), (s * 0.05, lap - 0.015), (s * 0.05, lap + 0.055), (s * sx * 0.85, lap + 0.09), (s * sx * 0.75, sh - 0.12)], robe,
                    [(s * sx * 1.5, sh), (s * sx * 1.5, lap), (0, lap - 0.05), (s * 0.06, lap + 0.02), (s * sx * 1.12, lap + 0.05)])
        pg.fill([(-0.05, lap - 0.005), (0.05, lap - 0.005), (0.055, lap + 0.04), (0, lap + 0.055), (-0.055, lap + 0.04)], skin, ink=2.6)
    elif pose == 1:  # leaning on the knees
        for s in (-1, 1):
            e = np.array([s * sx * 1.5, lap + 0.09]); h = np.array([s * sx * 0.95, lap - 0.01])
            pg.fill([(s * sx * 0.95, sh), (s * sx * 1.28, sh - 0.09), e + [s * 0.01, 0.0], h + [s * 0.04, -0.03], h + [-s * 0.04, 0.02], e + [-s * 0.10, 0.03], (s * sx * 0.75, sh - 0.12)], robe,
                    [(s * sx * 1.8, sh), e + [s * 0.1, -0.1], h + [0, -0.06], e + [-s * 0.05, 0.0]])
            pg.fill([h + [-0.04, -0.03], h + [0.04, -0.03], h + [0.035, 0.025], h + [-0.035, 0.025]], skin, ink=2.6)
    else:  # one hand to the chin, one across
        s = r.choice([-1, 1])
        pg.fill([(-s * sx * 0.95, sh), (-s * sx * 1.35, sh - 0.12), (-s * sx * 1.2, lap + 0.06), (s * 0.06, lap + 0.04), (s * 0.06, lap + 0.10), (-s * sx * 0.75, lap + 0.13), (-s * sx * 0.75, sh - 0.12)], robe)
        chin = np.array([s * 0.05, hy - 0.10])
        pg.fill([(s * sx * 0.95, sh), (s * sx * 1.45, sh - 0.14), (s * sx * 1.1, lap + 0.08), chin + [s * 0.055, -0.045], chin + [-s * 0.02, -0.05], (s * sx * 0.6, lap + 0.17)], robe,
                [(s * sx * 1.7, sh), (s * sx * 1.7, lap), (s * sx * 0.7, lap + 0.02), (s * sx * 1.0, sh - 0.12)])
        pg.fill([chin + [-0.035, -0.05], chin + [0.035, -0.05], chin + [0.04, 0.01], chin + [-0.03, 0.015]], skin, ink=2.6)
    # Neck and head.
    x = tilt
    pg.fill([(-0.036, sh + 0.01), (0.036, sh + 0.01), (0.036 + x * 0.5, hy - 0.05), (-0.036 + x * 0.5, hy - 0.05)], skin, [(-0.1, hy), (0.1, hy), (0.1, sh + 0.045), (-0.1, sh + 0.035)], 2.4, curve=False)
    fw, fh = 0.078 * r.uniform(0.92, 1.1), 0.098 * r.uniform(0.95, 1.08)
    style = who % 8
    hair = (0.03, 0.02, 0.02) if who % 5 else (0.16, 0.13, 0.13)
    if style in (2, 6):  # long hair falls behind the face
        pg.fill([(x - fw * 1.35, hy + 0.02), (x - fw * 1.45, sh - 0.02), (x - fw * 0.6, sh - 0.08), (x + fw * 0.6, sh - 0.08), (x + fw * 1.45, sh - 0.02), (x + fw * 1.35, hy + 0.02), (x, hy + fh * 1.3)], hair, ink=2.4)
        pg.fill([(-0.036, sh + 0.01), (0.036, sh + 0.01), (0.036, hy - 0.05), (-0.036, hy - 0.05)], (0.62, 0, 0), ink=0, curve=False)
    pg.fill([(x, hy - fh), (x + fw * 0.62, hy - fh * 0.68), (x + fw, hy), (x + fw * 0.86, hy + fh * 0.7), (x, hy + fh), (x - fw * 0.86, hy + fh * 0.7), (x - fw, hy), (x - fw * 0.62, hy - fh * 0.68)], skin,
            [(x + fw * 0.45, hy + fh * 1.2), (x + fw * 1.4, hy + fh), (x + fw * 1.4, hy - fh * 1.2), (x + fw * 0.1, hy - fh * 1.2), (x + fw * 0.62, hy - fh * 0.3)], 3.0)
    for s in (-1, 1):
        pg.line([(x + s * fw * 0.24, hy + fh * 0.08), (x + s * fw * 0.62, hy + fh * 0.10)], 3.4)
        pg.line([(x + s * fw * 0.18, hy + fh * 0.30), (x + s * fw * 0.68, hy + fh * (0.40 if up else 0.34))], 2.0)
    pg.line([(x + fw * 0.02, hy - fh * 0.05), (x + fw * 0.10, hy - fh * 0.26)], 1.6)
    if up:
        pg.fill([(x - fw * 0.28, hy - fh * 0.42), (x + fw * 0.28, hy - fh * 0.42), (x + fw * 0.16, hy - fh * 0.72), (x - fw * 0.16, hy - fh * 0.72)], (0.10, 0, 0), ink=1.4)
    else:
        pg.line([(x - fw * 0.22, hy - fh * 0.54), (x + fw * 0.24, hy - fh * 0.52)], 2.0)
    crown = [(x - fw * 1.10, hy + fh * 0.02), (x - fw * 1.14, hy + fh * 0.66), (x - fw * 0.55, hy + fh * 1.20), (x + fw * 0.55, hy + fh * 1.20), (x + fw * 1.14, hy + fh * 0.66), (x + fw * 1.10, hy + fh * 0.02)]
    if style == 0:  # topknot
        pg.fill([(x - 0.032, hy + fh * 1.1), (x - 0.038, hy + fh * 1.5), (x, hy + fh * 1.72), (x + 0.038, hy + fh * 1.5), (x + 0.032, hy + fh * 1.1)], hair, ink=2.0)
        pg.fill(crown + [(x + fw * 0.82, hy + fh * 0.52), (x, hy + fh * 0.66), (x - fw * 0.82, hy + fh * 0.52)], hair, ink=2.0)
    elif style == 1:  # side parting
        pg.fill(crown + [(x + fw * 0.84, hy + fh * 0.44), (x + fw * 0.15, hy + fh * 0.80), (x - fw * 0.80, hy + fh * 0.36)], hair, ink=2.0)
    elif style == 2:
        pg.fill(crown + [(x + fw * 0.80, hy + fh * 0.30), (x + fw * 0.05, hy + fh * 0.84), (x - fw * 0.80, hy + fh * 0.30)], hair, ink=2.0)
    elif style == 3:  # cloth cap
        pg.fill([(x - fw * 1.12, hy + fh * 0.36), (x - fw * 1.05, hy + fh * 1.02), (x, hy + fh * 1.42), (x + fw * 1.05, hy + fh * 1.02), (x + fw * 1.12, hy + fh * 0.36), (x, hy + fh * 0.52)], trim, [(x + fw * 0.3, hy + fh * 1.6), (x + fw * 1.5, hy + fh * 1.4), (x + fw * 1.5, hy), (x + fw * 0.5, hy + fh * 0.4)], 2.8)
    elif style == 4:  # two buns
        for s in (-1, 1):
            c = np.array([x + s * fw * 0.86, hy + fh * 1.02])
            pg.fill([c + [np.cos(a) * 0.034, np.sin(a) * 0.030] for a in np.linspace(0, 2 * np.pi, 8, endpoint=False)], hair, ink=2.0)
        pg.fill(crown + [(x + fw * 0.80, hy + fh * 0.44), (x, hy + fh * 0.58), (x - fw * 0.80, hy + fh * 0.44)], hair, ink=2.0)
    elif style == 5:  # bald, with a beard
        pg.fill([(x - fw * 0.72, hy - fh * 0.44), (x - fw * 0.30, hy - fh * 0.34), (x + fw * 0.30, hy - fh * 0.34), (x + fw * 0.72, hy - fh * 0.44), (x + fw * 0.42, hy - fh * 1.15), (x, hy - fh * 1.55), (x - fw * 0.42, hy - fh * 1.15)], (0.24, 0.20, 0.20) if who > 7 else hair, ink=2.0)
    elif style == 6:  # tied band
        pg.fill(crown + [(x + fw * 0.80, hy + fh * 0.36), (x - fw * 0.10, hy + fh * 0.72), (x - fw * 0.80, hy + fh * 0.36)], hair, ink=2.0)
        pg.fill([(x - fw * 1.10, hy + fh * 0.56), (x + fw * 1.10, hy + fh * 0.56), (x + fw * 1.06, hy + fh * 0.78), (x - fw * 1.06, hy + fh * 0.78)], trim, ink=1.8, curve=False)
    else:  # wide straw hat
        pg.fill([(x - fw * 2.1, hy + fh * 0.42), (x - fw * 0.7, hy + fh * 0.98), (x, hy + fh * 1.52), (x + fw * 0.7, hy + fh * 0.98), (x + fw * 2.1, hy + fh * 0.42), (x, hy + fh * 0.58)], (0.35, 0.10, 0.45),
                [(x + fw * 0.1, hy + fh * 1.7), (x + fw * 2.4, hy + fh), (x + fw * 2.4, hy + fh * 0.2), (x + fw * 0.4, hy + fh * 0.4)], 2.8)
    return pg.im


def crowd():
    page = np.zeros((H * ROWS_, W * COLS, 4))
    for i in range(32):
        im = np.asarray(figure(i % 16, i >= 16)).astype(float) / 255
        a = im[..., 3:4]
        small = lambda x: x.reshape(H, Q, W, Q, -1).mean((1, 3))
        cover = small(a)
        paint = small(im[..., :3] * a) / np.maximum(cover, 1e-4)
        y, x = (i // COLS) * H, (i % COLS) * W
        page[y:y + H, x:x + W, :3] = np.where(cover > 0, paint, 0)
        page[y:y + H, x:x + W, 3:] = cover
    return page
