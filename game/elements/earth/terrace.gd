extends MoveBehaviour
## Terrace, the Stonewright's guard. Holding it is the ordinary guard, which
## the fighter handles. Raised just as a blow lands it is a perfect guard:
## the wall is shoved forward along the floor and hits whatever is close.


func on_perfect_guard(_hit: HitInfo) -> void:
	var wall: Projectile = Projectile.launch(fighter, data, fighter.pos2() + fighter.facing * 0.6, fighter.facing)
	wall.hit.answer = true
	wall.leave_no_mark()
