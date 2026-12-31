extends DashMove
## Flue Jump, the Emberwright's dodge: straight out over whatever is on the
## floor. Pressed again on the way, or with a light, it ends in a flying kick,
## and a kick that lands goes straight into the first punch.
##
## params:
##   kick_from (int): the first tick of the flight the leg is out
##   kick_recovery (int): what comes after a kick, in place of the short stop

var _kicks: bool = false
var _struck: Array[int] = []
var _leg_out: bool = false


func begin(inp: InputRecord) -> void:
	super(inp)
	_kicks = false
	_leg_out = false
	_struck.clear()


func step(inp: InputRecord, pressed: int) -> bool:
	if not _kicks and t > 0 and t < settles_at() and (pressed & (InputRecord.MOBILITY | InputRecord.LIGHT)) != 0:
		_kicks = true
		fighter.spend_press()
	return super(inp, pressed)


func flies() -> bool:
	return t >= data.startup and t < settles_at()


func kicks() -> bool:
	return _kicks


## Drawing only: the plain flight and the one with a leg out are two clips.
func pose() -> StringName:
	return &"kick" if _kicks else super()


func total_ticks() -> int:
	return settles_at() + (int(data.params["kick_recovery"]) if _kicks else data.recovery)


func opens_at(next: StringName) -> int:
	if not _kicks:
		return super(next)
	return settles_at() + 1 if next == Sim.SLOT_LIGHT and not _struck.is_empty() and fighter.clean else total_ticks()


func leads_to(next: StringName) -> bool:
	return next == Sim.SLOT_LIGHT if _kicks else super(next)


func on_tick() -> void:
	if not _kicks or t < data.startup + int(data.params["kick_from"]) or t >= settles_at():
		return
	var w: SimWorld = fighter.world
	if not _leg_out:
		_leg_out = true
		w.fire_cue(&"flying_kick", fighter.pos, fighter.element.id, {"slot": fighter.slot, "facing": _dir})
	for target: Fighter in w.fighters:
		if not w.can_hit(fighter.slot, target) or _struck.has(target.slot):
			continue
		var off: Vector2 = target.pos2() - fighter.pos2()
		if off.length() > data.radius + Fighter.RADIUS or off.dot(_dir) < 0.0 or target.pos.y > Fighter.HEIGHT \
				or not w.collision.segment_clear(fighter.pos2(), target.pos2(), Fighter.CHEST):
			continue
		var hit: HitInfo = HitInfo.from_move(data, fighter, _dir)
		hit.position = target.chest()
		_struck.append(target.slot)
		if target.receive_hit(hit) != HitInfo.Result.IGNORED:
			fighter.add_hit_pause(data.hit_pause)


func control_velocity(inp: InputRecord) -> Vector2:
	if t >= settles_at() and _kicks:
		return _dir * fighter.walk_speed() * 0.4
	# The leg has met somebody: the flight ends there.
	return super(inp) * (0.15 if not _struck.is_empty() else 1.0)
