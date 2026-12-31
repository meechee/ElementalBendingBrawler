## The Stonewright's drawn effects: chunky facets, straight edges, dust.
## Several small classes live here because each is a few lines.
class_name EarthFx
extends RefCounted

const STONE := Color("b29a7c")
const STONE_SHADOW := Color("6f5d58")
const DUST := Color("e9dcc0")
const DUST_SHADE := Color("c9b596")
const CRACK := Color("4a3530")


## A faceted stone with its outline, as one node.
static func stone(radius: float, seed_value: int, squash: Vector3 = Vector3.ONE, def: ElementDef = null) -> Node3D:
	var node := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.rock(radius, seed_value, squash, 0.3)
	var base: Color = STONE if def == null else def.main.lerp(Color(0.62, 0.55, 0.47), 0.55)
	var shade: Color = STONE_SHADOW if def == null else def.shadow.lerp(Color(0.35, 0.3, 0.38), 0.4)
	mi.material_override = Toon.material(base, shade, 0.0)
	node.add_child(mi)
	node.add_child(Shapes.hull_instance(Shapes.rock_hull(radius, seed_value, squash, 0.3), Toon.line_of(shade), Toon.LINE_FINE))
	return node


## A squared block, for walls and paving: a box with slightly uneven faces.
static func block(size: Vector3, seed_value: int, def: ElementDef = null, tint: float = 0.0) -> Node3D:
	var node := Node3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var base: Color = (STONE if def == null else def.main.lerp(Color(0.62, 0.55, 0.47), 0.55)).darkened(tint)
	var shade: Color = STONE_SHADOW if def == null else def.shadow.lerp(Color(0.35, 0.3, 0.38), 0.4)
	mi.material_override = Toon.material(base, shade, 0.0)
	mi.rotation = Vector3(DrawnFx.rnd(seed_value, 1) - 0.5, DrawnFx.rnd(seed_value, 2) - 0.5, DrawnFx.rnd(seed_value, 3) - 0.5) * 0.08
	node.add_child(mi)
	var hull: MeshInstance3D = Shapes.hull_instance(Shapes.smooth_hull(mesh), Toon.line_of(shade), Toon.LINE_FINE)
	hull.rotation = mi.rotation
	node.add_child(hull)
	return node
