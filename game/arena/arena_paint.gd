class_name ArenaPaint
extends RefCounted
## The arena's paint box: one named material for each kind of surface, made
## once per arena and shared by every piece that uses it.

const STONE: Shader = preload("res://game/arena/paint/stone.gdshader")
const BED: Shader = preload("res://game/arena/paint/bed.gdshader")
const WATER: Shader = preload("res://game/arena/paint/water.gdshader")
const FALL: Shader = preload("res://game/arena/paint/fall.gdshader")
const CLOTH: Shader = preload("res://game/arena/paint/cloth.gdshader")
const CROWD: Shader = preload("res://game/arena/paint/crowd.gdshader")
const SKY: Shader = preload("res://game/arena/paint/sky.gdshader")
const FLAME: Shader = preload("res://game/arena/paint/flame.gdshader")
const GRASS: Shader = preload("res://game/arena/paint/grass.gdshader")
const DRIFT: Shader = preload("res://game/arena/paint/drift.gdshader")
const BRUSH: Texture2D = preload("res://game/arena/paint/brush.webp")
const CLOUDS: Texture2D = preload("res://game/arena/paint/clouds.webp")

## Ink on cover: a dark brown taken from the stone, never black.
const STONE_INK := Color(0.255, 0.185, 0.150)
const TIMBER_INK := Color(0.205, 0.130, 0.110)

## Cloths thrown over the low walls. One each, so a player can tell the
## walls apart; all quieter than any element's colour.
const CLOTHS: Array[Color] = [
	Color(0.790, 0.560, 0.430), Color(0.560, 0.640, 0.620), Color(0.740, 0.670, 0.700),
	Color(0.700, 0.500, 0.450), Color(0.800, 0.710, 0.520), Color(0.610, 0.620, 0.470),
]


static func make(shader: Shader, values: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	if shader in [STONE, BED, WATER, FALL, CLOTH, SKY, DRIFT]:
		m.set_shader_parameter(&"brush", BRUSH)
	if shader == SKY:
		m.set_shader_parameter(&"clouds", CLOUDS)
	for key: String in values:
		m.set_shader_parameter(StringName(key), values[key])
	return m


static func paving() -> ShaderMaterial:
	return make(STONE, {
		"dark": Color("d3b585"), "mid": Color("e1c797"), "pale": Color("eed8a9"),
		"lip_light": Color("f8e8bf"), "lip_dark": Color("9a7e60"),
		"floor_wear": 1.0, "dabs": 0.38, "broad": 0.46, "streaks": 0.26, "cracks": 0.42, "worn_rim": 0.34,
		"growth": 0.8, "bounce": 0.0, "haze_most": 0.22,
	})


static func masonry() -> ShaderMaterial:
	return make(STONE, {
		"dark": Color("c6a676"), "mid": Color("d8ba88"), "pale": Color("e6cb9b"),
		"lip_light": Color("f3dfb2"), "lip_dark": Color("8b7056"),
		"tide": 1.15, "bounce": 0.36,
	})


static func seating() -> ShaderMaterial:
	return make(STONE, {
		"dark": Color("bf9f73"), "mid": Color("d0b182"), "pale": Color("dfc392"),
		"lip_light": Color("ecd6a8"), "lip_dark": Color("8f745a"),
		"growth": 0.5, "bounce": 0.0, "dabs": 0.34,
	})


## Stone that stands on the fighting floor: a little cooler and greyer than
## the wall behind it, with stronger edges, so it comes forward.
static func cover_stone() -> ShaderMaterial:
	return make(STONE, {
		"dark": Color("b3a083"), "mid": Color("c9b594"), "pale": Color("dcc9a6"),
		"lip_light": Color("f4e6c6"), "lip_dark": Color("7d6853"),
		"dabs": 0.34, "broad": 0.16, "streaks": 0.22, "cracks": 0.45, "worn_rim": 0.30, "brush_scale": 0.38,
		"bounce": 0.10, "sun_graze": 0.14, "haze_most": 0.20,
	})


static func timber(near: bool = true) -> ShaderMaterial:
	return make(STONE, {
		"dark": Color("6f4a35") if near else Color("8d6a4b"), "mid": Color("8a5f42") if near else Color("a98360"),
		"pale": Color("a87a55") if near else Color("c39d74"),
		"lip_light": Color("cfa276") if near else Color("dcbd92"), "lip_dark": Color("4b3029") if near else Color("6f523d"),
		"streaks": 0.65, "cracks": 0.3, "growth": 0.0, "brush_scale": 0.8, "bounce": 0.0,
		"haze_most": 0.2 if near else 0.62, "haze_to": 70.0 if near else 62.0,
	})


## Things beyond the rim. Hazed hard, so they stay behind everything.
static func far_away(dark: Color, mid: Color, light: Color, haze: float = 0.5) -> ShaderMaterial:
	return make(STONE, {
		"dark": dark, "mid": mid, "pale": light, "lip_light": light.lightened(0.25), "lip_dark": dark.darkened(0.3),
		"brush_scale": 0.09, "cracks": 0.0, "growth": 0.0, "bounce": 0.0, "worn_rim": 0.2,
		"haze_from": 20.0, "haze_to": 62.0, "haze_most": haze, "sun_graze": -0.12,
	})


static func cloth(base: Color, stripe: Color, stripes: float, phase: float, is_awning: bool) -> ShaderMaterial:
	return make(CLOTH, {
		"cloth": base, "stripe": stripe, "stripes": stripes, "phase": phase,
		"awning": 1.0 if is_awning else 0.0, "sway": 0.13 if is_awning else 0.035,
	})
