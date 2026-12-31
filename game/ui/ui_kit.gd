class_name UiKit
extends RefCounted
## The look every screen shares: ink and paper, one carved display face, one
## narrow face for reading, and the pieces built from them. Sizes are for the
## 1080-high layout.

const INK := Color(0.16, 0.13, 0.17)
const PAPER := Color(0.97, 0.94, 0.86)
const DIM := Color(0.36, 0.31, 0.36)
const HURT := Color(0.93, 0.42, 0.27)

## The strip under what is picked wears the colour of the trade the player
## fights with, in every menu.
static var accent: Color = Color("4c3f2f")

## Set by whoever plays sounds: called with &"move", &"tick", &"pick" or
## &"back" when something happens in a menu.
static var on_sound: Callable
static var _display: Font
static var _body: Font


static func heard(what: StringName) -> void:
	if on_sound.is_valid():
		on_sound.call(what)


## Headings, the clock, the announcer. Dela Gothic One (OFL).
static func display_font() -> Font:
	if _display == null:
		_display = load("res://game/ui/fonts/dela_gothic_one.woff2")
	return _display


## Everything else. Barlow Condensed SemiBold (OFL).
static func body_font() -> Font:
	if _body == null:
		_body = load("res://game/ui/fonts/barlow_condensed_semibold.woff2")
	return _body


## 0 to 1 for something arriving: quick at first, a little past its place,
## and back. `t` is 0 when it sets off and 1 when it is there.
static func settle(t: float) -> float:
	var left: float = 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - left * left * (2.3 * left - 1.3)


static func label(content: String, size: int, colour: Color = INK, display: bool = false, outline: int = 0) -> Label:
	var l := Label.new()
	l.text = content
	l.add_theme_font_override(&"font", display_font() if display else body_font())
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", colour)
	if outline > 0:
		l.add_theme_color_override(&"font_outline_color", INK)
		l.add_theme_constant_override(&"outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func panel(margin: int = 28, colour: Color = PAPER) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override(&"panel", box(colour, 4, 10, margin))
	return p


## A flat plate with an ink edge, heavier below, like a cut-out on paper.
static func box(fill: Color, edge: int = 4, foot: int = 9, margin: int = 14, edge_colour: Color = INK) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.border_color = edge_colour
	b.set_border_width_all(edge)
	b.border_width_bottom = foot
	b.set_corner_radius_all(5)
	b.set_content_margin_all(margin)
	b.anti_aliasing = true
	return b


## A button for mouse, keyboard and gamepad. The one with the focus is
## filled with the accent colour, so it is never in doubt which one it is.
static func button(content: String, size: int = 30, accent: Color = Color(0.184, 0.639, 0.42), display: bool = false) -> Button:
	var b := Button.new()
	b.text = content
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	dress_button(b, size, accent, display)
	return b


static func dress_button(b: Button, size: int, accent: Color = Color(0.184, 0.639, 0.42), display: bool = false) -> void:
	b.add_theme_font_override(&"font", display_font() if display else body_font())
	b.add_theme_font_size_override(&"font_size", size)
	for state: StringName in [&"font_color", &"font_pressed_color"]:
		b.add_theme_color_override(state, INK)
	for state: StringName in [&"font_hover_color", &"font_focus_color", &"font_hover_pressed_color"]:
		b.add_theme_color_override(state, PAPER)
	b.add_theme_color_override(&"font_disabled_color", Color(INK, 0.4))
	var side: int = maxi(14, size / 2)
	b.add_theme_stylebox_override(&"normal", box(PAPER, 4, 8, side))
	b.add_theme_stylebox_override(&"hover", box(accent.darkened(0.22), 4, 8, side))
	b.add_theme_stylebox_override(&"focus", box(accent.darkened(0.22), 4, 8, side))
	b.add_theme_stylebox_override(&"pressed", box(accent, 4, 4, side))
	b.add_theme_stylebox_override(&"disabled", box(Color(PAPER, 0.5), 4, 8, side))
	# The keyboard or gamepad focus and the mouse are one thing here.
	b.mouse_entered.connect(func() -> void:
		if b.focus_mode != Control.FOCUS_NONE:
			b.grab_focus())


## An area of 1920x1080 in the middle of the screen, whatever its shape, so
## nothing drifts to the far edges of an ultrawide.
static func stage() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_CENTER)
	c.offset_left = -960
	c.offset_right = 960
	c.offset_top = -540
	c.offset_bottom = 540
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## A strip with ragged ends and nearly straight sides, leaning like a stroke.
## The narrower or thinner it gets the less ragged it is, so that its sides
## never cross; closed to a hair it is not drawn at all.
static func torn_strip(on: CanvasItem, middle: Vector2, half_wide: float, half_tall: float, colour: Color,
		seed_value: int, splinters: bool = true) -> void:
	if half_tall < 1.0 or half_wide < 1.0:
		return
	on.draw_colored_polygon(torn_outline(middle, half_wide, half_tall, seed_value), colour)
	if not splinters:
		return
	# Two loose splinters off each end.
	for side: float in [-1.0, 1.0]:
		for k: int in 2:
			var r: float = float(hash([seed_value, k, side]) % 100) / 100.0
			var at: Vector2 = middle + Vector2(side * (half_wide + 26.0 + k * 34.0), lerpf(-half_tall * 0.6, half_tall * 0.6, r))
			var long: float = 34.0 - k * 12.0
			on.draw_colored_polygon(PackedVector2Array([at + Vector2(-long, 3), at + Vector2(0, -6), at + Vector2(long, -2), at + Vector2(2, 7)]), colour)


## The way round it, once.
static func torn_outline(middle: Vector2, half_wide: float, half_tall: float, seed_value: int) -> PackedVector2Array:
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	var steps: int = 14
	var jag_wide: float = minf(16.0, half_wide / steps * 1.6)
	for i: int in steps + 1:
		var u: float = float(i) / steps
		var x: float = lerpf(-half_wide, half_wide, u)
		var end: float = clampf(minf(u, 1.0 - u) * 7.0, 0.0, 1.0)
		var thick: float = half_tall * lerpf(0.55, 1.0, end)
		var rough: float = float(hash([seed_value, i]) % 100) / 100.0 - 0.5
		var rough2: float = float(hash([seed_value, i, 7]) % 100) / 100.0 - 0.5
		var jag: float = minf(9.0, thick * 1.2)
		top.append(middle + Vector2(x + 18.0 + rough * jag_wide, -thick + rough * jag))
		bottom.append(middle + Vector2(x - 18.0 + rough2 * jag_wide, thick + rough2 * jag))
	bottom.reverse()
	top.append_array(bottom)
	return top
