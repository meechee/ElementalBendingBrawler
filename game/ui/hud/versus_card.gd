class_name VersusCard
extends Control
## Who meets whom: two halves of torn paper in the colours of the two trades,
## each with its fighter on it, caught in the middle of a blow. It stands in front of the arena while that is being got ready, and
## then the halves come apart on the first look at the fight. Below, one thing
## worth knowing.

## Seconds the names take to come in, and the halves to go.
const COMES: float = 0.42
const GOES: float = 0.40
## By now everything on it has come in.
const AT_REST: float = 0.70
## How far the tear leans across the 1080-high layout.
const LEANS: float = 300.0
const EDGE: float = 30.0
## How large a fighter's picture is drawn, and the line their feet are on.
const FIGURE: float = 1180.0
const FLOOR_AT: float = 905.0
const LETTERS: int = 172
const NAME_AT: float = 930.0
## Strokes behind a fighter: height, half length at the most, thickness,
## whether it is in the element's main colour or its bright one, and how much
## shorter than the longest it stays at each end.
const STROKES: Array[Array] = [
	[430.0, 620.0, 250.0, true, 0.0],
	[690.0, 520.0, 120.0, true, 60.0],
	[250.0, 420.0, 26.0, false, 120.0],
	[815.0, 380.0, 20.0, false, 160.0],
]
const TILT: float = 0.16
## Every one of these is a rule of the fight; see docs/DECISIONS.md.
## (no more than one line each)
const TIPS: Array[String] = [
	"Fire on wet ground makes steam. Whoever stands in it is out of sight.",
	"Wind blows steam away, and it feeds a fire.",
	"Throw them into stone: it hurts them, and it breaks the stone.",
	"Guard just as a blow lands and it costs you nothing.",
	"Thrown down? Dodge as you land and you roll up at once.",
	"Light blows are free. When one lands, a stronger move follows at once.",
	"Keep running one way and you get faster.",
	"Wet ground slips under your feet. The Tidewright is at home on it.",
	"Stone that has been raised stays, for both of you.",
	"Lock on to circle them. Let go to look around.",
]

var left: ElementDef
var right: ElementDef
var left_name: String = ""
var right_name: String = ""
var tip: String = ""
var _figures: Array[VersusFigure] = [null, null]
## Seconds it has been seen for.
var age: float = 0.0
var _gone: float = -1.0


## A card on a layer in front of everything else.
static func sheet(cfg: MatchConfig) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 90
	layer.add_child(make(cfg))
	return layer


static func make(cfg: MatchConfig) -> VersusCard:
	var c := VersusCard.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.tip = TIPS[posmod(cfg.seed_value, TIPS.size())]
	if cfg.combatants.size() == 2:
		c.left = ElementRegistry.get_element(cfg.combatants[0].element_id)
		c.right = ElementRegistry.get_element(cfg.combatants[1].element_id)
		c.left_name = cfg.combatants[0].display_name
		c.right_name = cfg.combatants[1].display_name
	return c


## The two are built here, where the size of the screen is known. A trade
## without a body of its own is shown by name alone.
func _ready() -> void:
	if left == null:
		return
	var tall: int = clampi(roundi(get_viewport_rect().size.y * get_viewport().get_screen_transform().get_scale().y * FIGURE / 1080.0), 256, 2048)
	_figures[0] = VersusFigure.make(left.id, 0, tall)
	_figures[1] = VersusFigure.make(right.id, int(right == left), tall)
	for f: VersusFigure in _figures:
		if f != null:
			add_child(f)


## Come apart.
func part() -> void:
	if _gone < 0.0:
		_gone = 0.0


func has_gone() -> bool:
	return _gone >= GOES


func is_parting() -> bool:
	return _gone >= 0.0


func _process(delta: float) -> void:
	# The frames in which the arena is got ready are long. Whatever they take,
	# the names are seen coming in.
	var tick: float = minf(delta, 1.0 / 30.0)
	age += tick
	if _gone >= 0.0:
		_gone += tick
	queue_redraw()


## Letters on this colour are ink or paper, whichever reads better.
static func letters_on(ground: Color) -> Color:
	return UiKit.INK if ground.get_luminance() > 0.35 else UiKit.PAPER


func _draw() -> void:
	# As high as the screen, 1080 lines; however wide it is, the middle is x 0.
	var fit: float = size.y / 1080.0
	var half: float = size.x * 0.5 / fit
	var away: float = 0.0
	if _gone >= 0.0:
		var u: float = clampf(_gone / GOES, 0.0, 1.0)
		away = u * u * (half + LEANS)
	for side: float in [-1.0, 1.0]:
		var def: ElementDef = left if side < 0.0 else right
		draw_set_transform(Vector2(size.x * 0.5 + side * away * fit, 0.0), 0.0, Vector2(fit, fit))
		_draw_half(side, half + LEANS, def)
	# A hand may reach over the tear, so nobody is drawn before both halves are.
	if left != null:
		for side: float in [-1.0, 1.0]:
			draw_set_transform(Vector2(size.x * 0.5 + side * away * fit, 0.0), 0.0, Vector2(fit, fit))
			_draw_figure(side, _middle(side, half))
		for side: float in [-1.0, 1.0]:
			draw_set_transform(Vector2(size.x * 0.5 + side * away * fit, 0.0), 0.0, Vector2(fit, fit))
			_draw_name(side, half)
	# The strip with the tip drops away as they part.
	draw_set_transform(Vector2(size.x * 0.5, away * 0.35 * fit), 0.0, Vector2(fit, fit))
	if left != null:
		_draw_tip(half)
	draw_set_transform(Vector2.ZERO)


## The middle of what can be seen of one half.
static func _middle(side: float, half: float) -> float:
	return side * (half * 0.5 + 30.0)


func _draw_half(side: float, wide: float, def: ElementDef) -> void:
	var ground: Color = def.shadow if def != null else UiKit.PAPER
	var stroke: Color = def.main if def != null else Color(0.90, 0.85, 0.73)
	if side > 0.0 and left != null and left == right:
		# The same trade twice: the other half is the deeper one.
		ground = ground.darkened(0.30)
		stroke = stroke.darkened(0.25)
	var tear: PackedVector2Array = _tear()
	var whole := PackedVector2Array(tear)
	whole.append(Vector2(side * wide, 1090.0))
	whole.append(Vector2(side * wide, -10.0))
	draw_colored_polygon(whole, ground)
	if def != null:
		_draw_strokes(side, wide - LEANS, stroke, def.accent)
	# The torn edge, in ink, on this half's own side.
	var lip := PackedVector2Array(tear)
	for i: int in range(tear.size() - 1, -1, -1):
		var rough: float = float(hash([i, side, 3]) % 100) / 100.0
		lip.append(tear[i] + Vector2(side * EDGE * (0.45 + 0.8 * rough), 0.0))
	draw_colored_polygon(lip, UiKit.INK)


## The line down the middle where the paper is torn.
static func _tear() -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in 19:
		var u: float = i / 18.0
		var rough: float = float(hash([i, 11]) % 100) / 100.0 - 0.5
		out.append(Vector2(lerpf(LEANS * 0.5, -LEANS * 0.5, u) + rough * 44.0, lerpf(-10.0, 1090.0, u)))
	return out


## A few broad strokes of the element behind the fighter, laid down one after
## the other the way a brush goes.
func _draw_strokes(side: float, half: float, main: Color, accent: Color) -> void:
	for i: int in STROKES.size():
		var s: Array = STROKES[i]
		var u: float = UiKit.settle((age - 0.06 * i) / COMES)
		if u <= 0.0:
			continue
		var thick: float = s[2]
		# From near the edge of the screen to short of the tear, as far as the
		# hairs of the brush run out.
		var outer: float = minf(half - 24.0 - float(s[4]), half * 0.5 + 30.0 + float(s[1]))
		var inner: float = side * lerpf(LEANS * 0.5, -LEANS * 0.5, float(s[0]) / 1080.0) + 70.0 + minf(thick * 0.8, 130.0) + float(s[4]) * 1.4
		var long: float = outer - inner
		# Each grows from the outer end.
		var at := Vector2(side * lerpf(outer, (outer + inner) * 0.5, u), s[0])
		var turned: Transform2D = Transform2D(TILT * -side, at).scaled_local(Vector2(maxf(u, 0.02) * -side, 1.0))
		var paint: Color = main if s[3] else accent
		draw_colored_polygon(turned * _stroke(long, thick, i * 7 + int(side)), paint)
		for hair: PackedVector2Array in _dry_end(long, thick, i * 7 + int(side)):
			draw_colored_polygon(turned * hair, paint)


## One stroke `long` and `thick`: full where the brush went down, thinner
## towards the end.
static func _stroke(long: float, thick: float, salt: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var steps: int = 64
	for way: float in [-1.0, 1.0]:
		for i: int in steps + 1:
			var u: float = float(i if way < 0.0 else steps - i) / steps
			# A quarter circle at the start, and an edge that wavers.
			var start: float = clampf(u * long / (thick * 0.42), 0.0, 1.0)
			var full: float = sqrt(1.0 - (1.0 - start) * (1.0 - start)) * (1.0 - 0.28 * u * u)
			var waver: float = sin(u * 19.0 + salt * way) * 0.018 + sin(u * 47.0 + salt) * 0.012
			out.append(Vector2((u - 0.5) * long, way * thick * 0.5 * (full * (0.97 + waver) + 0.004)))
	return out


## Where the brush was lifted the hairs come apart: a few long thin points
## past the end of the stroke.
static func _dry_end(long: float, thick: float, salt: int) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var end: float = thick * 0.5 * 0.72 * 0.97
	var at: float = -end
	var i: int = 0
	while at < end - 1.0:
		var a: float = float(hash([i, salt, 5]) % 100) / 100.0
		var b: float = float(hash([i, salt, 6]) % 100) / 100.0
		var wide: float = minf(thick * lerpf(0.05, 0.20, a * a), end - at)
		# No two hairs run out in the same place.
		var past: float = minf(long * 0.16, thick * 1.1) * lerpf(0.15, 1.0, b)
		out.append(PackedVector2Array([Vector2(long * 0.495, at), Vector2(long * 0.5 + past * 0.6, at + wide * 0.2),
			Vector2(long * 0.5 + past, at + wide * 0.45), Vector2(long * 0.5 + past * 0.5, at + wide * 0.75), Vector2(long * 0.495, at + wide)]))
		at += wide
		i += 1
	return out


## They face each other: the pictures all look right, so the one on the
## right is turned over.
func _draw_figure(side: float, middle: float) -> void:
	var figure: VersusFigure = _figures[0 if side < 0.0 else 1]
	if figure == null:
		return
	var u: float = UiKit.settle((age - 0.04) / (COMES * 1.2))
	var x: float = middle + side * (1.0 - u) * 900.0 - side * minf(age * 14.0, 40.0)
	var box := Rect2(x - FIGURE * 0.5, FLOOR_AT - FIGURE * VersusFigure.FEET_AT, FIGURE, FIGURE)
	if side > 0.0:
		box.size.x = -FIGURE  # turned over, in the same place
	draw_texture_rect(figure.get_texture(), box, false)


func _draw_name(side: float, half: float) -> void:
	var def: ElementDef = left if side < 0.0 else right
	var who: String = left_name if side < 0.0 else right_name
	var ink: Color = letters_on(def.shadow)
	var middle: float = _middle(side, half)
	var display: Font = UiKit.display_font()
	var body: Font = UiKit.body_font()
	var come: float = (1.0 - UiKit.settle((age - 0.10) / COMES)) * 1400.0 * side
	var called: String = def.element_name.to_upper()
	var wide: float = display.get_string_size(called, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS).x
	# To the outside, clear of the line of the tear, and on the screen.
	var at: float = side * minf(absf(middle) + 60.0, half - 48.0 - wide * 0.5)
	var from := Vector2(at - wide * 0.5 + come, NAME_AT)
	draw_string_outline(display, from, called, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS, 28, UiKit.INK)
	draw_string(display, from, called, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS, UiKit.PAPER)
	var line: String = "%s, the %s" % [who, def.trade_name]
	var long: float = body.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
	draw_string(body, Vector2(middle - long * 0.5 + come * 1.1, 92.0), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, ink)


## Along the foot of both halves, on a strip of its own.
func _draw_tip(half: float) -> void:
	var body: Font = UiKit.body_font()
	var u: float = UiKit.settle((age - 0.22) / COMES)
	if u <= 0.0:
		return
	var long: float = body.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
	var at := Vector2(0.0, 1022.0 + (1.0 - u) * 140.0)
	draw_colored_polygon(Transform2D(0.0, at) * UiKit.torn_outline(Vector2.ZERO, minf(long * 0.5 + 60.0, half), 36.0, 4), UiKit.INK)
	draw_string(body, at + Vector2(-long * 0.5, 13.0), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, UiKit.PAPER)
