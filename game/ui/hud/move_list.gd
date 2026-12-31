class_name MoveList
extends Control
## The player's buttons and what their trade calls each move, low on the
## right, across from their own breath and focus. No card behind it: letters
## with a line of ink, and a key cut like the plates of the bars. The key of
## the move in hand lights up, and a move there is no breath or focus for goes
## dull, so the list also says what can be done now.

const WIDE: float = 520.0
const ROW: float = 41.0
const KEY_TALL: float = 28.0
const LETTERS: int = 28
const SMALL: int = 21
const BREATH := Color(0.56, 0.80, 0.90)
const DULL := Color(0.56, 0.52, 0.53)
const FOOT := Color(0.87, 0.84, 0.78)
## Seconds a key takes to go dark again.
const GLOWS: float = 0.22

var fighter: Fighter
var gamepad: bool = false
## Slot, button, move name, cost in words.
var rows: Array[Array] = []
var _lit: Array[float] = []
var _ready_now: Array[bool] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## `entries` are slot, button, name and cost, from the top.
func fill(who: Fighter, entries: Array[Array], on_pad: bool) -> void:
	fighter = who
	gamepad = on_pad
	rows = entries
	_lit.resize(rows.size())
	_ready_now.resize(rows.size())
	_ready_now.fill(true)
	size = Vector2(WIDE, ROW * rows.size() + 34.0)
	queue_redraw()


func _process(delta: float) -> void:
	if fighter == null or not is_visible_in_tree():
		return
	var changed := false
	for i: int in rows.size():
		var slot: StringName = rows[i][0]
		var held: bool = fighter.guarding if slot == Sim.SLOT_GUARD \
			else fighter.status == Fighter.Status.MOVE and fighter.current_slot == slot
		var lit: float = 1.0 if held else maxf(0.0, _lit[i] - delta / GLOWS)
		var ready: bool = can(slot)
		if lit != _lit[i] or ready != _ready_now[i]:
			_lit[i] = lit
			_ready_now[i] = ready
			changed = true
	if changed:
		queue_redraw()


## Whether there is breath and focus for it.
func can(slot: StringName) -> bool:
	var move: MoveBehaviour = fighter.moves.get(slot)
	return move == null or (fighter.breath >= move.data.breath_cost and fighter.focus >= move.data.focus_cost)


func _draw() -> void:
	var font: Font = UiKit.body_font()
	for i: int in rows.size():
		var top: float = i * ROW
		# Out of reach is dull, never see-through: a faint letter with a line round it cannot be read.
		var seen: float = 1.0 if _ready_now[i] or _lit[i] > 0.0 else 0.0
		var left: float = _key(String(rows[i][1]), top, _lit[i], seen) - 14.0 - 7.0 * _lit[i]
		var called: String = rows[i][2]
		var wide: float = font.get_string_size(called, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS).x
		_write(called, LETTERS, Vector2(left - wide, top + 24.0), DULL.lerp(UiKit.PAPER, seen))
		var cost: String = rows[i][3]
		if cost.ends_with(" breath"):
			cost = cost.trim_suffix(" breath")
			var room: float = font.get_string_size(cost, HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL).x
			_write(cost, SMALL, Vector2(left - wide - 12.0 - room, top + 23.0), DULL.lerp(BREATH, seen))
	var foot: String = "Right stick click: lock on" if gamepad else "WASD move  ·  Tab lock on  ·  F1 hides this"
	var long: float = font.get_string_size(foot, HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL).x
	_write(foot, SMALL, Vector2(WIDE - long, rows.size() * ROW + 25.0), FOOT)


## The button, right against the edge. Returns where it begins.
func _key(button: String, top: float, lit: float, seen: float) -> float:
	var face: Color = UiKit.PAPER.lerp(fighter.element.badge.lightened(0.25) if fighter.element != null else Color.YELLOW, lit)
	face = DULL.lerp(face, seen)
	var ink: Color = UiKit.INK
	if button.ends_with(" click"):
		_mouse(Vector2(WIDE - 22.0, top + KEY_TALL * 0.5), button.begins_with("Left"), face, lit)
		return WIDE - 44.0
	var font: Font = UiKit.display_font()
	var letters: int = 20 if button.length() < 3 else 16
	var words: float = font.get_string_size(button, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	var wide: float = maxf(34.0, words + 16.0)
	var lean: float = 7.0
	var from: float = WIDE - wide - lean
	for grow: float in [4.0, 0.0]:
		draw_colored_polygon(PackedVector2Array([Vector2(from + lean - grow, top - grow), Vector2(WIDE + grow, top - grow),
			Vector2(WIDE - lean + grow, top + KEY_TALL + grow), Vector2(from - grow, top + KEY_TALL + grow)]),
			ink if grow > 0.0 else face)
	draw_string(font, Vector2(from + (wide + lean - words) * 0.5, top + KEY_TALL * 0.5 + letters * 0.37), button,
		HORIZONTAL_ALIGNMENT_LEFT, -1, letters, ink)
	return from


## A mouse seen from above, with the button that is meant filled in.
func _mouse(middle: Vector2, left_one: bool, face: Color, lit: float) -> void:
	var half := Vector2(11.0, 14.5)
	draw_colored_polygon(_shell(middle, half + Vector2(4, 4)), UiKit.INK)
	draw_colored_polygon(_shell(middle, half), face)
	# The button: the upper quarter on its side.
	var button := PackedVector2Array([middle + Vector2(0, -2)])
	for i: int in 9:
		var a: float = PI * 0.5 * i / 8.0
		var round_it := Vector2(-cos(a) if left_one else cos(a), -sin(a))
		button.append(middle + Vector2(round_it.x * half.x, minf(-2.0, round_it.y * half.y)))
	draw_colored_polygon(button, UiKit.HURT if lit <= 0.0 else UiKit.INK)
	draw_line(middle + Vector2(-half.x, -2), middle + Vector2(half.x, -2), UiKit.INK, 2.0)
	draw_line(middle + Vector2(0, -half.y), middle + Vector2(0, -2), UiKit.INK, 2.0)


static func _shell(middle: Vector2, half: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in 28:
		var a: float = TAU * i / 28.0
		# Squarer than an egg.
		out.append(middle + Vector2(signf(cos(a)) * pow(absf(cos(a)), 0.72) * half.x, signf(sin(a)) * pow(absf(sin(a)), 0.72) * half.y))
	return out


func _write(words: String, letters: int, at: Vector2, colour: Color) -> void:
	draw_string_outline(UiKit.body_font(), at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, 10, UiKit.INK)
	draw_string(UiKit.body_font(), at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, colour)
