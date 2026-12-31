extends Node3D
## Spark Volley: a dart of flame. A hot head that is drawn where the dart is
## at this very moment, and licks it leaves behind in the air, which slow
## down, climb and go out.

var _fire: FlameField
var _thick: float = 0.36
var _last: int = -1
var _was := Vector3.INF


func setup(_def: ElementDef, data: MoveData) -> void:
	_thick = data.radius * 2.0


func _ready() -> void:
	if MoveFx.root_near(self) == null:
		# Shown by itself, without a fight round it.
		_light(self)
		_process(0.0)
		_fire.draw_now()
	else:
		# Made only when it can be put in: a fight that closes first would
		# leave a flame nobody owns.
		_light_beside.call_deferred()


## What a dart leaves behind burns on when the dart itself is gone.
func _light_beside() -> void:
	var root: Node3D = MoveFx.root_near(self)
	if root != null and not is_queued_for_deletion():
		_light(root)


func _light(under: Node) -> void:
	_fire = FlameField.new()
	_fire.once = true
	under.add_child(_fire)


func _process(_delta: float) -> void:
	if not is_instance_valid(_fire) or not _fire.is_inside_tree():
		return
	var at: Vector3 = get_global_transform_interpolated().origin if is_physics_interpolated_and_enabled() else global_position
	var way: Vector3 = -global_basis.z.normalized()
	_fire.hold(at, way, _thick * 0.95, 1.2)
	if Stepped.tick() == _last:
		return
	_last = Stepped.tick()
	if _was != Vector3.INF:
		for k: int in 2:
			var off := Vector3(DrawnFx.rnd(_last, k) - 0.5, DrawnFx.rnd(_last, k + 5) - 0.3, DrawnFx.rnd(_last, k + 9) - 0.5)
			_fire.lick(_was.lerp(at, 0.5 * k) + off * 0.12, way * 5.0 + off * 2.4, _thick * lerpf(0.45, 0.8, DrawnFx.rnd(_last, k + 13)), lerpf(0.10, 0.24, DrawnFx.rnd(_last, k + 17)), 0.75, -1.0, 7.0, 3.0)
	_was = at


func _exit_tree() -> void:
	if is_instance_valid(_fire):
		_fire.let_go()
