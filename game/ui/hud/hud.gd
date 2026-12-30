class_name Hud
extends CanvasLayer
## Match HUD: a card per fighter (name, trade, health, breath, focus, round
## wins), the round clock, and the announcer line in the middle.

const INK := Color(0.16, 0.13, 0.17)
const PAPER := Color(0.97, 0.94, 0.86)

var brawl: BrawlMatch
var _cards: Array[Dictionary] = []
var _clock: Label
var _round: Label
var _announce: Label
var _hint: Label
var _announce_until: int = 0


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

	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	row.offset_left = 24
	row.offset_right = -24
	row.offset_top = 18
	row.add_theme_constant_override(&"separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(row)
	for f: Fighter in brawl.world.fighters:
		_cards.append(_make_card(row, f))

	_clock = _label(root, 54, PAPER)
	_clock.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_clock.offset_top = 118
	_clock.offset_left = -100
	_clock.offset_right = 100
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_round = _label(root, 22, PAPER)
	_round.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_round.offset_top = 184
	_round.offset_left = -200
	_round.offset_right = 200
	_round.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_announce = _label(root, 120, PAPER)
	_announce.set_anchors_preset(Control.PRESET_CENTER)
	_announce.offset_left = -800
	_announce.offset_right = 800
	_announce.offset_top = -140
	_announce.offset_bottom = 60
	_announce.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_announce.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_announce.add_theme_constant_override(&"outline_size", 22)

	_hint = _label(root, 18, PAPER)
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint.offset_left = 24
	_hint.offset_top = -64
	_hint.offset_bottom = -18
	_hint.offset_right = 1400
	_hint.text = hint_text


func _make_card(row: HBoxContainer, f: Fighter) -> Dictionary:
	var main: Color = f.element.main if f.element != null else Color.GRAY
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(270, 0)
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
	top.add_child(name_label)
	var pips := Label.new()
	pips.add_theme_font_size_override(&"font_size", 20)
	pips.add_theme_color_override(&"font_color", main.darkened(0.2))
	top.add_child(pips)
	var health: ProgressBar = _bar(col, 22, main, Fighter.MAX_HEALTH)
	var breath: ProgressBar = _bar(col, 8, Color(0.55, 0.75, 0.85), Fighter.MAX_BREATH)
	var focus: ProgressBar = _bar(col, 6, f.element.accent if f.element != null else Color.YELLOW, Fighter.MAX_FOCUS)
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
	_clock.text = str(brawl.seconds_left())
	_round.text = "%s  ·  Round %d  ·  first to %d" % [brawl.config.mode_name(), brawl.round_number, brawl.config.rounds_to_win]
	if brawl.phase == BrawlMatch.Phase.WARMUP:
		_announce.text = str(ceili(Sim.seconds(brawl.phase_ticks_left)))
	elif brawl.phase == BrawlMatch.Phase.FIGHT and brawl.world.tick > _announce_until:
		_announce.text = ""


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
