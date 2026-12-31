class_name FighterRig
extends FighterVisual
## The real fighter: an original rigged body for each trade, moved by
## authored clips. It only watches the simulation: which state the fighter
## is in, which move, how many ticks into it, and how they are travelling.
## RigMotion turns that into one continuous movement, a tick at a time, and
## RigBody shows the moment between two ticks at whatever rate the screen
## runs.

## A foot has come down: where, and how hard from 0 to 1. For sounds.
signal stepped(at: Vector3, weight: float)
## An event of an entrance, a win or a loss, for whoever gives it a sound.
signal showed(kind: StringName, at: Vector3, size: float)

const HIT_FLASH := Color(1.0, 0.95, 0.80)
## Ticks until it has died down, and the damage it is at its brightest for.
const FLASH_LASTS: float = 7.0
const FLASH_FULL: float = 14.0
## Ticks of getting up out of the crouch after a throw they land on their
## feet from. A crash onto the back lasts as long as its clip.
const LANDING: int = 16
## What a blow does to the body, by the clip it plays.
const REACTIONS: Array[StringName] = [&"hit", &"hit_heavy", &"hit_back"]
## How much faster than its even speed a body goes as the blow lands on it.
const RECOIL: float = 1.3
## The ways a throw can end.
const LANDINGS: Array[StringName] = [&"land", &"crash", &"down"]
## Off their feet, and then twice as long as the circle the rules know them
## by: how thick the parts are that must not end up in a wall, the ones that
## matter most last.
const LYING: Array[StringName] = [&"flung", &"crash", &"knockdown", &"down"]
const LAID: Dictionary[StringName, float] = {&"foot_l": 0.10, &"foot_r": 0.10, &"hips": 0.16, &"chest": 0.18, &"head": 0.16}
## Whoever will come down slower than this, metres a second, was only bumped
## off the floor: they take the blow as if they had stood.
const HOP: float = 4.8
## The least of its written length a reaction is played in.
const SOONEST: float = 0.62
## Metres a second past which nobody's legs keep up.
const FASTEST_LEGS: float = 12.0
## Slower than this, metres a second, a move is played with the feet it was
## written with. Faster, and if the move lets the feet go, it is played over
## the stride.
const STRIDE_SPEED: float = 1.3
## While a blow holds the fighter it landed on, the drawn body rattles along
## the way it was pushed: metres to either side for a light blow and for one
## of 12 damage and up.
const RATTLE: Array[float] = [0.05, 0.09]
## A blow that pushes this much along the way the fighter faces, from 0 across
## to 1 straight ahead, came from behind.
const FROM_BEHIND: float = 0.35
## Ticks a blink lasts, and the fewest and the most between two of them.
const BLINK: int = 6
const BLINK_EVERY := Vector2i(110, 290)
## Ticks the head stays on whoever's blow has just gone past.
const GLANCE: int = 26
## Further off than this, metres, it was not the hand that hit them.
const ARM_OFF: float = 2.6

## Poses shown a second. 0 is as many as the screen shows. The picture tools
## use this to set drawn-on-twos beside full motion.
static var drawings: int = 0

var body: RigBody
var motion: RigMotion
## Colours that replace the look's own, by material name. Set before bind().
var tints: Dictionary = {}
## Where effects set off by the body are added. World space.
var fx_root: Node3D
## The move clip and tick on screen, for the move viewer.
var clip: RigClip
var clip_tick: float = 0.0
var timing := Vector3i(10, 3, 12)

var _trade: StringName
var _state: StringName = &""
## Ticks since the state began, on the drawing clock: it does not stop with
## the match.
var _since: int = 0
## The one tick after a move in which the next may still follow it.
var _lingers: bool = false
## The same, but it waits while a blow holds the fighter still.
var _run_time: float = 0.0
var _move: MoveBehaviour
var _move_pose: StringName
var _fired: Dictionary[int, bool] = {}
var _stun_total: int = 0
## Thrown: how fast they will come down, metres a second, and whether that is
## too hard to land on their feet.
var _falls: float = Fighter.HARD_LANDING
var _on_back: bool = false
var _state_fx: Node3D
## The scene being played (an entrance, a win), the one that waits until the
## fighter has time for it, and what a scene brought with it.
var _scene: StringName = &""
var _scene_next: StringName = &""
var _props: Array[Node3D] = []
var _pose := RigPose.new()
var _drawn_tick: int = -1
var _held: PackedVector3Array
## The shoulder the last blow landed on (see _struck_side).
var _struck: float = -1.0
## The rattle now and a tick ago, the way it goes, how far, and how many
## ticks it had to begin with.
var _rattle := Vector3.ZERO
var _rattle_was := Vector3.ZERO
var _rattle_way := Vector3.ZERO
var _rattle_far: float = 0.0
var _rattle_ticks: int = 0
var _blink_in: int = BLINK_EVERY.x
var _blinks: int = 0
## Who the head follows for a moment, and for how long yet.
var _glance_at: Fighter
var _glance: int = 0


func bind(target: Fighter) -> void:
	super(target)
	_trade = target.element.id if target.element != null else &"earth"
	if not ResourceLoader.exists("res://game/characters/rig/models/%s.res" % _trade):
		_trade = &"earth"
	# After the simulation has moved everyone.
	process_physics_priority = 100
	motion = RigMotion.new(_trade)
	motion.size = [0.97, 1.0, 1.03][target.look.get_part(&"height") % 3]
	body = RigBody.new()
	body.name = "Body"
	# The rig places the body itself, between two ticks and feet first.
	body.top_level = true
	add_child(body)
	if tints.is_empty():
		# The second and later seats of a trade wear its kit in another of
		# its colours. A choice for the character creator to take over.
		tints = SeatLooks.kit(_trade, SeatLooks.nth_of(target))
	body.build(_trade, target.look, tints)
	fx_root = target.world if target.world != null else target.get_parent() as Node3D
	if target.world != null:
		target.world.combat_event.connect(_on_event)
		target.world.cue.connect(_on_cue)
	reset()


func _on_cue(cue_name: StringName, at: Vector3, _element_id: StringName, info: Dictionary) -> void:
	if fighter == null or int(info.get("slot", -1)) != fighter.slot:
		return
	if cue_name == &"near_miss":
		_glance_at = fighter.world.fighter_in_slot(int(info.get("source", -1)))
		_glance = GLANCE if _glance_at != null else 0
	if cue_name == &"land" and _state in REACTIONS:
		motion.drop(float(info.get("speed", 0.0)))
	MoveFx.on_cue(self, cue_name, at, info)


func _on_event(e: CombatEvent) -> void:
	if fighter == null:
		return
	if e.type == CombatEvent.Type.MOVE_STARTED and e.source == fighter.slot:
		_begin_move()
	if e.type == CombatEvent.Type.HIT and e.source == fighter.slot:
		MoveFx.on_hit(self, e)
	if (e.type == CombatEvent.Type.HIT or e.type == CombatEvent.Type.GUARD_BREAK) and e.target == fighter.slot:
		_stun_total = fighter.stun_ticks
		_enter(_reaction(e))
	if e.target == fighter.slot and e.type in [CombatEvent.Type.HIT, CombatEvent.Type.GUARD, CombatEvent.Type.GUARD_BREAK, CombatEvent.Type.PERFECT_GUARD]:
		var power: float = maxf(e.amount, 5.0)
		motion.jolt(_push_of(e), power if e.type == CombatEvent.Type.HIT else power * 0.45, _struck_side(e))
	if e.target == fighter.slot and (e.type == CombatEvent.Type.HIT or e.type == CombatEvent.Type.GUARD_BREAK):
		var push: Vector3 = _push_of(e)
		_rattle_way = Vector3(push.x, 0.0, push.z).normalized()
		_rattle_far = lerpf(RATTLE[0], RATTLE[1], clampf((e.amount - 5.0) / 7.0, 0.0, 1.0))
		_rattle_ticks = 0


## The way a blow pushes: how the fighter is being shoved, or else straight
## away from whoever threw it.
func _push_of(e: CombatEvent) -> Vector3:
	if fighter.blow_dir != Vector2.ZERO:
		return Vector3(fighter.blow_dir.x, 0.0, fighter.blow_dir.y)
	var from: Fighter = fighter.world.fighter_in_slot(e.source) if fighter.world != null and e.source >= 0 else null
	if from != null:
		return fighter.pos - from.pos
	return -Vector3(fighter.facing.x, 0.0, fighter.facing.y)


## The shoulder a blow lands on, 1 for their right and -1 for their left: the
## side the hand or the foot came from. What is thrown from further off lands
## on one and then on the other, so that no two in a row look the same.
func _struck_side(e: CombatEvent) -> float:
	_struck = -_struck
	var from: Fighter = fighter.world.fighter_in_slot(e.source) if fighter.world != null and e.source >= 0 else null
	var by: FighterRig = MoveFx.rig_of(from) if from != null else null
	if by == null or by.body == null or by.body.model == null:
		return _struck
	var chest: Vector3 = point(&"chest")
	var right := Vector3(-fighter.facing.y, 0.0, fighter.facing.x)
	var nearest: float = ARM_OFF
	for limb: StringName in [&"hand_l", &"hand_r", &"foot_l", &"foot_r"]:
		var at: Vector3 = by.point(limb)
		var side: float = (at - chest).dot(right)
		if at.distance_to(chest) < nearest and absf(side) > 0.05:
			nearest = at.distance_to(chest)
			_struck = signf(side)
	return _struck


## How the body takes a blow: a light one or a heavy one, and one that comes
## from behind throws it forwards.
func _reaction(e: CombatEvent) -> StringName:
	var push: Vector3 = _push_of(e).normalized()
	if push.dot(Vector3(fighter.facing.x, 0.0, fighter.facing.y)) > FROM_BEHIND and RigLibrary.has_clip(_trade, &"hit_back"):
		return &"hit_back"
	return &"hit_heavy" if e.amount >= 10.0 or e.type == CombatEvent.Type.GUARD_BREAK else &"hit"


# ---- what the fighter is doing ------------------------------------------------

func _begin_move(begun: float = 0.0) -> void:
	_move = fighter.current
	if _move == null:
		return
	_end_scene()
	_move_pose = _move.pose()
	timing = _timing_of(_move)
	_fired.clear()
	clip = _clip_for_move()
	# Rolling up off the floor there is a whole body to bring round: it is on
	# its way before it is up, and not up before it goes.
	var from_floor: bool = _state in [&"flung", &"crash"] or _state == &"land" and _since < 8
	_state = &"move"
	_lingers = false
	_since = 0
	_run_time = begun
	if clip != null:
		motion.play(clip, timing, 1.0, false, Vector3.ZERO, begun, from_floor)
		# What was due before the change has been seen already.
		for i: int in clip.events.size():
			var e: Dictionary = clip.events[i]
			if (RigClip.tick_of(e["at"], timing) if clip.beats else float(e["at"])) < begun:
				_fired[i] = true
	else:
		motion.release()
	_swap_state_fx()


func _clip_for_move() -> RigClip:
	var variants: Array[String] = [String(_move.pose())]
	if fighter.current_slot == Sim.SLOT_LIGHT and fighter.string_step > 0:
		variants.append(str(fighter.string_step + 1))
	var found: RigClip = RigLibrary.move_clip(_trade, _move.data.id, variants)
	if found == null:
		found = RigLibrary.clip(_trade, StringName("slot_" + String(fighter.current_slot)))
	return found


## Play a scene of this trade: `intro`, `win` or `lose`. Only the picture; the
## fighter in the simulation goes on standing where it is. An entrance ends by
## itself in the stance. The others hold their last pose until the fighter
## moves, attacks, guards or is hit, or until perform(&"") ends it. Scenes
## run on the drawing clock and not on the match's ticks, so they play on
## while a round is being set up. False, and nothing changes, when the trade
## has no such scene.
func perform(scene: StringName) -> bool:
	_scene_next = &""
	if scene == &"":
		if _scene != &"":
			_scene = &""
			_enter(&"free")
		return true
	var found: StringName = _scene_clip(scene)
	if found == &"":
		return false
	if _has_time():
		_begin_scene(found)
	else:
		_scene_next = found
	return true


## Standing on the floor, with nothing better to do than a scene.
func _has_time() -> bool:
	return fighter.status == Fighter.Status.FREE and not fighter.guarding and fighter.pos.y < 0.05 \
			and Vector2(fighter.vel.x, fighter.vel.z).length() <= 0.6 and (_state in [&"", &"free"] or _state == _scene)


func _begin_scene(found: StringName) -> void:
	_end_scene()
	_scene = found
	_enter(found)
	if not _is_entrance(found):
		return
	# An entrance comes with a cut of the camera, and the picture of that very
	# frame already has to show it.
	motion.tick()
	motion.seen()
	_pose.read(motion.row)
	_wear()
	body.step(_pose, motion.root, true)
	body.draw(_pose)


static func _is_entrance(scene: StringName) -> bool:
	return String(scene).begins_with("intro")


## Ticks a scene takes from its first pose to its last. 0 for none.
func scene_length(scene: StringName) -> int:
	var found: StringName = _scene_clip(scene)
	return int(RigLibrary.clip(_trade, found).length) if found != &"" else 0


## The second of two fighters of one trade can have a scene of its own
## (`intro:second`), or the two would move as one.
func _scene_clip(scene: StringName) -> StringName:
	if fighter != null and fighter.look != null and fighter.look.get_part(&"top") % 2 == 1:
		var own := StringName("%s:second" % scene)
		if RigLibrary.has_clip(_trade, own):
			return own
	return scene if RigLibrary.has_clip(_trade, scene) else &""


## Something a scene brings on, such as a block to stand on. It is told to
## leave() when the scene ends.
func add_prop(prop: Node3D) -> void:
	_props.append(prop)


## Startup, active and recovery of a move as it is being used right now. A
## behaviour can change its own timing (Stomp and Send's second press), so
## this asks the behaviour which beat each tick belongs to.
static func _timing_of(b: MoveBehaviour) -> Vector3i:
	var total: int = b.total_ticks()
	var keep: int = b.t
	var first_active: int = -1
	var first_settle: int = -1
	for k: int in total + 1:
		b.t = k
		var ph: int = b.phase()
		if ph >= 1 and first_active < 0:
			first_active = k
		if ph >= 2 and first_settle < 0:
			first_settle = k
	b.t = keep
	if first_active < 0:
		first_active = total
	if first_settle < 0:
		first_settle = total
	return Vector3i(first_active, maxi(first_settle - first_active, 1), maxi(total - first_settle, 1))


## Whatever the fighter does next ends the scene, and what it brought goes.
func _end_scene() -> void:
	_scene = &""
	for prop: Node3D in _props:
		if is_instance_valid(prop):
			prop.call(&"leave")
	_props.clear()


func _enter(state: StringName) -> void:
	if _scene != state:
		_end_scene()
	if state == &"flung":
		_falls = maxf(_falls_at(), 1.0)
		_on_back = fighter.status == Fighter.Status.KO or fighter.fallen and _falls >= Fighter.HARD_LANDING
	_state = state
	_lingers = false
	_since = 0
	_run_time = 0.0
	_fired.clear()
	if state == &"free":
		motion.release()
	else:
		var c: RigClip = RigLibrary.clip(_trade, _drawn_as(state))
		var scale: float = 1.0
		if state in REACTIONS:
			# The reaction takes as long as the stun does.
			# Cut short, it is left before it is over, not hurried.
			scale = maxf(float(_stun_total) / maxf(c.length, 1.0), SOONEST)
		# Coming down from a throw, the body is still falling as the feet stop.
		var carry: Vector3 = motion.vel * Sim.DT * 0.9 if state in LANDINGS else Vector3.ZERO
		motion.play(c, Vector3i(10, 3, 12), scale, state == _scene and _is_entrance(state), carry, 0.0, false, _limp_in(state), RECOIL if state in REACTIONS or state == &"flung" else 0.0)
	_swap_state_fx()


## What of the body has no say in it: the arms of whoever is hit or comes down
## on their back, and coming down on the feet the chest and the head too, while
## the legs meet the floor.
static func _limp_in(state: StringName) -> Array[int]:
	var limp: Array[int] = []
	if state in REACTIONS or state in [&"flung", &"land", &"crash", &"down"]:
		limp.assign(RigMotion.ARMS)
	if state == &"land":
		limp.append_array([RigPose.HIP_ROT, RigPose.TRUNK, RigPose.LOOK])
	return limp


## Which clip a state is drawn with. Whoever is not going to land on their
## feet falls on their back.
func _drawn_as(state: StringName) -> StringName:
	return &"flung_down" if state == &"flung" and _on_back else state


## How fast they will be coming down when they reach the floor, metres a
## second, taken the way the simulation takes it, step by step.
func _falls_at() -> float:
	var y: float = fighter.pos.y
	var v: float = fighter.vel.y
	while y > 0.0 or v > 0.0:
		v -= Fighter.GRAVITY * Sim.DT
		y += v * Sim.DT
	return -v


func _swap_state_fx() -> void:
	if _state_fx != null and is_instance_valid(_state_fx):
		_state_fx.call(&"leave")
	_state_fx = MoveFx.state_fx(self, _state)


func _watch_state() -> void:
	# Off the floor takes a hand's breadth. Down again is down.
	var in_air: bool = fighter.pos.y > (0.01 if _state == &"flung" else 0.12)
	match fighter.status:
		Fighter.Status.KO:
			# Thrown up by the last blow, they are down when they come down.
			if _state == &"flung":
				if not in_air and fighter.vel.y <= 1.0:
					_enter(&"down")
			elif (in_air or fighter.vel.y > 1.0) and _falls_at() > HOP:
				_enter(&"flung")
			elif _state not in [&"knockdown", &"down"]:
				_enter(&"knockdown")
		Fighter.Status.HITSTUN:
			if in_air:
				if _state != &"flung" and (_state not in REACTIONS or _falls_at() > HOP):
					_enter(&"flung")
			elif _state == &"flung":
				_enter(&"crash" if _on_back else &"land")
			elif _state not in REACTIONS and _state not in [&"land", &"crash"]:
				_stun_total = fighter.stun_ticks
				_enter(&"hit")
		Fighter.Status.MOVE:
			if _state != &"move" or fighter.current != _move:
				_begin_move()
			elif _move != null and _move.pose() != _move_pose:
				_begin_move(float(_move.t))
			elif _since == 0 and _move != null and _move.t > 1:
				# It came out of the move before it with some of its wind-up
				# already done.
				_begin_move(float(_move.t) - 1.0)
		_:
			if _state == &"move":
				# A move pressed in time begins the tick after this one ends.
				# Until that is known the body stays in it, or it would start
				# on its way back to the stance for a single tick.
				if _move != null and not _lingers and not fighter.guarding:
					_lingers = true
					return
				_move = null
			if _state == &"flung" and in_air:
				return
			var want: StringName = &"free"
			if fighter.guarding:
				want = &"guard"
			elif _state == &"flung":
				want = &"land"
			elif _state == &"land" and _since < LANDING:
				want = &"land"
			elif _state == &"crash" and _since < int(RigLibrary.clip(_trade, &"crash").length):
				want = &"crash"
			elif Vector2(fighter.vel.x, fighter.vel.z).length() <= 0.6 and _scene != &"" and not _scene_over():
				want = _scene
			elif _scene_next != &"" and _has_time():
				var next: StringName = _scene_next
				_scene_next = &""
				_begin_scene(next)
				return
			if _state != want:
				_enter(want)


## An entrance is over when its last pose has been shown.
func _scene_over() -> bool:
	return _is_entrance(_scene) and _since >= int(RigLibrary.clip(_trade, _scene).length)


# ---- one tick -------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	# The move viewer turns the clock itself and calls advance().
	if Stepped.tick_override < 0:
		advance()


## Follow the simulation by one tick: notice a change of state, move the
## body, and set off the clip events that have come due.
func advance() -> void:
	if fighter == null or body == null or body.model == null:
		return
	motion.facing = rad_to_deg(atan2(-fighter.facing.x, -fighter.facing.y))
	_watch_state()
	_tell_motion()
	motion.tick()
	_pose.read(motion.row)
	_wear()
	body.global_transform = motion.root
	body.step(_pose, motion.root, motion.cut)
	_make_room()
	motion.seen()
	_shake()
	_blink()
	_fire_events()
	_footfalls()
	_since += 1


## Someone thrown against a wall, or lying next to one, comes to rest with the
## head and the feet on this side of it. Looked for from their own middle,
## which the rules keep clear, so a low wall does not let them through.
func _make_room() -> void:
	var over := Vector2.ZERO
	if _state in LYING and fighter.world != null:
		var middle: Vector2 = fighter.pos2()
		for part: StringName in LAID:
			var p: Vector3 = point(part) - motion.aside()
			var out := Vector2(p.x, p.z)
			var met: Dictionary = fighter.world.collision.sweep_circle(middle, out, LAID[part], p.y)
			if met.is_empty():
				continue
			var way: Vector2 = met["normal"]
			var deep: float = ((met["point"] as Vector2) - out).dot(way)
			over += way * maxf(0.0, deep - over.dot(way))
	motion.room = Vector3(over.x, 0.0, over.y)


## Only the picture rattles, and only of the one who was hit: whoever threw
## the blow holds dead still. It changes side every tick and dies away with
## the pause.
func _shake() -> void:
	_rattle_was = _rattle
	_rattle = Vector3.ZERO
	if _rattle_far <= 0.0:
		return
	var left: int = fighter.hit_pause
	if left <= 0:
		_rattle_far = 0.0
		return
	_rattle_ticks = maxi(_rattle_ticks, left)
	var side: float = 1.0 if (_rattle_ticks - left) % 2 == 0 else -1.0
	_rattle = _rattle_way * _rattle_far * side * float(left) / float(_rattle_ticks)


## Never evenly, and never two fighters together.
func _blink() -> void:
	_blink_in -= 1
	body.blink = _blink_in < BLINK
	if _blink_in <= 0:
		_blinks += 1
		_blink_in = BLINK + BLINK_EVERY.x + absi(hash(Vector2i(_blinks, fighter.slot))) % (BLINK_EVERY.y - BLINK_EVERY.x)


func _tell_motion() -> void:
	motion.at = fighter.pos
	motion.vel = fighter.vel
	# Getting up they can walk off as soon as they are let go.
	var walking_on: bool = _state in [&"free", &"guard", &"land"] or _state == &"crash" and fighter.status == Fighter.Status.FREE
	var skated: bool = motion.skating
	motion.sliding = false
	motion.skating = false
	motion.gazing = 0.0
	motion.hopping = _state in REACTIONS
	motion.adrift = _state == &"flung"
	motion.weary = 1.0 - smoothstep(0.15, 0.4, fighter.health / fighter.max_health) if fighter.health > 0.0 else 0.0
	if walking_on:
		motion.legs_free = _state != &"land" or _since > 4
		# Pushed along by a blow or carried by the wind, not walking.
		if fighter.knock.length() > 1.2 or Vector2(fighter.vel.x, fighter.vel.z).length() > FASTEST_LEGS:
			motion.sliding = true
			motion.skating = true
		if fighter.control_enabled and _scene == &"":
			motion.gazing = 1.0
	elif _state == &"move" and _move != null:
		var speed: float = Vector2(fighter.vel.x, fighter.vel.z).length()
		var lets_go: bool = _move.move_scale() > 0.2 and fighter.current_slot != Sim.SLOT_MOBILITY \
			and (clip == null or not clip.own_legs and not clip.spins())
		motion.legs_free = lets_go and (speed > STRIDE_SPEED or motion.feet.walking and speed > 0.6)
		motion.sliding = not lets_go and speed > 1.0
		# A dodge rides over the floor. A blow steps.
		motion.skating = skated if _lingers else fighter.current_slot == Sim.SLOT_MOBILITY
	else:
		motion.legs_free = false
		motion.sliding = true
		# Knocked back a little they catch themselves with a step; further than
		# that both heels plough along. A dash rides over the floor.
		motion.skating = _state not in REACTIONS or Vector2(fighter.vel.x, fighter.vel.z).length() > 1.2
	var aim: Vector2 = fighter.input.aim
	if _glance > 0 and is_instance_valid(_glance_at):
		_glance -= 1
		aim = _glance_at.pos2() - fighter.pos2()
		motion.gazing = 1.0
	motion.gaze = rad_to_deg(atan2(-aim.x, -aim.y)) if aim.length_squared() > 0.0001 else motion.facing
	if _state == &"move" and _move != null:
		# A blow that lands holds everyone still for a moment. The body goes
		# on by a hair, so that it is strain and not a photograph.
		# When it lets go again the tick it had got to is still to come, and it
		# does not go back for that.
		var due: float = float(_move.t)
		_run_time = minf(_run_time + 0.09, due + 0.9) if _run_time > due or fighter.hit_pause > 0 and _run_time >= due else due
	elif _state == &"flung":
		# Rising, over the top, and coming down, read off how fast the fighter
		# still goes up or already comes down: a high throw or a low one, the
		# last pose is there as the floor is.
		var whole: float = motion.clip_length()
		_run_time = minf(_run_time + maxf(1.0, whole * 0.27 / _falls), remap(fighter.vel.y, _falls, -_falls, 0.0, whole))
	elif _state in REACTIONS and fighter.hit_pause > 0 and _since >= 3:
		_run_time += 0.12
	else:
		# A scene is seen from its first pose. Coming down, the last of the
		# fall is all this tick has room for.
		_run_time += 0.0 if _since == 0 and (_scene == _state or _state in LANDINGS) else 1.0
	motion.clip_at = _run_time
	clip_tick = _run_time


func _wear() -> void:
	_pose.grip_l = motion.worn.grip_l
	_pose.grip_r = motion.worn.grip_r
	_pose.expression = motion.worn.expression


## Set off each of a clip's events once, as its moment is reached. The body
## is already on the pose it belongs to.
func _fire_events() -> void:
	var from: RigClip = motion.playing()
	if from == null or fx_root == null:
		return
	for i: int in from.events.size():
		if _fired.has(i):
			continue
		var e: Dictionary = from.events[i]
		var due: float = RigClip.tick_of(e["at"], timing) if from.beats else float(e["at"])
		if _run_time >= due - 0.001:
			_fired[i] = true
			MoveFx.spawn(self, e)
			if _scene != &"":
				showed.emit(e["kind"], point(e.get("bone", &"foot_l")), float(e.get("size", 1.0)))


func _footfalls() -> void:
	for f: RigFeet.Foot in motion.feet.feet:
		if f.landed:
			var weight: float = clampf(Vector2(fighter.vel.x, fighter.vel.z).length() / 7.5, 0.15, 1.0)
			stepped.emit(f.at, weight)
			if fx_root != null and weight > 0.6:
				MoveFx.footfall(self, f.at, weight)


## Back to the stance, with nothing remembered. For a new round or a new take.
func reset() -> void:
	_move = null
	clip = null
	_stun_total = 0
	_glance = 0
	if _state_fx != null and is_instance_valid(_state_fx):
		_state_fx.free()
	_state_fx = null
	for prop: Node3D in _props:
		if is_instance_valid(prop):
			prop.queue_free()
	_props.clear()
	_scene = &""
	_scene_next = &""
	_state = &"free"
	_since = 0
	_run_time = 0.0
	_fired.clear()
	_drawn_tick = -1
	_held = PackedVector3Array()
	_rattle = Vector3.ZERO
	_rattle_was = Vector3.ZERO
	_rattle_far = 0.0
	motion.place(fighter.pos, rad_to_deg(atan2(-fighter.facing.x, -fighter.facing.y)))
	_pose.read(motion.row)
	_wear()
	body.global_transform = motion.root
	body.step(_pose, motion.root, true)
	body.draw(_pose)


# ---- one frame --------------------------------------------------------------------

func _process(_delta: float) -> void:
	if fighter == null or body == null or body.model == null:
		return
	_light()
	var part: float = Stepped.part()
	body.global_transform = motion.root_was.interpolate_with(motion.root, part)
	body.global_position += _rattle_was.lerp(_rattle, part)
	if drawings > 0:
		# Held drawings, counted from the start of what the body is doing, so
		# a blow always lands on a new one.
		var each: int = maxi(Sim.TICK_RATE / drawings, 1)
		if _held.is_empty() or _drawn_tick != Stepped.tick() and (_since - 1) % each == 0:
			_held = motion.row
			_drawn_tick = Stepped.tick()
			_pose.read(_held)
			_wear()
			body.draw(_pose)
		return
	_pose.read(motion.between(part))
	_wear()
	body.draw(_pose, part)


func _light() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	body.set_key_light(RigBody.key_light_for(cam), _flash(), HIT_FLASH)


## As a hit lands, the body lights up and dies down again at once: a glint for
## a small blow, bright for a big one. It keeps its colours, so who was hit can
## still be seen. The element's colour is in the burst.
func _flash() -> float:
	if fighter.world == null:
		return 0.0
	var gone: float = fighter.world.tick - 1.0 + Stepped.part() - fighter.last_hit_tick
	if gone < 0.0 or gone >= FLASH_LASTS:
		return 0.0
	var left: float = 1.0 - gone / FLASH_LASTS
	return lerpf(0.35, 1.0, clampf(fighter.blow_power / FLASH_FULL, 0.0, 1.0)) * left * left


## Where a bone is and how it is turned, in the world: for something carried.
func place(bone_name: StringName) -> Transform3D:
	return body.global_transform * body.bones[body.model.bone(bone_name)]


## World-space point on the body: hand_r, foot_l, chest ...
func point(bone_name: StringName) -> Vector3:
	return body.global_transform * body.point(bone_name)


## World-space point on the floor, `ahead` metres in front of the fighter.
func floor_ahead(ahead: float, side: float = 0.0) -> Vector3:
	var f: Vector2 = fighter.facing
	var p: Vector2 = fighter.pos2() + f * ahead + Vector2(-f.y, f.x) * side
	return Vector3(p.x, 0.0, p.y)
