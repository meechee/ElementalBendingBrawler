class_name SwingEffect
extends Node3D
## Base for the drawn effect of a close attack: it appears where the strike
## happens, holds one drawing at a time on the 12-a-second clock, and frees
## itself. The effects layer places it at the fighter with -Z pointing the way
## the fighter faces, so a subclass builds its shapes in front along -Z.
##
## Subclass it, build the meshes in _build(), and change them in _show(age).

var element: ElementDef
var data: MoveData
## Whose blow it is, when there is a fight round it (the pictures have none).
var fighter: Fighter
## How many drawings the effect lasts.
var drawings: int = 3

var _born: int = 0
var _shown: float = -1.0


func setup(def: ElementDef, move_data: MoveData) -> void:
	element = def
	data = move_data
	_build()


func _build() -> void:
	pass


func _show(_age: float) -> void:
	pass


func _ready() -> void:
	_born = Stepped.tick()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_shown = 0
	_show(0)


func _process(_delta: float) -> void:
	var age: float = Stepped.age(_born)
	if age >= drawings:
		queue_free()
		return
	if age != _shown:
		_shown = age
		_show(age)


## Where a point of the fighter's body is now, in this effect's own space, so
## that what they hold stays in their hand. `otherwise` when the body on show
## has no such point.
func from_hand(bone: StringName, otherwise: Vector3) -> Vector3:
	if fighter == null or not is_instance_valid(fighter) or not is_inside_tree():
		return otherwise
	var rig: FighterRig = MoveFx.rig_of(fighter)
	if rig == null:
		return to_local(fighter.pos + global_basis * otherwise)
	return to_local(rig.point(bone))


## A flat, unlit, double-sided shape that casts no shadow.
func flat_part(mesh: Mesh, colour: Color, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Toon.flat(colour)
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi
