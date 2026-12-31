class_name SetupMenu
extends Control
## The foundation's one menu: six seats, each empty or driven by keyboard,
## gamepad or a bot, each with a trade. The real front end (lobbies, creator)
## belongs to later lanes; this exists so the game is playable today.

signal start_requested(config: MatchConfig)
## The move viewer was asked for (game/viewer, the animation lane's).
signal viewer_requested
## Back to the title screen.
signal back_requested

const INK := Color(0.16, 0.13, 0.17)
const PAPER := Color(0.95, 0.91, 0.82)
const CONTROLLERS: Array[Array] = [
	["Empty", &"none", 0], ["Keyboard + mouse", &"keyboard", 0],
	["Gamepad 1", &"gamepad", 0], ["Gamepad 2", &"gamepad", 1],
	["Gamepad 3", &"gamepad", 2], ["Gamepad 4", &"gamepad", 3],
	["Practice bot", &"bot", 0],
]

var _seats: Array[Dictionary] = []
var _problems: Label
var _tier: OptionButton
var _display: OptionButton


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = PAPER
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 12)
	centre.add_child(col)

	col.add_child(_text(GameInfo.TITLE.to_upper(), 84))
	col.add_child(_text("Custom match: up to six fighters, any trade. Only the Stonewright is fully drawn yet.", 20))
	col.add_child(HSeparator.new())

	var elements: Array[StringName] = ElementRegistry.ids()
	var defaults: Array[int] = [1, 6, 0, 0, 0, 0]
	for i: int in Sim.MAX_COMBATANTS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 14)
		col.add_child(row)
		var seat_label: Label = _text("Seat %d" % (i + 1), 24)
		seat_label.custom_minimum_size = Vector2(110, 0)
		row.add_child(seat_label)
		var who := OptionButton.new()
		who.custom_minimum_size = Vector2(260, 44)
		who.add_theme_font_size_override(&"font_size", 20)
		for c: Array in CONTROLLERS:
			who.add_item(c[0])
		who.select(defaults[i])
		who.item_selected.connect(func(_idx: int) -> void: _refresh())
		row.add_child(who)
		var what := OptionButton.new()
		what.custom_minimum_size = Vector2(320, 44)
		what.add_theme_font_size_override(&"font_size", 20)
		for id: StringName in elements:
			var def: ElementDef = ElementRegistry.get_element(id)
			what.add_item("%s (%s)" % [def.trade_name, def.element_name])
		what.select(i % maxi(elements.size(), 1))
		row.add_child(what)
		_seats.append({"who": who, "what": what})

	col.add_child(HSeparator.new())
	var options := HBoxContainer.new()
	options.add_theme_constant_override(&"separation", 14)
	col.add_child(options)
	options.add_child(_text("Graphics", 24))
	_tier = OptionButton.new()
	_tier.name = "Graphics"
	_tier.custom_minimum_size = Vector2(220, 44)
	_tier.add_theme_font_size_override(&"font_size", 20)
	var saved: GraphicsTier = GraphicsSettings.load_choice()
	for t: GraphicsTier in GraphicsSettings.tiers():
		_tier.add_item("%s  (%dp, %dx MSAA)" % [t.display_name, t.target_resolution.y, t.msaa])
		if saved != null and t.id == saved.id:
			_tier.select(_tier.item_count - 1)
	_tier.item_selected.connect(_on_tier)
	options.add_child(_tier)
	options.add_child(_text("Display", 24))
	_display = OptionButton.new()
	_display.name = "Display"
	_display.custom_minimum_size = Vector2(280, 44)
	_display.add_theme_font_size_override(&"font_size", 20)
	var shown: StringName = DisplaySettings.load_choice()
	for m: Array in DisplaySettings.MODES:
		_display.add_item(m[1])
		if m[0] == shown:
			_display.select(_display.item_count - 1)
	_display.item_selected.connect(_on_display)
	options.add_child(_display)

	var start := Button.new()
	start.name = "Start"
	start.text = "Start match"
	start.custom_minimum_size = Vector2(0, 64)
	start.add_theme_font_size_override(&"font_size", 28)
	start.pressed.connect(_on_start)
	col.add_child(start)
	var viewer := Button.new()
	viewer.name = "Viewer"
	viewer.text = "Move viewer: watch every move, slowed down and step by step"
	viewer.custom_minimum_size = Vector2(0, 48)
	viewer.add_theme_font_size_override(&"font_size", 22)
	viewer.pressed.connect(func() -> void: viewer_requested.emit())
	col.add_child(viewer)
	_problems = _text("", 20)
	_problems.add_theme_color_override(&"font_color", Color(0.7, 0.2, 0.2))
	col.add_child(_problems)
	col.add_child(_text(
		"Keyboard: WASD move, mouse look, left click light, right click heavy, E special, Q signature, Shift guard, Space dash, Tab lock on.\n"
		+ "Gamepad: left stick move, right stick look, X light, Y heavy, RT special, B signature, LT guard, A dash.\n"
		+ "Every attack is your trade's element. Your own buttons and move names stay on screen in a match (F1 hides them).\n"
		+ "Esc pauses a match. F11 switches between fullscreen and a window.", 18))
	var back := Button.new()
	back.name = "Back"
	back.text = "Back to the title"
	back.custom_minimum_size = Vector2(0, 48)
	back.add_theme_font_size_override(&"font_size", 22)
	back.pressed.connect(func() -> void: back_requested.emit())
	col.add_child(back)
	_refresh()
	start.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		back_requested.emit()


func selected_tier() -> GraphicsTier:
	var all: Array[GraphicsTier] = GraphicsSettings.tiers()
	if _tier == null or all.is_empty():
		return GraphicsSettings.load_choice()
	return all[clampi(_tier.selected, 0, all.size() - 1)]


## Choose what a seat is. For tests and for other menus to drive this one.
func set_seat(index: int, controller_index: int, element_index: int) -> void:
	(_seats[index]["who"] as OptionButton).select(controller_index)
	(_seats[index]["what"] as OptionButton).select(element_index)
	_refresh()


func build_config() -> MatchConfig:
	var cfg := MatchConfig.new()
	var elements: Array[StringName] = ElementRegistry.ids()
	var humans: int = 0
	var bots: int = 0
	for seat: Dictionary in _seats:
		var choice: Array = CONTROLLERS[(seat["who"] as OptionButton).selected]
		if choice[1] == &"none":
			continue
		var c := CombatantConfig.new()
		c.controller = choice[1]
		c.device = choice[2]
		c.element_id = elements[(seat["what"] as OptionButton).selected]
		c.team = cfg.combatants.size()
		if c.controller == &"bot":
			bots += 1
			c.display_name = "Bot %d" % bots
		else:
			humans += 1
			c.display_name = "P%d" % humans
		cfg.combatants.append(c)
	# Until the character creator exists, every seat wears its trade's own look.
	SeatLooks.dress(cfg)
	cfg.rounds_to_win = 3
	cfg.seed_value = int(Time.get_ticks_usec() % 100000) + 1
	return cfg


## Problems with the current seats, including two seats on one device.
func problems() -> PackedStringArray:
	var cfg: MatchConfig = build_config()
	var out: PackedStringArray = cfg.validate()
	var used: Dictionary[String, bool] = {}
	for c: CombatantConfig in cfg.combatants:
		if c.controller == &"keyboard" or c.controller == &"gamepad":
			var key: String = "%s%d" % [c.controller, c.device]
			if used.has(key):
				out.append("Two seats share one %s." % ("keyboard" if c.controller == &"keyboard" else "gamepad"))
			used[key] = true
	return out


func _refresh() -> void:
	if _problems != null:
		_problems.text = "\n".join(problems())


## Kept and applied as soon as it is picked, so quitting from the menu does
## not lose it.
func _on_tier(_index: int) -> void:
	GraphicsSettings.save_choice(selected_tier())
	GraphicsSettings.apply(selected_tier(), get_viewport())


func _on_display(index: int) -> void:
	var id: StringName = DisplaySettings.MODES[index][0]
	DisplaySettings.save_choice(id)
	DisplaySettings.apply(id, get_window())


func _on_start() -> void:
	_refresh()
	if not problems().is_empty():
		return
	GraphicsSettings.save_choice(selected_tier())
	start_requested.emit(build_config())


func _text(content: String, size: int) -> Label:
	var l := Label.new()
	l.text = content
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", INK)
	return l
