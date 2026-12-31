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
	_cracks = flat(null, EarthFx.CRACK, Vector3(0, 0.025, 0))
	# The pillars stand in world space, so they are added beside this node.
	for i: int in spots.size():
		var pillar: Node3D = data.effect.new()
		pillar.call(&"setup", element, data)
		get_parent().add_child(pillar)
		pillar.global_position = Vector3(spots[i].x, 0.0, spots[i].y)
		pillar.rotation.y = DrawnFx.rnd(seed_value, i) * TAU
		pillar.call(&"rise", height * (0.85 + 0.3 * DrawnFx.rnd(seed_value, i + 40)), 7)
	var puffs: int = clampi(int(radius * 1.4), 5, 12)
	for i: int in puffs:
		var a: float = TAU * i / puffs
		var dust: FxDust = FxDust.make(0.6, seed_value + i)
		dust.position = Vector3(cos(a), 0, sin(a)) * radius
		add_child(dust)


func _draw_age(age: float) -> void:
	if age > 1.6 and age < 6.0:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count: int = clampi(int(radius * 5.0), 12, 44)
	var width: float = 0.11 * (Stepped.along([1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.85, 0.7, 0.5, 0.35, 0.2], age))
	for i: int in count:
		var a: float = TAU * (i + rnd(seed_value, i) * 0.6) / count
		var from: Vector2 = Vector2(cos(a), sin(a)) * (radius - 0.5)
		# Each stroke runs outward through the ring, a little askew.
		FxShapes._stroke(st, from, a + (rnd(seed_value, i + 60) - 0.5) * 1.2, (0.7 + 0.8 * rnd(seed_value, i + 20)) * minf(1.0, 0.5 + age * 0.5), width, seed_value + i, 1)
	st.generate_normals()
	_cracks.mesh = st.commit()
