class_name StrikeMove
extends MoveBehaviour
## Generic melee: during the active ticks, hit each enemy once if they are in
## reach, inside the arc in front, and not behind cover.

var _already_hit: Array[int] = []


func begin(inp: InputRecord) -> void:
	super(inp)
	_already_hit.clear()


func on_tick() -> void:
	if t <= data.startup or t > data.startup + data.active:
		return
	var w: SimWorld = fighter.world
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
		if dist > 0.05 and absf(fighter.facing.angle_to(off)) > half_arc:
			continue
		if not w.collision.segment_clear(fighter.pos2(), target.pos2(), Fighter.CHEST):
			continue
		var hit: HitInfo = HitInfo.from_move(data, fighter, off if dist > 0.05 else fighter.facing)
		hit.position = target.chest()
		_already_hit.append(target.slot)
		var result: HitInfo.Result = target.receive_hit(hit)
		if result != HitInfo.Result.IGNORED:
			# The attacker freezes with the target: the hit pause.
			fighter.hit_pause = maxi(fighter.hit_pause, data.hit_pause)


func control_velocity(inp: InputRecord) -> Vector2:
	var v: Vector2 = super(inp)
	# A short step into the strike.
	if t >= data.startup - 3 and t < data.startup + data.active:
		v += fighter.facing * float(data.params.get("lunge", 2.0))
	return v
