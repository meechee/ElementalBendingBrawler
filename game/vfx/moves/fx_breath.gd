class_name FxBreath
extends Node3D
## The breath before Firing Day: sparks and thin flames are drawn in from all
## round to the chest and wind up there into a small hard fire. It lasts as
## long as the wind-up and goes with it if that is broken.

const THREADS: int = 7
const POINTS: int = 10

var fighter: Fighter
var move: MoveBehaviour
var _threads: Array[MeshInstance3D] = []
var _coal: MeshInstance3D
var _halo: MeshInstance3D
var _picture: float = -1.0
var _shown := Shown.new()


static func of(who: Fighter) -> FxBreath:
	var b := FxBreath.new()
	b.fighter = who
	b.move = who.current
	return b


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i: int in THREADS:
		var t: MeshInstance3D = FireFx.body(i * 5 + 1, 7.0, 0.5, 1.6)
		add_child(t)
		_threads.append(t)
	_coal = FireFx.body(77, 3.0, 0.5, 2.0)
	add_child(_coal)
	_halo = FireFx.halo(2.6, 0.0)
	add_child(_halo)
	_draw()


func _process(_delta: float) -> void:
	if Stepped.picture() != _picture:
		_draw()


func _draw() -> void:
	_picture = Stepped.picture()
	if not is_instance_valid(fighter) or fighter.status != Fighter.Status.MOVE or fighter.current != move or move.phase() > 0:
		queue_free()
		return
	var u: float = _shown.at(move.t) / move.data.startup
	var to: Vector3 = MoveFx.seen_at(fighter) + Vector3(fighter.facing.x * 0.25, 1.05, fighter.facing.y * 0.25)
	for i: int in THREADS:
		# Each is drawn in once and starts again further round.
		var own: float = fposmod(u * 2.2 + i / float(THREADS), 1.0)
		var turn: float = i * 2.4 + floorf(u * 2.2 + i / float(THREADS)) * 0.9
		var line := PackedVector3Array()
		var radii := PackedFloat32Array()
		for k: int in POINTS:
			var s: float = clampf(own + 0.34 * (1.0 - float(k) / (POINTS - 1)), 0.0, 1.0)
			var far: float = lerpf(2.3, 0.12, s)
			var a: float = turn + s * 2.6
			line.append(to + Vector3(cos(a) * far, lerpf(-0.8, 0.0, s) + 0.25 * sin(a * 2.0) * (1.0 - s), sin(a) * far))
			radii.append(0.075 * sin(PI * clampf(float(k) / (POINTS - 1), 0.04, 0.96)))
		Bodies.along(_threads[i], line, radii, FireFx.heat(POINTS, 0.8))
		_threads[i].visible = u < 0.85
		FireFx.wear(_threads[i], 0.35 * own)
	_coal.visible = u > 0.2
	FireFx.throw(_coal, to - Vector3(0, 0.12, 0), to + Vector3(0.05 * sin(_picture), 0.30 + 0.35 * u, 0), 0.30 * u + 0.05, 0.05, Vector3.ZERO, 0.6, 1.0, 1.5)
	_halo.position = to
	(_halo.material_override as ShaderMaterial).set_shader_parameter(&"strength", 0.45 * u)
