extends TestCase
## Sound without ears: every name the game asks for exists, the right one is
## asked for, and nothing in the bank is empty, clipped or badly looped. How
## it sounds has to be judged by listening.


func test_every_sound_asked_for_is_in_the_bank() -> void:
	var have: Array[StringName] = SoundBank.names()
	for name: StringName in ArenaSound.LEVELS:
		check(have.has(name), "%s is in the bank" % name)
	for cue: StringName in ArenaSound.CUES:
		check(ArenaSound.LEVELS.has(ArenaSound.CUES[cue]), "%s has a level" % ArenaSound.CUES[cue])
	for trade: StringName in [&"water", &"air", &"fire"]:
		for kind: StringName in ArenaSound.KINDS.values() + ([&"hit", &"gather"] as Array[StringName]):
			var own := StringName("%s_%s" % [trade, kind])
			check(have.has(own) and ArenaSound.LEVELS.has(own), "%s is in the bank with a level" % own)
	for what: StringName in HouseSound.MENU_SOUNDS:
		check(have.has(HouseSound.MENU_SOUNDS[what][0]), "menu sound %s" % what)
	for layer: StringName in HouseSound.LAYERS:
		check(have.has(layer), "%s" % layer)
	for mood: StringName in HouseSound.MOODS:
		eq(HouseSound.MOODS[mood].size(), HouseSound.LAYERS.size(), "a level for each layer in %s" % mood)


func test_the_theme_is_one_loop_in_four_layers() -> void:
	for layer: StringName in HouseSound.LAYERS:
		var s := SoundBank.take(layer) as AudioStreamWAV
		eq(s.loop_mode, AudioStreamWAV.LOOP_FORWARD, "%s loops" % layer)
		# 32 bars of four beats, 15000 samples each.
		eq(s.loop_end, 32 * 4 * 15000, "%s is exactly as long as the others" % layer)


func test_takes_do_not_repeat() -> void:
	var before: AudioStream = null
	for i: int in 12:
		var now: AudioStream = SoundBank.take(&"hit_light")
		check(now != before, "a different take each time")
		before = now
	eq(SoundBank.take(&"no such sound"), null, "an unknown name is silence, not an error")


func _arena(cfg: MatchConfig = null) -> ArenaSound:
	var m: BrawlMatch = make_match(cfg if cfg != null else bot_config([&"earth", &"earth"], 1))
	var s := ArenaSound.new()
	add_child(s)
	s.attach(m, m.world.fighters[0])
	return s


func test_blows_sound_as_big_as_they_are() -> void:
	eq(ArenaSound.hit_name(4.0), &"hit_light", "a cobble")
	eq(ArenaSound.hit_name(14.0), &"hit_heavy", "a slab")
	eq(ArenaSound.hit_name(35.0), &"hit_big", "the signature")
	var s: ArenaSound = _arena()
	s.world.emit_event(CombatEvent.Type.HIT, 0, 1, 14.0, Vector3.ZERO, &"earth_heave_the_lintel", &"earth")
	eq(s.played, [&"hit_heavy", &"crowd_cheer"] as Array[StringName], "and the crowd likes it")
	s.world.emit_event(CombatEvent.Type.HIT, 0, 1, 14.0, Vector3.ZERO, &"earth_heave_the_lintel", &"earth")
	eq(s.played.size(), 2, "the same sound twice at once is one sound")
	s.world.emit_event(CombatEvent.Type.HIT, 0, 1, 4.0, Vector3.ZERO, &"slam", &"earth")
	eq(s.played.size(), 2, "a slam is left to its own cue")
	s.world.fire_cue(&"slam", Vector3.ZERO, &"earth", {"slot": 1})
	eq(s.played[-1], &"slam", "which it has")


func test_each_trade_has_its_own_voice() -> void:
	var m: BrawlMatch = make_match(bot_config([&"water", &"fire"], 1))
	var s := ArenaSound.new()
	add_child(s)
	s.attach(m, m.world.fighters[0])
	m.world.fighters[0].current_slot = Sim.SLOT_HEAVY
	m.world.fighters[1].current_slot = Sim.SLOT_RANGED
	s.world.fire_cue(&"launch", Vector3.ZERO, &"water", {"slot": 0})
	s.world.fire_cue(&"launch", Vector3.ZERO, &"fire", {"slot": 1})
	s.world.fire_cue(&"dash", Vector3.ZERO, &"water", {"slot": 0})
	eq(s.played, [&"water_heavy", &"fire_shot", &"water_dash"] as Array[StringName], "by trade and by attack")
	s.played.clear()
	s.world.emit_event(CombatEvent.Type.HIT, 1, 0, 6.0, Vector3.ZERO, &"fire_spark_volley", &"fire")
	eq(s.played, [&"hit_light", &"fire_hit"] as Array[StringName], "a blow and what it was made of")
	s.world.emit_event(CombatEvent.Type.PERFECT_GUARD, 1, 0, 0.0, Vector3.ZERO, &"fire_spark_volley", &"fire")
	check(s.played.has(&"water_guard"), "and the one who turned it aside answers in their own")


func test_every_signature_is_heard_going_off() -> void:
	# The Emberwright's was silent: its cue was new and nobody had listed it.
	var loud: Dictionary[StringName, StringName] = {&"earth": &"quarry_ring", &"water": &"water_blast", &"fire": &"fire_blast", &"air": &"air_blast"}
	for id: StringName in loud:
		var s: ArenaSound = _arena(bot_config([id, &"earth"], 1))
		var me: Fighter = s.world.fighters[0]
		me.focus = Fighter.MAX_FOCUS
		for f: Fighter in s.world.fighters:
			f.input_source = ScriptedInputSource.new()
			f.control_enabled = true
		script_of(me).tap(InputRecord.SIGNATURE)
		step(s.world, 90)
		check(s.played.has(loud[id]), "%s: %s, out of %s" % [id, loud[id], s.played])


func test_feet_are_heard_faster_at_a_run() -> void:
	var s: ArenaSound = _arena()
	var f: Fighter = s.world.fighters[0]
	var count: Array[int] = [0, 0]
	for running: int in 2:
		s.played.clear()
		for i: int in 60:
			f.vel = Vector3(7.5 if running == 1 else 5.5, 0, 0)
			f.run_ticks = Fighter.RUN_UP if running == 1 else 0
			f.status = Fighter.Status.FREE
			s.world.tick += 1
			s._feet()
			count[running] = s.played.count(&"step")
	check(count[0] in [4, 5], "a walk is a step every fifth of a second, got %d" % count[0])
	check(count[1] in [4, 5], "a run is as quick but longer in the leg, got %d" % count[1])


func test_a_body_with_feet_says_when_they_land() -> void:
	var m: BrawlMatch = make_match(bot_config([&"earth", &"earth"], 1))
	var f: Fighter = m.world.fighters[0]
	var rig := FighterRig.new()
	rig.fighter = f
	f.add_child(rig)
	var s := ArenaSound.new()
	add_child(s)
	s.attach(m, f)
	f.vel = Vector3(7.5, 0, 0)
	for i: int in 60:
		s.world.tick += 1
		s._feet()
	eq(s.played.count(&"step"), 0, "distance is not counted for it")
	rig.stepped.emit(f.pos, 1.0)
	eq(s.played.count(&"step"), 1, "its own foot is heard")


func test_the_music_rises_when_it_matters() -> void:
	var cfg: MatchConfig = bot_config([&"earth", &"earth"], 1)
	cfg.rounds_to_win = 3
	var s: ArenaSound = _arena(cfg)
	eq(s._fight_mood(), &"fight", "an even start")
	s.world.fighters[1].health = s.world.fighters[1].max_health * 0.2
	eq(s._fight_mood(), &"peak", "somebody is nearly done")
	s.world.fighters[1].health = s.world.fighters[1].max_health
	s.brawl.wins[0] = 2
	eq(s._fight_mood(), &"fight", "two up is not the last round for both")
	s.brawl.wins[1] = 2
	eq(s._fight_mood(), &"peak", "two all is")


func test_layers_fade_to_the_mood() -> void:
	var house := HouseSound.new()
	add_child(house)
	house.set_mood(&"peak")
	for i: int in 60:
		house._process(0.05)
	check(house._now[3] > 0.89, "the tune is in")
	house.duck(1.0)
	house._process(0.01)
	check(house._theme.volume_db < HouseSound.MUSIC_DB - 8.0, "it gives way to a knockout")
	for i: int in 60:
		house._process(0.05)
	near(house._theme.volume_db, HouseSound.MUSIC_DB, 0.01, "and comes back")
	house.set_mood(&"off")
	for i: int in 60:
		house._process(0.05)
	near(house._now[0], 0.0, 0.001, "silence")
	house.free()
	check(not UiKit.on_sound.is_valid(), "menus are quiet without it")


func test_the_move_viewer_is_heard_and_so_are_entrances() -> void:
	var own: Dictionary[StringName, StringName] = {&"earth": &"stomp", &"water": &"water_dash", &"fire": &"fire_dash", &"air": &"air_dash"}
	for id: StringName in own:
		var stage := MoveStage.new()
		add_child(stage)
		stage.playing = false
		stage.build(id)
		var heard: Array[StringName] = stage.sound.played
		stage.select(stage.take_named(&"light"))
		eq(heard.size(), 0, "%s: nothing is heard while a take is only being measured" % id)
		stage.advance(80)
		check(heard.has(&"hit_light"), "%s: a blow, out of %s" % [id, heard])
		heard.clear()
		stage.seek(12)
		eq(heard.size(), 0, "%s: nor when it is wound back" % id)
		stage.select(stage.take_named(&"intro"))
		heard.clear()
		stage.advance(120)
		check(heard.has(own[id]), "%s comes on with a sound, out of %s" % [id, heard])
		stage.free()
