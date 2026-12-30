class_name InputSource
extends RefCounted
## Anything that can drive a fighter: a controller, a bot, a replay or the
## network. Implementations must only read the world, never change it.


func sample(_fighter: Fighter, _world: SimWorld) -> InputRecord:
	return InputRecord.new()


## Called when a round restarts so sources can drop per-round memory.
func reset() -> void:
	pass
