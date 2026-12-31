extends TestCase
## The Galewright's clips: that nothing a match can ask for is missing, and
## that a spin written into one leaves the body where it can carry on from.


func test_the_galewright_is_drawn_by_the_real_rig() -> void:
	eq(Array(RigFactory.missing(&"air")), [], "nothing is missing")
	var clips: Dictionary[StringName, RigClip] = RigLibrary.trade(&"air")
	for wanted: StringName in [&"air_threading_palms:2", &"air_threading_palms:3", &"air_updraft", &"air_circle_slip",
			&"air_tower_wind", &"intro", &"win", &"lose"]:
		check(clips.has(wanted), "has %s" % wanted)


func test_no_pose_reaches_past_the_arm() -> void:
	# Asking for more would only straighten the arm; a little over is a push.
	for clip: RigClip in RigLibrary.trade(&"air").values():
		for k: Dictionary in clip.keys:
			var pose: RigPose = k["pose"]
			check(maxf(pose.hand_l.length(), pose.hand_r.length()) < 0.60, "%s at %s" % [clip.name, k["at"]])


func test_a_spin_comes_out_in_the_stance() -> void:
	# After a whole turn the body stands as it did before, without unwinding:
	# once the move lets go, the hips never turn more than a few degrees a tick.
	for id: StringName in [&"air_mill_turn", &"air_tower_wind", &"dash", &"air_updraft"]:
		var body := RigMotion.new(&"air")
		var clip: RigClip = RigLibrary.clip(&"air", id)
		body.play(clip, Vector3i(20, 8, 25))
		var length: int = int(body.clip_length())
		for k: int in length:
			body.clip_at = k + 1
			body.legs_free = false
			body.tick()
		body.release()
		body.legs_free = true
		var was: float = 0.0
		for k: int in 40:
			body.tick()
			var now: float = body.row[RigPose.HIP_ROT].y
			if k > 0:
				check(absf(now - was) < 14.0, "%s unwinds: %.1f degrees on tick %d" % [id, now - was, k])
			was = now
		check(absf(was - AirClips.ready().hip_rot.y) < 20.0, "%s ends in the stance, hips at %.1f" % [id, was])
