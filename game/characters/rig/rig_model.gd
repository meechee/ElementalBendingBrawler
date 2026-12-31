class_name RigModel
extends Resource
## One fighter's meshes and skeleton, as packed by tools/rig/pack_models.gd.
## Every bone's rest rotation is identity, so a rest is only a point.

## Every outfit modelled for a trade, by the name of its file. A look's `top`
## picks one, so the first is what a trade wears by default.
const OUTFITS: Dictionary[StringName, Array] = {
	&"earth": [&"earth", &"earth_porter"],
}

@export var trade: StringName
@export var bone_names: PackedStringArray
@export var bone_parents: PackedInt32Array
@export var bone_rests: PackedVector3Array
## Swinging strands: {name, first (bone index), count, tip, radius, stiff,
## beside (the first bone of the strand of the same cloth next to it, or -1)}.
@export var chains: Array[Dictionary] = []
## Drawable pieces: {mesh, node, group, mats: PackedStringArray, lines: PackedFloat32Array}.
## `node` is "" for skinned pieces, or head, hand_l, hand_r for rigid ones.
## `group` is "" for always visible, or a swappable drawing such as
## face_shout or hand_r_fist.
@export var pieces: Array[Dictionary] = []

# Only a generated body has these (tools/rig/figure.py).
## The parts its paint tells apart, in the order the sheet numbers them.
@export var regions: PackedStringArray
## Which two parts meet nearest to each spot, and how far away their border is.
@export var pairs: Texture2D
@export var field: Texture2D
## The six drawn expressions, three across, laid on the head from the front:
## how much of each spot is white, iris, mouth or tongue, and ink. And where
## they lie on the resting head, in metres: left, top, side, the height that
## parts the eyes from the mouth, the one under the brows, and how far back.
@export var faces: Texture2D
@export var face_box: PackedFloat32Array
## How thick the body is under cloth and hair, in metres: both ends of the
## thigh, shin, upper_arm and trunk; the skull's radius and its middle, from
## the head's joint.
@export var sizes: Dictionary[StringName, PackedFloat32Array] = {}
## Bones that do not rest the way RigSolver counts from: bone -> its rest.
@export var turns: Dictionary[int, Basis] = {}
## Bones between two joints that keep a folded limb round: {bone, a, b, kind, share}.
@export var helpers: Array[Dictionary] = []
## Finger joints: {bone, hand, finger, joint, curl, fan, along, rest, fanned}.
## See RigFlesh.
@export var fingers: Array[Dictionary] = []

## For tools: show this model instead of the one an outfit names.
static var instead: Dictionary[StringName, StringName] = {}


static func load_trade(id: StringName) -> RigModel:
	var path: String = "res://game/characters/rig/models/%s.res" % instead.get(id, id)
	return load(path) as RigModel if ResourceLoader.exists(path) else null


## The model a fighter of this trade wears with this look.
static func load_look(id: StringName, look: LookRecord) -> RigModel:
	var made: RigModel = load_trade(outfit(id, look))
	return made if made != null else load_trade(id)


## The name of the outfit this look picks.
static func outfit(id: StringName, look: LookRecord) -> StringName:
	var all: Array = OUTFITS.get(id, [id])
	return all[look.get_part(&"top") % all.size()] if look != null else all[0]


func bone(bone_name: String) -> int:
	return bone_names.find(bone_name)
