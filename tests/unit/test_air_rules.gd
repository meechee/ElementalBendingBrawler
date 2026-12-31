extends TestCase
## The Galewright: never in front of anybody, safe out of a miss, and a guard
## that shows things past instead of stopping them.

const EAST := Vector2(1, 0)
const NORTH := Vector2(0, -1)


## Both fighters squared up to each other, `gap` metres apart.
func _facing_pair(gap: float, them: StringName = &"earth") -> Array[Fighter]:
	var w: SimWorld = make_world()
	var me: Fighter = add_fighter(w, &"air", Vector2(-4, 0), -1, EAST)
	var other: Fighter = add_fighter(w, them, Vector2(-4 + gap, 0), -1, -EAST)
	script_of(me).held.aim = EAST
	script_of(me).held.squared = true
	script_of(other).held.aim = -EAST
	return [me, other]


func _move(slot: StringName) -> MoveData:
	return ElementRegistry.get_element(&"air").moves[slot]


## Keep the lock on them for `ticks`, as the player's camera does.
func _locked(pair: Array[Fighter], ticks: int, buttons: int = 0) -> void:
	var me: Fighter = pair[0]
	for i: int in ticks:
		script_of(me).held.aim = (pair[1].pos2() - me.pos2()).normalized()
		script_of(me).held.buttons = buttons if i % 2 == 0 else 0
		step(me.world)


func _shot(w: SimWorld) -> Projectile:
	for e: SimEntity in w.entities:
		if e is Projectile and e.alive:
			return e
	return null


func test_palms_walk_a_circle_round_them() -> void:
	var pair: Array[Fighter] = _facing_pair(3.0)
	var me: Fighter = pair[0]
	var them: Fighter = pair[1]
	# Held where they are, so that only the Galewright's own steps count.
	var at: Vector2 = them.pos2()
	var from: Vector2 = me.pos2() - at
	var round_: float = 0.0
	var least: float = 99.0
	var most: float = 0.0
	var quickest: float = 0.0
	for i: int in 60:
		var before: Vector2 = me.pos2()
		_locked(pair, 1, InputRecord.LIGHT if i % 2 == 0 and i < 40 else 0)
		quickest = maxf(quickest, me.pos2().distance_to(before) * Sim.TICK_RATE)
		var off: Vector2 = me.pos2() - them.pos2()
		round_ += from.angle_to(off)
		from = off
		least = minf(least, off.length())
		most = maxf(most, off.length())
	check(absf(rad_to_deg(round_)) > 95.0, "three palms go %.0f degrees round them" % absf(rad_to_deg(round_)))
	check(least > 2.2 and most < 4.6, "at about the distance they began: %.1f to %.1f m" % [least, most])
	check(me.facing.dot((them.pos2() - me.pos2()).normalized()) > 0.95, "looking at them all the way")
	check(quickest < 30.0, "a step and not a jump: %.0f m/s at the quickest" % quickest)
	check(them.health <= them.max_health - 6.0, "and the palms land: %s" % them.health)


func test_the_stick_chooses_the_way_round_and_the_distance() -> void:
	for lean: float in [-1.0, 1.0]:
		var pair: Array[Fighter] = _facing_pair(4.0)
		script_of(pair[0]).held.move = Vector2(0, lean)
		script_of(pair[0]).tap(InputRecord.LIGHT)
		step(pair[0].world, 8)
		check(pair[0].pos2().y * lean > 0.8, "leaning %s goes that way: %s" % [lean, pair[0].pos2().y])
	var far: Array[float] = []
	for push: float in [-1.0, 1.0]:
		var pair: Array[Fighter] = _facing_pair(4.0)
		script_of(pair[0]).held.move = Vector2(push, 0)
		script_of(pair[0]).tap(InputRecord.LIGHT)
		step(pair[0].world, 10)
		far.append(pair[0].pos2().distance_to(pair[1].pos2()))
	check(far[1] < 3.4 and far[0] > 4.6, "in and out: %s" % [far])


func test_with_nobody_marked_a_palm_steps_aside_and_weaves() -> void:
	var w: SimWorld = make_world()
	var me: Fighter = add_fighter(w, &"air", Vector2.ZERO)
	script_of(me).held.aim = NORTH
	script_of(me).tap(InputRecord.LIGHT)
	step(w, 24)
	near(absf(me.pos.x), 1.0, 0.25, "one step to the side")
	near(me.pos.z, 0.0, 0.05, "and not forward")
	var first: float = me.pos.x
	script_of(me).tap(InputRecord.LIGHT)
	step(w, 24)
	near(me.pos.x, first - signf(first), 0.35, "the next goes back the other way")


func test_a_palm_reaches_eight_metres_at_half_strength() -> void:
	for gap: float in [3.0, 6.5, 10.5]:
		var pair: Array[Fighter] = _facing_pair(gap)
		script_of(pair[0]).tap(InputRecord.LIGHT)
		_locked(pair, 40)
		near(pair[1].max_health - pair[1].health, 3.0 if gap < 4.0 else 1.5 if gap < 8.0 else 0.0, 0.01, "from %.1f m" % gap)


## Ticks from the start of `first` until `next`, tapped over and over, began.
func _joined_after(pair: Array[Fighter], first: int, next: int, stick: Vector2) -> int:
	var me: Fighter = pair[0]
	script_of(me).tap(first)
	step(me.world, 2)
	var began: int = me.world.tick - me.current.t
	var next_begun: Array[int] = []
	me.world.combat_event.connect(func(e: CombatEvent) -> void:
		if e.type == CombatEvent.Type.MOVE_STARTED and e.source == me.slot:
			next_begun.append(me.world.tick))
	script_of(me).held.move = stick
	for i: int in 160:
		script_of(me).held.buttons = next if i % 2 == 0 else 0
		step(me.world)
		if not next_begun.is_empty():
			return next_begun[0] - began
	return 999


func test_a_slip_gets_out_of_any_recovery_but_attacks_link_only_on_a_hit() -> void:
	for slot: StringName in [Sim.SLOT_LIGHT, Sim.SLOT_HEAVY, Sim.SLOT_RANGED]:
		var data: MoveData = _move(slot)
		var missed: int = _joined_after(_facing_pair(24.0), InputRecord.button_for_slot(slot), InputRecord.MOBILITY, Vector2(0, 1))
		check(missed <= data.startup + data.active + 2, "%s missed: a slip after %d ticks" % [slot, missed])
	var heavy: MoveData = _move(Sim.SLOT_HEAVY)
	var after_miss: int = _joined_after(_facing_pair(24.0), InputRecord.HEAVY, InputRecord.RANGED, Vector2.ZERO)
	var after_hit: int = _joined_after(_facing_pair(2.0), InputRecord.HEAVY, InputRecord.RANGED, Vector2.ZERO)
	check(after_miss >= heavy.total_ticks(), "missed: the shot waits %d of %d" % [after_miss, heavy.total_ticks()])
	check(after_hit <= heavy.total_ticks() - 10, "landed: it chases them after %d" % after_hit)


func test_the_third_palm_starts_the_mill_turn_part_way_round() -> void:
	var pair: Array[Fighter] = _facing_pair(2.4)
	var me: Fighter = pair[0]
	var first_ticks: Array[int] = []
	for i: int in 90:
		var third: bool = me.current_slot == Sim.SLOT_LIGHT and me.string_step == 2
		_locked(pair, 1, InputRecord.HEAVY if third else InputRecord.LIGHT if i % 2 == 0 else 0)
		if me.current_slot == Sim.SLOT_HEAVY:
			first_ticks.append(me.current.t)
			break
	eq(first_ticks, [5] as Array[int], "five ticks of the turn are done")


func test_a_reed_leant_on_comes_in_from_the_side() -> void:
	for lean: float in [-1.0, 0.0, 1.0]:
		var pair: Array[Fighter] = _facing_pair(9.0)
		var w: SimWorld = pair[0].world
		var came: Array[Vector2] = []
		pair[1].hit_received.connect(func(hit: HitInfo, _r: HitInfo.Result) -> void: came.append(hit.direction))
		script_of(pair[0]).tap(InputRecord.RANGED)
		script_of(pair[0]).held.move = Vector2(0, lean)
		var widest: float = 0.0
		for i: int in 60:
			step(w)
			script_of(pair[0]).held.move = Vector2.ZERO if pair[0].current != null and pair[0].current.t >= 16 else Vector2(0, lean)
			var shot: Projectile = _shot(w)
			if shot != null and absf(shot.pos.z) > absf(widest):
				widest = shot.pos.z
		eq(came.size(), 1, "leant %s: it lands" % lean)
		if lean == 0.0:
			check(absf(widest) < 0.05, "straight, it flies straight")
			continue
		check(widest * lean > 1.5, "leant %s: out %.1f m to that side" % [lean, widest])
		if not came.is_empty():
			check(rad_to_deg(absf(came[0].angle_to(EAST))) > 40.0, "and arrives %.0f degrees off the front" % rad_to_deg(came[0].angle_to(EAST)))


func test_a_reed_finds_its_way_round_a_stone() -> void:
	var pair: Array[Fighter] = _facing_pair(9.0)
	Cover.spawn_raised(pair[0].world, Vector2(0.5, 0), 0.8, 2.0, 60.0, 6000, pair[1].slot)
	script_of(pair[0]).tap(InputRecord.RANGED)
	step(pair[0].world, 60)
	eq(pair[1].health, pair[1].max_health - _move(Sim.SLOT_RANGED).damage, "behind a stone is not out of its way")


func test_the_slip_goes_round_whoever_is_marked() -> void:
	var pair: Array[Fighter] = _facing_pair(4.0)
	var me: Fighter = pair[0]
	var from: Vector2 = me.pos2()
	script_of(me).held.move = Vector2(0, 1)
	script_of(me).tap(InputRecord.MOBILITY)
	step(me.world, 15)
	var off: Vector2 = me.pos2() - pair[1].pos2()
	near(off.length(), 4.0, 0.4, "no nearer and no further")
	check(rad_to_deg(absf(off.angle_to(from - pair[1].pos2()))) > 55.0, "well round to the side")
	# With nobody marked it is a straight dash.
	pair = _facing_pair(4.0)
	me = pair[0]
	script_of(me).held.squared = false
	script_of(me).held.move = Vector2(0, 1)
	script_of(me).tap(InputRecord.MOBILITY)
	step(me.world, 15)
	near(me.pos.x, -4.0, 0.2, "straight")
	near(me.pos.z, 5.0, 0.6, "five metres")


func test_with_the_stick_at_rest_the_dodge_goes_up() -> void:
	var pair: Array[Fighter] = _facing_pair(6.0)
	var me: Fighter = pair[0]
	var w: SimWorld = me.world
	script_of(me).tap(InputRecord.MOBILITY)
	step(w, 4)
	eq(me.current.data.id, &"air_updraft", "the other dodge")
	var highest: float = 0.0
	var attacked: bool = false
	var last_y: float = 0.0
	var sharpest: float = 0.0
	for i: int in 46:
		if i == 10:
			# Something to go under them.
			Projectile.launch(pair[1], ElementRegistry.get_element(&"earth").moves[Sim.SLOT_RANGED], Vector2(0, 0), -EAST)
		script_of(me).held.buttons = InputRecord.LIGHT if i % 2 == 0 else 0
		step(w)
		attacked = attacked or (me.pos.y > 0.3 and me.current_slot == Sim.SLOT_LIGHT)
		highest = maxf(highest, me.pos.y)
		sharpest = maxf(sharpest, absf(me.pos.y - last_y))
		last_y = me.pos.y
	check(highest > 3.0, "%.1f m up" % highest)
	check(sharpest < 0.6, "no jump in it: %.2f m in a tick" % sharpest)
	eq(me.health, me.max_health, "a rock goes under them")
	check(not attacked, "nothing is thrown from up there")
	step(w, 10)
	near(me.pos.y, 0.0, 0.001, "and down again")


func test_the_vane_shows_shots_past() -> void:
	for early: bool in [true, false]:
		var pair: Array[Fighter] = _facing_pair(9.0)
		var me: Fighter = pair[0]
		var w: SimWorld = me.world
		var shot: Projectile = Projectile.launch(pair[1], ElementRegistry.get_element(&"water").moves[Sim.SLOT_RANGED], Vector2(4, 0), -EAST)
		if early:
			script_of(me).held.buttons = InputRecord.GUARD
			step(w, 10)
		for i: int in 40:
			if shot.owner_slot == me.slot:
				break
			if shot.pos.x - me.pos.x < 1.6:
				script_of(me).held.buttons = InputRecord.GUARD
			step(w)
		eq(shot.owner_slot, me.slot, "it is theirs now")
		check(shot.alive, "and still flying")
		var turned: float = rad_to_deg(absf(shot.dir.angle_to(-EAST)))
		near(turned, 50.0 if early else 90.0, 1.0, "turned aside" if early else "turned a quarter circle")
		if not early:
			eq(me.health, me.max_health, "met just in time it costs nothing")


func test_met_just_in_time_a_blow_finds_nobody_there() -> void:
	var pair: Array[Fighter] = _facing_pair(1.6)
	var me: Fighter = pair[0]
	var them: Fighter = pair[1]
	var w: SimWorld = me.world
	var lands: int = 0
	script_of(them).tap(InputRecord.HEAVY)
	step(w, 2)
	var data: MoveData = ElementRegistry.get_element(&"water").moves[Sim.SLOT_LIGHT]
	var hit: HitInfo = HitInfo.from_move(data, them, me.pos2() - them.pos2())
	hit.breaks_guard = false
	script_of(me).held.buttons = InputRecord.GUARD
	step(w, 2)
	eq(me.receive_hit(hit), HitInfo.Result.PERFECT, "met")
	step(w, 1)
	eq(them.status, Fighter.Status.HITSTUN, "whoever threw it stumbles")
	var was: Vector2 = them.facing
	for i: int in 16:
		_locked(pair, 1, 0)
		lands += 1
	var off: Vector2 = me.pos2() - them.pos2()
	near(off.length(), 1.5, 0.35, "a step and a half off")
	check(off.normalized().dot(was) < -0.8, "at their back")
	check(them.status == Fighter.Status.HITSTUN, "with time to use it")


func _whirl(gap: float) -> Array[Fighter]:
	var pair: Array[Fighter] = _facing_pair(gap)
	pair[0].focus = Fighter.MAX_FOCUS
	script_of(pair[0]).tap(InputRecord.SIGNATURE)
	return pair


func test_tower_wind_lifts_carries_and_throws() -> void:
	var pair: Array[Fighter] = _whirl(5.0)
	var them: Fighter = pair[1]
	var w: SimWorld = them.world
	step(w, 75)
	check(them.pos.y > 1.2, "off the floor: %.1f m" % them.pos.y)
	eq(them.status, Fighter.Status.HITSTUN, "and helpless")
	var from: Vector2 = them.pos2() - pair[0].pos2()
	step(w, 10)
	check(absf(from.angle_to(them.pos2() - pair[0].pos2())) > 0.25, "going round")
	step(w, 40)
	eq(them.health, them.max_health - _move(Sim.SLOT_SIGNATURE).damage, "all of the damage")
	check(them.pos2().distance_to(pair[0].pos2()) > 4.0, "thrown out: %.1f m" % them.pos2().distance_to(pair[0].pos2()))
	step(w, 120)
	eq(them.status, Fighter.Status.FREE, "and up again in the end")
	near(them.pos.y, 0.0, 0.01, "on the floor")


func test_tower_wind_stops_with_the_galewright() -> void:
	var pair: Array[Fighter] = _whirl(4.0)
	var me: Fighter = pair[0]
	var them: Fighter = pair[1]
	step(me.world, 80)
	var left: float = them.health
	var hit: HitInfo = HitInfo.from_move(ElementRegistry.get_element(&"fire").moves[Sim.SLOT_LIGHT], null, EAST)
	me.receive_hit(hit)
	step(me.world, 90)
	eq(them.health, left, "nobody is thrown")
	eq(them.status, Fighter.Status.FREE, "they are let down")


func test_tower_wind_picks_up_loose_stone_and_leaves_rooted_stone() -> void:
	var pair: Array[Fighter] = _whirl(20.0)
	var w: SimWorld = pair[0].world
	var loose: Cover = Cover.spawn_raised(w, Vector2(-1, 0), 0.6, 1.2, 40.0, 6000, 1)
	var slab: Cover = Cover.spawn_raised(w, Vector2(-4, 3), 0.4, 1.8, 90.0, 6000, 1, Vector2(1, 0.3))
	step(w, 70)
	check(not loose.is_solid(), "the loose one is up")
	check(slab.is_solid(), "the slab stays")
	step(w, 36)
	var thrown: Projectile = _shot(w)
	check(thrown != null and thrown.hit.move_id == &"air_whirled_stone", "and flies off at the end")
