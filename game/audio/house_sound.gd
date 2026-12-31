class_name HouseSound
extends Node
## Music and menu sounds: what plays on whatever screen is up. The theme is
## four recordings that always run together; a mood is how loud each is, so
## the music can rise and fall without ever starting again.

const LAYERS: Array[StringName] = [&"music_low", &"music_drums", &"music_strings", &"music_lead"]
## Loudness of each layer, 0 to 1, in the order above.
const MOODS: Dictionary[StringName, Array] = {
	&"title": [0.35, 0.0, 0.8, 0.5],
	&"wait": [0.8, 0.0, 0.45, 0.0],
	&"fight": [0.9, 0.9, 0.8, 0.0],
	&"peak": [1.0, 1.0, 0.85, 0.9],
	&"off": [0.0, 0.0, 0.0, 0.0],
}
const MUSIC_DB: float = -11.0
const MENU_SOUNDS: Dictionary[StringName, Array] = {
	&"move": [&"ui_move", -14.0], &"tick": [&"ui_tick", -13.0], &"pick": [&"ui_pick", -9.0], &"back": [&"ui_back", -11.0],
}

var mood: StringName = &"off"
## Behind a pause menu the music steps back.
var hushed: bool = false
var _theme: AudioStreamPlayer
var _layers: AudioStreamSynchronized
var _now: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _duck: float = 0.0
var _menu: AudioStreamPlayer


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_layers = AudioStreamSynchronized.new()
	_layers.stream_count = LAYERS.size()
	for i: int in LAYERS.size():
		_layers.set_sync_stream(i, SoundBank.take(LAYERS[i]))
		_layers.set_sync_stream_volume(i, -80.0)
	_theme = AudioStreamPlayer.new()
	_theme.stream = _layers
	_theme.bus = AudioServer.get_bus_name(PlayerSettings.bus_index(&"Music"))
	_theme.volume_db = MUSIC_DB
	add_child(_theme)
	_theme.play()
	_menu = AudioStreamPlayer.new()
	_menu.bus = AudioServer.get_bus_name(PlayerSettings.bus_index(&"Effects"))
	_menu.max_polyphony = 4
	add_child(_menu)
	UiKit.on_sound = menu_sound
	_guard_the_master()


## Nothing the fight adds up to is allowed to crackle.
static func _guard_the_master() -> void:
	for i: int in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter:
			return
	var limit := AudioEffectHardLimiter.new()
	limit.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, limit)


func _exit_tree() -> void:
	if UiKit.on_sound == menu_sound:
		UiKit.on_sound = Callable()


## Silence, for good: the game is closing.
func stop() -> void:
	set_process(false)
	_theme.stop()
	_menu.stop()


func set_mood(to: StringName) -> void:
	mood = to


## Give way to a blow of this size, 0 to 1.
func duck(size: float) -> void:
	_duck = maxf(_duck, clampf(size, 0.0, 1.0))


func menu_sound(what: StringName) -> void:
	if not MENU_SOUNDS.has(what):
		return
	_menu.stream = SoundBank.take(MENU_SOUNDS[what][0])
	_menu.volume_db = MENU_SOUNDS[what][1]
	_menu.play()


func _process(delta: float) -> void:
	_duck = move_toward(_duck, 0.0, delta * 1.6)
	_theme.volume_db = MUSIC_DB - 9.0 * _duck - (9.0 if hushed else 0.0)
	var want: Array = MOODS[mood]
	for i: int in LAYERS.size():
		# In over half a second, out over two.
		var rate: float = 2.0 if want[i] > _now[i] else 0.5
		_now[i] = move_toward(_now[i], want[i], delta * rate)
		_layers.set_sync_stream_volume(i, linear_to_db(maxf(_now[i], 0.0001)))
