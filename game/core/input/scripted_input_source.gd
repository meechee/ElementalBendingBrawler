class_name ScriptedInputSource
extends InputSource
## An input source driven by code: tests, tutorials, demos. Set `held` for
## state that lasts, or queue button taps.

var held: InputRecord = InputRecord.new()
var _taps: Array[int] = []


## Press `buttons` for exactly one tick, on the next tick sampled. Several
## taps queue up one tick apart with a released tick between them.
func tap(buttons: int) -> void:
	_taps.append(buttons)
	_taps.append(0)


func sample(_fighter: Fighter, _world: SimWorld) -> InputRecord:
	var r: InputRecord = held.copy()
	if not _taps.is_empty():
		r.buttons |= _taps.pop_front()
	return r


func reset() -> void:
	_taps.clear()
