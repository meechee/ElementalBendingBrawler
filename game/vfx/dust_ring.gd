class_name DustRing
extends Node3D
## The dust a stamp, a dash or a fall throws off the floor, painted: billows
## that roll out and thin over a few dry strokes along the ground. `colour`
## is the ground it came off; dust is paler than that.

const PALE := Color(0.96, 0.93, 0.83)

var _dust: FxDust


static func make(at: Vector3, size: float, colour: Color) -> DustRing:
	var d := DustRing.new()
	d.position = Vector3(at.x, 0.0, at.z)
	# Drawn in the ground's own colour it would read as a stain, not as
	# something in the air.
	var main: Color = colour.lerp(PALE, 0.55)
	main.a = 1.0
	var tones: Array[Color] = [main, main.lerp(PALE, 0.65), Color.from_hsv(main.h, minf(1.0, main.s * 1.15 + 0.03), main.v * 0.88)]
	d._dust = FxDust.make(size * 0.66, int(absf(at.x) * 131.0 + absf(at.z) * 71.0 + size * 17.0), tones)
	d.add_child(d._dust)
	return d


func _process(_delta: float) -> void:
	if not is_instance_valid(_dust):
		queue_free()
