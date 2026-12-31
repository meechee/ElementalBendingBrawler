class_name ViewerYard
extends Arena
## The move viewer's floor: one stretch of the Quarrelstone dressed the way
## the whole arena is meant to end up. The backdrop is painted and has no
## lines: paving, the cistern wall with its tide marks, awnings, a sky. The
## cover has lines, like the fighters. The afternoon sun is low, so one
## hard shadow, the wall's, lies across the floor.
##
## It is the same size as the real arena and uses the real cover rules, so a
## move behaves here exactly as it does in a match.

const FLOOR: Shader = preload("res://game/viewer/yard/painted_floor.gdshader")
const WALL: Shader = preload("res://game/viewer/yard/painted_wall.gdshader")
const SKY: Shader = preload("res://game/viewer/yard/painted_sky.gdshader")

const WALL_HEIGHT: float = 6.0
const WALL_THICK: float = 3.5
const STONE := Color(0.84, 0.78, 0.67)
const STONE_SHADOW := Color(0.52, 0.48, 0.56)
const STONE_DARK := Color(0.72, 0.66, 0.58)
const TIMBER := Color(0.56, 0.41, 0.29)
const TIMBER_SHADOW := Color(0.33, 0.24, 0.26)
const CANVAS: Array[Color] = [
	Color(0.83, 0.64, 0.45), Color(0.56, 0.71, 0.74), Color(0.78, 0.74, 0.85),
	Color(0.85, 0.60, 0.52), Color(0.87, 0.81, 0.63), Color(0.64, 0.73, 0.58),
]
## Direction the sunlight travels. Late afternoon: low, from the right of
## the square-on view and a little in front, so the fighter on show is lit
## from the front, and the cistern wall on the sun's side throws its shadow
## a third of the way across the floor.
const SUN := Vector3(-0.816, -0.375, -0.436)

var _floor: ShaderMaterial
var _drawing: int = -1


func _init() -> void:
	radius = 18.0
	name = "Yard"


func spawn_points(_count: int) -> Array[Dictionary]:
	return [
		{"position": MoveStage.SPOT - MoveStage.AXIS * 1.5, "facing": MoveStage.AXIS},
		{"position": MoveStage.SPOT + MoveStage.AXIS * 1.5, "facing": -MoveStage.AXIS},
	]


# The cover stands behind the line the two fight along, where it frames the
# picture and is out of every take's way.
func _build_cover(with_visuals: bool) -> void:
	var pillar: Cover = add_round_cover(Cover.Kind.PILLAR, Vector2(-7.4, -13.6), Quarrelstone.PILLAR_RADIUS,
		Quarrelstone.PILLAR_HEIGHT)
	pillar.name = "Pillar"
	var wall: Cover = add_box_cover(Cover.Kind.LOW_WALL, Vector2(4.6, -14.2), Quarrelstone.WALL_HALF, 0.12,
		Quarrelstone.WALL_HEIGHT, Quarrelstone.WALL_TOUGHNESS, Quarrelstone.WALL_CRACKS_AT)
	wall.name = "LowWall"
	var boulder: Cover = add_round_cover(Cover.Kind.BOULDER, Vector2(10.6, -11.2), Quarrelstone.BOULDER_RADIUS,
		Quarrelstone.BOULDER_HEIGHT, Quarrelstone.BOULDER_TOUGHNESS, Quarrelstone.BOULDER_CRACKS_AT)
	boulder.name = "Boulder"
	if with_visuals:
		YardDressing.pillar(pillar, Quarrelstone.PILLAR_RADIUS, Quarrelstone.PILLAR_HEIGHT)
		YardDressing.low_wall(wall, Quarrelstone.WALL_HALF, Quarrelstone.WALL_HEIGHT, CANVAS[1])
		YardDressing.boulder(boulder, Quarrelstone.BOULDER_RADIUS, 31)


func _build_scenery() -> void:
	_floor = ShaderMaterial.new()
	_floor.shader = FLOOR
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.4
	disc.radial_segments = 96
	var floor_node := MeshInstance3D.new()
	floor_node.name = "Floor"
	floor_node.mesh = disc
	floor_node.position.y = -0.2
	floor_node.material_override = _floor
	floor_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_node)

	var wall_mat := ShaderMaterial.new()
	wall_mat.shader = WALL
	wall_mat.set_shader_parameter(&"wall_radius", radius)
	wall_mat.set_shader_parameter(&"wall_height", WALL_HEIGHT)
	var wall := MeshInstance3D.new()
	wall.name = "CisternWall"
	wall.mesh = YardDressing.ring_wall(radius, radius + WALL_THICK, WALL_HEIGHT, 96)
	wall.material_override = wall_mat
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(wall)
	YardDressing.piers(self, radius, WALL_HEIGHT, wall_mat)
	YardDressing.awnings(self, radius, WALL_HEIGHT, CANVAS)
	YardDressing.crowd(self, radius, WALL_HEIGHT, CANVAS)
	ArenaDressing.skyline(self, radius)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.basis = Basis.looking_at(SUN.normalized())
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	# The two-tone shaders turn the shadow into a hard edge, so the shadow
	# map is blurred first to round off its texels (as in the arena).
	sun.shadow_blur = 1.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 60.0
	sun.directional_shadow_split_1 = 0.1
	sun.directional_shadow_split_2 = 0.25
	sun.directional_shadow_split_3 = 0.5
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.2
	add_child(sun)

	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = SKY
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world_env := WorldEnvironment.new()
	world_env.name = "Sky"
	world_env.environment = env
	add_child(world_env)


func _process(_delta: float) -> void:
	# The channel's water is redrawn on the drawing clock, like everything
	# else that moves.
	var d: int = Stepped.drawing()
	if _floor != null and d != _drawing:
		_drawing = d
		_floor.set_shader_parameter(&"drawing", float(d))
