class_name GroundView
extends Node3D
## Draws what the fight has left on the arena floor: wet ground, burning
## ground, steam, and what water and fire have done to raised stone. It only
## reads SimWorld.ground and the covers, twelve times a second, and changes
## nothing in the simulation.
##
## Steam is opaque, like everything else in this picture, so a cloud really
## does hide what is in it. For the player it would also hide their own
## fighter; when they stand in a cloud, or one comes between them and the
## camera, it thins to the mist on the floor, which still shows where it ends.

const MARK: Shader = preload("res://game/vfx/ground/ground_mark.gdshader")
const STEAM: Shader = preload("res://game/vfx/ground/steam.gdshader")
const FLAME: Shader = preload("res://game/vfx/ground/ground_flame.gdshader")
const STONE_STATE: Shader = preload("res://game/vfx/ground/stone_state.gdshader")
## Height above the floor, with a little more for each newer mark so that
## overlapping ones never flicker.
const LIFT: float = 0.012
const LIFT_STEP: float = 0.002
## Drawings a mark takes to spread, and over which it breaks up at the end.
const SPREAD_DRAWINGS: int = 3
const WEAR_DRAWINGS: int = 12
## A mark the rules take away at once (water boiled off, steam blown clear)
## breaks up in this many drawings; its own end takes longer.
const LEAVE_DRAWINGS: float = 2.6

var world: SimWorld
var camera: Camera3D
## Fighter this picture is for. With no single player it stays null, and
## nobody is hidden beyond what the clouds themselves cover.
var viewer: Fighter

var _marks: Dictionary[int, MarkNode] = {}
## Out of the rules, and still breaking up.
var _leaving: Array[MarkNode] = []
## By the stone's instance id: the stone itself may be freed at any time.
var _stones: Dictionary[int, ShaderMaterial] = {}
var _last_drawing: int = -1


func attach(sim_world: SimWorld, view: Camera3D) -> void:
	world = sim_world
	camera = view
	name = "Ground"


func _process(_delta: float) -> void:
	if world == null:
		return
	var follow: FollowCamera = camera as FollowCamera if is_instance_valid(camera) else null
	viewer = follow.target if follow != null else null
	_show_fighters()
	_show_marks(Stepped.moment() / Sim.POSE_TICKS)
	var drawing: int = Stepped.drawing()
	if drawing != _last_drawing:
		_last_drawing = drawing
		_show_stones(drawing)


## Steam hides a fighter whole: no foot or lifted hand pokes out of it.
func _show_fighters() -> void:
	for f: Fighter in world.fighters:
		f.visible = viewer == null or not _in_steam(f) or not world.ground.hides(f, viewer)


func _in_steam(f: Fighter) -> bool:
	return world.ground.mark_under(f.pos2(), Ground.Kind.STEAM) != null


func _show_marks(drawing: float) -> void:
	var seen: Dictionary[int, bool] = {}
	var order: int = 0
	for m: Ground.Mark in world.ground.marks:
		seen[m.id] = true
		order += 1
		var node: MarkNode = _marks.get(m.id)
		if node == null:
			node = make(m.kind, m.id)
			_marks[m.id] = node
			add_child(node)
		node.position = Vector3(m.at.x, LIFT + LIFT_STEP * order, m.at.y)
		node.mark = m
		node.show_mark(m, drawing, _in_the_way(m))
	for id: int in _marks.keys():
		if not seen.has(id):
			_marks[id].left = drawing
			_leaving.append(_marks[id])
			_marks.erase(id)
	for i: int in range(_leaving.size() - 1, -1, -1):
		var old: MarkNode = _leaving[i]
		if old.mark == null or old.worn(old.mark, drawing) >= 1.0 or drawing < old.left:
			old.queue_free()
			_leaving.remove_at(i)
		else:
			old.show_mark(old.mark, drawing, _in_the_way(old.mark))


## One mark's drawing, not yet in the scene.
static func make(kind: Ground.Kind, id: int) -> MarkNode:
	var node: MarkNode = SteamNode.new() if kind == Ground.Kind.STEAM else FloorNode.new()
	node.build(kind, id)
	return node


## A cloud that holds the player, or lies between them and the camera.
func _in_the_way(m: Ground.Mark) -> bool:
	if m.kind != Ground.Kind.STEAM or viewer == null:
		return false
	var own: Vector2 = viewer.pos2()
	if m.holds(own):
		return true
	var eye := Vector2(camera.global_position.x, camera.global_position.z)
	return Geometry2D.get_closest_point_to_segment(m.at, eye, own).distance_to(m.at) < m.radius + 0.3


func _show_stones(drawing: int) -> void:
	for id: int in _stones.keys():
		if not is_instance_id_valid(id) or not (instance_from_id(id) as Cover).alive:
			_stones.erase(id)
	for c: Cover in world.covers():
		var id: int = c.get_instance_id()
		var wants: bool = c.is_solid() and (c.muddy or c.glow_left > 0)
		if not wants:
			if _stones.has(id):
				_paint_stone(c, null)
				_stones.erase(id)
			continue
		if not _stones.has(id):
			_stones[id] = ShaderMaterial.new()
			_stones[id].shader = STONE_STATE
			_stones[id].set_shader_parameter(&"seed", float(id % 97))
			_paint_stone(c, _stones[id])
		dress_stone(_stones[id], c.glow_left > 0, drawing,
			clampf(float(c.glow_left) / world.ground.rules.glow_ticks, 0.0, 1.0))


static func dress_stone(paint: ShaderMaterial, hot: bool, drawing: int, strength: float) -> void:
	var fire: ElementDef = ElementRegistry.get_element(&"fire")
	paint.set_shader_parameter(&"hot", hot)
	paint.set_shader_parameter(&"body_color", fire.main if hot else Color("6b5a4a"))
	paint.set_shader_parameter(&"light_color", fire.accent if hot else Color("8a7a63"))
	paint.set_shader_parameter(&"deep_color", fire.shadow if hot else Color("4a3d38"))
	paint.set_shader_parameter(&"drawing", float(drawing))
	paint.set_shader_parameter(&"strength", strength)


func _paint_stone(c: Cover, paint: ShaderMaterial) -> void:
	for n: StringName in [&"Whole", &"Cracked"]:
		var holder: Node = c.get_node_or_null(NodePath(n))
		if holder != null:
			paint_parts(holder, paint)


## Lay `paint` over everything under `holder` that is stone.
static func paint_parts(holder: Node, paint: ShaderMaterial) -> void:
	for part: Node in holder.find_children("*", "MeshInstance3D", true, false) + [holder]:
		# The dust that comes up with a stone is not stone.
		if part is MeshInstance3D and part.name != &"Line" and not Paint.is_paint(part as MeshInstance3D):
			(part as MeshInstance3D).material_overlay = paint


class MarkNode extends Node3D:
	var born: float = 0.0
	var mark: Ground.Mark
	## The drawing at which the rules took it away.
	var left: float = INF

	func build(_kind: Ground.Kind, id: int) -> void:
		born = Stepped.moment() / Sim.POSE_TICKS
		name = "Mark%d" % id
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	func show_mark(_m: Ground.Mark, _drawing: float, _low: bool) -> void:
		pass

	## 0 to 1 while the mark spreads: fast at first, and it comes to rest.
	func spread(drawing: float) -> float:
		var to_go: float = 1.0 - clampf((drawing - born + 0.4) / SPREAD_DRAWINGS, 0.0, 1.0)
		return 1.0 - to_go * to_go

	## 0 until the last second, then up to 1. Sooner once the rules are done
	## with it.
	func worn(m: Ground.Mark, drawing: float) -> float:
		var over: float = 1.0 - float(m.ticks_left) / (WEAR_DRAWINGS * Sim.POSE_TICKS)
		return clampf(maxf(over, 0.0) + maxf(drawing - left, 0.0) / LEAVE_DRAWINGS, 0.0, 1.0)


## Wet or burning ground: one painted square, and small flames on the fire.
class FloorNode extends MarkNode:
	const FLAMES: int = 15
	static var _card: QuadMesh
	static var _burns: ShaderMaterial

	var _paint: ShaderMaterial
	var _plane: MeshInstance3D
	var _flames: MultiMesh
	var _dice := RandomNumberGenerator.new()
	var _id: int = 0

	func build(kind: Ground.Kind, id: int) -> void:
		super(kind, id)
		_id = id
		var fire: bool = kind == Ground.Kind.FIRE
		var def: ElementDef = ElementRegistry.get_element(&"fire" if fire else &"water")
		_paint = ShaderMaterial.new()
		_paint.shader = MARK
		_paint.set_shader_parameter(&"burning", fire)
		_paint.set_shader_parameter(&"seed", float(id % 61))
		_paint.set_shader_parameter(&"body_color", def.main if fire else WaterFx.MAIN)
		_paint.set_shader_parameter(&"light_color", def.accent if fire else WaterFx.FOAM)
		_paint.set_shader_parameter(&"deep_color", def.shadow if fire else WaterFx.DARK)
		_plane = MeshInstance3D.new()
		_plane.mesh = PlaneMesh.new()
		_plane.material_override = _paint
		_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_plane)
		if fire:
			_flames = _cards()

	func _cards() -> MultiMesh:
		if _card == null:
			_card = QuadMesh.new()
			_card.size = Vector2(0.78, 1.0)
			_card.center_offset = Vector3(0, 0.5, 0)
			_burns = ShaderMaterial.new()
			_burns.shader = FLAME
			_burns.set_shader_parameter(&"main_color", FireFx.MAIN)
			_burns.set_shader_parameter(&"core_color", FireFx.CORE)
			_burns.set_shader_parameter(&"dark_color", FireFx.DARK)
			_burns.set_shader_parameter(&"hot_color", FireFx.HOT)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = _card
		many.instance_count = FLAMES
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = many
		mi.material_override = _burns
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		return many

	func show_mark(m: Ground.Mark, drawing: float, _low: bool) -> void:
		(_plane.mesh as PlaneMesh).size = Vector2.ONE * m.radius * 2.7
		_paint.set_shader_parameter(&"radius", m.radius)
		_paint.set_shader_parameter(&"spread", spread(drawing))
		_paint.set_shader_parameter(&"worn", worn(m, drawing))
		_paint.set_shader_parameter(&"drawing", float(drawing))
		if _flames != null:
			_light(m, drawing)

	## Flames stand in a loose ring with a few inside it. Each keeps its
	## place, its height and its lean, and leaps a little as it burns.
	func _light(m: Ground.Mark, drawing: float) -> void:
		var view: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
		var turn: float = view.global_rotation.y if view != null else 0.0
		var life: float = spread(drawing) * (1.0 - 0.8 * worn(m, drawing))
		var tall: float = 0.78 if m.fed else 0.55
		for i: int in FLAMES:
			_dice.seed = _id * 101 + i
			var angle: float = TAU * (i + _dice.randf() * 0.7) / FLAMES
			var out: float = m.radius * (_dice.randf_range(0.72, 0.95) if i % 3 != 0 else _dice.randf_range(0.15, 0.6))
			var foot := Vector3(cos(angle) * out, 0.0, sin(angle) * out)
			var height: float = maxf(0.01, tall * _dice.randf_range(0.7, 1.7) * life * (1.0 + 0.16 * sin(drawing * 0.9 + i * 2.4)))
			var width: float = _dice.randf_range(0.8, 1.3) * minf(1.0, 0.3 + life) * (1.0 if _dice.randf() < 0.5 else -1.0)
			# Face the camera, and lean a little to one side or the other.
			var stand := Basis(Vector3.UP, turn) * Basis(Vector3.BACK, _dice.randf_range(-0.2, 0.2))
			_flames.set_instance_transform(i, Transform3D(stand * Basis.from_scale(Vector3(width, height, 1)), foot))


## Steam: round, solid, two-tone puffs piled into a cloud.
class SteamNode extends MarkNode:
	const PUFFS: int = 20
	const LIGHT := Color("f6f1e8")
	const MIDDLE := Color("e3dcd2")
	const SHADE := Color("bdb2a6")
	const LINE := Color("8d8177")
	static var _ball: SphereMesh

	var _paint: ShaderMaterial
	var _many: MultiMesh
	var _cloud: MultiMeshInstance3D
	var _id: int = 0
	## 0 standing, 1 thinned to the mist on the floor.
	var _thin: float = 0.0
	var _last: float = -1.0
	var _mist: ShaderMaterial
	var _floor: MeshInstance3D

	func build(kind: Ground.Kind, id: int) -> void:
		super(kind, id)
		_id = id
		if _ball == null:
			_ball = SphereMesh.new()
			_ball.radius = 1.0
			_ball.height = 2.0
			_ball.radial_segments = 28
			_ball.rings = 14
		_paint = ShaderMaterial.new()
		_paint.shader = STEAM
		_paint.set_shader_parameter(&"light_color", LIGHT)
		_paint.set_shader_parameter(&"mid_color", MIDDLE)
		_paint.set_shader_parameter(&"deep_color", SHADE)
		_many = MultiMesh.new()
		_many.transform_format = MultiMesh.TRANSFORM_3D
		_many.mesh = _ball
		_many.instance_count = PUFFS
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = _many
		mi.material_override = _paint
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_cloud = mi
		_mist = ShaderMaterial.new()
		_mist.shader = MARK
		_mist.set_shader_parameter(&"mist", true)
		_mist.set_shader_parameter(&"seed", float(id % 61))
		_mist.set_shader_parameter(&"body_color", MIDDLE)
		_mist.set_shader_parameter(&"light_color", LIGHT)
		_mist.set_shader_parameter(&"deep_color", SHADE)
		_floor = MeshInstance3D.new()
		_floor.mesh = PlaneMesh.new()
		_floor.material_override = _mist
		_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_floor)

	func show_mark(m: Ground.Mark, drawing: float, low: bool) -> void:
		# Around the player it starts as the mist it would thin to.
		var went: float = drawing - _last if _last >= 0.0 else INF
		_last = drawing
		_thin = move_toward(_thin, 1.0 if low else 0.0, 0.34 * went)
		_paint.set_shader_parameter(&"drawing", float(drawing))
		(_floor.mesh as PlaneMesh).size = Vector2.ONE * m.radius * 2.7
		_mist.set_shader_parameter(&"radius", m.radius)
		_mist.set_shader_parameter(&"spread", spread(drawing))
		_mist.set_shader_parameter(&"worn", worn(m, drawing))
		_mist.set_shader_parameter(&"drawing", float(drawing))
		var dice := RandomNumberGenerator.new()
		# It wells up off the floor from small puffs, and goes as wisps: there
		# its puffs swell and sink but stay puffs.
		var here: float = clampf(spread(drawing), 0.0, 1.0)
		var gone: float = clampf(maxf(_thin, worn(m, drawing)), 0.0, 1.0)
		_paint.set_shader_parameter(&"wear", maxf(gone, 0.5 * (1.0 - here)))
		_cloud.visible = gone < 0.99 and here > 0.0
		var size: float = (1.0 - 0.22 * gone) * lerpf(0.35, 1.0, here)
		var sunk: float = (1.0 - 0.45 * gone) * lerpf(0.25, 1.0, here)
		for i: int in PUFFS:
			dice.seed = _id * 131 + i
			# Twelve round the edge, six over them, two on top.
			var tier: int = 0 if i < 12 else (1 if i < 18 else 2)
			var angle: float = TAU * (i + dice.randf() * 0.5) / [12, 6, 2][tier] + tier * 0.4
			var out: float = m.radius * [0.78, 0.45, 0.16][tier] * dice.randf_range(0.93, 1.04)
			var ball: float = m.radius * [0.235, 0.33, 0.3][tier] * dice.randf_range(0.8, 1.22)
			var high: float = [0.5, 1.2, 1.85][tier] + dice.randf_range(-0.14, 0.2)
			# Rolls slowly, each puff in its own time.
			high += sin(drawing * 0.35 + i * 1.7) * 0.07
			ball *= 1.0 + 0.05 * sin(drawing * 0.28 + i * 2.3)
			angle += drawing * 0.006
			ball *= size
			out *= 1.0 + 0.18 * gone
			var at := Vector3(cos(angle) * out, high * sunk, sin(angle) * out)
			_many.set_instance_transform(i, Transform3D(
				Basis(Vector3.UP, i * 1.3).scaled(Vector3(ball, ball * 0.88, ball)), at))
