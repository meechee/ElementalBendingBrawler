extends TestCase
## The duel opponent: it plays by a player's rules, sees late, and its three
## levels are worth their names.


func _against_a_post(level: DuelistBot.Level, at: Vector2, seed_value: int = 5) -> Array:
	var w: SimWorld = make_world()
	var bot: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
	var post: Fighter = add_fighter(w, &"earth", at)
	bot.input_source = DuelistBot.new(seed_value, level)
	return [w, bot, post]


func test_it_sees_nothing_before_its_reaction_time() -> void:
	for level: int in 3:
		var s: Array = _against_a_post(level, Vector2(0, -9))
		var w: SimWorld = s[0]
		var bot: Fighter = s[1]
		var post: Fighter = s[2]
		step(w, 60)
		check(bot.facing.dot((post.pos2() - bot.pos2()).normalized()) > 0.9, "level %d faces them" % level)
		# They are suddenly on the other side of it.
		post.set_pos2(bot.pos2() - bot.facing * 9.0)
		var noticed: int = 0
		for i: int in 90:
			step(w)
			noticed += 1
			var turned: float = absf(bot.input.aim.angle_to(post.pos2() - bot.pos2()))
			if turned < deg_to_rad(130.0):
				break
		check(noticed >= DuelistBot.REACTION[level], "level %d turned after %d ticks, reaction is %d" % [
			level, noticed, DuelistBot.REACTION[level]])
		check(noticed < DuelistBot.REACTION[level] + 25, "level %d does notice, after %d" % [level, noticed])


func test_the_same_seed_plays_the_same_match() -> void:
	var hashes: Array[int] = []
	for run: int in 2:
		var cfg: MatchConfig = MatchConfig.duel(&"earth", &"earth")
		for i: int in 2:
			cfg.combatants[i].input_source = DuelistBot.new(40 + i, DuelistBot.Level.NORMAL)
		var m: BrawlMatch = make_match(cfg)
		for i: int in 1500:
			m.step()
		hashes.append(m.world.state_hash())
	eq(hashes[0], hashes[1], "same state after 25 seconds")


func test_levels_are_worth_their_names() -> void:
	var won: Array[int] = [0, 0]
	# Enough rounds that one lucky one does not decide it: over 63 rounds in
	# tools/duel_stats.gd hard won 58.
	for seed_value: int in 4:
		var cfg: MatchConfig = MatchConfig.duel(&"earth", &"earth")
		cfg.warmup_ticks = 5
		cfg.round_end_ticks = 5
		cfg.rounds_to_win = 3
		cfg.combatants[0].input_source = DuelistBot.new(seed_value * 2 + 1, DuelistBot.Level.HARD)
		cfg.combatants[1].input_source = DuelistBot.new(seed_value * 2 + 2, DuelistBot.Level.EASY)
		var m: BrawlMatch = make_match(cfg)
		var ticks: int = 0
		while m.phase != BrawlMatch.Phase.MATCH_END and ticks < 30000:
			m.step()
			ticks += 1
		won[0] += m.wins[0]
		won[1] += m.wins[1]
	check(won[0] >= 10 and won[0] >= won[1] * 2, "hard won %d rounds, easy %d" % [won[0], won[1]])


func test_hard_deals_with_most_rocks_thrown_from_afar() -> void:
	var hurt: int = 0
	for i: int in 12:
		var w: SimWorld = make_world()
		var bot: Fighter = add_fighter(w, &"earth", Vector2(0, -12), -1, Vector2(0, 1))
		var thrower: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
		bot.input_source = DuelistBot.new(i + 1, DuelistBot.Level.HARD)
		script_of(thrower).tap(InputRecord.RANGED)
		script_of(thrower).held.aim = Vector2(0, -1)
		step(w, 30)
		script_of(thrower).held.aim = (bot.pos2() - thrower.pos2()).normalized()
		script_of(thrower).tap(InputRecord.RANGED)
		step(w, 45)
		for e: CombatEvent in events_of(w, CombatEvent.Type.HIT):
			if e.target == bot.slot:
				hurt += 1
	check(hurt <= 4, "%d of 12 rocks landed clean" % hurt)


func test_it_finds_its_way_round_a_pillar() -> void:
	var s: Array = _against_a_post(DuelistBot.Level.NORMAL, Vector2(0, -8))
	var w: SimWorld = s[0]
	w.collision.add_box(Vector2(0, -4), Vector2(2.2, 0.8), 0.0, 4.0)
	step(w, 15 * Sim.TICK_RATE)
	check((s[2] as Fighter).health < Fighter.MAX_HEALTH, "it got to them")


func test_it_opens_rounds_differently() -> void:
	var openings: Dictionary[String, bool] = {}
	var bot := DuelistBot.new(9, DuelistBot.Level.NORMAL)
	for round_number: int in 4:
		var w: SimWorld = make_world()
		var f: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
		add_fighter(w, &"earth", Vector2(0, -12))
		f.input_source = bot
		bot.reset()
		step(w, 150)
		openings["%.1f %.1f" % [f.pos.x, f.pos.z]] = true
		w.free()
	check(openings.size() >= 3, "four rounds opened %d ways" % openings.size())


func test_every_trade_can_be_played_by_it() -> void:
	for id: StringName in ElementRegistry.ids():
		var w: SimWorld = make_world()
		var f: Fighter = add_fighter(w, id, Vector2.ZERO)
		var post: Fighter = add_fighter(w, &"earth", Vector2(0, -6))
		f.input_source = DuelistBot.new(3, DuelistBot.Level.HARD)
		step(w, 12 * Sim.TICK_RATE)
		check(post.health < Fighter.MAX_HEALTH * 0.8, "%s left the post on %.0f" % [id, post.health])
