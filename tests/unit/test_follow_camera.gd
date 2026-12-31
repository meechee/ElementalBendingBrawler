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
## passes through no cover, or only through stone the camera turns glassy.
func _head_in_sight(w: SimWorld, cam: FollowCamera, f: Fighter) -> bool:
	var eye: Vector3 = cam.global_position
	var head: Vector3 = f.pos + Vector3.UP * Fighter.HEIGHT
	var glassy: Dictionary[int, float] = cam.in_the_way()
	for i: int in 41:
		var p: Vector3 = eye.lerp(head, float(i) / 40.0)
		var met: CollisionWorld.Obstacle = w.collision.obstacle_at(Vector2(p.x, p.z), 0.0, p.y)
		if met != null and not (met.owner is Cover and glassy.has(met.owner.get_instance_id())):
			return false
	return true


func _eye_is_free(w: SimWorld, cam: FollowCamera) -> bool:
	var eye: Vector3 = cam.global_position
	var flat := Vector2(eye.x, eye.z)
	if flat.length() > w.collision.arena_radius + w.collision.camera_room:
		return false
	var met: CollisionWorld.Obstacle = w.collision.obstacle_at(flat, 0.2, eye.y)
	# Inside a pillar is fine as long as the pillar is not drawn.
	return met == null or met.owner is Cover and cam.in_the_way().get(met.owner.get_instance_id(), 0.0) >= 1.0


func test_stone_in_the_way_goes_glassy_and_comes_back() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
	var behind: Cover = Cover.spawn_raised(w, Vector2(0.4, 2.2), 0.6, 1.6, 30.0, 720, 0)
	var beside: Cover = Cover.spawn_raised(w, Vector2(-3.0, 0.5), 0.6, 1.6, 30.0, 720, 0)
	for c: Cover in [behind, beside]:
		var drawn := MeshInstance3D.new()
		drawn.mesh = BoxMesh.new()
		c.add_child(drawn)
	var line: MeshInstance3D = Shapes.hull_instance(BoxMesh.new(), Color.BLACK)
	behind.get_child(-1).add_child(line)
	var cam: FollowCamera = _camera(w, f)
	near(cam.global_position.z, FollowCamera.BASE_DISTANCE, 0.3, "the camera stays where it was")
	check(cam.global_position.y < 2.4, "and does not climb over")
	# Not after a jump of the view, but as if it had come up there since.
	cam._jumped = false
	for i: int in 2:
		cam._see_through(1.0 / 60.0)
	check((behind.get_child(-1) as MeshInstance3D).transparency < 0.3, "it has only begun to fade")
	check(line.transparency >= 1.0, "and its dark shell is already gone, or it would turn black")
	for i: int in 30:
		cam._see_through(1.0 / 60.0)
	check((behind.get_child(-1) as MeshInstance3D).transparency >= FollowCamera.GLASS, "the stone in the way goes glassy")
	near((beside.get_child(-1) as MeshInstance3D).transparency, 0.0, 0.001, "the one beside does not")
	cam.yaw = PI * 0.5
	cam._place(1.0)
	for i: int in 30:
		cam._see_through(1.0 / 60.0)
	near((behind.get_child(-1) as MeshInstance3D).transparency, 0.0, 0.001, "out of the way it is stone again")
	cam.follow(f, w)
	cam.yaw = 0.0
	cam._place(1.0)
	cam._see_through(1.0 / 60.0)
	check((behind.get_child(-1) as MeshInstance3D).transparency >= FollowCamera.GLASS, "after a jump of the view it is glassy at once")


func test_stone_right_at_the_eye_goes_whatever_it_stands_before() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
	var cam: FollowCamera = _camera(w, f)
	var eye := Vector2(cam.global_position.x, cam.global_position.z)
	var near_by: Cover = Cover.spawn_raised(w, eye + Vector2(-1.2, -0.5), 0.6, 3.0, 30.0, 720, 0)
	var further: Cover = Cover.spawn_raised(w, eye + Vector2(-3.4, -1.5), 0.6, 3.0, 30.0, 720, 0)
	check(near_by.obstacle.off(eye) < 0.8 and near_by.obstacle.off(near_by.obstacle.center) < 0.0, "it is measured from its side")
	check(cam.in_the_way().get(near_by.get_instance_id(), 0.0) > 0.8, "beside the line of sight it still fills the picture, so it goes")
	check(not cam.in_the_way().has(further.get_instance_id()), "a few steps off it is stone")


func test_a_low_wall_the_fighter_hides_behind_fades_too() -> void:
	# The camera looks over it, and used to show a head and a lot of stone.
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"air", Vector2.ZERO)
	var wall := Cover.new()
	wall.kind = Cover.Kind.LOW_WALL
	add_child(wall)
	wall.obstacle = w.collision.add_box(Vector2(0, 0.9), Vector2(2.0, 0.4), 0.0, 1.2, wall)
	var cam: FollowCamera = _camera(w, f)
	check(cam.in_the_way().get(wall.get_instance_id(), 0.0) >= FollowCamera.GLASS, "it fades")
	f.reset_for_round(Vector2(0, -4), Vector2(0, -1))
	cam._place(1.0)
	eq(cam.in_the_way().size(), 0, "and is stone again once they have walked away from it")


func test_open_floor_is_the_classic_view() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"water", Vector2.ZERO)
	var cam: FollowCamera = _camera(w, f)
	_in_frame(cam, f, "open floor")
	var eye: Vector3 = cam.global_position
	near(eye.z, FollowCamera.BASE_DISTANCE, 0.5, "close behind")
	check(eye.y > 1.7 and eye.y < 2.4, "about head height, at %s" % eye.y)
	var tall: float = cam.frame_point(f.pos + Vector3.UP * Fighter.HEIGHT, 1.0).y - cam.frame_point(f.pos, 1.0).y
	check(tall * 0.5 > 0.38 and tall * 0.5 < 0.55, "the fighter fills %.0f%% of the height" % (tall * 50.0))
	check(eye.x > 0.3, "over the right shoulder")
	# The fighter sits in the lower half, leaving the fight ahead in view.
	var chest: Vector3 = cam.frame_point(f.chest(), 16.0 / 9.0)
	check(chest.y < 0.0 and chest.y > -0.7, "fighter in the lower half, at %s" % chest.y)
	var ahead: Vector3 = cam.frame_point(Vector3(0, 1.0, -8.0), 16.0 / 9.0)
	check(ahead.z > 0.0 and absf(ahead.y) < 0.8, "an opponent eight metres ahead is on screen")


func test_the_opponent_is_not_behind_your_own_back() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
	var cam: FollowCamera = _camera(w, f)
	for aspect: float in ASPECTS:
		var me: Vector3 = cam.frame_point(f.chest(), aspect)
		check(me.x < -0.1 and me.x > -0.45, "you stand left of the middle, at %.2f" % me.x)
		for gap: float in [3.0, 5.0, 9.0]:
			var head: Vector3 = cam.frame_point(Vector3(0, 1.65, -gap), aspect)
			var my_shoulder: Vector3 = cam.frame_point(f.pos + Vector3(Fighter.RADIUS * 0.8, 1.4, 0), aspect)
			var my_head: Vector3 = cam.frame_point(f.pos + Vector3(0, 1.85, 0), aspect)
			check(head.x > my_shoulder.x or head.y > my_head.y, "at %.0f m their head shows (%s, mine %s)" % [gap, head, my_head])


## The view is the player's: the eye moves over, nothing turns.
func test_close_in_the_free_view_opens_past_your_shoulder() -> void:
	for gap: float in [1.2, 1.8]:
		var w: SimWorld = make_world()
		var f: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
		var cam: FollowCamera = _camera(w, f)
		var far: float = cam.global_position.x
		var foe: Fighter = add_fighter(w, &"water", Vector2(0, -gap))
		var turned: float = cam.yaw
		var last: float = far
		var fastest: float = 0.0
		for i: int in 90:
			cam._process(1.0 / 60.0)
			fastest = maxf(fastest, absf(cam.global_position.x - last))
			last = cam.global_position.x
		near(cam.yaw, turned, 0.0001, "the view does not turn")
		check(cam.global_position.x > far + 0.5, "the eye moved over, %.2f m" % (cam.global_position.x - far))
		check(fastest < 0.05, "gently: %.3f m in a frame at most" % fastest)
		for aspect: float in ASPECTS:
			var chest: Vector3 = cam.frame_point(foe.chest(), aspect)
			var mine: Vector3 = cam.frame_point(f.pos + Vector3(Fighter.RADIUS * 0.6, 1.2, 0), aspect)
			check(chest.x > mine.x, "at %.1f m their chest shows past your side (%.2f, yours %.2f)" % [gap, chest.x, mine.x])
			check(cam.frame_point(f.chest(), aspect).x > -0.75, "and you stay well inside the picture")
		foe.pos = Vector3(-4.0, 0, -3.0)
		for i: int in 120:
			cam._process(1.0 / 60.0)
		near(cam.global_position.x, far, 0.05, "and back when they are in plain sight")
		cam.free()
		w.free()


func test_the_lock_turns_the_view_to_the_opponent_and_back_off() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
	var foe: Fighter = add_fighter(w, &"earth", Vector2(6, 0))
	var cam: FollowCamera = _camera(w, f)
	var key := InputEventKey.new()
	key.keycode = KEY_TAB
	key.pressed = true
	cam._input(key)
	check(cam.lock, "Tab switches it on")
	for i: int in 90:
		cam._process(1.0 / 60.0)
	var seen: Vector3 = cam.frame_point(foe.chest(), 16.0 / 9.0)
	check(seen.z > 0.0 and absf(seen.x) < 0.3, "the opponent is near the middle, at %s" % seen)
	cam._input(key)
	check(not cam.lock, "and off again")
	var yaw: float = cam.yaw
	foe.set_pos2(Vector2(-6, 0))
	for i: int in 30:
		cam._process(1.0 / 60.0)
	near(cam.yaw, yaw, 0.001, "the view is the player's again")


func test_locked_on_at_arms_length_the_opponent_stands_beside_the_fighter() -> void:
	# Straight ahead of each other, whoever is in front hides the other.
	for gap: float in [1.4, 2.0, 3.0]:
		var w: SimWorld = make_world()
		var f: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
		var foe: Fighter = add_fighter(w, &"earth", Vector2(0, -gap))
		var cam: FollowCamera = _camera(w, f)
		cam.lock = true
		for i: int in 120:
			cam._process(1.0 / 60.0)
		var mine: Vector3 = cam.frame_point(f.chest(), 16.0 / 9.0)
		var theirs: Vector3 = cam.frame_point(foe.chest(), 16.0 / 9.0)
		check(theirs.x - mine.x > 0.19, "at %.1f m they stand %.2f of half a screen to the right" % [gap, theirs.x - mine.x])
		check(absf(theirs.x) < 0.6, "and well inside it, at %.2f" % theirs.x)
		cam.free()
		w.free()


func test_a_staged_shot_takes_over_and_gives_back() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
	var cam: FollowCamera = _camera(w, f)
	var home: Vector3 = cam.global_position
	cam.stage_eye = Vector3(3, 1, -3)
	cam.stage_look = f.chest()
	cam.stage = 1.0
	cam._process(1.0 / 60.0)
	check(cam.global_position.distance_to(Vector3(3, 1, -3)) < 0.01, "the shot has the camera")
	cam.stage = 0.0
	cam._process(1.0 / 60.0)
	check(cam.global_position.distance_to(home) < 0.05, "and gives it back where it was")


func test_back_against_a_solid_wall() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"water", Vector2(0, w.collision.arena_radius - Fighter.RADIUS))
	var cam: FollowCamera = _camera(w, f)
	_in_frame(cam, f, "back to the wall")
	check(_eye_is_free(w, cam), "the eye stays inside the cistern, at %s" % cam.global_position)
	var ahead: Vector3 = cam.frame_point(Vector3(0, 1.0, f.pos.z - 6.0), 16.0 / 9.0)
	check(ahead.z > 0.0 and absf(ahead.y) < 1.0, "and still sees six metres ahead (%s)" % ahead)


func test_backing_into_the_rim_changes_nothing() -> void:
	# The Quarrelstone's stands open up round the camera, so a fighter who
	# backs against the rim, on foot or thrown, keeps the same view: it never
	# climbs overhead, never turns, and the eye moves only as they do.
	var w: SimWorld = make_world()
	var arena := Quarrelstone.new()
	add_child(arena)
	arena.build(w, false)
	var f: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
	for speed: float in [5.5, 16.0]:
		for spot: float in [0.0, 0.26, 0.52, 0.79]:
			for turn: float in [-0.7, 0.0, 0.7]:
				var out := Vector2(sin(spot), cos(spot))
				var r: float = 13.2
				f.reset_for_round(out * r, -out)
				var cam: FollowCamera = _camera(w, f)
				cam.yaw = spot + turn
				for i: int in 90:
					cam._place(0.13)
				var eye: Vector3 = cam.global_position
				var gaze: Vector3 = -cam.global_basis.z
				var level: float = gaze.y
				var furthest: float = 0.0
				var widest: float = 0.0
				while r < w.collision.arena_radius - Fighter.RADIUS:
					r += speed / Sim.TICK_RATE
					f.reset_for_round(out * r, -out)
					cam._place(0.13)
					furthest = maxf(furthest, eye.distance_to(cam.global_position))
					widest = maxf(widest, gaze.angle_to(-cam.global_basis.z))
					eye = cam.global_position
					gaze = -cam.global_basis.z
				var what: String = "%.1f m/s at %.2f turned %.1f" % [speed, spot, turn]
				check(furthest < speed / Sim.TICK_RATE + 0.05, "%s: the eye jumped %.2f m in a frame" % [what, furthest])
				check(rad_to_deg(widest) < 1.0, "%s: the view turned %.1f degrees in a frame" % [what, rad_to_deg(widest)])
				near(gaze.y, level, 0.05 if speed < 10.0 else 0.07, "%s: the view still looks level" % what)
				_in_frame(cam, f, what)
				cam.free()


func test_cover_right_behind_the_fighter() -> void:
	# [what, radius, height, metres behind]
	var cases: Array[Array] = [
		["pillar close", 0.75, 4.0, 1.4], ["pillar", 0.75, 4.0, 3.0], ["pillar far", 0.75, 4.0, 5.5],
		["boulder close", 0.95, 1.8, 1.5], ["boulder", 0.95, 1.8, 3.2],
		["raised rock", 0.6, 1.6, 1.2], ["low round stone", 0.9, 1.3, 2.0],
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


func test_walking_past_stone_never_moves_the_camera() -> void:
	# Side by side: the same walk with every kind of cover behind it, and on
	# an empty floor. The stone fades; the picture stays where it is.
	var paths: Array[PackedVector3Array] = []
	for stones: bool in [false, true]:
		var w: SimWorld = make_world()
		if stones:
			for spec: Array in [[Cover.Kind.BOULDER, 0.0, 1.8], [Cover.Kind.LOW_WALL, 4.0, 1.3], [Cover.Kind.PILLAR, 8.0, 3.4]]:
				var c := Cover.new()
				c.kind = spec[0]
				add_child(c)
				c.obstacle = w.collision.add_circle(Vector2(spec[1], 2.2), 0.95, spec[2], c)
		var f: Fighter = add_fighter(w, &"water", Vector2(-3.0, 0))
		var cam: FollowCamera = _camera(w, f)
		var path := PackedVector3Array()
		for i: int in 110:
			f.pos.x += 7.5 / Sim.TICK_RATE
			f.sync_node()
			cam._place(0.13)
			path.append(cam.global_position)
			if stones and not _eye_is_free(w, cam):
				check(false, "the eye is in stone that is drawn, at %s" % cam.global_position)
		paths.append(path)
		cam.free()
		w.free()
	var furthest: float = 0.0
	for i: int in paths[0].size():
		furthest = maxf(furthest, paths[0][i].distance_to(paths[1][i]))
	near(furthest, 0.0, 0.001, "metres the stone moved the camera")


func test_a_dash_gets_ahead_of_the_camera_and_it_comes_after() -> void:
	for way: Vector2 in [Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1)]:
		var w: SimWorld = make_world()
		var f: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
		var cam: FollowCamera = _camera(w, f)
		var start: Vector3 = cam.global_position
		var eyes: Array[Vector3] = [start, start]
		var jerk: float = 0.0
		var ahead: float = 0.0
		for i: int in 60:
			# Half a metre a tick from a standstill, for ten ticks.
			if i < 10:
				f.pos += Vector3(way.x, 0, way.y) * 0.5
				f.sync_node()
			cam._place(0.13)
			eyes.append(cam.global_position)
			jerk = maxf(jerk, (eyes[-1] - 2.0 * eyes[-2] + eyes[-3]).length())
			ahead = maxf(ahead, (f.pos - (cam.global_position - start)).length())
			_in_frame(cam, f, "dashing %s, tick %d" % [way, i])
		check(jerk < 0.24, "%s: the camera's own step changes by %.2f m in a frame at most" % [way, jerk])
		check(ahead > 0.6 and ahead < 1.5, "%s: they get %.2f m ahead of it" % [way, ahead])
		near(cam.global_position.distance_to(start + f.pos), 0.0, 0.02, "%s: and it is with them again" % way)
		cam.free()


## The camera bends to keep somebody who falls faster than it does in the
## picture. When they land it straightens up again, but not in one jerk.
func test_a_landing_does_not_jerk_the_view() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"fire", Vector2.ZERO)
	var cam: FollowCamera = _camera(w, f)
	cam._place(1.0)
	var fall: float = 9.0
	var up: float = 0.0
	var pitch: float = cam.rotation.x
	var worst: float = 0.0
	var most: float = 0.0
	var level: float = pitch
	for i: int in 90:
		up = maxf(up + fall * Sim.DT, 0.0)
		fall -= 26.0 * Sim.DT
		f.pos = Vector3(0, up, 0)
		f.position = f.pos
		f.reset_physics_interpolation()
		cam._place(0.13)
		worst = maxf(worst, absf(rad_to_deg(cam.rotation.x - pitch)))
		most = maxf(most, absf(rad_to_deg(cam.rotation.x - level)))
		pitch = cam.rotation.x
	check(most > 1.0, "it does bend, by %.1f degrees" % most)
	check(worst < 0.8, "but never more than %.2f degrees in a tick" % worst)
	near(rad_to_deg(pitch), rad_to_deg(level), 0.3, "and is back where it was")


func test_low_wall_behind_is_looked_over() -> void:
	var w: SimWorld = make_world()
	w.collision.add_box(Vector2(0, 2.0), Vector2(2.0, 0.4), 0.0, 1.2)
	var f: Fighter = add_fighter(w, &"water", Vector2.ZERO)
	var cam: FollowCamera = _camera(w, f)
	_in_frame(cam, f, "low wall")
	check(_head_in_sight(w, cam, f), "seen over the wall")
	near(cam.global_position.z, FollowCamera.BASE_DISTANCE, 0.6, "and the camera did not come in for it")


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
	# Fights the RTX 5080 checks caught, each run past the tick that failed:
	# seed 11 (the first check), then seeds 6, 9 and 10, where the fighter
	# passes just in front of a pillar or backs onto the cistern wall and the
	# camera ends up nearly overhead. [fighters, seed, ticks]
	var fights: Array[Array] = [[2, 11, 900], [6, 11, 900], [2, 6, 600], [6, 6, 500], [2, 9, 600], [2, 10, 1200]]
	var six: Array[StringName] = [&"earth", &"water", &"air", &"fire", &"earth", &"fire"]
	for fight: Array in fights:
		var typed: Array[StringName] = six.slice(0, int(fight[0]))
		var m: BrawlMatch = make_match(bot_config(typed, int(fight[1])))
		var f: Fighter = m.world.fighters[0]
		var cam: FollowCamera = _camera(m.world, f)
		# As the match does: a new round puts them back at their start.
		m.round_started.connect(func(_number: int) -> void: cam.new_round())
		var lost: int = 0
		var first: String = ""
		for i: int in int(fight[2]):
			m.step()
			f.sync_node()
			cam._place(0.13)
			if f.is_knocked_out():
				continue
			var out: bool = false
			for aspect: float in ASPECTS:
				for p: Vector3 in _outline(f):
					var s: Vector3 = cam.frame_point(p, aspect)
					if s.z <= 0.0 or absf(s.x) > 1.0 or absf(s.y) > 1.0:
						out = true
						if first == "":
							first = "tick %d, point %s at %s" % [i, p - f.pos, s]
			if out:
				lost += 1
		eq(lost, 0, "ticks with the fighter partly off screen, %d fighters, seed %d (%s)" % [fight[0], fight[1], first])
		cam.free()


func test_from_overhead_the_whole_body_stays_in_frame() -> void:
	# Tall cover right behind the fighter leaves the camera nowhere to go but
	# up. Looking nearly straight down, the back of the shoulders is the
	# first thing to leave the frame, whichever way the fighter is turned.
	for gap: float in [0.1, 0.3, 0.6]:
		for turn: int in 8:
			var w: SimWorld = make_world()
			var facing: Vector2 = Vector2.from_angle(TAU * turn / 8.0)
			var f: Fighter = add_fighter(w, &"air", Vector2.ZERO, -1, facing)
			var cam: FollowCamera = _camera(w, f)
			# The camera sits behind the fighter at +Z; the pillar goes there.
			cam.yaw = 0.0
			w.collision.add_circle(Vector2(0, Fighter.RADIUS + gap + 0.75), 0.75, 4.0)
			for i: int in 90:
				cam._place(0.13)
			_in_frame(cam, f, "pillar %.1f m behind, turned %d eighths" % [gap, turn])
			check(_eye_is_free(w, cam), "the eye is not inside the pillar")
			cam.free()
			w.free()


func test_a_new_round_never_loses_the_fighter() -> void:
	# A round ends wherever the fighter fell, with the camera wherever the
	# player was looking, and the next begins at the start with the cistern
	# wall behind. The view has to be whole on the very first frame, at 60
	# and at 160 frames a second.
	var m: BrawlMatch = make_match(bot_config([&"earth", &"fire"] as Array[StringName], 3))
	var f: Fighter = m.world.fighters[0]
	var start: Vector2 = f.pos2()
	var face: Vector2 = f.facing
	var lost: int = 0
	var first: String = ""
	for blend: float in [0.05, 0.13]:
		for spot: Vector2 in [Vector2.ZERO, Vector2(0, 8), Vector2(-9, -9), Vector2(15, 2), start + Vector2(1.5, 0)]:
			for turn: int in 8:
				var cam: FollowCamera = _camera(m.world, f)
				f.pos = Vector3(spot.x, 0, spot.y)
				f.sync_node()
				cam.yaw = TAU * turn / 8.0
				for i: int in 90:
					cam._place(blend)
				f.reset_for_round(start, face)
				cam.new_round()
				for i: int in 60:
					cam._place(blend)
					for aspect: float in ASPECTS:
						for p: Vector3 in _outline(f):
							var s: Vector3 = cam.frame_point(p, aspect)
							if s.z <= 0.0 or absf(s.x) > 1.0 or absf(s.y) > 1.0:
								lost += 1
								if first == "":
									first = "from %s turned %d, frame %d, point %s at %s" % [spot, turn, i, p - f.pos, s]
				# And it looks the way the fighter faces: at the middle.
				if blend > 0.1 and turn == 4:
					var ahead: Vector3 = cam.frame_point(Vector3(0, 1, 0), ASPECTS[0])
					check(ahead.z > 0.0 and absf(ahead.x) < 0.5, "the middle of the arena is ahead, at %s" % ahead)
				cam.free()
	eq(lost, 0, "points off screen in the first second of a round (%s)" % first)


func test_stone_that_comes_up_in_front_of_a_staged_pair_fades() -> void:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"earth", Vector2(-2.0, 0.0))
	var b: Fighter = add_fighter(w, &"water", Vector2(2.0, 0.0))
	var cam: FollowCamera = _camera(w, a)
	cam.stage = 1.0
	cam.stage_eye = Vector3(0, 1.2, 7.0)
	cam.stage_look = Vector3(0, 1.0, 0)
	cam.stage_pair.append_array([a, b])
	cam._place(1.0)
	var before: Cover = Cover.spawn_raised(w, Vector2(0.0, 3.0), 0.6, 1.6, 30.0, 720, 0)
	var behind: Cover = Cover.spawn_raised(w, Vector2(0.0, -2.0), 0.6, 1.6, 30.0, 720, 0)
	var out: Dictionary[int, float] = cam.before_the_pair()
	check(out.get(before.get_instance_id(), 0.0) >= FollowCamera.GLASS, "the one in front fades")
	check(not out.has(behind.get_instance_id()), "the one behind them stays stone")
	# Several blocks of glass one behind the other would be a veil over the pair.
	for i: int in 30:
		cam._see_through(1.0 / 60.0)
	for part: Node in before.find_children("*", "GeometryInstance3D", true, false):
		near((part as GeometryInstance3D).transparency, 1.0, 0.001, "and is gone altogether")


func test_a_pillar_that_is_only_drawn_does_not_hide_the_fighter() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
	var cam: FollowCamera = _camera(w, f)
	var pillar := Node3D.new()
	pillar.set_meta(&"height", 1.6)
	pillar.add_to_group(FollowCamera.DRAWN_STONE)
	add_child(pillar)
	pillar.global_position = Vector3(0.3, 0, 1.6)
	check(cam._drawn_in_the_way().has(pillar.get_instance_id()), "it fades while it stands between")
	pillar.global_position = Vector3(0.3, 0, -1.6)
	check(cam._drawn_in_the_way().is_empty(), "and not on the far side")


func test_the_lock_gathers_speed_after_somebody_who_dashes_past() -> void:
	var w: SimWorld = make_world()
	var f: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
	var them: Fighter = add_fighter(w, &"air", Vector2(0, -6))
	var cam: FollowCamera = _camera(w, f)
	cam.lock = true
	for i: int in 120:
		cam._follow_opponent(1.0 / 160.0)
	them.set_pos2(Vector2(6, 0))
	var before: float = cam.yaw
	var speeds: Array[float] = []
	for i: int in 160:
		var was: float = cam.yaw
		cam._follow_opponent(1.0 / 160.0)
		speeds.append(absf(cam.yaw - was) * 160.0)
	check(speeds[0] < speeds.max() * 0.3, "it does not start at full speed (%.1f of %.1f)" % [speeds[0], speeds.max()])
	var jump: float = 0.0
	for i: int in range(1, speeds.size()):
		jump = maxf(jump, absf(speeds[i] - speeds[i - 1]))
	check(jump < speeds.max() * 0.3, "and never jumps on the way (%.2f)" % jump)
	near(absf(angle_difference(cam.yaw, before)), PI * 0.5, 0.05, "and is there within a second")
