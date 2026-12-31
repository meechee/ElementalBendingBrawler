"""The second Stonewright: a porter, who carries what the mason lays. Same
trade, same build, same stance, and nothing else the same at a glance: a dark
sleeveless jerkin where the mason is pale, a pale apron where the mason is
green, a quilted leather carrying pad across the shoulders and down the back,
cropped hair and a heavy moustache instead of the beard."""
import body
from stonewright import *


def jerkin(m, torso):
    """Sleeveless and cut square at the shoulder, so the arms are bare."""
    full = lambda p: 0.018 + 0.021 * np.exp(-((p[:, 1] - 1.028) / 0.034) ** 2)
    trunk = between(lambda p: torso(p) - full(p), 0.955, 1.52)
    armhole = lambda p: np.abs(p[:, 0]) - 0.236 - 0.55 * np.clip(1.335 - p[:, 1], 0, 1)
    neckline = lambda p: smax(np.hypot(p[:, 0] * 1.02, (p[:, 2] + 0.050) * 0.86) - 0.080 - 0.42 * np.clip(p[:, 1] - 1.425, 0, 1), 1.402 - p[:, 1], 0.02)
    slit = lambda p: np.maximum(np.maximum(np.abs(p[:, 0]) - 0.36 * np.clip(p[:, 1] - 1.270, 0, 1) - 0.002, p[:, 2] + 0.02), 1.270 - p[:, 1])
    shape = cut(clip(trunk, armhole, 0.010), lambda p: np.minimum(neckline(p), slit(p)), 0.008)
    calm = clip(between(offset(torso, 0.018), 0.955, 1.52), armhole, 0.02)
    m.add("cloth_a", shape, (-.36, .90, -.28), (.36, 1.58, .26), CORE_ARMS, voxel=0.0066, keep=0.26, shade=calm, calm=0.034)
    f = front(shape)
    marks = []
    for sx in (-1, 1):
        marks += fold(f, [(sx * 0.222, 1.262), (sx * 0.196, 1.290), (sx * 0.160, 1.330)], 0.022, "cloth_a", sx, 0.0050)
        marks += fold(f, [(sx * 0.218, 1.232), (sx * 0.186, 1.236), (sx * 0.150, 1.256)], 0.020, "cloth_a", sx, 0.0046)
        marks += fold(f, [(sx * 0.052, 1.022), (sx * 0.044, 1.080), (sx * 0.060, 1.150)], 0.022, "cloth_a", sx, 0.0044)
        marks += fold(f, [(sx * 0.176, 1.020), (sx * 0.160, 1.066), (sx * 0.166, 1.120)], 0.022, "cloth_a", -sx, 0.0042)
        # The hem sewn round the slit, and the lacing that crosses it.
        marks.append(ink(f, [(sx * 0.014, 1.276), (sx * 0.040, 1.340), (sx * 0.062, 1.402)], 0.0026, 12, 0.5, 0.4))
        side = flank(shape, sx)
        marks += fold(side, [(0.012, 1.200), (-0.006, 1.130), (0.004, 1.048)], 0.028, "cloth_a", 1, 0.0044)
        marks += fold(side, [(-0.052, 1.045), (-0.044, 1.090), (-0.058, 1.140)], 0.020, "cloth_a", 1, 0.0040)
        marks += fold(side, [(0.056, 1.046), (0.046, 1.096), (0.058, 1.150)], 0.020, "cloth_a", -1, 0.0040)
    m.draw(marks, CORE_ARMS)
    lace = union([shape, offset(torso, 0.010)], 0.004)
    lf = front(lace)
    cord = []
    for y0, y1, w0, w1 in ((1.300, 1.322, 0.020, 0.026), (1.332, 1.354, 0.030, 0.036)):
        for sx in (-1, 1):
            cord.append(ink(lf, [(-sx * w0, y0), (0.0, (y0 + y1) * 0.5), (sx * w1, y1)], 0.0070, 10, 0.5, 0.15, 0.0042, "rope~"))
            cord.append(ink(lf, [(-sx * w0, y0 + 0.001), (0.0, (y0 + y1) * 0.5 + 0.001), (sx * w1, y1 + 0.001)], 0.0046, 10, 0.5, 0.15, 0.0056, "rope^"))
    m.draw(cord, CORE)


def carrying_pad(m, torso):
    """Two straps up the front, thick over the shoulders, and one quilted
    plate down the back, stitched in courses like the wall he feeds."""
    def region(p):
        ax, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
        up = smoothstep(1.285, 1.415, y)
        strap = np.abs(ax - lerp(0.118, 0.143, up)) - lerp(0.026, 0.074, up)
        plate = smax(ax - 0.168 + 0.10 * np.clip(1.30 - y, 0, 1), 1.105 - y, 0.05)
        k = smoothstep(-0.015, 0.045, z)
        neck = 0.082 - np.hypot(ax, (z - 0.004) * 0.92)
        return smax(strap * (1 - k) + plate * k, neck, 0.012)

    def thick(p):
        y, z = p[:, 1], p[:, 2]
        up, k = smoothstep(1.30, 1.42, y), smoothstep(0.0, 0.07, z)
        # Out over the fold the jerkin makes at the belt, and under the rope.
        return 0.0285 + 0.0170 * up + 0.0170 * k * (1 - up) + 0.0200 * np.exp(-((y - 1.028) / 0.040) ** 2)
    solid = smooth_pad = lambda p: smax(smax(torso(p) - thick(p), region(p), 0.014), 0.972 - p[:, 1], 0.006)
    # Seams pressed into the quilting, so the edge of the pad is not one flat curve.
    rows = [1.105, 1.178, 1.252, 1.326, 1.400]
    seams = lambda p: 0.0050 * smoothstep(0.02, 0.07, p[:, 2]) * sum(np.exp(-((p[:, 1] - y) / 0.0085) ** 2) for y in rows[1:])
    quilted = lambda p: solid(p) + seams(p)
    m.add("leather", quilted, (-.32, .94, -.32), (.32, 1.60, .32), CORE_ARMS, voxel=0.0062, keep=0.28, shade=smooth_pad, calm=0.030)
    f, bk = front(quilted), back(quilted)
    marks = []
    for sx in (-1, 1):
        # Stitching along both edges of each strap, and a rope loop's worn place.
        for off, w in ((-0.017, 0.0020), (0.017, 0.0020)):
            for k in range(8):
                y = 1.020 + k * 0.034
                marks.append(ink(f, [(sx * (0.118 + off), y), (sx * (0.118 + off), y + 0.018)], w, 5, 0.5, 0.5, 0.0012))
        marks.append(ink(f, [(sx * 0.092, 1.215), (sx * 0.118, 1.210), (sx * 0.144, 1.216)], 0.0042, 9, 0.5, 0.4))
        marks.append(ink(f, [(sx * 0.092, 1.196), (sx * 0.118, 1.191), (sx * 0.144, 1.197)], 0.0034, 9, 0.5, 0.4))
        # Creases where the pad folds over the shoulder.
        marks += fold(f, [(sx * 0.092, 1.420), (sx * 0.124, 1.396), (sx * 0.160, 1.390)], 0.016, "leather", -sx, 0.0040)
        marks += fold(bk, [(sx * 0.176, 1.440), (sx * 0.130, 1.424), (sx * 0.088, 1.428)], 0.016, "leather", sx, 0.0040)
    # The quilting: blocks laid in bond, each with a soft shadow along its
    # foot, and one patched with a scrap of the trade's green.
    for r in range(4):
        y0, y1 = rows[r], rows[r + 1]
        wide = lambda y: 0.168 - 0.10 * max(1.30 - y, 0.0) - 0.010
        w0, w1 = wide(y0), wide(y1)
        marks.append(ink(bk, [(-w1, y1), (0.0, y1 - 0.002), (w1, y1)], 0.0044, 18, 0.5, 0.35))
        joints = (-0.056, 0.056) if r % 2 else (-0.112, 0.0, 0.112)
        for x in joints:
            if abs(x) < w0 - 0.02:
                marks.append(ink(bk, [(x, y0 + 0.002), (x + 0.002, (y0 + y1) * 0.5), (x, y1 - 0.002)], 0.0040, 9, 0.5, 0.35))
        edges = sorted([-w0] + [x for x in joints if abs(x) < w0 - 0.02] + [w0])
        for a, z in zip(edges, edges[1:]):
            foot = 0.013 if r else 0.020
            marks.append(fill(bk, [(a + 0.004, y0 + 0.004), ((a + z) * 0.5, y0 + 0.003), (z - 0.004, y0 + 0.004)],
                              [(a + 0.004, y0 + 0.006), ((a + z) * 0.5, y0 + foot), (z - 0.004, y0 + 0.006)], "leather~", 12, 3))
            marks.append(ink(bk, [(a + 0.016, y1 - 0.012), ((a + z) * 0.5, y1 - 0.009), (z - 0.020, y1 - 0.013)], 0.0040, 8, 0.4, 1.0, 0.0010, "leather^"))
    scrap = [(0.008, rows[1] + 0.010), (0.048, rows[1] + 0.012), (0.047, rows[2] - 0.011), (0.009, rows[2] - 0.010)]
    mat, v, n, t = patch(bk, scrap, "hem", 6, 5, 0.0010)
    m.raw(mat, v, n, t, CORE_ARMS)
    marks += outline(bk, scrap, 0.0026)
    m.draw(marks, CORE_ARMS)


def jerkin_tails(m):
    """The jerkin below the belt: a skirt of two halves split up the back."""
    b = m.b
    for sx, name in ((-1, "flap_l"), (1, "flap_r")):
        def half(q, sx=sx):
            u, v_ = q[:, 0], q[:, 1]
            x = sx * (lerp(0.004, 0.186, u) * lerp(1.0, 1.12, v_) + 0.010 * v_)
            hem = 0.560 + 0.030 * u + 0.008 * np.sin(u * 11 + sx)
            y = lerp(0.962, hem, v_)
            open_ = np.clip((v_ - 0.03) / 0.75, 0, 1) ** 0.85
            flute = 0.0135 * np.cos(2 * np.pi * (u * 1.5 + 0.20)) + 0.0060 * np.cos(2 * np.pi * (u * 3.1 + 0.6))
            z = 0.156 + 0.100 * (0.962 - y) - 1.45 * x * x + flute * open_
            return np.column_stack([x, y, z])
        sh = Sheet(half, 0.0045, (0, 0, 1))
        v, n, t, s_ = sh.mesh(30, 24)
        bones = ["hips"] + ["%s%d" % (name, i) for i in range(3)]
        m.raw("tail", v, n, t, bones, line=2.8, soft=0.060, s=s_, rim=0.0)
        c = sh.chart()
        marks = []
        for u, du, v1, side in ((0.26, -0.02, 0.86, -1), (0.56, 0.015, 0.74, 1), (0.82, 0.020, 0.90, -1)):
            marks += fold(c, [(u, 0.055), (u + du * 0.4, v1 * 0.45), (u + du, v1)], 0.075, "tail", side, 0.0046)
        marks.append(ink(c, [(0.03, 0.925), (0.50, 0.930), (0.97, 0.925)], 0.0024, 20, 0.5, 0.4))
        m.draw(marks, bones, soft=0.060)


# ---- the head -------------------------------------------------------------
def porter_skull():
    """Broad and heavy in the jaw, with a nose that has been broken once."""
    f = union([
        ellipsoid((0, 0.150, 0.014), (0.091, 0.095, 0.107)),
        ellipsoid((0, 0.080, -0.018), (0.081, 0.080, 0.080)),
        box((0, 0.027, -0.035), (0.071, 0.033, 0.056), 0.028),
        cone((-0.029, 0.009, -0.081), (0.029, 0.009, -0.081), 0.0225, 0.0225),
        ellipsoid((0, 0.158, -0.046), (0.080, 0.048, 0.060)),
    ] + [ellipsoid((sx * 0.054, 0.084, -0.062), (0.031, 0.019, 0.028), euler(0, sx * -20, 0)) for sx in (-1, 1)], 0.026)
    f = union([f] + [cone((sx * 0.012, 0.1200, -0.0990), (sx * 0.062, 0.1270, -0.0790), 0.0130, 0.0105) for sx in (-1, 1)], 0.014)
    f = cut(f, union([ellipsoid((sx * 0.0375, 0.1025, -0.1190), (0.0270, 0.0125, 0.0250)) for sx in (-1, 1)]), 0.016)
    nose = union([cone((0, 0.1200, -0.0990), (0.0045, 0.1030, -0.1150), 0.0088, 0.0112), cone((0.0045, 0.1030, -0.1150), (-0.0010, 0.0830, -0.1235), 0.0108, 0.0128),
                  ellipsoid((-0.0010, 0.0785, -0.1245), (0.0160, 0.0118, 0.0125)),
                  ellipsoid((0.0155, 0.0755, -0.1085), (0.0096, 0.0086, 0.0112)), ellipsoid((-0.0165, 0.0755, -0.1085), (0.0096, 0.0086, 0.0112))], 0.006)
    f = union([f, nose], 0.012)
    ears = []
    for sx in (-1, 1):
        r = euler(-10, sx * 26, 0)
        ear = ellipsoid((sx * 0.094, 0.096, 0.018), (0.0120, 0.0325, 0.0215), r)
        ears.append(cut(ear, ellipsoid((sx * 0.1065, 0.100, 0.013), (0.0070, 0.0205, 0.0115), r), 0.004))
    return union([f] + ears, 0.008)


def porter_head(m):
    hf = porter_skull()
    swing = 7.6
    lo, hi = (-0.13, -0.06, -0.15), (0.13, 0.28, 0.14)
    # Without a beard over it the jaw itself has to open, so the head is
    # there twice: shut, and dropped for a shout.
    cheeks = cut(hf, ellipsoid((0, 0.018, -0.108), (0.044, 0.050, 0.060)), 0.006)
    for group, f in (("jaw_closed", hf), ("jaw_open", union([jaw_open(hf, swing), cheeks], 0.005))):
        v, n, t = mesh(f, lo, hi, 0.0040, 0.40)
        m.raw("skin", v, n, t, node="head", group=group, line=2.6, s=egg_normals(v, drawing_normals(f, v, n, 0.009), 0.46))
    for name, marks in portrait(hf, brow=1.55, lash=1.05, iris=0.0084).items():
        if name == "shout":
            marks = [q for q in marks if q[0] != "mouth"]
        m.draw(marks, node="head", group="face_" + name)
    c = front(hf, -0.22)
    side_marks = []
    for sx in (-1, 1):
        e = flank(hf, sx, 0.2)
        side_marks.append(ink(e, [(0.0210, 0.1220), (0.0340, 0.1120), (0.0340, 0.0930), (0.0230, 0.0770)], 0.0024, 12))
        side_marks.append(ink(e, [(0.0110, 0.1100), (0.0205, 0.1040), (0.0170, 0.0910), (0.0090, 0.0880)], 0.0026, 12))
        # The corner of the jaw.
        side_marks += fold(e, [(0.0140, 0.0560), (0.0060, 0.0360), (-0.0160, 0.0220)], 0.010, "skin", 1, 0.0030)
        side_marks += hatch(e, (-0.0220, 0.0420), (0.5, 1.0), 0.0130, 6, 0.0052, 0.0017, 9 + sx)
    # An old chip out of the brow.
    side_marks += [ink(c, [(0.0530, 0.1450), (0.0560, 0.1320), (0.0560, 0.1190)], 0.0030, 9, 0.5, 0.8, 0.0040, "crease")]
    m.draw(side_marks, node="head")

    # Hair cropped to the skull. The line it grows from, as a height for
    # every heading round the head: down at the peak, back at the temples,
    # over the ears and down to the nape.
    turn = [0, 12, 27, 44, 58, 70, 84, 104, 122, 145, 180]
    line = [0.1985, 0.2050, 0.2130, 0.1960, 0.1500, 0.1030, 0.1340, 0.1300, 0.0960, 0.0700, 0.0640]

    def grows(p):
        way = np.degrees(np.arctan2(np.abs(p[:, 0]), -(p[:, 2] - 0.006)))
        ragged = 0.0020 * np.sin(way * 0.9) + 0.0014 * np.sin(p[:, 0] * 260)
        return (np.interp(way, turn, line) + ragged - p[:, 1]) * 0.75
    holes = union([ellipsoid((sx * 0.097, 0.096, 0.018), (0.030, 0.037, 0.027)) for sx in (-1, 1)])
    deep = lambda p: 0.0046 + 0.0085 * smoothstep(0.165, 0.225, p[:, 1])
    crop = cut(lambda p: smax(hf(p) - deep(p), grows(p), 0.004), holes, 0.004)
    m.add("hair", crop, (-.13, .03, -.15), (.13, .29, .16), node="head", voxel=0.0042, keep=0.36, line=2.2, calm=0.026,
          dark=lambda p: 0.22 * smoothstep(0.15, 0.09, p[:, 1]))
    middle = V(0, 0.150, 0.014)
    seed = np.random.default_rng(11)
    # A short brush at the front, pushed straight up and back by a hot hand.
    for x, w, up in ((-0.056, 0.0135, 0.012), (-0.034, 0.0160, 0.018), (-0.010, 0.0170, 0.022), (0.014, 0.0165, 0.019), (0.037, 0.0155, 0.017), (0.058, 0.0130, 0.010)):
        z0, y0 = -0.083 + 5.0 * x * x, 0.206 - 3.2 * x * x
        v, n, t, s, ridge = blade([V(x, y0, z0), V(x * 1.02, y0 + 0.024, z0 + 0.004), V(x * 1.02 + 0.003, y0 + 0.036 + up * 0.5, z0 + 0.030), V(x * 0.96 + 0.006, y0 + 0.038 + up, z0 + 0.062)], w, 0.0085, middle, soft=0.40)
        m.raw("hair", v, n, t, node="head", line=2.0, s=s)
        m.draw([comb(ridge, seed.uniform(-0.3, 0.3), 0.10, 0.85, 0.0022), comb(ridge, seed.uniform(-0.7, -0.5), 0.15, 0.60, 0.0040, "hair^", 0.0009)], node="head")
    # The rest is stubble-short: ticks that follow the way it lies.
    ticks = []
    rear, top = back(crop, 0.24), above(crop, 0.40)
    rng = np.random.default_rng(3)
    for x in np.linspace(-0.060, 0.060, 7):
        for y in (0.104, 0.134, 0.164, 0.192):
            q = np.array([x + rng.uniform(-0.006, 0.006), y + rng.uniform(-0.008, 0.008)])
            ticks.append(ink(rear, [q, q + [x * 0.05, -0.009], q + [x * 0.12, -0.018]], 0.0019, 6))
    for x in np.linspace(-0.052, 0.052, 6):
        for z in (0.000, 0.030, 0.058):
            q = np.array([x + rng.uniform(-0.006, 0.006), z + rng.uniform(-0.007, 0.007)])
            ticks.append(ink(top, [q, q + [x * 0.06, 0.010], q + [x * 0.12, 0.020]], 0.0019, 6))
    for sx in (-1, 1):
        e = flank(crop, sx, 0.2)
        for z, y in ((-0.030, 0.180), (-0.012, 0.166), (0.006, 0.186), (0.022, 0.166), (0.040, 0.180), (0.054, 0.152), (0.068, 0.132), (0.060, 0.106), (-0.034, 0.150), (-0.040, 0.128)):
            ticks.append(ink(e, [(z, y), (z + 0.005, y - 0.009), (z + 0.011, y - 0.018)], 0.0019, 6))
    m.draw(ticks, node="head")

    # The moustache: two heavy wings from under the nose, out past the
    # corners of the mouth and down to the jaw.
    def wings(drop=0.0):
        parts = []
        for sx in (-1, 1):
            parts.append(lock((sx * 0.0030, 0.0655, -0.1115), (sx * 0.0190, 0.0640, -0.1090), (sx * 0.0350, 0.0530, -0.1000), (sx * 0.0425, 0.0330 - drop * 0.45, -0.0920), (sx * 0.0410, 0.0080 - drop, -0.0880), r=0.0118, tip=0.0030))
            parts.append(lock((sx * 0.0050, 0.0610, -0.1130), (sx * 0.0180, 0.0560, -0.1110), (sx * 0.0300, 0.0440, -0.1040), r=0.0100, tip=0.0060))
        return union(parts, 0.006)
    for group, drop in (("jaw_closed", 0.0), ("jaw_open", jaw_drop(swing) * 0.8)):
        f = wings(drop)
        m.add("hair", f, (-.08, -.06, -.15), (.08, .10, -.05), node="head", group=group, voxel=0.0032, keep=0.40, line=2.2, calm=0.012)
        w = front(f, -0.24)
        strokes = []
        for sx in (-1, 1):
            strokes.append(ink(w, [(sx * 0.0070, 0.0690), (sx * 0.0230, 0.0650), (sx * 0.0350, 0.0540)], 0.0022, 10, 0.35))
            strokes.append(ink(w, [(sx * 0.0100, 0.0600), (sx * 0.0230, 0.0545), (sx * 0.0310, 0.0440)], 0.0024, 10, 0.35))
            strokes.append(ink(w, [(sx * 0.0420, 0.0420 - drop * 0.3), (sx * 0.0435, 0.0280 - drop * 0.6), (sx * 0.0415, 0.0120 - drop)], 0.0022, 9, 0.35))
            strokes.append(ink(w, [(sx * 0.0160, 0.0660), (sx * 0.0280, 0.0600), (sx * 0.0350, 0.0510)], 0.0038, 8, 0.4, 1.0, 0.0008, "hair^"))
        m.draw(strokes, node="head", group=group)
    box_ = (-.045, -.06, -.14), (.045, .07, -.05)
    m.add("mouth", jaw_gap(hf, swing), *box_, node="head", group="face_shout", voxel=0.0025, keep=0.5, line=0.0)
    m.add("tongue", clip(mouth_part(hf, swing, 0.0090, 0.0020, 0.0140), lambda p: (p[:, 0] / 0.0215) ** 2 - 1.0), *box_, node="head", group="face_shout", voxel=0.0022, keep=0.5, line=0.0)
    m.add("teeth", jaw_gap(hf, swing, proud=0.0094, top=0.0004, bottom=0.0085, width=0.031), *box_, node="head", group="face_shout", voxel=0.0020, keep=0.5, line=0.0)
    m.add("teeth", mouth_part(hf, swing, 0.0096, 0.0010, 0.0060, 0.031), *box_, node="head", group="face_shout", voxel=0.0020, keep=0.5, line=0.0)


def porter():
    m = Fighter("earth_porter", mason_body())
    torso = m.b.torso()
    collar(m, torso)
    jerkin(m, torso)
    bare_arms(m)
    trousers(m, torso)
    sandals(m)
    shirt_tails(m)
    carrying_pad(m, torso)
    apron_skirt(m, rows=2, across=3, high=0.105, torn=0.0)
    jerkin_tails(m)
    rope_belt(m, torso)
    porter_head(m)
    m.hands(1.12)
    return m
