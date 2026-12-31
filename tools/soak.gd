extends SceneTree
## Long bot soak: many whole matches with no graphics, to find crashes and
## lopsided matchups.
##
##   godot --headless --path . -s tools/soak.gd -- [matches=200] [fighters=6] [seed=1]
##
## Ends with SOAK_RESULT matches=<n> finished=<n> failed=<n> and a win count
## per element, and how busy the floor was: how much of it the marks covered,
## how long fighters stood unseen in steam, and how often each reaction
## happened in a minute of play.

const FOUR: Array[StringName] = [&"earth", &"water", &"air", &"fire"]


const FLOOR_CUES: Array[StringName] = [&"splash", &"fire_laid", &"steam", &"steam_cleared", &"fire_fed",
	&"stone_muddied", &"stone_glows", &"stone_burst", &"burned", &"rock_raised"]

var _floor: Dictionary[StringName, int] = {}
var _samples: int = 0
var _marks: int = 0
var _most_marks: int = 0
var _covered: float = 0.0
var _most_covered: float = 0.0
var _hidden: int = 0
var _standing: int = 0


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
		world.cue.connect(_on_cue)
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
			if ticks % 10 == 0 and m.phase == BrawlMatch.Phase.FIGHT:
				_look_at_floor(world)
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
	var minutes: float = _samples * 10.0 / Sim.TICK_RATE / 60.0
	print("  floor: %.1f marks on average, %d at most; %.0f%% covered on average, %.0f%% at most; fighters unseen %.1f%% of the time" % [
		float(_marks) / maxi(_samples, 1), _most_marks, 100.0 * _covered / maxi(_samples, 1),
		100.0 * _most_covered, 100.0 * _hidden / maxi(_standing, 1)])
	for id: StringName in FLOOR_CUES:
		print("  %s: %.1f a minute" % [id, _floor.get(id, 0) / maxf(minutes, 0.01)])
	print("SOAK_RESULT matches=%d finished=%d failed=%d ticks=%d seconds=%.1f" % [
		matches, finished, failed, total_ticks, (Time.get_ticks_msec() - started) / 1000.0])
	quit(0 if failed == 0 and finished == matches else 1)


func _on_cue(cue_name: StringName, _at: Vector3, _element: StringName, _data: Dictionary) -> void:
	if cue_name in FLOOR_CUES:
		_floor[cue_name] = _floor.get(cue_name, 0) + 1


## Overlapping marks are counted twice, so "covered" errs on the busy side.
func _look_at_floor(world: SimWorld) -> void:
	_samples += 1
	_marks += world.ground.marks.size()
	_most_marks = maxi(_most_marks, world.ground.marks.size())
	var area: float = 0.0
	for mark: Ground.Mark in world.ground.marks:
		area += mark.radius * mark.radius
	area /= world.collision.arena_radius * world.collision.arena_radius
	_covered += area
	_most_covered = maxf(_most_covered, area)
	for f: Fighter in world.living():
		_standing += 1
		for other: Fighter in world.living():
			if other != f and world.ground.hides(f, other):
				_hidden += 1
				break
