class_name FxFiringDay
extends Node3D
## Firing Day: three great tongues roll out of the kick side by side, each
## over its own yellow heart, fill the cone the rules burn, stand up at the
## end of it and break into licks. Drawn from the move, so that its front is
## where the front of the flame is.

const TURNS: Array[float] = [0.0, -19.0, 19.0]
const LONG: Array[float] = [1.0, 0.90, 0.88]
const THICK: Array[float] = [2.7, 2.2, 2.2]
const LICKS: int = 10
const POINTS: int = 14
const DIES: float = 5.0

var fighter: Fighter
var move: MoveBehaviour
var _from := Vector3.ZERO
var _way := Vector3.FORWARD
var _bodies: Array[MeshInstance3D] = []
var _hearts: Array[MeshInstance3D] = []
var _licks: Array[MeshInstance3D] = []
var _scorch: MeshInstance3D
var _halo: MeshInstance3D
var _born: int = 0
var _over: int = -1
var _picture: float = -1.0
var _shown := Shown.new()
var _far: float = 0.0


static func over(who: Fighter) -> FxFiringDay:
	var out := FxFiringDay.new()
	out.fighter = who
	out.move = who.current
	out._from = who.pos * Vector3(1, 0, 1)
	out._way = Vector3(who.facing.x, 0, who.facing.y)
	return out


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_born = Stepped.tick()
	for i: int in TURNS.size():
		var b: MeshInstance3D = FireFx.body(31 + i * 7, 15.0, 0.7, 0.55)
		add_child(b)
		_bodies.append(b)
		var h: MeshInstance3D = FireFx.body(60 + i * 5, 18.0, 0.45, 0.5)
		add_child(h)
		_hearts.append(h)
	for i: int in LICKS:
		var l: MeshInstance3D = FireFx.body(80 + i * 3, 9.0, 1.0, 1.0)
		add_child(l)
		_licks.append(l)
	var lines: Array[Dictionary] = []
	for i: int in 9:
		var a: float = deg_to_rad(lerpf(-26.0, 26.0, i / 8.0) + 4.0 * (DrawnFx.rnd(i, 3) - 0.5))
		var way := Vector3(sin(a), 0, -cos(a))
		var from: float = 1.0 + 1.6 * DrawnFx.rnd(i, 5)
		lines.append({"points": PackedVector3Array([way * from, way * (from + 3.0), way * (7.0 + 2.6 * DrawnFx.rnd(i, 8))]),
			"width": 0.55 + 0.5 * DrawnFx.rnd(i, 2), "shape": Vector3(0.1, 1.0, 0.2)})
	_scorch = Paint.node(Paint.many(lines), Paint.stroke(FireFx.SCORCH, 8, {&"lie_flat": 1.0, &"ragged": 0.6, &"dry_from": 0.5, &"bristles": 7.0}))
	_scorch.transform = Transform3D(Basis.looking_at(_way), _from + Vector3(0, 0.032, 0))
	_scorch.visible = false
	add_child(_scorch)
	var flecks: FxFlecks = FxFlecks.make(_way + Vector3(0, 0.2, 0), 16, 1.7, 9, 7.0, 40.0)
	flecks.position = _from + _way * 1.8 + Vector3(0, 1.2, 0)
	add_child(flecks)
	_halo = FireFx.halo(13.0, 0.5)
	add_child(_halo)
	_draw()


func _process(_delta: float) -> void:
	if Stepped.picture() != _picture:
		_draw()


func _draw() -> void:
	_picture = Stepped.picture()
	var going: bool = is_instance_valid(fighter) and fighter.status == Fighter.Status.MOVE and fighter.current == move
	if going:
		_far = maxf(_far, move.call(&"front"))
	if _over < 0 and (not going or move.t > move.settles_at() - 10):
		_over = Stepped.tick()
	var gone: float = 0.0
	if _over >= 0:
		gone = Stepped.age(_over) / DIES
		if gone >= 1.0 or gone < 0.0:
			queue_free()
			return
	var age: float = Stepped.age(_born)
	var whole: float = float(move.data.reach)
	var far: float = maxf(_shown.at(_far), 0.6)
	var share: float = far / whole
	var from: Vector3 = _from + _way * lerpf(0.5, 1.5, share) + Vector3(0, lerpf(1.35, 0.95, share), 0)
	for i: int in TURNS.size():
		var way: Vector3 = _way.rotated(Vector3.UP, deg_to_rad(TURNS[i]))
		var long: float = (far + 0.5) * LONG[i] + 1.5 * gone
		var root: Vector3 = from + way * long * 0.62 * smoothstep(0.0, 1.0, gone)
		var tip: Vector3 = _from + way * long + Vector3(0, 0.9 + 0.5 * sin(age * 1.3 + i * 2.0), 0)
		var up: float = 0.8 * share + 1.3 * gone
		var thick: float = THICK[i] * lerpf(0.35, 1.0, share)
		_tongue(_bodies[i], root, tip, thick, up, age + i, 0.55)
		FireFx.wear(_bodies[i], gone * 1.05)
		_tongue(_hearts[i], root - Vector3(0, 0.12, 0), root.lerp(tip, 0.74), thick * 0.60, up * 0.7, age + i, 1.7)
		FireFx.wear(_hearts[i], gone * 1.35)
	for i: int in LICKS:
		var a: float = deg_to_rad(lerpf(-30.0, 30.0, fposmod(i * 0.618 + 0.2, 1.0)))
		var way: Vector3 = _way.rotated(Vector3.UP, a)
		var along: float = far * lerpf(0.22, 0.86, float(i) / (LICKS - 1)) + 1.8 * gone
		var foot: Vector3 = _from + way * along + Vector3(0, 0.6, 0)
		var beat: float = sin(age * 2.1 + i * 1.7)
		FireFx.throw(_licks[i], foot, foot + way * (1.0 + 0.5 * share) + Vector3(0, 2.0 * share + 0.45 * beat, 0), 1.15 * share + 0.05, 0.4,
			Vector3.ZERO, 0.55, 0.8, 0.9)
		FireFx.wear(_licks[i], maxf(gone * 1.2, 0.25 - share * 0.25))
	_scorch.visible = share > 0.3
	(_scorch.material_override as ShaderMaterial).set_shader_parameter(&"wear", clampf(1.0 - share + gone * 0.6, 0.0, 1.0))
	_halo.position = _from + _way * far * 0.55 + Vector3(0, 1.4, 0)
	(_halo.material_override as ShaderMaterial).set_shader_parameter(&"strength", 0.5 * (1.0 - gone))


func _tongue(mi: MeshInstance3D, root: Vector3, tip: Vector3, thick: float, up: float, beat: float, hot: float) -> void:
	var points := PackedVector3Array()
	var side: Vector3 = (tip - root).cross(Vector3.UP).normalized()
	for i: int in POINTS:
		var s: float = 1.0 - float(i) / (POINTS - 1)
		points.append(root.lerp(tip, s) + Vector3.UP * up * s * s + side * sin(s * 5.0 - beat * 1.4) * 0.16 * s)
	Bodies.along(mi, points, FireFx.tongue(POINTS, thick, 0.40, 0.16), FireFx.heat(POINTS, hot), 0.72, Vector3.UP)
