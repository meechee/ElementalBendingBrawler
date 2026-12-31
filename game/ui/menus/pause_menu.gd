class_name PauseMenu
extends CanvasLayer
## Esc in a match: everything stops and this comes up over it.

signal resumed
signal left
signal restarted

var _main: VBoxContainer
var _settings: SettingsPanel
var _resume: StripButton
var _settings_button: StripButton
var _mouse_was: Input.MouseMode = Input.MOUSE_MODE_VISIBLE


func _init() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var shade := ColorRect.new()
	shade.color = Color(UiKit.INK, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	add_child(TitleScreen.Sheet.new())
	var heading: Label = UiKit.label("PAUSED", 92, UiKit.INK, true)
	heading.position = Vector2(86, 96)
	add_child(heading)
	_main = VBoxContainer.new()
	_main.position = Vector2(66, 290)
	_main.add_theme_constant_override(&"separation", 14)
	add_child(_main)
	_resume = StripButton.make("Keep fighting", resume, 60)
	_settings_button = StripButton.make("Settings", func() -> void: _show_settings(true), 44)
	for b: StripButton in [_resume, _settings_button,
			StripButton.make("Start over", func() -> void: _leave_by(restarted), 44),
			StripButton.make("Leave the fight", func() -> void: _leave_by(left), 44)]:
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_main.add_child(b)
	_settings = SettingsPanel.new()
	_settings.position = Vector2(56, 290)
	_settings.visible = false
	_settings.closed.connect(func() -> void: _show_settings(false))
	add_child(_settings)
	_mouse_was = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	_resume.grab_focus()


func resume() -> void:
	if is_queued_for_deletion():
		return
	get_tree().paused = false
	Input.mouse_mode = _mouse_was
	queue_free()
	resumed.emit()


func _leave_by(way: Signal) -> void:
	get_tree().paused = false
	queue_free()
	way.emit()


func _show_settings(on: bool) -> void:
	_settings.visible = on
	_main.visible = not on
	if on:
		_settings.focus_first()
	else:
		_settings_button.grab_focus()


func _exit_tree() -> void:
	# However it goes away, the game is never left frozen behind it.
	if get_tree() != null:
		get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and _main.visible \
			or event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START:
		get_viewport().set_input_as_handled()
		resume()
