class_name Shown
extends RefCounted
## A number the rules change once a tick, as it is at the moment a frame is
## shown: part of the way from what it was to what it is. Ask once a frame.

var _was: float = 0.0
var _is: float = 0.0
var _tick: int = -1


func at(value: float) -> float:
	var now: int = Stepped.tick()
	if now != _tick:
		_was = _is if _tick >= 0 and now > _tick else value
		_tick = now
	_is = value
	return lerpf(_was, _is, Stepped.part())
