class_name FxShatter
extends DrawnFx
## A thrown stone breaking on whoever it hit: pieces of it go on and out,
## bounce once and lie on the floor for a few seconds, through a burst of
## dust and the trade's own colours. `way` is the direction it was flying.

const FALL: float = 21.0
const TICK: float = 5.0 / 60.0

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
		var piece: Node3D = EarthFx.stone(each, seed_value + i * 3, Vector3(1, 0.8, 1.1), element, 1.0 if i % 2 == 0 else 0.0) if each > 0.11 \
			else EarthFx.shard(each * 1.5, seed_value + i * 3, element, i % 2 == 0)
		add_child(piece)
		_pieces.append(piece)
		var a: float = TAU * rnd(seed_value, i + 30)
		var side: Vector3 = way.cross(Vector3.UP).normalized() * cos(a) + Vector3.UP * sin(a)
		_throws.append((way * (0.6 + 2.6 * rnd(seed_value, i + 60)) + side * (1.0 + 2.2 * rnd(seed_value, i + 90)) + Vector3(0, 2.2, 0)) * (0.60 + size))
	var reach: float = 0.55 + size * 1.5
	_back = Paint.node(Paint.splash(seed_value, 8, reach, reach * 0.15, Vector3.FORWARD, 105.0, 0.42),
		Paint.stroke(EarthFx.rock(), seed_value, {&"dry_from": 0.45, &"bristles": 4.0, &"drag": 3.0, &"forward": 0.3}))
	_front = Paint.node(Paint.splash(seed_value + 3, 12, reach * 0.94, reach * 0.19, Vector3.FORWARD, 95.0, 0.42),
		Paint.stroke(EarthFx.DUST_TONES, seed_value + 9, {&"dry_from": 0.45, &"bristles": 4.0, &"drag": 3.0, &"forward": 0.35}))
	for mi: MeshInstance3D in [_back, _front]:
		mi.basis = Basis.looking_at(Vector3(way.x, 0.0, way.z).normalized() if absf(way.y) < 0.95 else Vector3.FORWARD)
		add_child(mi)
	var dust: FxDust = FxDust.make(0.7 + size, seed_value + 4)
	dust.position = Vector3(0, -_high, 0)
	add_child(dust)


func _draw_age(age: float) -> void:
	var left: float = drawings - 1 - age
	for mi: MeshInstance3D in [_back, _front]:
		mi.visible = age < 4
		if age < 4:
			mi.scale = Vector3.ONE * Stepped.along([0.62, 1.0, 1.18, 1.28], age)
			(mi.material_override as ShaderMaterial).set_shader_parameter(&"wear", Stepped.along([0.0, 0.10, 0.45, 0.80], age))
	var t: float = (age + 1) * TICK
	for i: int in _pieces.size():
		var go: Vector3 = _throws[i]
		# Up and over, down to the floor, one short hop, still.
		var lands: float = (go.y + sqrt(go.y * go.y + 2.0 * FALL * (_high - 0.05))) / FALL
		var hop: float = 0.18
		var x: float = minf(t, lands) + clampf(t - lands, 0.0, hop) * 0.4
		var y: float = go.y * t - 0.5 * FALL * t * t if t < lands else -_high + 0.05
		if t >= lands and t < lands + hop:
			var u: float = (t - lands) / hop
			y += u * (1.0 - u) * 0.5
		var gone: float = 1.0 - clampf(left / 5.0, 0.0, 1.0)
		_pieces[i].position = Vector3(go.x * x, y - gone * 0.3, go.z * x)
		_pieces[i].rotation = Vector3(x * 8.0 + i, x * 5.0 + i * 2.0, i)
