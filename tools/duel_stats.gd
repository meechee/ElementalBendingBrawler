extends SceneTree
## Bot duels with no graphics, to see whether a matchup makes good rounds.
##
##   godot --headless --path . -s tools/duel_stats.gd -- [matches=20] [seed=1] [pair=earth,earth] [levels=2,2] [health=160]
##
## Levels: 0 easy, 1 normal, 2 hard.
##
## Levels are 0 easy, 1 normal, 2 hard, or -1 for the old sparring bot. The
## two swap starting places every other match. Reports how long rounds last,
## how many reach the clock, who wins, and what each move did. Ends with
## DUEL_RESULT rounds=<n> median=<s> in_target=<share> timeouts=<share> wins=<a>,<b>.

var _moves: Dictionary[StringName, Array] = {}
var _counts: Dictionary[String, int] = {}
## What each fighter was doing at the start of the tick.
var _doing: Array[String] = ["", ""]


func _initialize() -> void:
	await process_frame
	var matches: int = 20
	var first_seed: int = 1
	var pair: PackedStringArray = ["earth", "earth"]
	var levels: PackedInt32Array = [2, 2]
	var health: float = 0.0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("matches="):
			matches = int(arg.trim_prefix("matches="))
		elif arg.begins_with("seed="):
			first_seed = int(arg.trim_prefix("seed="))
		elif arg.begins_with("pair="):
			pair = arg.trim_prefix("pair=").split(",")
		elif arg.begins_with("health="):
			health = float(arg.trim_prefix("health="))
		elif arg.begins_with("levels="):
			var parts: PackedStringArray = arg.trim_prefix("levels=").split(",")
			levels = [int(parts[0]), int(parts[1])]
	var lengths: Array[float] = []
	var timeouts: int = 0
	var draws: int = 0
	var wins: Array[int] = [0, 0]
	var round_wins: Array[int] = [0, 0]
	var gaps: float = 0.0
	var on_foot: int = 0
	var turned: int = 0
	var running: int = 0
	var closeness: float = 0.0
	for i: int in matches:
		var swap: bool = i % 2 == 1
		var cfg: MatchConfig = MatchConfig.duel(StringName(pair[1 if swap else 0]), StringName(pair[0 if swap else 1]))
		if health > 0.0:
			cfg.health = health
		cfg.seed_value = first_seed + i
		cfg.warmup_ticks = 30
		cfg.round_end_ticks = 30
		for k: int in 2:
			var level: int = levels[1 - k if swap else k]
			var bot_seed: int = (first_seed + i) * 31 + k * 7919 + 1
			cfg.combatants[k].input_source = SparringBot.new(bot_seed) if level < 0 else DuelistBot.new(bot_seed, level as DuelistBot.Level)
		var world := SimWorld.new()
		root.add_child(world)
		world.combat_event.connect(_on_event)
		var arena := Quarrelstone.new()
		root.add_child(arena)
		arena.build(world, false)
		var m := BrawlMatch.new()
		m.auto_step = false
		root.add_child(m)
		m.setup(cfg, world, arena)
		var fought: int = 0
		var ticks: int = 0
		while m.phase != BrawlMatch.Phase.MATCH_END and ticks < 12 * 60 * Sim.TICK_RATE:
			var before: BrawlMatch.Phase = m.phase
			for f: Fighter in world.fighters:
				_doing[f.slot] = "guarding" if f.guarding else String(Fighter.Status.keys()[f.status]).to_lower()
				if f.status == Fighter.Status.MOVE:
					_doing[f.slot] = "using " + String(f.current_slot)
			m.step()
			ticks += 1
			if m.phase == BrawlMatch.Phase.FIGHT:
				fought += 1
				for f: Fighter in world.fighters:
					if f.status == Fighter.Status.FREE and not f.guarding and Vector2(f.vel.x, f.vel.z).length() > 1.0:
						on_foot += 1
						running += int(f.is_running())
						turned += int(absf(f.facing.angle_to(world.fighters[1 - f.slot].pos2() - f.pos2())) > PI / 4.0)
				gaps += world.fighters[0].pos2().distance_to(world.fighters[1].pos2())
			elif before == BrawlMatch.Phase.FIGHT:
				lengths.append(Sim.seconds(fought))
				fought = 0
				if m.round_ticks_left <= 0:
					timeouts += 1
				if m.last_round_winner == BrawlMatch.DRAW:
					draws += 1
				else:
					round_wins[1 - m.last_round_winner if swap else m.last_round_winner] += 1
					closeness += world.fighters[m.last_round_winner].health
		if m.match_winner != BrawlMatch.DRAW:
			wins[1 - m.match_winner if swap else m.match_winner] += 1
		world.free()
		arena.free()
		m.free()
	lengths.sort()
	var n: int = maxi(lengths.size(), 1)
	var total: float = 0.0
	var in_target: int = 0
	for s: float in lengths:
		total += s
		if s >= 40.0 and s <= 60.0:
			in_target += 1
	print("  rounds %d (%d draws): shortest %.0f s, a quarter under %.0f, half under %.0f, three quarters under %.0f, longest %.0f" % [
		lengths.size(), draws, lengths[0], lengths[n / 4], lengths[n / 2], lengths[n * 3 / 4], lengths[-1]])
	print("  %.0f%% last 40 to 60 s, %.0f%% reach the clock; the winner has %.0f health left; fighters stand %.1f m apart" % [
		100.0 * in_target / n, 100.0 * timeouts / n, closeness / maxi(n - draws, 1), gaps / maxf(total * Sim.TICK_RATE, 1.0)])
	print("  moving, they run %.0f%% of the time and face well away from the other fighter %.0f%% of it" % [
		100.0 * running / maxi(on_foot, 1), 100.0 * turned / maxi(on_foot, 1)])
	print("  round wins %d to %d, match wins %d to %d" % [round_wins[0], round_wins[1], wins[0], wins[1]])
	for id: StringName in _moves:
		var v: Array = _moves[id]
		print("  %s: %.1f a round, landed %.0f%%, guarded %.0f%%, %.1f damage a round" % [
			id, float(v[0]) / n, 100.0 * v[1] / maxf(v[0], 1.0), 100.0 * v[2] / maxf(v[0], 1.0), float(v[3]) / n])
	for what: String in _counts:
		print("  %s: %.1f a round" % [what, float(_counts[what]) / n])
	print("DUEL_RESULT rounds=%d median=%.0f in_target=%.2f timeouts=%.2f wins=%d,%d" % [
		lengths.size(), lengths[n / 2], float(in_target) / n, float(timeouts) / n, wins[0], wins[1]])
	quit(0)


func _on_event(e: CombatEvent) -> void:
	match e.type:
		CombatEvent.Type.MOVE_STARTED:
			_row(e.move_id)[0] += 1
		CombatEvent.Type.HIT, CombatEvent.Type.GUARD_BREAK:
			_row(e.move_id)[1] += 1
			_row(e.move_id)[3] += e.amount
			_count("hit while " + _doing[e.target])
			if e.type == CombatEvent.Type.GUARD_BREAK:
				_count("guard broken")
		CombatEvent.Type.GUARD:
			_row(e.move_id)[2] += 1
			_row(e.move_id)[3] += e.amount
		CombatEvent.Type.PERFECT_GUARD:
			_count("perfect guard")


func _row(id: StringName) -> Array:
	if not _moves.has(id):
		_moves[id] = [0, 0, 0, 0.0]
	return _moves[id]


func _count(what: String) -> void:
	_counts[what] = _counts.get(what, 0) + 1
