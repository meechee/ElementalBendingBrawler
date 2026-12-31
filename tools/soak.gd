extends SceneTree
## Long bot soak: many whole matches with no graphics, to find crashes and
## lopsided matchups.
##
##   godot --headless --path . -s tools/soak.gd -- [matches=200] [fighters=6] [seed=1] [pair=<a>,<b>] [moves]
##
## pair=earth,fire plays duels between those two only and swaps their starts
## halfway. "moves" adds what each attack did: how often it was used, how
## often it landed and its damage, and what became of each rock the
## Stonewright raised with the special.
##
## Ends with SOAK_RESULT matches=<n> finished=<n> failed=<n> and a win count
## per element, and how busy the floor was: how much of it the marks covered,
## how long fighters stood unseen in steam, and how often each reaction
## happened in a minute of play.

const FOUR: Array[StringName] = [&"earth", &"water", &"air", &"fire"]


const FLOOR_CUES: Array[StringName] = [&"splash", &"fire_laid", &"steam", &"steam_cleared", &"fire_fed",
	&"stone_muddied", &"stone_glows", &"stone_burst", &"burned", &"rock_raised"]

## Move id -> [times used, times landed, damage].
var _moves: Dictionary[StringName, Array] = {}
var _rocks: Dictionary[StringName, int] = {}
## Slot -> the rock that Stonewright has up and has not sent.
var _rock_up: Dictionary[int, Cover] = {}
var _wait_ticks: int = 0
var _world: SimWorld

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
	var pair: PackedStringArray = []
	var with_moves: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("matches="):
			matches = int(arg.trim_prefix("matches="))
		elif arg.begins_with("fighters="):
			fighters = clampi(int(arg.trim_prefix("fighters=")), 2, 6)
		elif arg.begins_with("seed="):
			first_seed = int(arg.trim_prefix("seed="))
		elif arg.begins_with("pair="):
			pair = arg.trim_prefix("pair=").split(",")
			fighters = 2
		elif arg == "moves":
			with_moves = true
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
			elements.append(FOUR[(k + i) % 4] if pair.is_empty()
				else StringName(pair[k if i < matches / 2 else 1 - k]))
		var cfg: MatchConfig = MatchConfig.free_for_all(elements, &"bot")
		cfg.seed_value = seed_value
		cfg.rounds_to_win = 2
		for k: int in fighters:
			cfg.combatants[k].input_source = SparringBot.new(seed_value * 31 + k * 7919 + 1)
			played[elements[k]] = played.get(elements[k], 0) + 1
		var world := SimWorld.new()
		root.add_child(world)
		world.cue.connect(_on_cue)
		_world = world
		_rock_up.clear()
		if with_moves:
			world.combat_event.connect(_on_event)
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
			if with_moves:
				_follow_rocks(world)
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
	for id: StringName in _moves:
		var m: Array = _moves[id]
		print("  move %s: used %d, landed %d, damage %.0f, %.1f a use" % [id, m[0], m[1], m[2], m[2] / maxf(m[0], 1.0)])
	if not _rocks.is_empty():
		print("  rocks raised %d: sent %d (%d of them after a hit on the Stonewright), broken or timed out %d (%d after a hit), %.0f ticks from up to sent" % [
			_rocks.get(&"up", 0), _rocks.get(&"sent", 0), _rocks.get(&"sent_after_hit", 0), _rocks.get(&"lost", 0),
			_rocks.get(&"lost_after_hit", 0), float(_wait_ticks) / maxi(_rocks.get(&"sent", 0), 1)])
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


func _on_event(e: CombatEvent) -> void:
	if e.move_id == &"":
		return
	var m: Array = _moves.get_or_add(e.move_id, [0, 0, 0.0])
	match e.type:
		CombatEvent.Type.MOVE_STARTED:
			m[0] += 1
		CombatEvent.Type.HIT, CombatEvent.Type.GUARD, CombatEvent.Type.GUARD_BREAK:
			m[1] += 1
			m[2] += e.amount


## What becomes of each rock raised with Stomp and Send.
func _follow_rocks(world: SimWorld) -> void:
	for f: Fighter in world.fighters:
		if f.element.id != &"earth":
			continue
		var special: MoveBehaviour = f.moves[Sim.SLOT_RANGED]
		var now: Variant = special.get(&"rock")
		var up: Variant = _rock_up.get(f.slot)
		if is_instance_valid(up) and (up as Cover).is_solid():
			continue
		if up != null:
			# It was up last tick and is not now. A rock that is sent leaves
			# the behaviour's hand; one that falls is still remembered there.
			var gone: Cover = up as Cover if is_instance_valid(up) else null
			var hurt: bool = gone != null and f.last_hit_tick > gone.spawn_tick
			var sent: bool = now == null and not f.is_knocked_out() and f.current == special
			var fate: StringName = &"sent" if sent else &"lost"
			_rocks[fate] = _rocks.get(fate, 0) + 1
			if hurt:
				_rocks[StringName(fate + "_after_hit")] = _rocks.get(StringName(fate + "_after_hit"), 0) + 1
			if sent and gone != null:
				_wait_ticks += world.tick - gone.spawn_tick
			_rock_up.erase(f.slot)
		if is_instance_valid(now) and (now as Cover).is_solid():
			_rock_up[f.slot] = now
			_rocks[&"up"] = _rocks.get(&"up", 0) + 1
