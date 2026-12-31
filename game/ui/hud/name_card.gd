class_name NameCard
extends Control
## Who this is, while the camera looks at them before the first round: the
## name on a torn strip of ink, the trade on a slip of their own colour.

const WIDE: float = 1920.0
## Seconds the name takes to come in; the trade and the line follow it.
const COMES: float = 0.34

var who: Fighter
var on_right: bool = false
var _age: float = 0.0


func _init() -> void:
	size = Vector2(WIDE, 260)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func present(fighter: Fighter, right_side: bool) -> void:
	who = fighter
	on_right = right_side
	_age = 0.0
	queue_redraw()


func hush() -> void:
	who = null
	queue_redraw()


func _process(delta: float) -> void:
	if who == null:
		return
	if _age < COMES * 2.5:
		queue_redraw()
	_age += delta


func _draw() -> void:
	if who == null:
		return
	var side: float = 1.0 if on_right else -1.0
	var slide: float = (1.0 - UiKit.settle(_age / COMES)) * 1100.0 * side
	var display: Font = UiKit.display_font()
	var body: Font = UiKit.body_font()
	var words: String = who.display_name.to_upper()
	var letters: int = 100
	var wide: float = display.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	while wide > 820.0 and letters > 36:
		letters -= 4
		wide = display.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	var trade: String = who.element.trade_name.to_upper()
	var line: String = who.element.blurb
	var trade_wide: float = display.get_string_size(trade, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	var line_wide: float = body.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	# Both strips run off the edge of the layout on their own side.
	var inner: float = maxf(wide, trade_wide + 40.0)
	var middle: float = (WIDE - 130.0 - inner * 0.5) if on_right else (130.0 + inner * 0.5)
	middle += slide
	UiKit.torn_strip(self, Vector2(middle, 74), inner * 0.5 + 90.0, 70.0, UiKit.INK, hash(words))
	draw_string(display, Vector2(middle - wide * 0.5, 74 + letters * 0.36), words,
		HORIZONTAL_ALIGNMENT_LEFT, -1, letters, UiKit.PAPER)
	var late: float = (1.0 - UiKit.settle((_age - COMES * 0.35) / COMES)) * 1100.0 * side
	var slip: float = middle + late + side * (inner - trade_wide) * 0.5
	UiKit.torn_strip(self, Vector2(slip, 162), trade_wide * 0.5 + 44.0, 30.0, who.element.badge.darkened(0.25), hash(trade), false)
	draw_string(display, Vector2(slip - trade_wide * 0.5, 162 + 12), trade, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, UiKit.PAPER)
	var seen: float = clampf((_age - COMES) / 0.2, 0.0, 1.0)
	var x: float = (WIDE - 130.0 - line_wide) if on_right else 130.0
	draw_string_outline(body, Vector2(x, 232), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, 12, Color(UiKit.INK, seen))
	draw_string(body, Vector2(x, 232), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(UiKit.PAPER, seen))
