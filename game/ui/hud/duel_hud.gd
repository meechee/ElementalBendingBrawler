class_name DuelHud
extends Hud
## The display for one against one: a health slab each side of the clock,
## the player's own meters low in the middle, a big announcer, and short
## notes under the bar of whoever just did something worth a note.

const NOTE_TICKS: int = 60
## The blow is seen before the word for it covers the picture (seconds).
const CALL_AFTER: float = 0.7

## The player's fighter, or null when both sides are bots.
var mine: Fighter
var bars: Array[DuelBar] = []
var meters: DuelMeters
var announcer: Announcer
var card: NameCard
var mark: AimMark
## Set by the scene: says when the camera is looking at somebody's face.
var director: DuelDirector
var tally := DuelTally.new()
var _notes: Array[Label] = []
var _note_until: Array[int] = [0, 0]
var _band: Control
var _face: Fighter
var _quiet: bool = false
var _call_in: float = 0.0


## Put the player on the left. Call before attach().
func for_player(fighter: Fighter) -> void:
	mine = fighter


func _build(hint_text: String) -> void:
	_root = UiKit.stage()
	add_child(_root)
	_band = Control.new()
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_band)
	var order: Array[Fighter] = brawl.world.fighters.duplicate()
	if mine != null and order[0] != mine:
		order.reverse()
	for i: int in 2:
		var bar := DuelBar.new()
		bar.fighter = order[i]
		bar.mirrored = i == 1
		bar.title = order[i].display_name.to_upper()
		bar.rounds_to_win = brawl.config.rounds_to_win
		bar.position = Vector2(96 if i == 0 else 1920 - 96 - DuelBar.WIDE, 16)
		_band.add_child(bar)
		bars.append(bar)
		var note: Label = UiKit.label("", 34, UiKit.PAPER, false, 12)
		note.position = Vector2(100 if i == 0 else 1220, 168)
		note.size = Vector2(600, 44)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		_band.add_child(note)
		_notes.append(note)
	_clock = UiKit.label("", 66, UiKit.PAPER, true, 18)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock.position = Vector2(860, 22)
	_clock.size = Vector2(200, 84)
	_band.add_child(_clock)
	_round = UiKit.label("", 26, UiKit.PAPER, false, 10)
	_round.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_round.position = Vector2(860, 104)
	_round.size = Vector2(200, 34)
	_band.add_child(_round)
	announcer = Announcer.new()
	announcer.position = Vector2(0, 196)
	_root.add_child(announcer)
	card = NameCard.new()
	card.position = Vector2(0, 736)
	_root.add_child(card)
	if mine != null:
		meters = DuelMeters.new()
		meters.fighter = mine
		meters.position = Vector2(960 - DuelMeters.WIDE * 0.5, 968)
		_root.add_child(meters)
	_hint = UiKit.label(hint_text, 22, UiKit.PAPER, false, 8)
	_hint.position = Vector2(28, 1036)
	_root.add_child(_hint)
	tally.watch(brawl.world)
	brawl.world.cue.connect(_on_cue)
	brawl.round_started.connect(_on_round)


## Show the player where they are aiming.
func show_aim(hands: LocalInputSource, camera: Camera3D) -> void:
	mark = AimMark.new()
	mark.mine = mine
	mark.hands = hands
	mark.camera = camera
	_root.add_child(mark)
	_root.move_child(mark, 0)


func show_controls(fighter: Fighter, gamepad: bool) -> void:
	super(fighter, gamepad)
	if meters != null:
		meters.key_name = "B" if gamepad else "Q"
	_restyle(_controls)


func _restyle(node: Node) -> void:
	for child: Node in node.get_children():
		if child is Label:
			(child as Label).add_theme_font_override(&"font", UiKit.body_font())
			(child as Label).add_theme_font_size_override(&"font_size",
				(child as Label).get_theme_font_size(&"font_size") + 3)
		_restyle(child)


func _process(delta: float) -> void:
	if brawl == null:
		return
	_follow_stage(delta)
	if _call_in > 0.0:
		_call_in -= delta
		if _call_in <= 0.0:
			_call_round()
	for bar: DuelBar in bars:
		bar.rounds_won = brawl.wins.get(bar.fighter.team, 0)
	_dim_controls()
	var left: int = brawl.seconds_left()
	_clock.text = str(left)
	_clock.add_theme_color_override(&"font_color",
		UiKit.HURT if left <= 10 and brawl.phase == BrawlMatch.Phase.FIGHT and Stepped.drawing() % 12 < 6 else UiKit.PAPER)
	_round.text = "Round %d" % brawl.round_number
	for i: int in 2:
		if _notes[i].text != "" and Stepped.tick() > _note_until[i]:
			_notes[i].text = ""
	if _lettering_frames > 0:
		_lettering_frames -= 1
		if _lettering_frames > 0:
			announcer.say("FIGHT KNOCKOUT ROUND 12345", 0, "AaBbCc")
			card.present(mine if mine != null else brawl.world.fighters[0], false)
		else:
			announcer.hush()
			card.hush()
			if _face == null:
				_announce_round()
			else:
				card.present(_face, _face != mine)


## While the camera is staged on somebody's face the display steps aside for
## their name; when the round is called it drops back in. It leaves for good
## when the match is won, because the result takes its place.
func _follow_stage(delta: float) -> void:
	var face: Fighter = director.face if director != null else null
	if face != _face:
		_face = face
		if face != null:
			announcer.hush()
			card.present(face, face != mine)
		else:
			card.hush()
			if brawl.phase == BrawlMatch.Phase.WARMUP:
				_announce_round()
	_quiet = _face != null or brawl.phase == BrawlMatch.Phase.MATCH_END
	var home: float = -190.0 if _quiet else 0.0
	_band.position.y = home if _face != null else lerpf(_band.position.y, home, clampf(delta * 11.0, 0.0, 1.0))
	if meters != null:
		meters.visible = not _quiet and brawl.phase != BrawlMatch.Phase.ROUND_END
	if mark != null:
		mark.modulate.a = 1.0 if meters.visible and director.shot == DuelDirector.Shot.NONE else 0.0
	_hint.visible = not _quiet
	if _controls != null:
		_controls.modulate.a = 0.0 if _quiet else 1.0


func note(fighter: Fighter, words: String) -> void:
	for i: int in 2:
		if bars[i].fighter == fighter:
			_notes[i].text = words
			_note_until[i] = Stepped.tick() + NOTE_TICKS


func _on_round(_number: int) -> void:
	for bar: DuelBar in bars:
		bar.refill()
	for l: Label in _notes:
		l.text = ""


func _on_phase(p: BrawlMatch.Phase) -> void:
	match p:
		BrawlMatch.Phase.WARMUP:
			if _lettering_frames <= 0 and _face == null:
				_announce_round()
		BrawlMatch.Phase.FIGHT:
			announcer.say("FIGHT", 40)
		BrawlMatch.Phase.ROUND_END:
			announcer.hush()
			_call_in = CALL_AFTER
		BrawlMatch.Phase.MATCH_END:
			_call_in = 0.0
			announcer.hush()


func _announce_round() -> void:
	var need: int = brawl.config.rounds_to_win
	var last: bool = brawl.wins.values().all(func(n: int) -> bool: return n == need - 1)
	if need == 1:
		announcer.say("ONE ROUND")
		return
	announcer.say("LAST ROUND" if last else "ROUND %d" % brawl.round_number, 0, "First to %d" % need if brawl.round_number == 1 else "")


func _call_round() -> void:
	if brawl.last_round_winner == BrawlMatch.DRAW:
		announcer.say("DRAW")
		return
	var winner: Fighter = brawl.fighters_on(brawl.last_round_winner)[0]
	var loser_up: bool = brawl.teams_alive().size() > 1
	var word: String = "TIME" if loser_up else "KNOCKOUT"
	if not loser_up and winner.health >= winner.max_health:
		word = "UNTOUCHED"
	announcer.say(word, 0, "%s the round" % ("You take" if winner == mine else "%s takes" % winner.display_name))


func _on_event(e: CombatEvent) -> void:
	match e.type:
		CombatEvent.Type.PERFECT_GUARD:
			note(brawl.world.fighter_in_slot(e.target), "Perfect guard")
		CombatEvent.Type.GUARD_BREAK:
			note(brawl.world.fighter_in_slot(e.source), "Guard broken")


func _on_cue(cue_name: StringName, _at: Vector3, _element: StringName, data: Dictionary) -> void:
	if meters != null and cue_name in [&"no_breath", &"no_focus"] and int(data.get("slot", mine.slot)) == mine.slot:
		meters.refuse()
