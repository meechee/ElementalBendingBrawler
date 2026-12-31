extends TestCase
## Where a blow is drawn, and how much dust may hang in one place: both decide
## whether a fight at arm's length can be read from behind one of the two.


## A camera four metres behind `from`, looking past them at `to`.
func _behind(from: Fighter, to: Fighter) -> Camera3D:
	var cam := Camera3D.new()
	add_child(cam)
	var way: Vector3 = (to.pos - from.pos).normalized()
	cam.look_at_from_position(from.pos - way * 4.0 + Vector3(0, 1.6, 0), to.pos + Vector3(0, 1.2, 0))
	return cam


func _blow(type: CombatEvent.Type, by: Fighter, hurt: Fighter, out: float) -> CombatEvent:
	var e := CombatEvent.new()
	e.type = type
	e.source = by.slot
	e.target = hurt.slot
	e.element_id = by.element.id
	e.amount = 6.0
	e.position = hurt.chest() + (by.pos - hurt.pos).normalized() * out
	return e


## The event of a thrown stone is up to a metre in front of whoever it hit. At
## arm's length that is inside the thrower.
func test_a_blow_is_drawn_on_the_body_it_landed_on() -> void:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"earth", Vector2(0, 1.0))
	var b: Fighter = add_fighter(w, &"fire", Vector2.ZERO, -1, Vector2(0, 1))
	for out: float in [0.0, 0.65, 1.3]:
		for type: CombatEvent.Type in [CombatEvent.Type.HIT, CombatEvent.Type.GUARD, CombatEvent.Type.PERFECT_GUARD]:
			var at: Vector3 = VfxDirector.landed_at(_blow(type, a, b, out), b, a)
			check(at.distance_to(b.chest()) < 0.45, "%.2f m out, it is drawn %.2f m from the chest" % [out, at.distance_to(b.chest())])
			check(at.distance_to(a.chest()) > 0.5, "and not in the hands of the one who threw it")
			check(at.z > b.pos.z, "on the side it came from")
	# A blow to the shins stays at the shins.
	var low: CombatEvent = _blow(CombatEvent.Type.HIT, a, b, 0.8)
	low.position.y -= 0.6
	near(VfxDirector.landed_at(low, b, a).y, b.chest().y - 0.6, 0.02, "a low blow is drawn low")
	w.free()


## Seen from behind the one who strikes, the burst is past them. Seen from
## behind the one who is hit, it is in front of their back.
func test_a_burst_is_on_the_one_who_was_hit() -> void:
	for apart: float in [0.8, 1.2, 2.5]:
		var w: SimWorld = make_world()
		var a: Fighter = add_fighter(w, &"earth", Vector2(0, apart))
		var b: Fighter = add_fighter(w, &"fire", Vector2.ZERO, -1, Vector2(0, 1))
		for back: Fighter in [a, b]:
			var cam: Camera3D = _behind(back, b if back == a else a)
			var director := VfxDirector.new()
			add_child(director)
			director.attach(w, cam)
			var at: Vector3 = VfxDirector.landed_at(_blow(CombatEvent.Type.HIT, a, b, 0.65), b, a)
			var away: Vector3 = -cam.global_basis.z
			var burst: float = (at - cam.global_position).dot(away) - director._nearer(at, b, a)
			var body: float = (back.chest() - cam.global_position).dot(away)
			if back == a:
				check(burst > body + 0.10, "%.1f m apart, from behind the striker: %.2f m past them" % [apart, burst - body])
			else:
				check(burst < body - 0.30, "%.1f m apart, from behind the one hit: %.2f m in front of their back" % [apart, body - burst])
			director.free()
			cam.free()
		w.free()


## The knockout is shown at a fifth of the speed. The marks of the blow pass
## faster than that, or they hide the beaten fighter all the way through.
func test_a_hit_does_not_hang_in_front_of_a_knockout() -> void:
	var full: int = Engine.physics_ticks_per_second
	for slow: bool in [true, false]:
		var burst: ImpactBurst = ImpactBurst.make(Vector3.UP, 1.0, Color.WHITE, Color.BROWN)
		var streaks: FxStreaks = FxStreaks.make(Vector3.FORWARD, 1.0, EarthFx.DUST_TONES, 1)
		var dust: FxShatter = FxShatter.make(ElementRegistry.get_element(&"earth"), 1, 0.4, Vector3.UP)
		for mark: Node3D in [burst, streaks, dust]:
			add_child(mark)
			mark.set_process(false)
		Engine.physics_ticks_per_second = roundi(Sim.TICK_RATE * DuelDirector.SLOW) if slow else full
		# The world stands still in a test, so all the time that goes by is gained.
		var frames: int = 0
		while frames < 90 and not burst.is_queued_for_deletion():
			frames += 1
			for mark: Node3D in [burst, streaks, dust]:
				mark._process(1.0 / 60.0)
		Engine.physics_ticks_per_second = full
		if slow:
			check(frames < 75, "a burst is gone in slow motion (%d frames)" % frames)
			check(streaks.is_queued_for_deletion(), "and so are the streaks behind the one who was hit")
			check(not dust.is_queued_for_deletion(), "dust and stone keep to the slow world")
		else:
			eq(frames, 90, "at full speed they follow the world tick for tick")
		for mark: Node3D in [burst, streaks, dust]:
			mark.free()


## The rules make these in the middle of a physics step, for the tick after it.
## Being asked for a picture before that tick has come must not lose them.
func test_a_mark_that_waits_for_its_blow_is_not_thrown_away() -> void:
	await get_tree().physics_frame
	var burst: ImpactBurst = ImpactBurst.make(Vector3.UP, 1.0, Color.WHITE, Color.BROWN)
	var dust: FxShatter = FxShatter.make(ElementRegistry.get_element(&"earth"), 1, 0.4, Vector3.UP)
	dust.waits = true
	for mark: Node3D in [burst, dust]:
		add_child(mark)
		mark.set_process(false)
		mark._process(1.0 / 60.0)
		check(not mark.is_queued_for_deletion(), "still there")
		check(not mark.visible, "and not to be seen yet")
	for i: int in 3:
		await get_tree().physics_frame
	for mark: Node3D in [burst, dust]:
		mark._process(1.0 / 60.0)
		check(mark.visible, "seen once the blow is")
		mark.free()


## The dust behind a thrown cobble shows the way it has come. It never runs
## ahead of the stone, so it does not go through whoever the stone breaks on,
## and it is soon gone once the stone is.
func test_a_cobbles_dust_ends_where_the_cobble_does() -> void:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"earth", Vector2(0, 1.6))
	var b: Fighter = add_fighter(w, &"fire", Vector2(0, -1.6), -1, Vector2(0, 1))
	step(w, 5)
	script_of(a).tap(InputRecord.LIGHT)
	var seen: int = 0
	var furthest: float = INF
	var broke: int = -1
	for i: int in 90:
		step(w)
		Stepped.tick_override = i
		var trails: Array[FxCobbleTrail] = []
		for node: Node in w.get_children():
			if node is Projectile and not node.is_queued_for_deletion():
				node.get_child(0).call(&"_process", 0.0)
			elif node is Projectile and node.get_child_count() > 0:
				# At the end of the frame it would be gone.
				broke = i
				node.free()
		for node: Node in w.get_children():
			if node is FxCobbleTrail and not node.is_queued_for_deletion():
				node.call(&"_process", 0.0)
				trails.append(node as FxCobbleTrail)
		for trail: FxCobbleTrail in trails:
			for line: MeshInstance3D in trail._lines:
				if line.visible:
					seen += 1
					furthest = minf(furthest, (line.global_transform * Vector3(0, 0, -1)).z)
		if broke >= 0 and i > broke + int(FxCobbleTrail.DRY + 1.0) * Sim.POSE_TICKS:
			check(trails.is_empty(), "the dust is gone %d ticks after the stone" % (i - broke))
			break
	Stepped.tick_override = -1
	eq(events_of(w, CombatEvent.Type.HIT).size(), 1, "the cobble hit")
	check(broke > 0, "and broke")
	check(seen > 10, "there was dust to see (%d)" % seen)
	check(furthest > b.pos.z, "it stops on them, %.2f m short of going through" % (furthest - b.pos.z))
	w.free()


## The wind of a Stonewright's dash stays behind them and below the shoulder
## they had there, and is gone soon after they are out of it.
func test_a_dash_leaves_a_low_wake() -> void:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"earth", Vector2(0, 6))
	step(w, 5)
	script_of(a).tap(InputRecord.MOBILITY)
	var wake: FxRush = null
	var from: float = a.pos.z
	var seen: int = 0
	var highest: float = 0.0
	var closest: float = INF
	var ended: int = -1
	for i: int in 120:
		step(w)
		Stepped.tick_override = i
		if wake == null and a.current_slot == Sim.SLOT_MOBILITY:
			wake = FxRush.behind_of(a, Vector2(0, -1), a.current.data.reach)
			w.add_child(wake)
		if wake == null:
			continue
		if ended < 0 and a.current_slot != Sim.SLOT_MOBILITY:
			ended = i
		wake.call(&"_process", 0.0)
		if wake.is_queued_for_deletion():
			check(ended < 0 or i <= ended + int(FxRush.DRY + 1.0) * Sim.POSE_TICKS, "it is gone %d ticks after the dash" % (i - ended))
			break
		for line: MeshInstance3D in wake._lines:
			if line.visible:
				seen += 1
				for end: Vector3 in [Vector3.ZERO, Vector3(0, 0, -1)]:
					var at: Vector3 = line.global_transform * end
					highest = maxf(highest, at.y - a.pos.y)
					closest = minf(closest, at.z - a.pos.z)
	Stepped.tick_override = -1
	check(from - a.pos.z > 4.0, "they went %.1f m" % (from - a.pos.z))
	check(seen > 20, "there was a wake to see (%d)" % seen)
	check(highest < 1.15, "never higher than a low shoulder (%.2f m)" % highest)
	check(closest > 0.2, "always behind them (%.2f m)" % closest)
	check(wake != null and wake.is_queued_for_deletion(), "and it goes")
	w.free()


## Three stamps in half a second in one place: the newest dust is there in full
## and the older dust gives way to it.
func test_dust_does_not_pile_up() -> void:
	var alone: float = _hanging_after(1)
	var many: float = _hanging_after(6)
	check(alone > 0.5, "one stamp raises dust (%.1f)" % alone)
	check(many < alone * 2.0, "six in a row hang no thicker than two (%.1f against %.1f)" % [many, alone])
	Stepped.tick_override = -1


## How much dust hangs a moment after the last of `stamps`, 16 ticks apart.
func _hanging_after(stamps: int) -> float:
	var all: Array[FxDust] = []
	Stepped.tick_override = 1000
	for i: int in stamps:
		var dust: FxDust = FxDust.make(0.8, i)
		add_child(dust)
		all.append(dust)
		for t: int in 16:
			Stepped.tick_override += 1
			for d: FxDust in all:
				if not d.is_queued_for_deletion():
					d._process(0.0)
	var sum: float = 0.0
	for d: FxDust in all:
		if d.visible and not d.is_queued_for_deletion():
			for billow: MeshInstance3D in d._billows:
				var left: float = 1.0 - float((billow.material_override as ShaderMaterial).get_shader_parameter(&"wear"))
				sum += billow.scale.x * billow.scale.y * left
		d.free()
	return sum


## Two puffs of one beat are one cloud, and dust elsewhere is left alone.
func test_dust_only_gives_way_to_dust_in_the_same_place() -> void:
	Stepped.tick_override = 1000
	var first: FxDust = FxDust.make(0.9, 1)
	add_child(first)
	var beside: FxDust = FxDust.make(0.8, 2)
	add_child(beside)
	check(beside.size < 0.6, "a second puff of the same beat only adds to the first (%.2f)" % beside.size)
	Stepped.tick_override += 20
	first._process(0.0)
	beside._process(0.0)
	var far: FxDust = FxDust.make(0.9, 3)
	far.position = Vector3(5, 0, 0)
	add_child(far)
	eq(first._pace, 1.0, "dust five metres off changes nothing")
	var near_by: FxDust = FxDust.make(0.9, 4)
	add_child(near_by)
	check(first._pace > 1.5, "new dust in the same place hurries the old")
	near(near_by.size, 0.9, 0.001, "and is there in full itself")
	for d: FxDust in [first, beside, far, near_by]:
		d.free()
	eq(FxDust._hanging.size(), 0, "and nothing is remembered once it is gone")
	Stepped.tick_override = -1


## Stone goes with the bodies: it is somewhere else at every moment between two
## ticks, risen, broken or thrown. So is what is painted.
func test_stone_moves_as_smoothly_as_the_bodies() -> void:
	var earth: ElementDef = ElementRegistry.get_element(&"earth")
	Stepped.tick_override = 1000
	var burst: FxShatter = FxShatter.make(earth, 5, 0.5, Vector3.FORWARD)
	burst.position.y = 1.0
	add_child(burst)
	var slab: Node3D = (load("res://game/vfx/moves/earth_slab.gd") as GDScript).new()
	slab.call(&"setup", earth, earth.moves[Sim.SLOT_HEAVY])
	add_child(slab)
	slab.call(&"rise")
	Stepped.tick_override = 1002
	var piece: Vector3 = burst._pieces[0].position
	var painted: float = -1.0
	var up: float = -10.0
	for i: int in 4:
		Stepped.part_override = 0.25 * (i + 1)
		for fx: Node3D in [burst, slab]:
			fx._process(0.0)
		check(burst._pieces[0].position.distance_to(piece) > 0.004, "a broken piece flies on, moment %d" % i)
		piece = burst._pieces[0].position
		var stands: float = (slab.get(&"_body") as Node3D).position.y
		check(stands > up + 0.01, "a slab comes up, moment %d" % i)
		up = stands
		check(burst._back.scale.x > painted, "and so does the paint of it")
		painted = burst._back.scale.x
	burst.free()
	slab.free()

	var stage := MoveStage.new()
	add_child(stage)
	stage.build(&"earth", false)
	stage.playing = false
	for id: StringName in [&"light", &"ranged"]:
		stage.select(stage.take_named(id))
		var shot: Projectile = null
		while shot == null and stage.tick < 90:
			stage.advance(1)
			for e: SimEntity in stage.world.entities:
				shot = e as Projectile if e is Projectile else shot
		check(shot != null, "%s: something is thrown" % id)
		if shot == null:
			continue
		var rock: Node3D = shot.get_child(0)
		rock._process(0.0)
		stage.advance(1)
		var step_of: float = shot.speed * Sim.DT * 0.25
		var turned: Basis = _first_stone(rock).global_basis
		var at := Vector3.INF
		for i: int in 4:
			stage.show_part(0.25 * (i + 1))
			rock._process(0.0)
			check(at == Vector3.INF or absf(shot.global_position.distance_to(at) - step_of) < 0.001, "%s: a quarter of the way on, moment %d" % [id, i])
			at = shot.global_position
			var now: Basis = _first_stone(rock).global_basis
			check(i == 0 or not now.is_equal_approx(turned), "%s: and it turns, moment %d" % [id, i])
			turned = now
		near(at.distance_to(shot.pos), 0.0, 0.001, "%s: at the end of the tick it is where the rules have it" % id)
	stage.free()
	Stepped.tick_override = -1
	Stepped.part_override = 1.0


func _first_stone(of: Node3D) -> Node3D:
	return of.get(&"_body") if of.get(&"_body") != null else (of.get(&"_stones") as Array)[0]


## The rules stop a thrown thing where its round edge meets a fighter's, and
## that is most of a metre from them. It is shown going on to the body, and
## what marks the blow waits until it is there.
func test_what_is_thrown_is_seen_to_arrive() -> void:
	for trade: StringName in [&"earth", &"fire"]:
		var w: SimWorld = make_world()
		var a: Fighter = add_fighter(w, trade, Vector2(0, 3.0))
		var b: Fighter = add_fighter(w, &"air", Vector2(0, -1.0), -1, Vector2(0, 1))
		step(w, 5)
		script_of(a).tap(InputRecord.LIGHT if trade == &"earth" else InputRecord.RANGED)
		var last: Projectile = null
		for i: int in 120:
			step(w)
			for e: SimEntity in w.entities:
				if e is Projectile:
					last = e as Projectile
			if not events_of(w, CombatEvent.Type.HIT).is_empty():
				break
		check(last != null and not last.alive, "%s: it was thrown and landed" % trade)
		check(not w.entities.has(last), "the rules are done with it")
		check(not last.is_queued_for_deletion(), "and it is still there to be seen")
		var short: float = Vector2(last.position.x - b.pos.x, last.position.z - b.pos.z).length() - last.radius
		check(short < 0.25, "its edge is %.2f m from the middle of them" % short)
		step(w)
		check(last.is_queued_for_deletion(), "for one tick")
		w.free()


func test_a_blow_is_marked_when_it_lands() -> void:
	Stepped.tick_override = 100
	var burst: ImpactBurst = ImpactBurst.make(Vector3.UP, 1.0, Color.WHITE, Color.BROWN)
	var streaks: FxStreaks = FxStreaks.make(Vector3.FORWARD, 1.0, EarthFx.DUST_TONES, 1)
	streaks.waits = true
	Stepped.part_override = 0.4
	for mark: Node3D in [burst, streaks]:
		add_child(mark)
		check(not mark.visible, "%s: not while the bodies are on their way to it" % mark.get_class())
		Stepped.part_override = 1.0
		mark.call(&"_process", 0.0)
		check(mark.visible, "from the moment they are there")
		Stepped.part_override = 0.4
		mark.free()
	Stepped.part_override = 1.0
	Stepped.tick_override = -1


## Whoever is hit lights up at once, dies down without a step and keeps no
## glow; a big blow is brighter than a small one.
func test_the_flash_of_a_blow_dies_down() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
	var rig: FighterRig = MoveFx.rig_of(f)
	if rig == null:
		rig = FighterRig.new()
		rig.fighter = f
	var top: Array[float] = []
	for harm: float in [3.0, 20.0]:
		f.last_hit_tick = 50
		f.blow_power = harm
		var before: float = -1.0
		Stepped.tick_override = 1
		for i: int in 33:
			w.tick = 50 + i / 4
			Stepped.part_override = (i % 4 + 1) / 4.0
			var now: float = rig._flash()
			if i == 3:
				top.append(now)
			if i > 3:
				check(now <= before and before - now < 0.12, "from %.2f to %.2f in a quarter of a tick" % [before, now])
			before = now
		eq(before, 0.0, "gone")
	Stepped.part_override = 1.0
	Stepped.tick_override = -1
	check(top[0] > 0.2 and top[1] > top[0] * 1.5, "%.2f for a tap, %.2f for a big blow" % [top[0], top[1]])
	if rig.get_parent() == null:
		rig.free()
	w.free()
