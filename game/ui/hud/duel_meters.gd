class_name DuelMeters
extends Control
## The player's own breath and focus, low in the middle where the eye already
## is. Breath is cut into what a special costs, so "can I" is a glance.
## Focus fills beneath it and lights up when the signature is ready.

const WIDE: float = 460.0

var fighter: Fighter
## What the signature button is called on this player's device.
var key_name: String = "Q"
var _refused_at: int = -100
var _full_since: int = -1


func _init() -> void:
	size = Vector2(WIDE, 74)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## A move was asked for that there is no breath or focus for.
func refuse() -> void:
	_refused_at = Stepped.tick()


func _physics_process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if fighter == null:
		return
	var shake: float = 0.0
	var since: int = Stepped.tick() - _refused_at
	if since < 18:
		shake = 7.0 * (1.0 if (since / 3) % 2 == 0 else -1.0) * (1.0 - since / 18.0)
	var breath: float = clampf(fighter.breath / Fighter.MAX_BREATH, 0.0, 1.0)
	var at := Vector2(shake, 0)
	_plate(at, WIDE, 24.0, UiKit.INK)
	_plate(at + Vector2(5, 5), WIDE - 10.0, 14.0, Color(0.30, 0.25, 0.30))
	var cool := Color(0.56, 0.80, 0.90)
	if since < 18:
		cool = UiKit.HURT
	_plate(at + Vector2(5, 5), (WIDE - 10.0) * breath, 14.0, cool)
	var special: MoveBehaviour = fighter.moves.get(Sim.SLOT_RANGED)
	if special != null and special.data.breath_cost > 0.0:
		var each: float = special.data.breath_cost / Fighter.MAX_BREATH
		var mark: float = each
		while mark < 0.99:
			_plate(at + Vector2(5.0 + (WIDE - 10.0) * mark - 1.5, 5), 3.0, 14.0, UiKit.INK)
			mark += each
	var focus: float = clampf(fighter.focus / Fighter.MAX_FOCUS, 0.0, 1.0)
	var full: bool = focus >= 0.999
	if full and _full_since < 0:
		_full_since = Stepped.drawing()
	elif not full:
		_full_since = -1
	var accent: Color = fighter.element.badge.lightened(0.3) if fighter.element != null else Color.YELLOW
	var low := Vector2(0, 32)
	_plate(low, WIDE, 18.0, UiKit.INK)
	_plate(low + Vector2(4, 4), WIDE - 8.0, 10.0, Color(0.30, 0.25, 0.30))
	if full:
		accent = accent.lightened(0.45) if (Stepped.drawing() - _full_since) % 6 < 3 else accent
	_plate(low + Vector2(4, 4), (WIDE - 8.0) * focus, 10.0, accent)
	if full and fighter.moves.has(Sim.SLOT_SIGNATURE):
		var words: String = "%s   %s" % [key_name, fighter.moves[Sim.SLOT_SIGNATURE].data.display_name.to_upper()]
		var font: Font = UiKit.display_font()
		var wide: float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var where := Vector2((WIDE - wide) * 0.5, 80)
		draw_string_outline(font, where, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 10, UiKit.INK)
		draw_string(font, where, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UiKit.PAPER)


func _plate(at: Vector2, wide: float, tall: float, colour: Color) -> void:
	if wide < 1.0:
		return
	var lean: float = tall * 0.35
	draw_colored_polygon(PackedVector2Array([at + Vector2(lean, 0), at + Vector2(wide + lean, 0),
		at + Vector2(wide - lean, tall), at + Vector2(-lean, tall)]), colour)
