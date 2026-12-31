extends TestCase


func test_fighter_state_round_trip() -> void:
	var s := FighterState.new()
	s.slot = 4
	s.position = Vector3(1.5, 0.25, -7.0)
	s.velocity = Vector3(-2, 3, 4)
	s.knock = Vector2(5, -6)
	s.glide = Vector2(-1, 2)
	s.facing = Vector2(0.6, 0.8)
	s.health = 41.5
	s.breath = 12.0
	s.focus = 99.0
	s.status = Fighter.Status.HITSTUN
	s.guarding = true
	s.move_slot = 2
	s.move_tick = 17
	s.stun_ticks = 9
	s.hit_pause = 3
	s.shown_ticks = 44
	var back: FighterState = FighterState.decode(s.encode())
	eq(back.encode(), s.encode(), "bytes")
	eq(back.slot, 4, "slot")
	eq(back.position, s.position, "position")
	eq(back.guarding, true, "guarding")
	eq(back.move_slot, 2, "move slot")
	eq(back.stun_ticks, 9, "stun")
	eq(back.glide, s.glide, "glide")
	eq(back.shown_ticks, 44, "shown")


func test_fighter_state_no_move_is_minus_one() -> void:
	eq(FighterState.decode(FighterState.new().encode()).move_slot, -1, "move slot")


func test_look_record_bytes_round_trip() -> void:
	var look: LookRecord = LookRecord.randomised(1234)
	check(LookRecord.decode(look.encode()).equals(look), "bytes round trip")
	eq(look.encode().size(), LookRecord.FIELDS.size() + 1, "size")


func test_look_record_code_round_trip() -> void:
	for seed_value: int in 40:
		var look: LookRecord = LookRecord.randomised(seed_value)
		var code: String = look.to_code()
		check(LookRecord.from_code(code).equals(look), "code %s did not round trip" % code)
		check(code.length() <= 28, "code should be short, got %d" % code.length())


func test_look_record_randomised_is_repeatable_and_in_range() -> void:
	check(LookRecord.randomised(7).equals(LookRecord.randomised(7)), "same seed, same look")
	check(not LookRecord.randomised(7).equals(LookRecord.randomised(8)), "different seed, different look")
	for seed_value: int in 50:
		var look: LookRecord = LookRecord.randomised(seed_value)
		for f: Array in LookRecord.FIELDS:
			var v: int = look.get_part(StringName(f[0]))
			check(v >= 0 and v < int(f[1]), "%s out of range: %d" % [f[0], v])


func test_look_record_rejects_junk() -> void:
	check(LookRecord.from_code("!!!not a code!!!").equals(LookRecord.new()), "junk gives the default look")
	check(LookRecord.decode(PackedByteArray([99, 1, 2])).equals(LookRecord.new()), "wrong version gives default")


func test_look_record_set_part_wraps() -> void:
	var look := LookRecord.new()
	look.set_part(&"build", 5)
	eq(look.get_part(&"build"), 1, "5 wraps to 1 of 4")
	look.set_part(&"hair", -1)
	eq(look.get_part(&"hair"), 11, "-1 wraps to the last hair")


func test_sim_constants() -> void:
	eq(Sim.TICK_RATE, 60, "tick rate")
	eq(Sim.POSE_TICKS, 5, "drawings hold 5 ticks, 12 a second")
	eq(Sim.ticks(1.5), 90, "ticks")
	eq(Sim.SLOTS.size(), 6, "six inputs")
	check(GameInfo.TITLE != "", "the game has a title")
