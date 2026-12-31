class_name RigClip
extends RefCounted
## A piece of animation: key drawings, and how each one is arrived at.
##
## A move clip is written against the move's three beats and not against
## tick numbers, so it follows the data file if the timing is retuned:
##   0.0 to 1.0  gather  (startup)
##   1.0 to 2.0  strike  (active)
##   2.0 to 3.0  settle  (recovery)
## A key at exactly 1.0 is the drawing the hit lands on.
## A loop or a reaction is written in ticks instead.
##
## The rig samples a clip once per drawing, so in-betweens made here are
## still held drawings. Nothing is blended at run time.

enum Ease {
	HOLD,    ## stay on the previous key, then cut to this one
	SNAP,    ## leave fast, arrive early: strikes
	SLOW,    ## ease out of the last key and into this one: gathers, settles
	LINEAR,
	DROP,    ## start slow, arrive at full speed: stamps, falls
}

var name: StringName
var beats: bool = true
var loop: bool = false
## Length in ticks, for clips written in ticks.
var length: float = 0.0
var keys: Array[Dictionary] = []
## Things the body sets off: {at, kind, ...}. See FighterRig.
var events: Array[Dictionary] = []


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


func key(at: float, pose: RigPose, ease: Ease = Ease.SLOW) -> RigClip:
	keys.append({"at": at, "pose": pose, "ease": ease})
	keys.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] < b["at"])
	return self


func event(at: float, kind: StringName, extra: Dictionary = {}) -> RigClip:
	var e: Dictionary = extra.duplicate()
	e["at"] = at
	e["kind"] = kind
	events.append(e)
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


## The drawing for a moment of the clip.
func sample(at: float) -> RigPose:
	if keys.is_empty():
		return RigPose.new()
	if loop and length > 0.0:
		at = fposmod(at, length)
	var after: int = 0
	while after < keys.size() and float(keys[after]["at"]) <= at:
		after += 1
	if after == 0:
		return keys[0]["pose"]
	if after >= keys.size():
		if not loop:
			return keys[-1]["pose"]
		return _between(keys[-1], keys[0], at, length + float(keys[0]["at"]))
	return _between(keys[after - 1], keys[after], at, float(keys[after]["at"]))


func _between(a: Dictionary, b: Dictionary, at: float, b_at: float) -> RigPose:
	var span: float = b_at - float(a["at"])
	var u: float = clampf((at - float(a["at"])) / span, 0.0, 1.0) if span > 0.0001 else 1.0
	match b["ease"]:
		Ease.HOLD:
			u = 0.0
		Ease.SNAP:
			u = 1.0 - pow(1.0 - u, 3.2)
		Ease.SLOW:
			u = u * u * (3.0 - 2.0 * u)
		Ease.DROP:
			u = u * u * u
	return RigPose.between(a["pose"], b["pose"], u)
