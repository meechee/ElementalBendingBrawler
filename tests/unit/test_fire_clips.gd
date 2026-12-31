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


func test_the_flying_kick_is_out_when_the_rules_say_so() -> void:
	var jump: MoveData = load("res://game/elements/fire/moves/flue_jump.tres") as MoveData
	var out: int = jump.startup + int(jump.params["kick_from"])
	var kick: RigPose = _tick(&"fire_flue_jump:kick", Vector3i(jump.startup, jump.active, int(jump.params["kick_recovery"])), out)
	check(kick.foot_l.y > 0.9 and kick.foot_l.z > 0.7, "the leg is out on tick %d: %s" % [out, kick.foot_l])
	var plain: RigPose = _tick(&"fire_flue_jump", Vector3i(jump.startup, jump.active, jump.recovery), out)
	check(plain.foot_l.z < 0.4, "a plain jump stays folded: %s" % plain.foot_l)


## Presses the kick late in a jump, so that the clip changes with the body
## already in the air.
func test_a_clip_that_changes_mid_move_carries_on_from_there() -> void:
	var stage := MoveStage.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(stage)
	stage.build(&"fire")
	stage.playing = false
	stage.select(MoveTake.make(&"late", "late", "", 7.0).tap(10, InputRecord.MOBILITY).tap(25, InputRecord.LIGHT))
	var rig: FighterRig = stage._rigs[0]
	var kick: RigClip = RigLibrary.clip(&"fire", &"fire_flue_jump:kick")
	var foot: Vector3 = Vector3.ZERO
	var changed: bool = false
	for k: int in 40:
		if rig.motion.playing() != null and rig.motion.playing() != kick:
			# With nowhere to draw them no event is set off, so whatever is
			# marked as done after the change was marked by the change itself.
			rig.fx_root = null
		foot = rig.motion.row[RigPose.FOOT_L]
		stage.advance(1)
		if rig.motion.playing() == kick:
			changed = true
			break
	check(changed, "the late press picks the kick")
	check(rig.motion.row[RigPose.FOOT_L].distance_to(foot) < 0.35, "the leg swings out, it does not jump: %f" % rig.motion.row[RigPose.FOOT_L].distance_to(foot))
	eq(rig._fired.size(), kick.events.size(), "what the jump already set off is not set off again")
	stage.free()
