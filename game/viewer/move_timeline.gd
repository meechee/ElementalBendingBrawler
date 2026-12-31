class_name MoveTimeline
extends Control
## The strip along the bottom of the move viewer. One cell a tick, coloured
## by the beat the move is in; a notch at every new drawing; a pip where a
## hit lands; a playhead. Click or drag on it to go to a tick.

signal scrubbed(tick: int)

const INK := Color(0.16, 0.13, 0.17)
const PAPER := Color(0.97, 0.94, 0.86)
## Gather, strike, settle. They differ in lightness as well as hue, so the
## strip still reads for a viewer who cannot tell red from green.
const BEATS: Array[Color] = [Color("e9c46a"), Color("b8402d"), Color("7d95a8")]
const QUIET := Color(0.16, 0.13, 0.17, 0.14)
const PAD: float = 10.0
const BAR_TOP: float = 16.0
const BAR_HEIGHT: float = 20.0

var length: int = 1
var tick: int = 0
var beats := PackedInt32Array()
var marks := PackedInt32Array()

var _dragging: bool = false


func _init() -> void:
	custom_minimum_size = Vector2(0, 62)
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func show_take(take: MoveTake) -> void:
	length = maxi(take.length, 1)
	beats = take.beats
	marks = take.marks
	queue_redraw()


func show_tick(now: int) -> void:
	if now != tick:
		tick = now
		queue_redraw()


## The tick under a point of the strip.
func tick_at(x: float) -> int:
	return clampi(roundi((x - PAD) / maxf(size.x - PAD * 2.0, 1.0) * length), 0, length)


func _x(at: float) -> float:
	return PAD + (size.x - PAD * 2.0) * clampf(at, 0.0, float(length)) / length


func _beat(at: int) -> int:
	return beats[at] if at < beats.size() else -1


func _draw() -> void:
	# Runs of the same beat, each tick owning the half tick either side of it.
	var from: int = 0
	for at: int in range(1, length + 2):
		if at <= length and _beat(at) == _beat(from):
			continue
		var beat: int = _beat(from)
		var left: float = _x(from - 0.5)
		draw_rect(Rect2(left, BAR_TOP, _x(at - 0.5) - left, BAR_HEIGHT), BEATS[beat] if beat >= 0 and beat < BEATS.size() else QUIET)
		from = at
	draw_rect(Rect2(_x(0), BAR_TOP, _x(length) - _x(0), BAR_HEIGHT), INK, false, 2.0)
	# A notch for every drawing, a longer one and a number every half second.
	var font: Font = get_theme_default_font()
	for at: int in range(0, length + 1, Sim.POSE_TICKS):
		var half_second: bool = at % 30 == 0
		var x: float = _x(at)
		draw_line(Vector2(x, BAR_TOP + BAR_HEIGHT), Vector2(x, BAR_TOP + BAR_HEIGHT + (9.0 if half_second else 5.0)), INK, 2.0 if half_second else 1.0)
		if half_second:
			draw_string(font, Vector2(x - 20.0, BAR_TOP + BAR_HEIGHT + 24.0), str(at), HORIZONTAL_ALIGNMENT_CENTER, 40.0, 14, INK)
	for mark: int in marks:
		var x: float = _x(mark)
		draw_colored_polygon(PackedVector2Array([Vector2(x, BAR_TOP - 13.0), Vector2(x + 6.0, BAR_TOP - 7.0), Vector2(x, BAR_TOP - 1.0), Vector2(x - 6.0, BAR_TOP - 7.0)]), INK)
	var head: float = _x(tick)
	draw_line(Vector2(head, BAR_TOP - 4.0), Vector2(head, BAR_TOP + BAR_HEIGHT + 4.0), PAPER, 6.0)
	draw_line(Vector2(head, BAR_TOP - 6.0), Vector2(head, BAR_TOP + BAR_HEIGHT + 6.0), INK, 3.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_dragging = (event as InputEventMouseButton).pressed
		if _dragging:
			scrubbed.emit(tick_at((event as InputEventMouseButton).position.x))
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		scrubbed.emit(tick_at((event as InputEventMouseMotion).position.x))
		accept_event()
