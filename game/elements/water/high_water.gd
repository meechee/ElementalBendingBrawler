extends MoveBehaviour
## High Water, the Tidewright's signature. A column is drawn up out of the
## arena while they drift, hangs for a moment, and falls the length of a
## lane. It breaks a guard and carries whoever it meets along the lane.
##
## params:
##   width (float): how wide the lane is, metres
##   hangs (int): ticks the column stands before it falls
##   falls (int): ticks the front of it takes to reach the end
##   pools (Array of float): how far along the lane it leaves water

var _hit: Array[int] = []
var _from: Vector2 = Vector2.ZERO
var _way: Vector2 = Vector2.ZERO
var _length: float = 0.0
## How far the front had come on the tick before.
var _down_to: float = 0.0


func begin(inp: InputRecord) -> void:
	super(inp)
	_hit.clear()
	_length = 0.0
	_down_to = 0.0
	fighter.world.fire_cue(&"column_rises", fighter.pos, fighter.element.id, {"slot": fighter.slot, "data": data})


func tracks_aim() -> bool:
	return t < data.startup


func move_scale() -> float:
	return data.move_scale if t < data.startup else 0.0


## How long the lane is: to its full reach, or to the wall.
func lane() -> float:
	return _length


## How far along the lane the front of the water is, metres.
func front() -> float:
	var hangs: int = int(data.params["hangs"])
	return _length * clampf(float(t - data.startup - hangs) / float(data.params["falls"]), 0.0, 1.0)


func on_tick() -> void:
	var w: SimWorld = fighter.world
	if t == data.startup:
		_from = fighter.pos2()
		_way = fighter.facing
		_length = data.reach
		# Only the wall and the tall stones that never break stop it.
		var met: Dictionary = w.collision.sweep_circle(_from, _from + _way * data.reach, 0.3, 2.4)
		if not met.is_empty():
			_length = _from.distance_to(met["point"])
		w.fire_cue(&"column_falls", fighter.pos, fighter.element.id,
			{"slot": fighter.slot, "data": data, "facing": _way, "length": _length})
	var far: float = front()
	if far <= 0.0 or t > data.startup + data.active:
		return
	for target: Fighter in w.fighters:
		if not w.can_hit(fighter.slot, target) or _hit.has(target.slot):
			continue
		var off: Vector2 = target.pos2() - _from
		var along: float = off.dot(_way)
		if along < -Fighter.RADIUS or along > far + Fighter.RADIUS \
				or absf(off.cross(_way)) > float(data.params["width"]) * 0.5 + Fighter.RADIUS \
				or target.pos.y > Fighter.HEIGHT:
			continue
		var hit: HitInfo = HitInfo.from_move(data, fighter, _way)
		hit.position = target.chest()
		_hit.append(target.slot)
		if target.receive_hit(hit) != HitInfo.Result.IGNORED:
			fighter.add_hit_pause(data.hit_pause)
	# It lies still once it has come down, so where it was is remembered: every
	# part of it lands once.
	var before: float = _down_to
	_down_to = far
	for at: float in data.params["pools"]:
		if at > before and at <= far:
			w.ground.pour(fighter, _from + _way * at)
	if far >= _length and before < _length:
		w.fire_cue(&"column_lands", fighter.pos, fighter.element.id,
			{"slot": fighter.slot, "data": data, "facing": _way, "length": _length})
		for c: Cover in w.covers():
			if c.is_solid() and c.kind in [Cover.Kind.RAISED, Cover.Kind.BOULDER]:
				var off: Vector2 = c.obstacle.center - _from
				if off.dot(_way) > 0.0 and off.dot(_way) < _length + c.obstacle.radius \
						and absf(off.cross(_way)) < float(data.params["width"]) * 0.5 + c.obstacle.radius:
					c.take_damage(data.damage, fighter.slot)


func reset() -> void:
	super()
	_hit.clear()


func phase() -> int:
	if t < data.startup:
		return 0
	return 1 if t < data.startup + data.active else 2
