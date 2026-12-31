class_name PlayerSettings
extends RefCounted
## What the player likes: volumes and how the camera handles. Kept in the
## same file as the graphics choice, and applied as soon as it changes.

## key -> [default, least, most]
const KEYS: Dictionary[StringName, Array] = {
	&"volume": [0.8, 0.0, 1.0],
	&"effects": [1.0, 0.0, 1.0],
	&"music": [0.6, 0.0, 1.0],
	&"look_speed": [1.0, 0.3, 2.5],
	&"invert": [0.0, 0.0, 1.0],
	&"shake": [1.0, 0.0, 1.0],
	&"rumble": [0.8, 0.0, 1.0],
	# Who fights in a duel: a place in ElementRegistry.ids(), and for the
	# rival one past the last of them for anyone.
	&"duel_mine": [0.0, 0.0, 3.0],
	&"duel_theirs": [4.0, 0.0, 4.0],
}
const BUSES: Dictionary[StringName, StringName] = {
	&"volume": &"Master", &"effects": &"Effects", &"music": &"Music",
}

static var _values: Dictionary[StringName, float] = {}


static func value(key: StringName) -> float:
	if _values.is_empty():
		load_all()
	return _values[key]


static func put(key: StringName, to: float) -> void:
	if _values.is_empty():
		load_all()
	_values[key] = clampf(to, KEYS[key][1], KEYS[key][2])
	var cfg := ConfigFile.new()
	cfg.load(GraphicsSettings.save_path)
	cfg.set_value("player", String(key), _values[key])
	cfg.save(GraphicsSettings.save_path)
	apply()


static func load_all() -> void:
	var cfg := ConfigFile.new()
	cfg.load(GraphicsSettings.save_path)
	for key: StringName in KEYS:
		var kept: Variant = cfg.get_value("player", String(key), KEYS[key][0])
		var number: float = kept if kept is float or kept is int else KEYS[key][0]
		_values[key] = clampf(number, KEYS[key][1], KEYS[key][2])


## Volumes to the mixer. The buses are made here, so nothing depends on a
## bus layout file.
static func apply() -> void:
	for key: StringName in BUSES:
		var bus: int = bus_index(BUSES[key])
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(value(key), 0.0001)))
		AudioServer.set_bus_mute(bus, value(key) <= 0.001)


static func bus_index(name: StringName) -> int:
	var at: int = AudioServer.get_bus_index(name)
	if at < 0:
		at = AudioServer.bus_count
		AudioServer.add_bus(at)
		AudioServer.set_bus_name(at, name)
		AudioServer.set_bus_send(at, &"Master")
	return at
