"""Faces drawn on a head: lids, brows, furrows, mouths, one set for each
expression. Everything here is a mark laid on the skin (see ink.py); the head
under it stays the same, except for a jaw that opens.

All numbers are metres on the face seen from the front, for the fighter's
right side; the left mirrors it.
"""
from ink import *

# lid: the upper lid from the inner corner to the outer; low: the lower lid.
# brow: its middle line, inner end first; heavy: its thickness along the way.
EYES = {
    "calm": {"lid": [(0.0180, 0.1020), (0.0270, 0.1100), (0.0420, 0.1125), (0.0565, 0.1060)], "low": [(0.0180, 0.1020), (0.0300, 0.0962), (0.0440, 0.0958), (0.0565, 0.1060)],
             "brow": [(0.0115, 0.1240), (0.0300, 0.1295), (0.0500, 0.1310), (0.0680, 0.1235)], "furrow": 0.0, "lift": 0.0},
    "fierce": {"lid": [(0.0190, 0.1000), (0.0290, 0.1058), (0.0430, 0.1102), (0.0575, 0.1080)], "low": [(0.0190, 0.1000), (0.0310, 0.0958), (0.0450, 0.0962), (0.0575, 0.1080)],
               "brow": [(0.0085, 0.1115), (0.0270, 0.1185), (0.0480, 0.1300), (0.0700, 0.1255)], "furrow": 1.0, "lift": 0.0},
    "grit": {"lid": [(0.0195, 0.0992), (0.0290, 0.1032), (0.0430, 0.1070), (0.0570, 0.1062)], "low": [(0.0195, 0.0992), (0.0310, 0.0970), (0.0450, 0.0976), (0.0570, 0.1062)],
             "brow": [(0.0080, 0.1095), (0.0270, 0.1155), (0.0480, 0.1268), (0.0700, 0.1230)], "furrow": 1.0, "lift": 1.0},
    "shout": {"lid": [(0.0185, 0.1005), (0.0285, 0.1080), (0.0430, 0.1130), (0.0580, 0.1090)], "low": [(0.0185, 0.1005), (0.0310, 0.0945), (0.0450, 0.0950), (0.0580, 0.1090)],
              "brow": [(0.0080, 0.1130), (0.0270, 0.1215), (0.0480, 0.1345), (0.0700, 0.1290)], "furrow": 1.0, "lift": 1.0},
    "pain": {"lid": None, "shut": [(0.0170, 0.1035), (0.0300, 0.0985), (0.0440, 0.0990), (0.0590, 0.1050)],
             "brow": [(0.0085, 0.1140), (0.0270, 0.1165), (0.0480, 0.1225), (0.0690, 0.1185)], "furrow": 1.0, "lift": 1.0, "squeeze": True},
    "out": {"lid": None, "shut": [(0.0180, 0.1000), (0.0300, 0.0955), (0.0440, 0.0955), (0.0570, 0.1000)],
            "brow": [(0.0120, 0.1280), (0.0300, 0.1300), (0.0500, 0.1285), (0.0680, 0.1200)], "furrow": 0.0, "lift": 0.0},
}


def portrait(f, brow=1.0, iris=0.0086, lash=1.0, lines=1.0, mouth=True, reach=1.0):
    """Every expression as {name: [mark, ...]}. `brow` thickens the brows,
    `lines` the marks of age and weather, `reach` widens the eyes. With
    mouth off, the open and bared mouths are left to the model."""
    c = front(f, -0.22)
    out = {}
    for name, o in EYES.items():
        marks = []
        for sx in (-1, 1):
            S = lambda pts: [(x * sx * (1.0 if x < 0.012 else reach), y) for x, y in pts]
            if o["lid"]:
                lid, low = curve(S(o["lid"]), 18), curve(S(o["low"]), 18)
                # The shadow the brow throws into the socket.
                brow_line = curve(S(o["brow"]), 18)
                marks.append(fill(c, lerp(brow_line, lid, 0.15)[2:], lid[2:], "skin~", 14, 4, 0.0005))
                marks.append(fill(c, lid, low, "eye", 18, 5, 0.0008))
                # An iris cut off by the lids.
                cx, cy = sx * 0.0385 * reach, 0.1040
                for mat, r, lift in (("iris", iris, 0.0014), ("pupil", iris * 0.50, 0.0019)):
                    x = np.linspace(cx - r, cx + r, 13)
                    half = np.sqrt(np.clip(r * r - (x - cx) ** 2, 0, None)) * 1.10
                    order = np.argsort(lid[:, 0])
                    hi = np.interp(x, lid[order, 0], lid[order, 1])
                    order = np.argsort(low[:, 0])
                    lo = np.interp(x, low[order, 0], low[order, 1])
                    top = np.clip(cy + half, lo, hi)
                    bot = np.clip(cy - half, lo, hi)
                    marks.append(_between(c, x, top, bot, mat, lift))
                gx = cx - 0.0030
                x = np.linspace(gx - 0.0021, gx + 0.0021, 7)
                half = np.sqrt(np.clip(0.0021 ** 2 - (x - gx) ** 2, 0, None))
                marks.append(_between(c, x, 0.1072 + half, 0.1072 - half, "glint", 0.0024))
                end = np.array(S([o["lid"][-1]]))[0]
                wing = np.vstack([lid, [end + [sx * 0.0050, -0.0012]]])
                marks.append(ink(c, wing, 0.0050 * lash, 20, 0.62, 0.9, 0.0022, "line"))
                marks.append(ink(c, low[7:], 0.0022, 10, 0.6, 0.8, 0.0018, "line"))
                marks.append(ink(c, S([(0.0240, 0.0900), (0.0370, 0.0872), (0.0500, 0.0900)]), 0.0020 * lines, 9, 0.4, 1.0, 0.0012, "crease"))
            else:
                marks.append(ink(c, S(o["shut"]), 0.0058 * lash, 18, 0.55, 0.8, 0.0022, "line"))
                if o.get("squeeze"):
                    for y0, y1 in ((0.1085, 0.1150), (0.1045, 0.1055), (0.1010, 0.0965)):
                        marks.append(ink(c, S([(0.0600, y0), (0.0665, lerp(y0, y1, 0.6)), (0.0720, y1)]), 0.0030 * lines, 7, 0.2, 1.0, 0.0016))
                    marks.append(ink(c, S([(0.0200, 0.0940), (0.0340, 0.0905), (0.0500, 0.0930)]), 0.0030 * lines, 10, 0.4, 1.0, 0.0014))
            # The brow: heavy at the nose, breaking up into hairs at its end.
            b = curve(S(o["brow"]), 18)
            u = np.linspace(0, 1, 18)
            half = 0.0058 * brow * (0.78 + 0.32 * np.sin(np.pi * np.clip(u * 1.25, 0, 1))) * (1 - np.clip((u - 0.55) / 0.45, 0, 1) ** 1.6 * 0.90)
            up = np.column_stack([np.zeros(18), np.ones(18)])
            marks.append(fill(c, b + up * half[:, None], b - up * (half * 0.92)[:, None], "brow", 18, 4, 0.0030))
            for u0 in (0.16, 0.34, 0.52, 0.70):
                k = int(u0 * 17)
                a = b[k] + [0, half[k] * 0.7]
                marks.append(ink(c, [a, a + [sx * 0.0045, 0.0032], a + [sx * 0.0095, 0.0040 + half[k] * 0.2]], 0.0030, 6, 0.1, 1.0, 0.0031, "brow"))
            if o["furrow"] > 0:
                marks.append(ink(c, S([(0.0050, 0.1350), (0.0062, 0.1260), (0.0040, 0.1170)]), 0.0032 * lines, 9, 0.6, 1.0, 0.0014))
                marks.append(ink(c, S([(0.0040, 0.1080), (0.0095, 0.1055), (0.0130, 0.1010)]), 0.0024 * lines, 8, 0.3, 1.0, 0.0014))
            if o["lift"] > 0:
                marks.append(ink(c, S([(0.0080, 0.1500), (0.0260, 0.1530), (0.0440, 0.1590)]), 0.0024 * lines, 10, 0.4, 1.0, 0.0013))
                marks.append(ink(c, S([(0.0140, 0.1615), (0.0280, 0.1640), (0.0400, 0.1690)]), 0.0020 * lines, 9, 0.4, 1.0, 0.0013))
            # Nose: the wing, and the fold that runs from it round the mouth.
            marks.append(ink(c, S([(0.0140, 0.0868), (0.0205, 0.0800), (0.0170, 0.0716)]), 0.0032, 10, 0.55, 0.8, 0.0014))
            marks.append(fill(c, S([(0.0040, 0.0716), (0.0080, 0.0728), (0.0125, 0.0712)]), S([(0.0040, 0.0700), (0.0080, 0.0700), (0.0125, 0.0700)]), "ink", 7, 3, 0.0012))
            deep = {"shout": 1.5, "grit": 1.5, "pain": 1.5}.get(name, 1.0)
            marks.append(ink(c, S([(0.0215, 0.0800), (0.0315, 0.0715), (0.0385, 0.0595)]), 0.0026 * deep * lines, 11, 0.4, 1.0, 0.0014))
            if lines > 0.5:
                marks += hatch(c, (sx * 0.0560, 0.0770), (sx * 0.55, 1.0), 0.0150, 4, 0.0058, 0.0020, 5)
            # Under the nose it is always dark.
            marks.append(fill(c, S([(0.0, 0.0722), (0.0085, 0.0735), (0.0165, 0.0725)]), S([(0.0, 0.0650), (0.0085, 0.0660), (0.0165, 0.0690)]), "skin~", 8, 3, 0.0005))
        if name in ("calm", "fierce"):
            dip = 0.0010 if name == "calm" else 0.0040
            marks.append(ink(c, [(-0.0205, 0.0430 - dip), (-0.0080, 0.0436), (0.0080, 0.0436), (0.0205, 0.0430 - dip)], 0.0036, 16, 0.5, 0.7, 0.0018, "line"))
            marks.append(ink(c, [(-0.0090, 0.0345), (0.0, 0.0330), (0.0090, 0.0345)], 0.0026, 9, 0.5, 0.9, 0.0014, "crease"))
        elif mouth and name in ("pain", "grit"):
            marks += bared(c)
        elif mouth and name == "out":
            marks += slack(c)
        elif mouth and name == "shout":
            marks += slack(c, 0.0225, 0.0190)
        out[name] = marks
    return out


def _between(c, x, top, bot, mat, lift):
    return fill(c, np.column_stack([x, top]), np.column_stack([x, bot]), mat, len(x), 4, lift)


def bared(c, wide=0.0240, y=0.0405):
    """Teeth clenched: lips drawn back square."""
    top = [(-wide, y + 0.0020), (-wide * 0.55, y + 0.0092), (0, y + 0.0078), (wide * 0.55, y + 0.0092), (wide, y + 0.0020)]
    low = [(-wide, y + 0.0020), (-wide * 0.62, y - 0.0082), (0, y - 0.0094), (wide * 0.62, y - 0.0082), (wide, y + 0.0020)]
    out = [fill(c, top, low, "teeth", 18, 5, 0.0020)]
    out.append(ink(c, [(-wide * 0.92, y + 0.0014), (0, y - 0.0004), (wide * 0.92, y + 0.0014)], 0.0022, 16, 0.5, 0.4, 0.0026, "line"))
    for i in range(-3, 4):
        x = i * wide * 0.235
        out.append(ink(c, [(x, y + 0.0076), (x, y - 0.0080)], 0.0013, 6, 0.5, 0.5, 0.0026, "line"))
    for edge in (top, low):
        out.append(ink(c, edge, 0.0042, 20, 0.5, 0.5, 0.0028, "line"))
    return out


def slack(c, wide=0.0140, tall=0.0085, y=0.0415):
    top = [(-wide, y), (-wide * 0.6, y + 0.0042), (wide * 0.6, y + 0.0042), (wide, y)]
    low = [(-wide, y), (-wide * 0.6, y - tall), (wide * 0.6, y - tall), (wide, y)]
    return [fill(c, top, low, "mouth", 14, 4, 0.0020), ink(c, top, 0.0034, 14, 0.5, 0.6, 0.0026, "line"), ink(c, low, 0.0028, 14, 0.5, 0.6, 0.0026, "line")]


def blade(path, width, thick, centre, n=11, around=8, root=0.72, soft=0.45, tip=1.7):
    """One lock of hair as its own little mesh: broad and flat, ending in a
    true point. Returns (v, n, t, s, ridge): `s` are normals to light it by,
    leaning on the round of the head so a whole head of locks still reads as
    one mass; `ridge` is (points, normals, side) for drawing along it."""
    line = curve(path, n)
    way = np.gradient(line, axis=0)
    way /= np.linalg.norm(way, axis=1, keepdims=True)
    out = line - np.asarray(centre, float)
    out -= (out * way).sum(1, keepdims=True) * way
    out /= np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-9)
    side = np.cross(way, out)
    u = np.linspace(0, 1, n)
    w = width * np.minimum(1.0, root + u * 1.3) * (1 - u ** tip)
    h = thick * np.minimum(1.0, root + u * 1.3) * (1 - u ** (tip + 0.5))
    a = np.linspace(0, 2 * np.pi, around, endpoint=False)
    ca, sa = np.cos(a), np.sin(a)
    # A blunt ridge on the outside and a flat back.
    lens = np.where(ca > 0, ca, ca * 0.45)
    v = (line[:, None] + side[:, None] * (w[:, None] * sa)[..., None] + out[:, None] * (h[:, None] * lens)[..., None]).reshape(-1, 3)
    nn = side[:, None] * (sa * thick)[None, :, None] + out[:, None] * (np.where(ca > 0, ca, ca * 0.9) * width)[None, :, None] + way[:, None] * (u ** 3 * width * 0.9)[:, None, None]
    nn = nn.reshape(-1, 3)
    nn /= np.linalg.norm(nn, axis=1, keepdims=True)
    t = []
    for i in range(n - 1):
        for j in range(around):
            p, q = i * around + j, i * around + (j + 1) % around
            t += [[p, q, p + around], [q, q + around, p + around]]
    v, nn, t = facing(v, nn, np.array(t))
    round_ = v - np.asarray(centre, float)
    round_ /= np.linalg.norm(round_, axis=1, keepdims=True)
    s = round_ * (1 - soft) + nn * soft
    s /= np.linalg.norm(s, axis=1, keepdims=True)
    return v, nn, t, s, (line + out * h[:, None], out, side * w[:, None])


def comb(ridge, off, a, b, w, mat="ink", lift=0.0012, n=12):
    """A stroke along a blade: `off` across it from -1 to 1, from a to b
    along it."""
    p, out, side = ridge
    u = np.linspace(a, b, n) * (len(p) - 1)
    at = lambda q: np.column_stack([np.interp(u, np.arange(len(q)), q[:, k]) for k in range(3)])
    drop = np.sqrt(max(1 - off * off, 0.0))
    o = at(out)
    c = at(p) + at(side) * off
    # Follow the lens down towards the edge of the blade.
    depth = np.linalg.norm(at(side), axis=1) * 0.30 * (1 - drop)
    v, vn, t = strip(c - o * depth[:, None], o, w * swell(np.linspace(0, 1, n), 0.35, 1.0), lift)
    return mat, v, vn, t
