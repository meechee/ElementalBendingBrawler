class_name WaterFx
extends RefCounted
## What every Tidewright effect is made of: one body of deep blue water with
## foam only where it breaks, and splashes painted in the same three tones.

const MAIN := Color("2168b8")
const LIGHT := Color("7db8dc")
const FOAM := Color("f4f7f0")
const DARK := Color("143a78")
const INK := Color("0e2150")
## Strokes thrown off it: the body's blue, a lighter one, the navy.
const SPRAY: Array[Color] = [LIGHT, FOAM, MAIN]
## Lines on the floor behind something that skims it.
const FILM: Array[Color] = [LIGHT, FOAM, MAIN]


static func paint(seed_value: int, flow: float = 5.0, line: float = 0.16) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://game/vfx/paint/water.gdshader")
	m.set_shader_parameter(&"main_color", MAIN)
	m.set_shader_parameter(&"foam_color", FOAM)
	m.set_shader_parameter(&"dark_color", DARK)
	m.set_shader_parameter(&"light_color", LIGHT)
	m.set_shader_parameter(&"ink_color", INK)
	m.set_shader_parameter(&"flow", flow)
	m.set_shader_parameter(&"line", line)
	m.set_shader_parameter(&"seed", float(posmod(seed_value, 97)) * 0.61)
	return m


static func body(seed_value: int, flow: float = 5.0) -> MeshInstance3D:
	return Paint.node(null, paint(seed_value, flow))


## For small ones: too little room for crests or more than a line or two.
static func fine(mi: MeshInstance3D) -> void:
	var m: ShaderMaterial = mi.material_override
	m.set_shader_parameter(&"crests", 0.0)
	m.set_shader_parameter(&"curling", 0.0)
	m.set_shader_parameter(&"lanes", 0.7)


static func wear(mi: MeshInstance3D, amount: float) -> void:
	var worn: float = clampf(amount, 0.0, 1.0)
	var m: ShaderMaterial = mi.material_override
	m.set_shader_parameter(&"wear", worn)
	m.set_shader_parameter(&"path_share", 1.0 - 0.6 * worn)


## Run out thin without breaking up, which small things do too finely to see.
static func thin(mi: MeshInstance3D, amount: float) -> void:
	(mi.material_override as ShaderMaterial).set_shader_parameter(&"path_share", 1.0 - clampf(amount, 0.0, 1.0))


## Radii for a ribbon `thick` across at its belly, fine at both ends.
static func ribbon_radii(count: int, thick: float, belly: float = 0.45) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i: int in count:
		var u: float = float(i) / (count - 1)
		var full: float = sin(PI * (0.5 * u / belly if u < belly else 0.5 + 0.5 * (u - belly) / (1.0 - belly)))
		out.append(thick * 0.5 * (0.16 + 0.84 * full))
	return out


## Foam on the first part of the length (the tip) and none on the rest.
static func tip_foam(count: int, share: float = 0.14, amount: float = 0.95) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i: int in count:
		out.append(amount * (1.0 - smoothstep(share * 0.5, share, float(i) / (count - 1))))
	return out
