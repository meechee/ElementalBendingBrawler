class_name SideCall
extends Control
## What one side is told under their health bar while the fight goes on: how
## many blows in a row they have landed and what those took, and a word on a
## torn strip when they do something worth one. Both come in from their own
## edge of the screen and leave the same way.

const WIDE: float = 620.0
## Seconds a word or a count stays, and how long it takes to come and go.
const STAYS: float = 1.15
const COMES: float = 0.16
const GOES: float = 0.18
## A count is only worth showing from the second blow in a row.
const FROM: int = 2
## Seconds the next blow has to land in to be one of the same row.
const ROW: float = 0.85

var mirrored: bool = false
var word: String = ""
var tint: Color = UiKit.PAPER
var blows: int = 0
var took: float = 0.0
var _word_age: float = 99.0
var _count_age: float = 99.0
## Seconds since the last blow, for the number's own little jump.
var _jump: float = 9.0


func _init() -> void:
	size = Vector2(WIDE, 170)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func say(line: String, colour: Color = UiKit.PAPER) -> void:
	word = line
	tint = colour
	_word_age = 0.0
	queue_redraw()


## A blow landed. It goes on the row if it came soon enough after the last,
## and starts a new one if it did not.
func landed(amount: float) -> void:
	if _jump > ROW:
		blows = 0
		took = 0.0
	blows += 1
	took += amount
	_jump = 0.0
	if blows == FROM:
		_count_age = 0.0
	else:
		_count_age = minf(_count_age, COMES)
	queue_redraw()


## They were hit themselves: the next blow starts a new row. What is on the
## screen stays its time.
func broken() -> void:
	_jump = ROW + 1.0


## Gone at once, for a new round.
func clear() -> void:
	blows = 0
	took = 0.0
	_word_age = 99.0
	_count_age = 99.0
	queue_redraw()


## Every letter and number it can need, for the frames behind the curtain.
func show_all() -> void:
	say("PERFECT GUARD BROKEN")
	blows = 1234567890
	_word_age = COMES
	_count_age = COMES


func _process(delta: float) -> void:
	_word_age += delta
	_count_age += delta
	_jump += delta
	if _word_age < STAYS + GOES + 0.1 or _count_age < STAYS + GOES + 0.1:
		queue_redraw()


## 0 off the screen, 1 in its place, a little past it on the way in.
static func there(age: float) -> float:
	if age < STAYS:
		return UiKit.settle(age / COMES)
	return 1.0 - clampf((age - STAYS) / GOES, 0.0, 1.0) ** 2


func _draw() -> void:
	if _word_age < STAYS + GOES:
		_draw_word()
	if blows >= FROM and _count_age < STAYS + GOES:
		_draw_count()


func _draw_word() -> void:
	var font: Font = UiKit.display_font()
	var wide: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	var out: float = (1.0 - there(_word_age)) * -(wide + 260.0)
	var middle: float = out + wide * 0.5 + 34.0
	UiKit.torn_strip(self, Vector2(_x(middle), 26), wide * 0.5 + 44.0, 25.0, UiKit.INK, hash(word), false)
	draw_string(font, Vector2(_x(middle) - wide * 0.5, 37), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, tint)


func _draw_count() -> void:
	var font: Font = UiKit.display_font()
	var body: Font = UiKit.body_font()
	var out: float = (1.0 - there(_count_age)) * -320.0
	var number: String = str(blows)
	# The number swells with every blow and settles before the next.
	var letters: int = 72
	var grow: float = 1.0 + 0.42 * maxf(0.0, 1.0 - _jump / 0.14) ** 2
	var wide: float = font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	var lines: PackedStringArray = ["hits", "%d damage" % roundi(took)]
	var under: float = 0.0
	for line: String in lines:
		under = maxf(under, body.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x)
	var middle: float = out + 8.0 + wide * 0.5
	draw_set_transform(Vector2(_x(middle), 104), 0.0, Vector2(grow, grow))
	draw_string_outline(font, Vector2(-wide * 0.5, letters * 0.36), number, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, 18, UiKit.INK)
	draw_string(font, Vector2(-wide * 0.5, letters * 0.36), number, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, UiKit.PAPER)
	draw_set_transform(Vector2.ZERO)
	for i: int in lines.size():
		var long: float = body.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		var from: float = out + 8.0 + wide + 18.0
		var at := Vector2(WIDE - from - long if mirrored else from, 102 + i * 30)
		draw_string_outline(body, at, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 11, UiKit.INK)
		draw_string(body, at, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 30, UiKit.PAPER)


func _x(from_edge: float) -> float:
	return WIDE - from_edge if mirrored else from_edge
