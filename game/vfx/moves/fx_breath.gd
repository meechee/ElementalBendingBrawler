class_name FxBreath
extends Node3D
## The breath before Firing Day: thin flames are drawn in from all round,
## winding, to a small hard fire in front of the chest that grows until it is
## let go. It lasts as long as the wind-up and goes with it if that is broken.

const THREADS: int = 5

var fighter: Fighter
var move: MoveBehaviour
var _last: int = -1


static func of(who: Fighter) -> FxBreath:
	var b := FxBreath.new()
	b.fighter = who
	b.move = who.current
	return b


func _process(_delta: float) -> void:
	if not is_instance_valid(fighter) or fighter.status != Fighter.Status.MOVE or fighter.current != move or move.phase() > 0:
		queue_free()
		return
	if Stepped.tick() == _last:
		return
	_last = Stepped.tick()
	var fire: FlameField = FlameField.of(fighter)
	var u: float = float(move.t) / move.data.startup
	var to: Vector3 = fighter.pos + Vector3(fighter.facing.x * 0.45, 1.05, fighter.facing.y * 0.45)
	for i: int in THREADS:
		# Each is drawn in once and starts again further round.
		var own: float = fposmod(u * 2.2 + i / float(THREADS), 1.0)
		var turn: float = i * TAU / THREADS + floorf(u * 2.2 + i / float(THREADS)) * 0.9 + own * 2.8
		var far: float = lerpf(2.2, 0.15, own)
		var out := Vector3(cos(turn), 0, sin(turn))
		var round_ := Vector3(-sin(turn), 0, cos(turn))
		if _last % 2 == i % 2:
			fire.lick(to + out * far + Vector3(0, lerpf(-0.75, 0.0, own), 0), round_ * 3.4 * (1.0 - own * 0.6) - out * 3.0,
				lerpf(0.13, 0.26, own), 0.22, 0.5 + 0.4 * own, 1.3, 2.0, 1.0)
	if _last % 2 == 0:
		fire.lick(to, Vector3(0, 0.9, 0), 0.18 + 0.50 * u * u, 0.20, 1.2, 0.8, 3.0, 4.0)
