class_name FxQuarryRing
extends DrawnFx
## One ring of Quarry Day breaking the floor: a broken circle of cracks at
## the ring's radius, dust along it, and the pillars that rise and sink.

var element: ElementDef
var data: MoveData
var radius: float = 3.0
var height: float = 1.2
var spots := PackedVector2Array()
var seed_value: int = 0
var _cracks: MeshInstance3D


func _build() -> void:
	drawings = 12
	_cracks = FxShapes.crack_node(FxShapes.crack_ring(seed_value, radius, 0.11), EarthFx.CRACK)
	_cracks.position.y = 0.025
	add_child(_cracks)
	# The pillars stand in world space, so they are added beside this node.
	for i: int in spots.size():
		var pillar: Node3D = data.effect.new()
		pillar.call(&"setup", element, data)
		pillar.call(&"rise", height * (0.85 + 0.3 * DrawnFx.rnd(seed_value, i + 40)), 7)
		get_parent().add_child(pillar)
		pillar.global_position = Vector3(spots[i].x, 0.0, spots[i].y)
		pillar.rotation.y = DrawnFx.rnd(seed_value, i) * TAU
	var puffs: int = clampi(int(radius * 1.4), 5, 12)
	for i: int in puffs:
		var a: float = TAU * i / puffs
		var dust: FxDust = FxDust.make(0.6, seed_value + i)
		dust.position = Vector3(cos(a), 0, sin(a)) * radius
		add_child(dust)


func _draw_age(age: float) -> void:
	_cracks.set_instance_shader_parameter(&"open", Stepped.along([1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.85, 0.7, 0.5, 0.35, 0.2], age))
