## The Stonewright's drawn effects: cut stone, broken paving, dust put down
## with a dry brush. The rock is matte, darker than the floor and inked, with
## pale chipped edges; the dust and what is torn up are the arena's own sand
## in clods.
class_name EarthFx
extends RefCounted

const STONE_SHADER: Shader = preload("res://game/vfx/paint/stone.gdshader")
const LINE_SHADER: Shader = preload("res://game/characters/rig/drawn_line.gdshader")
const STONE: Color = EarthStone.STONE
const STONE_TONES: Array[Color] = [STONE, Color("a8967a"), Color("594a38"), Color("3a2f24")]
## The floor, torn up: packed sand, paler than the rock under it, and the
## white and the black plaster of the disc in the middle.
const PAVING_TONES: Array[Color] = [Color("d6a76e"), Color("e6c08c"), Color("a5733f"), Color("63432a")]
const WHITE_TONES: Array[Color] = [Color("cfbb96"), Color("e4d5b8"), Color("93795a"), Color("584636")]
const BLACK_TONES: Array[Color] = [Color("3c352d"), Color("5a5147"), Color("241f1b"), Color("16120f")]
## Radius of the disc, metres: `disc` in game/arena/paint/sand.gdshader.
const DISC: float = 5.9
## A paler stratum through the rock.
const BAND := Color("8c7a62")
const BAND_SHADOW := Color("55473a")
const LINE := Color("2a1f1b")
## Dust off a sand floor: the paint, its light and its dark.
const DUST := Color("d9c39a")
const DUST_TONES: Array[Color] = [DUST, Color("f0e2c2"), Color("b79a6c")]
const CRACK := Color("3b2c27")
## Drawings that broken stone lies about before the floor takes it back.
const LINGER: int = 38
## How many ways the paler stratum can run through a stone.
const BANDINGS: int = 7


## Stone paints and outline pens already mixed. Every stone with the same
## look shares one, so a pillar of eight stones mixes nothing.
static var _paints: Dictionary[String, ShaderMaterial] = {}
static var _pens: Dictionary[int, ShaderMaterial] = {}


## Banded stone. `size` is the stone's rough radius in the metres its mesh
## was cut in, so that a cobble and a pillar both carry a band of a sensible
## width. `bands` 0 gives plain stone. Shared: do not change what you get.
static func material(seed_value: int, size: float, _def: ElementDef = null, bands: float = 1.0,
		upright: bool = false, tint: float = 0.0) -> ShaderMaterial:
	var variant: int = posmod(seed_value, BANDINGS)
	size = snappedf(size, 0.1)
	var key: String = "%d %.1f %.1f %s %.2f" % [variant if bands > 0.0 else 0, size, bands, upright, tint]
	if _paints.has(key):
		return _paints[key]
	var m: ShaderMaterial = _stone_paint(STONE_TONES, size, tint)
	_paints[key] = m
	m.set_shader_parameter(&"band_color", BAND)
	m.set_shader_parameter(&"band_light", BAND.lerp(EarthStone.DUST, 0.5))
	m.set_shader_parameter(&"band_shade", BAND_SHADOW)
	var axis := Vector3(DrawnFx.rnd(variant, 11) - 0.5, 1.0 if upright else DrawnFx.rnd(variant, 12) + 0.25,
		DrawnFx.rnd(variant, 13) - 0.5)
	if upright:
		axis = Vector3(axis.x * 0.5, 1.0, axis.z * 0.5)
	m.set_shader_parameter(&"band_axis", axis.normalized())
	m.set_shader_parameter(&"band_half", size * 0.19 * bands)
	m.set_shader_parameter(&"band_gap", size * 0.78)
	m.set_shader_parameter(&"band_at", (DrawnFx.rnd(variant, 14) - 0.75) * size * 0.5)
	return m


## What the floor of the arena is made of at a place in the world. The disc
## is painted by sand.gdshader, and its two halves are found the same way here.
static func floor_at(place: Vector3) -> Array[Color]:
	var q := Vector2(place.x, -place.z) / DISC
	if q.length() > 1.0:
		return PAVING_TONES
	var up: float = q.distance_to(Vector2(0.0, 0.5))
	var down: float = q.distance_to(Vector2(0.0, -0.5))
	var side: float = maxf(minf(q.x, up - 0.5), 0.5 - down)
	side = maxf(minf(side, down - 0.155), 0.155 - up)
	return BLACK_TONES if side > 0.0 else WHITE_TONES


## The floor under something, which may not be standing anywhere yet.
static func floor_under(node: Node3D) -> Array[Color]:
	return floor_at(node.global_position) if node.is_inside_tree() else PAVING_TONES


## The torn up floor. `size` as for material().
static func paving(size: float, tones: Array[Color] = PAVING_TONES) -> ShaderMaterial:
	var key: String = "paving %.2f %s" % [size, tones[0].to_html(false)]
	if not _paints.has(key):
		_paints[key] = _stone_paint(tones, size)
	return _paints[key]


static func _stone_paint(tones: Array[Color], size: float, tint: float = 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = STONE_SHADER
	for i: int in 4:
		m.set_shader_parameter([&"base_color", &"light_color", &"shade_color", &"deep_color"][i], tones[i].darkened(tint))
	m.set_shader_parameter(&"ink_color", LINE)
	m.set_shader_parameter(&"size", size)
	return m


## The ink round a stone `size` metres big.
static func pen(size: float) -> ShaderMaterial:
	var millimetres: int = roundi(clampf(size * 45.0, 6.0, 21.0))
	if not _pens.has(millimetres):
		var line := ShaderMaterial.new()
		line.shader = LINE_SHADER
		line.set_shader_parameter(&"line_color", LINE)
		line.set_shader_parameter(&"width_m", millimetres * 0.001)
		line.set_shader_parameter(&"min_px", 1.3)
		line.set_shader_parameter(&"max_px", 10.0)
		# Stone comes up through the floor, so what is still under it stays there.
		line.set_shader_parameter(&"floor_height", -50.0)
		_pens[millimetres] = line
	return _pens[millimetres]


## Painted stone and its outline, as one node. `made` comes from Facets, and
## `paint` is for a stone a metre big: both are scaled to size here. `size` is
## how big it ends up, for the weight of its line.
static func piece(made: Array, paint: ShaderMaterial, size: float) -> Node3D:
	var node := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.name = "Stone"
	mi.mesh = made[0]
	mi.scale = made[2]
	mi.material_override = paint
	node.add_child(mi)
	var hull := MeshInstance3D.new()
	hull.name = "Line"
	hull.mesh = made[1]
	hull.scale = made[2]
	hull.material_override = pen(size)
	hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(hull)
	return node


## A rounded stone with its faces cut flat.
static func stone(radius: float, seed_value: int, squash: Vector3 = Vector3.ONE, def: ElementDef = null,
		bands: float = 1.0, _roughness: float = 0.3) -> Node3D:
	if radius < 0.11:
		return shard(radius * 1.5, seed_value, def, bands > 0.0)
	return piece(Facets.boulder(radius, seed_value, squash, 13 if radius < 0.32 else 30), material(seed_value, 1.0, def, bands), radius)


## A quarried block, for slabs, pillars and walls: knocked a little out of
## true, corners split off, one paler stratum running through it.
static func block(size: Vector3, seed_value: int, def: ElementDef = null, tint: float = 0.0,
		bands: float = 1.0) -> Node3D:
	var rough: float = maxf(size.y, minf(size.x, size.z)) * 0.6
	var made: Array = Facets.block(size, seed_value)
	return piece(made, material(seed_value, rough / (made[2] as Vector3).y, def, bands, true, tint), rough)


## A splinter. With `banded` it has a streak of the trade's stone in it. With
## `of_floor` it is a bit of the floor instead, in those tones.
static func shard(size: float, seed_value: int, def: ElementDef = null, banded: bool = false, of_floor: Array[Color] = []) -> Node3D:
	var paint: ShaderMaterial = paving(1.0, of_floor) if not of_floor.is_empty() else material(seed_value, 1.0, def, 1.3 if banded else 0.0)
	return piece(Facets.shard(size, seed_value), paint, size)


## A slab of the floor, broken off.
static func flag(wide: float, thick: float, seed_value: int, of_floor: Array[Color] = PAVING_TONES) -> Node3D:
	return piece(Facets.flag(wide, thick, seed_value), paving(0.55, of_floor), wide * 0.5)


## A few loose chips, for the foot of anything that has just come up.
static func chips(count: int, spread: float, size: float, seed_value: int, def: ElementDef = null, of_floor: Array[Color] = PAVING_TONES) -> Node3D:
	var node := Node3D.new()
	for i: int in count:
		var a: float = TAU * (i + DrawnFx.rnd(seed_value, i + 30)) / count
		var chip: Node3D = shard(size * (0.9 + 1.0 * DrawnFx.rnd(seed_value, i + 31)), seed_value + i * 7, def, i % 3 == 0, of_floor if i % 3 == 1 else ([] as Array[Color]))
		chip.position = Vector3(cos(a), 0, sin(a)) * spread * (0.75 + 0.5 * DrawnFx.rnd(seed_value, i + 32)) + Vector3(0, size * 0.35, 0)
		chip.rotation = Vector3(DrawnFx.rnd(seed_value, i + 33), DrawnFx.rnd(seed_value, i + 34), 0) * TAU
		node.add_child(chip)
	return node


## Open cracks in every stone under `node`: 0 is sound, 1 about to fall apart.
static func crack(node: Node, amount: float) -> void:
	for child: Node in node.get_children():
		var mi := child as MeshInstance3D
		var paint: ShaderMaterial = mi.material_override as ShaderMaterial if mi != null else null
		if paint != null and paint.shader == STONE_SHADER:
			mi.set_instance_shader_parameter(&"cracked", amount)
		crack(child, amount)


## Three paints for a stroke of grit: pale chippings with rock in them.
static func grit() -> Array[Color]:
	return [EarthStone.DUST, DUST_TONES[1], STONE]


## Three paints for a stroke of the rock itself.
static func rock() -> Array[Color]:
	return [STONE, EarthStone.DUST, EarthStone.STONE_SHADOW]
