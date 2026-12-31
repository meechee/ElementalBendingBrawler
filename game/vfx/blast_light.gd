class_name BlastLight
extends OmniLight3D
## The light a big blow throws on the floor, the walls and the fighters round
## it: full for two drawings, then gone in steps. No shadows, and never more
## than a few at once, so it costs little. Low graphics goes without.

const DRAWINGS: int = 6
const MOST: int = 3
const STEPS: Array[float] = [1.0, 0.9, 0.55, 0.32, 0.16, 0.06]

static var _lit: Array = []

var _start: int = 0
var _full: float = 1.0


## A light for a blow of this size (0 to 1) at `at`, or null when there is
## none to be had on this graphics level.
static func make(at: Vector3, colour: Color, size: float) -> BlastLight:
	if GraphicsSettings.current != null and not GraphicsSettings.current.blast_lights:
		return null
	for i: int in range(_lit.size() - 1, -1, -1):
		if not is_instance_valid(_lit[i]) or _lit[i].is_queued_for_deletion():
			_lit.remove_at(i)
	if _lit.size() >= MOST:
		_lit.pop_front().queue_free()
	var l := BlastLight.new()
	l.position = at + Vector3(0, 0.7, 0)
	l.light_color = colour.lerp(Color.WHITE, 0.25)
	l._full = lerpf(5.0, 11.0, clampf(size, 0.0, 1.0))
	l.light_energy = l._full
	l.omni_range = lerpf(4.0, 10.0, clampf(size, 0.0, 1.0))
	l.omni_attenuation = 0.8
	l.light_specular = 0.0
	l.shadow_enabled = false
	l._start = Stepped.drawing()
	_lit.append(l)
	return l


func _process(_delta: float) -> void:
	var age: int = Stepped.drawing() - _start
	if age >= DRAWINGS:
		queue_free()
		return
	light_energy = _full * STEPS[maxi(age, 0)]
