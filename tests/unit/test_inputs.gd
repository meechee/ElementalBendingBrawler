extends TestCase


func test_scripted_tap_lasts_one_tick() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"water", Vector2.ZERO)
	var s: ScriptedInputSource = script_of(f)
	s.tap(InputRecord.LIGHT)
	check(s.sample(f, w).is_down(InputRecord.LIGHT), "down on the first sample")
	check(not s.sample(f, w).is_down(InputRecord.LIGHT), "up on the second")
	s.held.buttons = InputRecord.GUARD
	s.tap(InputRecord.HEAVY)
	eq(s.sample(f, w).buttons, InputRecord.GUARD | InputRecord.HEAVY, "taps add to held buttons")


func test_replay_source_plays_back_by_tick() -> void:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"water", Vector2(-3, 0))
	var b: Fighter = add_fighter(w, &"fire", Vector2(3, 0))
	w.record_inputs = true
	script_of(a).held.move = Vector2(0, 1)
	script_of(b).held.buttons = InputRecord.GUARD
	step(w, 5)
	eq(w.input_history.size(), 5, "one frame a tick")
	eq(w.input_history[0].size(), 2 * InputRecord.BYTES, "all fighters in a frame")
	var replay_b := ReplayInputSource.new(w.input_history, 1)
	w.tick = 3
	eq(replay_b.sample(b, w).buttons, InputRecord.GUARD, "fighter 2's recorded input")
	w.tick = 99
	eq(replay_b.sample(b, w).buttons, 0, "past the end is neutral")


func test_remote_source_repeats_direction_but_never_invents_a_press() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"water", Vector2.ZERO)
	var remote := RemoteInputSource.new()
	var rec := InputRecord.new()
	rec.move = Vector2(1, 0)
	rec.buttons = InputRecord.LIGHT | InputRecord.GUARD
	remote.push(5, rec)
	w.tick = 5
	eq(remote.sample(f, w).buttons, InputRecord.LIGHT | InputRecord.GUARD, "exact tick is used as sent")
	w.tick = 6
	check(not remote.has_tick(6), "tick 6 has not arrived")
	var guess: InputRecord = remote.sample(f, w)
	eq(guess.move, Vector2(1, 0), "keeps walking")
	eq(guess.buttons, InputRecord.GUARD, "keeps guarding, does not re-press light")


func test_sparring_bot_is_repeatable() -> void:
	var logs: Array[PackedByteArray] = []
	for run: int in 2:
		var m: BrawlMatch = make_match(bot_config([&"earth", &"fire", &"air"], 5))
		m.world.record_inputs = true
		for i: int in 600:
			m.step()
		var all := PackedByteArray()
		for frame: PackedByteArray in m.world.input_history:
			all.append_array(frame)
		logs.append(all)
		m.world.free()
	eq(logs[0], logs[1], "same seed, same button presses")


func test_sparring_bot_actually_fights() -> void:
	var m: BrawlMatch = make_match(bot_config([&"earth", &"water", &"air", &"fire"], 3))
	for i: int in 1800:
		m.step()
	check(events_of(m.world, CombatEvent.Type.MOVE_STARTED).size() > 5 or m.world.events.size() >= SimWorld.MAX_EVENTS, "bots use moves")
	var total: float = 0.0
	for f: Fighter in m.world.fighters:
		total += f.health
	check(total < 400.0 or m.round_number > 1, "bots deal damage in thirty seconds")
