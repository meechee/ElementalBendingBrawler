class_name FxSwell
extends Node3D
## Ground Swell: the paving lifts under the sliding Stonewright and drops
## back behind. Each drawing of the slide leaves a row of tilted slabs that
## settle over the next three drawings.

var rig: FighterRig
var _last: int = -1
var _rows: int = 0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(_delta: float) -> void:
	if rig == null or not is_instance_valid(rig) or rig.fighter == null:
		queue_free()
		return
	var f: Fighter = rig.fighter
	var sliding: bool = f.status == Fighter.Status.MOVE and f.current_slot == Sim.SLOT_MOBILITY
	if not sliding and get_child_count() == 0:
		queue_free()
		return
	var d: int = Stepped.tick() / Sim.POSE_TICKS
	if sliding and d != _last and _rows < 6:
		_last = d
		_rows += 1
		var flat := Vector2(f.vel.x, f.vel.z)
		var dir: Vector2 = flat.normalized() if flat.length() > 0.5 else f.facing
		var row := Row.new()
		row.element = f.element
		row.seed_value = d * 17 + f.slot
		row.position = Vector3(f.pos.x, 0, f.pos.z) - Vector3(dir.x, 0, dir.y) * 0.35
		row.rotation.y = atan2(-dir.x, -dir.y)
		add_child(row)


## One row of lifted paving.
class Row extends DrawnFx:
	var element: ElementDef
	var seed_value: int = 0
	var _slabs: Array[Node3D] = []

	func _build() -> void:
		drawings = 4
		for i: int in 3:
			var slab: Node3D = EarthFx.block(Vector3(0.42, 0.12, 0.5), seed_value + i, 0.06 * i)
			slab.position = Vector3((i - 1) * 0.46, 0, 0)
			add_child(slab)
			_slabs.append(slab)
		add_child(FxDust.make(0.6, seed_value))

	func _draw_age(age: float) -> void:
		for i: int in _slabs.size():
			var lift: float = Stepped.along([0.0, 0.20, 0.09, -0.03, -0.13], age) * (1.0 if i == 1 else 0.7)
			_slabs[i].position.y = lift
			_slabs[i].rotation = Vector3(Stepped.along([-0.2, -0.5, -0.2, 0.0, 0.0], age), 0, (i - 1) * Stepped.along([-0.1, -0.35, -0.14, 0.0, 0.0], age))
