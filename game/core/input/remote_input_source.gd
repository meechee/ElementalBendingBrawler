class_name RemoteInputSource
extends InputSource
## Inputs that arrive from somewhere else, keyed by tick. If a tick's input
## has not arrived, the last known one is repeated, which is the usual first
## guess for prediction. The lobby lane builds real netcode on top of this.

const KEEP_TICKS: int = 240

var _by_tick: Dictionary[int, InputRecord] = {}
var _last: InputRecord = InputRecord.new()
var _last_tick: int = -1


func push(tick: int, record: InputRecord) -> void:
	_by_tick[tick] = record
	if tick > _last_tick:
		_last_tick = tick
		_last = record


func has_tick(tick: int) -> bool:
	return _by_tick.has(tick)


func sample(_fighter: Fighter, world: SimWorld) -> InputRecord:
	var tick: int = world.tick
	_by_tick.erase(tick - KEEP_TICKS)
	if _by_tick.has(tick):
		return _by_tick[tick]
	# Hold direction and guard, but never invent a new button press.
	var guess: InputRecord = _last.copy()
	guess.buttons &= InputRecord.GUARD
	return guess


func reset() -> void:
	_by_tick.clear()
	_last = InputRecord.new()
	_last_tick = -1
