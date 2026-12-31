class_name ChoiceRow
extends Control
## One setting: its name on the left, its value on the right between two
## arrows, or as a row of slabs for an amount. Left and right change it, on
## the keyboard, a gamepad or with the mouse.

signal changed(index: int)

const TALL: float = 58.0

var title: String = ""
var choices: PackedStringArray = []
var index: int = 0
## Draw the value as filled slabs and not as words.
var as_amount: bool = false
## Its own colour. Without one it takes the player's (UiKit.accent).
var accent: Color = Color.TRANSPARENT


static func make(name_of_it: String, options: PackedStringArray, at: int, on_change: Callable, amount: bool = false) -> ChoiceRow:
	var r := ChoiceRow.new()
	r.title = name_of_it
	r.name = name_of_it.validate_node_name()
	r.choices = options
	r.index = clampi(at, 0, maxi(options.size() - 1, 0))
	r.as_amount = amount
	r.changed.connect(on_change)
	return r


func _init() -> void:
	custom_minimum_size = Vector2(760, TALL)
	focus_mode = Control.FOCUS_ALL
	mouse_entered.connect(grab_focus)
	focus_entered.connect(func() -> void:
		UiKit.heard(&"move")
		queue_redraw())
	focus_exited.connect(queue_redraw)


func select(to: int) -> void:
	to = clampi(to, 0, choices.size() - 1) if as_amount else posmod(to, choices.size())
	if to == index:
		return
	index = to
	queue_redraw()
	UiKit.heard(&"tick")
	changed.emit(index)


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_left", true):
		select(index - 1)
		accept_event()
	elif event.is_action_pressed(&"ui_right", true):
		select(index + 1)
		accept_event()
	elif event.is_action_pressed(&"ui_accept") and not as_amount:
		select(index + 1)
		accept_event()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		grab_focus()
		var x: float = (event as InputEventMouseButton).position.x
		if as_amount:
			var u: float = (x - _value_left()) / (_value_right() - _value_left())
			select(roundi(u * (choices.size() - 1)))
		else:
			select(index + (1 if x > (_value_left() + _value_right()) * 0.5 else -1))
		accept_event()


func _value_left() -> float:
	return size.x * 0.44


func _value_right() -> float:
	return size.x - 34.0


func _draw() -> void:
	var on: bool = has_focus()
	var middle: float = TALL * 0.5
	if on:
		UiKit.torn_strip(self, Vector2(size.x * 0.5, middle), size.x * 0.5, TALL * 0.46, accent if accent.a > 0.0 else UiKit.accent, hash(title), false)
	var ink: Color = UiKit.PAPER if on else UiKit.INK
	var font: Font = UiKit.body_font()
	draw_string(font, Vector2(26, middle + 12), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, ink)
	var left: float = _value_left()
	var right: float = _value_right()
	if as_amount:
		var many: int = choices.size() - 1
		var each: float = (right - left) / many
		for i: int in many:
			var x: float = left + each * i
			var full: bool = i < index
			var lean: float = 6.0
			var low: float = middle + 14.0
			var high: float = middle - 14.0
			draw_colored_polygon(PackedVector2Array([Vector2(x + lean, high), Vector2(x + each - 6.0 + lean, high),
				Vector2(x + each - 6.0 - lean, low), Vector2(x - lean, low)]), ink if full else Color(ink, 0.22))
		return
	var words: String = choices[index]
	var wide: float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	draw_string(font, Vector2((left + right - wide) * 0.5, middle + 12), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, ink)
	for side: float in [-1.0, 1.0]:
		var x: float = left if side < 0.0 else right
		draw_colored_polygon(PackedVector2Array([Vector2(x + side * 14.0, middle), Vector2(x - side * 4.0, middle - 12.0),
			Vector2(x - side * 4.0, middle + 12.0)]), ink)
