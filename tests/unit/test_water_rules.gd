extends TestCase
## The Tidewright: never comes to a stop, takes hold of what is near and
## gives back what is thrown.

const EAST := Vector2(1, 0)


func _facing_pair(gap: float, them: StringName = &"earth") -> Array[Fighter]:
	var w: SimWorld = make_world()
	var me: Fighter = add_fighter(w, &"water", Vector2(-2, 0), -1, EAST)
	var other: Fighter = add_fighter(w, them, Vector2(-2 + gap, 0), -1, -EAST)
	script_of(me).held.aim = EAST
	script_of(other).held.aim = -EAST
	return [me, other]


## Ticks from the press of `first` until `next` has begun.
func _joined_after(first: int, next: int, gap: float) -> int:
	var pair: Array[Fighter] = _facing_pair(gap)
	var me: Fighter = pair[0]
	script_of(me).tap(first)
	step(me.world, 2)
	var before: MoveBehaviour = me.current
	for i: int in 120:
		script_of(me).held.buttons = next if i % 2 == 0 else 0
		step(me.world)
		if me.current != before and me.current != null:
			return i + 2
	return 999


func test_a_different_move_joins_on_hit_or_miss() -> void:
	var wave_after_lash: int = _joined_after(InputRecord.LIGHT, InputRecord.HEAVY, 14.0)
	var lash_after_wave: int = _joined_after(InputRecord.HEAVY, InputRecord.LIGHT, 14.0)
	var lash: MoveData = ElementRegistry.get_element(&"water").moves[Sim.SLOT_LIGHT]
	var wave: MoveData = ElementRegistry.get_element(&"water").moves[Sim.SLOT_HEAVY]
	check(wave_after_lash <= lash.startup + lash.active + 4, "a wave follows a lash that hit nobody after %d ticks" % wave_after_lash)
	check(lash_after_wave <= wave.startup + wave.active + 4, "a lash follows the wave, which no other trade can do: %d ticks" % lash_after_wave)
	var again: int = _joined_after(InputRecord.HEAVY, InputRecord.HEAVY, 14.0)
	check(again >= wave.startup + wave.active + wave.recovery, "but the same move waits its turn: %d ticks" % again)


func test_the_third_lash_draws_them_in() -> void:
	var pair: Array[Fighter] = _facing_pair(4.0)
	var me: Fighter = pair[0]
	var them: Fighter = pair[1]
	for i: int in 3:
		script_of(me).tap(InputRecord.LIGHT)
		step(me.world, 14)
	var before: float = them.pos2().distance_to(me.pos2())
	step(me.world, 40)
	var after: float = them.pos2().distance_to(me.pos2())
	near(them.max_health - them.health, 15.0, 0.01, "all three land for 4, 5 and 6")
	check(after < before - 0.8, "they end %.1f m away, from %.1f" % [after, before])
	check(after >= 1.0, "and not on top of each other")


func test_three_discs_slow_whoever_takes_them_all() -> void:
	var pair: Array[Fighter] = _facing_pair(5.0)
	script_of(pair[0]).tap(InputRecord.RANGED)
	var pace: float = pair[1].walk_speed()
	step(pair[0].world, 60)
	near(pair[1].max_health - pair[1].health, 21.0, 0.01, "three discs of 7")
	check(pair[1].slow_ticks > 0, "the last one slows them")
	near(pair[1].walk_speed(), pace * Fighter.SLOWED, 0.01, "to seven tenths")
	step(pair[0].world, 80)
	near(pair[1].walk_speed(), pace, 0.01, "and it wears off")


func test_a_perfect_guard_sends_a_shot_back() -> void:
	var pair: Array[Fighter] = _facing_pair(6.0)
	var me: Fighter = pair[0]
	var them: Fighter = pair[1]
	script_of(them).tap(InputRecord.LIGHT)
	var sent_back: bool = false
	for i: int in 70:
		var near_me: bool = false
		for e: SimEntity in me.world.entities:
			if e is Projectile and (e as Projectile).owner_slot == them.slot and (e as Projectile).pos.distance_to(me.chest()) < 2.4:
				near_me = true
		script_of(me).held.buttons = InputRecord.GUARD if near_me else 0
		step(me.world)
		for e: SimEntity in me.world.entities:
			if e is Projectile and (e as Projectile).owner_slot == me.slot:
				sent_back = true
	check(sent_back, "the cobble belongs to the Tidewright now")
	eq(me.health, me.max_health, "and it never hurt them")
	check(them.health < them.max_health, "but it hurt whoever threw it")


func test_a_perfect_guard_leads_a_close_blow_past() -> void:
	var pair: Array[Fighter] = _facing_pair(1.8, &"fire")
	var me: Fighter = pair[0]
	var them: Fighter = pair[1]
	var light: MoveData = ElementRegistry.get_element(&"fire").moves[Sim.SLOT_LIGHT]
	script_of(them).tap(InputRecord.LIGHT)
	step(me.world, light.startup - 2)
	script_of(me).held.buttons = InputRecord.GUARD
	step(me.world, 40)
	eq(me.health, me.max_health, "the blow does nothing")
	check(them.pos2().x < me.pos2().x - 0.5, "they are %.1f m behind the Tidewright" % (me.pos2().x - them.pos2().x))
	check(them.facing.x < 0.0, "still looking the way they were going")


func test_the_glide_bends_with_the_stick() -> void:
	var ends: Array[Vector2] = []
	for bend: float in [0.0, 1.0]:
		var pair: Array[Fighter] = _facing_pair(20.0)
		var me: Fighter = pair[0]
		script_of(me).held.move = EAST
		script_of(me).tap(InputRecord.MOBILITY)
		step(me.world, 4)
		script_of(me).held.move = EAST.rotated(PI * 0.5 * bend)
		step(me.world, 14)
		ends.append(me.pos2())
	check(ends[1].y > ends[0].y + 0.5, "it curves %.1f m to the side" % (ends[1].y - ends[0].y))
	check(ends[1].x > -1.0, "without stopping")


func test_high_water_falls_down_a_lane() -> void:
	var w: SimWorld = make_world()
	var me: Fighter = add_fighter(w, &"water", Vector2(-9, 0), -1, EAST)
	var near_one: Fighter = add_fighter(w, &"earth", Vector2(-6, 0.8), -1, -EAST)
	var far_one: Fighter = add_fighter(w, &"earth", Vector2(1, 0), -1, -EAST)
	var beside: Fighter = add_fighter(w, &"earth", Vector2(-4, 4.5), -1, -EAST)
	for f: Fighter in w.fighters:
		script_of(f).held.aim = f.facing
	script_of(near_one).held.buttons = InputRecord.GUARD
	me.focus = Fighter.MAX_FOCUS
	script_of(me).tap(InputRecord.SIGNATURE)
	var struck: Dictionary[int, int] = {}
	for i: int in 110:
		step(w)
		for f: Fighter in [near_one, far_one, beside]:
			if f.health < f.max_health and not struck.has(f.slot):
				struck[f.slot] = i
	check(struck.has(near_one.slot) and struck.has(far_one.slot), "everybody in the lane is hit, guard or no guard")
	check(not struck.has(beside.slot), "whoever stands beside it is not")
	check(struck.get(near_one.slot, 0) < struck.get(far_one.slot, 0), "the near one first")
	check(w.ground.marks.size() > 0, "and water stays where it fell")


func test_high_water_lands_once() -> void:
	# It lies in the lane for a while after it has come down. Every one of
	# those ticks used to count as landing again, and took any stone apart.
	var w: SimWorld = make_world()
	var me: Fighter = add_fighter(w, &"water", Vector2(-9, 0), -1, EAST)
	script_of(me).held.aim = EAST
	var stone: Cover = Cover.spawn_raised(w, Vector2(-3, 0), 0.6, 1.5, 100.0, 9000, -1)
	var landed: Array[int] = [0]
	w.cue.connect(func(cue: StringName, _at: Vector3, _by: StringName, _info: Dictionary) -> void: landed[0] += int(cue == &"column_lands"))
	me.focus = Fighter.MAX_FOCUS
	script_of(me).tap(InputRecord.SIGNATURE)
	step(w, 130)
	eq(landed[0], 1, "it lands once")
	check(is_instance_valid(stone) and stone.is_solid(), "a sound stone stands after one blow of it")
	near(stone.durability, 100.0 - me.element.moves[&"signature"].damage, 0.01, "having taken that blow")


func test_a_disc_glances_off_a_stone_once() -> void:
	var w: SimWorld = make_world()
	var me: Fighter = add_fighter(w, &"water", Vector2.ZERO, -1, EAST)
	script_of(me).held.aim = EAST
	var glanced: Array[int] = [0]
	w.cue.connect(func(cue: StringName, _at: Vector3, _e: StringName, _d: Dictionary) -> void: glanced[0] += int(cue == &"skip"))
	w.collision.add_circle(Vector2(5, 0.5), 0.9, 2.0)
	script_of(me).tap(InputRecord.RANGED)
	step(w, 60)
	check(glanced[0] >= 1 and glanced[0] <= 3, "each disc skips off it at most once, %d did" % glanced[0])
