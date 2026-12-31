class_name FollowCamera
extends Camera3D
## Third-person camera: behind and a little above one fighter, widening as
## the nearest opponent gets further away. Mouse or right stick turns it.
##
## Cover never moves the camera: whichever stone stands in the way goes glassy
## instead, so walking past one never makes the picture jump. It follows the
## fighter with some give, and a dash runs ahead of it before it catches up.
## For anything tall that is not cover the camera chooses, from a handful of boom angles and lengths, the one that
## keeps the fighter in sight with the least change. With their back to the
## rim it goes on back into the stands, which open up round it. An arena with
## a solid wall leaves it no room, and there it ends up above the fighter
## looking down. Whatever the boom does, the view is tilted so the fighter
## stays whole inside the frame.

const MOUSE_SENSITIVITY: float = 0.0028
const STICK_SPEED: float = 2.6
const BASE_DISTANCE: float = 3.6
const MAX_EXTRA: float = 1.2
const MIN_DISTANCE: float = 2.4
## The boom starts here above the fighter's feet, and the eye sits LIFT above
## the end of the boom.
const PIVOT_HEIGHT: float = 1.5
const LIFT: float = 0.05
## To the right of the fighter, so they stand left of the middle and the
## opponent is not behind their back.
const SHOULDER: float = 0.95
## The view looks at a point this far ahead of the fighter, this high.
const LOOK_AHEAD: float = 4.5
const LOOK_HEIGHT: float = 1.15
## An opponent this far ahead should stay on screen.
const VIEW_AHEAD: float = 7.0
## Room kept between the eye and any stone.
const CLEARANCE: float = 0.35
const HEAD: float = 1.9
const SHOULDERS: float = 1.4
## Half the fighter's depth front to back, arms included.
const BODY: float = 0.55
const MAX_ELEVATION: float = 1.2
## Keep the fighter this far inside the top and bottom of the frame.
const FRAME_MARGIN: float = 0.09
const LEAST_MARGIN: float = 0.03
## How fast a bend of the view to keep a fighter whole is given up again, a
## second.
const STRAIGHTENS: float = 7.0
## Boom angles and lengths tried each frame.
const ELEVATION_STEPS: int = 8
const DISTANCE_STEPS: int = 7
const FOV: float = 52.0
## With stone at the fighter's back the camera can only go up, so the lens
## widens to keep both the fighter and the fight ahead: fully WIDE with this
## little floor between eye and fighter (metres), plain FOV from the second.
const WIDE_FOV: float = 74.0
const WIDEST: float = 80.0
const WIDE_AT: Vector2 = Vector2(0.7, 2.6)
## With the lock on, how fast the view turns to the opponent (share a second)
## and the pitch it settles at.
const LOCK_TURN: float = 7.0
const LOCK_PITCH: float = -0.10
## Close in, the view swings this far round to the fighter's right (radians),
## so an opponent at arm's length stands beside them in the picture and not
## behind their back. Full from the first distance (metres), none from the
## second.
const LOCK_ASIDE: float = 0.40
const ASIDE_AT: Vector2 = Vector2(2.2, 6.5)
## Without the lock the view is the player's and nothing turns it. There the eye
## moves this much further out over the shoulder (metres) while an opponent close
## in front would be hidden by the player's own body: all of it from the first
## distance, none from the second, and at this pace.
const OPENS: float = 0.75
const OPENS_AT: Vector2 = Vector2(2.2, 4.6)
const OPENS_PACE: float = 6.0

## The camera goes past the rim only as far as it looks away from it: none of
## the way when it looks along the wall, all the way from the second share.
const INTO_STANDS: Vector2 = Vector2(0.25, 0.85)

## The camera comes after the fighter on a spring that never swings: this
## stiff, turns a second. At a walk it is a third of a metre behind, and a
## dash gets a metre and a half ahead of it.
const GIVE: float = 34.0
## For somebody coming at the camera it gives this much less, or it would nod
## to keep their feet in the picture.
const GIVE_WAY: float = 0.35
## Further than this in one go is a new place and not a move.
const NEW_PLACE: float = 5.0
## Share of the way the boom eases to its place each second.
const EASE: float = 8.0

## Where the eye slides along the inside of a rim that opens up, it keeps this
## far off it: the columns stand out from the wall.
const OFF_RIM: float = 0.85

## How glassy a stone in the way gets (0 to 1), and how fast (a second).
const GLASS: float = 0.87
## The nearer a stone is to the eye the more of the picture it fills, so from
## this many metres in it fades the rest of the way.
const FILLS_VIEW: float = 2.2
const GLASS_SPEED: float = 8.0
## The line round a stone is a dark shell behind it. Seen through the stone
## the shell would turn it black, so the ink is gone well before the stone is.
const INK_FIRST: float = 6.0
## Stone this close to the eye goes whether or not it stands before the
## fighter, or it is a wall of colour across half the picture: gone from the
## first distance, none of it from the second (metres).
const CLOSE_UP: Vector2 = Vector2(0.5, 1.9)
## Half of how wide a stone is, near enough, metres.
const STONE_HALF: float = 0.7
## Stone that is drawn and stands in nobody's way, and still hides them: nodes
## of this group, with their "height" in the meta.
const DRAWN_STONE: StringName = &"drawn_stone"

var target: Fighter
var world: SimWorld
## Gamepad index that turns the camera, or -1 for the mouse.
var pad: int = -1
var yaw: float = 0.0
var pitch: float = -0.10
## Turn to the opponent by itself. A player switches it with Tab, the middle
## mouse button or the right stick; a bot's camera always has it on.
var lock: bool = false
## A staged shot (see DuelDirector) takes over by this much, 0 to 1.
var stage: float = 0.0
var stage_eye: Vector3 = Vector3.ZERO
var stage_look: Vector3 = Vector3.ZERO
var stage_fov: float = FOV
## The two a staged shot is of, if it is of two: stone in front of them fades.
var stage_pair: Array[Fighter] = []
## The view has just jumped: what is in front is glassy at once, not soon.
var _jumped: bool = false

## Where the camera takes the fighter to be: them, a moment ago.
var _centre: Vector3 = Vector3.INF
var _centre_speed: Vector3 = Vector3.ZERO
## How fast the lock is turning the picture, radians a second.
var _turning: float = 0.0
var _want: float = BASE_DISTANCE
## How far the eye has moved out over the shoulder, and its speed.
var _open: float = 0.0
var _open_speed: float = 0.0
## How much further the view is bent than it would be, to keep them whole.
var _bent: float = 0.0
var _distance: float = BASE_DISTANCE
var _elevation: float = 0.25
var _room: float = 100.0
## Shakes, knocks and the lens at speed.
var feel := CameraFeel.new()
## Stone that is glassy now: its instance id -> how much.
var _glass: Dictionary[int, float] = {}


func _ready() -> void:
	fov = FOV
	far = 400.0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func follow(fighter: Fighter, sim_world: SimWorld) -> void:
	target = fighter
	world = sim_world
	yaw = atan2(-fighter.facing.x, -fighter.facing.y)
	_room = 100.0
	_turning = 0.0
	_jumped = true
	feel.rest()
	_place(1.0)


## Straight to the staged shot, as a cut and not a swing.
func cut_in() -> void:
	stage = 1.0
	_jumped = true


## A new round: the fighter is back at its start. Look the way it faces and
## take up the right boom at once, rather than easing there from wherever
## the last round ended.
func new_round() -> void:
	if target == null or not is_instance_valid(target):
		return
	follow(target, world)


func add_shake(amount: float) -> void:
	feel.shake(amount * PlayerSettings.value(&"shake"))


## A blow felt through the camera: the eye goes with it and swings back.
func add_knock(way: Vector3, metres: float) -> void:
	feel.knock(way, metres * PlayerSettings.value(&"shake"))


func add_kick(degrees: float) -> void:
	feel.kick(degrees)


# _input, not _unhandled_input: with the mouse captured the pointer sits in
# the middle of the screen, and a HUD control there must not eat the look.
func _input(event: InputEvent) -> void:
	if _wants_lock(event):
		lock = not lock
		return
	if pad >= 0 or not (event is InputEventMouseMotion):
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	var motion := event as InputEventMouseMotion
	var fast: float = MOUSE_SENSITIVITY * PlayerSettings.value(&"look_speed")
	yaw -= motion.relative.x * fast
	pitch = clampf(pitch - motion.relative.y * fast * _upright(), -0.9, 0.15)


## 1, or -1 for a player who likes up and down the other way round.
func _upright() -> float:
	return -1.0 if PlayerSettings.value(&"invert") > 0.5 else 1.0


func _wants_lock(event: InputEvent) -> bool:
	if not event.is_pressed() or event.is_echo():
		return false
	if pad >= 0:
		return event is InputEventJoypadButton and event.device == pad and event.button_index == JOY_BUTTON_RIGHT_STICK
	return (event is InputEventKey and event.keycode == KEY_TAB) \
		or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE)


## Whoever the lock is on, or null when the player looks about freely.
func locked_on() -> Fighter:
	if not lock or world == null or target == null or not is_instance_valid(target):
		return null
	return world.nearest_enemy(target, true)


## Turn towards whoever the fighter faces off with. Close in, small sideways
## steps swing the bearing a lot, so the turn is gentler there.
func _follow_opponent(delta: float) -> void:
	var enemy: Fighter = world.nearest_enemy(target, true) if world != null else null
	var off: Vector2 = enemy.pos2() - target.pos2() if enemy != null else Vector2.ZERO
	if off.length() < 0.6:
		# Nobody to turn to, or no telling which way: it runs out by itself.
		yaw += _turning * delta
		_turning *= exp(-LOCK_TURN * delta)
		return
	var turn: float = LOCK_TURN * clampf(off.length() / 4.0, 0.35, 1.0)
	var aside: float = LOCK_ASIDE * (1.0 - smoothstep(ASIDE_AT.x, ASIDE_AT.y, off.length()))
	# On a spring, like the eye: somebody dashing past swings the bearing
	# round at once, and the picture has to gather speed after it.
	var way: float = atan2(-off.x, -off.y) + aside
	var behind: float = wrapf(yaw - way, -PI, PI)
	var stiff: float = turn * 2.0
	var push: float = (_turning + stiff * behind) * delta
	_turning = (_turning - stiff * push) * exp(-stiff * delta)
	yaw = way + (behind + push) * exp(-stiff * delta)
	pitch = lerpf(pitch, LOCK_PITCH, clampf(delta * 3.0, 0.0, 1.0))


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	if lock:
		_follow_opponent(delta)
	else:
		_turning = 0.0
	if pad >= 0:
		var x: float = Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X)
		var y: float = Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y)
		if absf(x) > 0.2:
			yaw -= x * STICK_SPEED * PlayerSettings.value(&"look_speed") * delta
		if absf(y) > 0.2:
			pitch = clampf(pitch - y * STICK_SPEED * PlayerSettings.value(&"look_speed") * 0.6 * _upright() * delta, -0.9, 0.15)
	_feel(delta)
	_place(clampf(delta * EASE, 0.0, 0.99))
	_see_through(delta)


func _feel(delta: float) -> void:
	# The one who is thrown about must not take the camera along.
	var free: bool = target.status in [Fighter.Status.FREE, Fighter.Status.MOVE]
	var pace: float = target.walk_speed()
	var speed: float = Vector2(target.vel.x, target.vel.z).length()
	var gathering: bool = target.current_slot == Sim.SLOT_SIGNATURE and target.current != null \
		and target.current.phase() == 0
	feel.step(delta, (speed - pace) / maxf(pace * (Fighter.RUN_SCALE - 1.0), 0.1) if free else 0.0,
		target.current_slot == Sim.SLOT_MOBILITY, gathering)


## Stone between the eye and the fighter goes glassy, and is gone altogether
## while the eye is inside it. It clears once it is out of the way. Staged
## shots pick a spot with a clear view, so there it all turns solid, but for
## what comes up in front of the two in the picture afterwards.
func _see_through(delta: float) -> void:
	if world == null:
		return
	var in_way: Dictionary[int, float] = {}
	if stage <= 0.0:
		in_way = in_the_way()
	elif stage_pair.size() == 2:
		in_way = before_the_pair()
	if stage <= 0.0 or stage_pair.size() == 2:
		in_way.merge(_drawn_in_the_way())
	if stage > 0.0:
		# A knockout is looked at for two seconds, and a pillar is several blocks:
		# as glass they are a brown veil over the fighter it is all about.
		for id: int in in_way:
			in_way[id] = 1.0
	turn_glassy(in_way, 1.0 if _jumped else delta * GLASS_SPEED)
	_jumped = false


## Every stone a step of at most `most` nearer to how glassy it should be:
## its instance id -> 0 to 1. What is not named turns solid again.
func turn_glassy(in_way: Dictionary[int, float], most: float) -> void:
	for id: int in in_way:
		if not _glass.has(id):
			_glass[id] = 0.0
	for id: int in _glass.keys():
		var stone := instance_from_id(id) as Node3D
		if stone == null:
			_glass.erase(id)
			continue
		var amount: float = move_toward(_glass[id], in_way.get(id, 0.0), most)
		_glass[id] = amount
		for part: Node in stone.find_children("*", "GeometryInstance3D", true, false):
			(part as GeometryInstance3D).transparency = amount if part.name != &"Line" else minf(1.0, amount * INK_FIRST)
		if amount <= 0.0:
			_glass.erase(id)


## The stones that have to go glassy for the fighter to be seen from here:
## the cover's instance id -> how glassy.
func in_the_way() -> Dictionary[int, float]:
	var out: Dictionary[int, float] = _before(target.pos2(), 0.3)
	var eye := Vector2(global_position.x, global_position.z)
	var ahead := Vector2(-global_basis.z.x, -global_basis.z.z)
	for o: CollisionWorld.Obstacle in world.collision.obstacles:
		if o.owner is Cover and o.blocks_at(global_position.y - 0.4) and ahead.dot(o.center - eye) > 0.0:
			var close: float = 1.0 - smoothstep(CLOSE_UP.x, CLOSE_UP.y, o.off(eye))
			var id: int = o.owner.get_instance_id()
			if close > out.get(id, 0.0):
				out[id] = close
	return out


## The stones between the eye and somebody standing at `at`, `margin` metres
## wide to either side of the line.
func _before(at: Vector2, margin: float) -> Dictionary[int, float]:
	var out: Dictionary[int, float] = {}
	var eye := Vector2(global_position.x, global_position.z)
	# How far short of the fighter the line of sight leaves each stone: it is
	# lowest there, so that edge is the one that hides them.
	var short: Dictionary[CollisionWorld.Obstacle, float] = {}
	for hit: Array in world.collision.sweep_all(at, eye, margin):
		short[hit[1]] = clampf(float(hit[0]), 0.0, 1.0)
	for hit: Array in world.collision.sweep_all(eye, at, margin):
		var o: CollisionWorld.Obstacle = hit[1]
		if not o.owner is Cover:
			continue
		var sight: float = lerpf(Fighter.CHEST * 0.7, global_position.y, short.get(o, 0.0))
		if sight < o.height + 0.15:
			var off: float = float(hit[0]) * eye.distance_to(at)
			out[o.owner.get_instance_id()] = lerpf(1.0, GLASS, clampf(off / FILLS_VIEW, 0.0, 1.0))
	return out


## The same for a staged shot of two fighters: whatever stands in front of them
## or of the gap between them.
func before_the_pair() -> Dictionary[int, float]:
	var out: Dictionary[int, float] = {}
	for f: Fighter in stage_pair:
		out.merge(_before(f.pos2(), 0.5))
	for stone: Cover in world.covers():
		if stone.obstacle != null:
			var amount: float = _before_the_pair(stone.global_position)
			if amount > out.get(stone.get_instance_id(), 0.0):
				out[stone.get_instance_id()] = amount
	return out


func _before_the_pair(at: Vector3) -> float:
	var eye := Vector2(global_position.x, global_position.z)
	var a: Vector2 = stage_pair[0].pos2() - eye
	var b: Vector2 = stage_pair[1].pos2() - eye
	var middle: float = a.angle_to(b) * 0.5
	var off: Vector2 = Vector2(at.x, at.z) - eye
	var far: float = maxf(off.length(), 0.01)
	if far > minf(a.length(), b.length()) * 0.8 \
			or absf(a.rotated(middle).angle_to(off)) > absf(middle) + asin(minf(1.0, STONE_HALF / far)):
		return 0.0
	return lerpf(1.0, GLASS, clampf((far - STONE_HALF) / FILLS_VIEW, 0.0, 1.0))


## Pillars that come up in a move and sink again are only drawings, so the
## arena knows nothing of them.
func _drawn_in_the_way() -> Dictionary[int, float]:
	var out: Dictionary[int, float] = {}
	if not is_inside_tree():
		return out
	for node: Node in get_tree().get_nodes_in_group(DRAWN_STONE):
		var stone := node as Node3D
		var amount: float = 0.0
		if stage > 0.0:
			amount = _before_the_pair(stone.global_position)
		else:
			var at := Vector2(stone.global_position.x, stone.global_position.z)
			var eye := Vector2(global_position.x, global_position.z)
			var near: Vector2 = Geometry2D.get_closest_point_to_segment(at, eye, target.pos2())
			var along: float = near.distance_to(target.pos2()) / maxf(eye.distance_to(target.pos2()), 0.01)
			if near.distance_to(at) < STONE_HALF and along > 0.0 \
					and lerpf(Fighter.CHEST * 0.7, global_position.y, along) < float(stone.get_meta(&"height", 1.6)) + 0.15:
				amount = lerpf(1.0, GLASS, clampf((near.distance_to(eye) - STONE_HALF) / FILLS_VIEW, 0.0, 1.0))
		if amount > 0.0:
			out[stone.get_instance_id()] = amount
	return out


## Whether the eye goes where it likes and leaves it to the stone to clear.
static func _goes_glassy(o: CollisionWorld.Obstacle) -> bool:
	return o.owner is Cover


## Where a world point lands in the picture for a screen `aspect` (width over
## height): x and y from -1 to 1 across the frame, z the distance in front of
## the camera (negative when behind it).
func frame_point(point: Vector3, aspect: float) -> Vector3:
	var local: Vector3 = global_transform.affine_inverse() * point
	var depth: float = -local.z
	if depth <= 0.0001:
		return Vector3(0, 0, depth)
	var half: float = tan(deg_to_rad(fov) * 0.5)
	return Vector3(local.x / depth / (half * aspect), local.y / depth / half, depth)


## Come after the fighter, who is at `there` now. It neither starts nor stops
## with a jerk, however sudden the dash.
func _come_after(there: Vector3, delta: float) -> void:
	if _centre.distance_to(there) > NEW_PLACE or _centre == Vector3.INF:
		_centre = there
		_centre_speed = Vector3.ZERO
		return
	var left: float = delta
	while left > 0.0:
		var dt: float = minf(left, 1.0 / 240.0)
		left -= dt
		_centre_speed += ((there - _centre) * GIVE - _centre_speed * 2.0) * GIVE * dt
		_centre += _centre_speed * dt


## See OPENS. With `delta` below 0 it is there at once.
func _open_up(delta: float, back: Vector2, right: Vector2) -> void:
	var want: float = 0.0
	var enemy: Fighter = world.nearest_enemy(target, true) if world != null and not lock else null
	if enemy != null:
		var off: Vector2 = enemy.pos2() - target.pos2()
		var ahead: float = -off.dot(back)
		if ahead > 0.2:
			# Where the line from the eye to them passes the player, seen from
			# the usual place over the shoulder: beside the body or through it.
			var share: float = _distance / (_distance + ahead)
			var past: float = lerpf(SHOULDER, off.dot(right), share)
			want = OPENS * smoothstep(-0.80, -0.35, past) * (1.0 - smoothstep(0.45, 0.80, past)) \
				* (1.0 - smoothstep(OPENS_AT.x, OPENS_AT.y, off.length()))
			# Not further into the stands: there it would show their inside.
			var out: Vector2 = target.pos2() + back * _distance + right * SHOULDER
			var gone: float = out.length() - world.collision.arena_radius
			want *= 1.0 - smoothstep(-0.8, 0.4, gone) if out.dot(right) > 0.0 else 1.0
	if delta < 0.0:
		_open = want
		_open_speed = 0.0
		return
	var left: float = _open - want
	var push: float = (_open_speed + OPENS_PACE * left) * delta
	_open_speed = (_open_speed - OPENS_PACE * push) * exp(-OPENS_PACE * delta)
	_open = want + (left + push) * exp(-OPENS_PACE * delta)


func _place(blend: float) -> void:
	var body: Vector3 = target.get_global_transform_interpolated().origin if target.is_inside_tree() else target.pos
	if blend >= 1.0:
		_centre = Vector3.INF
	_come_after(body, blend / EASE)
	var want: float = BASE_DISTANCE
	if world != null:
		var near: Fighter = world.nearest_enemy(target, true)
		if near != null:
			want += clampf((near.pos2().distance_to(target.pos2()) - 5.0) * 0.2, 0.0, MAX_EXTRA)
	# Somebody who steps out of sight must not pull the camera in at once.
	_want = want if blend >= 1.0 else lerpf(_want, want, blend * 0.35)
	var back := Vector3(sin(yaw), 0, cos(yaw))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var centre: Vector3 = _centre + back * maxf(0.0, (body - _centre).dot(back)) * GIVE_WAY

	var boom: Vector3 = _solve(centre, back, right, -pitch, _want)
	# Tighten quickly so nothing is ever clipped; relax gently.
	var tighten: float = minf(1.0, blend * 2.5)
	var relax: float = 1.0 if blend >= 1.0 else blend * 0.6
	_elevation = lerpf(_elevation, boom.x, tighten if boom.x > _elevation else relax)
	_distance = lerpf(_distance, boom.y, tighten if boom.y < _distance else relax)
	# Stone the camera cannot see over stops it dead; it never passes through.
	_room = boom.z if boom.z < _room else lerpf(_room, boom.z, relax)
	var reach: float = minf(_distance * cos(_elevation), _room)
	_open_up(blend / EASE if blend < 1.0 else -1.0, Vector2(back.x, back.z), Vector2(right.x, right.z))
	# The over-the-shoulder offset closes up as the camera comes in.
	var shoulder: float = (SHOULDER + _open) * clampf(reach / 3.2, 0.0, 1.0)
	var eye: Vector3 = centre + right * shoulder + back * reach \
		+ Vector3.UP * (PIVOT_HEIGHT + _distance * sin(_elevation) + LIFT) + feel.push
	if world != null:
		# Never further out than the arena allows, never inside stone.
		var flat := Vector2(eye.x, eye.z)
		var limit: float = _reach_of(flat, Vector2(back.x, back.z))
		if flat.length() > limit:
			flat = flat.normalized() * limit
		if flat.length() < world.collision.arena_radius - CLEARANCE:
			flat = world.collision.resolve_circle(flat, CLEARANCE * 0.6, eye.y - CLEARANCE,
				world.collision.obstacles.filter(_goes_glassy))
		eye.x = flat.x
		eye.z = flat.y

	# Aim: at a point ahead of the fighter, then tilted as far as it takes to
	# keep the fighter's feet and head inside the frame.
	var forward: Vector3 = -back
	var look: Vector3 = centre + forward * LOOK_AHEAD + Vector3.UP * LOOK_HEIGHT
	var tilt: float = _tilt_to(eye, look, forward)
	var wide: float = lens(Vector2(eye.x - centre.x, eye.z - centre.z).dot(Vector2(back.x, back.z))) + feel.wider
	var half: float = deg_to_rad(wide) * 0.5
	# Twice: with room to spare for where the camera takes them to be, and with
	# next to none for where they are, so that somebody who jumps back at the
	# camera does not make it nod.
	tilt = _whole(tilt, eye, centre, forward, half, FRAME_MARGIN)
	# It bends as far as it has to at once, and straightens up at its leisure.
	# When they land the eye is still coming down after them, and the moment
	# their feet were back in the picture it jerked up by two degrees.
	var bent: float = _whole(tilt, eye, body, forward, half, LEAST_MARGIN) - tilt
	_bent = bent if blend >= 1.0 or absf(bent) > absf(_bent) else lerpf(_bent, bent, 1.0 - exp(-STRAIGHTENS * blend / EASE))
	tilt = _whole(tilt + _bent, eye, body, forward, half, LEAST_MARGIN)
	tilt = clampf(tilt, -1.54, 1.2)
	var turn: Vector3 = feel.tilt()
	var shift: Vector2 = feel.shift()
	eye += right * shift.x + Vector3.UP * shift.y
	tilt += turn.x
	var gaze: Vector3 = forward * cos(tilt) + Vector3.UP * sin(tilt)
	var view: float = minf(wide, WIDEST) - feel.kicked - feel.closer
	if stage > 0.0:
		var share: float = smoothstep(0.0, 1.0, stage)
		eye = eye.lerp(stage_eye, share)
		gaze = gaze.slerp((stage_look - stage_eye).normalized(), share).normalized()
		view = lerpf(view, stage_fov, share)
	fov = view
	global_position = eye
	look_at(eye + gaze)
	if feel.rattle > 0.0:
		rotate_object_local(Vector3.UP, turn.y)
		rotate_object_local(Vector3.BACK, turn.z)


## The tilt nearest to `tilt` that has a fighter standing at `at` whole in the
## picture. They are a body, not a line: from nearly overhead it is the back of
## the shoulders that leaves the bottom of the frame first, and the toes the
## top. So it is held by the front and back of the feet, the shoulders and the
## head.
static func _whole(tilt: float, eye: Vector3, at: Vector3, forward: Vector3, half: float, margin: float) -> float:
	var inside: float = atan(tan(half) * (1.0 - margin))
	var lowest: float = -INF
	var highest: float = INF
	for height: float in [0.0, SHOULDERS, HEAD]:
		for along: float in [-BODY, BODY]:
			var angle: float = _tilt_to(eye, at + forward * along + Vector3.UP * height, forward)
			lowest = maxf(lowest, angle - inside)
			highest = minf(highest, angle + inside)
	return clampf(tilt, lowest, highest) if lowest <= highest else (lowest + highest) * 0.5


## How far from the centre the eye may be, near `at` and looking away from
## `back`.
func _reach_of(at: Vector2, back: Vector2) -> float:
	var past: float = smoothstep(INTO_STANDS.x, INTO_STANDS.y, back.dot(at.normalized()))
	var off: float = lerpf(OFF_RIM, CLEARANCE, past) if world.collision.camera_room > 0.0 else CLEARANCE
	return world.collision.arena_radius - off + world.collision.camera_room * past


## The lens, in degrees, for an eye this far behind the fighter.
static func lens(away: float) -> float:
	return lerpf(WIDE_FOV, FOV, smoothstep(WIDE_AT.x, WIDE_AT.y, away))


## Angle above the horizon from `eye` to `point`, measured in the upright
## plane the camera looks along. Past straight down it keeps counting, so a
## point underneath and slightly behind is still an angle and not a flip.
static func _tilt_to(eye: Vector3, point: Vector3, forward: Vector3) -> float:
	var off: Vector3 = point - eye
	return atan2(off.y, off.dot(forward))


## The boom to use: x is its angle above the horizon, y its length, z how
## far back the eye may go before stone it cannot see over. Tries a handful
## of angles and lengths and keeps the cheapest, where raising the boom,
## shortening it, being stopped short and hiding the fighter's legs all cost
## something.
func _solve(centre: Vector3, back: Vector3, right: Vector3, wished: float, want: float) -> Vector3:
	if world == null:
		return Vector3(wished, want, want)
	var col: CollisionWorld = world.collision
	# The sight line runs from the fighter out to the eye over their shoulder.
	var from := Vector2(centre.x, centre.z)
	var back2 := Vector2(back.x, back.z)
	var length: float = want + 1.0
	var to: Vector2 = from + back2 * length + Vector2(right.x, right.z) * SHOULDER
	var hits: Array[Array] = col.sweep_all(from, to, CLEARANCE).filter(
		func(hit: Array) -> bool: return not _goes_glassy(hit[1]))
	hits.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	# Room behind the fighter before the eye is as far out as it may go.
	# Where the rim opens up there is always enough: along it the eye slides on
	# the inside of the wall instead of stopping short (see _place).
	var wall_room: float = length
	if col.camera_room <= 0.0:
		wall_room *= minf(CollisionWorld.exit_circle(from, to - from, _reach_of(to, back2)), 1.0)
	var best := Vector3(wished, want, wall_room)
	var best_cost: float = INF
	for ei: int in ELEVATION_STEPS:
		var e: float = minf(MAX_ELEVATION, wished + (MAX_ELEVATION - wished) * float(ei) / float(ELEVATION_STEPS - 1))
		for di: int in DISTANCE_STEPS:
			var d: float = maxf(MIN_DISTANCE, want * (1.0 - 0.1 * float(di)))
			var reach: float = d * cos(e)
			var eye_y: float = PIVOT_HEIGHT + d * sin(e) + LIFT
			var cost: float = (want - d) * 0.8 + (e - wished) * 4.5
			var room: float = wall_room
			var held: float = minf(reach, room)
			for hit: Array in hits:
				var at: float = float(hit[0]) * length
				if at >= held + CLEARANCE:
					break
				var top: float = (hit[1] as CollisionWorld.Obstacle).height
				var along: float = clampf(at / maxf(held, 0.01), 0.0, 1.0)
				# The sight line from the eye down to the top of the head,
				# where it meets this piece of cover.
				if minf(lerpf(HEAD, eye_y, along), eye_y) < top or eye_y < top + CLEARANCE:
					# Cannot see over it: the eye stops in front of it.
					room = maxf(0.0, at - 0.05)
					held = minf(held, room)
					break
				# Seen over the top: only the legs may be hidden.
				cost += maxf(0.0, top - lerpf(0.75, eye_y, along)) * 4.5
			cost += (reach - held) * 1.2
			# With the fighter kept in frame, how much of the fight ahead is
			# cut off at the top? A low eye right above them sees very little.
			var half: float = deg_to_rad(lens(held)) * 0.5
			var inside: float = atan(tan(half) * (1.0 - FRAME_MARGIN))
			var top_edge: float = atan2(-eye_y, held) + inside + half
			if held < 2.2:
				# Close in or overhead: does the whole body fit the lens?
				var low: float = INF
				var high: float = -INF
				for tall: float in [0.0, SHOULDERS, HEAD]:
					for along: float in [-BODY, BODY]:
						var angle: float = atan2(tall - eye_y, held + along)
						low = minf(low, angle)
						high = maxf(high, angle)
				cost += maxf(0.0, high - low - inside * 2.0) * 60.0
				top_edge = minf(top_edge, low + inside + half)
			cost += maxf(0.0, atan2(1.0 - eye_y, held + VIEW_AHEAD) - top_edge) * 12.0
			if cost < best_cost:
				best_cost = cost
				best = Vector3(e, d, room)
	return best
