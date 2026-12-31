"""The Stonewright: a mason built like a lifter. Canvas shirt with the sleeves
rolled over the biceps, a malachite apron weighted along the hem with moss
green courses of stone, a doubled rope belt, trousers cuffed at the calf,
sandals. The approved line-up is what this is measured against."""
import body
from fighter import *
from portrait import blade, comb, portrait


def mason_arm(b, s, extra=0.0):
    """Shoulder, biceps, triceps, elbow, forearm, wrist, each its own shape."""
    j, l = b.j, b.arm_scale
    a, e, w = j["arm_" + s], j["fore_" + s], j["hand_" + s]
    d = (e - a) / np.linalg.norm(e - a)
    sx = -1.0 if s == "l" else 1.0
    out = V(sx, 0, 0) - d * d[0] * sx
    out /= np.linalg.norm(out)
    fwd = V(0, 0, -1)
    turn = np.column_stack([out, d, fwd])     # ellipsoid axes: across, along, front
    k = l / 1.6
    return union([
        ellipsoid(a + d * 0.052 + out * 0.012, V(0.086, 0.110, 0.090) * k + extra, turn),
        cone(a + d * 0.05, e, 0.066 * k + extra, 0.054 * k + extra),
        ellipsoid(a + d * 0.165 + fwd * 0.026 * k, V(0.056, 0.082, 0.054) * k + extra, turn),
        ellipsoid(a + d * 0.150 - fwd * 0.030 * k + out * 0.010, V(0.058, 0.094, 0.050) * k + extra, turn),
        ball(e - fwd * 0.012, 0.054 * k + extra),
        ellipsoid(e + d * 0.062 + out * 0.012 + fwd * 0.010, V(0.066, 0.086, 0.062) * k + extra, turn),
        cone(e + d * 0.06, w + d * 0.012, 0.058 * k + extra, 0.040 * k + extra),
    ], 0.026)


def mason_foot(b, s):
    """A bare foot with its toes, standing on a sole."""
    f, t = b.j["foot_" + s], b.j["toe_" + s]
    sx = -1 if s == "l" else 1
    up = V(0, 0.020, 0)
    parts = [
        ellipsoid(V(f[0], 0.044, f[2] + 0.034) + up * 0.4, (0.038, 0.040, 0.044)),
        cone(f + V(0, 0.010, 0.004), V(f[0] + 0.004 * sx, 0.050, f[2] - 0.060) + up * 0.5, 0.040, 0.036),
        cone(V(f[0], 0.040, f[2]) + up * 0.5, V(t[0], 0.026, t[2] + 0.006) + up, 0.036, 0.030),
        ellipsoid(V(t[0] + 0.002 * sx, 0.024, t[2] - 0.008) + up, (0.056, 0.024, 0.042)),
    ]
    foot = clip(union(parts, 0.030), plane((0, 0.021, 0), (0, -1, 0)), 0.008)
    toes = []
    # Big toe on the inner side, each next one smaller and further back.
    for i, (x, z, r, long) in enumerate(((-0.036, -0.046, 0.0205, 0.034), (-0.010, -0.050, 0.0150, 0.030), (0.010, -0.046, 0.0140, 0.026),
                                         (0.028, -0.038, 0.0130, 0.022), (0.044, -0.026, 0.0125, 0.018))):
        base = V(t[0] + x * sx, 0.022 + r, t[2] + z + 0.020)
        tip = base + V(0.10 * x * sx, -0.002, -long)
        toes.append(union([cone(base, tip, r * 0.95, r), ellipsoid(tip, (r * 1.04, r * 0.98, r * 1.12))], 0.004))
    return union([foot, union(toes, 0.0012)], 0.007), toes


KNOT = V(-0.150, 0.972, -0.168)
NECK = ["chest", "neck"]


def hang(y):
    """How far in front of him the skirt of the apron falls."""
    return 0.152 + 0.062 * np.clip((0.95 - y) / 0.55, 0, 1) ** 0.8


def mason_body():
    """The build and the joints, with the strands of cloth that swing."""
    b = Body(shoulder=1.40, hip=1.10, limb=1.22, chest=1.32, belly=1.22, arm=1.60, neck=1.42, trap=1.20)
    j = b.j
    # Cloth that swings: three strands across the front of the apron, two
    # down the back of it, and the two loose ends of the belt.
    for name, x in (("l", -0.135), ("c", 0.0), ("r", 0.135)):
        b.add_chain("apron_" + name, "hips", [(x, y, -hang(y) + 0.9 * x * x) for y in (0.945, 0.775, 0.600, 0.415)], 0.016, 0.34)
    for name, x in (("l", -0.115), ("r", 0.115)):
        b.add_chain("flap_" + name, "hips", [(x, y, 0.150 + 0.10 * (0.945 - y) - 1.2 * x * x) for y in (0.945, 0.790, 0.630, 0.470)], 0.016, 0.30)
    b.add_chain("rope_a", "hips", [KNOT + V(0.006, -0.02, -0.012), KNOT + V(0.012, -0.10, -0.022), KNOT + V(0.004, -0.175, -0.022), KNOT + V(-0.006, -0.245, -0.018)], 0.022, 0.16)
    b.add_chain("rope_b", "hips", [KNOT + V(-0.022, -0.012, 0.004), KNOT + V(-0.074, -0.066, 0.016), KNOT + V(-0.098, -0.140, 0.030), KNOT + V(-0.108, -0.210, 0.036)], 0.022, 0.16)
    return b


def collar(m, torso):
    """The neck, the collar bones and the skin the open shirt shows."""
    b, j = m.b, m.b.j
    throat = [b.neck()]
    for sx in (-1, 1):
        throat.append(cone((sx * 0.060, 1.560, 0.012), (sx * 0.016, 1.428, -0.072), 0.022, 0.015))
        throat.append(cone((sx * 0.014, 1.424, -0.072), (sx * 0.150, 1.440, -0.030), 0.014, 0.016))
    chest_skin = clip(clip(offset(torso, 0.006), plane((0, 1.26, 0), (0, -1, 0)), 0.01), lambda p: np.abs(p[:, 0]) - 0.125, 0.01)
    neck = union(throat + [chest_skin], 0.022)
    m.add("skin", neck, (-.18, 1.24, -.20), (.18, 1.58, .14), NECK, voxel=0.006, keep=0.3, line=2.4, calm=0.012,
          dark=lambda p: 1.1 * smoothstep(1.475, 1.525, p[:, 1]) * smoothstep(0.02, -0.02, p[:, 2]))
    c = front(neck)
    marks = []
    for sx in (-1, 1):
        marks += fold(c, [(sx * 0.050, 1.500), (sx * 0.030, 1.460), (sx * 0.012, 1.425)], 0.018, "skin", sx, 0.0038)
        marks.append(ink(c, [(sx * 0.020, 1.420), (sx * 0.055, 1.432), (sx * 0.095, 1.442)], 0.0034, tail=0.9))
    marks.append(ink(c, [(0.0, 1.400), (0.002, 1.370), (0.0, 1.335)], 0.0034))
    marks += hatch(c, (0.0, 1.352), (0.35, 1.0), 0.020, 6, 0.0095, 0.0020, 5)
    m.draw(marks, NECK)


def canvas_shirt(m, torso):
    """A canvas shirt with the sleeves rolled over the biceps."""
    b, j = m.b, m.b.j
    sleeves, plain, rolls = [], [], []
    for s in "lr":
        a, e = j["arm_" + s], j["fore_" + s]
        d = (e - a) / UPPER
        end = a + d * 0.176
        body = clip(chain([a + d * 0.015, a + d * 0.090, end + d * 0.03], [0.099, 0.097, 0.094], 0.02), plane(end, d), 0.008)
        plain.append(body)
        # The bunching above the roll, for the outline's sake only.
        sleeves.append(folds(body, a + d * 0.135, d, 0.0052, 118, 0.045))
        rolls.append(clip(clip(chain([a, e], [0.1065, 0.1050], 0.02), plane(end + d * 0.010, d), 0.007), plane(end - d * 0.050, -d), 0.007))
    full = lambda p: 0.016 + 0.020 * np.exp(-((p[:, 1] - 1.028) / 0.034) ** 2)
    trunk = between(lambda p: torso(p) - full(p), 0.955, 1.52)
    neckline = lambda p: smax(np.hypot(p[:, 0] * 1.02, (p[:, 2] + 0.050) * 0.86) - 0.082 - 0.42 * np.clip(p[:, 1] - 1.425, 0, 1), 1.40 - p[:, 1], 0.02)
    vee = lambda p: np.maximum(np.maximum(np.abs(p[:, 0]) - 0.62 * np.clip(p[:, 1] - 1.318, 0, 1) - 0.002, p[:, 2] + 0.02), 1.318 - p[:, 1])
    opening = lambda p: np.minimum(neckline(p), vee(p))
    shirt = cut(union([trunk] + sleeves, 0.040), opening, 0.008)
    calm_shirt = union([between(offset(torso, 0.018), 0.955, 1.52)] + plain, 0.045)
    m.add("cloth_a", shirt, (-.60, .90, -.28), (.60, 1.58, .26), CORE_ARMS, voxel=0.0066, keep=0.26, shade=calm_shirt, calm=0.034)
    for i, s in enumerate("lr"):
        a, e = j["arm_" + s], j["fore_" + s]
        lo, hi = np.minimum(a, e) - .13, np.maximum(a, e) + .13
        m.add("cloth_a", rolls[i], lo, hi, ["arm_" + s, "fore_" + s, "clav_" + s], voxel=0.006, keep=0.28, line=2.6, calm=0.016)
    marks = []
    f, bk = front(shirt), back(shirt)
    for sx in (-1, 1):
        # Out of the armpit, towards the collar and the breastbone.
        marks += fold(f, [(sx * 0.236, 1.262), (sx * 0.200, 1.296), (sx * 0.150, 1.342)], 0.022, "cloth_a", sx, 0.0052)
        marks += fold(f, [(sx * 0.232, 1.240), (sx * 0.195, 1.246), (sx * 0.150, 1.268)], 0.020, "cloth_a", sx, 0.0046)
        marks.append(ink(f, [(sx * 0.222, 1.222), (sx * 0.200, 1.206), (sx * 0.186, 1.176)], 0.0038))
        # Down the flank, gathered by the belt.
        side = flank(shirt, sx)
        marks += fold(side, [(0.010, 1.215), (-0.006, 1.140), (0.004, 1.050)], 0.028, "cloth_a", 1, 0.0044)
        marks += fold(side, [(0.048, 1.050), (0.040, 1.100), (0.052, 1.160)], 0.020, "cloth_a", -1, 0.0040)
        marks += fold(side, [(-0.050, 1.045), (-0.044, 1.090), (-0.058, 1.135)], 0.018, "cloth_a", 1, 0.0038)
        # The back: from the armpit to the shoulder blade, and at the belt.
        marks += fold(bk, [(sx * 0.226, 1.250), (sx * 0.190, 1.290), (sx * 0.150, 1.352)], 0.024, "cloth_a", sx, 0.0050)
        marks += fold(bk, [(sx * 0.222, 1.225), (sx * 0.180, 1.240), (sx * 0.135, 1.280)], 0.020, "cloth_a", sx, 0.0044)
        marks.append(ink(bk, [(sx * 0.060, 1.400), (sx * 0.085, 1.360), (sx * 0.094, 1.310)], 0.0040))
        # Edge of the slit collar.
        marks.append(ink(f, [(sx * 0.006, 1.312), (sx * 0.010, 1.296), (sx * 0.004, 1.280)], 0.0030))
    m.draw(marks, CORE_ARMS)
    for i, s in enumerate("lr"):
        sx = -1 if s == "l" else 1
        a, e = j["arm_" + s], j["fore_" + s]
        arm_bones = ["arm_" + s, "fore_" + s, "clav_" + s]
        ch = round_limb(shirt, a, e, reach=0.30)
        S = lambda pts, g=sx: [(t, q * g) for t, q in pts]
        marks = []
        # Creases climbing out of the roll, and the pull across the shoulder.
        for g0, g1, t0, w in ((-150, -128, 0.24, 24), (-95, -70, 0.10, 26), (-30, -8, 0.22, 22), (28, 6, 0.30, 20), (86, 70, 0.34, 20), (150, 172, 0.22, 24)):
            marks += fold(ch, S([(0.475, g0), (lerp(0.475, t0, 0.55), lerp(g0, g1, 0.35)), (t0, g1)]), w, "cloth_a", 1 if g1 > g0 else -1, 0.0048)
        marks.append(ink(ch, S([(-0.06, -60), (0.06, -40), (0.16, -36)]), 0.0040))
        marks.append(ink(ch, S([(-0.02, -140), (0.10, -118), (0.20, -112)]), 0.0038))
        m.draw(marks, ["clav_" + s, "arm_" + s, "fore_" + s, "chest"])
        rc = round_limb(rolls[i], a, e, reach=0.30)
        marks = []
        for g, lean in ((-165, 14), (-118, -10), (-62, 12), (-14, -12), (40, 10), (96, -10), (140, 12)):
            marks.append(ink(rc, S([(0.655, g), (0.600, g + lean * 0.4), (0.540, g + lean)]), 0.0036, 8))
        m.draw(marks, arm_bones)


def bare_arms(m):
    """Arms, with rope and rag bound round the forearms."""
    b, j = m.b, m.b.j
    for s, sx in (("l", -1), ("r", 1)):
        a, e, w = j["arm_" + s], j["fore_" + s], j["hand_" + s]
        arm = mason_arm(b, s)
        bones = ["clav_" + s, "arm_" + s, "fore_" + s]
        m.add("skin", arm, np.minimum(a, w) - .13, np.maximum(a, w) + .13, bones, voxel=0.006, keep=0.3, calm=0.014)
        S = lambda pts, g=sx: [(t, q * g) for t, q in pts]
        ch = round_limb(arm, a, e, reach=0.24)
        lo = round_limb(arm, e, w, reach=0.24)
        marks = []
        # Biceps against triceps, inside and outside, and the elbow's crease.
        marks += fold(ch, S([(0.72, 78), (0.86, 70), (0.99, 48)]), 20, "skin", -1, 0.0046)
        marks += fold(ch, S([(0.70, -84), (0.84, -80), (0.98, -96)]), 18, "skin", 1, 0.0044)
        marks.append(ink(lo, S([(0.02, 26), (0.03, 0), (0.05, -28)]), 0.0038))
        marks.append(ink(lo, S([(0.06, 40), (0.12, 26), (0.22, 20)]), 0.0036))
        marks.append(ink(ch, S([(0.93, 150), (1.00, 178), (0.94, 206)]), 0.0036))
        marks += fold(lo, S([(0.04, -70), (0.16, -58), (0.34, -52)]), 18, "skin", 1, 0.0042)
        marks += fold(lo, S([(0.06, 116), (0.20, 104), (0.36, 100)]), 18, "skin", -1, 0.0040)
        marks += hatch(lo, S([(0.17, -118)])[0], (0.10, 9 * sx), 7.0, 6, 0.018, 0.0021, 3)
        marks += hatch(lo, S([(0.20, 150)])[0], (0.10, -9 * sx), 6.0, 5, 0.018, 0.0020, 8)
        m.draw(marks, bones)
        # Rope and rag bound round the forearm, elbow end first.
        d = (w - e) / FORE
        k = b.arm_scale / 1.6
        wrap = clip(clip(chain([e + d * 0.080, e + d * 0.135, w + d * 0.004], [0.066 * k, 0.0665 * k, 0.050 * k], 0.02), plane(e + d * 0.092, -d), 0.006), plane(w - d * 0.002, d), 0.006)
        m.add("wrap", wrap, np.minimum(e, w) - .10, np.maximum(e, w) + .10, ["arm_" + s, "fore_" + s], voxel=0.0052, keep=0.3, line=2.4, calm=0.016)
        for at_, r in ((0.095, 0.0655), (0.112, 0.0675)):
            g = np.linspace(0, 2 * np.pi, 26, endpoint=False)
            x1 = V(0, 0, -1)
            y1 = np.cross(d, x1)
            ring = [e + d * (at_ + 0.004 * np.sin(q + at_ * 60)) + (x1 * np.cos(q) + y1 * np.sin(q)) * r * k for q in g]
            (v, n, t), frame = tube(ring, 0.0085, 8, True)
            m.raw("rope", v, n, t, ["arm_" + s, "fore_" + s], line=1.8)
            m.draw(rope_lay(frame, 0.020, 150, 2, 0.0024, 40), ["arm_" + s, "fore_" + s])
        wc = round_limb(wrap, e, w, reach=0.2)
        marks = []
        for i, (t0, t1) in enumerate(((0.50, 0.62), (0.66, 0.55), (0.64, 0.76), (0.82, 0.70), (0.80, 0.92), (0.97, 0.87))):
            for half in (0, 1):
                g = np.linspace(-180 + half * 180, half * 180, 5)
                tt = lerp(t0, t1, 0.5 - 0.5 * np.cos(np.radians(g)))
                marks.append(ink(wc, np.column_stack([tt, g]), 0.0036, 18, 0.5, 0.5))
        m.draw(marks, ["arm_" + s, "fore_" + s])


def trousers(m, torso):
    """Work trousers, bloused over a cuff at the calf."""
    b, j = m.b, m.b.j
    legs, calm_legs = [], []
    for s in "lr":
        h, k, f_ = j["thigh_" + s], j["shin_" + s], j["foot_" + s]
        low = lerp(k, f_, 0.40)
        g = clip(chain([h, lerp(h, k, .45), k + V(0, .01, 0), lerp(k, f_, .22), low], [0.122, 0.122, 0.100, 0.107, 0.088], 0.04), plane(low, (0, -1, 0)), 0.012)
        calm_legs.append(g)
        legs.append(folds(g, lerp(k, f_, .20), (0, 1, 0), 0.0055, 84, 0.08))
        cuff = clip(clip(chain([k, f_], [0.090, 0.0835], 0.02), plane(lerp(k, f_, 0.36), (0, 1, 0)), 0.008), plane(lerp(k, f_, 0.52), (0, -1, 0)), 0.008)
        m.add("cloth_b", cuff, f_ + V(-.14, .08, -.14), f_ + V(.14, .36, .14), ["shin_" + s], voxel=0.006, keep=0.3, line=2.6, calm=0.018)
        cc = round_limb(cuff, k, f_, reach=0.24)
        m.draw([ink(cc, [(0.42, q), (0.45, q + 6), (0.49, q + 10)], 0.0034, 7) for q in (-150, -84, -28, 40, 104, 160)], ["shin_" + s])
    seat = between(offset(torso, 0.022), 0.80, 0.985)
    rise = ellipsoid((0, 0.845, 0.002), (0.108, 0.130, 0.126))
    # Each leg is its own half, met in a seam up the middle, so that a wide
    # stance parts them instead of stretching a web of cloth between.
    for i, sx in enumerate((-1, 1)):
        s = "lr"[i]
        half = lambda p, sx=sx: -sx * p[:, 0] - 0.003
        m.add("cloth_b", clip(union([seat, rise, legs[i]], 0.03), half, 0.006), (-.02 if sx > 0 else -.30, .28, -.24), (.30 if sx > 0 else .02, 1.0, .24), ["hips", "thigh_" + s, "shin_" + s],
              voxel=0.0068, keep=0.24, shade=union([seat, rise, calm_legs[i]], 0.05), calm=0.036)
    for s, sx in (("l", -1), ("r", 1)):
        h, k, f_ = j["thigh_" + s], j["shin_" + s], j["foot_" + s]
        S = lambda pts, g=sx: [(t, q * g) for t, q in pts]
        # Drawn on the one leg alone: seen from inside the thigh, the other leg
        # would be in the way.
        leg = legs["lr".index(s)]
        up, dn = round_limb(leg, h, k, reach=0.24), round_limb(leg, k, f_, reach=0.24)
        marks = []
        # From the crotch out along the thigh, and round the knee.
        marks += fold(up, S([(0.10, 58), (0.24, 34), (0.44, 22)]), 26, "cloth_b", 1, 0.0050)
        marks += fold(up, S([(0.20, 84), (0.36, 62), (0.56, 52)]), 24, "cloth_b", 1, 0.0046)
        marks += fold(up, S([(0.12, -96), (0.30, -84), (0.52, -86)]), 22, "cloth_b", -1, 0.0044)
        marks += fold(up, S([(0.98, 74), (0.84, 48), (0.72, 34)]), 26, "cloth_b", -1, 0.0050)
        marks += fold(up, S([(1.00, -80), (0.86, -56), (0.74, -44)]), 26, "cloth_b", 1, 0.0050)
        marks += fold(up, S([(0.98, 160), (0.86, 176), (0.76, 200)]), 24, "cloth_b", 1, 0.0046)
        marks += fold(dn, S([(0.34, 30), (0.20, 44), (0.04, 74)]), 26, "cloth_b", 1, 0.0050)
        marks += fold(dn, S([(0.34, -34), (0.20, -48), (0.05, -82)]), 26, "cloth_b", -1, 0.0050)
        marks += fold(dn, S([(0.35, -4), (0.24, -8), (0.12, -2)]), 18, "cloth_b", 1, 0.0042)
        marks += fold(dn, S([(0.35, 120), (0.22, 132), (0.08, 150)]), 24, "cloth_b", 1, 0.0044)
        marks += fold(dn, S([(0.35, -126), (0.22, -140), (0.08, -152)]), 24, "cloth_b", -1, 0.0044)
        m.draw(marks, ["hips", "thigh_" + s, "shin_" + s])


def sandals(m):
    """Shins, feet and a pair of sandals."""
    b, j = m.b, m.b.j
    for s, sx in (("l", -1), ("r", 1)):
        k, f_, t_ = j["shin_" + s], j["foot_" + s], j["toe_" + s]
        foot, toes = mason_foot(b, s)
        shin = clip(b.leg(s), plane((0, .33, 0), (0, 1, 0)))
        ankle = union([ball(f_ + V(sx * 0.036, 0.020, 0.006), 0.014), ball(f_ + V(-sx * 0.034, 0.026, 0.002), 0.014)])
        skin = union([shin, foot, ankle], 0.022)
        lo, hi = V(f_[0] - .10, .0, t_[2] - .13), V(f_[0] + .10, .36, .13)
        m.add("skin", skin, lo, hi, ["shin_" + s, "foot_" + s, "toe_" + s], voxel=0.0048, keep=0.34, calm=0.010, line=2.4)
        ab = above(skin, 0.30)
        marks = []
        gaps = [(-0.0230, -0.030), (0.0005, -0.032), (0.0190, -0.026), (0.0360, -0.014)]
        for x, z in gaps:
            marks.append(ink(ab, [(t_[0] + x * sx, t_[2] + z - 0.018), (t_[0] + x * sx * 0.96, t_[2] + z), (t_[0] + x * sx * 0.90, t_[2] + z + 0.020)], 0.0030, 8, 0.2))
        m.draw(marks, ["foot_" + s, "toe_" + s])
        sc = round_limb(skin, k, f_, reach=0.2)
        S = lambda pts, g=sx: [(t, q * g) for t, q in pts]
        marks = fold(sc, S([(0.56, 60), (0.72, 48), (0.90, 40)]), 22, "skin", 1, 0.0036)
        marks.append(ink(sc, S([(0.60, -52), (0.76, -44), (0.90, -40)]), 0.0034))
        marks += hatch(sc, S([(0.70, -14)])[0], (0.09, 8 * sx), 7.0, 5, 0.016, 0.0019, 11)
        m.draw(marks, ["shin_" + s, "foot_" + s])
        # A thick slab of a sole, a strap over the toes, one over the instep
        # and one round the heel.
        flat = lambda p, ff=foot: ff(np.column_stack([p[:, 0], np.full(len(p), 0.040), p[:, 2]]))
        sole = lambda p, q=flat: smax(q(p) - 0.0105, np.abs(p[:, 1] - 0.0095) - 0.0140, 0.006)
        m.add("leather", sole, lo + V(-.03, -.03, -.03), hi + V(.03, -.25, .03), ["foot_" + s, "toe_" + s], voxel=0.0055, keep=0.28, calm=0.012, line=2.6)
        wear = union([foot, shin, ankle], 0.03)
        bands = [
            clip(offset(wear, 0.0085), lambda p, z=t_[2]: np.abs(p[:, 2] - z - 0.012 + (p[:, 1] - .05) * .30) - 0.0190, 0.004),
            clip(offset(wear, 0.0085), lambda p, z=f_[2]: np.abs((p[:, 2] - z + 0.052) + (p[:, 1] - .08) * .85) - 0.0185, 0.004),
            clip(clip(offset(wear, 0.0085), lambda p, y=f_[1]: np.abs(p[:, 1] - y + 0.004 + p[:, 2] * .10) - 0.0130, 0.004), lambda p, z=f_[2]: z - 0.030 - p[:, 2], 0.004),
        ]
        m.add("strap", clip(union(bands, 0.003), plane((0, .012, 0), (0, -1, 0)), 0.003), lo + V(-.02, 0, 0), hi + V(.02, -.16, .02), ["shin_" + s, "foot_" + s, "toe_" + s], voxel=0.0046, keep=0.3, line=2.2, calm=0.012)


def shirt_tails(m):
    """Shirt tails, showing on the hips between the apron's two halves."""
    b, j = m.b, m.b.j
    for sx in (-1, 1):
        def tail(q, sx=sx):
            g = np.radians(lerp(28.0, 152.0, q[:, 0]))
            y = lerp(0.965, 0.792 - 0.022 * np.sin(np.pi * q[:, 0]), q[:, 1])
            r = 0.026 + 0.034 * q[:, 1] + 0.007 * np.sin(q[:, 0] * 17) * q[:, 1]
            x = sx * (0.158 * b.hip + r + 0.020 * q[:, 1]) * np.sin(g)
            return np.column_stack([x, y, -(0.128 + r) * np.cos(g) + 0.004])
        sh = Sheet(tail, 0.005, (sx, 0, 0))
        v, n, t, s_ = sh.mesh(26, 12)
        bones = ["hips", "thigh_l" if sx < 0 else "thigh_r"]
        m.raw("tail", v, n, t, bones, line=2.4, soft=0.07, s=s_, rim=0.0)
        c = sh.chart()
        marks = []
        for u, du in ((0.16, 0.03), (0.38, -0.04), (0.60, 0.03), (0.82, -0.03)):
            marks += fold(c, [(u, 0.10), (u + du * 0.5, 0.45), (u + du, 0.92)], 0.05, "tail", 1 if du > 0 else -1, 0.0040)
        m.draw(marks, bones, soft=0.07)


def bib(m, torso):
    """The top of the apron: a bib that wraps right round at the waist."""
    b, j = m.b, m.b.j
    def width(p):
        y = p[:, 1]
        front_w = 0.128 + 0.135 * smoothstep(1.245, 1.045, y)
        back_w = 0.112 + 0.150 * smoothstep(1.215, 1.045, y)
        return np.where(p[:, 2] < 0.0, front_w, back_w)
    top = lambda p: np.where(p[:, 2] < 0.0, 1.302 - 0.30 * p[:, 0] ** 2, 1.262)
    shell = lambda p: torso(p) - 0.030 - 0.016 * np.exp(-((p[:, 1] - 1.030) / 0.036) ** 2)
    bib = lambda p: smax(smax(shell(p), p[:, 1] - top(p), 0.008), smax(np.abs(p[:, 0]) - width(p), 0.935 - p[:, 1], 0.008), 0.008)
    across = lambda p: 0.106 + 0.05 * np.clip(p[:, 1] - 1.30, 0, 1)
    straps = [clip(clip(offset(torso, 0.026), lambda p, sx=sx: np.abs(p[:, 0] - sx * across(p)) - 0.0225, 0.005), lambda p: 1.235 - p[:, 1]) for sx in (-1, 1)]
    apron = union([bib] + straps, 0.004)
    m.add("apron", apron, (-.32, .91, -.30), (.32, 1.56, .28), CORE, voxel=0.0062, keep=0.26, shade=union([offset(torso, 0.030)] + straps, 0.02), calm=0.030)
    f, bk = front(apron), back(apron)
    marks = []
    for sx in (-1, 1):
        # Where each strap is stitched down.
        q = [(sx * 0.124, 1.290), (sx * 0.090, 1.292), (sx * 0.090, 1.256), (sx * 0.122, 1.254)]
        marks += outline(f, q, 0.0030)
        marks.append(ink(bk, [(sx * 0.088, 1.246), (sx * 0.128, 1.242)], 0.0030, 6, 0.5, 0.3))
    marks += outline(f, [(-0.080, 1.196), (0.082, 1.202), (0.074, 1.096), (-0.070, 1.092)], 0.0038)
    marks.append(ink(f, [(-0.078, 1.186), (0.0, 1.189), (0.080, 1.192)], 0.0022, 14, 0.5, 0.5))
    marks += fold(f, [(-0.074, 1.190), (0.000, 1.184), (0.076, 1.196)], 0.016, "apron", -1, 0.0, line=0)
    for pts, wide, side in (([(-0.128, 1.012), (-0.098, 1.046), (-0.052, 1.062)], 0.018, 1), ([(0.150, 1.010), (0.112, 1.052), (0.060, 1.070)], 0.020, -1),
                            ([(0.020, 1.004), (0.012, 1.036), (-0.010, 1.060)], 0.015, 1), ([(-0.170, 1.090), (-0.130, 1.082), (-0.092, 1.092)], 0.016, -1),
                            ([(0.176, 1.110), (0.140, 1.096), (0.098, 1.104)], 0.018, 1), ([(0.098, 1.250), (0.070, 1.226), (0.026, 1.214)], 0.014, -1)):
        marks += fold(f, pts, wide, "apron", side, 0.0046)
    for pts, wide, side in (([(-0.140, 1.012), (-0.100, 1.060), (-0.080, 1.130)], 0.024, 1), ([(0.150, 1.010), (0.104, 1.070), (0.090, 1.150)], 0.024, -1),
                            ([(0.010, 1.006), (0.004, 1.060), (0.016, 1.120)], 0.020, 1), ([(-0.096, 1.236), (-0.070, 1.190), (-0.060, 1.130)], 0.018, -1)):
        marks += fold(bk, pts, wide, "apron", side, 0.0046)
    m.draw(marks, CORE)


def apron_skirt(m, rows=3, across=4, high=0.074, torn=0.040):
    """The front of the apron, with `rows` courses of stone along its hem,
    `across` stones to a course, and a tear `torn` metres deep."""
    b, j = m.b, m.b.j
    # The skirt: one cloth, gathered at the belt, falling in flutes that open
    # towards the hem, with a tear in one corner that nobody has mended.
    def skirt(q, cut_=True):
        u, v_ = q[:, 0], q[:, 1]
        x = (u - 0.5) * lerp(0.335, 0.405, v_) - 0.004 * np.sin(v_ * 3)
        hem = 0.412 + 0.012 * np.sin(u * 9.0 + 0.8) - 0.010 * np.cos(u * 21)
        hem = hem + torn * np.clip(1 - np.abs(u - 0.135) / 0.045, 0, 1)
        y = lerp(0.958, hem, v_)
        open_ = np.clip((v_ - 0.03) / 0.75, 0, 1) ** 0.85
        flute = 0.0155 * np.cos(2 * np.pi * (u * 2.9 + 0.10)) + 0.0085 * np.cos(2 * np.pi * (u * 4.7 + 0.55))
        z = -(hang(y) + 0.010) + 0.95 * x * x - flute * open_
        return np.column_stack([x, y, z])
    sk = Sheet(skirt, 0.0045)
    v, n, t, s_ = sk.mesh(66, 34)
    front_bones = ["hips"] + ["apron_%s%d" % (c_, i) for c_ in "lcr" for i in range(3)]
    m.raw("apron", v, n, t, front_bones, line=3.0, soft=0.060, s=s_, rim=0.0)
    c = sk.chart()
    marks = []
    for u, du, v1, w, side in ((0.165, -0.020, 0.80, 0.050, -1), (0.330, 0.010, 0.92, 0.055, 1), (0.500, -0.012, 0.70, 0.050, -1), (0.660, 0.014, 0.90, 0.055, 1), (0.840, 0.020, 0.74, 0.050, 1)):
        marks += fold(c, [(u, 0.055), (u + du * 0.4, v1 * 0.45), (u + du, v1)], w, "apron", side, 0.0050)
    for u, du in ((0.245, 0.012), (0.420, -0.008), (0.585, 0.010), (0.755, -0.012)):
        marks.append(ink(c, [(u, 0.050), (u + du * 0.5, 0.14), (u + du, 0.26)], 0.0036))
    # Courses of stone along the hem, laid like a wall.
    top_v, long = 0.957 - rows * high, 0.85 / across
    for r in range(rows):
        shift = 0.0 if r % 2 == 0 else -0.5
        for i in range(across + 1):
            u0, u1 = 0.075 + (i + shift) * long, 0.075 + (i + 1 + shift) * long
            u0, u1 = max(u0, 0.075) + 0.012, min(u1, 0.925) - 0.012
            v0 = top_v + r * high + 0.009
            v1 = v0 + high - 0.018
            if u1 - u0 < 0.03 or (torn and r == rows - 1 and u0 < 0.17):
                continue
            q = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
            mark = patch(c, q, "hem", 8, 4)
            m.raw("hem", mark[1], mark[2], mark[3], front_bones, soft=0.060)
            marks += outline(c, q, 0.0030)
    m.draw(marks, front_bones, soft=0.060)


def apron_flap(m):
    """The back of the apron."""
    b, j = m.b, m.b.j
    # The back half, shorter, open on the right where he reaches his tools.
    def flap(q):
        u, v_ = q[:, 0], q[:, 1]
        x = lerp(-0.205, 0.150, u) * lerp(1.0, 1.14, v_)
        hem = 0.470 + 0.012 * np.sin(u * 8.0) + 0.030 * u
        y = lerp(0.958, hem, v_)
        open_ = np.clip((v_ - 0.03) / 0.75, 0, 1) ** 0.85
        flute = 0.0165 * np.cos(2 * np.pi * (u * 2.4 + 0.30)) + 0.0080 * np.cos(2 * np.pi * (u * 4.1 + 0.1))
        z = 0.158 + 0.105 * (0.958 - y) - 1.15 * x * x + flute * open_
        return np.column_stack([x, y, z])
    fl = Sheet(flap, 0.0045, (0, 0, 1))
    v, n, t, s_ = fl.mesh(56, 28)
    back_bones = ["hips"] + ["flap_%s%d" % (c_, i) for c_ in "lr" for i in range(3)]
    m.raw("apron", v, n, t, back_bones, line=3.0, soft=0.060, s=s_, rim=0.0)
    c = fl.chart()
    marks = []
    for u, du, v1, side in ((0.18, -0.02, 0.86, -1), (0.40, 0.012, 0.74, 1), (0.60, -0.010, 0.90, -1), (0.82, 0.018, 0.78, 1)):
        marks += fold(c, [(u, 0.055), (u + du * 0.4, v1 * 0.45), (u + du, v1)], 0.055, "apron", side, 0.0048)
    m.draw(marks, back_bones, soft=0.060)


def rope_belt(m, torso):
    """Two turns of rope, a knot at the left hip, two loose ends."""
    b, j = m.b, m.b.j
    belt_bones = ["hips", "spine"]
    lean = euler(0, 0, 3)
    for y0, r0 in ((0.952, 0.046), (0.983, 0.046)):
        g = np.linspace(0, 2 * np.pi, 56, endpoint=False)
        way = np.column_stack([np.sin(g), np.zeros(len(g)), -np.cos(g)])
        start = np.column_stack([way[:, 0] * 0.4, y0 + 0.018 * way[:, 0] + 0.006 * way[:, 2], way[:, 2] * 0.4])
        path, _ = land(offset(torso, r0), start, -way)
        (v, n, t), frame = tube(path, 0.0172, 10, True)
        m.raw("rope", v, n, t, belt_bones, line=2.4)
        m.draw(rope_lay(frame, 0.034, 165, 2, 0.0032, 14), belt_bones)
    knots = [
        [KNOT + V(-0.030, 0.030, 0.006), KNOT + V(-0.012, 0.040, -0.022), KNOT + V(0.016, 0.020, -0.034), KNOT + V(0.022, -0.014, -0.032), KNOT + V(0.004, -0.036, -0.018), KNOT + V(-0.026, -0.030, 0.000)],
        [KNOT + V(0.034, 0.024, -0.004), KNOT + V(0.012, 0.012, -0.040), KNOT + V(-0.016, -0.006, -0.034), KNOT + V(-0.036, -0.018, -0.004)],
    ]
    for path in knots:
        fine = curve(path, 18)
        (v, n, t), frame = tube(fine, 0.0168, 9)
        m.raw("rope", v, n, t, belt_bones, line=2.4)
        m.draw(rope_lay(frame, 0.032, 165, 2, 0.0030, 20), belt_bones)
    for name in ("rope_a", "rope_b"):
        ch = [q for q in b.chains if q["name"] == name][0]
        pts = [j["%s%d" % (name, i)] for i in range(3)] + [np.array(ch["tip"])]
        fine = curve(pts, 22)
        cutoff = 17
        bones = ["%s%d" % (name, i) for i in range(3)]
        (v, n, t), frame = tube(fine[:cutoff], 0.0142, 9)
        m.raw("rope", v, n, t, bones, line=2.2, soft=0.02)
        m.draw(rope_lay(frame, 0.030, 165, 2, 0.0028, 24), bones, soft=0.02)
        # The whipping, and the frayed end below it.
        (v, n, t), _ = tube(fine[cutoff - 2:cutoff], 0.0185, 9)
        m.raw("wrap", v, n, t, bones, line=1.8, soft=0.02)
        fray = curve([fine[cutoff - 1], fine[-3], fine[-1]], 6)
        (v, n, t), frame = tube(fray, [0.013, 0.018, 0.0215, 0.0235, 0.0225, 0.0190], 9)
        m.raw("rope", v, n, t, bones, line=2.0, soft=0.02)
        p, x, y_, r = frame
        marks = []
        for q in np.linspace(0, 2 * np.pi, 9, endpoint=False):
            nn = x * np.cos(q) + y_ * np.sin(q)
            marks.append(("ink",) + strip(p + nn * r[:, None], nn, 0.0026 * swell(np.linspace(0, 1, len(p)), 0.9, 0.2), 0.0008))
        m.draw(marks, bones, soft=0.02)


def stonewright():
    """The mason: pale shirt, malachite apron, a full beard."""
    m = Fighter("earth", mason_body())
    torso = m.b.torso()
    collar(m, torso)
    canvas_shirt(m, torso)
    bare_arms(m)
    trousers(m, torso)
    sandals(m)
    shirt_tails(m)
    bib(m, torso)
    apron_skirt(m)
    apron_flap(m)
    rope_belt(m, torso)
    mason_head(m)
    m.hands(1.40)
    return m


def mason_skull():
    """Square and weathered: a shelf of a brow, deep sockets, a broad nose."""
    f = union([
        ellipsoid((0, 0.152, 0.012), (0.092, 0.098, 0.106)),
        ellipsoid((0, 0.082, -0.020), (0.078, 0.080, 0.080)),
        box((0, 0.030, -0.034), (0.066, 0.034, 0.054), 0.030),
        cone((-0.024, 0.012, -0.080), (0.024, 0.012, -0.080), 0.022, 0.022),
        ellipsoid((0, 0.160, -0.044), (0.078, 0.050, 0.060)),
    ] + [ellipsoid((sx * 0.050, 0.087, -0.064), (0.030, 0.018, 0.028), euler(0, sx * -20, 0)) for sx in (-1, 1)], 0.028)
    f = union([f] + [cone((sx * 0.012, 0.1210, -0.0990), (sx * 0.060, 0.1290, -0.0790), 0.0125, 0.0095) for sx in (-1, 1)], 0.014)
    f = cut(f, union([ellipsoid((sx * 0.0375, 0.1030, -0.1190), (0.0270, 0.0130, 0.0250)) for sx in (-1, 1)]), 0.016)
    nose = union([cone((0, 0.1200, -0.0990), (0, 0.0850, -0.1220), 0.0082, 0.0118), ellipsoid((0, 0.0800, -0.1235), (0.0140, 0.0112, 0.0122)),
                  ellipsoid((0.0140, 0.0765, -0.1085), (0.0088, 0.0082, 0.0112)), ellipsoid((-0.0140, 0.0765, -0.1085), (0.0088, 0.0082, 0.0112))], 0.006)
    f = union([f, nose], 0.012)
    ears = []
    for sx in (-1, 1):
        r = euler(-12, sx * 20, 0)
        ear = ellipsoid((sx * 0.092, 0.098, 0.018), (0.0115, 0.0315, 0.0205), r)
        ears.append(cut(ear, ellipsoid((sx * 0.1040, 0.102, 0.014), (0.0070, 0.0200, 0.0110), r), 0.004))
    return union([f] + ears, 0.008)


def mouth_part(skin, degrees, proud, lo, hi, width=0.036):
    """A slice of an open mouth measured up from the lower lip."""
    a, drop = np.radians(degrees), jaw_drop(degrees)

    def g(p):
        below = body._below_lips(p[:, 1:3] - JAW_HINGE)
        up = -(body._below_lips(body._jaw_back(p, a)) + body._lip_arc(p[:, 0], width, drop))
        s = skin(p)
        return np.maximum(np.maximum(np.maximum(lo - up, up - hi), np.maximum(0.0006 - below, np.abs(p[:, 0]) - width * 0.80)), np.maximum(s - proud, -(s + 0.004)))
    return g


def mason_head(m):
    hf = mason_skull()
    v, n, t = mesh(hf, (-0.13, -0.04, -0.15), (0.13, 0.28, 0.14), 0.0040, 0.40)
    # The face is lit as one broad egg with just enough of its own planes to
    # put the far cheek and the side of the nose in shadow.
    m.raw("skin", v, n, t, node="head", line=2.6, s=egg_normals(v, drawing_normals(hf, v, n, 0.009), 0.46))
    # The jaw opens for a shout, and brings its own mouth.
    swing = 8.6
    for name, marks in portrait(hf, brow=1.35, lash=1.05).items():
        if name == "shout":
            marks = [q for q in marks if q[0] != "mouth"]
        m.draw(marks, node="head", group="face_" + name)
    side_marks = []
    for sx in (-1, 1):
        e = flank(hf, sx, 0.2)
        side_marks.append(ink(e, [(0.0210, 0.1235), (0.0330, 0.1140), (0.0330, 0.0960), (0.0230, 0.0800)], 0.0024, 12))
        side_marks.append(ink(e, [(0.0110, 0.1120), (0.0200, 0.1060), (0.0170, 0.0930), (0.0090, 0.0900)], 0.0026, 12))
    m.draw(side_marks, node="head")

    # Hair: short at the sides, longer on top, pushed forward and to his left
    # by a dusty hand and left there. A smooth mass on the skull, then locks
    # laid over it that end in points.
    ear_holes = union([ellipsoid((sx * 0.094, 0.098, 0.018), (0.030, 0.037, 0.027)) for sx in (-1, 1)])
    sides = clip(offset(hf, 0.0080), lambda p: smax(0.082 - p[:, 1] - 0.62 * np.clip(p[:, 2] - 0.03, 0, 1), -(p[:, 2] + 0.048 - 0.35 * np.clip(p[:, 1] - .13, 0, 1)), 0.01), 0.004)
    sides = cut(sides, ear_holes, 0.004)
    m.add("hair", sides, (-.13, .02, -.12), (.13, .28, .15), node="head", voxel=0.0045, line=2.0, calm=0.02, dark=lambda p: 0.30 * smoothstep(0.17, 0.10, p[:, 1]))

    def above_line(p):
        x, y, z = p.T
        return y - (0.200 - 0.30 * np.clip(z + 0.06, 0, 0.06) - 0.42 * np.clip(z, 0, 1))
    # Thin at its lower edge, so it grows out of the cropped sides.
    mass = clip(lambda p: hf(p) - (0.0082 + (0.014 + 0.012 * smoothstep(0.05, -0.05, p[:, 2])) * smoothstep(0.0, 0.055, above_line(p))), lambda p: -above_line(p), 0.012)
    m.add("hair", mass, (-.14, .10, -.15), (.14, .32, .16), node="head", voxel=0.0045, keep=0.34, line=2.2, calm=0.03)
    middle = V(0, 0.150, 0.012)
    seed = np.random.default_rng(5)

    def lay(path, width, thick=0.0085, lines=2, **k):
        v, n, t, s, ridge = blade([V(*q) for q in path], width, thick, middle, **k)
        m.raw("hair", v, n, t, node="head", line=2.0, s=s)
        marks = [comb(ridge, seed.uniform(-0.35, 0.05), 0.12, 0.92, 0.0024)]
        if lines > 1:
            marks.append(comb(ridge, seed.uniform(0.35, 0.60), 0.25, 0.80, 0.0018))
        if lines > 2:
            marks.append(comb(ridge, seed.uniform(-0.72, -0.55), 0.20, 0.66, 0.0050, "hair^", 0.0009))
        m.draw(marks, node="head")

    # The crown: short locks lifting off the back of the head.
    for x, y, z, dx, dy, dz, w in ((-0.050, 0.232, 0.062, -0.014, 0.020, 0.044, 0.020), (-0.012, 0.248, 0.066, -0.010, 0.022, 0.050, 0.022), (0.030, 0.244, 0.062, 0.002, 0.018, 0.046, 0.021), (0.062, 0.218, 0.050, 0.012, 0.012, 0.042, 0.018),
                                   (-0.034, 0.262, 0.020, -0.018, 0.040, 0.030, 0.019), (0.004, 0.268, 0.014, -0.010, 0.046, 0.026, 0.021), (0.040, 0.260, 0.018, 0.000, 0.034, 0.030, 0.019)):
        lay([(x, y - 0.012, z - 0.030), (x + dx * 0.35, y + dy * 0.55 + 0.004, z + dz * 0.25), (x + dx, y + dy, z + dz)], w, lines=3)
    def seat(q, high):
        """The point as far above the scalp as asked."""
        q = V(*q)[None]
        for _ in range(8):
            g = gradient(hf, q)
            q = q - (hf(q) - high)[:, None] * g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-6)
        return q[0]
    # Down the back to the neck.
    for x, w, d in ((-0.056, 0.019, 0.066), (-0.028, 0.021, 0.082), (0.002, 0.022, 0.074), (0.032, 0.021, 0.084), (0.058, 0.019, 0.064)):
        zz = 0.122 - 7.0 * x * x
        lay([seat((x * 0.9, 0.206, zz), 0.015), seat((x, 0.172, zz), 0.019), seat((x * 1.02 - 0.004, 0.196 - d, zz), 0.013)], w, 0.0075, soft=0.35)
    # The top, combed forward over the brow.
    for x, y, reach, drop, w in ((-0.058, 0.234, 0.066, 0.034, 0.021), (-0.024, 0.258, 0.074, 0.030, 0.023), (0.014, 0.262, 0.070, 0.026, 0.023), (0.050, 0.244, 0.068, 0.036, 0.021)):
        lay([(x + 0.008, y - 0.004, 0.014), (x, y + 0.016, -0.030), (x - 0.010, y - drop * 0.4 + 0.012, -0.030 - reach * 0.72), (x - 0.022, y - drop, -0.030 - reach)], w, 0.0100, lines=3)
    # The fringe, in points of uneven length, all blown one way.
    for x, drop, w, out in ((-0.070, 0.058, 0.0165, 0.000), (-0.046, 0.046, 0.0180, 0.006), (-0.022, 0.060, 0.0190, 0.008), (0.004, 0.044, 0.0185, 0.012), (0.028, 0.062, 0.0190, 0.006), (0.052, 0.046, 0.0180, 0.004), (0.072, 0.060, 0.0160, 0.000)):
        zz = -0.106 + 7.5 * x * x
        lay([(x + 0.012, 0.246 - 3.6 * x * x, zz + 0.052), (x + 0.006, 0.243 - 3.6 * x * x, zz + 0.006), (x - 0.004, 0.226 - drop * 0.30, zz - 0.014 - out * 0.6), (x - 0.017, 0.228 - drop, zz - 0.016 - out)], w, 0.0085, lines=3)
    # Over the temples, down towards the ears.
    for sx in (-1, 1):
        for z, y, d, w in ((-0.052, 0.204, 0.058, 0.0150), (-0.022, 0.204, 0.050, 0.0165), (0.012, 0.200, 0.044, 0.0165), (0.046, 0.194, 0.048, 0.0165)):
            lay([seat((sx * 0.075, y + 0.022, z + 0.012), 0.014), seat((sx * 0.092, y - 0.004, z + 0.004), 0.017), seat((sx * 0.092, y - d, z - 0.012), 0.012)], w, 0.0070, soft=0.35)
    marks = []
    for sx in (-1, 1):
        e = flank(sides, sx, 0.2)
        for z, y, dz in ((-0.036, 0.140, 0.004), (-0.024, 0.146, 0.004), (0.052, 0.140, 0.012), (0.066, 0.132, 0.010), (0.046, 0.108, 0.012), (0.062, 0.100, 0.010), (0.034, 0.152, 0.010)):
            marks.append(ink(e, [(z, y), (z + dz * 0.4, y - 0.012), (z + dz, y - 0.026)], 0.0020, 7))
    m.draw(marks, node="head")

    # Beard. The cheek line drops from the sideburn in a curve to the corner
    # of the mouth, and the bottom edge ends in points.
    chin = union([hf, ellipsoid((0, 0.002, -0.066), (0.060, 0.044, 0.040))], 0.02)
    points = [(x, -0.030 + 5.5 * x * x, -0.074 + 7.0 * x * x, d) for x, d in ((-0.060, 0.016), (-0.044, 0.021), (-0.028, 0.017), (-0.011, 0.023), (0.007, 0.018), (0.024, 0.023), (0.040, 0.017), (0.057, 0.019))]

    def grown(rise=0.0):
        def beard(p):
            ax = np.abs(p[:, 0])
            line = 0.040 + rise + 8.0 * np.clip(ax - 0.026, 0, 1) ** 2 + 2.6 * np.clip(ax - 0.074, 0, 1) + 0.0030 * np.sin(ax * 420)
            grow = np.clip((line - p[:, 1]) / 0.014, -0.25, 1.0)
            return smax(chin(p) - (0.0125 - 0.0045 * smoothstep(0.055, 0.095, p[:, 1])) * grow, p[:, 2] - 0.010 - 0.42 * np.clip(0.070 - p[:, 1], 0, 0.07), 0.008)
        beard = cut(beard, ellipsoid((0, 0.0385, -0.118), (0.0270, 0.0165, 0.040)), 0.006)
        whiskers = [ellipsoid((sx * 0.0175, 0.0590, -0.1040), (0.0215, 0.0092, 0.0140), euler(0, 0, sx * 18)) for sx in (-1, 1)]
        whiskers += [lock((sx * 0.029, 0.057, -0.101), (sx * 0.0395, 0.041, -0.096), (sx * 0.037, 0.022, -0.094), r=0.0112, tip=0.0085) for sx in (-1, 1)]
        whiskers += [lock((x * 0.92, y + 0.020, z + 0.010), (x, y, z), (x * 1.04 - 0.004, y - d, z - 0.004), r=0.0150, tip=0.0012) for x, y, z, d in points]
        return union([beard] + whiskers, 0.005)

    def combed(f, drop=0.0):
        c = front(f, -0.24)
        out = []
        for sx in (-1, 1):
            for x, y, dx, dy in ((0.058, 0.050, -0.004, 0.030), (0.052, 0.030, -0.006, 0.032), (0.044, 0.012, -0.006, 0.030), (0.030, 0.006, -0.004, 0.028), (0.013, 0.008, -0.002, 0.030), (0.060, 0.012, -0.010, 0.026)):
                yy = y - drop
                out.append(ink(c, [(sx * x, yy), (sx * (x + dx * 0.4), yy - dy * 0.5), (sx * (x + dx), yy - dy)], 0.0024, 9, 0.35))
            for x, y, dx, dy in ((0.007, 0.0650, 0.008, 0.0075), (0.017, 0.0655, 0.009, 0.0100), (0.029, 0.0600, 0.007, 0.0160)):
                out.append(ink(c, [(sx * x, y), (sx * (x + dx * 0.6), y - dy * 0.4), (sx * (x + dx), y - dy)], 0.0021, 7, 0.35))
            out.append(ink(c, [(sx * 0.052, 0.040 - drop * 0.6), (sx * 0.048, 0.024 - drop), (sx * 0.040, 0.004 - drop)], 0.0052, 9, 0.4, 1.0, 0.0008, "hair^"))
            out.append(ink(c, [(sx * 0.024, -0.002 - drop), (sx * 0.021, -0.014 - drop), (sx * 0.015, -0.026 - drop)], 0.0046, 8, 0.4, 1.0, 0.0008, "hair^"))
        return out
    whole = grown()
    lo, hi = (-.13, -.09, -.16), (.13, .16, .06)
    m.add("hair", whole, lo, hi, node="head", group="jaw_closed", voxel=0.0038, keep=0.36, line=2.2, calm=0.014)
    m.draw(combed(whole), node="head", group="jaw_closed")
    # The jaw swings away from the cheek; the closed beard covers what it
    # leaves, except round the mouth.
    cheeks = cut(whole, ellipsoid((0, 0.020, -0.112), (0.042, 0.052, 0.060)), 0.006)
    dropped = union([jaw_open(whole, swing, lower=grown(jaw_drop(swing))), cheeks], 0.006)
    m.add("hair", dropped, (-.13, -.14, -.16), hi, node="head", group="jaw_open", voxel=0.0038, keep=0.36, line=2.2, calm=0.014)
    m.draw(combed(dropped, jaw_drop(swing)), node="head", group="jaw_open")
    box_ = (-.045, -.06, -.14), (.045, .07, -.05)
    m.add("mouth", jaw_gap(hf, swing, lip=0.013), *box_, node="head", group="face_shout", voxel=0.0025, keep=0.5, line=0.0)
    m.add("tongue", clip(mouth_part(hf, swing, 0.0090, 0.0020, 0.0150), lambda p: (p[:, 0] / 0.0215) ** 2 - 1.0), *box_, node="head", group="face_shout", voxel=0.0022, keep=0.5, line=0.0)
    m.add("teeth", jaw_gap(hf, swing, proud=0.0094, top=0.0004, bottom=0.0090, width=0.031), *box_, node="head", group="face_shout", voxel=0.0020, keep=0.5, line=0.0)
    m.add("teeth", mouth_part(hf, swing, 0.0096, 0.0010, 0.0066, 0.031), *box_, node="head", group="face_shout", voxel=0.0020, keep=0.5, line=0.0)
