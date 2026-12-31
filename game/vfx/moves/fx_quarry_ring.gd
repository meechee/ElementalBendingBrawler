class_name FxQuarryRing
extends DrawnFx
## One ring of Quarry Day breaking the floor: a broken circle of cracks at
## the ring's radius, dust along it, and the pillars that rise and sink. They
## come up one after the other, from the front round both sides to the back,
## a few in each frame: a ring of them at once is a frame that comes late.

var element: ElementDef
var data: MoveData
var radius: float = 3.0
var height: float = 1.2
var spots := PackedVector2Array()
var seed_value: int = 0
## Pillars and puffs that come up in one frame.
const AT_ONCE: int = 3
var _cracks: MeshInstance3D
## What has yet to come up: the angle from the front and what brings it up.
var _to_come: Array[Array] = []


func _build() -> void:
	drawings = 12
	_cracks = FxShapes.crack_node(FxShapes.crack_ring(seed_value, radius, 0.11), EarthFx.CRACK)
	_cracks.position.y = 0.025
	add_child(_cracks)
	# The first spot is the one in front.
	for i: int in spots.size():
		_to_come.append([mini(i, spots.size() - i) / maxf(spots.size(), 1.0), _pillar.bind(i)])
	var puffs: int = clampi(int(radius * 1.4), 5, 12)
	for i: int in puffs:
		_to_come.append([mini(i, puffs - i) / float(puffs) + 0.01, _puff.bind(i, puffs)])
	_to_come.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	_come_up()


func _process(delta: float) -> void:
	_come_up()
	super(delta)


func _come_up() -> void:
	for i: int in mini(AT_ONCE, _to_come.size()):
		(_to_come.pop_front()[1] as Callable).call()


func _pillar(i: int) -> void:
	var pillar: Node3D = data.effect.new()
	pillar.call(&"setup", element, data)
	pillar.call(&"rise", height * (0.85 + 0.3 * DrawnFx.rnd(seed_value, i + 40)), 7)
	# It stands in world space, so it is put beside this node.
	get_parent().add_child(pillar)
	pillar.global_position = Vector3(spots[i].x, 0.0, spots[i].y)
	pillar.rotation.y = DrawnFx.rnd(seed_value, i) * TAU


func _puff(i: int, of: int) -> void:
	# From the front, too: the rules turn the first spot that way.
	var front: float = atan2(spots[0].y - global_position.z, spots[0].x - global_position.x) if not spots.is_empty() else 0.0
	var a: float = front + TAU * i / of
	var dust: FxDust = FxDust.make(0.6, seed_value + i)
	dust.position = Vector3(cos(a), 0, sin(a)) * radius
	add_child(dust)


func _draw_age(age: float) -> void:
	_cracks.set_instance_shader_parameter(&"open", Stepped.along([1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.85, 0.7, 0.5, 0.35, 0.2, 0.0], age))
