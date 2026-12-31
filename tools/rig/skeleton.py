"""From the 52 joints a rigged model arrives with to the ones the game moves:
the 21 of RigSolver, the fingers, and helpers that keep a bent limb round.

A helper stands between a joint and the one before it. Where a surface would
be shared half and half between two bones, and so be pinched flat as they
fold, it hangs from the helper instead, which RigBody turns half of the way.
"""
import numpy as np

from surface import unit

CORE = ["hips", "spine", "chest", "neck", "head",
        "clav_l", "arm_l", "fore_l", "hand_l", "thigh_l", "shin_l", "foot_l", "toe_l",
        "clav_r", "arm_r", "fore_r", "hand_r", "thigh_r", "shin_r", "foot_r", "toe_r"]
PARENT = {"spine": "hips", "chest": "spine", "neck": "chest", "head": "neck"}
for _s in "lr":
    PARENT.update({"clav_" + _s: "chest", "arm_" + _s: "clav_" + _s, "fore_" + _s: "arm_" + _s, "hand_" + _s: "fore_" + _s,
                   "thigh_" + _s: "hips", "shin_" + _s: "thigh_" + _s, "foot_" + _s: "shin_" + _s, "toe_" + _s: "foot_" + _s})
FINGERS = ["thumb", "index", "middle", "ring", "pinky"]
MIDDLE = {"Hips": "hips", "Spine": "spine", "Spine2": "chest", "Neck": "neck", "Head": "head"}
LIMB = {"Shoulder": "clav", "Arm": "arm", "ForeArm": "fore", "Hand": "hand", "UpLeg": "thigh", "Leg": "shin", "Foot": "foot", "ToeBase": "toe"}


def our_name(name):
    if name in MIDDLE:
        return MIDDLE[name]
    for long, s in (("Left", "_l"), ("Right", "_r")):
        if name.startswith(long):
            rest = name[len(long):]
            if rest in LIMB:
                return LIMB[rest] + s
            for f in FINGERS:
                if rest.startswith("Hand" + f.capitalize()):
                    return f + rest[-1] + s
    return None


class Skeleton:
    def __init__(self, glb, at):
        """`at` are the points in our space: forward is -z and left is -x."""
        self.at = {}
        self.names, self.parent = [], []
        there = {our_name(n): i for i, n in enumerate(glb.names)}
        for n in CORE:
            self._bone(n, PARENT.get(n, ""), glb.joints[there[n]] * [-1, 1, -1])
        w = {n: glb.weights[:, i].copy() for n, i in there.items() if n}
        # Three bones bend our trunk where the model has four.
        for n, i in ((n, i) for i, n in enumerate(glb.names) if n == "Spine1"):
            w["spine"] += glb.weights[:, i] * 0.5
            w["chest"] += glb.weights[:, i] * 0.5
        for i, n in enumerate(glb.names):
            if our_name(n) is None and n != "Spine1":
                print("  joint nobody uses:", n, glb.weights[:, i].sum().round(1))
        self.w = w
        self.turn = {}
        self.fingers, self.helpers = [], []
        for s, side in (("l", -1.0), ("r", 1.0)):
            self._hand(s, side, at, glb, there)
            self._foot(s)
        for s in "lr":
            self._limb_helpers(s, at)
        self._floor_of(at)

    def _bone(self, name, parent, where):
        self.names.append(name)
        self.parent.append(parent)
        self.at[name] = np.asarray(where, float)

    # ---- hands -------------------------------------------------------------
    def _hand(self, s, side, at, glb, there):
        hand = self.at["hand_" + s]
        base, line, tip = {}, {}, {}
        for f in FINGERS:
            cols = [there["%s%d_%s" % (f, k, s)] for k in (1, 2, 3)]
            rig = glb.joints[cols] * [-1, 1, -1]
            own = glb.weights[:, cols].sum(1)
            # The joints come on a coarse grid. The finger itself says better
            # where its middle runs.
            p = at[own > 0.6]
            mid = p.mean(0)
            axis = np.linalg.svd(p - mid, full_matrices=False)[2][0]
            axis = axis if axis @ (rig[2] - rig[0]) > 0 else -axis
            far = (p - mid) @ axis
            end = np.percentile(far, 99.5)
            spots = []
            for k in range(3):
                h = (rig[k] - mid) @ axis
                ring = p[np.abs(far - max(h, far.min() + 0.004)) < 0.006]
                off = (ring.mean(0) - mid) if len(ring) > 8 else axis * h
                off = off - axis * (off @ axis)
                spots.append(mid + axis * h + off * (0.9 if h > far.min() else 0.6))
            base[f], line[f], tip[f] = spots, unit(spots[2] - spots[0]), mid + axis * end
        knuckles = np.array([base[f][0] for f in FINGERS[1:]])
        fingers = unit(np.mean([line[f] for f in FINGERS[1:]], 0) + unit(knuckles.mean(0) - hand))
        across = knuckles[3] - knuckles[0]
        # The palm is the side the thumb leans to.
        lean = tip["thumb"] - (hand + knuckles.mean(0)) / 2
        palm = unit(np.cross(across, fingers))
        palm = palm if palm @ lean > 0 else -palm
        y = -fingers
        z = -palm
        self.turn["hand_" + s] = np.stack([np.cross(y, z), y, z], 1)
        inward = unit(across - fingers * (across @ fingers))
        # Turning about this axis carries a finger towards the thumb.
        fan = palm if s == "l" else -palm
        for i, f in enumerate(FINGERS):
            d = [unit(base[f][1] - base[f][0]), unit(base[f][2] - base[f][1]), unit(tip[f] - base[f][2])]
            to = palm if f != "thumb" else unit(palm * 0.62 + inward * 0.78)
            curl = unit(np.cross(line[f], to - line[f] * (to @ line[f])))
            flat = unit(line[f] - palm * (line[f] @ palm))
            fanned = np.degrees(np.arctan2(np.cross(fingers, flat) @ fan, fingers @ flat))
            for k in range(3):
                name = "%s%d_%s" % (f, k + 1, s)
                self._bone(name, "hand_" + s if k == 0 else "%s%d_%s" % (f, k, s), base[f][k])
                # The first joint of the thumb is measured from where it rests.
                was = d[k - 1] if k > 0 else (fingers if f != "thumb" else d[0])
                bent = np.degrees(np.arctan2(np.cross(was, d[k]) @ curl, was @ d[k]))
                self.fingers.append({"bone": name, "hand": "hand_" + s, "finger": i, "joint": k, "curl": curl, "fan": fan,
                                     "rest": float(bent), "fanned": float(fanned if f != "thumb" else 0.0)})

    def _foot(self, s):
        d = self.at["toe_" + s] - self.at["foot_" + s]
        yaw = np.arctan2(-d[0], -d[2])
        c, n = np.cos(yaw), np.sin(yaw)
        self.turn["foot_" + s] = self.turn["toe_" + s] = np.array([[c, 0, n], [0, 1, 0], [-n, 0, c]])

    def _floor_of(self, at):
        self.at["toe_l"][1] = self.at["toe_r"][1] = max(self.at["toe_l"][1], 0.022)

    # ---- helpers -----------------------------------------------------------
    def _helper(self, name, a, b, kind, share, where):
        self._bone(name, b if kind == "twist_back" else a, where)
        self.helpers.append({"bone": name, "a": a, "b": b, "kind": kind, "share": share})
        self.w[name] = np.zeros(len(next(iter(self.w.values()))))

    def _halve(self, name, above, below):
        """Move what two bones share half and half to the helper between."""
        w = self.w
        up = sum(w[n] for n in above)
        m = np.minimum(up, w[below])
        for n in above:
            w[n] -= m * w[n] / np.maximum(up, 1e-9)
        w[below] -= m
        w[name] += 2 * m

    def _limb_helpers(self, s, at):
        a, w = self.at, self.w
        arm, fore, hand = a["arm_" + s], a["fore_" + s], a["hand_" + s]
        thigh, shin = a["thigh_" + s], a["shin_" + s]
        # Elbow and knee fold; shoulder, hip and wrist swing and twist.
        self._helper("elbow_" + s, "arm_" + s, "fore_" + s, "half", 0.5, fore)
        self._halve("elbow_" + s, ["arm_" + s], "fore_" + s)
        self._helper("knee_" + s, "thigh_" + s, "shin_" + s, "half", 0.5, shin)
        self._halve("knee_" + s, ["thigh_" + s], "shin_" + s)
        self._helper("shoulder_" + s, "clav_" + s, "arm_" + s, "swing", 0.5, arm)
        self._halve("shoulder_" + s, ["clav_" + s, "chest"], "arm_" + s)
        self._helper("groin_" + s, "hips", "thigh_" + s, "swing", 0.5, thigh)
        self._halve("groin_" + s, ["hips"], "thigh_" + s)
        # The top of a limb does not twist with the bottom of it.
        for top, joint, end, root in (("upper", "arm", fore, arm), ("ham", "thigh", shin, thigh)):
            name = "%s_%s" % (top, s)
            self._helper(name, "clav_" + s if joint == "arm" else "hips", "%s_%s" % (joint, s), "swing", 1.0, root)
            along = unit(end - root)
            t = np.clip(((at - root) @ along) / np.linalg.norm(end - root), 0, 1)
            held = np.clip(1.0 - (t - 0.15) / 0.60, 0, 1)
            m = w["%s_%s" % (joint, s)] * held
            w[name] += m
            w["%s_%s" % (joint, s)] -= m
        # The forearm turns with the hand, more and more towards the wrist.
        along = unit(hand - fore)
        t = np.clip(((at - fore) @ along) / np.linalg.norm(hand - fore), 0, 1)
        own = w["fore_" + s].copy()
        w["fore_" + s] = np.zeros_like(own)
        stops = [(0.0, "fore_" + s), (0.5, "pronate_" + s), (1.0, "wrist_" + s)]
        self._helper("pronate_" + s, "fore_" + s, "hand_" + s, "twist", 0.45, fore)
        self._helper("wrist_" + s, "fore_" + s, "hand_" + s, "twist", 0.90, hand)
        u = np.clip((t - 0.06) / 0.88, 0, 1)
        for (t0, n0), (t1, n1) in zip(stops, stops[1:]):
            on = (u >= t0) & (u <= t1) if t1 == 1.0 else (u >= t0) & (u < t1)
            f = (u[on] - t0) / (t1 - t0)
            w[n0][on] += own[on] * (1 - f)
            w[n1][on] += own[on] * f

    # ---- result ------------------------------------------------------------
    def table(self, most=4):
        """(bone numbers, weights) with at most `most` bones a point."""
        full = np.stack([self.w.get(n, np.zeros(len(self.w["hips"]))) for n in self.names], 1)
        full = np.maximum(full, 0)
        full /= np.maximum(full.sum(1, keepdims=True), 1e-9)
        idx = np.argsort(-full, axis=1)[:, :most]
        val = np.take_along_axis(full, idx, 1)
        lost = 1 - val.sum(1)
        val /= val.sum(1, keepdims=True)
        return idx, val, full, lost
