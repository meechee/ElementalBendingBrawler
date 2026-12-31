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
		script_of(rig.fighter).held.move = Vector2(0, -1)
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
