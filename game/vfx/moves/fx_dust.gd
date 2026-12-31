class_name FxDust
extends DrawnFx
## Dust swept off the floor: round drawn puffs that roll outwards and settle,
## and a few long pointed wisps along the ground where the air pushed it. More of
## it for a bigger stamp, thrown further, and never taller than a waist: dust
## that hides the fighter who raised it hides the drawing.

const OUT: Array[float] = [0.34, 0.74, 0.96, 1.09, 1.18, 1.25, 1.30, 1.34, 1.37]
const GROW: Array[float] = [0.55, 1.0, 1.14, 1.20, 1.24, 1.26, 1.27, 1.28, 1.28]
const WEAR: Array[float] = [0.0, 0.04, 0.14, 0.28, 0.43, 0.58, 0.72, 0.86, 0.96, 1.07]
## Dust still hanging where new dust comes up settles this much faster, and what
## comes up on the same beat as bigger dust is smaller by this. Without it a
## string of stamps builds a wall that hides both fighters' legs.
const HURRY: float = 3.0
const BESIDE: float = 0.6
## What counts as the same place (metres, for dust of size 1) and the same beat
## (drawings).
const SAME_PLACE: float = 1.5
const SAME_BEAT: float = 1.5
## Dust off a pair of hands comes down again, metres a second, each second.
const SINKS: float = 3.0

static var _hanging: Array[FxDust] = []
static var _kept: Dictionary[int, ArrayMesh] = {}

var size: float = 1.0
var seed_value: int = 0
var tones: Array[Color] = EarthFx.DUST_TONES
## In the air, off a pair of hands: no strokes along the floor.
var airborne: bool = false
## Blown this way, in a fan, instead of all round.
var way := Vector3.ZERO
## Its own clock, which runs faster once newer dust comes up through it.
var _age: float = 0.0
var _told: float = 0.0
var _pace: float = 1.0
var _billows: Array[MeshInstance3D] = []
var _dirs: Array[Vector3] = []
var _sweeps: MeshInstance3D


static func make(puff_size: float, seed_number: int, paints: Array[Color] = EarthFx.DUST_TONES) -> FxDust:
	var d := FxDust.new()
	d.size = puff_size
	d.seed_value = seed_number
	d.tones = paints
	return d


## Dust driven one way along the floor: a skid, a kick-off, a hard landing.
static func blown(towards: Vector3, puff_size: float, seed_number: int, paints: Array[Color] = EarthFx.DUST_TONES) -> FxDust:
	var d: FxDust = make(puff_size, seed_number, paints)
	d.way = Vector3(towards.x, 0.0, towards.z).normalized()
	return d


func _build() -> void:
	drawings = OUT.size() if not airborne else 5
	if not airborne:
		_make_room()
	var count: int = clampi(roundi(2.5 + 2.4 * size), 3, 7)
	for i: int in count:
		var a: float = TAU * (i + 0.7 * rnd(seed_value, i)) / count
		if way != Vector3.ZERO:
			a = atan2(way.z, way.x) + (a / TAU - 0.5) * 1.7
		_dirs.append(Vector3(cos(a), 0.0, sin(a)))
		var billow: MeshInstance3D = Paint.billow(1.0, 1.0, Paint.cloud(tones, seed_value + i * 13, {&"loose": 1.0 if airborne else 0.0}))
		add_child(billow)
		_billows.append(billow)
	if airborne or way != Vector3.ZERO:
		return
	_sweeps = Paint.node(swept(posmod(seed_value, Paint.VARIANTS), 3 + int(size * 2.0)), Paint.stroke(tones, seed_value, {&"lie_flat": 1.0, &"dry_from": 0.95, &"ragged": 0.08, &"bristles": 1.6, &"drag": 1.1, &"head": 0.0}))
	_sweeps.position.y = 0.03
	add_child(_sweeps)


func _exit_tree() -> void:
	_hanging.erase(self)


## Older dust here gives way, and next to bigger dust of the same beat this is
## only an addition to it.
func _make_room() -> void:
	var beside: bool = false
	for other: FxDust in _hanging:
		var apart: Vector3 = (other.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
		if apart.length() > SAME_PLACE * maxf(size, other.size):
			continue
		if other._age > SAME_BEAT:
			other._pace = HURRY
		elif other.size >= size * 0.9:
			beside = true
	if beside:
		size *= BESIDE
	_hanging.append(self)


static func kept() -> int:
	return _kept.size()


## The strokes along the ground, laid once for each variant and number.
static func swept(variant: int, count: int) -> ArrayMesh:
	var key: int = variant * 100 + count
	if not _kept.has(key):
		BrushStock.note(&"swept", [count])
		var strokes: Array[Dictionary] = []
		for i: int in count:
			var from: float = 360.0 * rnd(variant, i + 60)
			strokes.append({
				"points": Paint.arc(0.80 + 0.45 * rnd(variant, i + 70), from, 50.0 + 50.0 * rnd(variant, i + 80), 12, 0.0, 0.22),
				"width": 0.10 + 0.12 * rnd(variant, i + 90), "shape": Vector3(0.2, 1.0, 0.3),
			})
		_kept[key] = Paint.many(strokes)
	return _kept[key]


func _draw_age(age: float) -> void:
	_age += (age - _told) * _pace
	_told = age
	age = _age
	visible = age < drawings
	var sunk: float = 0.0
	if airborne:
		sunk = 0.5 * SINKS * pow(age * Sim.POSE_TICKS * Sim.DT, 2.0)
		# It is over sooner: there is nothing for it to settle on.
		age *= float(OUT.size()) / drawings
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var across: Vector3 = global_transform.basis.inverse() * cam.global_transform.basis.x if cam != null else Vector3.RIGHT
	var big: float = 0.62 * pow(size, 0.60)
	for i: int in _billows.size():
		var far: float = 0.70 + 0.55 * rnd(seed_value + i, 21)
		var each: float = big * (0.75 + 0.6 * rnd(seed_value + i, 22)) * Stepped.along(GROW, age)
		var mi: MeshInstance3D = _billows[i]
		mi.position = _dirs[i] * Stepped.along(OUT, age) * size * 0.85 * far + Vector3(0, 0.02 + 0.012 * age, 0)
		mi.scale = Vector3(each * 1.65, each * 0.92, each)
		if airborne:
			mi.scale.x = each * 1.20
			mi.position += (Vector3.UP * (rnd(seed_value + i, 24) - 0.5) * Stepped.along(OUT, age) - Vector3(0, 0.36, 0)) * each - Vector3(0, sunk, 0)
		var m: ShaderMaterial = mi.material_override
		m.set_shader_parameter(&"wear", clampf(Stepped.along(WEAR, age) + 0.12 * (rnd(seed_value + i, 23) - 0.5), 0.0, 1.0))
		m.set_shader_parameter(&"lean", -_dirs[i].dot(across) * 0.8)
	if _sweeps == null:
		return
	_sweeps.scale = Vector3.ONE * size * (0.55 + 0.75 * Stepped.along(OUT, age))
	(_sweeps.material_override as ShaderMaterial).set_shader_parameter(&"wear", minf(Stepped.along(WEAR, age) * 1.4, 1.0))
	_sweeps.visible = age < 5
