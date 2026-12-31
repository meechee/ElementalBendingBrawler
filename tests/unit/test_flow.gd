extends TestCase
## How one thing leads to the next: strings, links, dodges and what a blow
## does to somebody already reeling.


func _pair(gap: float = 2.0, element_id: StringName = &"earth") -> Array:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, element_id, Vector2(0, gap * 0.5))
	var b: Fighter = add_fighter(w, &"earth", Vector2(0, -gap * 0.5), -1, Vector2(0, 1))
	script_of(a).held.aim = Vector2(0, -1)
	script_of(b).held.aim = Vector2(0, 1)
	return [w, a, b]


func _steps(w: SimWorld, f: Fighter, presses: int, ticks: int) -> Array[int]:
	var out: Array[int] = []
	var seen: int = 0
	for i: int in ticks:
		if i % 9 == 0 and presses > 0:
			script_of(f).tap(InputRecord.LIGHT)
			presses -= 1
		step(w)
		var now: int = events_of(w, CombatEvent.Type.MOVE_STARTED).size()
		if now > seen:
			seen = now
			out.append(f.string_step)
	return out


func test_lights_are_a_string_of_three_and_the_last_hits_harder() -> void:
	var p: Array = _pair()
	var w: SimWorld = p[0]
	eq(_steps(w, p[1], 7, 120), [0, 1, 2, 0] as Array[int], "first, second, third, first again")
	var blows: Array[CombatEvent] = events_of(w, CombatEvent.Type.HIT)
	check(blows.size() >= 3, "%d landed" % blows.size())
	eq([blows[0].amount, blows[1].amount, blows[2].amount], [4.0, 4.0, 6.0], "damage")
	check(blows[1].tick - blows[0].tick <= 18, "%d ticks from one to the next" % (blows[1].tick - blows[0].tick))


func test_a_string_that_lands_leaves_no_gap() -> void:
	var p: Array = _pair()
	var w: SimWorld = p[0]
	var b: Fighter = p[2]
	var freed: int = 0
	var hits: int = 0
	for i: int in 70:
		if i % 9 == 0:
			script_of(p[1]).tap(InputRecord.LIGHT)
		step(w)
		hits = events_of(w, CombatEvent.Type.HIT).size()
		if hits >= 1 and hits < 3 and b.status == Fighter.Status.FREE:
			freed += 1
	check(hits >= 3, "three landed")
	eq(freed, 0, "ticks free between them")


func test_a_string_starts_over_after_a_wait() -> void:
	var p: Array = _pair(12.0)
	var w: SimWorld = p[0]
	script_of(p[1]).tap(InputRecord.LIGHT)
	step(w, 25 + Fighter.STRING_TICKS + 4)
	script_of(p[1]).tap(InputRecord.LIGHT)
	step(w, 2)
	eq((p[1] as Fighter).string_step, 0, "the first blow again")


func test_holding_the_button_carries_a_string_to_its_end_and_no_further() -> void:
	var p: Array = _pair(12.0)
	script_of(p[1]).held.buttons = InputRecord.LIGHT
	step(p[0], 200)
	eq(events_of(p[0], CombatEvent.Type.MOVE_STARTED).size(), 3, "throws")


func test_what_follows_what() -> void:
	# [first, then, landed, may it cut in]
	for c: Array in [
		[Sim.SLOT_LIGHT, InputRecord.HEAVY, true, true],
		[Sim.SLOT_LIGHT, InputRecord.RANGED, false, true],
		[Sim.SLOT_HEAVY, InputRecord.RANGED, true, true],
		[Sim.SLOT_HEAVY, InputRecord.LIGHT, true, false],
		[Sim.SLOT_HEAVY, InputRecord.MOBILITY, false, true],
	]:
		var p: Array = _pair(2.0 if c[2] else 14.0)
		var w: SimWorld = p[0]
		var a: Fighter = p[1]
		script_of(a).tap(InputRecord.button_for_slot(c[0]))
		step(w, 1)
		var first: MoveBehaviour = a.current
		var whole: int = first.total_ticks()
		while a.current == first and first.phase() < 1:
			step(w)
		script_of(a).tap(c[1])
		var at: int = 0
		for i: int in 90:
			step(w)
			if a.current == first:
				at = first.t
			elif a.current != null:
				break
		check(a.current != null and a.current != first, "%s then %d" % [c[0], c[1]])
		eq(at < whole - 3, c[3], "%s then %d, landed %s, left at %d of %d" % [c[0], c[1], c[2], at, whole])
		w.free()


func test_walking_off_ends_a_recovery_early() -> void:
	for walks: bool in [true, false]:
		var p: Array = _pair(14.0)
		var a: Fighter = p[1]
		script_of(a).tap(InputRecord.HEAVY)
		step(p[0], 1)
		if walks:
			script_of(a).held.move = Vector2(1, 0)
		var ticks: int = 1
		while a.status == Fighter.Status.MOVE:
			step(p[0])
			ticks += 1
		var whole: int = a.moves[Sim.SLOT_HEAVY].total_ticks()
		check(ticks <= whole - 10 if walks else ticks >= whole, "%d of %d ticks" % [ticks, whole])


func test_nothing_cuts_a_blow_short_before_it_is_struck() -> void:
	for button: int in [InputRecord.MOBILITY, InputRecord.GUARD, InputRecord.RANGED]:
		var p: Array = _pair(14.0)
		var a: Fighter = p[1]
		script_of(a).tap(InputRecord.HEAVY)
		step(p[0], 1)
		script_of(a).held.buttons = button
		script_of(a).held.move = Vector2(1, 0)
		step(p[0], a.moves[Sim.SLOT_HEAVY].data.startup)
		eq(a.current_slot, Sim.SLOT_HEAVY, "button %d" % button)


func test_a_dodge_slips_a_blow_and_can_answer_at_once() -> void:
	var p: Array = _pair(5.0)
	var w: SimWorld = p[0]
	var a: Fighter = p[1]
	var b: Fighter = p[2]
	var cues: Array[StringName] = []
	w.cue.connect(func(n: StringName, _at: Vector3, _e: StringName, _d: Dictionary) -> void: cues.append(n))
	script_of(a).tap(InputRecord.LIGHT)
	step(w, 18)
	# The stone is about to arrive: straight through it.
	script_of(b).held.move = Vector2(0, 1)
	script_of(b).tap(InputRecord.MOBILITY)
	step(w, 6)
	eq(b.health, Fighter.MAX_HEALTH, "nothing hit them")
	check(&"near_miss" in cues, "and it was a near thing")
	check(b.landed, "so an answer may come at once")
	check(b.breath > Fighter.MAX_BREATH - 10.0, "most of the breath comes back, %.0f" % b.breath)
	script_of(b).tap(InputRecord.LIGHT)
	step(w, 2)
	eq(b.current_slot, Sim.SLOT_LIGHT, "out of the dodge")


func test_the_end_of_a_dodge_can_be_hit() -> void:
	var p: Array = _pair(16.0)
	var b: Fighter = p[2]
	script_of(b).tap(InputRecord.MOBILITY)
	step(p[0], 14)
	eq(b.current_slot, Sim.SLOT_MOBILITY, "still going")
	check(not b.is_untouchable(), "and open")


func _hit(damage: float, lift: float = 0.0, use: int = -1) -> HitInfo:
	var h := HitInfo.new()
	h.damage = damage
	h.lift = lift
	h.hitstun = 30
	h.hit_pause = 0
	h.source = 0
	h.use = use
	h.direction = Vector2(0, -1)
	return h


func test_a_long_beating_hurts_less_and_less() -> void:
	var p: Array = _pair(8.0)
	var b: Fighter = p[2]
	var took: Array[float] = []
	for i: int in 12:
		var before: float = b.health
		b.receive_hit(_hit(5.0, 0.0, i))
		took.append(before - b.health)
		step(p[0], 3)
	near(took[2], 5.0, 0.001, "the third in full")
	check(took[3] < 5.0 and took[6] < took[3], "then less, %s" % str(took))
	near(took[11], 5.0 * Fighter.COMBO_LEAST, 0.001, "never nothing")
	step(p[0], 60)
	eq(b.combo, 0, "free again")


func test_a_volley_counts_as_one_blow() -> void:
	var p: Array = _pair(8.0)
	for i: int in 4:
		(p[2] as Fighter).receive_hit(_hit(5.0, 0.0, 77))
	near((p[2] as Fighter).health, Fighter.MAX_HEALTH - 20.0, 0.001, "all four in full")


func test_a_flight_can_be_kept_up_but_not_for_ever() -> void:
	var p: Array = _pair(8.0)
	var w: SimWorld = p[0]
	var b: Fighter = p[2]
	b.receive_hit(_hit(5.0, 9.0, 0))
	step(w, 12)
	check(b.pos.y > 1.0, "up in the air")
	b.vel.y = -3.0
	b.receive_hit(_hit(5.0, 0.0, 1))
	check(b.vel.y > 3.0, "popped up again")
	var ticks: int = 0
	for i: int in 400:
		if i % 10 == 0 and not b.is_grounded():
			b.receive_hit(_hit(1.0, 0.0, i + 2))
		step(w)
		ticks += 1
		if b.status == Fighter.Status.FREE:
			break
	check(ticks < 200, "down after %d ticks of it" % ticks)


func test_rolling_up_on_landing() -> void:
	for presses: bool in [true, false]:
		var p: Array = _pair(8.0)
		var w: SimWorld = p[0]
		var b: Fighter = p[2]
		var h: HitInfo = _hit(5.0, 6.0)
		h.hitstun = 60
		b.receive_hit(h)
		script_of(b).held.move = Vector2(1, 0)
		for i: int in 40:
			if presses and b.pos.y < 0.4 and b.vel.y < 0.0 and b.status == Fighter.Status.HITSTUN:
				script_of(b).tap(InputRecord.MOBILITY)
			step(w)
			if b.status != Fighter.Status.HITSTUN:
				break
		eq(b.current_slot, Sim.SLOT_MOBILITY if presses else &"", "pressed %s" % presses)


func test_a_hard_landing_puts_them_on_their_back() -> void:
	# Thrown high they lie there, thrown low they are up as they touch down.
	for lift: float in [10.0, 5.0]:
		var p: Array = _pair(8.0)
		var w: SimWorld = p[0]
		var b: Fighter = p[2]
		var h: HitInfo = _hit(5.0, lift)
		h.hitstun = 10
		b.receive_hit(h)
		for i: int in 200:
			step(w)
			if b.is_grounded():
				break
		var lay: int = 0
		while b.status == Fighter.Status.HITSTUN and lay < 100:
			check(b.is_untouchable() or lift < 7.0, "nothing hits them on the floor")
			step(w)
			lay += 1
		near(lay, Fighter.FLOORED if lift > 7.0 else 1, 1.0, "lay there after a throw of %.0f" % lift)
		check(b.is_untouchable(), "nor while they get up")


func test_a_planted_move_takes_a_light_blow_and_goes_on() -> void:
	for c: Array in [[InputRecord.HEAVY, 4.0, true], [InputRecord.HEAVY, 14.0, false], [InputRecord.LIGHT, 4.0, false],
			[InputRecord.RANGED, 6.0, true]]:
		var p: Array = _pair(8.0)
		var b: Fighter = p[2]
		script_of(b).tap(c[0])
		step(p[0], 6)
		b.receive_hit(_hit(c[1]))
		near(b.health, Fighter.MAX_HEALTH - c[1], 0.001, "it hurts")
		eq(b.status, Fighter.Status.MOVE if c[2] else Fighter.Status.HITSTUN, "button %d, blow %.0f" % [c[0], c[1]])


func test_a_strike_steps_in_to_reach() -> void:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"fire", Vector2(0, 0))
	var b: Fighter = add_fighter(w, &"earth", Vector2(0, -3.6), -1, Vector2(0, 1))
	var light: MoveData = a.element.moves[Sim.SLOT_LIGHT]
	check(light.reach + Fighter.RADIUS < 3.6, "out of reach to begin with")
	script_of(a).held.aim = Vector2(0, -1)
	script_of(a).tap(InputRecord.LIGHT)
	step(w, light.startup + light.active + 1)
	check(b.health < Fighter.MAX_HEALTH, "reached them")
	check(a.pos2().distance_to(b.pos2()) > 1.2, "without ending on their toes")
