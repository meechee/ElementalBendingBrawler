class_name EarthStone
extends RefCounted
## What the Stonewright's rock is made of: matte brown rock, darker than the
## floor it stands on, with pale chipped edges and pale dust. Shared by every
## earth effect so they all read as the same material.

## From the bible's palette. No ochre: to red-green colour-blind eyes that is
## the colour of flame, and glowing stone means something in this game.
const STONE := Color("7a6852")
const STONE_SHADOW := Color("4c3f2f")
const DUST := Color("c9b99f")


## A faceted rock with a paler stratum in it, plus its line.
static func body(def: ElementDef, radius: float, seed_value: int, squash: Vector3,
		roughness: float, line_px: float = Toon.LINE_SILHOUETTE) -> Node3D:
	var whole := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.banded_rock(radius, seed_value, squash, roughness)
	mi.set_surface_override_material(0, Toon.material(STONE, STONE_SHADOW, 0.0))
	if mi.mesh.get_surface_count() > 1:
		mi.set_surface_override_material(1, Toon.material(STONE.lerp(DUST, 0.3), STONE_SHADOW, 0.0))
	whole.add_child(mi)
	whole.add_child(Shapes.hull_instance(Shapes.rock_hull(radius, seed_value, squash, roughness),
		Toon.line_of(STONE_SHADOW), line_px))
	return whole


## Dust kicked up by stone.
static func dust(_def: ElementDef, alpha: float = 1.0) -> Color:
	return Color(DUST, alpha)
