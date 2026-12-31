class_name FighterRig
extends FighterVisual
## The real fighter: an original rigged body for each trade, posed from
## authored clips. It only watches the simulation: which state the fighter
## is in, which move, and how many ticks into it. Poses change on the
## 12-a-second drawing clock and are never blended.

## A light pressed within this many ticks of the last one continues the string.
const STRING_WINDOW: int = 24
const HIT_FLASH := Color(1.0, 0.95, 0.80)
## Ticks a fighter takes to come back to its stance after a move or a blow.
## Only the picture: they can already act.
const RECOVER: int = 20

var body: RigBody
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
var _state_tick: int = 0
## The same moment on the drawing clock, which does not stop with the match.
var _entered: int = 0
var _shown: String = ""
var _move: MoveBehaviour
var _move_pose: StringName
var _string: int = 0
var _light_tick: int = -1000
var _light_length: int = 0
var _fired: Dictionary[int, bool] = {}
var _stun_total: int = 0
var _heavy_hit: bool = false
var _state_fx: Node3D
## The scene being played (an entrance, a win), and what it brought with it.
var _scene: StringName = &""
var _props: Array[Node3D] = []
## The drawing on show, and the one the way back to the stance starts from.
var _last_pose: RigPose
var _recover_from: RigPose


func bind(target: Fighter) -> void:
	super(target)
	_trade = target.element.id if target.element != null else &"earth"
	if not ResourceLoader.exists("res://game/characters/rig/models/%s.res" % _trade):
		_trade = &"earth"
	body = RigBody.new()
	body.name = "Body"
	add_child(body)
	if tints.is_empty():
		# The second and later seats of a trade wear its kit in another of
		# its colours. A choice for the character creator to take over.
		tints = SeatLooks.kit(_trade, SeatLooks.nth_of(target))
	body.build(_trade, target.look, tints)
	scale = Vector3.ONE * [0.97, 1.0, 1.03][target.look.get_part(&"height") % 3]
	fx_root = target.world if target.world != null else target.get_parent() as Node3D
	if target.world != null:
		target.world.combat_event.connect(_on_event)
		target.world.cue.connect(_on_cue)
	_enter(&"idle")


func _on_cue(cue_name: StringName, at: Vector3, _element_id: StringName, info: Dictionary) -> void:
	if fighter != null and int(info.get("slot", -1)) == fighter.slot:
		MoveFx.on_cue(self, cue_name, at, info)


func _on_event(e: CombatEvent) -> void:
	if fighter == null:
		return
	if e.type == CombatEvent.Type.MOVE_STARTED and e.source == fighter.slot:
		_begin_move()
	if e.type == CombatEvent.Type.HIT and e.source == fighter.slot:
		MoveFx.on_hit(self, e)
	if (e.type == CombatEvent.Type.HIT or e.type == CombatEvent.Type.GUARD_BREAK) and e.target == fighter.slot:
		_heavy_hit = e.amount >= 10.0 or e.type == CombatEvent.Type.GUARD_BREAK
		_stun_total = fighter.stun_ticks
		_enter(&"hit_heavy" if _heavy_hit else &"hit")


func _begin_move() -> void:
	_move = fighter.current
	if _move == null:
		return
	_end_scene()
	_move_pose = _move.pose()
	var now: int = fighter.world.tick
	if fighter.current_slot == Sim.SLOT_LIGHT:
		# The same light pressed again soon after the last one ended is the
		# next strike of the string.
		_string = (_string + 1) % 3 if now - _light_tick <= _light_length + STRING_WINDOW else 0
		_light_tick = now
		_light_length = _move.total_ticks()
		# The move's drawn effect asks which strike this is, to send the
		# cobble off the hand that hit it. A note for the picture only.
		fighter.set_meta(&"light_string", _string)
	_fired.clear()
	timing = _timing_of(_move)
	clip = _clip_for_move()
	_state = &"move"
	_state_tick = now
	_shown = ""
	_swap_state_fx()


func _clip_for_move() -> RigClip:
	var variants: Array[String] = [String(_move.pose())]
	if fighter.current_slot == Sim.SLOT_LIGHT and _string > 0:
		variants.append(str(_string + 1))
	var found: RigClip = RigLibrary.move_clip(_trade, _move.data.id, variants)
	if found == null:
		found = RigLibrary.clip(_trade, StringName("slot_" + String(fighter.current_slot)))
	return found


## Play a scene of this trade: `intro`, `win` or `lose`. Only the picture; the
## fighter in the simulation goes on standing where it is. An entrance ends by
## itself in the stance. The others hold their last drawing until the fighter
## moves, attacks, guards or is hit, or until perform(&"") ends it. Scenes
## run on the drawing clock and not on the match's ticks, so they play on
## while a round is being set up. False, and nothing changes, when the trade
## has no such scene.
func perform(scene: StringName) -> bool:
	if scene == &"":
		if _scene != &"":
			_scene = &""
			_enter(&"idle")
		return true
	var found: StringName = _scene_clip(scene)
	if found == &"":
		return false
	_end_scene()
	_scene = found
	_enter(found)
	return true


## Ticks a scene takes from its first drawing to its last. 0 for none.
func scene_length(scene: StringName) -> int:
	var found: StringName = _scene_clip(scene)
	return int(RigLibrary.clip(_trade, found).length) if found != &"" else 0


## An outfit can have a scene of its own (`intro:earth_porter`).
func _scene_clip(scene: StringName) -> StringName:
	var look: LookRecord = fighter.look if fighter != null else null
	for found: StringName in [StringName("%s:%s" % [scene, RigModel.outfit(_trade, look)]), scene]:
		if RigLibrary.has_clip(_trade, found):
			return found
	return &""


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
	_recover_from = _last_pose if state == &"idle" and _state != &"" and _state != &"run" else null
	_state = state
	_state_tick = fighter.world.tick if fighter.world != null else 0
	_entered = Stepped.tick()
	_shown = ""
	_fired.clear()
	_swap_state_fx()


func _swap_state_fx() -> void:
	if _state_fx != null and is_instance_valid(_state_fx):
		_state_fx.call(&"leave")
	_state_fx = MoveFx.state_fx(self, _state)


func _watch_state() -> void:
	var now: int = fighter.world.tick if fighter.world != null else 0
	match fighter.status:
		Fighter.Status.KO:
			if _state != &"knockdown":
				_enter(&"knockdown")
		Fighter.Status.HITSTUN:
			if _state != &"hit" and _state != &"hit_heavy":
				_stun_total = fighter.stun_ticks
				_enter(&"hit")
		Fighter.Status.MOVE:
			if _state != &"move" or fighter.current != _move:
				_begin_move()
			elif _move != null and _move.pose() != _move_pose:
				_begin_move()
		_:
			if _state == &"move":
				_move = null
			var want: StringName = _scene if _scene != &"" and not _scene_over() else &"idle"
			if fighter.guarding:
				want = &"guard"
			elif Vector2(fighter.vel.x, fighter.vel.z).length() > 0.6:
				want = &"run"
			if _state != want:
				_enter(want)


## An entrance is over when its last drawing has been shown.
func _scene_over() -> bool:
	return String(_scene).begins_with("intro") and Stepped.tick() - _entered >= int(RigLibrary.clip(_trade, _scene).length)


func _process(_delta: float) -> void:
	if fighter == null or body == null or body.model == null:
		return
	_light()
	advance()
	_draw()


## Follow the simulation: notice a change of state and set off the clip
## events that have come due. A match calls this once a frame. The move
## viewer calls it after every tick it steps, so that stepping many ticks at
## once still sets each effect off at its own moment.
func advance() -> void:
	if fighter == null or body == null or body.model == null:
		return
	_watch_state()
	if _state == &"move" and clip != null and _move != null:
		_fire_events(clip, RigClip.beat_at(float(_move.t), timing) if clip.beats else float(_move.t))
	else:
		var playing: Array = _reaction()
		var c: RigClip = playing[0]
		if c != null and not c.loop:
			_fire_events(c, float(playing[1]))


## Back to the stance, with nothing remembered. For a new round or a new take.
func reset() -> void:
	_move = null
	clip = null
	_string = 0
	_light_tick = -1000
	_light_length = 0
	_stun_total = 0
	if _state_fx != null and is_instance_valid(_state_fx):
		_state_fx.free()
	_state_fx = null
	_state = &""
	_last_pose = null
	for prop: Node3D in _props:
		if is_instance_valid(prop):
			prop.queue_free()
	_props.clear()
	_enter(&"idle")


## The clip a fighter who is not attacking shows, where it is in that clip
## (ticks), and the clip's name.
func _reaction() -> Array:
	var now: int = fighter.world.tick if fighter.world != null else 0
	var name_now: StringName = _state
	var airborne: bool = fighter.pos.y > 0.12 and (_state == &"hit" or _state == &"hit_heavy")
	if airborne:
		name_now = &"flung"
	var c: RigClip = RigLibrary.clip(_trade, name_now)
	if c == null:
		c = RigLibrary.clip(_trade, &"idle")
	var at: float = float(now - _state_tick)
	if _scene != &"":
		at = float(Stepped.tick() - _entered)
	if (_state == &"hit" or _state == &"hit_heavy") and not airborne:
		# Stretch the reaction over the stun, and hold through the hit pause.
		var spent: float = float(_stun_total - fighter.stun_ticks)
		at = spent * c.length / maxf(float(_stun_total), 1.0)
	if c.loop:
		at = float(Stepped.tick())
	return [c, at, name_now, Stepped.tick() - _entered]


## A drawing on the way back to the stance. Feet that have somewhere to go
## step there one after the other; they do not slide.
static func _step_back(from: RigPose, to: RigPose, u: float) -> RigPose:
	var eased: float = u * u * (3.0 - 2.0 * u)
	var out: RigPose = RigPose.between(from, to, eased)
	var far_l: float = from.foot_l.distance_to(to.foot_l)
	var far_r: float = from.foot_r.distance_to(to.foot_r)
	if maxf(far_l, far_r) < 0.22:
		return out
	var u_l: float = clampf(u * 2.0 - (0.0 if far_l >= far_r else 1.0), 0.0, 1.0)
	var u_r: float = clampf(u * 2.0 - (1.0 if far_l >= far_r else 0.0), 0.0, 1.0)
	out.foot_l = from.foot_l.lerp(to.foot_l, u_l) + Vector3(0, sin(u_l * PI) * minf(0.12, far_l * 0.25), 0)
	out.foot_r = from.foot_r.lerp(to.foot_r, u_r) + Vector3(0, sin(u_r * PI) * minf(0.12, far_r * 0.25), 0)
	out.step_l = from.step_l.lerp(to.step_l, u_l)
	out.step_r = from.step_r.lerp(to.step_r, u_r)
	return out


func _draw() -> void:
	var pose: RigPose
	var key: String
	var cut: bool = false
	if _state == &"move" and clip != null and _move != null:
		# Drawings are counted from the start of the move, so the hit always
		# lands on a new one.
		clip_tick = float((_move.t / Sim.POSE_TICKS) * Sim.POSE_TICKS)
		key = "%s/%d/%d" % [clip.name, _state_tick, int(clip_tick)]
		if key != _shown:
			pose = clip.sample(RigClip.beat_at(clip_tick, timing) if clip.beats else clip_tick)
	else:
		var playing: Array = _reaction()
		var c: RigClip = playing[0]
		var name_now: StringName = playing[2]
		var at: float = floorf(float(playing[1]) / Sim.POSE_TICKS) * Sim.POSE_TICKS
		key = "%s/%d/%d" % [name_now, _state_tick, int(at)]
		if name_now == &"idle" and _recover_from != null:
			var since: int = int(playing[2 + 1])
			if since < RECOVER:
				key += "/%d" % (since / Sim.POSE_TICKS)
				if key != _shown:
					pose = _step_back(_recover_from, c.sample(at), float((since / Sim.POSE_TICKS + 1) * Sim.POSE_TICKS) / RECOVER)
			else:
				_recover_from = null
		if key != _shown and pose == null:
			pose = c.sample(at)
			cut = _shown.get_slice("/", 0) != String(name_now) and (name_now == &"knockdown" or name_now == _scene)
	if pose == null:
		return
	_shown = key
	_last_pose = pose
	pose = _turned(pose)
	var wind := Vector3.ZERO
	if fighter.vel.length_squared() > 0.25:
		wind = global_transform.basis.inverse() * -fighter.vel * 0.5
	body.show_pose(pose, cut, wind)


## Run and dash follow the direction of travel, not the aim.
func _turned(pose: RigPose) -> RigPose:
	var moving: bool = _state == &"run" or (_state == &"move" and fighter.current_slot == Sim.SLOT_MOBILITY)
	var flat := Vector2(fighter.vel.x, fighter.vel.z)
	if not moving or flat.length() < 0.6:
		return pose
	var angle: float = rad_to_deg(fighter.facing.angle_to(flat))
	var out: RigPose = pose.copy()
	if absf(angle) > 115.0:
		# Backing away: keep facing the aim and lean back off it.
		out.hip_rot.x -= 14.0
		out.trunk.x -= 8.0
		out.turn = -(angle - signf(angle) * 180.0) * 0.6
	else:
		out.turn = -clampf(angle, -80.0, 80.0)
		out.look = Vector3(out.look.x, clampf(angle, -70.0, 70.0), out.look.z)
	return out


## Set off each of a clip's events once, as its moment is reached. `at` is in
## the clip's own time: beats for a move, ticks for a reaction.
func _fire_events(from: RigClip, at: float) -> void:
	if from == null or fx_root == null:
		return
	for i: int in from.events.size():
		if _fired.has(i):
			continue
		var e: Dictionary = from.events[i]
		if at >= float(e["at"]):
			_fired[i] = true
			# The effect starts from the drawing it belongs to, not from the
			# one before it.
			_draw()
			MoveFx.spawn(self, e)


func _light() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	# The drawing a hit lands on, the body burns warm round its edges and keeps
	# its colours, so who was hit can still be seen. The element's colour is
	# in the burst.
	var flash: float = 0.0
	if fighter.world != null and fighter.world.tick - fighter.last_hit_tick <= 3 and fighter.hit_pause > 0:
		flash = 1.0
	body.set_key_light(RigBody.key_light_for(cam), flash, HIT_FLASH)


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
