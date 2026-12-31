extends TestCase
## What the drawn bodies make of a fight: which clip a blow or a strike
## plays, where the eyes go, what hair and skirts do meanwhile, and the stage
## the move viewer shows it all on.

const TRADES: Array[StringName] = [&"earth", &"water", &"air", &"fire"]


## Two fighters facing each other along z, with their bodies on.
func _duel(trade: StringName, gap: float = 2.4) -> Array:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, trade, Vector2(0, gap * 0.5), -1, Vector2(0, -1))
	var b: Fighter = add_fighter(w, &"earth", Vector2(0, -gap * 0.5), -1, Vector2(0, 1))
	script_of(a).held.aim = Vector2(0, -1)
	script_of(b).held.aim = Vector2(0, 1)
	var rigs: Array[FighterRig] = []
	for f: Fighter in [a, b]:
		var rig := FighterRig.new()
		rig.bind(f)
		rigs.append(rig)
	return [w, a, b, rigs]


func _hit(w: SimWorld, by: Fighter, on: Fighter, push: Vector2, amount: float) -> void:
	on.blow_dir = push
	var e := CombatEvent.new()
	e.type = CombatEvent.Type.HIT
	e.source = by.slot
	e.target = on.slot
	e.amount = amount
	w.combat_event.emit(e)


func test_each_strike_of_a_string_has_its_own_clip() -> void:
	for trade: StringName in TRADES:
		var p: Array = _duel(trade)
		var rig: FighterRig = p[3][0]
		var played: Array[RigClip] = []
		var steps: Array[int] = []
		for i: int in 70:
			if i % 9 == 0:
				script_of(p[1]).tap(InputRecord.LIGHT)
			step(p[0])
			rig.advance()
			if rig.fighter.current != null and (played.is_empty() or played[-1] != rig.clip):
				played.append(rig.clip)
				steps.append(rig.fighter.string_step)
		if check(played.size() >= 3, "%s: three strikes (%d)" % [trade, played.size()]):
			eq(steps.slice(0, 3), [0, 1, 2] as Array[int], "%s: first, second, third" % trade)
			check(played[0] != played[1] and played[1] != played[2] and played[0] != played[2], "%s: three clips" % trade)


## The next strike of a string comes in with some of its wind-up done. The
## hands go on from where they were: the first tick of it is no faster than
## the ticks round it, which a jump would be.
func test_a_strike_that_starts_early_does_not_jump() -> void:
	for trade: StringName in TRADES:
		var p: Array = _duel(trade)
		var rig: FighterRig = p[3][0]
		var hand: int = rig.body.model.bone("hand_r")
		var at := PackedVector3Array()
		var began := PackedInt32Array()
		var on: RigClip = null
		for i: int in 60:
			if i % 9 == 0:
				script_of(p[1]).tap(InputRecord.LIGHT)
			step(p[0])
			rig.advance()
			at.append(rig.body.bones[hand].origin)
			if rig.fighter.current != null and rig.clip != on:
				on = rig.clip
				began.append(i)
		check(began.size() >= 3, "%s: three strikes" % trade)
		for i: int in began:
			if i < 2 or i + 2 >= at.size():
				continue
			var first: float = at[i].distance_to(at[i - 1])
			var before: float = at[i - 1].distance_to(at[i - 2])
			var after: float = at[i + 1].distance_to(at[i])
			check(first <= maxf(before, after) + 0.05, "%s: %.2f m in tick %d, after %.2f and before %.2f" % [trade, first, i, before, after])


## A blow pressed in time follows a tick after the one before it. In between
## the body does not set off for the stance.
func test_nothing_comes_between_two_blows() -> void:
	for trade: StringName in TRADES:
		var p: Array = _duel(trade, 6.0)
		var rig: FighterRig = p[3][0]
		var free_for: int = 0
		var gaps: int = 0
		var moves: int = 0
		for i: int in 140:
			script_of(p[1]).held.move = Vector2(0, -1)
			if i % 7 == 0:
				script_of(p[1]).tap(InputRecord.LIGHT)
			step(p[0])
			rig.advance()
			if rig._state == &"free":
				free_for += 1
			else:
				gaps += 1 if free_for == 1 and moves > 0 else 0
				moves += 1 if rig._state == &"move" and rig._since == 1 else 0
				free_for = 0
		check(moves >= 3, "%s: a string of blows (%d)" % [trade, moves])
		eq(gaps, 0, "%s: never back to the stance for a single tick" % trade)


func test_a_blow_throws_the_body_the_way_it_pushes() -> void:
	var p: Array = _duel(&"fire")
	var struck: Fighter = p[2]
	var rig: FighterRig = p[3][1]
	# It faces +z, towards the other one.
	for case: Array in [[Vector2(0, -1), 4.0, &"hit"], [Vector2(0, -1), 12.0, &"hit_heavy"], [Vector2(1, 0), 4.0, &"hit"],
			[Vector2(0, 1), 4.0, &"hit_back"], [Vector2(0.4, 0.9), 12.0, &"hit_back"]]:
		_hit(p[0], p[1], struck, case[0], case[1])
		eq(rig.get(&"_state"), case[2], "pushed along %s with %d" % [case[0], case[1]])


## Thrown out of the fight by a blow that lifts: on their back through the
## air, limbs trailing, and flat on the floor only once there is a floor.
func test_the_last_blow_throws_them_and_the_floor_stops_them() -> void:
	for trade: StringName in TRADES:
		var p: Array = _duel(trade)
		var loser: Fighter = p[1]
		var rig: FighterRig = p[3][0]
		var hips: int = rig.body.model.bone("hips")
		var ankle: int = rig.body.model.bone("foot_l")
		loser.health = 1.0
		var heave: MoveData = ElementRegistry.get_element(&"earth").moves[Sim.SLOT_HEAVY]
		loser.receive_hit(HitInfo.from_move(heave, p[2], Vector2(0, 1)))
		eq(loser.status, Fighter.Status.KO, "%s: out" % trade)
		var board: int = 0
		var highest: float = 0.0
		var landed: int = -1
		var thudded: bool = false
		for i: int in 110:
			step(p[0])
			rig.advance()
			highest = maxf(highest, loser.pos.y)
			var folded: float = rig.body.bones[ankle].origin.y - rig.body.bones[hips].origin.y
			if loser.pos.y > 0.4 and absf(folded) < 0.10 and rig._since > 6:
				board += 1
			if landed < 0 and highest > 1.0 and loser.pos.y <= 0.0:
				landed = i
				thudded = rig._state == &"down"
		check(highest > 1.5, "%s: thrown %.1f m up" % [trade, highest])
		check(board < 10, "%s: lies like a board in the air for %d ticks" % [trade, board])
		check(landed > 0 and thudded, "%s: down when the floor comes" % trade)
		check(rig.body.bones[hips].origin.y < 0.2, "%s: and stays there, hips %.2f m up" % [trade, rig.body.bones[hips].origin.y])


## Thrown hard they come down on their back and get up behind a hand, thrown
## lightly they land on their feet, and the dodge takes them out of either
## without a jump in the picture.
func test_a_hard_throw_ends_on_the_back_and_a_light_one_on_the_feet() -> void:
	for trade: StringName in TRADES:
		for lift: float in [10.0, 5.0]:
			for rolls: bool in [false, true]:
				var p: Array = _duel(trade)
				var thrown: Fighter = p[1]
				var rig: FighterRig = p[3][0]
				var hips: int = rig.body.model.bone("hips")
				var hit: HitInfo = HitInfo.from_move(ElementRegistry.get_element(&"earth").moves[Sim.SLOT_HEAVY], p[2], Vector2(0, 1))
				hit.damage = 5.0
				hit.lift = lift
				thrown.receive_hit(hit)
				var what: String = "%s thrown at %.0f%s" % [trade, lift, ", rolling up" if rolls else ""]
				var after: int = -1
				var first: StringName = &""
				var lowest: float = 9.0
				var was: float = rig.body.bones[hips].origin.y
				var jump: float = 0.0
				for i: int in 130:
					if rolls and thrown.fallen and thrown.vel.y < 0.0 and thrown.pos.y < 0.4 and after < 0:
						script_of(thrown).tap(InputRecord.MOBILITY)
					step(p[0])
					rig.advance()
					if after < 0 and i > 5 and thrown.pos.y <= 0.0:
						after = 0
						first = rig._state
					elif after >= 0:
						after += 1
					# Over the floor the fighter stands on: some dodges leap.
					var y: float = rig.body.bones[hips].origin.y
					if after > 0:
						jump = maxf(jump, absf(y - was))
						lowest = minf(lowest, y)
					was = y
					if after == 40:
						break
				eq(first, &"crash" if lift > Fighter.HARD_LANDING else &"land", what)
				check(jump < 0.2, "%s: the hips jump %.2f m in a tick" % [what, jump])
				if not rolls:
					check(lowest < 0.22 if lift > Fighter.HARD_LANDING else lowest > 0.26, "%s: hips down to %.2f m" % [what, lowest])
					eq(rig._state, &"free", "%s: and up again" % what)
				elif lift > Fighter.HARD_LANDING:
					check(thrown.status != Fighter.Status.HITSTUN, "%s: out of it" % what)


## A blow that goes past turns the head after whoever threw it, and only for
## a moment.
## Close to beaten, a fighter breathes hard: the head goes up and down
## clearly further and hangs lower, and it comes on over a second and a half,
## not at once.
func test_a_fighter_close_to_beaten_breathes_hard() -> void:
	for trade: StringName in TRADES:
		var p: Array = _duel(trade, 12.0)
		var rig: FighterRig = p[3][0]
		var head: int = rig.body.model.bone("head")
		var heights: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
		var jump: float = 0.0
		for i: int in 560:
			if i == 200:
				p[1].health = p[1].max_health * 0.1
			step(p[0])
			var was: float = rig.body.bones[head].origin.y
			rig.advance()
			var now: float = rig.body.bones[head].origin.y
			if i > 20:
				jump = maxf(jump, absf(now - was))
			if i >= 20 and i < 200:
				heights[0].append(now)
			elif i >= 380:
				heights[1].append(now)
		var far: Array[float] = []
		var middle: Array[float] = []
		for h: PackedFloat32Array in heights:
			var sorted: PackedFloat32Array = h.duplicate()
			sorted.sort()
			far.append(sorted[-1] - sorted[0])
			middle.append(sorted[sorted.size() / 2])
		check(far[1] > far[0] * 1.4, "%s: the head goes %.3f up and down, fresh %.3f" % [trade, far[1], far[0]])
		check(middle[1] < middle[0] - 0.02, "%s: and hangs at %.3f, fresh %.3f" % [trade, middle[1], middle[0]])
		check(jump < 0.012, "%s: never more than %.3f in a tick" % [trade, jump])


func test_a_near_miss_draws_a_glance() -> void:
	var p: Array = _duel(&"earth")
	var w: SimWorld = p[0]
	var rig: FighterRig = p[3][1]
	var a: Fighter = p[1]
	a.reset_for_round(Vector2(2.0, -0.6), Vector2(-1, 0))
	var head: int = rig.body.model.bone("head")
	# How far the face is turned from the way the fighter stands, to its left.
	var turned := func() -> float:
		var way: Vector3 = -(rig.body.bones[head].basis.z)
		return rad_to_deg(atan2(-way.x, -way.z))
	for i: int in 30:
		rig.advance()
	var before: float = turned.call()
	w.cue.emit(&"near_miss", rig.fighter.pos, &"earth", {"slot": rig.fighter.slot, "source": a.slot})
	var most: float = 0.0
	for i: int in FighterRig.GLANCE:
		rig.advance()
		most = maxf(most, absf(turned.call() - before))
	check(most > 12.0, "the head turns %.0f degrees" % most)
	for i: int in 60:
		rig.advance()
	near(turned.call(), before, 6.0, "and comes back")


## Seen on the first generated bodies: a ponytail that stood on end or curled
## into a bun, and a skirt that flipped up behind to the shoulders.
func test_hair_streams_and_skirts_hang_in_every_clip() -> void:
	for trade: StringName in TRADES:
		var body := RigBody.new()
		add_child(body)
		body.build(trade, SeatLooks.look(trade), SeatLooks.kit(trade))
		var head: int = body.model.bone("head")
		var hips: int = body.model.bone("hips")
		var tail: Dictionary = {}
		var skirts: Array[Dictionary] = []
		for chain: Dictionary in body.model.chains:
			var id: String = body.model.bone_names[int(chain["first"])]
			if id.begins_with("tail"):
				tail = chain
			elif body.model.bone_parents[int(chain["first"])] == hips and (chain.get("slide", Vector3.ZERO) as Vector3).z > 0.5:
				skirts.append(chain)
		check(not tail.is_empty() and not skirts.is_empty(), "%s: a tail of hair and a skirt behind" % trade)
		var high_tail: float = -1.0
		var high_skirt: float = -1.0
		var where_tail: String = ""
		var where_skirt: String = ""
		for id: StringName in RigLibrary.trade(trade):
			var clip: RigClip = RigLibrary.clip(trade, id)
			var laid: RigTrack = RigTrack.lay(clip, Vector3i(10, 3, 16)) if clip.beats else null
			var long: int = mini(29 if clip.beats else int(clip.length), 40)
			for k: int in long:
				var pose: RigPose = laid.pose(k) if clip.beats else clip.sample(float(k))
				body.step(pose, Transform3D.IDENTITY, k == 0)
				body.draw(pose)
				var up: Vector3 = body.bones[head].basis.y
				var end: int = int(tail["first"]) + int(tail["count"]) - 1
				var rise: float = (body.bones[end].origin - body.bones[int(tail["first"])].origin).dot(up)
				if rise > high_tail:
					high_tail = rise
					where_tail = "%s %d" % [id, k]
				for skirt: Dictionary in skirts:
					end = int(skirt["first"]) + int(skirt["count"]) - 1
					rise = (body.bones[end].origin - body.bones[int(skirt["first"])].origin).dot(body.bones[hips].basis.y)
					if rise > high_skirt:
						high_skirt = rise
						where_skirt = "%s %d" % [id, k]
		check(high_tail < 0.10, "%s: the tail goes %.2f m above its tie in %s" % [trade, high_tail, where_tail])
		check(high_skirt < 0.0, "%s: the back of the skirt goes %.2f m above the sash in %s" % [trade, high_skirt, where_skirt])


## Broken floor takes the colour of the floor it came from, so the effects
## have to know where the disc ends. The disc itself is painted by a shader.
func test_effects_know_where_the_disc_is() -> void:
	var code: String = (load("res://game/arena/paint/sand.gdshader") as Shader).code
	var found: RegExMatch = RegEx.create_from_string("uniform float disc = ([0-9.]+);").search(code)
	if check(found != null, "the shader names its disc"):
		near(EarthFx.DISC, float(found.get_string(1)), 0.001, "radius of the disc")
	var white: Array[Color] = EarthFx.floor_at(Vector3(0.0, 0.0, -4.8))
	var black: Array[Color] = EarthFx.floor_at(Vector3(0.0, 0.0, 4.8))
	check(white[0].get_luminance() > black[0].get_luminance() + 0.3, "a pale half and a dark one")
	eq(EarthFx.floor_at(Vector3(9.0, 0.0, 0.0)), EarthFx.PAVING_TONES, "sand outside")


func test_the_move_viewer_stands_in_the_arena() -> void:
	for trade: StringName in TRADES:
		var stage := MoveStage.new()
		add_child(stage)
		var takes: Array[MoveTake] = stage.build(trade, false)
		check(stage.yard is Quarrelstone, "%s: the real arena" % trade)
		check(takes.any(func(t: MoveTake) -> bool: return t.id == &"hit_back"), "%s: a hit from behind can be watched" % trade)
		for f: Fighter in [stage.fighter, stage.partner]:
			check(f.pos2().length() < EarthFx.DISC, "%s: in the open middle (%s)" % [trade, f.pos2()])
		stage.free()


## Whoever turns the viewer's camera into a pillar looks through it, as a
## player would, and does not sit in a red box.
func test_the_move_viewer_looks_through_stone() -> void:
	var stage := MoveStage.new()
	add_child(stage)
	stage.build(&"earth", false)
	var cam := OrbitCamera.new()
	stage.add_child(cam)
	stage.set_camera(cam)
	stage.select(stage.take_named(&"heavy"))
	cam.want_focus = MoveViewer.focus_of(stage)
	var inside: int = 0
	for far: float in [5.0, 7.0, 9.0, 11.0]:
		for turn: int in range(-180, 180, 4):
			cam.turn = turn
			cam.distance = far
			cam.snap()
			var eye := Vector2(cam.global_position.x, cam.global_position.z)
			for o: CollisionWorld.Obstacle in stage.world.collision.obstacles:
				if o.owner is Cover and o.blocks_at(cam.global_position.y) and o.off(eye) <= 0.0:
					inside += 1
					near(cam._sight._glass.get(o.owner.get_instance_id(), 0.0), 1.0, 0.001, "turned %d, %.0f m off: the stone round the camera is gone" % [turn, far])
	check(inside > 5, "the camera has been in stone %d times" % inside)
	cam.turn = 0.0
	cam.distance = 3.0
	cam.snap()
	check(cam._sight._glass.is_empty(), "with nothing in the way every stone is solid again")
	stage.free()


## A take is played through once, unseen, to measure it. The blows of that run
## must not jolt the picture as the take begins. And slowed down, the picture
## stays still for whoever studies the move.
func test_the_move_viewer_shakes_only_for_a_blow_that_is_seen() -> void:
	var stage := MoveStage.new()
	add_child(stage)
	stage.build(&"earth", false)
	stage.playing = false
	var cam := OrbitCamera.new()
	stage.add_child(cam)
	stage.set_camera(cam)
	stage.select(stage.take_named(&"heavy"))
	cam.want_focus = MoveViewer.focus_of(stage)
	var jolt: Callable = func() -> float:
		var rest: Vector3 = cam.global_position
		var most: float = 0.0
		for i: int in 12:
			stage.advance(1)
			cam.advance(Sim.DT)
			most = maxf(most, cam.global_position.distance_to(rest))
		return most
	cam.add_shake(0.4)
	cam.snap()
	near(jolt.call(), 0.0, 0.0001, "a shake from before the take began is gone")
	cam.add_shake(0.4)
	check(jolt.call() > 0.02, "a blow during the take shakes the picture")
	stage.speed = 0.25
	cam.snap()
	cam.add_shake(0.4)
	near(jolt.call(), 0.0, 0.0001, "slowed down, the picture stays still")
	stage.free()


## The shake used to hold for five ticks and then jump, 12 times a second,
## which stuttered beside fighters that move on every tick.
func test_the_move_viewer_sways_and_never_jumps() -> void:
	var cam := OrbitCamera.new()
	add_child(cam)
	cam.snap()
	cam.add_shake(0.5)
	var held: int = 0
	var furthest: float = 0.0
	var was: Vector3 = cam.global_position
	for i: int in 24:
		cam.advance(Sim.DT)
		var step: float = cam.global_position.distance_to(was)
		held += int(step < 0.0001)
		furthest = maxf(furthest, step)
		was = cam.global_position
	check(held == 0, "the picture moves on every tick, it held for %d" % held)
	check(furthest < 0.06, "%.3f m at most from one tick to the next" % furthest)
	cam.free()


## The slab of a heavy comes up in front of whoever it throws. It is what the
## move is about, so from outside it the viewer never looks through it.
func test_the_move_viewer_keeps_the_stone_a_move_raises() -> void:
	var stage := MoveStage.new()
	add_child(stage)
	stage.build(&"earth", false)
	stage.playing = false
	var cam := OrbitCamera.new()
	stage.add_child(cam)
	stage.set_camera(cam)
	stage.select(stage.take_named(&"heavy"))
	var slab: Cover = null
	for i: int in 60:
		stage.advance(1)
		for c: Cover in stage.world.covers():
			if c.kind == Cover.Kind.RAISED and c.state == Cover.State.WHOLE:
				slab = c
	check(slab != null, "a slab stands")
	cam.want_focus = MoveViewer.focus_of(stage)
	var hid: int = 0
	for turn: int in range(-180, 180, 4):
		cam.turn = turn
		cam.distance = 6.0
		cam.snap()
		hid += int(cam._sight.before_the_pair().has(slab.get_instance_id()))
		near(cam._sight._glass.get(slab.get_instance_id(), 0.0), 0.0, 0.001, "turned %d: it is solid" % turn)
	check(hid > 0, "though it stands before somebody from %d sides" % hid)
	stage.free()


## A blow turns back the shoulder it lands on, so the blows of a string look
## different on the one who takes them, and not three times the same.
func test_a_blow_turns_the_shoulder_it_lands_on() -> void:
	for trade: StringName in TRADES:
		var p: Array = _duel(trade, 1.8)
		var rig: FighterRig = p[3][0]
		for side: float in [-1.0, 1.0]:
			for i: int in 60:
				step(p[0])
				rig.advance()
			var rests: float = rig.motion.row[RigPose.TRUNK].y
			rig.motion.jolt(Vector3(0, 0, 1), 6.0, side)
			var most: float = 0.0
			for i: int in 8:
				step(p[0])
				rig.advance()
				var turned: float = rig.motion.row[RigPose.TRUNK].y - rests
				most = turned if absf(turned) > absf(most) else most
			# To the left is up.
			check(most * side < -4.0, "%s: struck on side %.0f the chest turns %.0f" % [trade, side, most])
		# In a string it is the hand that strikes that decides.
		var sides: Array[float] = []
		var note := func(e: CombatEvent) -> void:
			if e.type == CombatEvent.Type.HIT and e.target == (p[2] as Fighter).slot:
				sides.append((p[3][1] as FighterRig)._struck)
		(p[0] as SimWorld).combat_event.connect(note)
		for i: int in 90:
			if i % 6 == 0:
				script_of(p[1]).tap(InputRecord.LIGHT)
			step(p[0])
			for each: FighterRig in p[3]:
				each.advance()
		check(sides.size() >= 3, "%s: the string lands (%d blows)" % [trade, sides.size()])
		check(sides.has(1.0) and sides.has(-1.0), "%s: on both shoulders, %s" % [trade, sides])
