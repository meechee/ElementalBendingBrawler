class_name Traced
extends RefCounted
## The way something has gone, for a trail behind it. It is marked once a
## frame where the thing is shown; how long a trail is and how many points it
## has do not depend on how many frames there were, and both of its ends glide.

var _at := PackedVector3Array()
## When it was at each of them (see Stepped.moment()).
var _when := PackedFloat64Array()


## The rules have it here on this tick. Nothing is drawn there until the frame
## gets to it.
func put(at: Vector3) -> void:
	if Stepped.tick_override >= 0:
		# Driven by hand, things are already set where they are shown.
		mark(at)
		return
	var now: float = Stepped.tick()
	if _when.is_empty() or now > _when[-1]:
		_at.append(at)
		_when.append(now)


## It is shown here now. Marks are a tick apart, and the last one moves with it.
func mark(at: Vector3) -> void:
	var now: float = Stepped.moment()
	var n: int = _at.size()
	if n >= 2 and now - _when[n - 2] < 1.0 or n > 0 and now <= _when[n - 1]:
		_at[n - 1] = at
		_when[n - 1] = maxf(now, _when[n - 1])
		return
	_at.append(at)
	_when.append(now)


## Forget what is further back than so many ticks.
func keep(ticks: float) -> void:
	var from: float = Stepped.moment() - ticks
	while _when.size() > 2 and _when[1] <= from:
		_at.remove_at(0)
		_when.remove_at(0)


func is_empty() -> bool:
	return _at.is_empty()


## Where it is in the frame that is being shown.
func seen() -> Vector3:
	return points(0.0, 2)[1]


## Ticks from the first mark to now.
func lasted() -> float:
	return Stepped.moment() - _when[0] if not _when.is_empty() else 0.0


## `count` places evenly spread over the last so many ticks, the oldest first.
## It is shorter while it has not been going for that long.
func points(ticks: float, count: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n: int = _at.size()
	if n == 0:
		return out
	var to: float = clampf(Stepped.moment(), _when[0], _when[n - 1])
	var from: float = clampf(Stepped.moment() - ticks, _when[0], to)
	var k: int = 1
	for i: int in count:
		var t: float = lerpf(from, to, float(i) / (count - 1))
		while k < n - 1 and _when[k] < t:
			k += 1
		out.append(_at[0] if n == 1 else _at[k - 1].lerp(_at[k], clampf(inverse_lerp(_when[k - 1], _when[k], t), 0.0, 1.0)))
	return out
