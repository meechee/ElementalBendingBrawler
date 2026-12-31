class_name FireFx
extends RefCounted
## What every Emberwright effect is made of: pointed bodies of flame, orange
## with a yellow heart and an ember-red edge, that run the way they were
## thrown and lean up as they go.

const MAIN := Color("f07a28")
const CORE := Color("ffd447")
const DARK := Color("9a2e14")
## The very middle of it.
const HOT := Color("fff3c0")
## Sparks and strokes thrown off it: the body's orange, the heart, the ember.
const SPARKS: Array[Color] = [Color("f07a28"), Color("ffd447"), Color("9a2e14")]
## What it leaves on the floor.
const SCORCH: Array[Color] = [Color("5a3524"), Color("9a5a34"), Color("3a231b")]
## Points a tongue is drawn through.
const POINTS: int = 12

static var _glow: QuadMesh


static func paint(seed_value: int, flow: float = 9.0, licks: float = 0.55, fine: float = 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://game/vfx/paint/fire.gdshader")
	m.set_shader_parameter(&"main_color", MAIN)
	m.set_shader_parameter(&"core_color", CORE)
	m.set_shader_parameter(&"dark_color", DARK)
	m.set_shader_parameter(&"hot_color", HOT)
	m.set_shader_parameter(&"flow", flow)
	m.set_shader_parameter(&"licks", licks)
	m.set_shader_parameter(&"fine", fine)
	m.set_shader_parameter(&"seed", float(posmod(seed_value, 97)) * 0.83)
	return m


static func body(seed_value: int, flow: float = 9.0, licks: float = 0.55, fine: float = 1.0) -> MeshInstance3D:
	return Paint.node(null, paint(seed_value, flow, licks, fine))


static func wear(mi: MeshInstance3D, amount: float) -> void:
	(mi.material_override as ShaderMaterial).set_shader_parameter(&"wear", clampf(amount, 0.0, 1.0))


## Run out thin instead of being eaten, which small scraps do too finely.
static func thin(mi: MeshInstance3D, amount: float) -> void:
	(mi.material_override as ShaderMaterial).set_shader_parameter(&"path_share", 1.0 - clampf(amount, 0.0, 1.0))


## Radii of a tongue, tip first: a point, its broadest part `belly` of the way
## back, and `root` of that at the root.
static func tongue(count: int, thick: float, belly: float = 0.45, root: float = 0.3) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i: int in count:
		var u: float = float(i) / (count - 1)
		var full: float = sin(PI * 0.5 * pow(u / belly, 0.9)) if u < belly else lerpf(1.0, root, smoothstep(belly, 1.0, u))
		out.append(thick * 0.5 * maxf(full, 0.03))
	return out


## The heart is towards the root.
static func heat(count: int, most: float = 0.8) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i: int in count:
		out.append(most * smoothstep(0.15, 0.75, float(i) / (count - 1)))
	return out


## Make `mi` a tongue from `root` out to `tip` that bends up on the way by
## `rise` metres and sideways by `lean`, and winds a little, the way flame
## does, so that its end hooks over.
static func throw(mi: MeshInstance3D, root: Vector3, tip: Vector3, thick: float, rise: float = 0.0, lean: Vector3 = Vector3.ZERO,
		belly: float = 0.45, flat: float = 0.7, hot: float = 0.8) -> void:
	var points := PackedVector3Array()
	var way: Vector3 = tip - root
	var side: Vector3 = way.cross(Vector3.UP)
	var out: Vector3 = side.normalized() if side.length_squared() > 0.0001 else Vector3.RIGHT
	var over: Vector3 = out.cross(way).normalized() if way.length_squared() > 0.0001 else Vector3.UP
	var turn: float = Stepped.picture() * 0.9 + mi.get_index() * 1.7
	var winds: float = 0.13 * way.length()
	for i: int in POINTS:
		var s: float = 1.0 - float(i) / (POINTS - 1)
		points.append(root.lerp(tip, s) + Vector3.UP * rise * s * s + lean * s * s
			+ (over * sin(s * 5.6 - turn) + out * 0.6 * cos(s * 4.4 - turn * 0.8)) * winds * s)
	Bodies.along(mi, points, tongue(POINTS, thick, belly), heat(POINTS, hot), flat,
		Vector3.UP if side.length_squared() > 0.0001 else Vector3.BACK)


## Bright scraps that fly on out of a flame, thin and quick, and go out red.
static func sparks(fire: FlameField, from: Vector3, speed: Vector3, count: int, seed_value: int) -> void:
	for i: int in count:
		var off := Vector3(DrawnFx.rnd(seed_value, i) - 0.5, DrawnFx.rnd(seed_value, i + 30) - 0.3, DrawnFx.rnd(seed_value, i + 60) - 0.5)
		fire.lick(from + off * 0.3, (speed + off * speed.length() * 1.3) * lerpf(0.5, 1.2, DrawnFx.rnd(seed_value, i + 90)),
			lerpf(0.05, 0.11, DrawnFx.rnd(seed_value, i + 120)), lerpf(0.35, 0.75, DrawnFx.rnd(seed_value, i + 150)), 1.0, 1.2, 2.2, 1.5)


## The light in the air round a flame: a soft card, `wide` metres across.
static func halo(wide: float, strength: float) -> MeshInstance3D:
	if _glow == null:
		_glow = QuadMesh.new()
		_glow.size = Vector2.ONE
	var m := ShaderMaterial.new()
	m.shader = preload("res://game/vfx/paint/halo.gdshader")
	m.set_shader_parameter(&"strength", strength)
	var mi: MeshInstance3D = Paint.node(_glow, m)
	mi.scale = Vector3.ONE * wide
	return mi
