class_name DuelMeters
extends Control
## The player's own breath and focus, in the lower corner on their side and
## off the floor the fight happens on. Breath is a row of plates, each one
## special's worth, so "can I" is a glance. Focus fills beneath it, and when
## it is full the signature's button and name stand over both.

const WIDE: float = 430.0
const TALL: float = 26.0
const THIN: float = 12.0
## How far the slant of every plate leans, to match the health bars.
const LEAN: float = 0.62
## Seconds the row shakes and burns red after a move was refused.
const REFUSED: float = 0.34
const STEAM := Color(0.89, 0.86, 0.82)
const EMPTY := Color(0.24, 0.20, 0.25)
## How much of a plate's height breath fills that is not a whole special yet.
const FILLING: float = 0.5

var fighter: Fighter
## What the signature button is called on this player's device.
var key_name: String = "Q"
var _refused: float = 9.0
var _lacks: String = ""
var _breath: float = 1.0
var _focus: float = 0.0
var _ready_for: float = -1.0
## 0 to 1: how far the word for being out of sight has come in.
var _unseen: float = 0.0


func _init() -> void:
	size = Vector2(WIDE, 120)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## A move was asked for that there is no breath or focus for.
func refuse(what: StringName = &"no_breath") -> void:
	_refused = 0.0
	_lacks = "Not enough breath" if what == &"no_breath" else "Focus is not full yet"


func _process(delta: float) -> void:
	if fighter == null or not visible:
		return
	_refused += delta
	# The bars follow what is spent quickly and what comes back at its pace.
	_breath = lerpf(_breath, clampf(fighter.breath / Fighter.MAX_BREATH, 0.0, 1.0), clampf(delta * 18.0, 0.0, 1.0))
	_focus = lerpf(_focus, clampf(fighter.focus / Fighter.MAX_FOCUS, 0.0, 1.0), clampf(delta * 12.0, 0.0, 1.0))
	_unseen = move_toward(_unseen, 1.0 if unseen() else 0.0, delta * 6.0)
	if fighter.focus >= Fighter.MAX_FOCUS * 0.999:
		_ready_for = maxf(0.0, _ready_for) + delta
	else:
		_ready_for = -1.0
	queue_redraw()


## True while no opponent who is still standing can make the player out.
## Steam hides a fighter whole from the other side, and only this says so on
## the player's own.
func unseen() -> bool:
	var watched := false
	for other: Fighter in fighter.world.fighters:
		if other.team != fighter.team and not other.is_knocked_out():
			if not fighter.world.ground.hides(fighter, other):
				return false
			watched = true
	return watched


func _draw() -> void:
	if fighter == null:
		return
	if _unseen > 0.0:
		_write(UiKit.body_font(), "Hidden in steam", 30, Vector2(8.0 - 24.0 * (1.0 - _unseen), -16), Color(STEAM, _unseen))
	var no: float = clampf(1.0 - _refused / REFUSED, 0.0, 1.0)
	var breath_no: float = no if _lacks.contains("breath") else 0.0
	var focus_no: float = no - breath_no
	var top := Vector2(sin(_refused * 62.0) * 8.0 * breath_no, 52)
	var special: MoveBehaviour = fighter.moves.get(Sim.SLOT_RANGED)
	var each: float = 1.0
	if special != null and special.data.breath_cost > 0.0:
		each = special.data.breath_cost / Fighter.MAX_BREATH
	_plate(top + Vector2(-5, -5), WIDE + 10.0, TALL + 10.0, UiKit.INK)
	var cool: Color = Color(0.56, 0.80, 0.90).lerp(UiKit.HURT, breath_no)
	var at: float = 0.0
	while at < 0.995:
		var end: float = minf(at + each, 1.0)
		var from: float = at * WIDE + (2.0 if at > 0.0 else 0.0)
		var to: float = end * WIDE - (2.0 if end < 1.0 else 0.0)
		_plate(top + Vector2(from, 0), to - from, TALL, EMPTY)
		# A plate that is not full yet stands half as high as one that can be
		# spent. Only a duller blue was hard to tell from the empty part.
		var full: bool = _breath >= end - 0.004
		var fill: float = clampf(_breath * WIDE, from, to) - from
		if full:
			_plate(top + Vector2(from, 0), fill, TALL, cool)
			_plate(top + Vector2(from, 0), fill, TALL * 0.34, cool.lightened(0.35))
		else:
			var down: float = TALL * (1.0 - FILLING)
			_plate(top + Vector2(from - down * LEAN, down), fill, TALL * FILLING, cool.darkened(0.12))
		at = end
	var low := Vector2(-TALL * LEAN - 6.0 + sin(_refused * 62.0) * 8.0 * focus_no, 52 + TALL + 11)
	var accent: Color = fighter.element.badge.lightened(0.3) if fighter.element != null else Color.YELLOW
	if _ready_for >= 0.0:
		accent = accent.lightened(0.28 + 0.22 * sin(_ready_for * 7.0))
	_plate(low + Vector2(-4, -4), WIDE * 0.8 + 8.0, THIN + 8.0, UiKit.INK)
	_plate(low, WIDE * 0.8, THIN, EMPTY.lerp(UiKit.HURT, focus_no))
	_plate(low, WIDE * 0.8 * _focus, THIN, accent)
	if _ready_for >= 0.0 and fighter.moves.has(Sim.SLOT_SIGNATURE):
		_draw_ready(fighter.moves[Sim.SLOT_SIGNATURE].data.display_name.to_upper(), accent)
	elif _refused < 1.0 and _lacks != "":
		_write(UiKit.body_font(), _lacks, 30, Vector2(8, 30), Color(UiKit.PAPER, clampf((1.0 - _refused) * 5.0, 0.0, 1.0)))


func _draw_ready(called: String, accent: Color) -> void:
	var font: Font = UiKit.display_font()
	var grow: float = lerpf(1.5, 1.0, UiKit.settle(_ready_for / 0.2))
	var key_wide: float = maxf(40.0, font.get_string_size(key_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 22.0)
	draw_set_transform(Vector2(8.0 + key_wide * 0.5, 20), 0.0, Vector2(grow, grow))
	draw_rect(Rect2(-key_wide * 0.5 - 4.0, -24, key_wide + 8.0, 48), UiKit.INK)
	draw_rect(Rect2(-key_wide * 0.5, -20, key_wide, 36), accent)
	var letter: float = font.get_string_size(key_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	draw_string(font, Vector2(-letter * 0.5, 8), key_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, UiKit.INK)
	draw_set_transform(Vector2.ZERO)
	_write(font, called, 28, Vector2(8.0 + key_wide + 18.0, 30), UiKit.PAPER)


func _write(font: Font, words: String, letters: int, at: Vector2, colour: Color) -> void:
	draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, 11, Color(UiKit.INK, colour.a))
	draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, colour)


func _plate(at: Vector2, wide: float, tall: float, colour: Color) -> void:
	if wide < 1.0:
		return
	var lean: float = tall * LEAN
	draw_colored_polygon(PackedVector2Array([at, at + Vector2(wide, 0),
		at + Vector2(wide - lean, tall), at + Vector2(-lean, tall)]), colour)
