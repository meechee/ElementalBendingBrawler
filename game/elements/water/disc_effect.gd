extends Node3D
## Skipping Stones: a flat disc of frosted water, spinning, with the blue
## showing through the middle and two fine lines curling off behind it.

var _disc: MeshInstance3D
var _rim: MeshInstance3D
var _lines: MeshInstance3D
var _radius: float = 0.4
var _picture: int = -1


func setup(_def: ElementDef, data: MoveData) -> void:
	_radius = data.radius
	_disc = WaterFx.body(4, 0.0)
	# A lens: rings from the middle of the top round to the middle below.
	var rows: Array[PackedVector3Array] = []
	for ring: Vector2 in [Vector2(0.02, 0.13), Vector2(0.55, 0.12), Vector2(0.86, 0.075), Vector2(1.0, 0.0), Vector2(0.86, -0.075), Vector2(0.02, -0.12)]:
		var row := PackedVector3Array()
		for i: int in 21:
			var a: float = TAU * i / 20
			row.append(Vector3(cos(a) * ring.x, ring.y, sin(a) * ring.x) * _radius)
		rows.append(row)
	_disc.mesh = Bodies.sheet(rows, PackedFloat32Array([0.30, 0.10, 0.45, 0.9, 0.2, 0.0]))
	add_child(_disc)
	_rim = Paint.node(Paint.many([
		{"points": Paint.arc(_radius * 0.62, 20, 130), "width": 0.07, "shape": Vector3(0.2, 1.0, 0.0)},
		{"points": Paint.arc(_radius * 0.62, 200, 130), "width": 0.07, "shape": Vector3(0.2, 1.0, 0.0)},
	] as Array[Dictionary]), Paint.stroke([WaterFx.FOAM, Color.WHITE, Color("b9d6f6")] as Array[Color], 3, {&"lie_flat": 1.0, &"ragged": 0.3}))
	_rim.position.y = _radius * 0.15
	_disc.add_child(_rim)
	var strokes: Array[Dictionary] = []
	for side: float in [-1.0, 1.0]:
		strokes.append({"points": PackedVector3Array([Vector3(side * _radius * 0.95, 0, 0.05), Vector3(side * _radius * 1.10, 0.03, 0.75),
			Vector3(side * _radius * 0.45, -0.02, 1.7)]), "width": 0.10, "shape": Vector3(0.6, 1.0, 0.0)})
	strokes.append({"points": PackedVector3Array([Vector3(0, 0.02, 0.3), Vector3(0.05, 0.0, 1.0), Vector3(-0.05, 0, 1.5)]), "width": 0.16, "shape": Vector3(0.5, 1.0, 0.0)})
	_lines = Paint.node(Paint.many(strokes), Paint.stroke(WaterFx.SPRAY, 7, {&"dry_from": 0.4, &"ragged": 0.4, &"bristles": 4.0}))
	add_child(_lines)


func _process(_delta: float) -> void:
	if Stepped.picture() == _picture:
		return
	_picture = Stepped.picture()
	_disc.rotation = Vector3(0.10 * sin(_picture * 1.1), _picture * 0.85, 0.12 * cos(_picture * 0.9))
	(_lines.material_override as ShaderMaterial).set_shader_parameter(&"seed", float(_picture % 23))
