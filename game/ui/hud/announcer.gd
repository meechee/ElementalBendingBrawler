class_name Announcer
extends Control
## The big line across the upper third: a torn strip of ink with the words
## cut out of it in paper. It tears open, holds, and closes again. It moves on
## every frame like the fighters do, and on its own clock, so slow motion in
## the arena does not slow the words.

const WIDE: float = 1920.0
const TALL: float = 190.0
## Seconds it takes to open and to close.
const OPENS: float = 0.24
const SHUTS: float = 0.14

var words: String = ""
var small: String = ""
var accent: Color = UiKit.PAPER
## Seconds this line has been up, and how long it stays (0: until the next).
var _age: float = 0.0
var _stay: float = 0.0
## Seconds it has been closing, or below 0 while it is up.
var _shutting: float = -1.0
## Half as wide as the strip is now, and as it was when this line took over
## from another: then the strip only goes from one width to the other.
var _half: float = 0.0
var _half_was: float = 0.0


func _init() -> void:
	size = Vector2(WIDE, TALL)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Show a line. `ticks` 0 leaves it up until the next one.
func say(line: String, ticks: int = 0, under: String = "", colour: Color = UiKit.PAPER) -> void:
	_half_was = _half if words != "" and _shutting < 0.0 else 0.0
	words = line
	small = under
	accent = colour
	_age = 0.0
	_shutting = -1.0
	_stay = float(ticks) / Sim.TICK_RATE
	queue_redraw()


## Close it. `at_once` for when something else takes the screen over.
func hush(at_once: bool = false) -> void:
	if words == "":
		return
	if at_once:
		words = ""
		small = ""
		_half = 0.0
	elif _shutting < 0.0:
		_shutting = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if words == "":
		return
	var moving: bool = _age < OPENS * 2.0 or _shutting >= 0.0
	_age += delta
	if _shutting >= 0.0:
		_shutting += delta
		if _shutting >= SHUTS:
			hush(true)
			return
	elif _stay > 0.0 and _age >= _stay:
		hush()
	if moving:
		queue_redraw()


func _draw() -> void:
	if words == "":
		return
	var font: Font = UiKit.display_font()
	var letters: int = 108
	var wide: float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	while wide > WIDE * 0.86 and letters > 40:
		letters -= 6
		wide = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	var open: float = UiKit.settle(_age / OPENS)
	var shut: float = clampf(_shutting / SHUTS, 0.0, 1.0)
	var middle := Vector2(WIDE * 0.5, TALL * 0.5)
	# The strip tears out from the middle, and closes to a line.
	var whole: float = wide * 0.5 + 130.0
	_half = lerpf(_half_was if _half_was > 0.0 else whole * 0.35, whole, open)
	UiKit.torn_strip(self, middle, _half * (1.0 + 0.12 * shut),
		74.0 * lerpf(1.0 if _half_was > 0.0 else 0.5, 1.0, open) * (1.0 - shut * shut), UiKit.INK, hash(words))
	var seen: float = clampf(_age / (OPENS * 0.4), 0.0, 1.0) * (1.0 - shut)
	var grow: float = lerpf(1.7, 1.0, open)
	draw_set_transform(middle, 0.0, Vector2(grow, grow * (1.0 - shut)))
	draw_string(font, Vector2(-wide * 0.5, letters * 0.36), words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Color(accent, seen))
	draw_set_transform(Vector2.ZERO)
	if small != "":
		var body: Font = UiKit.body_font()
		var late: float = clampf((_age - OPENS * 0.7) / OPENS, 0.0, 1.0)
		var under: float = body.get_string_size(small, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		var at := Vector2(middle.x - under * 0.5, TALL + 22.0 - 16.0 * (1.0 - late) * (1.0 - late))
		var there: float = late * (1.0 - shut)
		draw_string_outline(body, at, small, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, 12, Color(UiKit.INK, there))
		draw_string(body, at, small, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(UiKit.PAPER, there))
