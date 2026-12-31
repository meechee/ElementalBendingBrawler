class_name RigLibrary
extends RefCounted
## Every clip, by trade and name. A move's clip is named after the move's id;
## variants add a suffix: ":2" and ":3" for the second and third light in a
## string, ":<pose>" when the move itself changes pose (Stomp and Send's
## second press is ":send").

## Clips every trade needs before the rig can stand in a match.
const STATES: Array[StringName] = [&"idle", &"run", &"guard", &"hit", &"hit_heavy", &"flung", &"land", &"knockdown"]

static var _clips: Dictionary[StringName, Dictionary] = {}
static var _strides: Dictionary[StringName, RigStride] = {}


## A trade's clips are the file clips/<trade>_clips.gd. One that is not there
## yet has none, and its fighters are drawn by the mannequin.
static func trade(id: StringName) -> Dictionary[StringName, RigClip]:
	if not _clips.has(id):
		var built: Dictionary[StringName, RigClip] = {}
		var made: GDScript = _written(id)
		if made != null:
			built.assign(made.call(&"build"))
		_clips[id] = built
	return _clips[id]


static func _written(id: StringName) -> GDScript:
	var path: String = "res://game/characters/rig/clips/%s_clips.gd" % id
	return load(path) as GDScript if ResourceLoader.exists(path) else null


static func clip(trade_id: StringName, clip_name: StringName) -> RigClip:
	return trade(trade_id).get(clip_name)


static func has_clip(trade_id: StringName, clip_name: StringName) -> bool:
	return trade(trade_id).has(clip_name)


## How the trade's legs carry it: its clip file's stride(), if it has one.
static func stride(id: StringName) -> RigStride:
	if not _strides.has(id):
		var made: GDScript = _written(id)
		var own: bool = made != null and made.get_script_method_list().any(func(m: Dictionary) -> bool: return m["name"] == "stride")
		_strides[id] = made.call(&"stride") if own else RigStride.new()
	return _strides[id]


## The clip for a move, falling back through its variants.
static func move_clip(trade_id: StringName, move_id: StringName, variants: Array[String]) -> RigClip:
	var all: Dictionary[StringName, RigClip] = trade(trade_id)
	for suffix: String in variants:
		var k := StringName("%s:%s" % [move_id, suffix])
		if all.has(k):
			return all[k]
	return all.get(move_id)
