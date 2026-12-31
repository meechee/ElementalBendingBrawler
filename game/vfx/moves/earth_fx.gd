## The Stonewright's drawn effects: cut stone, broken paving, dust put down
## with a dry brush. The rock is warm grey stone banded with malachite; the
## green belongs to the trade, the grey to the ground it came out of.
class_name EarthFx
extends RefCounted

const STONE_SHADER: Shader = preload("res://game/vfx/paint/stone.gdshader")
const LINE_SHADER: Shader = preload("res://game/characters/rig/drawn_line.gdshader")
const STONE: Color = EarthStone.STONE
const STONE_TONES: Array[Color] = [STONE, Color("bfb198"), Color("665d5b"), Color("454147")]
## Paving, torn up: the arena floor's own colours, paler and warmer than the
## rock under it.
const PAVING_TONES: Array[Color] = [Color("e2c08d"), Color("f0d6a6"), Color("a98a68"), Color("7c6a5e")]
const BAND := Color("2fa36b")
const BAND_SHADOW := Color("1e4d3b")
const LINE := Color("2a1f1b")
## Dust carries a little moss, so even a puff says whose it is. The paint,
## its light and its dark.
const DUST := Color("d8cda6")
const DUST_TONES: Array[Color] = [DUST, Color("ece4c4"), Color("b7ab84")]
const CRACK := Color("3b2c27")
## Drawings that broken stone lies about before the floor takes it back.
const LINGER: int = 38


## Banded stone. `size` is the stone's rough radius, so that a cobble and a
## pillar both carry a band of a sensible width. `bands` 0 gives plain stone.
static func material(seed_value: int, size: float, def: ElementDef = null, bands: float = 1.0,
		upright: bool = false, tint: float = 0.0) -> ShaderMaterial:
	var m: ShaderMaterial = _stone_paint(STONE_TONES, size, tint)
	var main: Color = def.main if def != null else BAND
	m.set_shader_parameter(&"band_color", main)
	m.set_shader_parameter(&"band_light", main.lerp(Color("d9f0b4"), 0.36))
	m.set_shader_parameter(&"band_shade", def.shadow if def != null else BAND_SHADOW)
	var axis := Vector3(DrawnFx.rnd(seed_value, 11) - 0.5, 1.0 if upright else DrawnFx.rnd(seed_value, 12) + 0.25,
		DrawnFx.rnd(seed_value, 13) - 0.5)
	if upright:
		axis = Vector3(axis.x * 0.5, 1.0, axis.z * 0.5)
	m.set_shader_parameter(&"band_axis", axis.normalized())
	m.set_shader_parameter(&"band_half", size * 0.19 * bands)
	m.set_shader_parameter(&"band_gap", size * 0.78)
	m.set_shader_parameter(&"band_at", (DrawnFx.rnd(seed_value, 14) - 0.75) * size * 0.5)
	return m


static func _stone_paint(tones: Array[Color], size: float, tint: float = 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = STONE_SHADER
	for i: int in 4:
		m.set_shader_parameter([&"base_color", &"light_color", &"shade_color", &"deep_color"][i], tones[i].darkened(tint))
	m.set_shader_parameter(&"ink_color", LINE)
	m.set_shader_parameter(&"size", size)
	return m


## Painted stone and its outline, as one node. `made` comes from Facets.
static func piece(made: Array, paint: ShaderMaterial, size: float) -> Node3D:
	var node := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.name = "Stone"
	mi.mesh = made[0]
	mi.material_override = paint
	node.add_child(mi)
	var line := ShaderMaterial.new()
	line.shader = LINE_SHADER
	line.set_shader_parameter(&"line_color", LINE)
	line.set_shader_parameter(&"width_m", clampf(size * 0.045, 0.006, 0.021))
	line.set_shader_parameter(&"min_px", 1.3)
	line.set_shader_parameter(&"max_px", 10.0)
	# Stone comes up through the floor, so what is still under it stays there.
	line.set_shader_parameter(&"floor_height", -50.0)
	var hull := MeshInstance3D.new()
	hull.name = "Line"
	hull.mesh = made[1]
	hull.material_override = line
	hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(hull)
	return node


## A rounded stone with its faces cut flat.
static func stone(radius: float, seed_value: int, squash: Vector3 = Vector3.ONE, def: ElementDef = null,
		bands: float = 1.0, _roughness: float = 0.3) -> Node3D:
	if radius < 0.11:
		return shard(radius * 1.5, seed_value, def, bands > 0.0)
	return piece(Facets.boulder(radius, seed_value, squash, 13 if radius < 0.32 else 30), material(seed_value, radius, def, bands), radius)


## A quarried block, for slabs, pillars and walls: knocked a little out of
## true, corners split off, one band of malachite running through it like a
## stratum. `cuts` is how many corners are gone.
static func block(size: Vector3, seed_value: int, def: ElementDef = null, tint: float = 0.0,
		bands: float = 1.0, cuts: int = 3) -> Node3D:
	var rough: float = maxf(size.y, minf(size.x, size.z)) * 0.6
	return piece(Facets.block(size, seed_value, cuts), material(seed_value, rough, def, bands, true, tint), rough)


## A splinter. With `banded` it has a streak of the trade's stone in it.
static func shard(size: float, seed_value: int, def: ElementDef = null, banded: bool = false, paving: bool = false) -> Node3D:
	var paint: ShaderMaterial = _stone_paint(PAVING_TONES, size) if paving else material(seed_value, size, def, 1.3 if banded else 0.0)
	return piece(Facets.shard(size, seed_value), paint, size)


## A broken paving stone.
static func flag(wide: float, thick: float, seed_value: int) -> Node3D:
	return piece(Facets.flag(wide, thick, seed_value), _stone_paint(PAVING_TONES, wide * 0.55), wide * 0.5)


## A few loose chips, for the foot of anything that has just come up.
static func chips(count: int, spread: float, size: float, seed_value: int, def: ElementDef = null) -> Node3D:
	var node := Node3D.new()
	for i: int in count:
		var a: float = TAU * (i + DrawnFx.rnd(seed_value, i + 30)) / count
		var chip: Node3D = shard(size * (0.9 + 1.0 * DrawnFx.rnd(seed_value, i + 31)), seed_value + i * 7, def, i % 3 == 0, i % 3 == 1)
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
			paint.set_shader_parameter(&"cracked", amount)
		crack(child, amount)


## The trade's own three paints for a stroke: its accent, or its main colour.
static func moss(def: ElementDef) -> Array[Color]:
	var a: Color = def.accent if def != null else Color("9bbf4a")
	return [a, a.lerp(DUST_TONES[1], 0.55), def.main if def != null else BAND]


static func malachite(def: ElementDef) -> Array[Color]:
	var m: Color = def.main if def != null else BAND
	return [m, m.lerp(moss(def)[0], 0.55), def.shadow if def != null else BAND_SHADOW]
