extends Node3D
## Stomp and Send's rock: a boulder that pops out of the floor to chest
## height, sits as cover, and is driven off with the pebbles it tore loose
## flying round it. The same script draws both the standing rock and the
## thrown one.

## Pebbles that fly with a thrown rock.
const PEBBLES: int = 9
## It drags dust up off the floor every so many ticks.
const DUST_EACH: int = 9
## Ticks in which a stone that was standing there gets to where it flies, and
## one that was bigger loses its shell.
const COMES_LOOSE: float = 7.0

var _born: int = -1
var _rising: bool = false
var _flying: bool = false
var _body: Node3D
var _trail: Array[MeshInstance3D] = []
var _pebbles: Array[Node3D] = []
var _from := Vector3.ZERO
var _chips: Node3D
var _element: ElementDef
var _radius: float = 0.6
var _seed: int = 0
## The tick it was thrown.
var _left: int = 0
var _way := Traced.new()
## How it stood before: how much bigger, how much lower and which way round.
var _was_big: float = 1.0
var _was_at := Vector3.ZERO
var _was_turned: float = 0.0
var _next_dust: int = 0


func setup(def: ElementDef, data: MoveData) -> void:
	_element = def
	_radius = data.radius * 1.06
	_seed = randi() % 9973
	_body = EarthFx.stone(_radius, _seed, Vector3(1, 1.06, 1))
	add_child(_body)


## Play the pop-up: from under the floor, over the top of its rest, and down.
func rise() -> void:
	_rising = true
	_born = Stepped.tick()
	_chips = EarthFx.chips(9, _radius * 1.25, 0.085, _seed, EarthFx.floor_under(self))
	add_child(_chips)
	var broken: FxCrack = FxCrack.make(1.15, _seed, _element)
	add_child(broken)
	add_child(FxDust.make(1.1, _seed + 2))
	_step(0)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	StoneWear.watch(self, _body, _radius, _element)


## The stone that flies is the one that stood there a moment ago, `middle` in
## the world and turned by `turned`. One this move raised is the very same
## stone; an arena boulder sheds its shell in one burst and goes on as what was
## inside it. A stone that glowed glows on.
func torn_from(stood: Node3D, middle: Vector3, turned: float, big: float, glow: float) -> void:
	var same: bool = stood != null and stood.get_script() == get_script()
	if same:
		_seed = stood.get(&"_seed")
		middle = (stood.get(&"_body") as Node3D).global_position
		_body.free()
		_body = EarthFx.stone(_radius, _seed, Vector3(1, 1.06, 1))
		add_child(_body)
	var shot := get_parent() as Node3D
	_was_big = 1.0 if same else maxf(big / _radius, 1.0)
	_was_at = shot.global_transform.affine_inverse() * middle
	_was_turned = turned - shot.global_rotation.y
	if glow > 0.0:
		var paint := ShaderMaterial.new()
		paint.shader = GroundView.STONE_STATE
		paint.set_shader_parameter(&"seed", float(_seed % 97))
		GroundView.dress_stone(paint, true, Stepped.drawing(), glow)
		GroundView.paint_parts(_body, paint)
	_loosen(0.0)
	var root: Node3D = MoveFx.root_near(self)
	if root == null:
		return
	if same:
		# What broke open when it came up stays behind when it goes.
		for left: Node in stood.get_children():
			if left is FxCrack or left is FxDust:
				left.reparent(root)
	else:
		var shell: FxShatter = FxShatter.make(_element, _seed, big * 0.5, Vector3.UP * 0.6 + shot.global_basis.z)
		root.add_child(shell)
		shell.global_position = middle


func _loosen(part: float) -> void:
	_body.scale = Vector3.ONE * lerpf(_was_big, 1.0, part)
	_body.position = _was_at * (1.0 - part)


## What goes with it: pebbles, near ones level with the rock and small ones
## strung out behind, and a few thin lines of speed off its sides. The stone
## is the drawing; nothing here is as big as it is.
func _launch() -> void:
	_flying = true
	_from = global_position
	_left = Stepped.tick()
	for i: int in PEBBLES:
		var size: float = _radius * maxf(0.21 - 0.028 * i, 0.06) * (0.85 + 0.3 * rnd(i + 3))
		var pebble: Node3D = EarthFx.stone(size, _seed + i * 5, Vector3(1.0, 0.85, 1.1))
		add_child(pebble)
		_pebbles.append(pebble)
	for i: int in 2:
		var strokes: Array[Dictionary] = []
		for k: int in 4:
			var a: float = TAU * (k + 0.7 * rnd(i * 7 + k)) / 4.0 + i * 0.7
			var off := Vector3(cos(a), sin(a), 0) * _radius * (0.86 + 0.34 * rnd(i * 5 + k + 20))
			var near: float = _radius * (0.2 + 1.1 * rnd(i * 5 + k + 90))
			var long: float = _radius * (2.6 + 3.4 * rnd(i * 5 + k + 40))
			strokes.append({
				"points": PackedVector3Array([off + Vector3(0, 0, near), off * 0.97 + Vector3(0, 0, near + long * 0.4), off * 0.90 + Vector3(0, 0, near + long)]),
				"width": _radius * (0.055 + 0.075 * rnd(i * 5 + k + 60)), "shape": Paint.LEAF,
			})
		var mi: MeshInstance3D = Paint.node(Paint.many(strokes), Paint.stroke(EarthFx.DUST_TONES, _seed + i * 11, Paint.CLEAN))
		add_child(mi)
		_trail.append(mi)


## Where a pebble is, `n` twentieths of a second after the throw and `come`
## metres on. Each has a place round the rock, and falls behind and down from it.
func _pebble_at(i: int, n: float, come: float) -> Vector3:
	var a: float = TAU * (i * 0.618 + 0.15 * rnd(i + 200))
	var wide: float = _radius * (1.45 + 0.50 * rnd(i + 210))
	var back: float = _radius * (-0.55 + 0.42 * i + 0.4 * rnd(i + 220)) + n * (0.05 + 0.06 * rnd(i + 230))
	var fall: float = 0.010 * n * n * (0.6 + 0.8 * rnd(i + 240))
	return Vector3(cos(a) * wide, sin(a) * wide * 0.8 - fall, minf(back, maxf(come - 0.75, 0.0)))


func rnd(i: int) -> float:
	return DrawnFx.rnd(_seed, i)


func _process(_delta: float) -> void:
	# A shot that is over is freed at the end of the frame. Until then it must
	# leave nothing more behind.
	if get_parent() != null and get_parent().is_queued_for_deletion():
		return
	if _rising:
		_step(Stepped.age(_born))
	elif _born < 0:
		if not _flying:
			_launch()
		# Between two ticks of the match, where the shot itself would be drawn.
		var shot := get_parent() as Node3D
		if shot != null and shot.is_inside_tree():
			_way.put(shot.global_position)
			global_position = _way.seen()
		# Thrown: the stone and what flies with it tumble smoothly.
		var n: float = Stepped.age(_left) * Sim.POSE_TICKS / Stepped.FX_TICKS
		var way: float = global_position.distance_to(_from)
		_body.basis = Basis.from_euler(Vector3(n * 0.54, n * 0.22, 0)) * Basis(Vector3.UP, _was_turned)
		_loosen(Stepped.opens(_left, COMES_LOOSE))
		for i: int in _pebbles.size():
			_pebbles[i].position = _pebble_at(i, n, way)
			_pebbles[i].rotation = Vector3(n * (0.5 + 0.5 * rnd(i + 250)) + i, i * 1.7, n * 0.23)
		var d: float = Stepped.picture()
		# Never longer than the way the stone has come: the thrower stands
		# right behind it.
		var come: float = clampf(way / (_radius * 6.0), 0.12, 1.0)
		for i: int in _trail.size():
			# On the drawing it leaves the hand there is nothing behind it yet.
			_trail[i].visible = come > 0.35
			_trail[i].scale.z = come * (0.87 + 0.13 * sin(d * 1.7 + i * PI))
			_trail[i].rotation.z = d * 0.45 + i * 2.1
		if Stepped.tick() >= _next_dust:
			_next_dust = Stepped.tick() + DUST_EACH
			_drag_dust(_next_dust)


## Dust sucked up off the floor under the flying rock, left where it was.
func _drag_dust(d: int) -> void:
	var root: Node3D = MoveFx.root_near(self)
	if root == null:
		return
	var puff: FxDust = FxDust.make(0.62, _seed + d)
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
