class_name HitInfo
extends RefCounted
## One attack landing on one target.

enum Result { IGNORED, HIT, GUARDED, GUARD_BROKEN, PERFECT }

var damage: float = 0.0
## Direction the target is pushed, on the ground plane, unit length.
var direction: Vector2 = Vector2.ZERO
var knockback: float = 0.0
var lift: float = 0.0
var hitstun: int = 14
var hit_pause: int = 4
var breaks_guard: bool = false
## What a perfect guard sends back. It can only be blocked: two fighters who
## met each other's answers for ever would never finish.
var answer: bool = false
## The thrown thing that carried the blow, for a guard that sends it back.
var shot: Projectile
var source: int = -1
var move_id: StringName = &""
var element_id: StringName = &""
var position: Vector3 = Vector3.ZERO
## Tells one use of a move from the next: the tick it began. Every shot of a
## volley shares it.
var use: int = -1


static func from_move(data: MoveData, source_fighter: Fighter, dir: Vector2) -> HitInfo:
	var h := HitInfo.new()
	h.damage = data.damage
	h.knockback = data.knockback
	h.lift = data.lift
	h.hitstun = data.hitstun
	h.hit_pause = data.hit_pause
	h.breaks_guard = data.breaks_guard
	h.move_id = data.id
	h.direction = dir.normalized() if dir.length_squared() > 0.000001 else Vector2.ZERO
	if source_fighter != null:
		h.source = source_fighter.slot
		if source_fighter.current != null and source_fighter.world != null:
			h.use = source_fighter.world.tick - source_fighter.current.t
		if source_fighter.element != null:
			h.element_id = source_fighter.element.id
	return h


func copy() -> HitInfo:
	var h := HitInfo.new()
	h.damage = damage
	h.direction = direction
	h.knockback = knockback
	h.lift = lift
	h.hitstun = hitstun
	h.hit_pause = hit_pause
	h.breaks_guard = breaks_guard
	h.answer = answer
	h.shot = shot
	h.source = source
	h.move_id = move_id
	h.element_id = element_id
	h.position = position
	h.use = use
	return h
