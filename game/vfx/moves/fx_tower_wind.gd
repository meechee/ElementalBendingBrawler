class_name FxTowerWind
extends Node3D
## Tower Wind: an open spiral of three arms along the floor, out to where the
## rules reach, and three more that climb inside it, wider the higher they
## are. Dust goes round on the outside and every loose stone it has picked
## up rides it. When it is let go the arms fly out and break up.

const ARMS: int = 3
const POINTS: int = 22
const DIES: float = 5.0
## Radians a second the arms turn, the way the rules carry people.
const TURNS: float = 5.2
## A stone nearer the camera than this is not drawn, metres.
const KEEPS_OFF: float = 3.4

var fighter: Fighter
var move: MoveBehaviour
var _low: Array[MeshInstance3D] = []
var _tall: Array[MeshInstance3D] = []
var _wisps: Array[MeshInstance3D] = []
var _dust: MeshInstance3D
var _stones: Array[Node3D] = []
var _middle := Vector3.ZERO
var _born: int = 0
var _over: int = -1
var _thrown: bool = false
var _picture: float = -1.0
var _shown := Shown.new()
var _width: float = 0.0


static func over(who: Fighter) -> FxTowerWind:
	var out := FxTowerWind.new()
	out.fighter = who
	out.move = who.current
	out._middle = who.pos * Vector3(1, 0, 1)
	return out


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	position = _middle
	_born = Stepped.tick()
	for i: int in ARMS:
		_low.append(_wind(i * 9 + 2, 0.45))
		_tall.append(_wind(i * 9 + 5, 0.42))
		_wisps.append(_wind(i * 9 + 7, 0.35))
	var lines: Array[Dictionary] = []
	for i: int in 12:
		lines.append({"points": Paint.arc(0.58 + 0.36 * DrawnFx.rnd(i, 4), i * 31.0, 34.0 + 22.0 * DrawnFx.rnd(i, 6), 8, 0.0, 0.07),
			"width": 0.05 + 0.05 * DrawnFx.rnd(i, 2), "shape": Vector3(0.1, 1.0, 0.1)})
	_dust = Paint.node(Paint.many(lines), Paint.stroke(EarthFx.DUST_TONES, 6, {&"lie_flat": 1.0, &"ragged": 0.6, &"dry_from": 0.5}))
	_dust.position.y = 0.04
	add_child(_dust)
	_draw()


func _wind(any_seed: int, tint: float) -> MeshInstance3D:
	var mi: MeshInstance3D = WindFx.body(any_seed, 18.0, tint)
	var paint: ShaderMaterial = mi.material_override
	# It is wide enough to pass right in front of the eye.
	paint.set_shader_parameter(&"near_eye", Vector2(2.0, 5.0))
	paint.set_shader_parameter(&"white", 0.18)
	paint.set_shader_parameter(&"lanes", 3.6)
	add_child(mi)
	return mi


## A stone the rules have just picked up, from where it stood.
func carry(_at: Vector3) -> void:
	var stone: Node3D = EarthStone.body(ElementRegistry.get_element(&"earth"), 0.45, 7, Vector3(1, 0.85, 1), 0.3)
	add_child(stone)
	_stones.append(stone)
	stone.set_meta(&"from", _at - _middle)
	stone.set_meta(&"since", Stepped.tick())


## Let go: everything flies out.
func let_go() -> void:
	_thrown = true
	if _over < 0:
		_over = Stepped.tick()
	for stone: Node3D in _stones:
		stone.queue_free()
	_stones.clear()


func _process(_delta: float) -> void:
	if Stepped.picture() != _picture:
		_draw()


func _draw() -> void:
	_picture = Stepped.picture()
	var going: bool = is_instance_valid(fighter) and fighter.status == Fighter.Status.MOVE and fighter.current == move
	if going and _over < 0:
		_width = maxf(_width, move.call(&"width"))
	elif _over < 0:
		_over = Stepped.tick()
	var gone: float = 0.0
	if _over >= 0:
		gone = Stepped.age(_over) / DIES
		if gone >= 1.0 or gone < 0.0:
			queue_free()
			return
	var now: float = Stepped.since(_born) * Sim.DT
	var wide: float = _shown.at(_width)
	var out: float = maxf(wide, 0.8) * (1.0 + (0.45 if _thrown else 0.1) * sqrt(gone))
	var full: float = clampf(wide / 6.0, 0.15, 1.0)
	for i: int in ARMS:
		var turn: float = TAU * i / ARMS + now * TURNS
		_arm(_low[i], turn, 1.3, out, 0.30, 0.55, 2.3, 0.85 * full, 0.35)
		WindFx.wear(_low[i], gone)
		# The climbing arms: narrow at the floor, wide overhead.
		_arm(_tall[i], turn * 1.15 + 0.9, 0.8, 0.52 * out, 0.5, 3.6 * full, 3.4, 0.66 * full, 0.6)
		WindFx.wear(_tall[i], gone * 1.1)
		_arm(_wisps[i], turn * 1.4 + 2.0, 1.6, 0.72 * out, 1.1, 2.4 * full, 1.8, 0.24 * full, 0.6)
		WindFx.wear(_wisps[i], gone * 1.2)
	_dust.scale = Vector3(out, 1.0, out)
	_dust.rotation.y = -now * TURNS * 0.55
	(_dust.material_override as ShaderMaterial).set_shader_parameter(&"wear", clampf(0.35 - 0.3 * full + gone, 0.0, 1.0))
	for i: int in _stones.size():
		_ride(_stones[i], i, now)


## One arm of a spiral: its head is the far end, which leads.
func _arm(mi: MeshInstance3D, turn: float, near: float, far: float, low: float, high: float, winds: float, thick: float, _flat: float) -> void:
	var points := PackedVector3Array()
	for k: int in POINTS:
		var u: float = 1.0 - float(k) / (POINTS - 1)
		var a: float = turn + winds * (u - 1.0)
		var r: float = lerpf(near, far, u)
		points.append(Vector3(cos(a) * r, lerpf(low, high, u * u), sin(a) * r))
	Bodies.along(mi, points, WindFx.taper(POINTS, thick, 0.35), WindFx.thinning(POINTS, 0.55, 0.75))


func _ride(stone: Node3D, i: int, now: float) -> void:
	var since: float = Stepped.since(int(stone.get_meta(&"since"))) * Sim.DT
	var from: Vector3 = stone.get_meta(&"from")
	var a: float = atan2(from.z, from.x) + since * 2.6
	var up: float = 1.0 - exp(-since * 5.0)
	var r: float = lerpf(Vector2(from.x, from.z).length(), 2.7, up)
	stone.position = Vector3(cos(a) * r, up * (1.5 + 0.35 * sin(now * 3.0 + i * 2.0)), sin(a) * r)
	stone.rotation = Vector3(now * 4.0, now * 2.5 + i, 0)
	# One that comes round in front of the camera would be all there is to see.
	var eye: Camera3D = get_viewport().get_camera_3d()
	stone.visible = eye == null or eye.global_position.distance_to(stone.global_position) > KEEPS_OFF
