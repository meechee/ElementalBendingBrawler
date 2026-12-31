extends TestCase
## "The fight changes the arena": the marks attacks leave on the floor, what
## they do to fighters, and how they react with each other.

const FAR := Vector2(0, -12)


func _rules() -> GroundRules:
	return Ground.RULES


func _mark(w: SimWorld, kind: Ground.Kind, at: Vector2, owner: int = -1) -> Ground.Mark:
	var r: GroundRules = w.ground.rules
	w.ground._add(kind, at, [r.wet_radius, r.fire_radius, r.steam_radius][kind],
		[r.wet_ticks, r.fire_ticks, r.steam_ticks][kind], owner)
	return w.ground.marks[-1]


func _count(w: SimWorld, kind: Ground.Kind) -> int:
	return w.ground.of_kind(kind).size()


func _use(w: SimWorld, f: Fighter, button: int, ticks: int = 75) -> void:
	f.breath = Fighter.MAX_BREATH
	script_of(f).tap(button)
	step(w, ticks)


func _count_cues(w: SimWorld, wanted: StringName) -> Array[int]:
	var n: Array[int] = [0]
	w.cue.connect(func(cue_name: StringName, _p: Vector3, _e: StringName, _d: Dictionary) -> void:
		if cue_name == wanted:
			n[0] += 1)
	return n


# --- The data -------------------------------------------------------------------

func test_the_rules_file_is_sound() -> void:
	eq(_rules().problems(), PackedStringArray(), "problems in rules.tres")
	check(not _rules().touches.is_empty(), "attacks touch the floor")
	for key: StringName in _rules().touches:
		var parts: PackedStringArray = String(key).split("/")
		var element: ElementDef = ElementRegistry.get_element(StringName(parts[0]))
		check(element != null, "%s names an element" % key)
		check(StringName(parts[1]) in Sim.SLOTS, "%s names a button" % key)


func test_every_trade_can_change_the_floor() -> void:
	for id: StringName in ElementRegistry.ids():
		var found := false
		for key: StringName in _rules().touches:
			found = found or String(key).begins_with(String(id) + "/")
		check(found, "%s touches the floor" % id)


# --- What attacks leave ----------------------------------------------------------

func test_the_water_wave_leaves_one_wet_patch_where_it_stops() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"water", Vector2.ZERO)
	_use(w, f, InputRecord.HEAVY)
	eq(w.ground.marks.size(), 1, "one mark")
	var m: Ground.Mark = w.ground.marks[0]
	eq(m.kind, Ground.Kind.WET, "wet")
	eq(m.owner, 0, "owned")
	eq(m.radius, _rules().wet_radius, "size")
	check(m.at.y < -4.0, "at the far end of the wave, not at the feet: %s" % m.at)
	step(w, _rules().wet_ticks)
	eq(w.ground.marks.size(), 0, "and it dries")


func test_a_water_dash_wets_the_place_it_left() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"water", Vector2.ZERO)
	_use(w, f, InputRecord.MOBILITY, 30)
	eq(_count(w, Ground.Kind.WET), 1, "one patch")
	near(w.ground.marks[0].at.length(), 0.0, 0.2, "where the dash began")
	var g: Fighter = add_fighter(w, &"fire", Vector2(8, 0))
	_use(w, g, InputRecord.MOBILITY, 30)
	eq(w.ground.marks.size(), 1, "other dashes leave nothing")


func test_the_fire_heavy_leaves_burning_ground() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"fire", Vector2.ZERO)
	_use(w, f, InputRecord.HEAVY)
	eq(_count(w, Ground.Kind.FIRE), 1, "one fire")
	near(w.ground.marks[0].at.distance_to(f.pos2() + Vector2(0, -1.6)), 0.0, 0.5, "in front of where the kick took them")


func test_a_water_special_leaves_one_wet_patch_where_the_last_disc_lands() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"water", Vector2(0, 8))
	add_fighter(w, &"earth", Vector2(0, -2))
	var splashes: Array[int] = _count_cues(w, &"splash")
	_use(w, f, InputRecord.RANGED, 90)
	eq(splashes[0], 1, "one patch for three discs")
	eq(_count(w, Ground.Kind.WET), 1, "one patch")


func test_other_attacks_leave_no_mark() -> void:
	for id: StringName in ElementRegistry.ids():
		for button: int in [InputRecord.LIGHT, InputRecord.RANGED]:
			if id == &"water" and button == InputRecord.RANGED:
				continue
			var w: SimWorld = make_world()
			var f: Fighter = add_fighter(w, id, Vector2.ZERO)
			_use(w, f, button, 150)
			eq(w.ground.marks.size(), 0, "%s, button %d" % [id, button])


func test_marks_stay_inside_the_arena() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"water", Vector2(0, -17.0))
	_use(w, f, InputRecord.HEAVY)
	eq(w.ground.marks.size(), 1, "one mark")
	check(w.ground.marks[0].at.length() <= w.collision.arena_radius, "inside the wall")


# --- Limits ------------------------------------------------------------------------

func test_a_fighter_replaces_their_own_oldest_mark() -> void:
	for kind: Ground.Kind in [Ground.Kind.WET, Ground.Kind.FIRE]:
		var w: SimWorld = make_world()
		var theirs: Ground.Mark = _mark(w, kind, Vector2(9, 0), 5)
		var first: Ground.Mark = _mark(w, kind, Vector2.ZERO, 0)
		for i: int in 2:
			_mark(w, kind, Vector2(i + 1, 0), 0)
		eq(_count(w, kind), 3, "two of mine, one of theirs")
		check(first not in w.ground.marks, "my oldest went")
		check(theirs in w.ground.marks, "theirs stayed, though older")


func test_six_fighters_cannot_flood_the_arena() -> void:
	var w: SimWorld = make_world()
	var r: GroundRules = _rules()
	for lap: int in 5:
		for owner: int in 6:
			_mark(w, Ground.Kind.WET, Vector2(owner * 2 - 5, lap), owner)
			_mark(w, Ground.Kind.FIRE, Vector2(owner * 2 - 5, -lap), owner)
			_mark(w, Ground.Kind.STEAM, Vector2(owner * 2 - 5, 9))
			check(_count(w, Ground.Kind.WET) <= r.wet_in_arena, "wet limit")
			check(_count(w, Ground.Kind.FIRE) <= r.fires_in_arena, "fire limit")
			check(_count(w, Ground.Kind.STEAM) <= r.steam_in_arena, "steam limit")
	eq(w.ground.marks.size(), r.wet_in_arena + r.fires_in_arena + r.steam_in_arena, "all at their limits")
	eq(w.ground.marks[-1].at, Vector2(5, 9), "the newest is always kept")


# --- What the floor does -----------------------------------------------------------

func _walked(id: StringName, wet: bool) -> float:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, id, Vector2.ZERO)
	if wet:
		_mark(w, Ground.Kind.WET, Vector2.ZERO)
	script_of(f).held.move = Vector2(1, 0)
	script_of(f).held.aim = Vector2(0, 1)
	script_of(f).held.squared = true
	step(w, 15)
	return f.vel.x


func test_only_the_tidewright_is_faster_on_wet_ground() -> void:
	near(_walked(&"water", true) / _walked(&"water", false), _rules().wet_walk, 0.02, "Tidewright")
	for id: StringName in [&"earth", &"air", &"fire"]:
		near(_walked(id, true), _walked(id, false), 0.001, "%s" % id)


func test_only_the_tidewright_pays_less_breath_on_wet_ground() -> void:
	for id: StringName in ElementRegistry.ids():
		var w: SimWorld = make_world()
		var f: Fighter = add_fighter(w, id, Vector2.ZERO)
		_mark(w, Ground.Kind.WET, Vector2.ZERO)
		script_of(f).tap(InputRecord.HEAVY)
		step(w, 3)
		var share: float = _rules().wet_breath if id == &"water" else 1.0
		near(Fighter.MAX_BREATH - f.breath, f.element.moves[Sim.SLOT_HEAVY].breath_cost * share, 0.001, "%s" % id)


func _slide_after_stopping(id: StringName, wet: bool) -> float:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, id, Vector2(-1.5, 0))
	if wet:
		_mark(w, Ground.Kind.WET, Vector2.ZERO)
	script_of(f).held.move = Vector2(1, 0)
	# Sideways on, so it is a walk and not a run.
	script_of(f).held.aim = Vector2(0, 1)
	script_of(f).held.squared = true
	step(w, 15)
	script_of(f).held.move = Vector2.ZERO
	var from: float = f.pos.x
	step(w, 60)
	return f.pos.x - from


func test_feet_slide_a_metre_on_wet_ground() -> void:
	for id: StringName in [&"earth", &"fire"]:
		near(_slide_after_stopping(id, true), _rules().wet_slide, 0.1, "%s slides" % id)
	for id: StringName in [&"water", &"air"]:
		near(_slide_after_stopping(id, true), _slide_after_stopping(id, false), 0.12, "%s keeps its feet" % id)
	check(_slide_after_stopping(&"earth", false) < 0.4, "nobody slides far on dry ground")


func test_burning_ground_hurts_everyone_but_its_owner() -> void:
	var w: SimWorld = make_world()
	var owner: Fighter = add_fighter(w, &"fire", Vector2(-0.5, 0))
	var foe: Fighter = add_fighter(w, &"earth", Vector2(0.5, 0))
	var clear_of_it: Fighter = add_fighter(w, &"air", Vector2(5, 0))
	_mark(w, Ground.Kind.FIRE, Vector2.ZERO, 0)
	step(w, 60)
	near(Fighter.MAX_HEALTH - foe.health, 3.0, 0.001, "three a second")
	eq(foe.status, Fighter.Status.FREE, "without a stagger")
	eq(owner.health, Fighter.MAX_HEALTH, "not its owner")
	eq(clear_of_it.health, Fighter.MAX_HEALTH, "nobody outside it")


func test_fires_that_overlap_do_not_add_up() -> void:
	var w: SimWorld = make_world()
	add_fighter(w, &"fire", FAR)
	var foe: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
	_mark(w, Ground.Kind.FIRE, Vector2(0.2, 0), 0)
	_mark(w, Ground.Kind.FIRE, Vector2(-0.2, 0), 0)
	step(w, 60)
	near(Fighter.MAX_HEALTH - foe.health, 3.0, 0.001, "still three a second")


func test_burning_ground_can_finish_a_fighter_and_names_who_lit_it() -> void:
	var w: SimWorld = make_world()
	add_fighter(w, &"fire", FAR)
	var foe: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
	foe.health = 1.0
	_mark(w, Ground.Kind.FIRE, Vector2.ZERO, 0)
	step(w, 40)
	check(foe.is_knocked_out(), "out")
	var outs: Array[CombatEvent] = events_of(w, CombatEvent.Type.KNOCKOUT)
	eq(outs.size(), 1, "one knockout")
	if outs.size() == 1:
		eq(outs[0].source, 0, "credited to the Emberwright")


# --- Steam -------------------------------------------------------------------------

func test_fire_on_wet_ground_makes_steam_and_uses_both_up() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"fire", Vector2.ZERO)
	_mark(w, Ground.Kind.WET, Vector2(0, -2.5))
	_use(w, f, InputRecord.HEAVY, 45)
	eq(w.ground.marks.size(), 1, "one mark left")
	eq(w.ground.marks[0].kind, Ground.Kind.STEAM, "steam")
	eq(w.ground.marks[0].at, Vector2(0, -2.5), "over the water")
	step(w, _rules().steam_ticks)
	eq(w.ground.marks.size(), 0, "and it thins out")


func test_a_spark_that_lands_on_wet_ground_makes_steam() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"fire", Vector2.ZERO)
	add_fighter(w, &"earth", Vector2(0, -7))
	_mark(w, Ground.Kind.WET, Vector2(0, -7))
	_use(w, f, InputRecord.RANGED, 60)
	eq(_count(w, Ground.Kind.STEAM), 1, "steam")
	eq(_count(w, Ground.Kind.WET), 0, "no water left")


func test_water_over_burning_ground_makes_steam_and_uses_both_up() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"water", Vector2.ZERO)
	_mark(w, Ground.Kind.FIRE, Vector2(0, -5.8), 3)
	_use(w, f, InputRecord.HEAVY)
	eq(_count(w, Ground.Kind.FIRE), 0, "the fire is out")
	eq(_count(w, Ground.Kind.STEAM), 1, "steam")


func test_steam_hides_a_fighter_until_something_gives_them_away() -> void:
	var w: SimWorld = make_world()
	var hidden: Fighter = add_fighter(w, &"fire", Vector2.ZERO, 0)
	var foe: Fighter = add_fighter(w, &"earth", Vector2(0, 6), 1)
	var friend: Fighter = add_fighter(w, &"water", Vector2(12, 0), 0)
	check(not w.ground.hides(hidden, foe), "seen in the open")
	var cloud: Ground.Mark = _mark(w, Ground.Kind.STEAM, Vector2.ZERO)
	check(w.ground.hides(hidden, foe), "hidden from outside")
	check(not w.ground.hides(foe, hidden), "but sees out")
	check(not w.ground.hides(hidden, friend), "a teammate always knows")
	eq(w.nearest_enemy(foe, true), friend, "the aim passes over them")
	eq(w.nearest_enemy(foe), hidden, "though they are nearer")
	foe.set_pos2(Vector2(0, cloud.radius - 0.2))
	check(not w.ground.hides(hidden, foe), "seen from inside the same cloud")
	foe.set_pos2(Vector2(0, 6))
	script_of(hidden).tap(InputRecord.LIGHT)
	step(w, 3)
	check(not w.ground.hides(hidden, foe), "attacking gives them away")
	step(w, 50)
	check(not w.ground.hides(hidden, foe), "for a second")
	step(w, 15)
	check(w.ground.hides(hidden, foe), "and then they are gone again")


func test_steam_blocks_the_line_of_sight_through_it() -> void:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"earth", Vector2(0, 7))
	var b: Fighter = add_fighter(w, &"fire", Vector2(0, -7))
	_mark(w, Ground.Kind.STEAM, Vector2.ZERO)
	check(w.ground.hides(a, b) and w.ground.hides(b, a), "neither sees the other through the middle")
	a.set_pos2(Vector2(5.4, 7))
	b.set_pos2(Vector2(5.4, -7))
	check(not w.ground.hides(a, b), "past the side they do")
	a.set_pos2(Vector2(2.7, 7))
	b.set_pos2(Vector2(2.7, -7))
	check(not w.ground.hides(a, b), "and through the thin edge")


func test_wind_clears_steam_at_once() -> void:
	for button: int in [InputRecord.LIGHT, InputRecord.HEAVY, InputRecord.RANGED]:
		var w: SimWorld = make_world()
		var f: Fighter = add_fighter(w, &"air", Vector2.ZERO)
		_mark(w, Ground.Kind.STEAM, Vector2(0, -3))
		_use(w, f, button, 40)
		eq(_count(w, Ground.Kind.STEAM), 0, "button %d" % button)


# --- Wind and fire -------------------------------------------------------------------

func test_strong_wind_feeds_a_fire_once_and_takes_it_over() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"air", Vector2.ZERO)
	var ember: Fighter = add_fighter(w, &"fire", Vector2(0, -6.5))
	var m: Ground.Mark = _mark(w, Ground.Kind.FIRE, Vector2(0, -6.5), ember.slot)
	m.ticks_left = 200
	_use(w, f, InputRecord.LIGHT, 30)
	check(not m.fed, "a light puff does nothing")
	m.at = Vector2(0, -2.5)
	_use(w, f, InputRecord.HEAVY, 40)
	check(m.fed, "fed")
	eq(m.radius, _rules().fed_radius, "bigger")
	check(m.ticks_left > 300, "longer")
	eq(m.owner, f.slot, "the Galewright's now")
	var left: int = m.ticks_left
	_use(w, f, InputRecord.HEAVY, 60)
	eq(m.ticks_left, left - 60, "only once")


# --- Stone ---------------------------------------------------------------------------

func test_everything_the_stonewright_raises_stops_a_shot() -> void:
	for button: int in [InputRecord.HEAVY, InputRecord.RANGED]:
		var w: SimWorld = make_world()
		var f: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
		var foe: Fighter = add_fighter(w, &"fire", Vector2(0, -8), -1, Vector2(0, 1))
		_use(w, f, button, 70)
		eq(w.covers().size(), 1, "stone stands")
		script_of(foe).held.aim = Vector2(0, 1)
		_use(w, foe, InputRecord.RANGED, 60)
		eq(f.health, Fighter.MAX_HEALTH, "sparks do not pass, button %d" % button)
		check(w.covers()[0].durability < _rules().stone_durability, "the stone took them")


func test_blows_wear_raised_stone_down() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"fire", Vector2.ZERO)
	var stone: Cover = Cover.spawn_raised(w, Vector2(0, -1.8), 0.6, 1.4, 30.0, 6000, 4)
	_use(w, f, InputRecord.LIGHT, 40)
	near(stone.durability, 30.0 - f.element.moves[Sim.SLOT_LIGHT].damage, 0.001, "one blow")


func test_water_turns_raised_stone_to_mud_once() -> void:
	var w: SimWorld = make_world()
	var stone: Cover = Cover.spawn_raised(w, Vector2(0, -3), 0.6, 1.4, 30.0, 720, 4)
	step(w, 20)
	stone.soak(0.5)
	eq(stone.durability, 15.0, "half as tough")
	check(stone.muddy, "mud")
	stone.soak(0.5)
	eq(stone.durability, 15.0, "only once")
	step(w, 345)
	check(stone.is_solid(), "still up just before half its time")
	step(w, 10)
	check(not stone.is_solid(), "then down")


func test_a_water_attack_reaches_the_stone_it_hits() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"water", Vector2.ZERO)
	var stone: Cover = Cover.spawn_raised(w, Vector2(0, -8), 0.6, 1.4, 60.0, 6000, 4)
	_use(w, f, InputRecord.RANGED, 60)
	check(stone.muddy, "a skipping stone soaks it")


func test_fire_makes_stone_glow_and_the_next_hit_bursts_it() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"fire", Vector2.ZERO)
	var near_it: Fighter = add_fighter(w, &"earth", Vector2(1.8, -8))
	var away: Fighter = add_fighter(w, &"earth", Vector2(6, -8))
	var stone: Cover = Cover.spawn_raised(w, Vector2(0, -8), 0.6, 1.4, 30.0, 6000, 1)
	var bursts: Array[int] = _count_cues(w, &"stone_burst")
	_use(w, f, InputRecord.RANGED, 60)
	check(stone.is_solid(), "one volley does not burst what it lights")
	check(stone.glow_left > 0, "it glows")
	eq(near_it.health, Fighter.MAX_HEALTH, "nobody hurt yet")
	_use(w, f, InputRecord.RANGED, 60)
	eq(bursts[0], 1, "the next one bursts it")
	check(not stone.is_solid(), "and it is gone")
	eq(near_it.health, Fighter.MAX_HEALTH - _rules().burst_damage, "hurts whoever is close")
	eq(away.health, Fighter.MAX_HEALTH, "and nobody further off")
	eq(f.health, Fighter.MAX_HEALTH, "nor who struck it")


func test_a_glow_fades_and_water_puts_it_out() -> void:
	var w: SimWorld = make_world()
	var stone: Cover = Cover.spawn_raised(w, Vector2(0, -3), 0.6, 1.4, 30.0, 6000, 1)
	stone.heat(_rules().glow_ticks)
	step(w, _rules().glow_ticks - 5)
	check(stone.is_ready_to_burst(), "hot for six seconds")
	step(w, 10)
	eq(stone.glow_left, 0, "then cold")
	stone.heat(_rules().glow_ticks)
	stone.soak(0.5)
	eq(stone.glow_left, 0, "water cools it")


func test_a_glowing_stone_hits_harder_when_sent() -> void:
	var dealt: Array[float] = []
	for glowing: bool in [false, true]:
		var w: SimWorld = make_world()
		var f: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
		var foe: Fighter = add_fighter(w, &"fire", Vector2(0, -9))
		script_of(f).tap(InputRecord.RANGED)
		step(w, 50)
		for c: Cover in w.covers():
			if glowing:
				c.heat(_rules().glow_ticks)
		script_of(f).tap(InputRecord.RANGED)
		step(w, 100)
		dealt.append(Fighter.MAX_HEALTH - foe.health)
	check(dealt[0] > 0.0, "the plain stone hit")
	near(dealt[1] - dealt[0], _rules().glow_sent_damage, 0.001, "six more when it glows")


# --- State ------------------------------------------------------------------------------

func test_a_new_round_has_a_clean_floor() -> void:
	var w: SimWorld = make_world()
	_mark(w, Ground.Kind.WET, Vector2.ZERO)
	w.reset_round()
	eq(w.ground.marks.size(), 0, "clean")


func test_the_floor_survives_encoding() -> void:
	var w: SimWorld = make_world()
	_mark(w, Ground.Kind.WET, Vector2(1.25, -3.5), 2)
	_mark(w, Ground.Kind.FIRE, Vector2(-4, 0), 5).fed = true
	_mark(w, Ground.Kind.STEAM, Vector2(0, 7))
	step(w, 3)
	var bytes: PackedByteArray = w.ground.encode()
	eq(bytes.size(), Ground.HEAD_BYTES + 3 * Ground.MARK_BYTES, "size")
	var other: SimWorld = make_world()
	other.ground.decode(bytes)
	eq(other.ground.encode(), bytes, "the same floor")
	eq(other.ground.marks[2].owner, -1, "no owner survives")
	check(other.ground.marks[1].fed, "fed survives")


func test_the_state_hash_covers_the_floor() -> void:
	var w: SimWorld = make_world()
	var before: int = w.state_hash()
	_mark(w, Ground.Kind.WET, Vector2.ZERO)
	check(w.state_hash() != before, "a puddle changes the hash")


# --- Bots ---------------------------------------------------------------------------------

func _bot(w: SimWorld, id: StringName, at: Vector2) -> Fighter:
	var f: Fighter = add_fighter(w, id, at)
	f.input_source = SparringBot.new(7)
	return f


func test_a_bot_walks_out_of_fire() -> void:
	var w: SimWorld = make_world()
	add_fighter(w, &"fire", Vector2(0, -12))
	var bot: Fighter = _bot(w, &"earth", Vector2.ZERO)
	var m: Ground.Mark = _mark(w, Ground.Kind.FIRE, Vector2(0, 0.5), 0)
	step(w, 60)
	check(not m.holds(bot.pos2()), "out of it within a second")


func test_a_bot_does_not_aim_at_someone_steam_hides() -> void:
	var w: SimWorld = make_world()
	var hidden: Fighter = add_fighter(w, &"water", Vector2(0, -7))
	var bot: Fighter = _bot(w, &"fire", Vector2.ZERO)
	var cloud: Ground.Mark = _mark(w, Ground.Kind.STEAM, Vector2(0, -7))
	cloud.ticks_left = 100000
	var fired: int = 0
	for i: int in 240:
		w.step()
		if not w.ground.hides(hidden, bot):
			break
		fired = events_of(w, CombatEvent.Type.MOVE_STARTED).size()
	eq(fired, 0, "no attacks at a target it cannot see")
