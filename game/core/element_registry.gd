class_name ElementRegistry
extends RefCounted
## Finds the elements and their moves by scanning folders, so a lane adds a
## move by adding a file and nobody edits a shared list.
##
##   game/elements/<id>/element.tres      an ElementDef
##   game/elements/<id>/moves/*.tres      MoveData, one per move
##   game/core/combat/moves/defaults/     MoveData used for any empty slot

const ROOT: String = "res://game/elements"
const DEFAULTS: String = "res://game/core/combat/moves/defaults"
const ORDER: Array[StringName] = [&"earth", &"water", &"air", &"fire"]

static var _elements: Dictionary[StringName, ElementDef] = {}
static var _problems: PackedStringArray = PackedStringArray()
static var _loaded: bool = false


static func ids() -> Array[StringName]:
	_ensure()
	var out: Array[StringName] = []
	for id: StringName in ORDER:
		if _elements.has(id):
			out.append(id)
	var rest: Array[StringName] = []
	for id: StringName in _elements:
		if not out.has(id):
			rest.append(id)
	rest.sort()
	out.append_array(rest)
	return out


static func has_element(id: StringName) -> bool:
	_ensure()
	return _elements.has(id)


static func get_element(id: StringName) -> ElementDef:
	_ensure()
	return _elements.get(id)


## Anything wrong with the data files, in plain words. Empty when all is well.
static func problems() -> PackedStringArray:
	_ensure()
	return _problems


static func reload() -> void:
	_loaded = false
	_ensure()


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	_elements.clear()
	_problems = PackedStringArray()
	var defaults: Dictionary[StringName, MoveData] = _load_moves(DEFAULTS)
	for entry: String in ResourceLoader.list_directory(ROOT):
		if not entry.ends_with("/"):
			continue
		var dir: String = ROOT + "/" + entry.trim_suffix("/")
		var path: String = dir + "/element.tres"
		if not ResourceLoader.exists(path):
			continue
		var def: ElementDef = load(path) as ElementDef
		if def == null or def.id == &"":
			_problems.append("%s is not a valid ElementDef" % path)
			continue
		def.moves = defaults.duplicate()
		var own: Dictionary[StringName, MoveData] = _load_moves(dir + "/moves")
		for move_slot: StringName in own:
			def.moves[move_slot] = own[move_slot]
		_elements[def.id] = def


static func _load_moves(dir: String) -> Dictionary[StringName, MoveData]:
	var out: Dictionary[StringName, MoveData] = {}
	var files: PackedStringArray = ResourceLoader.list_directory(dir)
	files.sort()
	for file: String in files:
		if not file.ends_with(".tres"):
			continue
		var data: MoveData = load(dir + "/" + file) as MoveData
		if data == null:
			_problems.append("%s/%s is not a MoveData" % [dir, file])
			continue
		if not Sim.SLOTS.has(data.slot):
			_problems.append("%s/%s has unknown slot '%s'" % [dir, file, data.slot])
			continue
		if out.has(data.slot):
			_problems.append("%s has two moves for slot '%s'" % [dir, data.slot])
			continue
		out[data.slot] = data
	return out
