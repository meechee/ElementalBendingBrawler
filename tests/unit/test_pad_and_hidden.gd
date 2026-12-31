extends TestCase
## What the player's hands and lower corner are told: the gamepad's motors,
## and that steam has them out of sight. How the shaking feels in a real pad
## is for a person to say.

var _felt: Array[Vector3] = []


func _feel(w: SimWorld, f: Fighter) -> PadFeel:
	_felt = []
	var feel: PadFeel = PadFeel.for_player(f, 0)
	feel.motors = func(_pad: int, weak: float, strong: float, time: float) -> void: _felt.append(Vector3(weak, strong, time))
	w.add_child(feel)
	return feel


func _blow(by: Fighter, on: Fighter, damage: float) -> void:
	var hit := HitInfo.new()
	hit.source = by.slot
	hit.damage = damage
	hit.direction = Vector2(1, 0)
	on.receive_hit(hit)


func test_a_blow_taken_is_heavier_in_the_hands_than_one_given() -> void:
	var w: SimWorld = make_world()
	var me: Fighter = add_fighter(w, &"earth", Vector2(0, 0))
	var them: Fighter = add_fighter(w, &"earth", Vector2(2, 0))
	var feel: PadFeel = _feel(w, me)
	_blow(me, them, 10.0)
	eq(_felt.size(), 1, "felt once")
	var gave: Vector3 = _felt[0]
	feel._now = Vector3.ZERO
	_blow(them, me, 10.0)
	eq(_felt.size(), 2, "and once more")
	check(_felt[1].y > gave.y and _felt[1].z > gave.z, "lower and longer")
	check(PadFeel.taken(20.0).y > PadFeel.taken(5.0).y, "a harder blow is felt harder")


func test_other_peoples_blows_are_not_felt() -> void:
	var w: SimWorld = make_world()
	var me: Fighter = add_fighter(w, &"earth", Vector2(9, 0))
	var a: Fighter = add_fighter(w, &"earth", Vector2(0, 0))
	var b: Fighter = add_fighter(w, &"earth", Vector2(2, 0))
	_feel(w, me)
	_blow(a, b, 10.0)
	eq(_felt.size(), 0, "nothing")


func test_a_light_tap_does_not_cut_a_hard_blow_short() -> void:
	var w: SimWorld = make_world()
	var feel: PadFeel = _feel(w, add_fighter(w, &"earth", Vector2(0, 0)))
	feel.give(PadFeel.BROKEN)
	feel.give(PadFeel.GUARDED)
	eq(_felt.size(), 1, "the hard one runs on")
	feel._process(1.0)
	feel.give(PadFeel.GUARDED)
	eq(_felt.size(), 2, "after it, the light one is felt")


func test_vibration_can_be_turned_off() -> void:
	var before: String = GraphicsSettings.save_path
	GraphicsSettings.save_path = "user://test_pad.cfg"
	PlayerSettings.load_all()
	var w: SimWorld = make_world()
	var feel: PadFeel = _feel(w, add_fighter(w, &"earth", Vector2(0, 0)))
	PlayerSettings.put(&"rumble", 0.0)
	feel.give(PadFeel.FINISHED)
	eq(_felt.size(), 0, "off is off")
	PlayerSettings.put(&"rumble", 0.5)
	feel.give(PadFeel.FINISHED)
	near(_felt[0].y, 0.5, 0.001, "half is half")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GraphicsSettings.save_path))
	GraphicsSettings.save_path = before
	PlayerSettings.load_all()
	PlayerSettings.apply()


func test_the_player_is_told_when_steam_hides_them() -> void:
	var w: SimWorld = make_world()
	var me: Fighter = add_fighter(w, &"water", Vector2(0, 0))
	add_fighter(w, &"fire", Vector2(9, 0))
	var meters := DuelMeters.new()
	meters.fighter = me
	add_child(meters)
	check(not meters.unseen(), "in the open")
	var r: GroundRules = w.ground.rules
	w.ground._add(Ground.Kind.STEAM, Vector2.ZERO, r.steam_radius, r.steam_ticks, 0)
	check(meters.unseen(), "in a cloud")
	me.shown_ticks = 5
	check(not meters.unseen(), "an attack gives them away")
	me.shown_ticks = 0
	w.fighters[1].set_pos2(Vector2(1.0, 0))
	check(not meters.unseen(), "so does somebody close")
	meters.free()
