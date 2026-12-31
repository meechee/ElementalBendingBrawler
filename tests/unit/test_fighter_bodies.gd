extends TestCase
## The four bodies: whole, dressed in colours that exist, and moving the way
## flesh and cloth do. How they are built is in docs/FIGHTER_BODIES.md.

const TRADES: Array[StringName] = [&"earth", &"water", &"air", &"fire"]


func _body(trade: StringName, seat: int = 0) -> RigBody:
	var body := RigBody.new()
	add_child(body)
	body.build(trade, SeatLooks.look(trade, seat), SeatLooks.kit(trade, seat))
	return body


func _idle(trade: StringName, changes: Dictionary = {}) -> RigPose:
	return RigPose.make(changes, RigLibrary.clip(trade, &"idle").sample(0.0))


func test_every_trade_has_a_body_with_all_its_joints() -> void:
	for trade: StringName in TRADES:
		var model: RigModel = RigModel.load_trade(trade)
		if not check(model != null, "%s has a model" % trade):
			continue
		for joint: StringName in RigSolver.NAMES:
			check(model.bone(joint) >= 0, "%s has a %s" % [trade, joint])
		for i: int in model.bone_parents.size():
			check(model.bone_parents[i] < i, "%s: %s comes after what it hangs from" % [trade, model.bone_names[i]])
		eq(model.fingers.size(), 30, "%s finger joints" % trade)
		eq(model.mesh.get_surface_count(), 1, "%s is one surface" % trade)
		check(model.pairs != null and model.field != null and model.faces != null, "%s has its three sheets" % trade)
		eq(model.shines.size(), model.regions.size(), "%s: one number a part" % trade)


func test_every_part_has_a_colour_and_the_second_seat_other_ones() -> void:
	for trade: StringName in TRADES:
		var first: RigBody = _body(trade)
		var second: RigBody = _body(trade, 1)
		var changed: int = 0
		for part: String in first.model.regions:
			check(first.colours[StringName(part)] != Color.MAGENTA, "%s: %s has a colour" % [trade, part])
			changed += 1 if first.colours[StringName(part)] != second.colours[StringName(part)] else 0
		check(changed >= 5, "%s: the second one looks different (%d parts)" % [trade, changed])
		var tunic: float = first.colours[&"tunic"].get_luminance() - second.colours[&"tunic"].get_luminance()
		check(absf(tunic) > 0.04, "%s: told apart by light and dark alone (%.2f)" % [trade, tunic])


## Neighbours on the skin follow nearly the same bones. When a body was cut to
## four bones a point, a raised thigh stepped by a centimetre: the difference
## between two neighbours went up to 0.24 there, and to 0.27 on the others.
func test_a_raised_thigh_does_not_step() -> void:
	for trade: StringName in TRADES:
		var model: RigModel = RigModel.load_trade(trade)
		check(model.mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS != 0, "%s: eight bones a point" % trade)
		var arrays: Array = model.mesh.surface_get_arrays(0)
		var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var tri: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var worst: float = 0.0
		var uneven: float = 0.0
		var seen: int = 0
		for t: int in range(0, tri.size() - 2, 3 * 7):
			var p: Vector3 = at[tri[t]]
			if p.y < 0.60 or p.y > 0.88 or p.distance_to(at[tri[t + 1]]) > 0.02:
				continue
			var a: Dictionary[int, float] = _follows(arrays, tri[t])
			if not a.keys().all(func(bone: int) -> bool: return a[bone] < 0.05 or _is_leg(model.bone_names[bone])):
				continue
			var b: Dictionary[int, float] = _follows(arrays, tri[t + 1])
			var sum: float = 0.0
			var apart: float = 0.0
			for bone: int in a:
				sum += a[bone]
				apart += absf(a[bone] - b.get(bone, 0.0))
			for bone: int in b:
				apart += 0.0 if a.has(bone) else b[bone]
			uneven = maxf(uneven, absf(sum - 1.0))
			worst = maxf(worst, apart * 0.5)
			seen += 1
		check(seen > 300, "%s: enough of the thighs looked at (%d)" % [trade, seen])
		near(uneven, 0.0, 0.01, "%s: the shares add up" % trade)
		check(worst < 0.215, "%s: no step in the skin (%.3f)" % [trade, worst])


func _is_leg(bone: String) -> bool:
	return bone.get_slice("_", 0) in ["hips", "spine", "groin", "ham", "thigh", "knee", "shin"]


func _follows(arrays: Array, point: int) -> Dictionary[int, float]:
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var out: Dictionary[int, float] = {}
	for k: int in 8:
		var w: float = weights[point * 8 + k]
		if w > 0.0:
			out[bones[point * 8 + k]] = out.get(bones[point * 8 + k], 0.0) + w
	return out


func test_a_hand_closes_over_a_few_ticks() -> void:
	var body: RigBody = _body(&"fire")
	var open: RigPose = _idle(&"fire", {"grip_r": &"palm"})
	var shut: RigPose = _idle(&"fire", {"grip_r": &"fist"})
	body.show_pose(open, true)
	var hand: int = body.model.bone("hand_r")
	var tip: int = body.model.bone("middle3_r")
	var reach := func() -> float: return body.bones[tip].origin.distance_to(body.bones[hand].origin)
	var spread: float = reach.call()
	body.show_pose(shut)
	var first: float = reach.call()
	for i: int in 10:
		body.show_pose(shut)
	var closed: float = reach.call()
	check(closed < spread * 0.75, "a fist is shorter than a palm (%.3f, %.3f)" % [closed, spread])
	check(first > closed + 0.005 and first < spread - 0.005, "one tick is part of the way (%.3f)" % first)


func test_cloth_lags_behind_and_comes_to_rest() -> void:
	for trade: StringName in TRADES:
		var body: RigBody = _body(trade)
		var pose: RigPose = _idle(trade)
		var tail: int = body.model.bone("tail0")
		var last: int = tail
		while last + 1 < body.model.bone_names.size() and body.model.bone_names[last + 1].begins_with("tail"):
			last += 1
		if not check(tail >= 0 and last > tail, "%s has a tail of hair" % trade):
			continue
		body.step(pose, Transform3D.IDENTITY, true)
		body.draw(pose)
		var still: Vector3 = body.bones[last].origin
		# Off forwards at a run: the hair streams out behind.
		for i: int in 20:
			body.step(pose, Transform3D(Basis.IDENTITY, Vector3(0, 0, -7.5 / 60.0 * i)))
		body.draw(pose)
		var streaming: Vector3 = body.bones[last].origin
		check(streaming.z > still.z + 0.03, "%s: hair streams behind a run (%.3f)" % [trade, streaming.z - still.z])
		var stop := Transform3D(Basis.IDENTITY, Vector3(0, 0, -7.5 / 60.0 * 19))
		for i: int in 150:
			body.step(pose, stop)
		body.draw(pose)
		check(body.bones[last].origin.distance_to(still) < 0.06, "%s: and hangs again (%.3f)" % [trade, body.bones[last].origin.distance_to(still)])


## Whatever a fighter does, no strand of cloth or hair comes apart.
func test_cloth_keeps_its_length() -> void:
	for trade: StringName in TRADES:
		var body: RigBody = _body(trade)
		var worst: float = 0.0
		for i: int in 60:
			var clip: RigClip = RigLibrary.clip(trade, &"run")
			var pose: RigPose = clip.sample(float(i))
			body.step(pose, Transform3D(Basis(Vector3.UP, i * 0.1), Vector3(sin(i * 0.3), 0, i * 0.1)), i == 0)
			body.draw(pose)
			for chain: Dictionary in body.model.chains:
				for k: int in range(1, int(chain["count"])):
					var b: int = int(chain["first"]) + k
					var long: float = body.model.bone_rests[b].distance_to(body.model.bone_rests[b - 1])
					worst = maxf(worst, absf(body.bones[b].origin.distance_to(body.bones[b - 1].origin) - long))
		near(worst, 0.0, 0.004, "%s: longest stretch of a strand" % trade)


func test_only_a_calm_face_blinks() -> void:
	var body: RigBody = _body(&"air")
	body.blink = true
	body.show_pose(_idle(&"air", {"expression": &"calm"}))
	eq(body.materials[0].get_shader_parameter(&"eyes"), RigBody.FACES[&"out"], "calm eyes shut")
	eq(body.materials[0].get_shader_parameter(&"brows"), RigBody.FACES[&"calm"], "and nothing else moves")
	body.show_pose(_idle(&"air", {"expression": &"shout"}))
	eq(body.materials[0].get_shader_parameter(&"eyes"), RigBody.FACES[&"shout"], "a shout does not")


func test_every_expression_in_the_clips_is_drawn() -> void:
	for trade: StringName in TRADES:
		for id: StringName in RigLibrary.trade(trade):
			var clip: RigClip = RigLibrary.clip(trade, id)
			for key: Dictionary in clip.keys:
				var pose: RigPose = key["pose"]
				check(RigBody.FACES.has(pose.expression), "%s %s: %s" % [trade, id, pose.expression])


func test_a_blow_rattles_the_one_it_lands_on() -> void:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"earth", Vector2(0, 1.2), -1, Vector2(0, -1))
	var b: Fighter = add_fighter(w, &"water", Vector2(0, -1.2), -1, Vector2(0, 1))
	var rigs: Array[FighterRig] = []
	for f: Fighter in [a, b]:
		var rig := FighterRig.new()
		rig.bind(f)
		rigs.append(rig)
	b.hit_pause = 6
	b.knock = Vector2(0, -4)
	var e := CombatEvent.new()
	e.type = CombatEvent.Type.HIT
	e.source = a.slot
	e.target = b.slot
	e.amount = 14.0
	w.combat_event.emit(e)
	var shifts := PackedFloat32Array()
	for i: int in 8:
		rigs[1].call(&"_shake")
		shifts.append((rigs[1].get(&"_rattle") as Vector3).z)
		b.hit_pause = maxi(0, b.hit_pause - 1)
	near(absf(shifts[0]), FighterRig.RATTLE[1], 0.002, "a heavy blow shifts the body")
	check(shifts[0] * shifts[1] < 0.0 and shifts[1] * shifts[2] < 0.0, "to the other side every tick %s" % str(shifts))
	check(absf(shifts[4]) < absf(shifts[0]) * 0.5, "less and less")
	near(shifts[7], 0.0, 0.0001, "and it is over with the pause")
	eq(rigs[0].get(&"_rattle_far"), 0.0, "whoever hit holds still")
