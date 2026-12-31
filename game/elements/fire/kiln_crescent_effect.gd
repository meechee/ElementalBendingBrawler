extends SwingEffect
## Kiln Door: the heel throws a door of flame open in front of the fighter.
## The sweep lets licks go all the way round, each on round the way the heel
## was going, outward and up, so it opens like a fan and then climbs. The
## middle of it goes on burning for as long as it hurts to walk into.

## Ticks the heel takes to come round, and the whole of it burns.
const SWEEPS: int = 6
const BURNS: int = 17
const HIGH: float = 0.95

var _scorch: MeshInstance3D
var _far: float = 2.6
## Which way the heel comes round: 1 from the right to the left.
var _side: float = 1.0
var _at_tick: int = 0
var _last: int = -1


func _build() -> void:
	drawings = 7
	_far = data.reach - 0.55
	_scorch = Paint.node(Paint.once("kiln scorch %.2f %.0f" % [data.reach - 0.35, data.arc_degrees], func() -> Array[Dictionary]: return [
		{"points": Paint.arc(data.reach - 0.35, data.arc_degrees * 0.5, -data.arc_degrees), "width": 0.55, "shape": Vector3(0.2, 1.0, 0.1)},
		{"points": Paint.arc((data.reach - 0.35) * 0.84, data.arc_degrees * 0.38, -data.arc_degrees * 0.7), "width": 0.22, "shape": Vector3(0.1, 1.0, 0.1)},
	]), Paint.stroke(FireFx.SCORCH, 4, {&"lie_flat": 1.0, &"ragged": 0.6, &"dry_from": 0.4}))
	_scorch.position.y = 0.035
	add_child(_scorch)


func _show(age: float) -> void:
	(_scorch.material_override as ShaderMaterial).set_shader_parameter(&"wear", clampf((age - 2.0) / 5.0, 0.0, 1.0))


func _process(delta: float) -> void:
	if fighter != null and is_instance_valid(fighter) and Stepped.tick() != _last and _at_tick < BURNS:
		_last = Stepped.tick()
		_pour()
		_at_tick += 1
	super(delta)


func _pour() -> void:
	var fire: FlameField = FlameField.of(fighter)
	var half: float = deg_to_rad(data.arc_degrees) * 0.5
	var sweeping: bool = _at_tick < SWEEPS
	var many: int = 6 if sweeping else 2
	for i: int in many:
		var n: int = _at_tick * 9 + i + Stepped.tick() % 97
		var across: float = (_at_tick + float(i) / many) / SWEEPS if sweeping else lerpf(0.12, 0.88, DrawnFx.rnd(n, 1))
		var a: float = lerpf(-half, half, across)
		var out := Vector3(-sin(a) * _side, 0, -cos(a))
		var round_ := Vector3(-cos(a) * _side, 0, sin(a))
		# The heel drops as it comes round.
		var at: Vector3 = out * _far * lerpf(0.78, 1.0, DrawnFx.rnd(n, 2)) + Vector3(0, HIGH + 0.10 - 0.25 * (across * 2.0 - 1.0) * _side, 0)
		var rush: float = 1.0 if sweeping else 0.35
		var going: Vector3 = out * 4.0 * DrawnFx.rnd(n, 3) * rush + round_ * lerpf(3.0, 9.0, DrawnFx.rnd(n, 4)) * rush + Vector3(0, lerpf(0.4, 3.0, DrawnFx.rnd(n, 5)), 0)
		fire.lick(to_global(at), global_basis * going, (0.72 if i % 3 == 0 else 0.46) * (1.0 if sweeping else 0.85),
			lerpf(0.24, 0.42, DrawnFx.rnd(n, 6)), 1.05 if i % 3 == 0 else 0.7, 1.1, 6.0, 7.0)
	if _at_tick == 3:
		FireFx.sparks(fire, to_global(Vector3(0, HIGH, -_far)), global_basis * Vector3(-3.0 * _side, 2.0, -4.0), 8, _last)
