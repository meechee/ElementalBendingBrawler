extends TestCase
## Every attack button is an elemental attack, for every trade: the element
## is the hitbox, never a bare limb. Damage climbs light, heavy, special,
## signature, so the click attacks are always the weaker ones.

const ATTACK_BUTTONS: Dictionary[StringName, int] = {
	&"light": InputRecord.LIGHT,
	&"heavy": InputRecord.HEAVY,
	&"ranged": InputRecord.RANGED,
	&"signature": InputRecord.SIGNATURE,
	&"mobility": InputRecord.MOBILITY,
}

var _cues: Array[StringName] = []
var _cue_data: Array[Dictionary] = []


func _move(id: StringName, slot: StringName) -> MoveData:
	return ElementRegistry.get_element(id).moves[slot]


## What one press of the special deals when everything lands.
func _special_total(id: StringName) -> float:
	var m: MoveData = _move(id, Sim.SLOT_RANGED)
	return m.damage * maxi(1, int(m.params.get("count", 1)))


func _listen(w: SimWorld) -> void:
	_cues.clear()
	_cue_data.clear()
	w.cue.connect(func(n: StringName, _p: Vector3, _e: StringName, d: Dictionary) -> void:
		_cues.append(n)
		_cue_data.append(d))


## An attacker of `id` at the centre facing a water target `metres` ahead.
func _pair(id: StringName, metres: float) -> Array:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, id, Vector2.ZERO)
	var b: Fighter = add_fighter(w, &"water", Vector2(0, -metres), -1, Vector2(0, 1))
	script_of(a).held.aim = Vector2(0, -1)
	return [w, a, b]


func test_light_and_heavy_belong_to_the_trade() -> void:
	var names: Array[String] = []
	for id: StringName in ElementRegistry.ids():
		for slot: StringName in [Sim.SLOT_LIGHT, Sim.SLOT_HEAVY]:
			var m: MoveData = _move(id, slot)
			check(String(m.id).begins_with(String(id) + "_"), "%s %s is the shared default (%s)" % [id, slot, m.id])
			check(m.effect != null, "%s %s has no drawn element" % [id, slot])
			check(not names.has(m.display_name), "%s is used twice" % m.display_name)
			names.append(m.display_name)
	eq(names.size(), 8, "eight click attacks")


func test_damage_climbs_light_heavy_special_signature() -> void:
	for id: StringName in ElementRegistry.ids():
		var light: float = _move(id, Sim.SLOT_LIGHT).damage
		var heavy: float = _move(id, Sim.SLOT_HEAVY).damage
		var special: float = _special_total(id)
		var signature: float = _move(id, Sim.SLOT_SIGNATURE).damage
		check(light > 0.0 and light < heavy, "%s light %s is below heavy %s" % [id, light, heavy])
		check(heavy < special, "%s heavy %s is below the special %s" % [id, heavy, special])
		check(light * 3.0 < special, "%s full light string %s is below one special %s" % [id, light * 3.0, special])
		check(special < signature, "%s special %s is below the signature %s" % [id, special, signature])


func test_damage_is_what_the_bot_duels_settled_on() -> void:
	# The bible's numbers, but for air's special: 16 there.
	var want: Dictionary[StringName, Array] = {
		&"earth": [4.0, 14.0, 22.0], &"water": [4.0, 15.0, 21.0],
		&"air": [3.0, 10.0, 12.0], &"fire": [5.0, 16.0, 24.0],
	}
	for id: StringName in want:
		eq(_move(id, Sim.SLOT_LIGHT).damage, want[id][0], "%s light" % id)
		eq(_move(id, Sim.SLOT_HEAVY).damage, want[id][1], "%s heavy" % id)
		eq(_special_total(id), want[id][2], "%s special" % id)


func test_breath_costs() -> void:
	for id: StringName in ElementRegistry.ids():
		eq(_move(id, Sim.SLOT_LIGHT).breath_cost, 0.0, "%s light is free" % id)
		eq(_move(id, Sim.SLOT_HEAVY).breath_cost, 15.0, "%s heavy" % id)
		eq(_move(id, Sim.SLOT_RANGED).breath_cost, 30.0, "%s special" % id)
		eq(_move(id, Sim.SLOT_MOBILITY).breath_cost, 20.0, "%s mobility" % id)


func test_every_button_shows_something_for_every_trade() -> void:
	for id: StringName in ElementRegistry.ids():
		for slot: StringName in ATTACK_BUTTONS:
			var p: Array = _pair(id, 12.0)
			var w: SimWorld = p[0]
			var a: Fighter = p[1]
			a.focus = Fighter.MAX_FOCUS
			_listen(w)
			script_of(a).tap(ATTACK_BUTTONS[slot])
			step(w, 60)
			var seen: bool = false
			for c: StringName in [&"swing", &"launch", &"stomp", &"dash", &"rock_raised", &"column_rises", &"cone", &"tower_rises", &"updraft"]:
				seen = seen or _cues.has(c)
			check(seen, "%s %s drew nothing (cues: %s)" % [id, slot, _cues])
			eq(events_of(w, CombatEvent.Type.MOVE_STARTED).size(), 1, "%s %s started" % [id, slot])
			w.free()


func test_light_lands_at_its_own_reach() -> void:
	# Just inside each trade's reach, and well outside it.
	var inside: Dictionary[StringName, float] = {&"earth": 2.4, &"water": 3.4, &"air": 1.9, &"fire": 1.9}
	for id: StringName in inside:
		var light: MoveData = _move(id, Sim.SLOT_LIGHT)
		var p: Array = _pair(id, inside[id])
		script_of(p[1]).tap(InputRecord.LIGHT)
		step(p[0], 45)
		eq((p[2] as Fighter).health, Fighter.MAX_HEALTH - light.damage, "%s light at %s m" % [id, inside[id]])
		(p[0] as SimWorld).free()
		var far: float = light.reach + float(light.params.get("carries", 0.0)) + 1.5
		p = _pair(id, far)
		script_of(p[1]).tap(InputRecord.LIGHT)
		step(p[0], 60)
		eq((p[2] as Fighter).health, Fighter.MAX_HEALTH, "%s light does not reach %s m" % [id, far])
		(p[0] as SimWorld).free()


func test_earth_light_is_a_thrown_cobble() -> void:
	var p: Array = _pair(&"earth", 2.2)
	var w: SimWorld = p[0]
	_listen(w)
	script_of(p[1]).tap(InputRecord.LIGHT)
	step(w, 11)
	check(_cues.has(&"launch"), "a cobble is thrown")
	eq((p[2] as Fighter).health, Fighter.MAX_HEALTH, "nothing lands before the cobble arrives")
	step(w, 30)
	check(_cues.has(&"impact"), "and it strikes")


func test_earth_heavy_launches_and_leaves_a_slab() -> void:
	var p: Array = _pair(&"earth", 2.0)
	var w: SimWorld = p[0]
	var a: Fighter = p[1]
	var b: Fighter = p[2]
	var heavy: MoveData = _move(&"earth", Sim.SLOT_HEAVY)
	script_of(a).tap(InputRecord.HEAVY)
	var peak: float = 0.0
	for i: int in 70:
		step(w)
		peak = maxf(peak, b.pos.y)
	eq(b.health, Fighter.MAX_HEALTH - heavy.damage, "the slab hit")
	check(peak > 0.3, "and threw the target up, peak %f" % peak)
	var slabs: Array[Cover] = []
	for c: Cover in w.covers():
		if c.kind == Cover.Kind.RAISED:
			slabs.append(c)
	eq(slabs.size(), 1, "one slab stands")
	if slabs.size() == 1:
		near(slabs[0].obstacle.center.distance_to(Vector2(0, -2.0)), 0.0, 0.01, "two metres ahead")
		check(slabs[0].is_solid(), "solid cover")
		check(not w.collision.segment_clear(Vector2.ZERO, Vector2(0, -4), 0.5), "it blocks a low line")
		check(b.pos2().distance_to(slabs[0].obstacle.center) >= slabs[0].obstacle.radius, "the target is not left inside it")
		step(w, w.ground.rules.stone_ticks)
		check(not slabs[0].is_solid(), "it crumbles when its time is up")
	eq(a.health, Fighter.MAX_HEALTH, "the Stonewright is unhurt")


func test_earth_heavy_misses_someone_far_from_the_slab() -> void:
	# The slab is the hitbox, not the Stonewright: beyond it and behind the
	# fighter are both safe.
	for metres: float in [-1.5, 4.2]:
		var p: Array = _pair(&"earth", metres)
		script_of(p[1]).tap(InputRecord.HEAVY)
		step(p[0], 70)
		eq((p[2] as Fighter).health, Fighter.MAX_HEALTH, "no hit at %s m" % metres)
		(p[0] as SimWorld).free()


func test_water_heavy_rolls_eight_metres() -> void:
	var heavy: MoveData = _move(&"water", Sim.SLOT_HEAVY)
	var p: Array = _pair(&"water", 5.0)
	script_of(p[1]).tap(InputRecord.HEAVY)
	step(p[0], 80)
	var b: Fighter = p[2]
	eq(b.health, Fighter.MAX_HEALTH - heavy.damage, "the wave reaches five metres")
	check(b.pos2().y < -9.0, "and carries the target back, to %s" % b.pos2())
	(p[0] as SimWorld).free()
	p = _pair(&"water", 10.2)
	script_of(p[1]).tap(InputRecord.HEAVY)
	step(p[0], 120)
	eq((p[2] as Fighter).health, Fighter.MAX_HEALTH, "it dies out before ten metres")


func test_air_light_steps_around_the_target() -> void:
	var p: Array = _pair(&"air", 1.6)
	var w: SimWorld = p[0]
	var a: Fighter = p[1]
	var b: Fighter = p[2]
	# Pin the target so only the attacker's own step is measured.
	var before: Vector2 = a.pos2() - b.pos2()
	script_of(a).held.squared = true
	script_of(a).tap(InputRecord.LIGHT)
	for i: int in 11:
		script_of(a).held.aim = (b.pos2() - a.pos2()).normalized()
		step(w)
	var after: Vector2 = a.pos2() - b.pos2()
	eq(b.health, Fighter.MAX_HEALTH - 3.0, "the puff landed")
	near(absf(rad_to_deg(before.angle_to(after))), 30.0, 6.0, "stepped thirty degrees around")
	check(a.facing.dot((b.pos2() - a.pos2()).normalized()) > 0.98, "and still faces the target")


func test_air_heavy_hits_all_round() -> void:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"air", Vector2.ZERO)
	var front: Fighter = add_fighter(w, &"water", Vector2(0, -2.6))
	var back: Fighter = add_fighter(w, &"water", Vector2(0, 2.6))
	var side: Fighter = add_fighter(w, &"water", Vector2(2.6, 0))
	var far: Fighter = add_fighter(w, &"water", Vector2(-4.6, 0))
	script_of(a).tap(InputRecord.HEAVY)
	step(w, 60)
	for f: Fighter in [front, back, side]:
		eq(f.health, Fighter.MAX_HEALTH - 10.0, "ring hit fighter %d" % f.slot)
		check(f.pos2().length() > 3.2, "and pushed fighter %d out to %s" % [f.slot, f.pos2().length()])
	eq(far.health, Fighter.MAX_HEALTH, "outside the ring")


func test_fire_heavy_is_a_wide_crescent_that_lingers() -> void:
	var heavy: MoveData = _move(&"fire", Sim.SLOT_HEAVY)
	eq(heavy.active, 15, "three drawings")
	# Off to the side, inside the crescent's arc.
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"fire", Vector2.ZERO)
	var wide: Fighter = add_fighter(w, &"water", Vector2(2.0, -2.2))
	var behind: Fighter = add_fighter(w, &"water", Vector2(0, 2.0))
	script_of(a).held.aim = Vector2(0, -1)
	script_of(a).tap(InputRecord.HEAVY)
	step(w, 70)
	eq(wide.health, Fighter.MAX_HEALTH - heavy.damage, "caught at the edge of the crescent")
	eq(behind.health, Fighter.MAX_HEALTH, "not behind")
	w.free()
	# Someone who walks into it late is still burned: the flame hangs.
	w = make_world()
	a = add_fighter(w, &"fire", Vector2.ZERO)
	var late: Fighter = add_fighter(w, &"water", Vector2(0, -4.9), -1, Vector2(0, 1))
	script_of(a).held.aim = Vector2(0, -1)
	script_of(a).tap(InputRecord.HEAVY)
	step(w, heavy.startup + 4)
	eq(late.health, Fighter.MAX_HEALTH, "out of reach when the kick lands")
	late.set_pos2(Vector2(0, -3.4))
	step(w, 6)
	eq(late.health, Fighter.MAX_HEALTH - heavy.damage, "burned by the hanging flame")


func test_swing_cue_carries_the_move() -> void:
	var p: Array = _pair(&"fire", 6.0)
	_listen(p[0])
	script_of(p[1]).tap(InputRecord.LIGHT)
	step(p[0], 30)
	var at: int = _cues.find(&"swing")
	check(at >= 0, "a swing cue fires even on a miss")
	if at >= 0:
		eq((_cue_data[at]["data"] as MoveData).id, &"fire_bellows_combo", "it names the move")
		check((_cue_data[at]["facing"] as Vector2).distance_to(Vector2(0, -1)) < 0.01, "and where it points")


func test_signature_needs_full_focus() -> void:
	for id: StringName in ElementRegistry.ids():
		var p: Array = _pair(id, 2.5)
		var w: SimWorld = p[0]
		var a: Fighter = p[1]
		var b: Fighter = p[2]
		var signature: MoveData = _move(id, Sim.SLOT_SIGNATURE)
		_listen(w)
		script_of(a).tap(InputRecord.SIGNATURE)
		step(w, 60)
		eq(b.health, Fighter.MAX_HEALTH, "%s: nothing without focus" % id)
		eq(_cues.count(&"no_focus"), 1, "%s: the empty press shows one fizzle, though it is tried for several ticks" % id)
		a.focus = Fighter.MAX_FOCUS
		script_of(a).tap(InputRecord.SIGNATURE)
		step(w, signature.startup + signature.active + 4)
		eq(b.health, Fighter.MAX_HEALTH - signature.damage, "%s: the burst lands with full focus" % id)
		check(a.focus <= Fighter.MAX_FOCUS * 0.5, "%s: and spends the focus (left %s)" % [id, a.focus])
		w.free()
