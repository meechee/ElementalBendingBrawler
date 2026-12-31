class_name ArenaPaint
extends RefCounted
## The arena's paint box: one named material for each kind of surface, made
## once per arena and shared by every piece that uses it.

const STONE: Shader = preload("res://game/arena/paint/stone.gdshader")
const SAND: Shader = preload("res://game/arena/paint/sand.gdshader")
const BED: Shader = preload("res://game/arena/paint/bed.gdshader")
const ROOF: Shader = preload("res://game/arena/paint/roof.gdshader")
const CLOTH: Shader = preload("res://game/arena/paint/cloth.gdshader")
const CROWD: Shader = preload("res://game/arena/paint/crowd.gdshader")
const SKY: Shader = preload("res://game/arena/paint/sky.gdshader")
const FLAME: Shader = preload("res://game/arena/paint/flame.gdshader")
const GLOW: Shader = preload("res://game/arena/paint/glow.gdshader")
const GRASS: Shader = preload("res://game/arena/paint/grass.gdshader")
const DRIFT: Shader = preload("res://game/arena/paint/drift.gdshader")
const BRUSH: Texture2D = preload("res://game/arena/paint/brush.webp")
const CLOUDS: Texture2D = preload("res://game/arena/paint/clouds.webp")
const FLOOR: Texture2D = preload("res://game/arena/paint/floor.webp")
const CRACKS: Texture2D = preload("res://game/arena/paint/cracks.webp")
const PEOPLE: Texture2D = preload("res://game/arena/paint/crowd.webp")

## Ink: dark browns taken from each material, never black.
const STONE_INK := Color(0.115, 0.095, 0.080)
const LACQUER_INK := Color(0.130, 0.040, 0.040)
const BRONZE_INK := Color(0.115, 0.075, 0.035)
## Ink on things behind the fight: paler, so cover and fighters stay in front.
const BACK_INK := Color(0.150, 0.135, 0.115)
const TOWN_INK := Color(0.155, 0.150, 0.150)

## Where the rim smoulders: angle in degrees, metres from the centre. The
## models have a crack at each (EMBERS in art/arena/build_quarrelstone.py).
const EMBERS: Array[Vector2] = [
	Vector2(22, 17.1), Vector2(69, 16.5), Vector2(118, 17.2), Vector2(161, 16.6),
	Vector2(203, 17.0), Vector2(247, 16.6), Vector2(293, 17.2), Vector2(338, 16.5),
]


static func make(shader: Shader, values: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	if shader in [STONE, SAND, BED, ROOF, CLOTH, SKY, DRIFT]:
		m.set_shader_parameter(&"brush", BRUSH)
	match shader:
		SKY:
			m.set_shader_parameter(&"clouds", CLOUDS)
		SAND:
			m.set_shader_parameter(&"marks", FLOOR)
			m.set_shader_parameter(&"cracks", CRACKS)
		CROWD:
			m.set_shader_parameter(&"people", PEOPLE)
	for key: String in values:
		m.set_shader_parameter(StringName(key), values[key])
	return m


static func _embers() -> PackedVector3Array:
	var out := PackedVector3Array()
	for e: Vector2 in EMBERS:
		var a: float = deg_to_rad(e.x)
		out.append(Vector3(sin(a) * e.y, cos(a) * e.y, 1.05))
	return out


static func sand() -> ShaderMaterial:
	return make(SAND)


static func bed() -> ShaderMaterial:
	return make(BED, {"embers": _embers()})


const GREY_GREEN: Dictionary = {
	"dark": Color("504c36"), "mid": Color("6b6648"), "pale": Color("878060"),
	"lip_light": Color("a89f79"), "lip_dark": Color("28241a"), "edges": 0.6,
	"moss": Color("6d7347"), "moss_dark": Color("4a5133"),
}


static func _stone(values: Dictionary) -> ShaderMaterial:
	return make(STONE, GREY_GREEN.merged(values, true))


## The broken flagstones between the sand and the wall.
static func flagstones() -> ShaderMaterial:
	return _stone({"dabs": 0.36, "broad": 0.34, "streaks": 0.30, "cracks": 0.55, "worn_rim": 0.34,
		"growth": 0.35, "bounce": 0.0, "rust": 0.9, "burnt": 1.0, "firelit": 0.15, "embers": _embers(), "haze_most": 0.05})


## The low wall, its piers and the alcoves.
static func masonry() -> ShaderMaterial:
	return _stone({"rust": 0.6, "bounce": 0.35, "growth": 0.6, "firelit": 0.09, "haze_most": 0.04})


## Benches, stairs and the rear wall: the same stone, in shade all day.
static func seating() -> ShaderMaterial:
	return _stone({"dark": Color("3d4032"), "mid": Color("4f5340"), "pale": Color("62664f"), "lip_light": Color("7f8265"), "edges": 0.45,
		"growth": 0.6, "rust": 0.25, "bounce": 0.0, "dabs": 0.34, "gloom": 0.92, "dusk": 1.0, "firelit": 0.05, "haze_most": 0.05})


## Stone that stands on the fighting floor: paler and sharper than the wall
## behind it, so it comes forward.
static func cover_stone() -> ShaderMaterial:
	return _stone({"dark": Color("5f5a43"), "mid": Color("7f785b"), "pale": Color("9e9674"), "lip_light": Color("c5bb93"), "lip_dark": Color("30291d"), "edges": 0.62,
		"dabs": 0.36, "broad": 0.16, "streaks": 0.24, "cracks": 0.55, "worn_rim": 0.30, "brush_scale": 0.38,
		"bounce": 0.10, "sun_graze": 0.14, "growth": 0.5, "rust": 0.6, "haze_most": 0.05})


static func lacquer(dark := Color("5a1c16"), mid := Color("78291f"), pale := Color("953c2c")) -> ShaderMaterial:
	return make(STONE, {"dark": dark, "mid": mid, "pale": pale, "lip_light": Color("b8674a"), "lip_dark": Color("2e0e0c"),
		"brush_scale": 0.55, "streaks": 0.5, "dabs": 0.5, "broad": 0.25, "cracks": 0.35, "worn_rim": 0.0, "growth": 0.0,
		"chips": 1.0, "bounce": 0.15, "haze_most": 0.08})


## The tall columns round the rim: the same red with more weather in it.
static func old_lacquer() -> ShaderMaterial:
	return lacquer(Color("48170f"), Color("642218"), Color("7f3324"))


## The dragons: carved in a red clay a little paler than their columns.
static func carving() -> ShaderMaterial:
	return make(STONE, {"dark": Color("67382a"), "mid": Color("8a523d"), "pale": Color("a86e52"), "lip_light": Color("cf9c74"), "lip_dark": Color("2f130f"),
		"brush_scale": 0.6, "dabs": 0.30, "broad": 0.12, "streaks": 0.15, "cracks": 0.2, "worn_rim": 0.15, "growth": 0.0,
		"scales": 11.0, "bounce": 0.2, "tucked": 1.0, "haze_most": 0.08})


static func bronze() -> ShaderMaterial:
	return make(STONE, {"dark": Color("382a13"), "mid": Color("5a4420"), "pale": Color("7f6330"), "lip_light": Color("c99c4e"), "lip_dark": Color("2a1d0d"),
		"brush_scale": 0.9, "streaks": 0.35, "dabs": 0.45, "broad": 0.1, "cracks": 0.0, "worn_rim": 0.0, "growth": 0.0,
		"bounce": 0.35, "tucked": 1.0, "haze_most": 0.05})


static func coals() -> ShaderMaterial:
	return make(STONE, {"dark": Color("7a1f12"), "mid": Color("d4481c"), "pale": Color("ffa03a"), "lip_light": Color("ffdf8a"),
		"lip_dark": Color("43151d"), "growth": 0.0, "tucked": 0.0, "cracks": 0.0, "brush_scale": 1.2, "bounce": 0.6})


static func timber() -> ShaderMaterial:
	return make(STONE, {"dark": Color("4c3222"), "mid": Color("6a4830"), "pale": Color("8a6343"), "lip_light": Color("b18a60"), "lip_dark": Color("2a1a12"),
		"streaks": 0.65, "cracks": 0.3, "growth": 0.0, "brush_scale": 0.8, "bounce": 0.0, "haze_most": 0.08})


## The doors: tone 0 is iron, the middle old planks, the top red lacquer.
static func door() -> ShaderMaterial:
	return make(STONE, {"dark": Color("33211a"), "mid": Color("6d2c22"), "pale": Color("93382a"), "lip_light": Color("b36a45"), "lip_dark": Color("190f0c"),
		"streaks": 0.2, "dabs": 0.16, "broad": 0.0, "cracks": 0.2, "growth": 0.0, "brush_scale": 0.8, "bounce": 0.0, "gloom": 0.4, "haze_most": 0.05})


## The town beyond the stands.
static func town_red() -> ShaderMaterial:
	return make(STONE, {"dark": Color("26231f"), "mid": Color("5f281e"), "pale": Color("853b2b"), "lip_light": Color("a96544"), "lip_dark": Color("20120f"),
		"brush_scale": 0.12, "dabs": 0.12, "broad": 0.0, "streaks": 0.1, "cracks": 0.0, "growth": 0.0, "bounce": 0.0, "worn_rim": 0.0,
		"tucked": 0.9, "gloom": 0.6, "haze_from": 24.0, "haze_to": 80.0, "haze_most": 0.14})


static func town_trim() -> ShaderMaterial:
	return make(STONE, {"dark": Color("5f5a40"), "mid": Color("807852"), "pale": Color("a39768"), "lip_light": Color("c7b983"), "lip_dark": Color("3b3a2f"),
		"brush_scale": 0.15, "dabs": 0.3, "broad": 0.1, "cracks": 0.0, "growth": 0.0, "bounce": 0.0, "worn_rim": 0.0,
		"haze_from": 24.0, "haze_to": 80.0, "haze_most": 0.14})


## What the town's houses stand on: a plain box, so its paint is one tone.
static func town_wall() -> ShaderMaterial:
	return make(STONE, {"dark": Color("3f4133"), "mid": Color("3f4133"), "pale": Color("4b4d3c"), "lip_light": Color("4b4d3c"), "lip_dark": Color("3f4133"),
		"dabs": 0.0, "broad": 0.3, "streaks": 0.0, "cracks": 0.0, "growth": 0.0, "bounce": 0.0, "worn_rim": 0.0, "tucked": 0.0, "edges": 0.0, "haze_most": 0.14})


static func leaves() -> ShaderMaterial:
	return make(STONE, {"dark": Color("4d6b5d"), "mid": Color("66866f"), "pale": Color("88a583"), "lip_light": Color("a9c19b"), "lip_dark": Color("3c5549"),
		"brush_scale": 0.09, "cracks": 0.0, "growth": 0.0, "bounce": 0.0, "worn_rim": 0.2, "haze_from": 20.0, "haze_to": 62.0, "haze_most": 0.42, "sun_graze": -0.12})


static func pennant(phase: float) -> ShaderMaterial:
	return make(CLOTH, {"phase": phase})


## A torn banner thrown over a low wall. Plain, so it is not read as a mark.
static func drape(base: Color, phase: float) -> ShaderMaterial:
	return make(CLOTH, {"cloth": base, "fold_dark": base.darkened(0.42), "faded": base.lightened(0.12), "torn": 0.0, "sway": 0.03, "phase": phase})
