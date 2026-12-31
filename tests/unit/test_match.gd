extends TestCase

const FOUR: Array[StringName] = [&"earth", &"water", &"air", &"fire"]


func _cfg(n: int) -> MatchConfig:
	var elements: Array[StringName] = []
	for i: int in n:
		elements.append(FOUR[i % 4])
	var cfg: MatchConfig = MatchConfig.free_for_all(elements)
	for c: CombatantConfig in cfg.combatants:
		c.input_source = ScriptedInputSource.new()
	cfg.warmup_ticks = 30
	cfg.round_end_ticks = 20
	return cfg


func _down(m: BrawlMatch, slot: int) -> void:
	var hit := HitInfo.new()
	hit.damage = 1000.0
	m.world.fighters[slot].receive_hit(hit)


func _run_until(m: BrawlMatch, phase: BrawlMatch.Phase, limit: int = 20000) -> bool:
	for i: int in limit:
		if m.phase == phase:
			return true
		m.step()
	return m.phase == phase


func test_config_validation() -> void:
	check(not _cfg(1).validate().is_empty(), "one fighter is not a match")
	check(not _cfg(7).validate().is_empty(), "seven is too many")
	for n: int in range(2, 7):
		eq(Array(_cfg(n).validate()), [], "%d fighters is fine" % n)
	var same_side: MatchConfig = _cfg(3)
	for c: CombatantConfig in same_side.combatants:
		c.team = 0
	check(not same_side.validate().is_empty(), "everyone on one side is not a match")
	var unknown: MatchConfig = _cfg(2)
	unknown.combatants[1].element_id = &"plasma"
	check(not unknown.validate().is_empty(), "unknown element")
	eq(_cfg(2).mode_name(), "Duel", "two is a duel")
	eq(_cfg(5).mode_name(), "Brawl", "more is a brawl")


func test_setup_refuses_a_bad_config() -> void:
	var w := SimWorld.new()
	add_child(w)
	var arena := Quarrelstone.new()
	add_child(arena)
	arena.build(w, false)
	var m := BrawlMatch.new()
	m.auto_step = false
	add_child(m)
	check(not m.setup(_cfg(1), w, arena).is_empty(), "problems are reported")
	eq(w.fighters.size(), 0, "and nothing is spawned")


func test_two_to_six_fighters_spawn_on_their_marks() -> void:
	for n: int in range(2, 7):
		var m: BrawlMatch = make_match(_cfg(n))
		eq(m.world.fighters.size(), n, "%d fighters" % n)
		var spawns: Array[Dictionary] = m.arena.spawn_points(n)
		for i: int in n:
			var f: Fighter = m.world.fighters[i]
			eq(f.slot, i, "slot")
			eq(f.pos2(), spawns[i]["position"], "on the mark")
			eq(f.element.id, FOUR[i % 4], "element")
			eq(f.health, Fighter.MAX_HEALTH, "full health")
		eq(m.phase, BrawlMatch.Phase.WARMUP, "starts with a countdown")
		eq(m.round_number, 1, "round one")
		m.world.free()


func test_countdown_holds_everyone_still() -> void:
	var cfg: MatchConfig = _cfg(2)
	var m: BrawlMatch = make_match(cfg)
	var src: ScriptedInputSource = cfg.combatants[0].input_source
	src.held.move = Vector2(1, 0)
	src.held.buttons = InputRecord.RANGED
	var start: Vector3 = m.world.fighters[0].pos
	for i: int in cfg.warmup_ticks - 1:
		m.step()
	eq(m.phase, BrawlMatch.Phase.WARMUP, "still counting")
	eq(m.world.fighters[0].pos, start, "nobody moves during the countdown")
	eq(events_of(m.world, CombatEvent.Type.MOVE_STARTED).size(), 0, "nobody attacks either")
	m.step()
	eq(m.phase, BrawlMatch.Phase.FIGHT, "fight")
	src.held.buttons = 0
	for i: int in 10:
		m.step()
	check(m.world.fighters[0].pos != start, "then control is live")


func test_last_one_standing_takes_the_round() -> void:
	var cfg: MatchConfig = _cfg(4)
	var m: BrawlMatch = make_match(cfg)
	var ended: Array[int] = []
	m.round_ended.connect(func(team: int) -> void: ended.append(team))
	_run_until(m, BrawlMatch.Phase.FIGHT)
	_down(m, 0)
	_down(m, 1)
	m.step()
	eq(m.phase, BrawlMatch.Phase.FIGHT, "two left: the round goes on")
	_down(m, 3)
	m.step()
	eq(m.phase, BrawlMatch.Phase.ROUND_END, "one left")
	eq(ended, [2] as Array[int], "fighter 3's side wins")
	eq(m.wins[2], 1, "scored")
	eq(m.wins[0], 0, "others did not")
	var over: CombatEvent = events_of(m.world, CombatEvent.Type.ROUND_OVER)[0]
	eq(over.data["team"], 2, "event names the winner")


func test_next_round_resets_the_world() -> void:
	var cfg: MatchConfig = _cfg(2)
	var m: BrawlMatch = make_match(cfg)
	_run_until(m, BrawlMatch.Phase.FIGHT)
	(cfg.combatants[0].input_source as ScriptedInputSource).tap(InputRecord.RANGED)
	for i: int in 25:
		m.step()
	check(m.world.covers().size() == 13, "a raised rock joined the 12 pieces of cover")
	var wall: Cover = m.world.covers().filter(func(c: Cover) -> bool: return c.kind == Cover.Kind.LOW_WALL)[0]
	wall.take_damage(999.0, 0)
	m.world.fighters[0].breath = 5.0
	_down(m, 1)
	_run_until(m, BrawlMatch.Phase.WARMUP)
	eq(m.round_number, 2, "round two")
	eq(m.world.covers().size(), 12, "raised earth is cleared")
	eq(wall.state, Cover.State.WHOLE, "broken cover is rebuilt")
	for f: Fighter in m.world.fighters:
		eq(f.health, Fighter.MAX_HEALTH, "health restored")
		eq(f.breath, Fighter.MAX_BREATH, "breath restored")
		check(not f.is_knocked_out(), "everyone is up")
		eq(f.pos2(), m.arena.spawn_points(2)[f.slot]["position"], "back on the mark")
	eq(m.seconds_left(), 90, "clock reset")


func test_first_to_the_target_wins_the_match() -> void:
	var cfg: MatchConfig = _cfg(3)
	cfg.rounds_to_win = 2
	var m: BrawlMatch = make_match(cfg)
	var winners: Array[int] = []
	m.match_ended.connect(func(team: int) -> void: winners.append(team))
	for round_i: int in 2:
		check(_run_until(m, BrawlMatch.Phase.FIGHT), "round %d starts" % (round_i + 1))
		_down(m, 0)
		_down(m, 2)
		m.step()
	check(_run_until(m, BrawlMatch.Phase.MATCH_END), "match ends")
	eq(winners, [1] as Array[int], "winner")
	eq(m.match_winner, 1, "recorded")
	eq(m.round_number, 2, "in two rounds")
	eq(events_of(m.world, CombatEvent.Type.MATCH_OVER).size(), 1, "match over event")
	var tick: int = m.world.tick
	m.step()
	eq(m.world.tick, tick + 1, "the world keeps ticking after the match so the scene stays alive")
	eq(m.phase, BrawlMatch.Phase.MATCH_END, "and stays ended")


func test_time_up_goes_to_the_healthiest() -> void:
	var cfg: MatchConfig = _cfg(3)
	cfg.round_ticks = 60
	var m: BrawlMatch = make_match(cfg)
	_run_until(m, BrawlMatch.Phase.FIGHT)
	m.world.fighters[0].health = 40.0
	m.world.fighters[1].health = 75.0
	m.world.fighters[2].health = 74.0
	_run_until(m, BrawlMatch.Phase.ROUND_END)
	eq(m.last_round_winner, 1, "most health left")
	eq(m.wins[1], 1, "scored")


func test_time_up_tie_is_a_draw() -> void:
	var cfg: MatchConfig = _cfg(2)
	cfg.round_ticks = 60
	var m: BrawlMatch = make_match(cfg)
	_run_until(m, BrawlMatch.Phase.ROUND_END)
	eq(m.last_round_winner, BrawlMatch.DRAW, "draw")
	eq(m.wins[0] + m.wins[1], 0, "nobody scores")
	_run_until(m, BrawlMatch.Phase.WARMUP)
	eq(m.round_number, 2, "and another round is played")


func test_double_knockout_is_a_draw() -> void:
	var m: BrawlMatch = make_match(_cfg(2))
	_run_until(m, BrawlMatch.Phase.FIGHT)
	_down(m, 0)
	_down(m, 1)
	m.step()
	eq(m.phase, BrawlMatch.Phase.ROUND_END, "round over")
	eq(m.last_round_winner, BrawlMatch.DRAW, "draw")


func test_teams_fight_until_one_side_is_down() -> void:
	var cfg: MatchConfig = _cfg(4)
	cfg.combatants[0].team = 0
	cfg.combatants[1].team = 0
	cfg.combatants[2].team = 1
	cfg.combatants[3].team = 1
	var m: BrawlMatch = make_match(cfg)
	_run_until(m, BrawlMatch.Phase.FIGHT)
	_down(m, 0)
	_down(m, 2)
	m.step()
	eq(m.phase, BrawlMatch.Phase.FIGHT, "one a side: still going")
	_down(m, 3)
	m.step()
	eq(m.phase, BrawlMatch.Phase.ROUND_END, "team 1 is down")
	eq(m.last_round_winner, 0, "team 0 wins")
	check(not m.world.can_hit(0, m.world.fighters[1]), "teammates cannot hit each other")


func test_clock_counts_down_in_seconds() -> void:
	var m: BrawlMatch = make_match(_cfg(2))
	_run_until(m, BrawlMatch.Phase.FIGHT)
	eq(m.seconds_left(), 90, "starts at 90")
	for i: int in 61:
		m.step()
	eq(m.seconds_left(), 89, "one second later")


func test_a_shot_still_in_the_air_cannot_hurt_the_winner() -> void:
	var m: BrawlMatch = make_match(_cfg(2))
	check(_run_until(m, BrawlMatch.Phase.FIGHT), "the fight begins")
	_down(m, 1)
	check(_run_until(m, BrawlMatch.Phase.ROUND_END, 5), "the round is won")
	var winner: Fighter = m.world.fighters[0]
	var had: float = winner.health
	_down(m, 0)
	winner.burn(5.0, 1)
	eq(winner.health, had, "nothing lands on them any more")
	check(_run_until(m, BrawlMatch.Phase.FIGHT, 200), "the next round begins")
	_down(m, 0)
	check(winner.is_knocked_out(), "and there it counts again")
