class_name WindFx
extends RefCounted
## What every Galewright effect is made of: thin open shapes of moving air,
## near-white lines on a pale tint you can see through, with a slate-blue
## edge. None of them closes on itself.

const MAIN := Color("bce4ee")
const LINE := Color("f2fafc")
const EDGE := Color("6f97ab")
## Strokes thrown off it: the tint, the line, the edge.
const WISPS: Array[Color] = [Color("d6eef4"), Color("f2fafc"), Color("6f97ab")]


static func paint(seed_value: int, flow: float = 12.0, tint: float = 0.30, lanes: float = 9.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://game/vfx/paint/wind.gdshader")
	m.set_shader_parameter(&"main_color", MAIN)
	m.set_shader_parameter(&"line_color", LINE)
	m.set_shader_parameter(&"edge_color", EDGE)
	m.set_shader_parameter(&"flow", flow)
	m.set_shader_parameter(&"tint", tint)
	m.set_shader_parameter(&"lanes", lanes)
	m.set_shader_parameter(&"seed", float(posmod(seed_value, 97)) * 0.71)
	return m


static func body(seed_value: int, flow: float = 12.0, tint: float = 0.30, lanes: float = 9.0) -> MeshInstance3D:
	return Paint.node(null, paint(seed_value, flow, tint, lanes))


static func wear(mi: MeshInstance3D, amount: float) -> void:
	(mi.material_override as ShaderMaterial).set_shader_parameter(&"wear", clampf(amount, 0.0, 1.0))


## Radii of a line `thick` across, fine at both ends and broadest `belly` of
## the way along.
static func taper(count: int, thick: float, belly: float = 0.4) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i: int in count:
		var u: float = float(i) / (count - 1)
		out.append(thick * 0.5 * maxf(sin(PI * 0.5 * (u / belly if u < belly else (1.0 - u) / (1.0 - belly))), 0.05))
	return out


## Whole at the head and thinned out by the tail, from `from` of the way.
static func thinning(count: int, from: float = 0.45, most: float = 0.8) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i: int in count:
		out.append(most * smoothstep(from, 1.0, float(i) / (count - 1)))
	return out


static func none(count: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(count)
	return out


## Make `mi` a crescent facing -Z, `wide` metres from horn to horn, its horns
## `deep` metres behind its middle.
static func crescent(mi: MeshInstance3D, wide: float, deep: float, thick: float, count: int = 13, flat: float = 0.45) -> void:
	var points := PackedVector3Array()
	for i: int in count:
		var s: float = 2.0 * i / (count - 1) - 1.0
		points.append(Vector3(sin(s * PI * 0.5) * wide * 0.5, 0, deep * (1.0 - cos(s * PI * 0.5))))
	Bodies.along(mi, points, taper(count, thick, 0.5), none(count), flat, Vector3.UP)


## Points of an arc round the up axis from `from` through `sweep` degrees, 0
## being -Z, whose far end is `widen` further out and `climb` higher.
static func arc(radius: float, from: float, sweep: float, high: float, climb: float = 0.0, widen: float = 0.0, count: int = 14) -> PackedVector3Array:
	var out: PackedVector3Array = Paint.arc(radius, from, sweep, count - 1, climb, widen)
	for i: int in out.size():
		out[i].y += high
	return out
