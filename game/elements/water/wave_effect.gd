extends Node3D
## Sluice Gate: a waist-high swell rolling across the floor, high in the
## middle and running out to nothing at both ends. Strokes of water run up its
## back and break over the crest as hooked claws of foam. Two long ropes peel
## off its ends and trail behind. It rises out of the floor as it leaves the hands. It is the body
## of the shot, so it is centred at chest height and hangs down from there.

const ACROSS: int = 17
## Up the back of the swell, over the crest and down the inside of the lip:
## how far forward and how high each row is, in crest heights.
const SHAPE: Array[Vector2] = [
	Vector2(0.86, 0.46), Vector2(0.88, 0.62), Vector2(0.76, 0.80), Vector2(0.52, 0.94), Vector2(0.24, 1.0),
	Vector2(-0.06, 0.94), Vector2(-0.38, 0.76), Vector2(-0.74, 0.48), Vector2(-1.16, 0.20), Vector2(-1.70, 0.0),
]
const FOAM: Array[float] = [0.60, 0.24, 0.02, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const TALL: float = 1.25
const TRAILS: int = 2
## One claw, tip first: over the crest and hooked in under itself, with its
## root far down the back. How far forward and how high, in crest heights.
const CLAW: Array[Vector2] = [
	Vector2(0.80, 0.74), Vector2(0.94, 0.60), Vector2(1.16, 0.74), Vector2(1.08, 1.02), Vector2(0.74, 1.18),
	Vector2(0.32, 1.17), Vector2(-0.06, 1.03), Vector2(-0.44, 0.76), Vector2(-0.86, 0.44), Vector2(-1.36, 0.14),
]
## Where along the crest each claw breaks, -1 to 1, and how big it is.
const CLAWS: Array[Vector2] = [
	Vector2(0.06, 1.0), Vector2(-0.40, 0.90), Vector2(0.50, 0.84), Vector2(-0.80, 0.66),
]
const LONG: int = 14
## When it hits or has run its way it falls over forwards and tears: how high
## it still stands, how torn it is and how far on it has slid, by drawing.
const SINKS: Array[float] = [0.95, 0.74, 0.48, 0.28, 0.14, 0.06]
const TEARS: Array[float] = [0.0, 0.28, 0.50, 0.70, 0.88, 1.0]
const SLIDES: Array[float] = [0.0, 0.55, 0.90, 1.10, 1.20, 1.25]

var _half: float = 0.85
var _born: int = 0
## When it broke, or -1 while it still rolls.
var _broke: int = -1
var _def: ElementDef
var _data: MoveData
## Who sent it: thrown from close to, it must not hide them.
var _from: Fighter
var _body: MeshInstance3D
var _inside: MeshInstance3D
var _trails: Array[MeshInstance3D] = []
var _claws: Array[MeshInstance3D] = []


func setup(def: ElementDef, data: MoveData) -> void:
	_def = def
	_data = data
	_half = data.radius * 1.35
	_body = WaterFx.body(3, 6.5)
	add_child(_body)
	_inside = WaterFx.body(8, 6.5)
	add_child(_inside)
	for i: int in TRAILS:
		var mi: MeshInstance3D = WaterFx.body(20 + i * 7, 8.0)
		add_child(mi)
		_trails.append(mi)
	for i: int in CLAWS.size():
		var claw: MeshInstance3D = WaterFx.body(41 + i * 5, 7.5)
		# They are the crests, so none are cut out of them.
		(claw.material_override as ShaderMaterial).set_shader_parameter(&"crests", 0.0)
		add_child(claw)
		_claws.append(claw)
	# Made once at full size: it grows and leans by its scale from then on.
	_body.mesh = Bodies.sheet(_rows(SHAPE), PackedFloat32Array(FOAM))
	# The hollow under the lip, so it is a wave and not a wall.
	_inside.mesh = Bodies.sheet(_rows([Vector2(0.80, 0.48), Vector2(0.44, 0.70), Vector2(0.12, 0.62), Vector2(0.0, 0.30), Vector2(0.10, 0.0)]),
		PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.35]))


func _ready() -> void:
	if _broke < 0:
		_born = Stepped.tick()
		if get_parent() is Projectile:
			var shot := get_parent() as Projectile
			if shot.world != null:
				_from = shot.world.fighter_in_slot(shot.owner_slot)
	_draw()


## The shot is over and takes this node with it, so what is left of the wave
## goes on by itself. Nothing is left when the move viewer has gone back to before it,
## or when the whole match is put away.
func _exit_tree() -> void:
	var shot := get_parent() as Projectile
	if _broke >= 0 or _data == null or shot == null or Stepped.tick() < _born or not shot.is_queued_for_deletion():
		return
	var world: Node = shot.get_parent()
	if world == null or world.is_queued_for_deletion():
		return
	_go_on.call_deferred(world.get_instance_id(), get_script(), _def, _data, _born, _from, shot.transform * transform)


## Made only once it is sure there is still a place to put it.
static func _go_on(world_id: int, script: GDScript, def: ElementDef, data: MoveData, born: int, from: Variant, at: Transform3D) -> void:
	var world: Node = instance_from_id(world_id) as Node
	if world == null or not world.is_inside_tree() or world.is_queued_for_deletion():
		return
	var rest: Node3D = script.new()
	rest.call(&"setup", def, data)
	rest.set(&"_born", born)
	if is_instance_valid(from):
		rest.set(&"_from", from)
	rest.set(&"_broke", Stepped.tick())
	rest.transform = at
	world.add_child(rest)


func _process(_delta: float) -> void:
	# Before it broke too: the move viewer turns its clock back.
	if _broke >= 0 and (Stepped.tick() < _broke or Stepped.age(_broke) >= SINKS.size() - 1):
		queue_free()
		return
	_draw()


## How high it stands `u` of the way out to an end, -1 to 1.
static func swell(u: float) -> float:
	return pow(maxf(1.0 - u * u, 0.0), 0.62)


func _draw() -> void:
	var age: float = Stepped.age(_born)
	var high: float = Stepped.along([0.40, 0.92, 1.06, 1.0], age) * (1.0 + 0.03 * sin(age * 1.5))
	# It starts in front of the feet and not round them, and its back runs out
	# behind it as it gets under way.
	var ahead: float = Stepped.along([-1.0, -0.45, 0.0], age)
	var back: float = Stepped.along([0.25, 0.55, 0.85, 1.0], age)
	if _broke >= 0:
		var gone: float = Stepped.age(_broke)
		high *= Stepped.along(SINKS, gone)
		ahead -= Stepped.along(SLIDES, gone)
		for part: MeshInstance3D in [_body, _inside] + _trails + _claws:
			WaterFx.wear(part, Stepped.along(TEARS, gone))
	for part: Node3D in [_body, _inside] + _trails + _claws:
		part.position.z = ahead
	for part: Node3D in [_body, _inside]:
		part.position.y = -Fighter.CHEST
		part.scale = Vector3(1.0, high, high * lerpf(0.55, 1.0, back))
	if is_instance_valid(_from):
		for part: MeshInstance3D in [_body, _inside] + _trails + _claws:
			Bodies.keep_clear(part, _from, 1.05, 0.42)
	for i: int in CLAWS.size():
		_claw(i, high * TALL, back, age)
	for i: int in TRAILS:
		var x: float = 1.0 if i % 2 == 0 else -1.0
		var outer: bool = i < 2
		var line := PackedVector3Array()
		for k: int in LONG:
			var u: float = float(k) / (LONG - 1)
			var from: float = 0.96 if outer else 0.42
			var wave: float = sin(u * 6.5 - age * 1.25 + i * 1.7)
			line.append(Vector3(x * (_half * from + (0.18 if outer else 0.10) * wave * (0.3 + u)),
				0.12 + (0.34 if outer else 0.22) * absf(sin(u * 4.4 - age * 0.83 + i)) * (1.0 - 0.6 * u) - Fighter.CHEST,
				lerpf(0.10 if outer else 0.9, (2.7 if outer else 2.3) * back + 0.4, u)))
		Bodies.along(_trails[i], line, WaterFx.ribbon_radii(LONG, 0.24 if outer else 0.13, 0.25), WaterFx.tip_foam(LONG, 0.25, 0.75))


## Each claw reaches over, falls and is drawn up again in its own time.
func _claw(i: int, high: float, back: float, age: float) -> void:
	var u: float = CLAWS[i].x
	var tall: float = high * swell(u * 0.9) * CLAWS[i].y
	var reach: float = 0.5 + 0.5 * sin(age * 0.95 + i * 2.3)
	var line := PackedVector3Array()
	for k: int in CLAW.size():
		var at: Vector2 = CLAW[k]
		# The nearer the tip, the more it swings.
		var free: float = 1.0 - smoothstep(0.0, 0.62, float(k) / (CLAW.size() - 1))
		at += Vector2(0.20 * reach, -0.16 * reach) * free
		var x: float = u * _half + 0.16 * signf(u + 0.001) * free * CLAWS[i].y
		line.append(Vector3(x + 0.05 * sin(age * 1.1 + k * 0.7 + i), at.y * tall - Fighter.CHEST,
			-at.x * tall * 0.80 * (back if at.x < 0.0 else 1.0) + 0.75 * u * u))
	Bodies.along(_claws[i], line, WaterFx.ribbon_radii(CLAW.size(), 0.56 * CLAWS[i].y, 0.62), WaterFx.tip_foam(CLAW.size(), 0.40, 0.75))


func _rows(shape: Array[Vector2]) -> Array[PackedVector3Array]:
	var rows: Array[PackedVector3Array] = []
	for at: Vector2 in shape:
		var row := PackedVector3Array()
		for k: int in ACROSS:
			var u: float = float(k) / (ACROSS - 1) * 2.0 - 1.0
			# Never quite even, and later towards the ends.
			var tall: float = TALL * swell(u) * (1.0 + 0.07 * sin(k * 1.1))
			row.append(Vector3(u * _half, at.y * tall, -at.x * tall * 0.72 + 0.75 * u * u))
		rows.append(row)
	return rows
