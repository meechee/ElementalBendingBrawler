extends TestCase
## Nothing of a body is in one place in one picture and somewhere else in the
## next: arms swing round their shoulders, a spin takes the legs and the arms
## along, what comes next grows out of what was, and only a new round is a cut.

const TRADES: Array[StringName] = [&"earth", &"water", &"air", &"fire"]


## A fighter on the open floor with nobody near, the body on and running.
func _alone(trade: StringName) -> Array:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, trade, Vector2(0, 8), -1, Vector2(0, -1))
	script_of(f).held.aim = Vector2(0, -1)
	var rig := FighterRig.new()
	rig.bind(f)
	return [w, f, rig]


## Straight from one side of the shoulder to the other, a hand comes past the
## joint itself, and an arm that is out at its length turns over there in a
## single tick.
func test_an_arm_swings_round_its_shoulder() -> void:
	var ways: Array = [
		["from behind to the front", Vector3(0.10, -0.20, -0.40), Vector3(-0.05, 0.0, 0.48)],
		["from one side to the other", Vector3(0.46, 0.05, 0.02), Vector3(-0.40, 0.0, 0.10)],
		["from over the head to the hip", Vector3(0.05, 0.48, 0.05), Vector3(0.05, -0.46, 0.02)],
		["exactly round", Vector3(0.0, 0.0, 0.45), Vector3(0.0, 0.0, -0.45)],
	]
	var row: PackedVector3Array = RigPose.new().row()
	for way: Array in ways:
		var a: Vector3 = way[1]
		var b: Vector3 = way[2]
		var mid: Vector3 = RigPose.half_way(a, b, RigPose.easy(row, 1))
		var whole: float = 0.0
		var most: float = 0.0
		var close: float = 9.0
		var was: Vector3 = a
		for k: int in 20:
			var now: Vector3 = RigPose.swing(a, b, mid, (k + 1) / 20.0)
			whole += was.distance_to(now)
			most = maxf(most, was.distance_to(now))
			close = minf(close, now.length())
			was = now
		check(was.distance_to(b) < 0.001, "%s: it gets there" % way[0])
		check(close > minf(a.length(), b.length()) - 0.01, "%s: the arm stays as long as it was (%.2f)" % [way[0], close])
		check(most < whole / 20.0 * 1.8, "%s: no part of the way in a rush (%.3f of %.2f)" % [way[0], most, whole])


## In a spin the hands go round with the chest. The short way seen from the
## front would often be against it.
func test_an_arm_goes_round_with_a_spin() -> void:
	var a := Vector3(0.10, 0.0, 0.46)
	var b := Vector3(0.10, 0.10, 0.44)
	var row: PackedVector3Array = RigPose.new().row()
	for spin: float in [200.0, -300.0, 360.0]:
		var mid: Vector3 = RigPose.half_way(a, RigPose.about(b, -spin), RigPose.easy(row, 1))
		check(RigPose.swing_round(a, b, mid, spin, 0.0).distance_to(a) < 0.001, "it sets off from where it is")
		check(RigPose.swing_round(a, b, mid, spin, 1.0).distance_to(b) < 0.001, "and gets there")
		var turned: float = 0.0
		for k: int in 40:
			var p: Vector3 = RigPose.swing_round(a, b, mid, spin, k / 40.0)
			var q: Vector3 = RigPose.swing_round(a, b, mid, spin, (k + 1) / 40.0)
			turned += rad_to_deg(Vector2(p.x, p.z).angle_to(Vector2(q.x, q.z)))
		check(turned * spin > 0.0 and absf(turned) > 300.0, "a spin of %d takes the arm the same way round, by %.0f" % [spin, turned])


## Trunk and legs wound against each other: that is what a spin over running
## legs looked like. Lights, stamps and lunges go on borrowing the run.
func test_a_spin_keeps_its_own_legs() -> void:
	check(RigLibrary.clip(&"air", &"air_mill_turn").spins(), "the mill turn goes right round")
	check(not RigLibrary.clip(&"earth", &"earth_masons_three").spins(), "a light does not")
	var p: Array = _alone(&"air")
	var rig: FighterRig = p[2]
	var free: int = 0
	var spun: int = 0
	for i: int in 70:
		script_of(p[1]).held.move = Vector2(0, -1)
		if i == 30:
			script_of(p[1]).tap(InputRecord.HEAVY)
		step(p[0])
		rig.advance()
		if rig._state == &"move":
			spun += 1
			free += 1 if rig.motion.legs_free else 0
	check(spun > 10, "it was thrown on the run (%d ticks)" % spun)
	eq(free, 0, "ticks of it over the legs of the run")


## The rules face a fighter somewhere else in one tick. The body gets there
## soon, without a jerk on the way, and does not swing past by much.
func test_a_turning_body_has_weight() -> void:
	for turn: float in [14.0, 60.0, 170.0]:
		var m := RigMotion.new(&"water")
		m.place(Vector3.ZERO, 0.0)
		m.seen()
		m.legs_free = false
		m.play(RigLibrary.clip(&"water", &"guard"))
		var was: float = 0.0
		var pace: float = 0.0
		var jerk: float = 0.0
		var over: float = 0.0
		for i: int in 40:
			m.facing = 0.0 if i < 10 else turn
			m.clip_at += 1.0
			m.tick()
			jerk = maxf(jerk, absf(m._yaw - was - pace))
			pace = m._yaw - was
			was = m._yaw
			over = maxf(over, m._yaw - turn)
		check(absf(m._yaw - turn) < 1.0, "round by %d: there half a second later (%.1f)" % [turn, m._yaw])
		check(jerk < 5.0 + turn * 0.17, "round by %d: no faster by more than %.1f degrees from one tick to the next" % [turn, jerk])
		check(over < 3.0, "round by %d: past it by %.1f degrees" % [turn, over])


## A guard that comes from far off, with the body still turning, takes a few
## ticks longer. Its arms used to cross 0.7 m in one of them.
func test_a_guard_from_far_off_takes_a_little_longer() -> void:
	for trade: StringName in TRADES:
		var guard: RigClip = RigLibrary.clip(trade, &"guard")
		var ready: PackedVector3Array = RigLibrary.clip(trade, &"idle").keys[0]["pose"].row()
		var far: PackedVector3Array = ready.duplicate()
		far[RigPose.HAND_L] = Vector3(-0.15, -0.25, -0.38)
		far[RigPose.HAND_R] = Vector3(0.15, -0.25, -0.38)
		var by: RigTrack = RigTrack.lay(guard, Vector3i(10, 3, 12), 1.0, ready, RigMotion._blank())
		var late: RigTrack = RigTrack.lay(guard, Vector3i(10, 3, 12), 1.0, far, RigMotion._blank(), null, 0.0, 90.0)
		check(late.length >= by.length, "%s: from far off it is not hurried (%.1f, from the stance %.1f)" % [trade, late.length, by.length])
		check(late.length - guard.length <= RigTrack.LATER + 0.01, "%s: and at most %.0f ticks late" % [trade, RigTrack.LATER])
	# An attack is on the clock of the rules, however far its hands have to come.
	var light: RigClip = RigLibrary.clip(&"fire", &"fire_bellows_combo")
	var from: PackedVector3Array = light.keys[0]["pose"].row()
	from[RigPose.HAND_R] = Vector3(0.15, -0.25, -0.40)
	var blow: RigTrack = RigTrack.lay(light, Vector3i(9, 3, 12), 1.0, from, RigMotion._blank(), null, 0.0, 170.0)
	near(blow._when[blow._hard.find(1)], 9.0, 0.001, "a blow lands on its tick")


## Whoever is hit is at their fastest as the blow lands.
func test_a_struck_body_gives_at_once() -> void:
	var hit: RigClip = RigLibrary.clip(&"earth", &"hit_heavy")
	var from: PackedVector3Array = RigLibrary.clip(&"earth", &"idle").keys[0]["pose"].row()
	var slow: RigTrack = RigTrack.lay(hit, Vector3i(10, 3, 12), 1.0, from, RigMotion._blank())
	var fast: RigTrack = RigTrack.lay(hit, Vector3i(10, 3, 12), 1.0, from, RigMotion._blank(), null, FighterRig.RECOIL)
	var first: float = fast.row(1.0)[RigPose.TRUNK].distance_to(from[RigPose.TRUNK])
	check(first > slow.row(1.0)[RigPose.TRUNK].distance_to(from[RigPose.TRUNK]) * 1.5, "the chest goes by %.1f degrees in the first tick" % first)


## While a blow holds everyone still the body goes on by a hair. When it lets
## go, the body does not go back for the ticks it is ahead.
func test_a_body_never_steps_back_after_a_blow_lands() -> void:
	# The lights of the other two are thrown, and hold nobody.
	for trade: StringName in [&"water", &"fire"]:
		var w: SimWorld = make_world()
		var a: Fighter = add_fighter(w, trade, Vector2(0, 1.0), -1, Vector2(0, -1))
		var b: Fighter = add_fighter(w, &"earth", Vector2(0, -1.0), -1, Vector2(0, 1))
		script_of(a).held.aim = Vector2(0, -1)
		script_of(b).held.aim = Vector2(0, 1)
		var rig := FighterRig.new()
		rig.bind(a)
		var held: int = 0
		var back: float = 0.0
		var was: float = 0.0
		script_of(a).tap(InputRecord.LIGHT)
		for i: int in 30:
			step(w)
			rig.advance()
			if a.current == null:
				break
			held += 1 if a.hit_pause > 0 else 0
			back = maxf(back, was - rig.clip_tick)
			was = rig.clip_tick
		check(held > 0, "%s: the blow lands and holds" % trade)
		check(back <= 0.001, "%s: the clip never runs backwards (%.2f)" % [trade, back])


## A new round puts everyone back where they began. That is a cut. The feet
## used to stay behind, thirteen metres away, for ten ticks.
func test_a_new_round_does_not_drag_the_feet_across_the_floor() -> void:
	for clip: StringName in [&"", &"guard", &"down"]:
		var m := RigMotion.new(&"earth")
		m.place(Vector3.ZERO, 0.0)
		m.seen()
		if clip != &"":
			m.legs_free = false
			m.play(RigLibrary.clip(&"earth", clip))
		for i: int in 12:
			m.clip_at += 1.0
			m.tick()
			m.seen()
		m.at = Vector3(0, 0, 13.0)
		m.facing = 180.0
		m.clip_at += 1.0
		m.tick()
		check(m.cut, "%s: a cut" % clip)
		var worst: float = 0.0
		for i: int in 6:
			for f: RigFeet.Foot in m.feet.feet:
				worst = maxf(worst, Vector2(f.at.x, f.at.z - 13.0).length())
			m.seen()
			m.clip_at += 1.0
			m.tick()
		check(worst < 1.2, "%s: both feet are under the body (%.2f m)" % [clip, worst])


## Hit while a stone or a wave holds them, a body is off at 16 m/s from one
## tick to the next. Legs that were in the air go with it.
func test_legs_in_the_air_go_along_with_a_throw() -> void:
	for trade: StringName in TRADES:
		var m := RigMotion.new(trade)
		m.place(Vector3.ZERO, 0.0)
		m.seen()
		m.legs_free = false
		m.sliding = true
		m.skating = true
		m.play(RigLibrary.clip(trade, &"hit_heavy"))
		for i: int in 8:
			m.clip_at += 0.5
			m.tick()
		m.play(RigLibrary.clip(trade, &"flung_down"))
		var most: float = 0.0
		for i: int in 5:
			var was: PackedVector3Array = m.row
			m.vel = Vector3(0, 0, 16.0)
			m.at += m.vel * Sim.DT
			m.clip_at += 1.0
			m.tick()
			for k: int in 2:
				most = maxf(most, was[RigPose.FOOT_L + k].distance_to(m.row[RigPose.FOOT_L + k]))
		check(most < 0.30, "%s: no foot is left behind for a tick (%.2f m)" % [trade, most])
