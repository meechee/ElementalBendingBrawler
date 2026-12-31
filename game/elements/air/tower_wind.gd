extends MoveBehaviour
## Tower Wind, the Galewright's signature. Three quick steps round a small
## circle, then they stand still in the middle of a whirl. It opens out,
## breaks the guard of whoever it reaches, picks them and every loose stone
## off the floor, carries them round, and throws the lot outward at the end.
## Stopping the Galewright drops everybody.
##
## params:
##   opens (int): ticks the whirl takes to reach its full width
##   catches (float): how much of the damage is done in the catching
##   carries (float), lifts (float): how far out and how high it carries them
##   stone (MoveData): a stone it has picked up, as it is thrown

## Radians a second they go round, and the fastest anyone is moved, metres a
## second: below what a body breaks on stone at.
const TURNS: float = 2.6
const FASTEST: float = 6.6
## How quickly somebody caught comes to where it carries them, a share a tick.
const DRAWS: float = 0.12

var _held: Array[int] = []
var _met: Array[int] = []
var _stones: Array[float] = []
var _middle: Vector2 = Vector2.ZERO


func begin(inp: InputRecord) -> void:
	super(inp)
	_let_go()
	fighter.world.fire_cue(&"wind_gathers", fighter.pos, fighter.element.id, {"slot": fighter.slot, "data": data})


func move_scale() -> float:
	return data.move_scale if t < data.startup else 0.0


## How far out the whirl reaches, metres.
func width() -> float:
	return data.reach * clampf(float(t - data.startup) / float(data.params["opens"]), 0.0, 1.0)


func on_tick() -> void:
	var w: SimWorld = fighter.world
	if t == data.startup:
		_middle = fighter.pos2()
		w.fire_cue(&"tower_rises", fighter.pos, fighter.element.id, {"slot": fighter.slot, "data": data, "facing": fighter.facing})
		w.ground.strike(fighter, data)
	if t <= data.startup or t > data.startup + data.active:
		return
	if t == data.startup + data.active:
		_throw()
		return
	for them: Fighter in w.fighters:
		if not w.can_hit(fighter.slot, them):
			continue
		if _held.has(them.slot):
			_carry(them)
		elif not _met.has(them.slot) and them.pos2().distance_to(_middle) <= width() + Fighter.RADIUS and not _sheltered(them.pos2()):
			_catch(them)
	for c: Cover in w.covers():
		if c.is_solid() and not c.rooted and c.kind in [Cover.Kind.RAISED, Cover.Kind.BOULDER] \
				and c.obstacle.center.distance_to(_middle) <= width():
			_stones.append((c.obstacle.center - _middle).angle() - _turned())
			w.fire_cue(&"stone_whirled", c.position, fighter.element.id, {"slot": fighter.slot})
			c.consume(fighter.slot)


func on_interrupt() -> void:
	for them: Fighter in _carried():
		them.stun_ticks = mini(them.stun_ticks, 10)
	_let_go()


func finish() -> void:
	super()
	_let_go()


## How far round the whirl has gone.
func _turned() -> float:
	return (t - data.startup) * Sim.DT * TURNS


func _catch(them: Fighter) -> void:
	_met.append(them.slot)
	var hit: HitInfo = HitInfo.from_move(data, fighter, (them.pos2() - _middle).orthogonal())
	hit.damage = float(data.params["catches"])
	hit.knockback = FASTEST * 0.5
	hit.lift = 5.0
	hit.hitstun = data.startup + data.active - t + 12
	hit.hit_pause = 4
	hit.position = them.chest()
	if them.receive_hit(hit) != HitInfo.Result.IGNORED:
		_held.append(them.slot)
	else:
		_met.erase(them.slot)


## One tick further round, and up.
func _carry(them: Fighter) -> void:
	if them.status != Fighter.Status.HITSTUN or them.hit_pause > 0:
		return
	var off: Vector2 = them.pos2() - _middle
	var out: float = lerpf(off.length(), float(data.params["carries"]), DRAWS)
	var want: Vector2 = _middle + (off if off.length() > 0.05 else fighter.facing).normalized().rotated(TURNS * Sim.DT) * out
	them.knock = ((want - them.pos2()) / Sim.DT).limit_length(FASTEST)
	them.vel.y = (float(data.params["lifts"]) - them.pos.y) * DRAWS / Sim.DT + Fighter.GRAVITY * Sim.DT
	them.stun_ticks = maxi(them.stun_ticks, 12)


func _throw() -> void:
	var w: SimWorld = fighter.world
	w.fire_cue(&"tower_throws", fighter.pos, fighter.element.id, {"slot": fighter.slot, "data": data})
	for them: Fighter in _carried():
		var off: Vector2 = them.pos2() - _middle
		var hit: HitInfo = HitInfo.from_move(data, fighter, off if off.length() > 0.05 else fighter.facing)
		hit.damage = data.damage - float(data.params["catches"])
		hit.position = them.chest()
		them.receive_hit(hit)
		fighter.add_hit_pause(data.hit_pause)
	var stone: MoveData = data.params["stone"]
	for angle: float in _stones:
		var way: Vector2 = Vector2.from_angle(angle + _turned())
		Projectile.launch(fighter, stone, _middle + way * float(data.params["carries"]), way)
	_let_go()


func _carried() -> Array[Fighter]:
	var out: Array[Fighter] = []
	for them: Fighter in fighter.world.fighters if fighter.world != null else []:
		if _held.has(them.slot) and them.status == Fighter.Status.HITSTUN:
			out.append(them)
	return out


func _let_go() -> void:
	_held.clear()
	_met.clear()
	_stones.clear()


## Only the stones that never break keep it off somebody.
func _sheltered(at: Vector2) -> bool:
	return not fighter.world.collision.segment_clear(_middle, at, 2.4)
