extends SceneTree
## Long bot soak: many whole matches with no graphics, to find crashes and
## lopsided matchups.
##
##   godot --headless --path . -s tools/soak.gd -- [matches=200] [fighters=6] [seed=1]
##
## Ends with SOAK_RESULT matches=<n> finished=<n> failed=<n> and a win count
## per element.

const FOUR: Array[StringName] = [&"earth", &"water", &"air", &"fire"]


func _initialize() -> void:
	await process_frame
	var matches: int = 200
	var fighters: int = 6
	var first_seed: int = 1
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("matches="):
			matches = int(arg.trim_prefix("matches="))
		elif arg.begins_with("fighters="):
			fighters = clampi(int(arg.trim_prefix("fighters=")), 2, 6)
		elif arg.begins_with("seed="):
			first_seed = int(arg.trim_prefix("seed="))
	var finished: int = 0
	var failed: int = 0
	var wins: Dictionary[StringName, int] = {}
	var played: Dictionary[StringName, int] = {}
	var total_ticks: int = 0
	var started: int = Time.get_ticks_msec()
	for i: int in matches:
		var seed_value: int = first_seed + i
		var elements: Array[StringName] = []
		for k: int in fighters:
			elements.append(FOUR[(k + i) % 4])
		var cfg: MatchConfig = MatchConfig.free_for_all(elements, &"bot")
		cfg.seed_value = seed_value
		cfg.rounds_to_win = 2
		for k: int in fighters:
			cfg.combatants[k].input_source = SparringBot.new(seed_value * 31 + k * 7919 + 1)
			played[elements[k]] = played.get(elements[k], 0) + 1
		var world := SimWorld.new()
		root.add_child(world)
		var arena := Quarrelstone.new()
		root.add_child(arena)
		arena.build(world, false)
		var m := BrawlMatch.new()
		m.auto_step = false
		root.add_child(m)
		m.setup(cfg, world, arena)
		var ticks: int = 0
		while m.phase != BrawlMatch.Phase.MATCH_END and ticks < 5 * 60 * Sim.TICK_RATE:
			m.step()
			ticks += 1
		total_ticks += ticks
		if m.phase == BrawlMatch.Phase.MATCH_END:
			finished += 1
			var winner: StringName = elements[m.match_winner]
			wins[winner] = wins.get(winner, 0) + 1
		else:
			failed += 1
			print("SOAK FAILED seed=%d did not finish in five minutes" % seed_value)
		world.free()
		arena.free()
		m.free()
	for id: StringName in FOUR:
		print("  %s: %d wins from %d seats" % [id, wins.get(id, 0), played.get(id, 0)])
	print("SOAK_RESULT matches=%d finished=%d failed=%d ticks=%d seconds=%.1f" % [
		matches, finished, failed, total_ticks, (Time.get_ticks_msec() - started) / 1000.0])
	quit(0 if failed == 0 and finished == matches else 1)
