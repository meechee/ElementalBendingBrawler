## The Stonewright's drawn effects: chunky facets, straight edges, dust.
## The rock is warm grey stone banded with malachite; the green belongs to
## the trade, the grey to the ground it came out of.
class_name EarthFx
extends RefCounted

const STONE_SHADER: Shader = preload("res://game/vfx/moves/stone.gdshader")
const STONE: Color = EarthStone.STONE
const STONE_SHADOW := Color("5b5158")
const BAND := Color("2fa36b")
const BAND_SHADOW := Color("1e4d3b")
const LINE := Color("2b2428")
## Dust carries a little moss, so even a puff says whose it is.
const DUST := Color("e7e4c4")
const DUST_SHADE := Color("bcc196")
const CRACK := Color("332b2d")


## Banded stone. `size` is the stone's rough radius, so that a cobble and a
## pillar both get two or three bands. `bands` 0 gives plain stone.
static func material(seed_value: int, size: float, def: ElementDef = null, bands: float = 1.0,
		upright: bool = false, tint: float = 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = STONE_SHADER
	m.set_shader_parameter(&"base_color", STONE.darkened(tint))
	m.set_shader_parameter(&"shadow_color", STONE_SHADOW.darkened(tint))
	m.set_shader_parameter(&"band_color", def.main if def != null else BAND)
	m.set_shader_parameter(&"band_shadow", def.shadow if def != null else BAND_SHADOW)
	var axis := Vector3(DrawnFx.rnd(seed_value, 11) - 0.5, 1.0 if upright else DrawnFx.rnd(seed_value, 12) + 0.25,
		DrawnFx.rnd(seed_value, 13) - 0.5)
	if upright:
		axis = Vector3(axis.x * 0.5, 1.0, axis.z * 0.5)
	m.set_shader_parameter(&"band_axis", axis.normalized())
	m.set_shader_parameter(&"band_every", maxf(size * 1.45, 0.14))
	m.set_shader_parameter(&"band_width", 0.15 * bands)
	m.set_shader_parameter(&"band_shift", DrawnFx.rnd(seed_value, 14))
	return m


## A faceted stone with its outline, as one node.
static func stone(radius: float, seed_value: int, squash: Vector3 = Vector3.ONE, def: ElementDef = null,
		bands: float = 1.0, roughness: float = 0.3) -> Node3D:
	var node := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.name = "Stone"
	mi.mesh = Shapes.rock(radius, seed_value, squash, roughness)
	mi.material_override = material(seed_value, radius, def, bands)
	node.add_child(mi)
	node.add_child(Shapes.hull_instance(Shapes.rock_hull(radius, seed_value, squash, roughness), LINE,
		Toon.LINE_FINE if radius < 0.3 else Toon.LINE_SILHOUETTE))
	return node


## A quarried block, for slabs, pillars and walls: knocked a little out of
## true, corners split off, one band of malachite running through it like a
## stratum. `cuts` is how many corners are gone.
static func block(size: Vector3, seed_value: int, def: ElementDef = null, tint: float = 0.0,
		bands: float = 1.0, cuts: int = 3) -> Node3D:
	var node := Node3D.new()
	var made: Array = Hewn.block(size, seed_value, cuts)
	var mi := MeshInstance3D.new()
	mi.name = "Stone"
	mi.mesh = made[0]
	mi.material_override = material(seed_value, size.y * 0.9, def, bands, true, tint)
	mi.rotation = Vector3(DrawnFx.rnd(seed_value, 1) - 0.5, DrawnFx.rnd(seed_value, 2) - 0.5, DrawnFx.rnd(seed_value, 3) - 0.5) * 0.06
	node.add_child(mi)
	var big: bool = maxf(size.x, maxf(size.y, size.z)) >= 0.45
	var hull: MeshInstance3D = Shapes.hull_instance(made[1], LINE, Toon.LINE_SILHOUETTE if big else Toon.LINE_FINE)
	hull.rotation = mi.rotation
	node.add_child(hull)
	return node


## A few loose chips, for the foot of anything that has just come up.
static func chips(count: int, spread: float, size: float, seed_value: int, def: ElementDef = null) -> Node3D:
	var node := Node3D.new()
	for i: int in count:
		var a: float = TAU * (i + DrawnFx.rnd(seed_value, i + 30)) / count
		var chip: Node3D = stone(size * (0.6 + 0.8 * DrawnFx.rnd(seed_value, i + 31)), seed_value + i * 7,
			Vector3(1, 0.6, 0.9), def, 1.0 if i % 3 == 0 else 0.0, 0.34)
		chip.position = Vector3(cos(a), 0, sin(a)) * spread * (0.75 + 0.5 * DrawnFx.rnd(seed_value, i + 32)) + Vector3(0, size * 0.3, 0)
		chip.rotation = Vector3(DrawnFx.rnd(seed_value, i + 33), DrawnFx.rnd(seed_value, i + 34), 0) * TAU
		node.add_child(chip)
	return node


## A straight tapered speed line along +Z (behind something flying towards
## -Z): two crossed blades, so it shows from the side and from above.
static func speed_line(length: float, width: float, colour: Color) -> Node3D:
	var node := Node3D.new()
	for turn: float in [0.0, PI * 0.5]:
		var blade := MeshInstance3D.new()
		blade.mesh = FxShapes.streak(length, width)
		blade.material_override = Toon.flat(colour)
		blade.rotation = Vector3(0, PI, turn)
		blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(blade)
	return node
