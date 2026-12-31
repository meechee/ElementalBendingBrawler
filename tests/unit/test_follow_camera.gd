extends TestCase
## The player's camera must never lose the fighter it follows: not off the
## bottom of the frame, not behind cover, not from inside stone. Checked on
## 16:9 and on a 21:9 ultrawide.

const ASPECTS: Array[float] = [16.0 / 9.0, 21.0 / 9.0]
const EDGE: float = 0.95


func _camera(w: SimWorld, f: Fighter) -> FollowCamera:
	var cam := FollowCamera.new()
	add_child(cam)
	cam.follow(f, w)
	return cam


## Feet, head and both shoulders: the fighter's outline.
func _outline(f: Fighter) -> Array[Vector3]:
	var side := Vector3(-f.facing.y, 0, f.facing.x) * 0.45
	return [f.pos, f.pos + Vector3.UP * Fighter.HEIGHT,
		f.pos + Vector3.UP * 1.4 + side, f.pos + Vector3.UP * 1.4 - side]


func _in_frame(cam: FollowCamera, f: Fighter, what: String) -> bool:
	var ok: bool = true
	for aspect: float in ASPECTS:
		for p: Vector3 in _outline(f):
			var s: Vector3 = cam.frame_point(p, aspect)
			if s.z <= 0.0 or absf(s.x) > EDGE or absf(s.y) > EDGE:
				ok = false
				check(false, "%s: point %s lands at %s on a %.2f screen" % [what, p - f.pos, s, aspect])
	return ok


## True when the straight line from the eye to the top of the fighter's head
## passes through no cover.
func _head_in_sight(w: SimWorld, cam: FollowCamera, f: Fighter) -> bool:
	var eye: Vector3 = cam.global_position
	var head: Vector3 = f.pos + Vector3.UP * Fighter.HEIGHT
	for i: int in 41:
		var p: Vector3 = eye.lerp(head, float(i) / 40.0)
		if w.collision.obstacle_at(Vector2(p.x, p.z), 0.0, p.y) != null:
			return false
	return true


func _eye_is_free(w: SimWorld, cam: FollowCamera) -> bool:
	var eye: Vector3 = cam.global_position
	var flat := Vector2(eye.x, eye.z)
	return flat.length() <= w.collision.arena_radius and w.collision.obstacle_at(flat, 0.2, eye.y) == null


func test_open_floor_is_the_classic_view() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"water", Vector2.ZERO)
	var cam: FollowCamera = _camera(w, f)
	_in_frame(cam, f, "open floor")
	var eye: Vector3 = cam.global_position
	near(eye.z, 6.0, 0.5, "six metres behind")
	check(eye.y > 3.0 and eye.y < 5.0, "above head height, at %s" % eye.y)
	check(eye.x > 0.3, "over the right shoulder")
	# The fighter sits in the lower half, leaving the fight ahead in view.
	var chest: Vector3 = cam.frame_point(f.chest(), 16.0 / 9.0)
	check(chest.y < 0.0 and chest.y > -0.7, "fighter in the lower half, at %s" % chest.y)
	var ahead: Vector3 = cam.frame_point(Vector3(0, 1.0, -8.0), 16.0 / 9.0)
	check(ahead.z > 0.0 and absf(ahead.y) < 0.8, "an opponent eight metres ahead is on screen")


func test_back_against_the_cistern_wall() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"water", Vector2(0, w.collision.arena_radius - Fighter.RADIUS))
	var cam: FollowCamera = _camera(w, f)
	_in_frame(cam, f, "back to the wall")
	check(_eye_is_free(w, cam), "the eye stays inside the cistern, at %s" % cam.global_position)
	var ahead: Vector3 = cam.frame_point(Vector3(0, 1.0, f.pos.z - 6.0), 16.0 / 9.0)
	check(ahead.z > 0.0 and absf(ahead.y) < 1.0, "and still sees six metres ahead (%s)" % ahead)


func test_cover_right_behind_the_fighter() -> void:
	# [what, radius, height, metres behind]
	var cases: Array[Array] = [
		["pillar close", 0.75, 4.0, 1.4], ["pillar", 0.75, 4.0, 3.0], ["pillar far", 0.75, 4.0, 5.5],
		["boulder close", 0.95, 1.8, 1.5], ["boulder", 0.95, 1.8, 3.2],
		["raised rock", 0.6, 1.6, 1.2], ["brazier", 0.9, 1.3, 2.0],
	]
	for c: Array in cases:
		var w: SimWorld = make_world()
		w.collision.add_circle(Vector2(0.35, float(c[3])), float(c[1]), float(c[2]))
		var f: Fighter = add_fighter(w, &"water", Vector2.ZERO)
		var cam: FollowCamera = _camera(w, f)
		_in_frame(cam, f, c[0])
		check(_eye_is_free(w, cam), "%s: eye inside stone at %s" % [c[0], cam.global_position])
		check(_head_in_sight(w, cam, f), "%s: the fighter is hidden behind it" % c[0])
		w.free()
		cam.free()


func test_low_wall_behind_is_looked_over() -> void:
	var w: SimWorld = make_world()
	w.collision.add_box(Vector2(0, 2.0), Vector2(2.0, 0.4), 0.0, 1.2)
	var f: Fighter = add_fighter(w, &"water", Vector2.ZERO)
	var cam: FollowCamera = _camera(w, f)
	_in_frame(cam, f, "low wall")
	check(_head_in_sight(w, cam, f), "seen over the wall")
	near(cam.global_position.z, 6.0, 0.6, "and the camera did not come in for it")


func test_everywhere_on_the_quarrelstone() -> void:
	var w: SimWorld = make_world()
	var arena := Quarrelstone.new()
	add_child(arena)
	arena.build(w, false)
	var f: Fighter = add_fighter(w, &"water", Vector2.ZERO)
	var cam: FollowCamera = _camera(w, f)
	var places: int = 0
	var hidden: int = 0
	var bad: int = 0
	for ix: int in range(-8, 9):
		for iz: int in range(-8, 9):
			var at := Vector2(ix * 2.15, iz * 2.15)
			if at.length() > w.collision.arena_radius - Fighter.RADIUS:
				continue
			at = w.collision.resolve_circle(at, Fighter.RADIUS, 0.0)
			for turn: int in 8:
				var face := Vector2(0, -1).rotated(turn * TAU / 8.0)
				f.reset_for_round(at, face)
				cam.follow(f, w)
				places += 1
				if not _in_frame(cam, f, "at %s facing %s" % [at, face]) or not _eye_is_free(w, cam):
					bad += 1
				if not _head_in_sight(w, cam, f):
					hidden += 1
					check(false, "hidden at %s facing %s, eye %s" % [at, face, cam.global_position])
	check(places > 1200, "covered the floor (%d views)" % places)
	eq(bad, 0, "views that cut the fighter off or put the eye in stone")
	eq(hidden, 0, "views with the fighter hidden behind cover")


func test_a_whole_fight_never_loses_the_fighter() -> void:
	# The two cases the RTX 5080 check caught: seed 11, two and six fighters.
	for elements: Array in [[&"earth", &"water"], [&"earth", &"water", &"air", &"fire", &"earth", &"fire"]]:
		var typed: Array[StringName] = []
		typed.assign(elements)
		var m: BrawlMatch = make_match(bot_config(typed, 11))
		var f: Fighter = m.world.fighters[0]
		var cam: FollowCamera = _camera(m.world, f)
		var lost: int = 0
		for i: int in 900:
			m.step()
			f.sync_node()
			cam._place(0.13)
			if f.is_knocked_out():
				continue
			for p: Vector3 in _outline(f):
				var s: Vector3 = cam.frame_point(p, 16.0 / 9.0)
				if s.z <= 0.0 or absf(s.x) > 1.0 or absf(s.y) > 1.0:
					lost += 1
					break
		eq(lost, 0, "ticks with the fighter partly off screen, %d fighters" % typed.size())
		cam.free()
