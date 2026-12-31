class_name Toon
extends RefCounted
## Builds the materials every lane uses, so the look is decided in one place.

const TOON: Shader = preload("res://game/vfx/toon.gdshader")
const OUTLINE: Shader = preload("res://game/vfx/outline.gdshader")
const PAINTED: Shader = preload("res://game/vfx/painted.gdshader")

const LINE_SILHOUETTE: float = 3.0
const LINE_FINE: float = 1.5


## Two-tone material with an inverted-hull line. Only use the built-in line on
## meshes with smooth normals; for faceted meshes pass outline_px = 0 and add
## Shapes.hull_instance() instead.
static func material(base: Color, shadow: Color = Color(0, 0, 0, 0),
		outline_px: float = LINE_SILHOUETTE) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TOON
	m.set_shader_parameter(&"base_color", base)
	m.set_shader_parameter(&"shadow_color", shadow if shadow.a > 0.0 else shadow_of(base))
	if outline_px > 0.0:
		m.next_pass = outline(line_of(base), outline_px)
	return m


static func outline(color: Color, width_px: float = LINE_SILHOUETTE) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = OUTLINE
	# As its stone turns to glass the shell has to be under it. Drawn after it,
	# the whole stone is black for as long as there is any ink.
	m.render_priority = -1
	m.set_shader_parameter(&"line_color", color)
	m.set_shader_parameter(&"width_px", width_px)
	return m


static func painted(color_a: Color, color_b: Color, scale: float = 0.35) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PAINTED
	m.set_shader_parameter(&"color_a", color_a)
	m.set_shader_parameter(&"color_b", color_b)
	m.set_shader_parameter(&"scale", scale)
	return m


## Flat colour with no lighting, for effects.
static func flat(color: Color, double_sided: bool = true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## The cool shadow tone for a fill colour: darker, a little bluer.
static func shadow_of(base: Color) -> Color:
	var c := Color.from_hsv(fposmod(base.h + (0.03 if base.h < 0.55 else -0.02), 1.0),
		minf(1.0, base.s * 1.15 + 0.08), base.v * 0.62)
	return c.lerp(Color(0.25, 0.22, 0.45), 0.18)


## Line colour: a dark tint of the fill beneath, never pure black.
static func line_of(base: Color) -> Color:
	return Color.from_hsv(base.h, minf(1.0, base.s * 0.9 + 0.1), base.v * 0.22 + 0.04)
