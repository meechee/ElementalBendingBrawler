extends ProjectileMove
## Skipping Stones, the Tidewright's special: three frozen discs that glance
## off cover once each. When all three find the same fighter the last one
## slows them.
##
## params: count, interval, skips (see ProjectileMove and Projectile),
## slows (int): ticks of slowing for the last disc.

var _hits: Dictionary[int, int] = {}


func begin(inp: InputRecord) -> void:
	super(inp)
	_hits.clear()


func released(shot: Projectile) -> void:
	shot.on_struck = _struck


func _struck(target: Fighter, result: HitInfo.Result) -> void:
	if result != HitInfo.Result.HIT:
		return
	_hits[target.slot] = _hits.get(target.slot, 0) + 1
	if _hits[target.slot] == int(data.params["count"]):
		target.slow(int(data.params["slows"]))
		fighter.world.fire_cue(&"slowed", target.pos, fighter.element.id, {"slot": target.slot})
