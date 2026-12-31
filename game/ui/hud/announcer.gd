class_name Announcer
extends Control
## The big line across the upper third: a torn strip of ink with the words
## cut out of it in paper. It snaps in over three drawings and holds. Drawn 12
## times a second like everything else done by hand, but on its own clock, so
## slow motion in the arena does not slow the words.

const WIDE: float = 1920.0
const TALL: float = 190.0

var words: String = ""
var small: String = ""
var accent: Color = UiKit.PAPER
## Seconds this line has been up, and how long it stays (0: until the next).
var _age: float = 0.0
var _stay: float = 0.0
var _shown: int = -1


func _init() -> void:
	size = Vector2(WIDE, TALL)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Show a line. `ticks` 0 leaves it up until the next one.
func say(line: String, ticks: int = 0, under: String = "", colour: Color = UiKit.PAPER) -> void:
	words = line
	small = under
	accent = colour
	_age = 0.0
	_shown = 0
	_stay = float(ticks) / Sim.TICK_RATE
	queue_redraw()


func hush() -> void:
	words = ""
	small = ""
	queue_redraw()


func _process(delta: float) -> void:
	if words == "":
		return
	_age += delta
	if _stay > 0.0 and _age >= _stay:
		hush()
		return
	var drawing: int = int(_age * 12.0)
	if drawing != _shown and drawing <= 3:
		_shown = drawing
		queue_redraw()


func _draw() -> void:
	if words == "":
		return
	var age: int = mini(int(_age * 12.0), 3)
	var font: Font = UiKit.display_font()
	var letters: int = 108
	var wide: float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	while wide > WIDE * 0.86 and letters > 40:
		letters -= 6
		wide = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	var reach: float = (wide * 0.5 + 130.0) * [0.8, 1.0, 1.06, 1.0][age]
	var middle := Vector2(WIDE * 0.5, TALL * 0.5)
	UiKit.torn_strip(self, middle, reach, 74.0, UiKit.INK, hash(words))
	var grow: float = [1.22, 1.08, 0.97, 1.0][age]
	draw_set_transform(middle, 0.0, Vector2(grow, grow))
	draw_string(font, Vector2(-wide * 0.5, letters * 0.36), words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, accent)
	draw_set_transform(Vector2.ZERO)
	if small != "" and age >= 2:
		var body: Font = UiKit.body_font()
		var under: float = body.get_string_size(small, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		var at := Vector2(middle.x - under * 0.5, TALL + 22.0)
		draw_string_outline(body, at, small, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, 12, UiKit.INK)
		draw_string(body, at, small, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, UiKit.PAPER)
