class_name StrikeMove
extends MoveBehaviour
## Generic close attack: during the active ticks, hit each enemy once if they
## are in reach, inside the arc in front, and not behind cover. The reach and
## arc are the element's shape (a ribbon, a jet, a ring), not the limb.
##
## On the first active tick it fires the "swing" cue, which the effects layer
## turns into the move's drawn effect. A subclass can react to each hit in
## on_hit().
##
## Until the strike goes out it follows the aim, and it steps up to
## data.closes metres to bring whoever is aimed at into reach, so a string
## carries the fighter along with whoever it is driving back.
##
## params: lunge (float, 2.0): metres a second stepped into the strike.

## The step ends this share of the reach away from them, not on their toes.
const CLOSES_TO: float = 0.7
## Only somebody within this angle of the aim is stepped towards.
const CLOSES_WITHIN: float = 40.0

var _already_hit: Array[int] = []
## Speed of the step in, metres a second, and the tick it starts.
var _step_in: float = 0.0
var _step_from: int = 0


func begin(inp: InputRecord) -> void:
	super(inp)
	_already_hit.clear()
	_step_in = 0.0
	if data.closes <= 0.0:
		return
	var target: Fighter = fighter.in_front(data.reach + data.closes + Fighter.RADIUS, CLOSES_WITHIN)
	if target == null:
		return
	var gap: float = target.pos2().distance_to(fighter.pos2()) - Fighter.RADIUS - data.reach * CLOSES_TO
	_step_from = data.startup / 3
	_step_in = clampf(gap, 0.0, data.closes) / ((data.startup - _step_from) * Sim.DT)


func drives() -> bool:
	return _step_in > 0.0 and t >= _step_from and t < data.startup


func tracks_aim() -> bool:
	return t < data.startup


func on_tick() -> void:
	if t <= data.startup or t > data.startup + data.active:
		return
	var w: SimWorld = fighter.world
	if t == data.startup + 1:
		w.fire_cue(&"swing", fighter.pos, fighter.element.id if fighter.element != null else &"",
			{"data": data, "facing": fighter.facing, "slot": fighter.slot})
		w.ground.strike(fighter, data)
	var half_arc: float = deg_to_rad(data.arc_degrees) * 0.5
	for target: Fighter in w.fighters:
		if not w.can_hit(fighter.slot, target) or _already_hit.has(target.slot):
			continue
		var off: Vector2 = target.pos2() - fighter.pos2()
		var dist: float = off.length()
		if dist > data.reach + Fighter.RADIUS:
			continue
		if absf(target.pos.y - fighter.pos.y) > Fighter.HEIGHT:
			continue
		if dist > 0.05 and half_arc < PI and absf(fighter.facing.angle_to(off)) > half_arc:
			continue
		if not w.collision.segment_clear(fighter.pos2(), target.pos2(), Fighter.CHEST):
			continue
		var hit: HitInfo = HitInfo.from_move(data, fighter, off if dist > 0.05 else fighter.facing)
		hit.position = target.chest()
		shape_hit(hit, target)
		_already_hit.append(target.slot)
		var result: HitInfo.Result = target.receive_hit(hit)
		if result != HitInfo.Result.IGNORED:
			# The attacker freezes with the target: the hit pause.
			fighter.add_hit_pause(data.hit_pause)
			on_hit(target, result)


## A last say in what this blow does to this target, before it lands.
func shape_hit(_hit: HitInfo, _target: Fighter) -> void:
	pass


## Called once for each enemy the strike lands on.
func on_hit(_target: Fighter, _result: HitInfo.Result) -> void:
	pass


func control_velocity(inp: InputRecord) -> Vector2:
	var v: Vector2 = super(inp)
	if drives():
		return fighter.facing * _step_in
	# A short step into the strike.
	if t >= data.startup - 3 and t < data.startup + data.active:
		v += fighter.facing * float(data.params.get("lunge", 2.0))
	return v
