class_name SettingsPanel
extends VBoxContainer
## Graphics, display, sound and camera. The title screen and the pause menu
## show the same one. Everything is kept and applied as it is changed.

signal closed

var _first: ChoiceRow


func _ready() -> void:
	add_theme_constant_override(&"separation", 4)
	var tiers: Array[GraphicsTier] = GraphicsSettings.tiers()
	var names: PackedStringArray = []
	var at: int = 0
	var saved: GraphicsTier = GraphicsSettings.load_choice()
	for i: int in tiers.size():
		names.append(tiers[i].display_name)
		if saved != null and tiers[i].id == saved.id:
			at = i
	_first = ChoiceRow.make("Graphics", names, at, func(i: int) -> void:
		GraphicsSettings.save_choice(tiers[i])
		GraphicsSettings.apply(tiers[i], get_viewport())
		for sun: Node in get_tree().get_nodes_in_group(GraphicsSettings.SUNS):
			GraphicsSettings.apply_to_sun(sun as DirectionalLight3D, float(sun.get_meta(&"reach", 0.0))))
	add_child(_first)
	var modes: PackedStringArray = []
	at = 0
	for i: int in DisplaySettings.MODES.size():
		modes.append(DisplaySettings.MODES[i][1])
		if DisplaySettings.MODES[i][0] == DisplaySettings.load_choice():
			at = i
	add_child(ChoiceRow.make("Display", modes, at, func(i: int) -> void:
		DisplaySettings.save_choice(DisplaySettings.MODES[i][0])
		DisplaySettings.apply(DisplaySettings.MODES[i][0], get_window())))
	_amount("Volume", &"volume")
	_amount("Effects", &"effects")
	_amount("Music", &"music")
	_amount("Camera speed", &"look_speed")
	_amount("Camera shake", &"shake")
	_amount("Gamepad vibration", &"rumble")
	add_child(ChoiceRow.make("Look up and down", ["Normal", "Inverted"], int(PlayerSettings.value(&"invert")),
		func(i: int) -> void: PlayerSettings.put(&"invert", i)))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	add_child(gap)
	add_child(StripButton.make("Back", func() -> void: closed.emit(), 44))


func focus_first() -> void:
	_first.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()


func _amount(words: String, key: StringName) -> void:
	var least: float = PlayerSettings.KEYS[key][1]
	var most: float = PlayerSettings.KEYS[key][2]
	var steps: PackedStringArray = []
	for i: int in 11:
		steps.append(str(i * 10))
	var at: int = roundi((PlayerSettings.value(key) - least) / (most - least) * 10.0)
	add_child(ChoiceRow.make(words, steps, at, func(i: int) -> void:
		PlayerSettings.put(key, lerpf(least, most, i / 10.0)), true))
