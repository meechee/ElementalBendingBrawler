extends SwingEffect
## Bellows Combo: a burst of flame off the fist. Pointed tongues with pale
## peach-white cores, fanned forward and upward, so the flame has a shape
## from behind the fighter as well as from the side. It flickers: a new shape
## each drawing, and on the last only loose licks are left.

## Each tongue: turn to the side, lift (both radians), then length and width
## as shares of the jet's length.
const TONGUES: Array[Array] = [
	[0.0, 0.28, 1.0, 0.5],
	[0.55, 0.5, 0.72, 0.4],
	[-0.55, 0.5, 0.72, 0.4],
	[0.0, 1.0, 0.66, 0.46],
]
const HAND := Vector3(0.2, Fighter.CHEST, -0.3)

var _outer: Array[MeshInstance3D] = []
var _core: Array[MeshInstance3D] = []


func _build() -> void:
	drawings = 3
	for t: Array in TONGUES:
		var o: MeshInstance3D = flat_part(null, element.main, HAND)
		o.rotation = Vector3(t[1], t[0], 0)
		var c: MeshInstance3D = flat_part(null, element.accent, HAND)
		c.rotation = o.rotation
		# The core lies just above its tongue, on the side the camera sees.
		c.position += c.basis.y * 0.025
		_outer.append(o)
		_core.append(c)


func _show(age: float) -> void:
	var jet: float = data.reach - 0.2
	var grow: float = Stepped.along([0.85, 1.0, 0.6], age)
	for i: int in _outer.size():
		var t: Array = TONGUES[i]
		var flick: float = float(hash([i, age]) % 100) / 100.0
		var length: float = jet * float(t[2]) * grow * (0.9 + flick * 0.2)
		var width: float = jet * float(t[3]) * (1.0 if age < 2 else 0.6)
		var lean: float = (flick - 0.5) * 0.5
		_outer[i].mesh = Shapes.tongue(length, width, lean)
		_core[i].mesh = Shapes.tongue(length * 0.6, width * 0.45, lean * 0.5)
		# Last drawing: the side tongues are gone and the rest has let go of
		# the hand.
		_outer[i].visible = age < 2 or i % 3 == 0
		_core[i].visible = age < 2
		if age == 2:
			_outer[i].position = HAND + Vector3(0, 0, -jet * 0.45)
