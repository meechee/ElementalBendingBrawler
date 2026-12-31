class_name ReplayInputSource
extends InputSource
## Plays back inputs recorded by SimWorld.record_inputs. One frame per tick,
## each frame holding every fighter's five bytes in slot order.

var frames: Array[PackedByteArray] = []
var index_in_frame: int = 0
## World tick of frames[0].
var first_tick: int = 1


func _init(recorded: Array[PackedByteArray] = [], fighter_index: int = 0) -> void:
	frames = recorded
	index_in_frame = fighter_index


func sample(_fighter: Fighter, world: SimWorld) -> InputRecord:
	var i: int = world.tick - first_tick
	if i < 0 or i >= frames.size():
		return InputRecord.new()
	return InputRecord.decode(frames[i], index_in_frame * InputRecord.BYTES)
