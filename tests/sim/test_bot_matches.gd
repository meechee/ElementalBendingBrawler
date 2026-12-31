extends TestCase
## The simulation layer: whole matches played by bots with no graphics.
## These look for crashes, stuck fighters and matches that never end. The
## design bible asks for 200 matches on every push; this runs a smaller set
## here and leaves the long soak to tools/soak.gd.

const FOUR: Array[StringName] = [&"earth", &"water", &"air", &"fire"]
const MAX_TICKS: int = 5 * 60 * Sim.TICK_RATE


func _play(elements: Array[StringName], seed_value: int) -> Dictionary:
	var cfg: MatchConfig = bot_config(elements, seed_value)
	cfg.rounds_to_win = 2
	var m: BrawlMatch = make_match(cfg)
	var ticks: int = 0
	var bad: String = ""
	while m.phase != BrawlMatch.Phase.MATCH_END and ticks < MAX_TICKS:
		m.step()
		ticks += 1
		if ticks % 30 == 0:
			for f: Fighter in m.world.fighters:
				if not (is_finite(f.pos.x) and is_finite(f.pos.y) and is_finite(f.pos.z)):
					bad = "fighter %d position is not a number at tick %d" % [f.slot, ticks]
				elif f.pos2().length() > m.arena.radius + 0.01 or f.pos.y < -0.01 or f.pos.y > 30.0:
					bad = "fighter %d left the arena at tick %d: %s" % [f.slot, ticks, f.pos]
				elif f.health < 0.0 or f.health > Fighter.MAX_HEALTH or f.breath < 0.0 or f.breath > Fighter.MAX_BREATH:
					bad = "fighter %d has impossible health or breath at tick %d" % [f.slot, ticks]
			if m.world.entities.size() > 200:
				bad = "entities are piling up: %d at tick %d" % [m.world.entities.size(), ticks]
		if bad != "":
			break
	var result: Dictionary = {"ended": m.phase == BrawlMatch.Phase.MATCH_END, "ticks": ticks,
		"winner": m.match_winner, "rounds": m.round_number, "bad": bad}
	m.world.free()
	m.arena.free()
	m.free()
	return result


func test_matches_of_every_size_finish_cleanly() -> void:
	for n: int in range(2, 7):
		for seed_value: int in [1, 2]:
			var elements: Array[StringName] = []
			for i: int in n:
				elements.append(FOUR[(i + seed_value) % 4])
			var r: Dictionary = _play(elements, seed_value * 100 + n)
			eq(r["bad"], "", "%d fighters, seed %d" % [n, seed_value])
			check(r["ended"], "%d fighters, seed %d: no winner after %d ticks (%d rounds)" % [n, seed_value, r["ticks"], r["rounds"]])
			check(int(r["winner"]) >= 0 and int(r["winner"]) < n, "winner is one of the fighters")


func test_every_duel_pairing_finishes() -> void:
	var seed_value: int = 40
	for a: StringName in FOUR:
		for b: StringName in FOUR:
			seed_value += 1
			var r: Dictionary = _play([a, b], seed_value)
			eq(r["bad"], "", "%s v %s" % [a, b])
			check(r["ended"], "%s v %s did not finish in five minutes (%d rounds)" % [a, b, r["rounds"]])


func test_no_fighter_stands_idle_for_a_whole_round() -> void:
	var m: BrawlMatch = make_match(bot_config([&"earth", &"water", &"air", &"fire", &"water", &"air"], 77))
	var starts: Array[Vector2] = []
	var furthest: Array[float] = []
	for f: Fighter in m.world.fighters:
		starts.append(f.pos2())
		furthest.append(0.0)
	for i: int in 900:
		m.step()
		if m.round_number == 1:
			for f: Fighter in m.world.fighters:
				furthest[f.slot] = maxf(furthest[f.slot], f.pos2().distance_to(starts[f.slot]))
	# The furthest each one got from its start, not where it happens to stand
	# at the end: a fight can carry a fighter back to where it began.
	for f: Fighter in m.world.fighters:
		check(furthest[f.slot] > 1.0, "fighter %d has not moved in fifteen seconds" % f.slot)
