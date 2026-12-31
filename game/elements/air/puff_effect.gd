extends SwingEffect
## Threading Palms: a puff of air off an open palm. Three arches of wind,
## each wider than the last, standing up in front of the hand and leaning
## away. Sunny yellow and cream, each with the lavender edge that keeps air
## readable against the pale floor.

const ARCHES: int = 3
## Lavender showing on each side of an arch, in metres.
const EDGE: float = 0.05
## How far the arches lean back from flat: nearly upright.
const TILT: float = 1.15

var _arches: Array[Node3D] = []


func _build() -> void:
	drawings = 3
	for i: int in ARCHES:
		var radius: float = 0.34 + i * 0.2
		var thick: float = 0.2 - i * 0.03
		var arch := Node3D.new()
		arch.rotation.x = TILT
		add_child(arch)
		var edge: MeshInstance3D = flat_part(Shapes.crescent(radius, thick + EDGE * 2.0, 206.0 - i * 14.0),
			element.shadow)
		var fill: MeshInstance3D = flat_part(Shapes.crescent(radius, thick, 200.0 - i * 14.0),
			element.accent if i == 1 else element.main, Vector3(0, 0.015, 0))
		for part: MeshInstance3D in [edge, fill]:
			remove_child(part)
			arch.add_child(part)
		_arches.append(arch)


func _show(age: float) -> void:
	for i: int in ARCHES:
		var arch: Node3D = _arches[i]
		# They leave the hand one after another and open as they go.
		arch.visible = i <= age + 1 and i >= age - 1
		arch.scale = Vector3.ONE * (1.0 + age * 0.22)
		arch.position = Vector3(0.12, Fighter.CHEST - 0.25, -0.5 - i * 0.48 - age * 0.28)
		arch.rotation.z = (0.2 if i % 2 == 0 else -0.2) * (age + 1)
