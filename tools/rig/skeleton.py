"""The bones the game moves: the 21 joints of RigSolver, the fingers, and
helpers that keep a bent limb round.

A helper stands between a joint and the one before it. Where a surface would
be shared half and half between two bones, and so be pinched flat as they
fold, it hangs from the helper instead, which RigBody turns half of the way.
"""
import numpy as np

from skin import FINGERS
from surface import unit

CORE = ["hips", "spine", "chest", "neck", "head",
        "clav_l", "arm_l", "fore_l", "hand_l", "thigh_l", "shin_l", "foot_l", "toe_l",
        "clav_r", "arm_r", "fore_r", "hand_r", "thigh_r", "shin_r", "foot_r", "toe_r"]
PARENT = {"spine": "hips", "chest": "spine", "neck": "chest", "head": "neck"}
for _s in "lr":
    PARENT.update({"clav_" + _s: "chest", "arm_" + _s: "clav_" + _s, "fore_" + _s: "arm_" + _s, "hand_" + _s: "fore_" + _s,
                   "thigh_" + _s: "hips", "shin_" + _s: "thigh_" + _s, "foot_" + _s: "shin_" + _s, "toe_" + _s: "foot_" + _s})


class Skeleton:
    def __init__(self, body):
        """`body` is a skin.Body: joints that were found, and weights."""
        self.at, self.w = {}, body.w
        self.names, self.parent = [], []
        for n in CORE:
            self._bone(n, PARENT.get(n, ""), body.at[n])
        self.turn = {}
        self.fingers, self.helpers, self.chains = [], [], []
        for s in "lr":
            self._hand(s, body.fingers[s])
            self._foot(s)
        for s in "lr":
            self._limb_helpers(s, body.p)

    def _bone(self, name, parent, where):
        self.names.append(name)
        self.parent.append(parent)
        self.at[name] = np.asarray(where, float)

    # ---- hands -------------------------------------------------------------
    def _hand(self, s, spots):
        hand = self.at["hand_" + s]
        base = {f: spots[f][:3] for f in FINGERS}
        tip = {f: spots[f][3] for f in FINGERS}
        line = {f: unit(spots[f][2] - spots[f][0]) for f in FINGERS}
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
                was = d[k - 1] if k > 0 else fingers
                bent = np.degrees(np.arctan2(np.cross(was, d[k]) @ curl, was @ d[k]))
                self.fingers.append({"bone": name, "hand": "hand_" + s, "finger": i, "joint": k, "curl": curl, "fan": fan, "along": d[k],
                                     "rest": float(bent), "fanned": float(fanned)})

    def _foot(self, s):
        d = self.at["toe_" + s] - self.at["foot_" + s]
        yaw = np.arctan2(-d[0], -d[2])
        c, n = np.cos(yaw), np.sin(yaw)
        self.turn["foot_" + s] = self.turn["toe_" + s] = np.array([[c, 0, n], [0, 1, 0], [-n, 0, c]])

    # ---- helpers -----------------------------------------------------------
    def _helper(self, name, a, b, kind, share, where):
        self._bone(name, b if kind == "twist_back" else a, where)
        self.helpers.append({"bone": name, "a": a, "b": b, "kind": kind, "share": share})
        self.w[name] = np.zeros(len(next(iter(self.w.values()))))

    def _halve(self, name, above, below, at=None, inside=None):
        """Move what two bones share half and half to the helper between.
        `inside` is the way the hollow of a hinge faces: there the skin is
        meant to fold in, and a helper would push it out."""
        w = self.w
        up = sum(w[n] for n in above)
        m = np.minimum(up, w[below])
        if inside is not None:
            along = unit(self.at[self._next(below)] - self.at[above[0]])
            off = at - self.at[name]
            off = unit(off - along * (off @ along)[:, None])
            m = m * (1.0 - 0.9 * np.clip(off @ np.asarray(inside, float) * 1.5 - 0.1, 0, 1))
        for n in above:
            w[n] -= m * w[n] / np.maximum(up, 1e-9)
        w[below] -= m
        w[name] += 2 * m

    @staticmethod
    def _next(bone):
        """The joint at the far end of a forearm or a shin."""
        return bone.replace("fore_", "hand_").replace("shin_", "foot_")

    def _limb_helpers(self, s, at):
        a, w = self.at, self.w
        arm, fore, hand = a["arm_" + s], a["fore_" + s], a["hand_" + s]
        thigh, shin = a["thigh_" + s], a["shin_" + s]
        # Elbow and knee fold; shoulder, hip and wrist swing and twist.
        self._helper("elbow_" + s, "arm_" + s, "fore_" + s, "half", 0.5, fore)
        self._halve("elbow_" + s, ["arm_" + s], "fore_" + s, at, [0, 0, -1])
        self._helper("knee_" + s, "thigh_" + s, "shin_" + s, "half", 0.5, shin)
        self._halve("knee_" + s, ["thigh_" + s], "shin_" + s, at, [0, 0, 1])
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

    # ---- cloth and hair ----------------------------------------------------
    def strand(self, name, parent, points, radius, stiff, beside="", slide=(0, 0, 0)):
        """A row of bones that swings: one at every point but the last, which
        is where the strand ends. `beside` names the strand of the same cloth
        next to it, so that the two keep their distance, and `slide` is the
        way it slips off a leg that lifts it."""
        for k, p in enumerate(points[:-1]):
            self._bone("%s%d" % (name, k), parent if k == 0 else "%s%d" % (name, k - 1), p)
        self.chains.append({"name": name, "count": len(points) - 1, "tip": [round(float(x), 5) for x in points[-1]],
                            "radius": radius, "stiff": stiff, "beside": beside, "slide": [round(float(x), 4) for x in slide]})

    # ---- result ------------------------------------------------------------
    def table(self):
        """How much every point follows every bone, one column a bone."""
        full = np.stack([self.w.get(n, np.zeros(len(self.w["hips"]))) for n in self.names], 1)
        full = np.maximum(full, 0)
        return full / np.maximum(full.sum(1, keepdims=True), 1e-9)
