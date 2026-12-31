class_name OverviewCamera
extends Camera3D
## Shared camera for when no single fighter owns the screen: several players
## on one machine, bot-only matches and screenshots. It frames everyone still
## standing inside the part of the screen the HUD leaves free: it comes as
## close as it can while every fighter, head to foot, stays below the band of
## cards along the top and inside the other three edges.

## Degrees above the horizon the camera looks down from.
const ELEVATION: float = 58.2
## Closest and furthest the eye may be from the middle of the group.
const NEAR_LIMIT: float = 15.0
const FAR_LIMIT: float = 44.0
## The safe part of the picture, with -1 to 1 across each way: this far in
## from the sides and the bottom...
const SIDE_MARGIN: float = 0.9
const BOTTOM_MARGIN: float = 0.88
## ...and below the HUD band at the top (in the 1080-high layout).
const TOP_LIMIT: float = 1.0 - 2.0 * (Hud.BAND_HEIGHT + 28.0) / 1080.0
const HEAD: float = 2.0
## Steps the glide may skip ahead in one frame when someone nears the edge.
const CATCH_UP: int = 8

var world: SimWorld
var yaw: float = 0.0
## Fixed framing for screenshots; zero means frame the fighters.
var fixed_height: float = 0.0
## Screen shape to fit to (width over height); zero means ask the viewport.
var aspect_override: float = 0.0

var _centre: Vector3 = Vector3.ZERO
var _height: float = 22.0
var _eye: Vector3 = Vector3(0, 22, 14)
var _shake: float = 0.0


func _ready() -> void:
	fov = 50.0
	far = 400.0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_place(1.0)


func add_shake(amount: float) -> void:
	_shake = minf(0.6, _shake + amount)


func _process(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta * 1.8)
	_place(clampf(delta * 3.0, 0.0, 1.0))


## Where a world point lands in the picture for a screen `aspect` (width over
## height): x and y from -1 to 1 across the frame, z the distance in front.
func frame_point(point: Vector3, aspect: float) -> Vector3:
	var local: Vector3 = global_transform.affine_inverse() * point
	var depth: float = -local.z
	if depth <= 0.0001:
		return Vector3(0, 0, depth)
	var half: float = tan(deg_to_rad(fov) * 0.5)
	return Vector3(local.x / depth / (half * aspect), local.y / depth / half, depth)


func _place(blend: float) -> void:
	var eye: Vector3
	var back := Vector3(sin(yaw), 0, cos(yaw))
	if fixed_height > 0.0:
		_centre = _centre.lerp(Vector3.ZERO, blend)
		_height = lerpf(_height, fixed_height, blend)
		eye = _centre + Vector3.UP * _height + back * _height * 0.62
		_eye = eye
	else:
		var wanted: Vector3 = _fit(back)
		_eye = _eye.lerp(wanted, blend)
		# It glides, but someone thrown or dashing at 20 m/s can outrun the
		# glide. Then it catches up as far as it takes to keep them in sight.
		for _i: int in CATCH_UP:
			if _holds_everyone(back):
				break
			_eye = _eye.lerp(wanted, 0.3)
		eye = _eye
	if _shake > 0.0:
		var beat: float = Stepped.moment()
		eye += Vector3(sin(beat * 0.61) + sin(beat * 0.37 + 1.0), sin(beat * 0.53 + 2.0) + sin(beat * 0.41), 0) * 0.25 * _shake
	global_position = eye
	var tilt: float = deg_to_rad(ELEVATION)
	look_at(eye - back * cos(tilt) - Vector3.UP * sin(tilt))


func _holds_everyone(back: Vector3) -> bool:
	if world == null:
		return true
	var tilt: float = deg_to_rad(ELEVATION)
	global_position = _eye
	look_at(_eye - back * cos(tilt) - Vector3.UP * sin(tilt))
	var aspect: float = _aspect()
	for f: Fighter in world.living():
		for p: Vector3 in [f.pos, f.pos + Vector3.UP * HEAD]:
			var s: Vector3 = frame_point(p, aspect)
			if s.z <= 0.0 or absf(s.x) > 0.97 or absf(s.y) > 0.97:
				return false
	return true


func _aspect() -> float:
	if aspect_override > 0.0:
		return aspect_override
	var size: Vector2 = get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(16, 9)
	return size.x / maxf(size.y, 1.0)


## The eye position that frames everyone standing. The view direction never
## changes, so a fighter's place in the picture depends only on how far back
## the eye is and how far it is slid sideways and up; the nearest distance at
## which one slide fits everybody is found by halving.
func _fit(back: Vector3) -> Vector3:
	var points: Array[Vector3] = []
	var middle := Vector3.ZERO
	if world != null:
		var standing: Array[Fighter] = world.living()
		for f: Fighter in standing:
			points.append(f.pos)
			points.append(f.pos + Vector3.UP * HEAD)
			middle += f.pos
		if not standing.is_empty():
			middle /= standing.size()
	if points.is_empty():
		points = [Vector3(-6, 0, 0), Vector3(6, HEAD, 0)]
	var tilt: float = deg_to_rad(ELEVATION)
	var out: Vector3 = (back * cos(tilt) + Vector3.UP * sin(tilt)).normalized()
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var up: Vector3 = out.cross(right).normalized()
	var aspect: float = _aspect()
	var half_y: float = tan(deg_to_rad(fov) * 0.5)
	var half_x: float = half_y * aspect
	# Each point as (sideways, upward, depth from the middle) in the camera's
	# own directions.
	var local: Array[Vector3] = []
	for p: Vector3 in points:
		var off: Vector3 = p - middle
		local.append(Vector3(off.dot(right), off.dot(up), off.dot(out)))
	var near: float = NEAR_LIMIT
	var far_d: float = FAR_LIMIT
	var slide := Vector2.ZERO
	for i: int in 10:
		var d: float = (near + far_d) * 0.5
		var s: Variant = _slide_for(local, d, half_x, half_y)
		if s == null:
			near = d
		else:
			far_d = d
			slide = s
	if far_d >= FAR_LIMIT - 0.01:
		var widest: Variant = _slide_for(local, FAR_LIMIT, half_x, half_y)
		slide = widest if widest != null else Vector2.ZERO
	return middle + out * far_d + right * slide.x + up * slide.y


## How far to slide the eye sideways and upward at distance `d` so every
## point is inside the safe part of the picture, or null when none fits.
static func _slide_for(local: Array[Vector3], d: float, half_x: float, half_y: float) -> Variant:
	var lo := Vector2(-INF, -INF)
	var hi := Vector2(INF, INF)
	for p: Vector3 in local:
		var depth: float = d - p.z
		if depth <= 0.5:
			return null
		lo.x = maxf(lo.x, p.x - SIDE_MARGIN * depth * half_x)
		hi.x = minf(hi.x, p.x + SIDE_MARGIN * depth * half_x)
		lo.y = maxf(lo.y, p.y - TOP_LIMIT * depth * half_y)
		hi.y = minf(hi.y, p.y + BOTTOM_MARGIN * depth * half_y)
	if lo.x > hi.x or lo.y > hi.y:
		return null
	return (lo + hi) * 0.5
