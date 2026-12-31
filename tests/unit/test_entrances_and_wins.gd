extends TestCase
## The scenes a body plays when nobody is steering it: an entrance, which
## comes with a cut of the camera, and a win, which does not.

const TRADES: Array[StringName] = [&"earth", &"water", &"air", &"fire"]


func _body(trade: StringName) -> FighterRig:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, trade, Vector2(0, 2), -1, Vector2(0, -1))
	script_of(f).held.aim = Vector2(0, -1)
	var rig := FighterRig.new()
	rig.bind(f)
	return rig


## One tick. The furthest a hand, a foot or the head went in it.
func _tick(rig: FighterRig) -> float:
	var was: Array[Vector3] = _parts(rig)
	step(rig.fighter.world)
	rig.advance()
	var now: Array[Vector3] = _parts(rig)
	var most: float = 0.0
	for i: int in was.size():
		most = maxf(most, was[i].distance_to(now[i]))
	return most


func _parts(rig: FighterRig) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for part: StringName in [&"head", &"hand_l", &"hand_r", &"foot_l", &"foot_r"]:
		out.append(rig.body.global_transform * rig.body.bones[rig.body.model.bone(part)].origin)
	return out


## The camera has cut to the fighter in the same frame. What it shows is the
## entrance already, and not the stance for one more picture.
func test_an_entrance_is_there_with_the_cut() -> void:
	for trade: StringName in TRADES:
		var rig: FighterRig = _body(trade)
		for i: int in 20:
			_tick(rig)
		check(rig.perform(&"intro"), "%s has an entrance" % trade)
		var most: float = 0.0
		for i: int in 3:
			most = maxf(most, _tick(rig))
		check(most < 0.12, "%s: no jump after the cut (%.2f)" % [trade, most])
		for i: int in rig.scene_length(&"intro") + 30:
			most = maxf(most, _tick(rig))
		eq(rig._state, &"free", "%s: and then it stands ready" % trade)


## Nobody cuts away for a win at the end of a round. It grows out of the
## stance.
func test_a_win_grows_out_of_the_stance() -> void:
	for trade: StringName in TRADES:
		var rig: FighterRig = _body(trade)
		for i: int in 20:
			_tick(rig)
		check(rig.perform(&"win"), "%s has a win" % trade)
		var most: float = 0.0
		for i: int in 12:
			most = maxf(most, _tick(rig))
		check(most < 0.30, "%s: no jump into it (%.2f)" % [trade, most])


## The winner may still be in the middle of the last blow, or on the run. The
## scene waits for that to end, and nothing is cut short for it.
func test_a_win_waits_for_the_last_blow() -> void:
	for trade: StringName in TRADES:
		var rig: FighterRig = _body(trade)
		script_of(rig.fighter).tap(InputRecord.HEAVY)
		for i: int in 6:
			_tick(rig)
		eq(rig._state, &"move", "%s: in the middle of a blow" % trade)
		check(rig.perform(&"win"), "%s will win" % trade)
		var broken: bool = false
		var began: int = -1
		for i: int in 160:
			_tick(rig)
			var busy: bool = rig.fighter.status == Fighter.Status.MOVE
			broken = broken or busy and rig._state != &"move"
			if began < 0 and String(rig._state).begins_with("win"):
				began = i
		check(not broken, "%s: the blow is seen to its end" % trade)
		check(began > 0, "%s: and the win comes after it" % trade)
		rig.perform(&"")
		# Away from the stone a Stonewright has just raised in front.
		script_of(rig.fighter).held.move = Vector2(0, 1)
		for i: int in 20:
			_tick(rig)
		rig.perform(&"win")
		for i: int in 5:
			_tick(rig)
		eq(rig._state, &"free", "%s: a runner runs on" % trade)
		script_of(rig.fighter).held.move = Vector2.ZERO
		for i: int in 40:
			_tick(rig)
		check(String(rig._state).begins_with("win"), "%s: and wins once standing" % trade)


## The last pose of a win is held for as long as the player looks at it. It
## breathes meanwhile, harder after a close fight; the hands stay on the hip
## or the knee they rest on, and the feet where they stand.
func test_a_held_win_is_alive() -> void:
	for trade: StringName in TRADES:
		var heaves: Array[float] = []
		for health: float in [1.0, 0.1]:
			var rig: FighterRig = _body(trade)
			rig.fighter.health = rig.fighter.max_health * health
			for i: int in 20:
				_tick(rig)
			rig.perform(&"win")
			for i: int in int(RigLibrary.clip(trade, &"win").length) + 60:
				_tick(rig)
			var from: Array[Vector3] = _parts(rig)
			var far: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
			var low: float = from[0].y
			var high: float = from[0].y
			var most: float = 0.0
			for i: int in 400:
				most = maxf(most, _tick(rig))
				var now: Array[Vector3] = _parts(rig)
				for k: int in now.size():
					far[k] = maxf(far[k], now[k].distance_to(from[k]))
				low = minf(low, now[0].y)
				high = maxf(high, now[0].y)
			heaves.append(high - low)
			check(far[0] > 0.03, "%s at %.1f: the head moves %.3f" % [trade, health, far[0]])
			check(maxf(far[1], far[2]) < 0.05, "%s at %.1f: the hands stay (%.3f, %.3f)" % [trade, health, far[1], far[2]])
			check(maxf(far[3], far[4]) < 0.01, "%s at %.1f: the feet stay (%.3f, %.3f)" % [trade, health, far[3], far[4]])
			check(most < 0.012, "%s at %.1f: and nothing jumps (%.3f)" % [trade, health, most])
		check(heaves[1] > heaves[0] * 1.5, "%s: out of breath the head goes %.3f up and down, fresh %.3f" % [trade, heaves[1], heaves[0]])


## What the scenes have drawn round the fighters, still there. Dust and a
## cracked floor are the arena's.
func _drawn_by(rig: FighterRig) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for child: Node in rig.fighter.world.get_children():
		if child is FxHandTrail or child is FxCoil or child is FxSetStone or child is FxSand:
			if not child.is_queued_for_deletion():
				out.append(child as Node3D)
	return out


## One tick of the scene and of what it draws. True when any of it can be
## seen.
func _tick_drawn(rig: FighterRig) -> bool:
	_tick(rig)
	Stepped.tick_override += 1
	var seen: bool = false
	for fx: Node3D in _drawn_by(rig):
		fx._process(0.0)
		if fx.is_queued_for_deletion():
			continue
		for part: Node in fx.get_children():
			var mi := part as MeshInstance3D
			seen = seen or fx is FxSetStone or mi != null and mi.visible and mi.mesh != null
	# A fighter's fire is one drawing that stays for as long as they do; what
	# counts is whether anything burns in it.
	for child: Node in rig.fighter.world.get_children():
		if child is FlameField:
			(child as FlameField).draw_now()
			seen = seen or (child as FlameField).visible
	return seen


## Whoever comes on, and whoever wins, does it with their element, and it
## does not outstay the scene: not when it runs to its end, and not when it is
## cut short.
func test_everyone_comes_on_and_wins_with_their_element() -> void:
	Stepped.tick_override = 300
	for trade: StringName in TRADES:
		for scene: StringName in [&"intro", &"win"]:
			var rig: FighterRig = _body(trade)
			for i: int in 10:
				_tick_drawn(rig)
			rig.perform(scene)
			var long: int = int(RigLibrary.clip(trade, scene).length)
			var seen: int = 0
			for i: int in long:
				seen += int(_tick_drawn(rig))
			check(seen >= 35, "%s, %s: its element is there for %d ticks" % [trade, scene, seen])
			for i: int in 60:
				_tick_drawn(rig)
			var left: Array[Node3D] = _drawn_by(rig)
			check(left.all(func(fx: Node3D) -> bool: return fx is FxSetStone), "%s, %s: %d things outstay it" % [trade, scene, left.size()])
			rig.perform(&"")
			for i: int in 10:
				_tick_drawn(rig)
			# Again, and this time it is broken off while it burns.
			rig.perform(scene)
			for i: int in long:
				if _tick_drawn(rig) and _drawn_by(rig).any(func(fx: Node3D) -> bool: return fx is FxHandTrail or fx is FxCoil):
					break
			rig.perform(&"")
			for i: int in 40:
				_tick_drawn(rig)
			left = _drawn_by(rig)
			check(left.is_empty(), "%s, %s: broken off, %d things stay behind" % [trade, scene, left.size()])
	Stepped.tick_override = -1


## Sand off the hands falls to the floor and is gone in it. Nothing of it
## hangs in front of the fighter.
func test_sand_off_the_hands_falls() -> void:
	Stepped.tick_override = 300
	var sand: FxSand = FxSand.make(1.0, 4, 1.1)
	add_child(sand)
	var ticks: int = 0
	var was: float = 0.1
	while ticks < 120:
		Stepped.tick_override += Stepped.FX_TICKS
		ticks += Stepped.FX_TICKS
		sand._process(0.0)
		if sand.is_queued_for_deletion():
			break
		var at: float = (sand.get_child(0) as Node3D).position.y
		check(at < was, "it goes on falling, %.2f after %.2f" % [at, was])
		was = at
	check(was < -1.1, "down to the floor, %.2f" % was)
	check(ticks < 50, "in %d ticks" % ticks)
	sand.free()
	Stepped.tick_override = -1


## Water is led by the palm: it begins at the hand, trails after it as one
## smooth line of one length, and once let go of it comes down on the floor.
func test_water_hangs_from_the_palm() -> void:
	Stepped.tick_override = 300
	for scene: StringName in [&"intro", &"win"]:
		var rig: FighterRig = _body(&"water")
		for i: int in 10:
			_tick_drawn(rig)
		rig.perform(scene)
		var cord: FxSceneTrail = null
		var off: float = 0.0
		var longest: float = 0.0
		var sharpest: float = 0.0
		var lowest: float = INF
		var held: int = 0
		for i: int in int(RigLibrary.clip(&"water", scene).length):
			_tick_drawn(rig)
			if cord == null:
				for fx: Node3D in _drawn_by(rig):
					cord = fx as FxSceneTrail if fx is FxSceneTrail else cord
			if cord == null:
				continue
			if not is_instance_valid(cord) or cord.is_queued_for_deletion():
				break
			var loose: bool = Stepped.tick() >= cord._ends - cord._drop
			for which: int in cord._cords.size():
				var at: PackedVector3Array = cord._cords[which]
				var long: float = 0.0
				for k: int in range(1, at.size()):
					long += at[k].distance_to(at[k - 1])
					# At the palm it is hinged, and on the floor it lies as it fell.
					if not loose and k > 5 and at[k].y > 0.06 and Stepped.tick() > cord._began + int(FxSceneTrail.DRAWN_OUT):
						sharpest = maxf(sharpest, rad_to_deg((at[k] - at[k - 1]).angle_to(at[k - 1] - at[k - 2])))
				longest = maxf(longest, long)
				for p: Vector3 in at:
					lowest = minf(lowest, p.y)
				if not loose:
					held += 1
					off = maxf(off, at[0].distance_to(rig.point(cord.bones[which])))
		check(held > 80, "%s: both hands lead water for %d ticks" % [scene, held / 2])
		check(off < 0.12, "%s: it begins at the hand (%.2f)" % [scene, off])
		check(longest > 0.8 and longest < 1.35, "%s: %.2f long" % [scene, longest])
		check(sharpest < 50.0, "%s: no sharp corner in it (%.0f degrees)" % [scene, sharpest])
		check(lowest > 0.0 and lowest < 0.06, "%s: it comes down on the floor and stays above it (%.2f)" % [scene, lowest])
	Stepped.tick_override = -1
