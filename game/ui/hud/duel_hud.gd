class_name DuelHud
extends Hud
## The display for one against one: a health slab each side of the clock,
## the player's own meters in the lower corner on their side, a big announcer,
## and under each health bar what its owner just did: hits in a row, or a word.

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
var calls: Array[SideCall] = []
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
		var call := SideCall.new()
		call.mirrored = i == 1
		call.position = Vector2(bar.position.x if i == 0 else bar.position.x + DuelBar.WIDE - SideCall.WIDE, 158)
		_band.add_child(call)
		calls.append(call)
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
		meters.position = Vector2(96, 918)
		_root.add_child(meters)
	_hint = UiKit.label(hint_text, 22, UiKit.PAPER, false, 8)
	_hint.position = Vector2(74, 1040)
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
	if _controls != null:
		_controls.queue_free()
	var list := MoveList.new()
	list.name = "Controls"
	list.fill(fighter, control_entries(fighter, gamepad), gamepad)
	list.position = Vector2(1920 - 96 - MoveList.WIDE, 1066 - list.size.y)
	_root.add_child(list)
	_controls = list
	if meters != null:
		meters.key_name = "B" if gamepad else "Q"


func controls_text() -> Array[PackedStringArray]:
	var out: Array[PackedStringArray] = []
	if _controls != null:
		for row: Array in (_controls as MoveList).rows:
			out.append(PackedStringArray(row.slice(1)))
	return out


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
	var left: int = brawl.seconds_left()
	_clock.text = str(left)
	_clock.add_theme_color_override(&"font_color",
		UiKit.HURT if left <= 10 and brawl.phase == BrawlMatch.Phase.FIGHT and Stepped.drawing() % 12 < 6 else UiKit.PAPER)
	_round.text = "Round %d" % brawl.round_number
	if _lettering_frames > 0:
		_lettering_frames -= 1
		if _lettering_frames > 0:
			announcer.say("FIGHT KNOCKOUT ROUND 12345", 0, "AaBbCc")
			for call: SideCall in calls:
				call.show_all()
			card.present(mine if mine != null else brawl.world.fighters[0], false)
		else:
			announcer.hush(true)
			card.hush()
			for call: SideCall in calls:
				call.clear()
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
			announcer.hush(true)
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


func note(fighter: Fighter, words: String, colour: Color = UiKit.PAPER) -> void:
	var call: SideCall = call_of(fighter)
	if call != null:
		call.say(words, colour)


## The words on this fighter's side of the screen.
func call_of(fighter: Fighter) -> SideCall:
	for i: int in bars.size():
		if bars[i].fighter == fighter:
			return calls[i]
	return null


func _on_round(_number: int) -> void:
	for bar: DuelBar in bars:
		bar.refill()
	for call: SideCall in calls:
		call.clear()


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
		CombatEvent.Type.HIT:
			if e.source >= 0 and e.source != e.target and e.amount > 0.0:
				call_of(brawl.world.fighter_in_slot(e.source)).landed(e.amount)
				call_of(brawl.world.fighter_in_slot(e.target)).broken()
		CombatEvent.Type.PERFECT_GUARD:
			note(brawl.world.fighter_in_slot(e.target), "PERFECT GUARD", Color(1.0, 0.86, 0.45))
		CombatEvent.Type.GUARD_BREAK:
			note(brawl.world.fighter_in_slot(e.source), "GUARD BROKEN", UiKit.HURT.lightened(0.25))


func _on_cue(cue_name: StringName, _at: Vector3, _element: StringName, data: Dictionary) -> void:
	if meters != null and cue_name in [&"no_breath", &"no_focus"] and int(data.get("slot", mine.slot)) == mine.slot:
		meters.refuse(cue_name)
