class_name FxShatter
extends DrawnFx
## A thrown stone breaking on whoever it hit: pieces of it go on and out,
## bounce once and lie on the floor for a few seconds, through a burst of
## dust and the trade's own colours. `way` is the direction it was flying.

const FALL: float = 21.0
const TICK: float = 5.0 / 60.0
## How long a piece hops after it has come down, seconds.
const HOP: float = 0.18

var element: ElementDef
var seed_value: int = 0
## Radius of the stone that broke.
var size: float = 0.55
var way := Vector3.FORWARD
var _pieces: Array[Node3D] = []
var _throws: Array[Vector3] = []
var _back: MeshInstance3D
var _front: MeshInstance3D
var _high: float = 1.0
## The drawing by which the last piece lies still, and whether it does.
var _down_by: float = 0.0
var _lies: bool = false


static func make(def: ElementDef, seed_number: int, stone_size: float, direction: Vector3) -> FxShatter:
	var s := FxShatter.new()
	s.element = def
	s.seed_value = seed_number
	s.size = stone_size
	s.way = direction.normalized() if direction.length() > 0.01 else Vector3.FORWARD
	return s


func _build() -> void:
	drawings = EarthFx.LINGER if size > 0.3 else 16
	_high = maxf(global_position.y, 0.2) if is_inside_tree() else 1.0
	var count: int = 7 + int(size * 16.0)
	for i: int in count:
		var each: float = size * (0.12 + 0.30 * pow(rnd(seed_value, i), 1.6))
		var piece: Node3D = EarthFx.stone(each, seed_value + i * 3, Vector3(1, 0.8, 1.1)) if each > 0.11 \
			else EarthFx.shard(each * 1.5, seed_value + i * 3)
		add_child(piece)
		_pieces.append(piece)
		var a: float = TAU * rnd(seed_value, i + 30)
		var side: Vector3 = way.cross(Vector3.UP).normalized() * cos(a) + Vector3.UP * sin(a)
		_throws.append((way * (0.6 + 2.6 * rnd(seed_value, i + 60)) + side * (1.0 + 2.2 * rnd(seed_value, i + 90)) + Vector3(0, 2.2, 0)) * (0.60 + size))
		_down_by = maxf(_down_by, (_lands(_throws[i]) + HOP) / TICK)
	var reach: float = 0.55 + size * 1.5
	_back = Paint.node(Paint.splash(seed_value, 8, reach, reach * 0.09, Vector3.FORWARD, 105.0, 0.36, 0.0, Paint.LEAF),
		Paint.stroke(EarthFx.rock(), seed_value, Paint.CLEAN.merged({&"forward": 0.3})))
	_front = Paint.node(Paint.splash(seed_value + 3, 12, reach * 1.1, reach * 0.09, Vector3.FORWARD, 95.0, 0.34, 0.0, Paint.LEAF),
		Paint.stroke(EarthFx.DUST_TONES, seed_value + 9, Paint.CLEAN.merged({&"forward": 0.35})))
	for mi: MeshInstance3D in [_back, _front]:
		mi.basis = Basis.looking_at(Vector3(way.x, 0.0, way.z).normalized() if absf(way.y) < 0.95 else Vector3.FORWARD)
		add_child(mi)
	var dust: FxDust = FxDust.make(0.35 + size * 1.6, seed_value + 4)
	dust.position = Vector3(0, -_high, 0)
	dust.waits = waits
	add_child(dust)


## Seconds until a piece thrown like this is on the floor.
func _lands(go: Vector3) -> float:
	return (go.y + sqrt(go.y * go.y + 2.0 * FALL * (_high - 0.05))) / FALL


func _draw_age(age: float) -> void:
	for mi: MeshInstance3D in [_back, _front]:
		mi.visible = age < 3
		if age < 3:
			mi.scale = Vector3.ONE * Stepped.along([0.62, 1.0, 1.18, 1.28], age)
			(mi.material_override as ShaderMaterial).set_shader_parameter(&"full", Stepped.along([1.0, 0.85, 0.42, 0.0], age))
	_throw(age)


func _throw(age: float) -> void:
	var left: float = drawings - 1 - age
	var rests: bool = age > _down_by and left > 5.0
	if rests and _lies:
		return
	_lies = rests
	# A little way out already: the blow and the break are one moment.
	var t: float = (age + 0.3) * TICK
	for i: int in _pieces.size():
		var go: Vector3 = _throws[i]
		# Up and over, down to the floor, one short hop, still.
		var lands: float = _lands(go)
		var x: float = minf(t, lands) + clampf(t - lands, 0.0, HOP) * 0.4
		var y: float = go.y * t - 0.5 * FALL * t * t if t < lands else -_high + 0.05
		if t >= lands and t < lands + HOP:
			var u: float = (t - lands) / HOP
			y += u * (1.0 - u) * 0.5
		var gone: float = 1.0 - clampf(left / 5.0, 0.0, 1.0)
		_pieces[i].position = Vector3(go.x * x, y - gone * 0.3, go.z * x)
		_pieces[i].rotation = Vector3(x * 8.0 + i, x * 5.0 + i * 2.0, i)
