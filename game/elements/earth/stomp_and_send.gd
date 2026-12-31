extends MoveBehaviour
## Stomp and Send, placeholder version. Press once: stamp, and a rock rises
## in front of you. It is real cover while it stands. Press again: drive it
## at whoever you are facing. With no rock of your own, a second press sends
## any loose arena boulder within reach instead.
##
## The elements lane replaces the posing and effects; the two-press shape and
## the numbers in the data file are the part other lanes can rely on.

enum Mode { RAISE, LAUNCH }

## How far the rock may shift sideways to find clear ground, in metres.
const NUDGE: float = 0.6
## Whoever stands within this angle of the way the Stonewright faces is the
## one the rock is sent at; with nobody there it goes to a point this far off.
const AIM_DEGREES: float = 15.0
const AIM_AHEAD: float = 12.0

var rock: Cover
var _mode: Mode = Mode.RAISE
var _target: Cover


func breath_cost() -> float:
	return 0.0 if _find_launchable() != null else data.breath_cost


func begin(inp: InputRecord) -> void:
	super(inp)
	_target = _find_launchable()
	_mode = Mode.LAUNCH if _target != null else Mode.RAISE


func total_ticks() -> int:
	if _mode == Mode.LAUNCH:
		return int(data.params["launch_startup"]) + int(data.params["launch_recovery"])
	return data.startup + data.recovery


## Up goes the rock; the thrust behind it can follow at once.
func settles_at() -> int:
	return data.startup if _mode == Mode.RAISE else int(data.params["launch_startup"])


func on_tick() -> void:
	if _mode == Mode.RAISE and t == data.startup:
		_raise()
	elif _mode == Mode.LAUNCH and t == int(data.params["launch_startup"]):
		_launch()


## Raising a rock takes a planted foot. Sending one that is already loose is
## done in stride.
func move_scale() -> float:
	return float(data.params.get("launch_move_scale", 0.0)) if _mode == Mode.LAUNCH else data.move_scale


func tracks_aim() -> bool:
	return _mode == Mode.LAUNCH


func pose() -> StringName:
	return &"send" if _mode == Mode.LAUNCH else &"stomp"


func phase() -> int:
	var startup: int = data.startup if _mode == Mode.RAISE else int(data.params["launch_startup"])
	if t < startup:
		return 0
	return 1 if t < startup + 5 else 2


func reset() -> void:
	super()
	rock = null
	_target = null


func _find_launchable() -> Cover:
	if rock != null and is_instance_valid(rock) and rock.is_solid():
		return rock
	var reach: float = float(data.params["grab_range"])
	var best: Cover = null
	var best_d: float = reach
	# Where they aim, which is where they will be facing once they send it.
	var ahead: Vector2 = fighter.input.aim if fighter.input.aim != Vector2.ZERO else fighter.facing
	# Any loose rock will do: an arena boulder, or one the other Stonewright
	# raised and has not sent yet.
	for c: Cover in fighter.world.covers():
		if not c.is_solid() or c.rooted or c.kind not in [Cover.Kind.BOULDER, Cover.Kind.RAISED]:
			continue
		var off: Vector2 = c.obstacle.center - fighter.pos2()
		var d: float = off.length() - c.obstacle.radius
		if d <= best_d and ahead.dot(off) > 0.0:
			best_d = d
			best = c
	return best


func _raise() -> void:
	var w: SimWorld = fighter.world
	var radius: float = data.radius
	var element_id: StringName = fighter.element.id
	w.fire_cue(&"stomp", fighter.pos, element_id)
	for dist: float in [float(data.params["raise_distance"]), 1.25, 1.05]:
		var wished: Vector2 = fighter.pos2() + fighter.facing * dist
		if wished.length() > w.collision.arena_radius - radius:
			continue
		# Beside a wall the rock comes up as near the wished spot as there is
		# clear ground, as long as that is still in front of the Stonewright.
		var p: Vector2 = w.collision.resolve_circle(wished, radius, 0.0)
		if p.distance_to(wished) > NUDGE or w.collision.obstacle_at(p, radius - 0.005, 0.0) != null:
			continue
		if p.distance_to(fighter.pos2()) < radius + Fighter.RADIUS - 0.05:
			continue
		rock = Cover.spawn_raised(w, p, radius, float(data.params["rock_height"]),
			w.ground.rules.stone_durability, w.ground.rules.stone_ticks, fighter.slot)
		var visual: Node3D = data.effect.new()
		visual.name = "Whole"
		visual.call(&"setup", fighter.element, data)
		visual.call(&"rise")
		rock.add_child(visual)
		w.fire_cue(&"rock_raised", rock.position, element_id)
		return
	# Nowhere to put it: the stamp happens, nothing comes up.
	rock = null


## The rock seldom stands exactly between the Stonewright and the target: one
## of them has moved since it came up. So it does not fly along the facing but
## from where it stands to whoever is being faced.
func _way_from(origin: Vector2) -> Vector2:
	var at: Vector2 = fighter.pos2() + fighter.facing * AIM_AHEAD
	var best: float = deg_to_rad(AIM_DEGREES)
	for f: Fighter in fighter.world.fighters:
		if not fighter.world.can_hit(fighter.slot, f) or fighter.world.ground.hides(f, fighter):
			continue
		var off: float = absf(fighter.facing.angle_to(f.pos2() - fighter.pos2()))
		if off < best:
			best = off
			at = f.pos2()
	var way: Vector2 = at - origin
	return way if way.length() > 0.1 else fighter.facing


func _launch() -> void:
	if _target == null or not is_instance_valid(_target) or not _target.is_solid():
		return
	var origin: Vector2 = _target.obstacle.center
	var glowing: bool = _target.glow_left > 0
	var stood: Cover = _target
	var glow: float = float(stood.glow_left) / fighter.world.ground.rules.glow_ticks
	_target.consume(fighter.slot)
	if _target == rock:
		rock = null
	_target = null
	var sent: Projectile = Projectile.launch(fighter, data, origin, _way_from(origin))
	if glowing:
		sent.hit.damage += fighter.world.ground.rules.glow_sent_damage
	sent.smashes = true
	sent.torn_from(stood, glow)
