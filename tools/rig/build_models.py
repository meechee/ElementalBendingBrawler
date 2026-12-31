#!/usr/bin/env python3
"""Models the fighters from scratch and writes build/rig/<outfit>.bin.

    pip install numpy scikit-image fast-simplification
    python3 tools/rig/build_models.py [outfit ...]
    godot --headless --path . -s tools/rig/pack_models.gd

The second command turns the output into game/characters/rig/models/*.res.
Everything here is this project's own design, made from the shapes and
materials in the design bible's trade table. No outside mesh is used.
"""
import os
import sys
from concurrent.futures import ProcessPoolExecutor

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from fighter import *  # noqa: E402,F403
from porter import porter  # noqa: E402
from stonewright import stonewright  # noqa: E402

# ---- the four trades --------------------------------------------------------
def tidewright():
    b = Body(shoulder=0.94, hip=0.94, limb=0.86, chest=0.92, belly=0.88, tall=0.045)
    t = 0.045
    for s, sx in (("l", -1), ("c", 0), ("r", 1)):
        b.add_chain("cape_" + s, "chest", [(sx * 0.15, 1.36 + t, 0.125 - abs(sx) * .04), (sx * 0.185, 1.20 + t, 0.165 - abs(sx) * .05), (sx * 0.21, 1.02 + t - (0.05 if s == "l" else 0), 0.19 - abs(sx) * .05)], 0.012, 0.4)
    b.add_chain("flask", "hips", [(0.165, 0.955, 0.02), (0.205, 0.80, 0.03), (0.215, 0.665, 0.03)], 0.05, 0.2)
    # Long loose hair: three strands of it swing, the rest rides on them.
    H = b.j["head"]
    for s, sx in (("l", -1), ("c", 0), ("r", 1)):
        b.add_chain("mane_" + s, "head", [H + V(sx * 0.058, 0.020, 0.104 - abs(sx) * .012), H + V(sx * 0.084, -0.140, 0.172 - abs(sx) * .020),
                                           H + V(sx * 0.100, -0.315, 0.222 - abs(sx) * .026)], 0.03, 0.30)
    m = Fighter("water", b)
    torso = b.torso()
    m.add("skin", b.neck(), (-.1, 1.38, -.1), (.1, 1.64, .1), ["chest", "neck"], voxel=0.006)
    sleeves = []
    for s, sx in (("l", -1), ("r", 1)):
        a, e = b.j["arm_" + s], b.j["fore_" + s]
        end = lerp(a, e, 0.86)
        sl = clip(chain([a, lerp(a, e, .6), end + (e - a) * .1], [0.064, 0.062, 0.058], 0.02), plane(end, e - a), 0.008)
        cuff = clip(clip(chain([a, e], [0.070, 0.066], 0.02), plane(end + (e - a) * .03, e - a), 0.008), plane(end - (e - a) * .12, a - e), 0.008)
        sleeves += [sl, cuff]
        m.add("skin", b.arm(s), (-.7, .9, -.12) if s == "l" else (.08, .9, -.12), (-.08, 1.52, .12) if s == "l" else (.7, 1.52, .12),
              ["clav_" + s, "arm_" + s, "fore_" + s], keep=0.25)
    shirt = union([between(offset(torso, 0.010), 0.965, 1.52), between(offset(b.neck(), 0.010), 1.42 + t, 1.480 + t, 0.006)] + sleeves, 0.016)
    m.add("cloth_a", shirt, (-.40, .87, -.2), (.40, 1.56, .2), CORE_ARMS + ["neck"], keep=0.24)
    legs = []
    for s in "lr":
        h, k, f = b.j["thigh_" + s], b.j["shin_" + s], b.j["foot_" + s]
        low = lerp(k, f, 0.16)
        g = clip(chain([h, lerp(h, k, .5), k, lerp(k, f, .25)], [0.098, 0.090, 0.072, 0.070], 0.04), plane(low, (0, -1, 0)), 0.01)
        legs.append(folds(g, lerp(h, k, .8), (0.2, 1, 0), 0.005, 75, 0.09))
        roll = union([torus(lerp(k, f, .17), 0.064, 0.0175), torus(lerp(k, f, .09), 0.066, 0.0165)], 0.004)
        m.add("cuff", roll, k + V(-.12, -.13, -.12), k + V(.12, .03, .12), ["thigh_" + s, "shin_" + s], voxel=0.006, line=1.8)
        m.add("skin", union([clip(b.leg(s), plane((0, .47, 0), (0, 1, 0))), b.foot(s)], 0.02), f + V(-.12, -.10, -.27), f + V(.12, .41, .10), ["shin_" + s, "foot_" + s, "toe_" + s], keep=0.3)
        shoe = clip(offset(b.foot(s), 0.010), lambda p, y=f[1]: p[:, 1] - 0.062 - 0.75 * np.clip(p[:, 2] + 0.02, 0, 1), 0.008)
        m.add("leather", shoe, f + V(-.12, -.11, -.28), f + V(.12, .10, .11), ["shin_" + s, "foot_" + s, "toe_" + s], voxel=0.006)
        sole = lambda p, q=b.foot(s): smax(q(p * V(1, 0, 1) + V(0, .03, 0)) - 0.013, np.abs(p[:, 1] - 0.002) - 0.015, 0.006)
        m.add("cork", sole, f + V(-.12, -.11, -.29), f + V(.12, -.05, .12), ["foot_" + s, "toe_" + s], voxel=0.006, line=1.6)
    # The rise is filled in, or the hollow between the legs draws itself as
    # a hard black shape.
    rise = ellipsoid((0, 0.845, -0.004), (0.086, 0.130, 0.097))
    m.add("cloth_b", union([between(offset(torso, 0.014), 0.80, 0.985), rise] + legs, 0.03), (-.26, .36, -.2), (.26, 1.0, .2), LEGS, keep=0.24)
    belt = between(offset(torso, 0.022), 0.962, 1.000, 0.008)
    m.add("strap", belt, (-.24, .94, -.2), (.24, 1.02, .2), ["hips", "spine"], voxel=0.006, line=1.8)
    # Diagonal sling from the left shoulder to the flask on the right hip.
    n = V(0.80, 0.60, 0.0)
    sling = clip(offset(torso, 0.020), lambda p: np.abs((p - V(0.02, 1.20 + t, 0)) @ n) - 0.019, 0.005)
    m.add("strap", sling, (-.24, .92, -.2), (.24, 1.52, .2), CORE, voxel=0.006, line=1.6)
    # Short oilcloth cape, longer on the left, worn over the shoulders.
    def cape(p):
        x, y, z = p[:, 0], p[:, 1] - t, p[:, 2]
        down = np.clip(1.44 - y, 0, 0.6)
        rx = 0.100 + 1.10 * np.minimum(down, 0.10) + 0.40 * np.clip(down - .10, 0, .10) + 0.10 * np.clip(down - .20, 0, 1)
        rz = 0.085 + 0.42 * np.minimum(down, .13) + 0.16 * np.clip(down - .13, 0, 1)
        r = np.hypot(x / rx, (z - 0.012) / rz)
        ang = np.arctan2(x, z)
        d = (r - 1 - 0.022 * np.sin(ang * 9) * np.clip(down * 3 - .3, 0, 1)) * np.minimum(rx, rz)
        d = np.abs(d) - 0.0065
        hem = 1.055 - 0.055 * np.clip(-x / .2, -1, 1) + 0.30 * np.clip(-z + 0.0, 0, 1)
        d = smax(d, np.maximum(hem - y, y - 1.455), 0.008)
        # Open at the front, wider towards the hem.
        return smax(d, (np.abs(ang) - (2.45 - 2.6 * np.clip(down - 0.06, 0, .34)))  , 0.01)
    m.add("cape", cape, (-.36, .94, -.22), (.36, 1.53, .30), ["chest", "clav_l", "clav_r", "arm_l", "arm_r"] + ["cape_%s%d" % (c, i) for c in "lcr" for i in (0, 1)], voxel=0.0065, keep=0.25, soft=0.04)
    collar = clip(lambda p: np.hypot(np.hypot(p[:, 0] / 1.15, p[:, 2] - 0.010) - 0.088, (p[:, 1] - 1.452 - t - .10 * p[:, 2]) * 0.8) - 0.018, lambda p: -p[:, 2] - 0.075, 0.01)
    m.add("cape_trim", collar, (-.15, 1.40, -.14), (.15, 1.56, .16), ["chest", "neck"], voxel=0.0055, line=1.8)
    # Brass clasp shaped like a valve wheel.
    def wheel(c, r, rot, thick=0.006, spokes=5):
        def f(p):
            q = (p - c) @ rot
            ang = np.arctan2(q[:, 1], q[:, 0])
            rad = np.hypot(q[:, 0], q[:, 1])
            ring = np.hypot(rad - r, q[:, 2]) - thick
            sect = (ang + np.pi / spokes) % (2 * np.pi / spokes) - np.pi / spokes
            sp = np.maximum(np.hypot(rad * np.sin(sect), q[:, 2]) - thick * 0.75, rad - r)
            return np.minimum(np.minimum(ring, sp), np.linalg.norm(q, axis=1) - thick * 1.9)
        return f
    m.add("metal", wheel(V(-0.075, 1.375 + t, -0.118), 0.026, euler(-10, 25, 0), 0.0050), (-.13, 1.36, -.17), (-.02, 1.48, -.06), ["chest"], voxel=0.0032, line=1.3)
    # The flask on its loop: the one hanging shape that marks this trade.
    c = V(0.222, 0.745, 0.03)
    loop = torus((0.200, 0.885, 0.028), 0.070, 0.0085, axis=0)
    m.add("strap", loop, (.16, .78, -.07), (.24, .99, .13), ["flask0"], voxel=0.004, line=1.6)
    flask = union([ellipsoid(c + V(0, -.035, 0), (0.052, 0.078, 0.066)), cone(c + V(0, .03, 0), c + V(0, .072, 0), 0.024, 0.020)], 0.03)
    m.add("metal", flask, c - .13, c + .13, ["flask1"], voxel=0.005, line=2.2)
    m.add("cork", cone(c + V(0, .078, 0), c + V(0, .092, 0), 0.018, 0.016), c + V(-.04, .05, -.04), c + V(.04, .13, .04), ["flask1"], voxel=0.004, line=1.4)
    m.add("cape_trim", wheel(c + V(0.050, -.035, 0), 0.034, euler(0, 90, 0), 0.0055, 6), c + V(.02, -.10, -.06), c + V(.08, .03, .06), ["flask1"], voxel=0.0035, line=1.3)
    # Head: long face. Long loose hair parted off-centre, pushed back off the
    # face and left to fall in waves over the cape.
    hf = head(jaw=0.92, cheek=0.95, nose=0.92, narrow=0.97, ears=False)
    m.head(hf, brow=0.95, wide=1.02, lash=1.35)
    scalp = clip(offset(hf, 0.0110), lambda p: smax(0.166 + 0.30 * np.clip(-p[:, 2] - .055, 0, 1) - p[:, 1] - 1.5 * np.clip(p[:, 2] + 0.03, 0, .11), 0.020 - p[:, 1], 0.01), 0.008)
    crown = lambda z: 0.152 + 0.100 * np.sqrt(max(0.0, 1 - ((z - 0.010) / 0.104) ** 2))
    part = 0.020
    hair = [scalp, ellipsoid((0, 0.118, 0.058), (0.098, 0.108, 0.074))]
    for sx in (-1, 1):
        # Three broad bands a side. Each leaves the parting, crosses the
        # crown, and falls past the jaw in one slow wave.
        for i, z in enumerate((-0.052, -0.012, 0.040)):
            y = crown(z)
            w = 0.013 * (1 if i % 2 else -1)
            hair.append(lock((part, y - 0.010, z), (part + sx * 0.056, y + 0.012 - 0.004 * i, z + 0.008),
                             (sx * 0.104, 0.172 - 0.006 * i, z * 0.60 + 0.026),
                             (sx * (0.119 + w), 0.100, z * 0.50 + 0.044),
                             (sx * (0.111 - w), 0.030, z * 0.40 + 0.068),
                             (sx * (0.100 + w * 0.5), -0.046 - 0.012 * i, z * 0.30 + 0.092), r=0.035, tip=0.017))
        # Thin strands lying on top, so the side of the head has drawn lines.
        for j, (z0, y1, z1) in enumerate(((-0.030, 0.060, 0.030), (0.010, 0.020, 0.062), (0.052, -0.010, 0.094))):
            y = crown(z0)
            hair.append(lock((part + sx * 0.030, y + 0.026, z0), (sx * 0.100, 0.196 - 0.010 * j, z0 + 0.016),
                             (sx * (0.140 - 0.004 * j), 0.126, lerp(z0, z1, 0.55)), (sx * (0.134 + 0.006 * j), y1, z1), r=0.013, tip=0.005))
    # Two strands that will not stay back, one each side of the face.
    hair.append(lock((part - 0.018, 0.228, -0.086), (-0.058, 0.206, -0.106), (-0.088, 0.150, -0.094), (-0.086, 0.090, -0.086), (-0.076, 0.036, -0.080), r=0.016, tip=0.003))
    hair.append(lock((part + 0.014, 0.226, -0.088), (0.060, 0.208, -0.104), (0.090, 0.160, -0.088), (0.094, 0.110, -0.074), r=0.015, tip=0.004))
    m.add("hair", union(hair, 0.010), (-.17, -.10, -.15), (.17, .31, .18), node="head", voxel=0.0045, keep=0.32, line=2.0)
    # The length of it, below the nape: one mass lying on the cape, breaking
    # into five waved locks at the ends, hung on the three swinging strands.
    mane = [ellipsoid(H + V(0, -0.070, 0.146), (0.114, 0.180, 0.046), euler(-18.5, 0, 0))]
    for i, x in enumerate(np.linspace(-0.088, 0.088, 5)):
        pts, rs = [], []
        side = abs(x) / 0.088
        length = 0.355 - 0.060 * side ** 2 - (0.030 if i % 2 else 0.0)
        for k in range(9):
            u = k / 8.0
            y = 0.100 - (0.100 + length) * u
            z = (0.100 + 0.20 * (0.100 - y)) if y > 0 else (0.120 + 0.335 * -y)
            z -= 0.030 * side ** 2 * (1.0 - 0.4 * u)
            sway = 0.024 * np.sin(u * 6.6 + i * 2.1) * min(1.0, u * 1.8)
            pts.append(H + V(x * (0.82 + 0.66 * u) + sway, y, z + 0.010 * np.cos(u * 5.6 + i * 1.3) * u))
            rs.append(lerp(0.042, 0.004, u ** 1.7))
        mane.append(chain(pts, rs, 0.004))
    mane_bones = ["head"] + ["mane_%s%d" % (c, k) for c in "lcr" for k in (0, 1)]
    m.add("hair", union(mane, 0.012), H + V(-.22, -.42, .02), H + V(.22, .14, .32), mane_bones, voxel=0.0055, keep=0.30, line=2.0, soft=0.045)
    m.hands(1.06)
    return m


def galewright():
    b = Body(shoulder=0.98, hip=0.92, limb=0.84, chest=0.90, belly=0.84)
    for s, sx in (("l", -1), ("r", 1)):
        b.add_chain("vane_" + s, "spine", [(sx * 0.085, 1.10, 0.115), (sx * 0.115, 0.95, 0.165), (sx * 0.145, 0.78, 0.205)], 0.012, 0.35)
        b.add_chain("streamer_" + s, "hips", [(sx * 0.03, 0.985, 0.125), (sx * 0.045, 0.80, 0.150), (sx * 0.055, 0.61, 0.155), (sx * 0.06, 0.42, 0.150)], 0.008, 0.16)
    m = Fighter("air", b)
    torso = b.torso()
    m.add("skin", b.neck(), (-.1, 1.34, -.1), (.1, 1.58, .1), ["chest", "neck"], voxel=0.006)
    ribs = lambda p, y0=1.10: 0.0055 * np.abs(np.sin((p[:, 1] - y0) * np.pi / 0.042)) - 0.002
    sleeves = []
    for s, sx in (("l", -1), ("r", 1)):
        a, e, w = b.j["arm_" + s], b.j["fore_" + s], b.j["hand_" + s]
        end = lerp(e, w, 0.50)
        d = (w - a) / np.linalg.norm(w - a)
        sl = clip(chain([a, lerp(a, e, .7), e, end + d * .04], [0.066, 0.070, 0.082, 0.112], 0.03), plane(end, d), 0.008)
        inner = clip(chain([lerp(e, w, .2), end + d * .06], [0.055, 0.100], 0.02), plane(end - d * .055, -d), 0.0)
        sl = cut(sl, inner, 0.004)
        sleeves.append(bumped(sl, lambda p, a=a, d=d: 0.0050 * np.abs(np.sin(((p - a) @ d) * np.pi / 0.046)) - 0.002))
        m.add("skin", b.arm(s), (-.7, .85, -.12) if s == "l" else (.08, .85, -.12), (-.08, 1.48, .12) if s == "l" else (.7, 1.48, .12),
              ["clav_" + s, "arm_" + s, "fore_" + s], keep=0.25)
        m.add("wrap", clip(offset(b.arm(s), 0.006), lambda p, e=e, d=d: 0.180 - (p - e) @ d, 0.004), np.minimum(e, w) - .06, np.maximum(e, w) + .06, ["fore_" + s], voxel=0.005, line=1.4)
    # Cropped jacket ribbed like a sail, flaring at the hem.
    def flare(p):
        return offset(torso, 0.020)(p) - 0.12 * np.clip(1.20 - p[:, 1], 0, .2)
    jacket = bumped(between(flare, 1.085, 1.445, 0.006), ribs)
    openf = lambda p: np.maximum(np.abs(p[:, 0] - 0.035) - 0.010 - 0.42 * np.clip(p[:, 1] - 1.27, 0, 1), p[:, 2])
    jacket = cut(union([jacket] + sleeves, 0.022), openf, 0.006)
    m.add("cloth_a", jacket, (-.56, .98, -.22), (.56, 1.48, .22), CORE_ARMS + ["fore_l", "fore_r"], voxel=0.0058, keep=0.24)
    inner = between(offset(torso, 0.006), 0.965, 1.42)
    # Only the parts that show: the midriff and the open front.
    inner = clip(inner, lambda p: np.minimum(p[:, 1] - 1.125, np.maximum(np.abs(p[:, 0] - 0.035) - 0.015 - 0.42 * np.clip(p[:, 1] - 1.255, 0, 1), p[:, 2])), 0.004)
    m.add("shirt", inner, (-.22, .9, -.18), (.22, 1.44, .18), CORE, keep=0.2, line=2.0)
    # Louvred tails: three slats a side that fan when the body turns.
    for s, sx in (("l", -1), ("r", 1)):
        bn = ["vane_%s0" % s, "vane_%s1" % s, "spine"]
        slats = []
        for i in range(4):
            y = 1.075 - i * 0.080
            u = (1.10 - y) / 0.32
            c = V(sx * (0.090 + 0.052 * u), y - 0.028, 0.122 + 0.088 * u)
            slats.append(box(c, (0.078 + 0.012 * i, 0.047, 0.006), 0.006, euler(16, sx * 28, sx * 7)))
        m.add("cloth_a", union(slats[::2]), (sx * .12 - .17, .70, .03), (sx * .12 + .17, 1.14, .30), bn, voxel=0.0055, keep=0.3, line=2.0, soft=0.04)
        m.add("shirt", union(slats[1::2]), (sx * .12 - .17, .70, .03), (sx * .12 + .17, 1.14, .30), bn, voxel=0.0055, keep=0.3, line=2.0, soft=0.04)
    legs = []
    for s in "lr":
        h, k, f = b.j["thigh_" + s], b.j["shin_" + s], b.j["foot_" + s]
        low = lerp(k, f, 0.66)
        g = chain([h, lerp(h, k, .45), lerp(h, k, .95), lerp(k, f, .36), low], [0.094, 0.098, 0.098, 0.096, 0.050], 0.04)
        legs.append(folds(g, lerp(k, f, .38), (0, 1, 0), 0.0065, 80, 0.10))
        m.add("wrap", clip(clip(offset(b.leg(s), 0.007), plane((0, .235, 0), (0, 1, 0)), .004), plane((0, .085, 0), (0, -1, 0)), .004), f + V(-.08, -.03, -.08), f + V(.08, .19, .08), ["shin_" + s], voxel=0.0055, line=1.8)
        shoe = clip(offset(union([b.foot(s), b.leg(s)], 0.02), 0.012), lambda p: p[:, 1] - 0.100, 0.008)
        m.add("leather", shoe, f + V(-.12, -.11, -.28), f + V(.12, .08, .11), ["shin_" + s, "foot_" + s, "toe_" + s], voxel=0.006)
    rise = ellipsoid((0, 0.840, -0.002), (0.090, 0.135, 0.100))
    m.add("cloth_b", union([union([between(offset(torso, 0.014), 0.83, 0.985)] + legs, 0.012), rise], 0.03), (-.28, .18, -.2), (.28, 1.0, .2), LEGS, keep=0.22)
    # One bright patch, square-stitched.
    k = b.j["shin_r"]
    m.add("trade", clip(offset(legs[1], 0.004), lambda p: np.maximum(np.abs(p[:, 0] - k[0] - .012) - 0.040, np.abs(p[:, 1] - 0.640) - 0.045), 0.006), k + V(-.10, .04, -.17), k + V(.12, .24, -.02), ["thigh_r"], voxel=0.005, line=1.3)
    sash = union([between(offset(torso, 0.026), 0.955, 0.990, .01), between(offset(torso, 0.030), 0.985, 1.022, .01), ball((0, 0.985, 0.135), 0.032)], 0.004)
    m.add("trade", sash, (-.24, .93, -.2), (.24, 1.05, .2), ["hips", "spine"], voxel=0.006, line=1.8)
    for s, sx in (("l", -1), ("r", 1)):
        def ribbon(p, sx=sx):
            cx = sx * (0.032 + 0.05 * np.clip(.98 - p[:, 1], 0, .6))
            cz = 0.142 + 0.02 * np.sin((0.98 - p[:, 1]) * 8)
            d = np.maximum(np.abs(p[:, 0] - cx) - 0.021, np.abs(p[:, 2] - cz) - 0.0045)
            notch = 0.415 + 0.9 * (0.021 - np.abs(p[:, 0] - cx))
            return smax(d, np.maximum(p[:, 1] - 0.985, notch - p[:, 1]), 0.004)
        m.add("trade", ribbon, (sx * .05 - .06, .39, .10), (sx * .05 + .06, 1.0, .19), ["streamer_%s%d" % (s, i) for i in range(3)], voxel=0.0045, line=1.6, soft=0.03)
    # Head: narrow and light. Medium-short hair parted on the right and blown
    # across to the left, the tips lifting where the wind gets under them.
    hf = head(jaw=0.90, cheek=1.05, nose=0.95, narrow=0.98)
    m.head(hf, brow=1.0, wide=1.08, lash=1.1)
    ears = union([ellipsoid((sx * 0.090, 0.098, 0.018), (0.030, 0.036, 0.026)) for sx in (-1, 1)])
    crop = clip(offset(hf, 0.0070), lambda p: smax(0.160 + 0.30 * np.clip(-p[:, 2] - .055, 0, 1) - p[:, 1] - 1.5 * np.clip(p[:, 2] + 0.03, 0, .11), 0.015 - p[:, 1], 0.01), 0.008)
    m.add("hair_dark", cut(crop, ears, 0.004), (-.13, .0, -.14), (.13, .27, .15), node="head", voxel=0.0045, line=1.6)
    crown = lambda z: 0.148 + 0.100 * np.sqrt(max(0.0, 1 - ((z - 0.010) / 0.104) ** 2))
    part = 0.040
    sweep = [ellipsoid((-0.006, 0.214, 0.012), (0.078, 0.038, 0.094))]
    for i, z in enumerate(np.linspace(-0.066, 0.086, 7)):
        y = crown(z)
        flick = (0.030, -0.012, 0.040, 0.004, 0.034, -0.016, 0.022)[i]
        out = (0.124, 0.112, 0.130, 0.116, 0.126, 0.110, 0.118)[i]
        sweep.append(lock((part, y - 0.014, z), (part - 0.052, y + 0.024, z - 0.004), (-0.072, y + 0.004, z - 0.008),
                          (-out, y - 0.034 + flick, z + 0.012), r=0.030, tip=0.007))
    # The fringe goes the same way, across the forehead and clear of the eye.
    sweep.append(lock((part, 0.206, -0.078), (0.002, 0.216, -0.110), (-0.050, 0.198, -0.110), (-0.094, 0.170, -0.082), r=0.027, tip=0.006))
    sweep.append(lock((part - 0.004, 0.214, -0.070), (-0.012, 0.236, -0.094), (-0.058, 0.224, -0.092), (-0.098, 0.212, -0.058), r=0.024, tip=0.006))
    # Short on the parting side, down to the ear.
    sweep.append(lock((part + 0.008, 0.212, -0.050), (0.078, 0.194, -0.050), (0.093, 0.158, -0.040), (0.091, 0.128, -0.036), r=0.022, tip=0.006))
    sweep.append(lock((part + 0.010, 0.218, 0.010), (0.082, 0.196, 0.030), (0.094, 0.160, 0.046), (0.088, 0.128, 0.056), r=0.024, tip=0.007))
    # The back is cut short; the top ends in two flicks over the crown.
    sweep.append(lock((0.030, 0.196, 0.100), (-0.010, 0.186, 0.118), (-0.052, 0.170, 0.112), (-0.086, 0.170, 0.092), r=0.024, tip=0.006))
    sweep.append(lock((0.046, 0.176, 0.100), (0.020, 0.150, 0.116), (-0.016, 0.132, 0.116), (-0.046, 0.128, 0.106), r=0.020, tip=0.006))
    m.add("hair", union(sweep, 0.0045), (-.18, .02, -.17), (.16, .32, .18), node="head", voxel=0.0045, keep=0.3, line=2.0)
    m.hands(1.06)
    return m


def emberwright():
    b = Body(shoulder=1.06, hip=0.98, limb=1.0, chest=1.02, belly=0.96)
    for s, sx in (("l", -1), ("r", 1)):
        b.add_chain("apron_" + s, "hips", [(sx * 0.090, 0.93, -0.125), (sx * 0.112, 0.72, -0.155), (sx * 0.130, 0.52, -0.165)], 0.012, 0.42)
        b.add_chain("tail_" + s, "neck", [(sx * 0.018, 1.445, 0.092), (sx * 0.055, 1.35, 0.155), (sx * 0.075, 1.23, 0.185), (sx * 0.085, 1.10, 0.190)], 0.01, 0.2)
    m = Fighter("fire", b)
    torso = b.torso()
    m.add("skin", b.neck(), (-.1, 1.34, -.1), (.1, 1.58, .1), ["chest", "neck"], voxel=0.006)
    for s in "lr":
        m.add("skin", b.arm(s), (-.7, .85, -.12) if s == "l" else (.08, .85, -.12), (-.08, 1.48, .12) if s == "l" else (.7, 1.48, .12),
              ["clav_" + s, "arm_" + s, "fore_" + s], keep=0.25)
    # Sleeveless close-fitted work vest, wrapped left over right.
    vest = between(offset(torso, 0.013), 0.965, 1.46)
    vest = cut(vest, lambda p: np.abs(p[:, 0]) * -1 + 0.200 + 0.25 * np.clip(1.36 - p[:, 1], 0, .1), 0.008)
    vest = cut(vest, lambda p: smax(np.hypot(p[:, 0] - .01, p[:, 2] + .075) - 0.062 - 0.2 * np.clip(p[:, 1] - 1.40, 0, 1), 1.375 - p[:, 1], .01), 0.008)
    m.add("cloth_a", vest, (-.26, .87, -.2), (.26, 1.48, .2), CORE, keep=0.22)
    lap = clip(clip(offset(torso, 0.0185), lambda p: np.abs((p - V(0.0, 1.20, 0)) @ V(0.62, 0.785, 0)) - 0.011, 0.004), lambda p: p[:, 2] + 0.02, .004)
    m.add("trade", lap, (-.22, .98, -.2), (.22, 1.42, .02), CORE, voxel=0.005, line=1.3)
    # One long gauntlet, glazed plates over leather, on the leading arm.
    a, e, w = b.j["arm_l"], b.j["fore_l"], b.j["hand_l"]
    d = (w - a) / np.linalg.norm(w - a)
    g = clip(clip(chain([lerp(a, e, .25), e, lerp(e, w, .5), w + d * .02], [0.072, 0.064, 0.074, 0.054], 0.03), plane(lerp(a, e, .42), -d), .008), plane(w + d * .010, d), .008)
    m.add("leather", g, np.minimum(a, w) - .09, np.maximum(a, w) + .09, ["arm_l", "fore_l"], voxel=0.006, keep=0.25)
    plates = []
    for i, u in enumerate((0.10, 0.34, 0.58, 0.82)):
        c = lerp(e, w, u)
        plates.append(clip(clip(offset(g, 0.011), lambda p, c=c: np.abs((p - c) @ d) - 0.027, 0.012), lambda p, c=c: ((p - c) @ V(0.75, 0.62, 0.0)) - 0.020, 0.01))
    m.add("glaze", union(plates), np.minimum(e, w) - .10, np.maximum(e, w) + .10, ["fore_l"], voxel=0.005, line=1.6)
    pauld = clip(ellipsoid(a + V(-.020, .020, 0), (0.094, 0.076, 0.096), euler(0, 0, 28)), plane(a + V(0, .0, 0), (0.45, -0.9, 0)), 0.012)
    m.add("glaze", pauld, a - .14, a + .14, ["clav_l", "arm_l"], voxel=0.006, line=2.0, soft=0.05)
    legs = []
    for s, sx in (("l", -1), ("r", 1)):
        h, k, f = b.j["thigh_" + s], b.j["shin_" + s], b.j["foot_" + s]
        low = lerp(k, f, 0.30)
        g2 = chain([h, lerp(h, k, .5), k, low], [0.102, 0.098, 0.080, 0.060], 0.04)
        legs.append(folds(g2, lerp(h, k, .86), (0.15, 1, 0), 0.0055, 78, 0.10))
        wrap = clip(clip(offset(b.leg(s), 0.010), plane((0, .40, 0), (0, 1, 0)), .005), plane((0, .10, 0), (0, -1, 0)), .005)
        wrap = bumped(wrap, lambda p, s_=sx: 0.0042 * np.abs(np.sin((p[:, 1] + s_ * p[:, 0] * .5 + p[:, 2] * .25) * np.pi / 0.040)))
        m.add("wrap", wrap, f + V(-.10, -.03, -.10), f + V(.10, .34, .12), ["shin_" + s], voxel=0.005, keep=0.3, line=1.8)
        shoe = clip(offset(union([b.foot(s), b.leg(s)], .02), 0.013), lambda p: p[:, 1] - 0.128, 0.008)
        m.add("leather", shoe, f + V(-.12, -.11, -.29), f + V(.12, .08, .11), ["shin_" + s, "foot_" + s, "toe_" + s], voxel=0.006)
    rise = ellipsoid((0, 0.845, -0.002), (0.086, 0.130, 0.097))
    m.add("cloth_b", union([between(offset(torso, 0.013), 0.80, 0.985), rise] + legs, 0.03), (-.26, .30, -.2), (.26, 1.0, .2), LEGS, keep=0.24)
    # Split leather apron: two tails cut like a kiln mouth.
    zf = ramp(0.50, 0.185, 0.98, 0.142)
    for s, sx in (("l", -1), ("r", 1)):
        bn = ["hips", "apron_%s0" % s, "apron_%s1" % s]
        half = lambda y: 0.092 * np.sqrt(np.clip((y - 0.470) / 0.12, 0.0, 1.0)) + 0.008
        p1 = panel(-1, zf, 1.9, half, 0.485, 0.985, 0.0075, sx * 0.112)
        m.add("apron", p1, (sx * .11 - .13, .46, -.22), (sx * .11 + .13, 1.0, .02), bn, voxel=0.006, keep=0.22, soft=0.05)
        trim = clip(offset(p1, 0.0035), lambda p, q=panel(-1, zf, 1.9, lambda y: half(y) - 0.014, 0.503, 1.2, 0.05, sx * 0.112): -q(p), 0.002)
        m.add("trade", clip(trim, lambda p: p[:, 1] - 0.93), (sx * .11 - .13, .46, -.22), (sx * .11 + .13, .95, .02), bn, voxel=0.0045, keep=0.3, line=1.2, soft=0.05)
    m.add("leather", between(offset(torso, 0.026), 0.950, 1.004, .012), (-.24, .93, -.2), (.24, 1.03, .2), ["hips", "spine"], voxel=0.006, line=1.8)
    m.add("metal", box((0.0, 0.977, -0.150), (0.026, 0.021, 0.010), 0.008), (-.05, .94, -.18), (.05, 1.01, -.12), ["hips"], voxel=0.004, line=1.4)
    # Kerchief with two tails that trail the head.
    ker = union([lambda p: np.hypot(np.hypot(p[:, 0] / 1.12, p[:, 2] - 0.010) - 0.078, (p[:, 1] - 1.448 + 0.22 * np.clip(-p[:, 2], 0, 1)) * 0.75) - 0.023,
                 cone((0, 1.425, -0.085), (0, 1.350, -0.122), 0.030, 0.006), ball((0, 1.448, 0.098), 0.022)], 0.012)
    m.add("trade", ker, (-.14, 1.30, -.17), (.14, 1.52, .15), ["chest", "neck"], voxel=0.0055, line=1.8)
    for s, sx in (("l", -1), ("r", 1)):
        pts = [b.seg["tail_%s0" % s][0], b.seg["tail_%s0" % s][1], b.seg["tail_%s1" % s][1], b.seg["tail_%s2" % s][1]]
        def tail(p, pts=pts, sx=sx):
            c = chain(pts, [0.016, 0.030, 0.034, 0.012], 0.02)(p * V(1, 1, 1))
            path = np.interp(p[:, 1], [q[1] for q in pts[::-1]], [q[2] for q in pts[::-1]])
            return smax(c, np.abs(p[:, 2] - path) - 0.0060, 0.004)
        m.add("trade", tail, (sx * .05 - .08, 1.06, .05), (sx * .05 + .08, 1.48, .23), ["tail_%s%d" % (s, i) for i in range(3)], voxel=0.0045, line=1.6, soft=0.03)
    # Head: sharp brows, short hair blown back by kiln draught, goggles pushed up.
    hf = head(jaw=1.0, cheek=0.92, nose=1.02, narrow=0.99)
    m.head(hf, brow=1.25, wide=1.0, lid=0.05, lash=0.9)
    locks = [clip(offset(hf, 0.010), lambda p: 0.158 + 0.40 * np.clip(-p[:, 2] - .055, 0, 1) - p[:, 1] - 1.1 * np.clip(p[:, 2] + 0.02, 0, .13), 0.008)]
    for i in range(7):
        x = (i - 3) * 0.026
        locks.append(lock((x, 0.212 - abs(x) * .35, -0.070 + abs(x) * .4), (x * 1.15, 0.272 - abs(x) * .45, -0.020), (x * 1.25, 0.268 - abs(x) * .5, 0.075), (x * 1.3, 0.236 - abs(x) * .5 + .012 * (i % 2), 0.160 + .014 * (i % 2)), r=0.031, tip=0.003))
    for i in range(5):
        x = (i - 2) * 0.040
        locks.append(lock((x, 0.170, 0.080 - abs(x) * .3), (x * 1.2, 0.145, 0.122 - abs(x) * .3), (x * 1.3, 0.110 + .014 * (i % 2), 0.160 - abs(x) * .3), r=0.034, tip=0.003))
    for sx in (-1, 1):
        locks.append(lock((sx * 0.082, 0.165, -0.035), (sx * 0.098, 0.150, 0.010), (sx * 0.100, 0.150, 0.075), r=0.021, tip=0.003))
        locks.append(lock((sx * 0.080, 0.150, -0.036), (sx * 0.086, 0.112, -0.030), (sx * 0.083, 0.078, -0.036), r=0.012, tip=0.003))
    m.add("hair", union(locks, 0.006), (-.17, .03, -.14), (.17, .33, .21), node="head", voxel=0.0045, keep=0.3, line=2.0)
    m.add("leather", clip(offset(hf, 0.020), lambda p: np.abs(p[:, 1] - 0.176 - 0.10 * p[:, 2]) - 0.0100, 0.004), (-.14, .13, -.15), (.14, .22, .16), node="head", voxel=0.0042, line=1.4)
    for mat, r0, dz in (("metal", 0.0265, 0.0), ("glass", 0.0195, -0.007)):
        gl = [ellipsoid(V(sx * 0.034, 0.176, -0.104 + dz), (r0, r0, 0.0135), euler(14, -sx * 17, 0)) for sx in (-1, 1)]
        m.add(mat, union(gl), (-.08, .12, -.15), (.08, .22, -.06), node="head", voxel=0.0036, line=1.5 if mat == "metal" else 0.0)
    m.hands(1.10, mats={"l": "leather"})
    return m


# A trade's first outfit carries the trade's name, any other a name of its own.
TRADES = {"earth": stonewright, "earth_porter": porter, "water": tidewright, "air": galewright, "fire": emberwright}


def build(name):
    return TRADES[name]().save()


if __name__ == "__main__":
    names = sys.argv[1:] or list(TRADES)
    with ProcessPoolExecutor(min(len(names), os.cpu_count() or 1)) as pool:
        for line in pool.map(build, names):
            print(line, flush=True)
