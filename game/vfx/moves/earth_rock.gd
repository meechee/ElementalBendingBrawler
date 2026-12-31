extends Node3D
## Stomp and Send's rock: a banded boulder that pops out of the floor to
## chest height, sits as cover, and is driven off through its own dust. The
## same script draws both the standing rock and the thrown one.

var _born: int = -1
var _rising: bool = false
var _flying: bool = false
var _body: Node3D
var _trail: Array[MeshInstance3D] = []
var _from := Vector3.ZERO
var _chips: Node3D
var _element: ElementDef
var _radius: float = 0.6
var _seed: int = 0
var _drawn: int = -1


func setup(def: ElementDef, data: MoveData) -> void:
	_element = def
	_radius = data.radius * 1.06
	_seed = randi() % 9973
	_body = EarthFx.stone(_radius, _seed, Vector3(1, 1.06, 1), def, 1.0)
	add_child(_body)


## Play the pop-up: from under the floor, over the top of its rest, and down.
func rise() -> void:
	_rising = true
	_born = Stepped.tick()
	_chips = EarthFx.chips(9, _radius * 1.25, 0.085, _seed, _element, EarthFx.floor_under(self))
	add_child(_chips)
	var broken: FxCrack = FxCrack.make(1.15, _seed, _element)
	add_child(broken)
	add_child(FxDust.make(1.1, _seed + 2))
	_step(0)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	StoneWear.watch(self, _body, _radius, _element)


## Strokes dragged behind it. They start on its far side, so the stone comes
## out of the paint and does not push a card in front of itself.
func _launch() -> void:
	_flying = true
	_from = global_position
	for i: int in 3:
		var strokes: Array[Dictionary] = []
		for k: int in 3:
			var a: float = TAU * (k + rnd(i * 7 + k)) / 3.0 + i * 0.7
			var off := Vector3(cos(a), sin(a), 0) * _radius * (0.62 + 0.28 * rnd(i * 5 + k + 20))
			var long: float = _radius * (3.6 + 3.2 * rnd(i * 5 + k + 40)) * [1.0, 0.8, 0.66][i]
			strokes.append({
				"points": PackedVector3Array([off * 0.75 + Vector3(0, 0, _radius * 0.10), off * 1.08 + Vector3(0, 0, long * 0.42), off * 0.80 + Vector3(0, 0, long)]),
				"width": _radius * (0.42 + 0.34 * rnd(i * 5 + k + 60)) * [1.0, 0.75, 0.6][i], "shape": Vector3(0.0, 1.0, 0.30),
			})
		var paints: Array[Color] = [EarthFx.DUST_TONES, EarthFx.grit(), EarthFx.rock()][i]
		var mi: MeshInstance3D = Paint.node(Paint.many(strokes), Paint.stroke(paints, _seed + i * 11, {&"dry_from": 0.12, &"ragged": 0.6, &"bristles": 5.0, &"drag": 4.0, &"wear": 0.06}))
		add_child(mi)
		_trail.append(mi)


func rnd(i: int) -> float:
	return DrawnFx.rnd(_seed, i)


func _process(_delta: float) -> void:
	# A shot that is over is freed at the end of the frame. Until then it must
	# leave nothing more behind.
	if get_parent() != null and get_parent().is_queued_for_deletion():
		return
	var d: int = Stepped.picture()
	if _rising:
		_step(Stepped.age(_born))
	elif _born < 0:
		if not _flying:
			_launch()
		if d == _drawn:
			return
		_drawn = d
		# Thrown: it tumbles on the drawing clock, and its paint is laid on
		# again every drawing.
		_body.rotation = Vector3(d * 0.54, d * 0.22, 0)
		# Never longer than the way the stone has come: the thrower stands
		# right behind it.
		var come: float = clampf(global_position.distance_to(_from) / (_radius * 5.0), 0.12, 1.0)
		for i: int in _trail.size():
			# On the drawing it leaves the hand there is nothing behind it yet.
			_trail[i].visible = come > 0.35
			_trail[i].scale.z = come * (1.0 if (d + i) % 2 == 0 else 0.80)
			_trail[i].rotation.z = (d % 9) * 0.3
			(_trail[i].material_override as ShaderMaterial).set_shader_parameter(&"seed", float((d * 7 + i * 3) % 53))
		if d % 2 == 0:
			_drag_dust(d)


## Dust sucked up off the floor under the flying rock, left where it was.
func _drag_dust(d: int) -> void:
	var root: Node3D = MoveFx.root_near(self)
	if root == null:
		return
	var puff: FxDust = FxDust.make(0.42, _seed + d)
	root.add_child(puff)
	puff.global_position = Vector3(global_position.x, 0.0, global_position.z)


func _step(age: float) -> void:
	var rest: float = _radius * 1.0
	_body.position.y = Stepped.along([-0.35, rest + 0.52, rest + 0.30, rest - 0.05, rest], age)
	_body.rotation.z = Stepped.along([0.4, -0.16, -0.05, 0.05, 0.0], age)
	if _chips != null:
		# Chips jump with the rock and land after it.
		_chips.position.y = Stepped.along([0.0, 0.55, 0.42, 0.10, 0.0], age)
		_chips.scale = Vector3.ONE * Stepped.along([0.6, 1.15, 1.10, 1.0, 1.0], age)
	if age >= 4:
		_rising = false
