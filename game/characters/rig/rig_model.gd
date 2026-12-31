class_name RigModel
extends Resource
## One fighter's meshes and skeleton, as packed by tools/rig/pack_models.gd.
## Every bone's rest rotation is identity, so a rest is only a point.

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
## How light a mark has to be to be drawn on each part: a glint on hair, a
## seam on a boot. 1 and more is never.
@export var shines: PackedFloat32Array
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


func bone(bone_name: String) -> int:
	return bone_names.find(bone_name)
