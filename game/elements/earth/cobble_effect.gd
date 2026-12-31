extends Node3D
## The Stonewright's light attack: a fist-sized cobble, popped up by a heel
## tap and sent a short way. Chunky facets, like everything the trade makes.

var _body: Node3D


func setup(def: ElementDef, data: MoveData) -> void:
	_body = Node3D.new()
	add_child(_body)
	var size: float = data.radius * 1.5
	var seed_value: int = randi()
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.rock(size, seed_value, Vector3(1, 0.85, 1.1), 0.34)
	mi.material_override = Toon.material(def.main.lerp(Color(0.62, 0.55, 0.47), 0.55),
		def.shadow.lerp(Color(0.35, 0.3, 0.38), 0.4), 0.0)
	_body.add_child(mi)
	_body.add_child(Shapes.hull_instance(
		Shapes.rock_hull(size, seed_value, Vector3(1, 0.85, 1.1), 0.34), Toon.line_of(def.shadow), Toon.LINE_FINE))
	# Two straight grit streaks behind it, in the trade's accent.
	for side: float in [-1.0, 1.0]:
		var streak := MeshInstance3D.new()
		streak.mesh = Shapes.tongue(size * 3.2, size * 0.5)
		streak.material_override = Toon.flat(Color(def.accent, 0.8))
		streak.position = Vector3(side * size * 0.7, 0, size * 0.6)
		streak.rotation.y = PI
		streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(streak)


func _process(_delta: float) -> void:
	_body.rotation = Vector3(Stepped.drawing() * 1.1, Stepped.drawing() * 0.5, 0)
