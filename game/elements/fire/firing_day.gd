extends MoveBehaviour
## Firing Day, the Emberwright's signature: a breath, a leap forward, and a
## cone of flame that rolls out from the kick. It breaks a guard, throws
## whoever it meets, and leaves the ground alight behind it.
##
## params:
##   leaps (float): metres of the leap, and leaps_from (int), the tick it
##     leaves the floor
##   rolls (int): ticks the front of the flame takes to reach the end
##   fires (Array of float): how far along the middle it leaves fire

var _hit: Array[int] = []
var _burnt: Array[Cover] = []
var _leaps: float = 0.0
var _from: Vector2 = Vector2.ZERO


func begin(inp: InputRecord) -> void:
	super(inp)
	_hit.clear()
	_burnt.clear()
	_leaps = 0.0
	fighter.world.fire_cue(&"breath_in", fighter.pos, fighter.element.id, {"slot": fighter.slot, "data": data})


func tracks_aim() -> bool:
	return t < data.startup


func drives() -> bool:
	return t >= int(data.params["leaps_from"]) and t < data.startup


func flies() -> bool:
	return drives()


func control_velocity(inp: InputRecord) -> Vector2:
	if drives():
		var from: int = int(data.params["leaps_from"])
		return fighter.facing * (_leaps / Sim.DT) * Stride.share(t - from, data.startup - from, 0.25)
	return super(inp) if t < data.startup else Vector2.ZERO


## How far out the front of the flame is, metres.
func front() -> float:
	return data.reach * clampf(float(t - data.startup) / float(data.params["rolls"]), 0.0, 1.0)


func on_tick() -> void:
	var w: SimWorld = fighter.world
	if t == int(data.params["leaps_from"]):
		var far: float = float(data.params["leaps"])
		var target: Fighter = fighter.in_front(far + 2.0, 40.0)
		if target != null:
			far = clampf(target.pos2().distance_to(fighter.pos2()) - 1.6, 0.0, far)
		_leaps = far
	if t == data.startup:
		_from = fighter.pos2()
		w.fire_cue(&"cone", fighter.pos, fighter.element.id, {"slot": fighter.slot, "data": data, "facing": fighter.facing})
	if t <= data.startup or t > data.startup + data.active:
		return
	var far: float = front()
	var half: float = deg_to_rad(data.arc_degrees) * 0.5
	for target: Fighter in w.fighters:
		if not w.can_hit(fighter.slot, target) or _hit.has(target.slot) or target.pos.y > Fighter.HEIGHT * 1.4:
			continue
		var off: Vector2 = target.pos2() - _from
		if off.length() > far + Fighter.RADIUS or (off.length() > 0.6 and absf(fighter.facing.angle_to(off)) > half) \
				or _sheltered(target.pos2()):
			continue
		var hit: HitInfo = HitInfo.from_move(data, fighter, off if off.length() > 0.05 else fighter.facing)
		hit.position = target.chest()
		_hit.append(target.slot)
		if target.receive_hit(hit) != HitInfo.Result.IGNORED:
			fighter.add_hit_pause(data.hit_pause)
	for c: Cover in w.covers():
		if c.is_solid() and c.kind in [Cover.Kind.RAISED, Cover.Kind.BOULDER] and not _burnt.has(c):
			var off: Vector2 = c.obstacle.center - _from
			if off.length() < far + c.obstacle.radius and absf(fighter.facing.angle_to(off)) < half:
				_burnt.append(c)
				c.take_damage(data.damage, fighter.slot)
	var before: float = far - data.reach / float(data.params["rolls"])
	for at: float in data.params["fires"]:
		if at > before and at <= far:
			w.ground.pour(fighter, _from + fighter.facing * at)


## Only the stones that never break keep it off somebody.
func _sheltered(at: Vector2) -> bool:
	return not fighter.world.collision.segment_clear(_from, at, 2.4)


func reset() -> void:
	super()
	_hit.clear()
	_burnt.clear()
