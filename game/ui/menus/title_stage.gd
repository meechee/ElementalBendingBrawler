class_name TitleStage
extends Node3D
## What stands behind the title: the arena at rest and the two fighters
## facing off across it, seen by a camera that drifts slowly. Nothing here fights; no match is running.

const DRIFT_SECONDS: float = 40.0
const APART: float = 6.2
## Vector2.orthogonal() of a direction on the floor points to its left as
## the camera sees it, so right is minus one.
const RIGHT_IS: float = -1.0

var scene: MatchScene
var camera: Camera3D
var _time: float = 0.0
var _near: Vector2 = Vector2.ZERO
var _way: Vector2 = Vector2(0, -1)


func build(tier: GraphicsTier) -> void:
	var cfg: MatchConfig = MatchConfig.duel(&"earth", &"earth")
	SeatLooks.dress(cfg)
	scene = MatchScene.new()
	add_child(scene)
	scene.start(cfg, tier, false, false)
	# The world never steps: they stand and breathe, and that is all.
	scene.brawl.process_mode = Node.PROCESS_MODE_DISABLED
	scene.brawl.set_physics_process(false)
	_find_a_place()
	scene.world.fighters[0].reset_for_round(_near, _way)
	scene.world.fighters[1].reset_for_round(_near + _way * APART, -_way)
	camera = Camera3D.new()
	camera.fov = 38.0
	camera.far = 400.0
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	camera.current = true
	_place()


## Who the two of them are: the nearer one, and the one across from them.
func cast(near: StringName, far: StringName) -> void:
	var who: Array[StringName] = [near, far]
	for i: int in 2:
		var f: Fighter = scene.world.fighters[i]
		var look: LookRecord = SeatLooks.look(who[i], 1 if i == 1 and far == near else 0)
		if f.element != null and f.element.id == who[i] and f.look != null and f.look.equals(look):
			continue
		for child: Node in f.get_children():
			if child is FighterVisual:
				f.remove_child(child)
				child.queue_free()
		f.set_element(ElementRegistry.get_element(who[i]))
		f.look = look
		RigFactory.for_fighter(f).bind(f)


func _process(delta: float) -> void:
	if camera == null:
		return
	_time += delta
	_place()


## Somewhere on the floor, whatever arena is built, with room for the two of
## them and nothing between the camera and either one. The middle of the
## arena is wanted behind them.
func _find_a_place() -> void:
	var col: CollisionWorld = scene.world.collision
	var best: float = INF
	for ring: float in [0.45, 0.55, 0.35, 0.65]:
		for step: int in 24:
			for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0]:
				var out: Vector2 = Vector2.from_angle(TAU * step / 24.0)
				var near: Vector2 = out * col.arena_radius * ring
				var way: Vector2 = (-out).rotated(turn)
				var far: Vector2 = near + way * APART
				var cost: float = absf(turn) * 0.4 + absf(ring - 0.45) * 3.0
				for spot: Vector2 in [near, far]:
					if col.resolve_circle(spot, 1.0, 0.0).distance_to(spot) > 0.01:
						cost += 5.0
				for u: float in [0.0, 0.5, 1.0]:
					var eye: Vector2 = _eye(near, way, u)
					if col.resolve_circle(eye, 0.5, 0.5).distance_to(eye) > 0.01:
						cost += 8.0
					for spot: Vector2 in [near, far, far + way.orthogonal() * -1.0, far + way.orthogonal()]:
						if not col.segment_clear(eye, spot, 0.5):
							cost += 3.0
				if cost < best:
					best = cost
					_near = near
					_way = way


## `u` runs 0 to 1 and back over a slow drift.
static func _eye(near: Vector2, way: Vector2, u: float) -> Vector2:
	return near - way * lerpf(3.3, 2.9, u) + way.orthogonal() * RIGHT_IS * lerpf(1.5, 1.9, u)


## Low beside the near fighter, the far one waiting beyond their shoulder.
## Both stand in the right half of the picture; the menu has the left.
func _place() -> void:
	var u: float = 0.5 - 0.5 * cos(_time * TAU / DRIFT_SECONDS)
	var at: Vector2 = _eye(_near, _way, u)
	var to_near: Vector2 = (_near - at).normalized()
	# Look to the left of the near fighter, so they stand right of the middle.
	var gaze: Vector2 = to_near.rotated(-0.13)
	camera.global_position = Vector3(at.x, lerpf(0.8, 1.25, u), at.y)
	camera.look_at(camera.global_position + Vector3(gaze.x, lerpf(0.08, -0.03, u), gaze.y))
