extends TestCase
## The Emberwright: only goes forward, a clean hit buys the next move, and a
## miss costs the whole recovery.

const EAST := Vector2(1, 0)


func _facing_pair(gap: float, them: StringName = &"earth") -> Array[Fighter]:
	var w: SimWorld = make_world()
	var me: Fighter = add_fighter(w, &"fire", Vector2(-4, 0), -1, EAST)
	var other: Fighter = add_fighter(w, them, Vector2(-4 + gap, 0), -1, -EAST)
	script_of(me).held.aim = EAST
	script_of(other).held.aim = -EAST
	return [me, other]


func _move(slot: StringName) -> MoveData:
	return ElementRegistry.get_element(&"fire").moves[slot]


## Ticks from the press of `first` until `next`, tapped over and over with
## the stick at `stick`, has begun.
func _joined_after(pair: Array[Fighter], first: int, next: int, stick: Vector2 = Vector2.ZERO) -> int:
	var me: Fighter = pair[0]
	script_of(me).tap(first)
	step(me.world, 2)
	script_of(me).held.move = stick
	var began: int = me.world.tick - me.current.t
	var next_begun: Array[int] = []
	me.world.combat_event.connect(func(e: CombatEvent) -> void:
		if e.type == CombatEvent.Type.MOVE_STARTED and e.source == me.slot:
			next_begun.append(me.world.tick))
	for i: int in 160:
		script_of(me).held.buttons = next if i % 2 == 0 else 0
		step(me.world)
		if not next_begun.is_empty():
			return next_begun[0] - began
	return 999


func test_the_combo_drives_them_back_across_the_floor() -> void:
	var pair: Array[Fighter] = _facing_pair(6.5)
	var me: Fighter = pair[0]
	var them: Fighter = pair[1]
	var from: Vector2 = me.pos2()
	for i: int in 80:
		script_of(me).held.buttons = InputRecord.LIGHT if i % 2 == 0 else 0
		step(me.world)
	check(me.pos2().x - from.x > 2.4, "three strikes carry them %.1f m" % (me.pos2().x - from.x))
	check(them.health < them.max_health, "and reach somebody 6.5 m off")
	check(absf(me.pos2().y) < 0.1, "in a straight line")


func test_nothing_in_the_kit_goes_backwards() -> void:
	for slot: StringName in [Sim.SLOT_LIGHT, Sim.SLOT_HEAVY, Sim.SLOT_RANGED]:
		var pair: Array[Fighter] = _facing_pair(12.0)
		var me: Fighter = pair[0]
		script_of(me).held.move = -EAST
		var least: float = 0.0
		script_of(me).tap(InputRecord.button_for_slot(slot))
		step(me.world, 2)
		var at: float = me.pos2().x
		while me.status == Fighter.Status.MOVE:
			step(me.world)
			if me.status == Fighter.Status.MOVE:
				least = minf(least, me.pos2().x - at)
		check(least > -0.12, "%s: pulled %.2f m back with the stick held away" % [slot, least])


func test_only_a_clean_hit_links() -> void:
	var punch: MoveData = _move(Sim.SLOT_LIGHT)
	var whole: int = punch.total_ticks()
	var hit: int = _joined_after(_facing_pair(2.5), InputRecord.LIGHT, InputRecord.LIGHT)
	var miss: int = _joined_after(_facing_pair(13.0), InputRecord.LIGHT, InputRecord.LIGHT)
	check(hit <= punch.startup + punch.active + 4 + punch.hit_pause + 1, "a landed punch leads on after %d ticks" % hit)
	check(miss >= whole, "a miss plays out: %d of %d" % [miss, whole])
	var pair: Array[Fighter] = _facing_pair(2.5)
	script_of(pair[1]).held.buttons = InputRecord.GUARD
	step(pair[0].world, 20)
	var blocked: int = _joined_after(pair, InputRecord.LIGHT, InputRecord.LIGHT)
	check(blocked >= whole, "and so does one that met a guard: %d of %d" % [blocked, whole])


func test_a_jump_cuts_a_landed_blow_short_only_towards_them() -> void:
	var on: int = _joined_after(_facing_pair(2.5), InputRecord.LIGHT, InputRecord.MOBILITY, EAST)
	var back: int = _joined_after(_facing_pair(2.5), InputRecord.LIGHT, InputRecord.MOBILITY, -EAST)
	var whole: int = _move(Sim.SLOT_LIGHT).total_ticks()
	check(on < whole - 3, "forward after %d ticks" % on)
	check(back >= whole, "away only when it is over: %d" % back)


func test_the_kick_at_the_end_of_the_combo_opens_the_kiln_door() -> void:
	var pair: Array[Fighter] = _facing_pair(2.5)
	var me: Fighter = pair[0]
	script_of(me).held.buttons = InputRecord.LIGHT
	for i: int in 90:
		step(me.world)
		if me.string_step == 2 and me.clean:
			break
	eq(me.string_step, 2, "the third blow landed")
	check(me.current.leads_to(Sim.SLOT_HEAVY), "the heavy may follow it")
	script_of(me).held.buttons = InputRecord.HEAVY
	step(me.world, 16)
	eq(me.current_slot, Sim.SLOT_HEAVY, "and does, at once")


func test_flue_jump_kicks_on_a_second_press_and_leads_into_a_punch() -> void:
	var jump: MoveData = _move(Sim.SLOT_MOBILITY)
	var pair: Array[Fighter] = _facing_pair(6.5)
	var me: Fighter = pair[0]
	var them: Fighter = pair[1]
	script_of(me).held.move = EAST
	script_of(me).tap(InputRecord.MOBILITY)
	step(me.world, 6)
	script_of(me).tap(InputRecord.LIGHT)
	step(me.world, 3)
	eq(me.current_slot, Sim.SLOT_MOBILITY, "the press is the kick, not a punch")
	for i: int in 30:
		step(me.world)
		if them.health < them.max_health:
			break
	near(them.max_health - them.health, jump.damage, 0.01, "the kick lands")
	check(them.fallen, "and takes them off their feet")
	script_of(me).tap(InputRecord.LIGHT)
	for i: int in 25:
		step(me.world)
		if me.current_slot == Sim.SLOT_LIGHT:
			break
	eq(me.current_slot, Sim.SLOT_LIGHT, "the first punch follows")


func test_flue_jump_without_the_kick_hurts_nobody() -> void:
	var pair: Array[Fighter] = _facing_pair(6.5)
	script_of(pair[0]).held.move = EAST
	script_of(pair[0]).tap(InputRecord.MOBILITY)
	step(pair[0].world, 40)
	eq(pair[1].health, pair[1].max_health, "it is only a dodge")


func test_flue_jump_passes_over_burning_ground() -> void:
	var w: SimWorld = make_world()
	var other: Fighter = add_fighter(w, &"fire", Vector2(9, 0))
	var me: Fighter = add_fighter(w, &"fire", Vector2(-4, 0), -1, EAST)
	for x: float in [-1.5, 0.5]:
		w.ground.pour(other, Vector2(x, 0))
	script_of(me).held.move = EAST
	script_of(me).tap(InputRecord.MOBILITY)
	step(w, 19)
	eq(me.health, me.max_health, "over both fires unhurt")


func test_the_last_dart_bursts_beside_them() -> void:
	var w: SimWorld = make_world()
	var me: Fighter = add_fighter(w, &"fire", Vector2(-4, 0), -1, EAST)
	var hit: Fighter = add_fighter(w, &"earth", Vector2(2, 0), -1, -EAST)
	var near_by: Fighter = add_fighter(w, &"earth", Vector2(1.6, 0.85), -1, -EAST)
	script_of(me).held.aim = EAST
	script_of(me).tap(InputRecord.RANGED)
	step(w, 70)
	check(hit.max_health - hit.health >= 18.0, "whoever is in the way takes the volley")
	near(near_by.max_health - near_by.health, 6.0, 0.01, "whoever stands beside them takes the burst")


func test_backdraft_answers_a_perfect_guard() -> void:
	var pair: Array[Fighter] = _facing_pair(1.6, &"fire")
	var me: Fighter = pair[0]
	var them: Fighter = pair[1]
	script_of(them).tap(InputRecord.LIGHT)
	step(me.world, 7)
	script_of(me).held.buttons = InputRecord.GUARD
	step(me.world, 12)
	eq(me.health, me.max_health, "nothing gets through")
	near(them.max_health - them.health, _move(Sim.SLOT_GUARD).damage, 0.01, "and the fan of heat burns whoever struck")


func test_firing_day_leaps_and_burns_a_cone() -> void:
	var day: MoveData = _move(Sim.SLOT_SIGNATURE)
	var w: SimWorld = make_world()
	var me: Fighter = add_fighter(w, &"fire", Vector2(-6, 0), -1, EAST)
	var far: Fighter = add_fighter(w, &"earth", Vector2(4.0, 1.5), -1, -EAST)
	var beside: Fighter = add_fighter(w, &"earth", Vector2(-2.5, 5.0), -1, -EAST)
	script_of(me).held.aim = EAST
	me.focus = Fighter.MAX_FOCUS
	script_of(me).tap(InputRecord.SIGNATURE)
	step(w, day.startup + 1)
	near(me.pos2().x, -3.0, 0.35, "it carries them three metres")
	eq(far.health, far.max_health, "the flame has further to go")
	step(w, day.active + 12)
	near(far.max_health - far.health, day.damage, 0.01, "it reaches seven metres out")
	eq(beside.health, beside.max_health, "nobody outside the cone")
	check(w.ground.of_kind(Ground.Kind.FIRE).size() >= 2, "and the ground burns behind it")
