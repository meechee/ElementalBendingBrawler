class_name EarthStone
extends RefCounted
## What the Stonewright's rock is made of. The rock itself stays the colour
## of stone, a warm grey; the trade's malachite runs through it as a band,
## and its dust is tinted with moss. Shared by every earth effect so they all
## read as the same material.

## Warm grey, from the bible's palette.
const STONE := Color("8c8172")
const STONE_SHADOW := Color("57504f")
const DUST := Color("b9ad98")


## A faceted rock in stone with a malachite band, plus its line.
static func body(def: ElementDef, radius: float, seed_value: int, squash: Vector3,
		roughness: float, line_px: float = Toon.LINE_SILHOUETTE) -> Node3D:
	var whole := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.banded_rock(radius, seed_value, squash, roughness)
	mi.set_surface_override_material(0, Toon.material(STONE, STONE_SHADOW, 0.0))
	if mi.mesh.get_surface_count() > 1:
		mi.set_surface_override_material(1, Toon.material(def.main, def.shadow, 0.0))
	whole.add_child(mi)
	whole.add_child(Shapes.hull_instance(Shapes.rock_hull(radius, seed_value, squash, roughness),
		Toon.line_of(STONE_SHADOW), line_px))
	return whole


## Dust kicked up by stone: the stone's own dust with the trade's moss in it.
static func dust(def: ElementDef, alpha: float = 1.0) -> Color:
	var c: Color = DUST.lerp(def.accent, 0.4) if def != null else DUST
	return Color(c, alpha)
