class_name FxPalmBurst
extends DrawnFx
## Where a palm meets stone: dust squeezed out from under the hand in a few
## curved strokes that open like a flower towards the stone, chips knocked off
## the face of the rock, and a few thin lines running on ahead with it. Open in
## the middle, so the hand that did it is never covered. A flat ring would do
## from behind, but from the side it is a row of thorns standing in the air.

const FALL: float = 15.0
const TICK: float = 5.0 / 60.0
const CHIPS: int = 7
const PETALS: int = 7
## How far the strokes reach on towards the stone, metres.
const DEEP: float = 0.42

var element: ElementDef
var seed_value: int = 0
var _ring: MeshInstance3D
var _ahead: MeshInstance3D
var _chips: Array[Node3D] = []
var _throws: Array[Vector3] = []


static func make(def: ElementDef, seed_number: int) -> FxPalmBurst:
	var b := FxPalmBurst.new()
	b.element = def
	b.seed_value = seed_number
	return b


func _build() -> void:
	drawings = 7
	_ring = Paint.node(ring(seed_value), Paint.stroke(EarthFx.DUST_TONES, seed_value, Paint.CLEAN))
	# Ahead of the hand, against the stone's face.
	_ring.position.z = -0.16
	add_child(_ring)
	_ahead = Paint.node(ahead(seed_value), Paint.stroke(EarthFx.DUST_TONES, seed_value + 5, Paint.CLEAN))
	add_child(_ahead)
	for i: int in CHIPS:
		var chip: Node3D = EarthFx.shard(0.045 + 0.055 * rnd(seed_value, i + 90), seed_value + i * 7)
		add_child(chip)
		_chips.append(chip)
		var a: float = TAU * (i + 0.7 * rnd(seed_value, i + 100)) / CHIPS
		_throws.append(Vector3(cos(a) * 2.6, sin(a) * 1.9 + 1.5, -1.2 - 3.0 * rnd(seed_value, i + 110)))


## Curved strokes from round the hand out and on towards the stone.
static func ring(any_seed: int) -> ArrayMesh:
	var v: int = posmod(any_seed, Paint.VARIANTS)
	return Paint.once("palm ring %d" % v, func() -> Array[Dictionary]:
		var petals: Array[Dictionary] = []
		for i: int in PETALS:
			var from: float = TAU * (i + 0.5 * rnd(v, i)) / PETALS
			var sweep: float = 0.35 + 0.45 * rnd(v, i + 10)
			var out: float = 0.40 + 0.22 * rnd(v, i + 20)
			var near: float = 0.12 + 0.16 * rnd(v, i + 120)
			var back: float = 0.24 * rnd(v, i + 130)
			var deep: float = DEEP * (0.6 + 0.8 * rnd(v, i + 140))
			var points := PackedVector3Array()
			for k: int in 9:
				var u: float = k / 8.0
				var a: float = from + sweep * u
				points.append(Vector3(cos(a), sin(a), 0.0) * lerpf(near, out, sqrt(u)) + Vector3(0, 0, back - deep * pow(u, 1.5)))
			petals.append({"points": points, "width": 0.05 + 0.05 * rnd(v, i + 30), "shape": Paint.LEAF})
		return petals)


## Thin straight ones the way the stone goes.
static func ahead(any_seed: int) -> ArrayMesh:
	var v: int = posmod(any_seed, Paint.VARIANTS)
	return Paint.once("palm ahead %d" % v, func() -> Array[Dictionary]:
		var lines: Array[Dictionary] = []
		for i: int in 6:
			var a: float = TAU * (i + 0.6 * rnd(v, i + 40)) / 6.0
			var side: Vector3 = Vector3(cos(a), sin(a), 0.0) * (0.26 + 0.30 * rnd(v, i + 50))
			var near: float = 0.25 + 0.6 * rnd(v, i + 60)
			var long: float = 1.0 + 1.3 * rnd(v, i + 70)
			lines.append({"points": PackedVector3Array([side + Vector3(0, 0, -near), side * 1.10 + Vector3(0, 0, -near - long * 0.5), side * 1.25 + Vector3(0, 0, -near - long)]),
				"width": 0.022 + 0.022 * rnd(v, i + 80), "shape": Paint.LEAF})
		return lines)


func _draw_age(age: float) -> void:
	_ring.scale = Vector3.ONE * Stepped.along([0.62, 1.15, 1.45, 1.60], age)
	_ahead.position.z = Stepped.along([0.0, -0.45, -0.80, -1.05], age)
	for mi: MeshInstance3D in [_ring, _ahead]:
		mi.visible = age < (2.0 if mi == _ring else 3.0)
		(mi.material_override as ShaderMaterial).set_shader_parameter(&"full", Stepped.along([1.0, 0.75, 0.0] if mi == _ring else [1.0, 0.85, 0.45, 0.0], age))
	var t: float = (age + 0.6) * TICK
	for i: int in _chips.size():
		_chips[i].position = Vector3(0, 0, -0.18) + _throws[i] * t + Vector3(0, -0.5 * FALL * t * t, 0)
		_chips[i].rotation = Vector3(age * 0.9 + i, age * 0.6 + i * 2.0, i)
