class_name RubbleField
extends Node3D
## What is left on the floor when stone breaks. Broken pieces fly, and a few
## stay where they fell until the round ends, so the floor shows where the
## fight has been. They are only a picture: nobody trips over them.

## Pieces that stay, over the whole floor. The oldest sink away first.
const MOST: int = 34
const EACH: int = 5
## Kept under a shin's height, so nothing here can be taken for cover.
const LARGEST: float = 0.17

var world: SimWorld
var _pieces: Array[Node3D] = []
var _count: int = 0


func attach(sim_world: SimWorld) -> void:
	world = sim_world
	world.cue.connect(_on_cue)
	world.combat_event.connect(func(e: CombatEvent) -> void:
		if e.type == CombatEvent.Type.ROUND_STARTED:
			clear())


func clear() -> void:
	for p: Node3D in _pieces:
		if is_instance_valid(p):
			p.queue_free()
	_pieces.clear()


func pieces() -> int:
	return _pieces.size()


func _on_cue(cue_name: StringName, at: Vector3, _element: StringName, _data: Dictionary) -> void:
	if cue_name == &"cover_rubble":
		shatter(at)


## Break a stone standing at `at`.
func shatter(at: Vector3) -> void:
	_count += 1
	var earth: ElementDef = ElementRegistry.get_element(&"earth")
	var seed_value: int = _count * 97 + int(at.x * 10.0) * 7 + int(at.z * 10.0)
	var up := Vector3(DrawnFx.rnd(seed_value, 1) - 0.5, 1.2, DrawnFx.rnd(seed_value, 2) - 0.5)
	var burst: FxShatter = FxShatter.make(earth, seed_value, 0.6, up)
	burst.position = at + Vector3(0, 0.7, 0)
	add_child(burst)
	for i: int in EACH:
		var angle: float = TAU * (i + DrawnFx.rnd(seed_value, i + 10)) / EACH
		var far: float = 0.25 + 0.95 * DrawnFx.rnd(seed_value, i + 20)
		var spot := Vector2(at.x + cos(angle) * far, at.z + sin(angle) * far)
		if spot.length() > world.collision.arena_radius - 0.3:
			continue
		var size: float = lerpf(0.11, LARGEST, DrawnFx.rnd(seed_value, i + 30))
		var piece: Node3D = EarthFx.stone(size, (seed_value + i) % 12, Vector3(1, 0.7, 1), earth, 1.0 if i == 0 else 0.0)
		piece.position = Vector3(spot.x, size * 0.32, spot.y)
		piece.rotation = Vector3(0.2, angle * 2.0, 0.1)
		add_child(piece)
		_pieces.append(piece)
	while _pieces.size() > MOST:
		var old: Node3D = _pieces.pop_front()
		if is_instance_valid(old):
			old.queue_free()
