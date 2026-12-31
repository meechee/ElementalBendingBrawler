class_name RigClip
extends RefCounted
## A piece of animation: key poses, and how each one is arrived at.
##
## A move clip is written against the move's three beats and not against
## tick numbers, so it follows the data file if the timing is retuned:
##   0.0 to 1.0  gather  (startup)
##   1.0 to 2.0  strike  (active)
##   2.0 to 3.0  settle  (recovery)
## A key at exactly 1.0 is the pose the hit lands on.
## A loop or a reaction is written in ticks instead.
##
## A clip is only the plan. RigTrack lays it out on the clock for one use of
## it, as one continuous movement that starts from wherever the body is.

enum Ease {
	FLOW, ## pass through on the way to the next: gathers, circles, footwork
	HIT,  ## gain speed all the way and stop dead on it: blows, stamps, falls
	SLOW, ## come to rest on it
	SNAP, ## leave fast, arrive early
}

## Degrees the hips can go round in a clip and still leave the legs to a run.
const WINDS: float = 180.0

var name: StringName
var beats: bool = true
var loop: bool = false
## Length in ticks, for clips written in ticks.
var length: float = 0.0
## Ticks the body takes to get from what it was doing to the first key.
var soon: float = 3.0
## The legs are the clip's own even while the fighter travels: kicks, lunges.
## Otherwise a move thrown on the run borrows the legs of the run.
var own_legs: bool = false
var keys: Array[Dictionary] = []
## Things the body sets off: {at, kind, ...}. See FighterRig.
var events: Array[Dictionary] = []
## Whether it spins, once somebody has asked. -1 before that.
var _spins: int = -1


static func move(clip_name: StringName) -> RigClip:
	var c := RigClip.new()
	c.name = clip_name
	return c


static func timed(clip_name: StringName, ticks: float, looping: bool = false) -> RigClip:
	var c := RigClip.new()
	c.name = clip_name
	c.beats = false
	c.length = ticks
	c.loop = looping
	return c


func key(at: float, pose: RigPose, ease: Ease = Ease.FLOW) -> RigClip:
	keys.append({"at": at, "pose": pose, "ease": ease})
	keys.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] < b["at"])
	return self


## The way back: by the end of the settle the body is `share` of the way to
## its stance and still moving, and the stance takes over from there. The feet
## stay where they are; RigFeet brings them home, one at a time.
func home(ready: RigPose, share: float = 0.6, at: float = 3.0) -> RigClip:
	var last: RigPose = keys[-1]["pose"]
	var back: RigPose = RigPose.mix(last, ready, share)
	for f: StringName in [&"foot_l", &"foot_r", &"step_l", &"step_r"]:
		back.set(f, last.get(f))
	# A spin comes home the short way: on to the next whole circle.
	back.turn = lerpf(last.turn, ready.turn + roundf((last.turn - ready.turn) / 360.0) * 360.0, share)
	for f: StringName in [&"hip_rot", &"look"]:
		var from: Vector3 = last.get(f)
		var to: Vector3 = ready.get(f)
		to.y += roundf((from.y - to.y) / 360.0) * 360.0
		back.set(f, from.lerp(to, share))
	back.expression = ready.expression
	return key(at, back, Ease.FLOW)


func event(at: float, kind: StringName, extra: Dictionary = {}) -> RigClip:
	var e: Dictionary = extra.duplicate()
	e["at"] = at
	e["kind"] = kind
	events.append(e)
	return self


func with_legs() -> RigClip:
	own_legs = true
	return self


## The body turns right round in it. Legs that ran on under that would have to
## be wound up like a spring, so such a clip always keeps its own.
func spins() -> bool:
	if _spins < 0:
		var least: float = INF
		var most: float = -INF
		for k: Dictionary in keys:
			var pose: RigPose = k["pose"]
			least = minf(least, pose.turn + pose.hip_rot.y)
			most = maxf(most, pose.turn + pose.hip_rot.y)
		_spins = 1 if most - least > WINDS else 0
	return _spins == 1


func within(ticks: float) -> RigClip:
	soon = ticks
	return self


## Clip time for a tick of a move with the given startup, active, recovery.
static func beat_at(tick: float, timing: Vector3i) -> float:
	var s: float = maxf(timing.x, 1.0)
	var a: float = maxf(timing.y, 1.0)
	var r: float = maxf(timing.z, 1.0)
	if tick < s:
		return tick / s
	if tick < s + a:
		return 1.0 + (tick - s) / a
	return minf(3.0, 2.0 + (tick - s - a) / r)


static func tick_of(beat: float, timing: Vector3i) -> float:
	if beat < 1.0:
		return beat * timing.x
	if beat < 2.0:
		return timing.x + (beat - 1.0) * timing.y
	return timing.x + timing.y + (beat - 2.0) * timing.z


## The pose at a moment of the clip, played on its own: for tools and tests.
func sample(at: float, timing: Vector3i = Vector3i(10, 3, 12)) -> RigPose:
	return RigTrack.lay(self, timing).pose(tick_of(at, timing) if beats else at)
