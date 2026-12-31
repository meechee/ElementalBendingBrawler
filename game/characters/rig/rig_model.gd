class_name RigModel
extends Resource
## One fighter's meshes and skeleton, as packed by tools/rig/pack_models.gd.
## Every bone's rest rotation is identity, so a rest is only a point.

@export var trade: StringName
@export var bone_names: PackedStringArray
@export var bone_parents: PackedInt32Array
@export var bone_rests: PackedVector3Array
## Swinging strands: {name, first (bone index), count, tip, radius, stiff}.
@export var chains: Array[Dictionary] = []
## Drawable pieces: {mesh, node, group, mats: PackedStringArray, lines: PackedFloat32Array}.
## `node` is "" for skinned pieces, or head, hand_l, hand_r for rigid ones.
## `group` is "" for always visible, or a swappable drawing such as
## face_shout or hand_r_fist.
@export var pieces: Array[Dictionary] = []


static func load_trade(id: StringName) -> RigModel:
	var path: String = "res://game/characters/rig/models/%s.res" % id
	return load(path) as RigModel if ResourceLoader.exists(path) else null


func bone(bone_name: String) -> int:
	return bone_names.find(bone_name)
