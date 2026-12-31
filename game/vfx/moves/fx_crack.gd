class_name FxCrack
extends DrawnFx
## The floor giving way under a stamp. Paving stones are thrown up round the
## heel like a crown, cracks run out from under them, sand leaps up all round
## and curls over, and splinters fly and fall. The stones and splinters stay
## where they came down for a few seconds before the floor takes them back.

const EARTH := Color("8f6f47")
## Metres a splinter falls in a second, each second: heavier than life.
const FALL: float = 13.0
const TICK: float = 5.0 / 60.0
## Drawings until the hole a cobble leaves has closed.
const SMALL: int = 18
## Radius of the torn up ground and of the hole in it, for a crack of size 1.
const EARTH_WIDE: float = 0.60
const PIT_WIDE: float = 0.40

var size: float = 1.0
var seed_value: int = 0
var element: ElementDef
var _cracks: MeshInstance3D
var _edge: MeshInstance3D
var _earth: MeshInstance3D
var _pit: MeshInstance3D
var _flags: Array[Node3D] = []
var _splash: MeshInstance3D
var _bits: Array[Node3D] = []
var _throws: Array[Vector3] = []
## The drawing by which the last of it has come down, and whether it lies.
var _down_by: float = 3.0
var _lies: bool = false


static func make(crack_size: float, seed_number: int, def: ElementDef) -> FxCrack:
	var c := FxCrack.new()
	c.size = crack_size
	c.seed_value = seed_number
	c.element = def
	return c


func _build() -> void:
	drawings = EarthFx.LINGER if size > 0.45 else SMALL
	var ground: Array[Color] = EarthFx.floor_under(self)
	var arms: int = 6 + int(size * 2.0)
	# A pale lip beside every dark crack gives it a depth.
	_edge = _ground(FxShapes.crack_node(FxShapes.crack(seed_value, arms, 0.091), ground[1]), Vector3(0.012, 0.018, 0.014), 1.15)
	_cracks = _ground(FxShapes.crack_node(FxShapes.crack(seed_value, arms, 0.070), EarthFx.CRACK), Vector3(0, 0.026, 0), 1.15)
	# The ground under the paving, and the dark at the bottom of it.
	_earth = _ground(FxShapes.crack_node(FxShapes.pit(seed_value), EARTH), Vector3(0, 0.022, 0), EARTH_WIDE)
	_pit = _ground(FxShapes.crack_node(FxShapes.pit(seed_value + 8), EarthFx.CRACK), Vector3(0, 0.029, 0), PIT_WIDE)
	var count: int = clampi(6 + int(size * 3.5), 6, 14)
	for i: int in count:
		var a: float = TAU * (i + 0.55 * rnd(seed_value, i + 5)) / count
		var wide: float = size * (0.20 + 0.18 * rnd(seed_value, i + 15))
		var holder := Node3D.new()
		holder.rotation.y = -a
		var stone: Node3D = EarthFx.flag(wide, 0.085 + 0.05 * rnd(seed_value, i + 25) * size, seed_value + i * 3,
			EarthFx.floor_at(to_global(Vector3(cos(a), 0.0, sin(a)) * size * 0.5)))
		# Lying outwards from the heel, its far edge thrown up.
		stone.rotation = Vector3(0, 0, deg_to_rad(20.0 + 38.0 * rnd(seed_value, i + 35)))
		stone.rotate_object_local(Vector3.UP, rnd(seed_value, i + 45) * TAU)
		stone.position = Vector3(size * (0.38 + 0.20 * rnd(seed_value, i + 55)), wide * 0.16, 0)
		holder.add_child(stone)
		add_child(holder)
		_flags.append(holder)
	_splash = Paint.node(Paint.crown(seed_value, 9 + int(size * 5.0), 0.30 * size, 0.85 * size, 0.62 * sqrt(size), 0.10 * sqrt(size)),
		Paint.stroke(EarthFx.DUST_TONES, seed_value, Paint.CLEAN))
	add_child(_splash)
	for i: int in 5 + int(size * 6.0):
		var bit: Node3D = EarthFx.shard(size * (0.035 + 0.065 * pow(rnd(seed_value, i + 65), 2.0)), seed_value + i * 5, ground if i % 4 != 0 else ([] as Array[Color]))
		var a: float = TAU * rnd(seed_value, i + 75)
		var out: float = (0.7 + 1.5 * rnd(seed_value, i + 85)) * sqrt(size)
		_throws.append(Vector3(cos(a) * out, (2.2 + 2.6 * rnd(seed_value, i + 95)) * sqrt(size), sin(a) * out))
		_down_by = maxf(_down_by, 2.0 * _throws[i].y / FALL / TICK)
		add_child(bit)
		_bits.append(bit)


func _ground(mi: MeshInstance3D, at: Vector3, wide: float) -> MeshInstance3D:
	mi.position = at
	mi.scale = Vector3.ONE * wide * size
	add_child(mi)
	return mi


func _draw_age(age: float) -> void:
	var left: float = drawings - 1 - age
	var sinking: float = clampf(left / 6.0, 0.0, 1.0)
	_cracks.set_instance_shader_parameter(&"grown", Stepped.along([0.55, 1.0], age))
	_cracks.set_instance_shader_parameter(&"open", sinking)
	_edge.visible = age > 0.0 and left > 5
	var hole: float = size * maxf(sinking * Stepped.along([0.7, 1.0], age), 0.01)
	_earth.scale = Vector3.ONE * hole * EARTH_WIDE
	_pit.scale = Vector3.ONE * hole * PIT_WIDE
	_splash.visible = age < 3
	if age < 3:
		_splash.scale = Vector3(1, 0, 1) * Stepped.along([0.72, 1.05, 1.24, 1.34], age) + Vector3.UP * Stepped.along([0.75, 1.08, 1.02, 0.80], age)
		(_splash.material_override as ShaderMaterial).set_shader_parameter(&"full", Stepped.along([1.0, 0.85, 0.42, 0.0], age))
	_heave(age)


func _heave(age: float) -> void:
	var left: float = drawings - 1 - age
	var rests: bool = age > _down_by and left > 6.0
	if rests and _lies:
		return
	_lies = rests
	var sinking: float = clampf(left / 6.0, 0.0, 1.0)
	for i: int in _flags.size():
		var up: float = Stepped.along([0.35, 1.22, 0.94, 1.0], age) * lerpf(-1.6, 1.0, sinking)
		_flags[i].position.y = (up - 1.0) * 0.16 * size
		_flags[i].scale = Vector3.ONE * Stepped.along([0.8, 1.05, 1.0, 1.0], age)
	var t: float = age * TICK
	for i: int in _bits.size():
		var go: Vector3 = _throws[i]
		var lands: float = 2.0 * go.y / FALL
		var at: float = minf(t, lands)
		var down: float = clampf(left / 5.0, 0.0, 1.0)
		_bits[i].position = Vector3(go.x * at, maxf(0.03, go.y * at - 0.5 * FALL * at * at) - (1.0 - down) * 0.12, go.z * at)
		_bits[i].rotation = Vector3(at * 9.0 + i, at * 6.0 + i * 2.0, i)
