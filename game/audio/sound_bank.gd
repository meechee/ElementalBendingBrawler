class_name SoundBank
extends RefCounted
## Every sound by name. A name has one or more takes; asking for it gives a
## different one from last time, so a string of blows never sounds stamped
## out. Made by tools/sound/, nothing here is a recording.

const DIR: String = "res://game/audio/bank/"

static var _takes: Dictionary[StringName, Array] = {}
static var _last: Dictionary[StringName, int] = {}
static var _rng := RandomNumberGenerator.new()


static func _load_all() -> void:
	for file: String in ResourceLoader.list_directory(DIR):
		if not file.ends_with(".res"):
			continue
		var id: String = file.get_basename()
		var name: StringName = StringName(id)
		if id.get_slice("_", id.get_slice_count("_") - 1).is_valid_int():
			name = StringName(id.substr(0, id.rfind("_")))
		if not _takes.has(name):
			_takes[name] = []
		_takes[name].append(load(DIR + file))


static func names() -> Array[StringName]:
	if _takes.is_empty():
		_load_all()
	return _takes.keys()


static func take(name: StringName) -> AudioStream:
	if _takes.is_empty():
		_load_all()
	var all: Array = _takes.get(name, [])
	if all.is_empty():
		return null
	var pick: int = 0
	if all.size() > 1:
		pick = (_last.get(name, 0) + _rng.randi_range(1, all.size() - 1)) % all.size()
	_last[name] = pick
	return all[pick]
