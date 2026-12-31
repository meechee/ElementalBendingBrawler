class_name ArenaModels
extends Resource
## The arena's modelled stonework, timber and cloth, packed into one file by
## tools/pack_arena.gd from art/arena/build_quarrelstone.py. Meshes only: the
## paint comes from the shaders in game/arena/paint/.

const PATH: String = "res://game/arena/models/quarrelstone.res"

@export var meshes: Dictionary[StringName, Mesh] = {}

static var _pack: ArenaModels


static func mesh(id: StringName) -> Mesh:
	if _pack == null:
		_pack = load(PATH) as ArenaModels
	assert(_pack.meshes.has(id), "no arena model called %s" % id)
	return _pack.meshes.get(id)
