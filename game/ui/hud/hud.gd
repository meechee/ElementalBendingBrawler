class_name Hud
extends CanvasLayer
## Match HUD: a card per fighter (name, trade, health, breath, focus, round
## wins), the round clock, and the announcer line in the middle.

const INK := Color(0.16, 0.13, 0.17)
const PAPER := Color(0.97, 0.94, 0.86)
## Height of the band of cards and clock along the top, in the 1080-high
## layout. Cameras keep the fight below it.
const BAND_HEIGHT: float = 112.0
const ANNOUNCE_TOP: float = 150.0
## Every character the announcer line shows.
const LETTERING: String = "FIGHT DOWN DRAW TAKES THE ROUND WINS TEAM BOT P 0123456789"
## slot, keyboard and mouse, gamepad, name when the trade has no move there
const CONTROL_ROWS: Array[Array] = [
	[&"light", "Left click", "X", "Light"],
	[&"heavy", "Right click", "Y", "Heavy"],
	[&"ranged", "E", "RT", "Special"],
	[&"signature", "Q", "B", "Signature"],
	[&"guard", "Shift", "LT", "Guard"],
	[&"mobility", "Space", "A", "Dash"],
]

var brawl: BrawlMatch
var _cards: Array[Dictionary] = []
var _clock: Label
var _round: Label
var _announce: Label
var _hint: Label
var _announce_until: int = 0
var _root: Control
var _controls: Control
var _controls_for: Fighter
var _lettering_frames: int = 0
var _control_rows: Array[Dictionary] = []


func attach(match_node: BrawlMatch, hint_text: String = "") -> void:
	brawl = match_node
	_build(hint_text)
	brawl.phase_changed.connect(_on_phase)
	brawl.world.combat_event.connect(_on_event)
	_on_phase(brawl.phase)


func _build(hint_text: String) -> void:
	# Everything sits inside a centred 16:9 area, so an ultrawide screen
	# gets more arena at the sides and the HUD stays where the eye expects.
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_CENTER)
	root.offset_left = -960
	root.offset_right = 960
	root.offset_top = -540
	root.offset_bottom = 540
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_root = root

	# One band along the top: half the fighters, the clock, the other half.
	# The clock is part of the band, so it never sits over the fight.
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	row.offset_left = 16
	row.offset_right = -16
	row.offset_top = 14
	row.add_theme_constant_override(&"separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(row)
	var fighters: Array[Fighter] = brawl.world.fighters
	var left: int = (fighters.size() + 1) / 2
	var card_width: float = 250.0 if fighters.size() > 4 else 280.0
	for i: int in left:
		_cards.append(_make_card(row, fighters[i], card_width))
	var middle := VBoxContainer.new()
	middle.custom_minimum_size = Vector2(190, 0)
	middle.add_theme_constant_override(&"separation", -6)
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(middle)
	_clock = _label(middle, 50, PAPER)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_round = _label(middle, 15, PAPER)
	_round.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i: int in range(left, fighters.size()):
		_cards.append(_make_card(row, fighters[i], card_width))

	# The announcer line sits in the upper third: clear of the band, and
	# above the player's own fighter in the third-person view.
	_announce = _label(root, 104, PAPER)
	_announce.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_announce.offset_left = -800
	_announce.offset_right = 800
	_announce.offset_top = ANNOUNCE_TOP
	_announce.offset_bottom = ANNOUNCE_TOP + 150
	_announce.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_announce.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_announce.add_theme_constant_override(&"outline_size", 20)

	_hint = _label(root, 18, PAPER)
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint.offset_left = 24
	_hint.offset_top = -64
	_hint.offset_bottom = -18
	_hint.offset_right = 1400
	_hint.text = hint_text


## Draw every letter the announcer line can show for a few frames, so the
## big lettering is ready before it is needed. Only call this behind the
## loading curtain.
func prewarm_lettering(frames: int) -> void:
	_lettering_frames = frames


## Show one player's buttons with the names of their own trade's moves, in
## the bottom right corner. `gamepad` picks which button names are shown.
## A row dims while its move cannot be used (not enough breath or focus).
func show_controls(fighter: Fighter, gamepad: bool) -> void:
	if _controls != null:
		_controls.queue_free()
	_control_rows.clear()
	_controls_for = fighter
	var panel := PanelContainer.new()
	panel.name = "Controls"
	panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_right = -18
	panel.offset_bottom = -18
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(PAPER, 0.88)
	box.border_color = INK
	box.set_border_width_all(3)
	box.border_width_bottom = 6
	box.set_corner_radius_all(10)
	box.set_content_margin_all(12)
	panel.add_theme_stylebox_override(&"panel", box)
	_root.add_child(panel)
	_controls = panel
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 3)
	panel.add_child(col)
	var main: Color = fighter.element.badge if fighter.element != null else Color.GRAY
	var title := Label.new()
	title.text = "%s  ·  %s" % [fighter.element.trade_name if fighter.element != null else "", "gamepad" if gamepad else "keyboard and mouse"]
	title.add_theme_font_size_override(&"font_size", 17)
	title.add_theme_color_override(&"font_color", main.darkened(0.35))
	col.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override(&"h_separation", 14)
	grid.add_theme_constant_override(&"v_separation", 2)
	col.add_child(grid)
	for entry: Array in control_entries(fighter, gamepad):
		var key := Label.new()
		key.text = entry[1]
		key.add_theme_font_size_override(&"font_size", 18)
		key.add_theme_color_override(&"font_color", INK)
		grid.add_child(key)
		var what := Label.new()
		what.text = entry[2]
		what.add_theme_font_size_override(&"font_size", 18)
		what.add_theme_color_override(&"font_color", main.darkened(0.45))
		grid.add_child(what)
		var cost := Label.new()
		cost.text = entry[3]
		cost.add_theme_font_size_override(&"font_size", 15)
		cost.add_theme_color_override(&"font_color", Color(INK, 0.7))
		grid.add_child(cost)
		_control_rows.append({"slot": entry[0], "labels": [key, what, cost]})
	var foot := Label.new()
	foot.text = ("Press right stick to lock on" if gamepad else "WASD move  ·  Tab lock on") \
		+ "  ·  F1 hides this"
	foot.add_theme_font_size_override(&"font_size", 15)
	foot.add_theme_color_override(&"font_color", Color(INK, 0.7))
	col.add_child(foot)


## Slot, button, move name and cost for each of a player's buttons.
static func control_entries(fighter: Fighter, gamepad: bool) -> Array[Array]:
	var out: Array[Array] = []
	for entry: Array in CONTROL_ROWS:
		var slot: StringName = entry[0]
		var move: MoveData = fighter.moves[slot].data if fighter.moves.has(slot) else null
		out.append([slot, entry[2] if gamepad else entry[1], move.display_name if move != null else String(entry[3]), _cost_text(slot, move)])
	return out


## The lines of the controls panel, as [button, move name, cost] strings.
func controls_text() -> Array[PackedStringArray]:
	var out: Array[PackedStringArray] = []
	for row: Dictionary in _control_rows:
		var labels: Array = row["labels"]
		out.append(PackedStringArray([(labels[0] as Label).text, (labels[1] as Label).text, (labels[2] as Label).text]))
	return out


static func _cost_text(slot: StringName, move: MoveData) -> String:
	if slot == Sim.SLOT_GUARD:
		return "hold"
	if move == null:
		return ""
	if move.focus_cost > 0.0:
		return "full focus"
	if move.breath_cost > 0.0:
		return "%d breath" % int(move.breath_cost)
	return "free"


func _unhandled_key_input(event: InputEvent) -> void:
	if _controls != null and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		_controls.visible = not _controls.visible
		get_viewport().set_input_as_handled()


func _make_card(row: HBoxContainer, f: Fighter, width: float) -> Dictionary:
	var main: Color = f.element.badge if f.element != null else Color.GRAY
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(width, 0)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(PAPER, 0.92)
	box.border_color = INK
	box.set_border_width_all(3)
	box.border_width_bottom = 6
	box.set_corner_radius_all(10)
	box.set_content_margin_all(10)
	panel.add_theme_stylebox_override(&"panel", box)
	row.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 4)
	panel.add_child(col)
	var top := HBoxContainer.new()
	col.add_child(top)
	var chip := ColorRect.new()
	chip.color = main
	chip.custom_minimum_size = Vector2(16, 16)
	top.add_child(chip)
	var name_label := Label.new()
	name_label.text = "%s  %s" % [f.display_name, f.element.trade_name if f.element != null else ""]
	name_label.add_theme_font_size_override(&"font_size", 20)
	name_label.add_theme_color_override(&"font_color", INK)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	top.add_child(name_label)
	var pips := Label.new()
	pips.add_theme_font_size_override(&"font_size", 20)
	pips.add_theme_color_override(&"font_color", main.darkened(0.2))
	top.add_child(pips)
	var health: ProgressBar = _bar(col, 22, main, f.max_health)
	var breath: ProgressBar = _bar(col, 8, Color(0.55, 0.75, 0.85), Fighter.MAX_BREATH)
	var focus: ProgressBar = _bar(col, 6, f.element.badge.lightened(0.3) if f.element != null else Color.YELLOW, Fighter.MAX_FOCUS)
	return {"fighter": f, "panel": panel, "health": health, "breath": breath, "focus": focus, "pips": pips}


func _bar(parent: Control, height: float, colour: Color, max_value: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = max_value
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, height)
	var fill := StyleBoxFlat.new()
	fill.bg_color = colour
	fill.set_corner_radius_all(4)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(INK, 0.85)
	back.set_corner_radius_all(4)
	bar.add_theme_stylebox_override(&"fill", fill)
	bar.add_theme_stylebox_override(&"background", back)
	parent.add_child(bar)
	return bar


func _label(parent: Control, size: int, colour: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", colour)
	l.add_theme_color_override(&"font_outline_color", INK)
	l.add_theme_constant_override(&"outline_size", maxi(6, size / 6))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _process(_delta: float) -> void:
	if brawl == null:
		return
	for card: Dictionary in _cards:
		var f: Fighter = card["fighter"]
		(card["health"] as ProgressBar).value = f.health
		(card["breath"] as ProgressBar).value = f.breath
		(card["focus"] as ProgressBar).value = f.focus
		(card["pips"] as Label).text = "●".repeat(brawl.wins.get(f.team, 0))
		(card["panel"] as Control).modulate = Color(1, 1, 1, 0.45) if f.is_knocked_out() else Color.WHITE
	_dim_controls()
	_clock.text = str(brawl.seconds_left())
	_round.text = "Round %d  ·  first to %d" % [brawl.round_number, brawl.config.rounds_to_win]
	if _lettering_frames > 0:
		_lettering_frames -= 1
		_announce.text = LETTERING if _lettering_frames > 0 else ""
		return
	if brawl.phase == BrawlMatch.Phase.WARMUP:
		_announce.text = str(ceili(Sim.seconds(brawl.phase_ticks_left)))
	elif brawl.phase == BrawlMatch.Phase.FIGHT and brawl.world.tick > _announce_until:
		_announce.text = ""


func _dim_controls() -> void:
	if _controls == null or not _controls.visible or _controls_for == null:
		return
	for row: Dictionary in _control_rows:
		var b: MoveBehaviour = _controls_for.moves.get(row["slot"])
		var ready: bool = b == null or (_controls_for.breath >= b.data.breath_cost and _controls_for.focus >= b.data.focus_cost)
		for l: Label in row["labels"]:
			l.modulate.a = 1.0 if ready else 0.4


func _on_phase(p: BrawlMatch.Phase) -> void:
	match p:
		BrawlMatch.Phase.FIGHT:
			_announce.text = "FIGHT"
			_announce_until = brawl.world.tick + 45
		BrawlMatch.Phase.ROUND_END:
			_announce.text = "DRAW" if brawl.last_round_winner == BrawlMatch.DRAW else "%s TAKES THE ROUND" % _team_name(brawl.last_round_winner)
		BrawlMatch.Phase.MATCH_END:
			_announce.text = "%s WINS" % _team_name(brawl.match_winner)
			_hint.text = "Enter or gamepad Start: back to the menu"


func _on_event(e: CombatEvent) -> void:
	if e.type == CombatEvent.Type.KNOCKOUT and brawl.phase == BrawlMatch.Phase.FIGHT:
		_announce.text = "DOWN"
		_announce_until = brawl.world.tick + 40


func _team_name(team: int) -> String:
	var members: Array[Fighter] = brawl.fighters_on(team)
	if members.size() == 1:
		return members[0].display_name.to_upper()
	return "TEAM %d" % (team + 1)
