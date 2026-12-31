class_name StripButton
extends Button
## A line of a menu: big lettering on paper. The one with the focus sits on
## a torn strip of colour and steps out of the row, so mouse, keyboard and
## gamepad all show the same thing.

var letters: int = 56
var note: String = ""
## Its own colour. Without one it takes the player's (UiKit.accent).
var accent: Color = Color.TRANSPARENT
var _step: float = 0.0
var _picked: float = 0.0


static func make(line: String, action: Callable, size_of_letters: int = 56, small: String = "") -> StripButton:
	var b := StripButton.new()
	b.text = line
	b.letters = size_of_letters
	b.note = small
	b.pressed.connect(func() -> void:
		b._picked = 1.0
		UiKit.heard(&"pick"))
	b.pressed.connect(action)
	return b


func _ready() -> void:
	flat = true
	# Drawn below instead, so the strip can lie under the lettering. The
	# button still holds its text for tests and screen readers.
	for state: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color",
			&"font_hover_pressed_color", &"font_disabled_color"]:
		add_theme_color_override(state, Color.TRANSPARENT)
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_theme_font_override(&"font", UiKit.display_font())
	add_theme_font_size_override(&"font_size", 8)
	var wide: float = UiKit.display_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	var under: float = UiKit.body_font().get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, _note_size()).x
	custom_minimum_size = Vector2(maxf(wide, under) + 60.0, letters * 1.32 + (_note_size() + 12.0 if note != "" else 0.0))
	mouse_entered.connect(func() -> void:
		if not disabled:
			grab_focus())
	focus_entered.connect(func() -> void: UiKit.heard(&"move"))


func _process(delta: float) -> void:
	var want: float = 1.0 if has_focus() else 0.0
	if _step != want or _picked > 0.0:
		_step = move_toward(_step, want, delta * 9.0)
		_picked = move_toward(_picked, 0.0, delta * 5.0)
		queue_redraw()


func _note_size() -> int:
	return maxi(24, int(letters * 0.44))


func _draw() -> void:
	var font: Font = UiKit.display_font()
	var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	var line: float = letters * 1.32
	var x: float = 18.0 + 20.0 * _step
	if _step > 0.0:
		var colour: Color = (accent if accent.a > 0.0 else UiKit.accent).lerp(UiKit.INK, _picked)
		UiKit.torn_strip(self, Vector2(x + wide * 0.5, line * 0.5), (wide * 0.5 + 44.0) * lerpf(0.7, 1.0, _step),
			line * 0.47, colour, hash(text), false)
	var ink: Color = UiKit.INK.lerp(UiKit.PAPER, _step)
	if disabled:
		ink = Color(UiKit.INK, 0.35)
	draw_string(font, Vector2(x, line * 0.5 + letters * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, ink)
	if note != "":
		draw_string(UiKit.body_font(), Vector2(x + 2.0, line + 6.0 + _note_size() * 0.72), note, HORIZONTAL_ALIGNMENT_LEFT, -1,
			_note_size(), UiKit.INK if _step > 0.5 else UiKit.DIM)
