class_name DuelBar
extends Control
## One side of the duel display: name, health and rounds won. Health is a
## slanted slab of the trade's colour that empties towards the outside. What
## a blow just took stays for a moment in a warm colour before it falls away.
## The right-hand side is the same drawing mirrored.

const WIDE: float = 760.0
const TALL: float = 40.0
const SLANT: float = 26.0
const TOP: float = 34.0
## Ticks the lost part stays before it drains, and how fast it drains.
const HOLD: int = 26
const DRAIN: float = 0.012
## A blow shakes the bar: how far for each part of the health it took, the
## most it can, layout pixels, and how long, seconds.
const SHAKE: float = 130.0
const SHAKE_MOST: float = 15.0
const SHAKES: float = 0.28

var fighter: Fighter
var mirrored: bool = false
var rounds_to_win: int = 3
var rounds_won: int = 0
var title: String = ""

var _shown: float = 1.0
var _trail: float = 1.0
var _hold: int = 0
var _hurt: float = 9.0
var _hard: float = 0.0
var _clock: float = 0.0
var _chips: Array[float] = []
var _last: float = 1.0


func _init() -> void:
	custom_minimum_size = Vector2(WIDE, 110)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Full again without a drain, for the start of a round.
func refill() -> void:
	_shown = 1.0
	_trail = 1.0
	_last = 1.0
	_hold = 0
	_hurt = 9.0


func _physics_process(_delta: float) -> void:
	if fighter == null:
		return
	var now: float = clampf(fighter.health / maxf(fighter.max_health, 1.0), 0.0, 1.0)
	if now < _last - 0.0001:
		_hold = HOLD
		_hurt = 0.0
		_hard = minf(SHAKE_MOST, 3.0 + (_last - now) * SHAKE)
	_last = now
	_shown = now
	if _hold > 0:
		_hold -= 1
	else:
		_trail = maxf(now, _trail - DRAIN)
	if now > _trail:
		_trail = now


func _process(delta: float) -> void:
	if fighter == null:
		return
	_clock += delta
	_hurt += delta
	_chips.resize(rounds_to_win)
	for i: int in rounds_to_win:
		_chips[i] = _chips[i] + delta if i < rounds_won else 0.0
	queue_redraw()


func _draw() -> void:
	if fighter == null:
		return
	var main: Color = fighter.element.badge if fighter.element != null else Color.GRAY
	var low: bool = _shown < 0.25
	# It jumps with the blow and settles, and only as hard as the blow was.
	var left: float = maxf(0.0, 1.0 - _hurt / SHAKES)
	draw_set_transform(Vector2(sin(_hurt * 95.0), 0.55 * cos(_hurt * 71.0)) * _hard * left * left)
	var back := Color(UiKit.INK, 0.86)
	_slab(-5.0, WIDE + 5.0, TOP - 5.0, TALL + 14.0, UiKit.INK)
	_slab(0.0, WIDE, TOP, TALL, Color(0.30, 0.25, 0.30))
	if _trail > _shown:
		_slab(0.0, WIDE * _trail, TOP, TALL, UiKit.HURT)
	if _shown > 0.0:
		var fill: Color = main
		if low:
			fill = main.lerp(UiKit.HURT, 0.35 + 0.35 * sin(_clock * 9.0))
		fill = fill.lightened(0.55 * maxf(0.0, 1.0 - _hurt / 0.10))
		_slab(0.0, WIDE * _shown, TOP, TALL, fill)
		# The lit upper band, a flat second tone and not a gradient.
		_slab(0.0, WIDE * _shown, TOP, TALL * 0.34, fill.lightened(0.28))
	for quarter: int in [1, 2, 3]:
		var x: float = WIDE * quarter / 4.0
		_slab(x - 1.5, x + 1.5, TOP + TALL * 0.5, TALL * 0.5, back)
	_write(title, 30, UiKit.PAPER, 0.0, TOP - 12.0, true)
	_write(fighter.element.trade_name if fighter.element != null else "", 25, UiKit.PAPER, 0.0, TOP + TALL + 38.0, false)
	for i: int in rounds_to_win:
		var x: float = WIDE - 34.0 - i * 40.0
		var y: float = TOP + TALL + 30.0
		# A round just won drops into its place.
		var won: float = _chips[i] if i < _chips.size() else 0.0
		var big: float = lerpf(2.4, 1.0, UiKit.settle(won / 0.3)) if won > 0.0 else 1.0
		_chip(Vector2(x, y), 17.0 * big, UiKit.INK)
		_chip(Vector2(x, y), 11.0 * big, UiKit.PAPER if i < rounds_won else Color(0.36, 0.31, 0.36))


## A slanted plate from `a` to `b` along the bar, measured from the outer
## end towards the middle of the screen.
func _slab(a: float, b: float, top: float, tall: float, colour: Color) -> void:
	if b - a < 0.5:
		return
	var lean: float = SLANT / TALL
	var from_top: float = top - TOP
	var points := PackedVector2Array()
	for corner: Vector2 in [Vector2(a, 0), Vector2(b, 0), Vector2(b, tall), Vector2(a, tall)]:
		var x: float = corner.x - (corner.y + from_top) * lean
		points.append(Vector2(WIDE - x if mirrored else x, top + corner.y))
	draw_colored_polygon(points, colour)


func _chip(at: Vector2, r: float, colour: Color) -> void:
	if mirrored:
		at.x = WIDE - at.x
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)]), colour)


func _write(content: String, font_size: int, colour: Color, inset: float, baseline: float, display: bool) -> void:
	var font: Font = UiKit.display_font() if display else UiKit.body_font()
	var wide: float = font.get_string_size(content, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var at := Vector2(WIDE - inset - wide if mirrored else inset, baseline)
	draw_string_outline(font, at, content, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 9, UiKit.INK)
	draw_string(font, at, content, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)
