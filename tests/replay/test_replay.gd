extends TestCase
## The replay layer: the same inputs must give the same match, tick for tick.

const SIX: Array[StringName] = [&"earth", &"water", &"air", &"fire", &"earth", &"fire"]
const TICKS: int = 1500


func _record(seed_value: int) -> BrawlMatch:
	var m: BrawlMatch = make_match(bot_config(SIX, seed_value))
	m.world.record_inputs = true
	m.world.record_hashes = true
	for i: int in TICKS:
		m.step()
	return m


func test_same_seed_same_match() -> void:
	var a: BrawlMatch = _record(21)
	var b: BrawlMatch = _record(21)
	eq(a.world.hash_history.size(), TICKS, "a hash every tick")
	eq(a.world.hash_history, b.world.hash_history, "two runs agree on every tick")


func test_different_seed_different_match() -> void:
	var a: BrawlMatch = _record(21)
	var b: BrawlMatch = _record(22)
	check(a.world.hash_history != b.world.hash_history, "seeds matter")


func test_recorded_inputs_replay_to_the_same_state() -> void:
	var original: BrawlMatch = _record(8)
	var cfg: MatchConfig = MatchConfig.free_for_all(SIX)
	for i: int in cfg.combatants.size():
		cfg.combatants[i].input_source = ReplayInputSource.new(original.world.input_history, i)
	var replay: BrawlMatch = make_match(cfg)
	replay.world.record_hashes = true
	var first_difference: int = -1
	for i: int in TICKS:
		replay.step()
		if first_difference < 0 and replay.world.hash_history[i] != original.world.hash_history[i]:
			first_difference = i + 1
	eq(first_difference, -1, "first tick where the replay differs (-1 = never)")
	eq(replay.round_number, original.round_number, "same round")
	for i: int in SIX.size():
		eq(replay.world.fighters[i].capture_state().encode(), original.world.fighters[i].capture_state().encode(),
			"fighter %d ends in the same state" % (i + 1))
	check(original.world.events.size() > 10, "the recorded match had real action in it")


func test_state_hash_notices_small_changes() -> void:
	var m: BrawlMatch = make_match(bot_config([&"earth", &"fire"], 1))
	var before: int = m.world.state_hash()
	m.world.fighters[1].health -= 0.5
	check(m.world.state_hash() != before, "half a point of health changes the hash")
