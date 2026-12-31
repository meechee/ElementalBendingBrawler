extends TestCase
## The Emberwright's clips: all there, sound numbers, and the kicks really
## are kicks.


func _tick(name: StringName, timing: Vector3i, at: float) -> RigPose:
	return RigTrack.lay(RigLibrary.clip(&"fire", name), timing).pose(at)


func test_the_trade_is_complete() -> void:
	check(RigFactory.ready(&"fire"), "fire is drawn by the rig: %s" % ", ".join(RigFactory.missing(&"fire")))
	for id: StringName in [&"dash", &"fire_flue_jump", &"focus_burst", &"fire_firing_day", &"fire_bellows_combo:2", &"fire_bellows_combo:3", &"intro", &"win", &"lose"]:
		check(RigLibrary.has_clip(&"fire", id), "has %s" % id)


func test_every_tick_is_a_number() -> void:
	for id: StringName in RigLibrary.trade(&"fire"):
		var track: RigTrack = RigTrack.lay(RigLibrary.clip(&"fire", id), Vector3i(20, 10, 20))
		var sound: bool = true
		for k: int in int(track.length) + 1:
			for v: Vector3 in track.row(k):
				sound = sound and v.is_finite()
		check(sound, "%s is finite" % id)


func test_the_kicks_land_high_on_the_blow() -> void:
	var front: RigPose = _tick(&"fire_bellows_combo:3", Vector3i(10, 3, 15), 10.0)
	check(front.foot_r.y > 0.9 and front.foot_r.z > 0.6, "front kick is up and out: %s" % front.foot_r)
	var heel: RigPose = _tick(&"fire_kiln_door", Vector3i(25, 15, 23), 25.0)
	var out: Vector3 = heel.foot_r.rotated(Vector3.UP, deg_to_rad(-heel.turn))
	check(heel.foot_r.y > 0.9 and out.z > 0.6, "the heel is in front of the fighter on the blow: %s" % out)


func test_kiln_door_ends_facing_front() -> void:
	var track: RigTrack = RigTrack.lay(RigLibrary.clip(&"fire", &"fire_kiln_door"), Vector3i(25, 15, 23))
	var last: float = track.pose(track.length).turn
	check(absf(wrapf(last, -180.0, 180.0)) < 1.0, "a whole circle: %f" % last)
