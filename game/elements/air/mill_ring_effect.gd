extends SwingEffect
## Mill Turn: a ring of wind that opens out to the move's full reach, with
## arches of wind standing round it and turning with it. Sunny yellow and
## cream, every shape carried on a lavender edge.

const ARCHES: int = 6
const EDGE: float = 0.05

var _rings: Array[MeshInstance3D] = []
var _inner: Array[MeshInstance3D] = []
var _arches: Array[Node3D] = []


func _build() -> void:
	drawings = 3
	# Rings are built at radius 1 and scaled out. A faint ring on the floor
	# under the main one gives its height away.
	_rings.append(flat_part(Shapes.ring(0.86, 1.0, 40), Color(element.shadow, 0.45), Vector3(0, 0.04, 0)))
	_rings.append(flat_part(Shapes.ring(0.84, 1.02, 40), element.shadow, Vector3(0, 0.9, 0)))
	_rings.append(flat_part(Shapes.ring(0.87, 0.99, 40), element.main, Vector3(0, 0.915, 0)))
	_inner.append(flat_part(Shapes.ring(0.6, 0.71, 36), element.shadow, Vector3(0, 0.8, 0)))
	_inner.append(flat_part(Shapes.ring(0.625, 0.685, 36), element.accent, Vector3(0, 0.815, 0)))
	for i: int in ARCHES:
		var arch := Node3D.new()
		add_child(arch)
		var edge: MeshInstance3D = flat_part(Shapes.crescent(0.55, 0.22 + EDGE * 2.0, 176.0), element.shadow)
		var fill: MeshInstance3D = flat_part(Shapes.crescent(0.55, 0.22, 170.0),
			element.accent if i % 2 == 0 else element.main, Vector3(0, 0.015, 0))
		for part: MeshInstance3D in [edge, fill]:
			remove_child(part)
			arch.add_child(part)
		_arches.append(arch)


func _show(age: float) -> void:
	var r: float = data.reach * Stepped.along([0.45, 0.8, 1.0], age)
	for ring: MeshInstance3D in _rings:
		ring.scale = Vector3(r, 1, r)
	for ring: MeshInstance3D in _inner:
		ring.scale = Vector3(r, 1, r)
		ring.visible = age < 2
	for i: int in ARCHES:
		# Each arch stands on the ring, facing outward, and the set turns a
		# step with every drawing.
		var a: float = TAU * i / ARCHES + age * 0.55
		var arch: Node3D = _arches[i]
		arch.position = Vector3(sin(a), 0, -cos(a)) * r * 0.93 + Vector3(0, 0.2, 0)
		arch.rotation = Vector3(1.25, -a, 0.35)
		arch.scale = Vector3.ONE * (0.8 + age * 0.35)
		arch.visible = age < 2 or i % 2 == 0
