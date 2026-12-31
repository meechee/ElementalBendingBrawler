extends TestCase
## The Tidewright's clips: all there, all within a body's reach, and timed
## to the discs in the move file.


func test_the_trade_is_drawn_by_the_real_rig() -> void:
	eq(RigFactory.missing(&"water"), PackedStringArray(), "nothing missing")
	for clip_name: StringName in [&"water_running_line:2", &"water_running_line:3", &"water_high_water", &"water_slipstream", &"intro", &"win", &"lose"]:
		check(RigLibrary.has_clip(&"water", clip_name), "has %s" % clip_name)


func test_no_pose_asks_for_a_longer_arm() -> void:
	var clips: Dictionary[StringName, RigClip] = RigLibrary.trade(&"water")
	for clip_name: StringName in clips:
		for k: Dictionary in clips[clip_name].keys:
			var pose: RigPose = k["pose"]
			for hand: Vector3 in [pose.hand_l, pose.hand_r]:
				check(hand.length() <= 0.56, "%s at %s: a hand %.2f m from its shoulder" % [clip_name, k["at"], hand.length()])


func test_a_hand_flicks_as_each_disc_leaves() -> void:
	var data: MoveData = ElementRegistry.get_element(&"water").moves[Sim.SLOT_RANGED]
	var gap: float = float(data.params["interval"])
	var span: int = int((float(data.params["count"]) - 1.0) * gap) + data.active
	var timing := Vector3i(data.startup, span, data.recovery)
	var blows: Array[float] = []
	for k: Dictionary in RigLibrary.clip(&"water", data.id).keys:
		if k["ease"] == RigClip.Ease.HIT:
			blows.append(RigClip.tick_of(k["at"], timing))
	eq(blows.size(), int(data.params["count"]), "one flick a disc")
	for i: int in blows.size():
		check(absf(blows[i] - (data.startup + i * gap)) < 0.01, "flick %d on its tick" % (i + 1))
