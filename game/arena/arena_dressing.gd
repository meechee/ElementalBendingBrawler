class_name ArenaDressing
extends RefCounted
## Draws the Quarrelstone. All placeholder shapes built in code, following
## the bible's split: the backdrop is painted, mid-value and has no lines;
## cover is flat colour with lines, like the fighters.

const CREAM := Color(0.87, 0.82, 0.70)
const WARM_GREY := Color(0.76, 0.71, 0.62)
const WALL_A := Color(0.78, 0.71, 0.60)
const WALL_B := Color(0.69, 0.62, 0.54)
const BLUR: float = 1.5
const CANVAS: Array[Color] = [
	Color(0.80, 0.62, 0.42), Color(0.52, 0.70, 0.72), Color(0.76, 0.73, 0.84),
	Color(0.84, 0.58, 0.50), Color(0.86, 0.80, 0.62), Color(0.62, 0.72, 0.56),
]


static func lined(parent: Node3D, node_name: String, mesh: Mesh, base: Color, shadow: Color,
		offset: Vector3 = Vector3.ZERO, line_px: float = Toon.LINE_SILHOUETTE) -> Node3D:
	var holder := Node3D.new()
	holder.name = node_name
	holder.position = offset
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Toon.material(base, shadow, 0.0)
	holder.add_child(mi)
	holder.add_child(Shapes.hull_instance(Shapes.smooth_hull(mesh), Toon.line_of(shadow), line_px))
	parent.add_child(holder)
	return holder


static func rubble(parent: Node3D, spread: float, seed_value: int, base: Color, shadow: Color) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Rubble"
	holder.visible = false
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i: int in 5:
		var r: float = rng.randf_range(0.16, 0.3)
		var mi := MeshInstance3D.new()
		mi.mesh = Shapes.rock(r, seed_value * 7 + i, Vector3(1, 0.7, 1))
		mi.material_override = Toon.material(base, shadow, 0.0)
		mi.position = Vector3(rng.randf_range(-spread, spread), r * 0.5, rng.randf_range(-spread * 0.4, spread * 0.4))
		holder.add_child(mi)
	parent.add_child(holder)
	return holder


static func pillar(cover: Cover, radius: float, height: float, base: Color, shadow: Color) -> void:
	var shaft := CylinderMesh.new()
	shaft.top_radius = radius * 0.92
	shaft.bottom_radius = radius
	shaft.height = height
	shaft.radial_segments = 10
	shaft.rings = 1
	var whole: Node3D = lined(cover, "Whole", shaft, base, shadow, Vector3(0, height * 0.5, 0))
	var cap := CylinderMesh.new()
	cap.top_radius = radius * 1.25
	cap.bottom_radius = radius * 1.05
	cap.height = 0.35
	cap.radial_segments = 10
	lined(whole, "Cap", cap, base.lerp(Color.WHITE, 0.12), shadow, Vector3(0, height * 0.5 + 0.17, 0))
	var foot := CylinderMesh.new()
	foot.top_radius = radius * 1.1
	foot.bottom_radius = radius * 1.25
	foot.height = 0.3
	foot.radial_segments = 10
	lined(whole, "Foot", foot, base.lerp(Color.BLACK, 0.08), shadow, Vector3(0, -height * 0.5 + 0.15, 0))


static func low_wall(cover: Cover, half: Vector2, height: float, base: Color, shadow: Color,
		seed_value: int) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(half.x * 2.0, height, half.y * 2.0)
	var whole: Node3D = lined(cover, "Whole", box, base, shadow, Vector3(0, height * 0.5, 0))
	# A timber rail and a draped cloth, so fire has something to burn later.
	var rail := BoxMesh.new()
	rail.size = Vector3(half.x * 2.0 + 0.3, 0.14, half.y * 2.0 + 0.16)
	lined(whole, "Rail", rail, Color(0.55, 0.40, 0.28), Color(0.33, 0.24, 0.24),
		Vector3(0, height * 0.5 + 0.07, 0), Toon.LINE_FINE)
	var cloth := BoxMesh.new()
	cloth.size = Vector3(0.9, 0.7, half.y * 2.0 + 0.22)
	var canvas: Color = CANVAS[seed_value % CANVAS.size()]
	lined(whole, "Cloth", cloth, canvas, Toon.shadow_of(canvas),
		Vector3(half.x * 0.45 * (1.0 if seed_value % 2 == 0 else -1.0), height * 0.5 - 0.28, 0), Toon.LINE_FINE)
	# Cracked: the same wall, darker, with a bite out of the top.
	var cracked := Node3D.new()
	cracked.name = "Cracked"
	cracked.visible = false
	cover.add_child(cracked)
	var widths: Array[float] = [0.34, 0.2, 0.46]
	var heights: Array[float] = [1.0, 0.62, 0.86]
	var x: float = -half.x
	for i: int in 3:
		var w: float = half.x * 2.0 * widths[i]
		var part := BoxMesh.new()
		part.size = Vector3(w, height * heights[i], half.y * 2.0)
		lined(cracked, "Part%d" % i, part, base.lerp(Color(0.5, 0.45, 0.42), 0.35), shadow,
			Vector3(x + w * 0.5, height * heights[i] * 0.5, 0))
		x += w
	rubble(cover, half.x * 0.8, 40 + seed_value, base, shadow)


static func boulder(cover: Cover, radius: float, seed_value: int, base: Color, shadow: Color) -> void:
	var squash := Vector3(1.0, 0.98, 1.0)
	var whole := Node3D.new()
	whole.name = "Whole"
	whole.position.y = radius * 0.85
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.rock(radius * 1.1, seed_value, squash)
	mi.material_override = Toon.material(base, shadow, 0.0)
	whole.add_child(mi)
	whole.add_child(Shapes.hull_instance(Shapes.rock_hull(radius * 1.1, seed_value, squash), Toon.line_of(shadow)))
	cover.add_child(whole)
	# Cracked: split into two leaning halves.
	var cracked := Node3D.new()
	cracked.name = "Cracked"
	cracked.visible = false
	cover.add_child(cracked)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var half_squash := Vector3(0.62, 0.95, 1.0)
		var holder := Node3D.new()
		holder.position = Vector3(side * radius * 0.42, radius * 0.8, 0)
		holder.rotation.z = -side * 0.16
		var part := MeshInstance3D.new()
		part.mesh = Shapes.rock(radius * 1.05, seed_value + 1 + i, half_squash)
		part.material_override = Toon.material(base.lerp(Color(0.5, 0.45, 0.42), 0.3), shadow, 0.0)
		holder.add_child(part)
		holder.add_child(Shapes.hull_instance(
			Shapes.rock_hull(radius * 1.05, seed_value + 1 + i, half_squash), Toon.line_of(shadow)))
		cracked.add_child(holder)
	rubble(cover, radius * 0.9, seed_value, base, shadow)


static func brazier(cover: Cover, radius: float, height: float) -> void:
	var stone := Color(0.62, 0.58, 0.56)
	var shadow := Color(0.38, 0.35, 0.44)
	var plinth := CylinderMesh.new()
	plinth.top_radius = radius * 0.7
	plinth.bottom_radius = radius
	plinth.height = height * 0.7
	plinth.radial_segments = 8
	var whole: Node3D = lined(cover, "Whole", plinth, stone, shadow, Vector3(0, height * 0.35, 0))
	var bowl := CylinderMesh.new()
	bowl.top_radius = radius * 1.1
	bowl.bottom_radius = radius * 0.6
	bowl.height = height * 0.3
	bowl.radial_segments = 8
	lined(whole, "Bowl", bowl, Color(0.42, 0.36, 0.36), Color(0.26, 0.22, 0.3), Vector3(0, height * 0.5, 0))
	var flame := BrazierFlame.new()
	flame.position.y = height * 0.65
	whole.add_child(flame)


## The cistern itself: painted floor with a water channel, the curved wall,
## a ledge, awnings and a crowd of blobs. No lines on any of it.
static func cistern(parent: Node3D, radius: float) -> void:
	var floor_mesh := CylinderMesh.new()
	floor_mesh.top_radius = radius
	floor_mesh.bottom_radius = radius
	floor_mesh.height = 0.4
	floor_mesh.radial_segments = 64
	var floor_node := MeshInstance3D.new()
	floor_node.name = "Floor"
	floor_node.mesh = floor_mesh
	floor_node.position.y = -0.2
	var floor_mat: ShaderMaterial = Toon.painted(CREAM, WARM_GREY, 0.3)
	floor_mat.set_shader_parameter(&"floor_radius", radius)
	floor_node.material_override = floor_mat
	floor_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(floor_node)

	var wall_height: float = 6.0
	var wall := MeshInstance3D.new()
	wall.name = "CisternWall"
	wall.mesh = _ring_wall(radius, radius + 3.5, wall_height, 72)
	var wall_mat: ShaderMaterial = Toon.painted(WALL_A, WALL_B, 0.22)
	wall_mat.set_shader_parameter(&"streak", 0.35)
	wall.material_override = wall_mat
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	parent.add_child(wall)

	# Awnings: one per wedge, muted canvas.
	for i: int in 6:
		var a: float = (i + 0.5) * TAU / 6.0
		var awning := MeshInstance3D.new()
		var quad := BoxMesh.new()
		quad.size = Vector3(7.0, 0.08, 3.4)
		awning.mesh = quad
		awning.material_override = Toon.painted(CANVAS[i], CANVAS[i].darkened(0.12), 0.6)
		awning.position = Vector3(sin(a), 0, cos(a)) * (radius + 4.6) + Vector3(0, wall_height + 3.0, 0)
		awning.rotation = Vector3(-0.3, a, 0)
		parent.add_child(awning)

	# The crowd: soft blobs on the ledge, kept in middle values.
	var blob := SphereMesh.new()
	blob.radius = 0.38
	blob.height = 1.1
	blob.radial_segments = 8
	blob.rings = 4
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = blob
	mm.instance_count = 150
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in mm.instance_count:
		var a: float = rng.randf() * TAU
		var r: float = radius + rng.randf_range(0.9, 3.0)
		var t := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(0.85, 1.15)),
			Vector3(sin(a) * r, wall_height + 0.55, cos(a) * r))
		mm.set_instance_transform(i, t)
		var c: Color = CANVAS[rng.randi() % CANVAS.size()].lerp(Color(0.6, 0.55, 0.5), rng.randf_range(0.3, 0.7))
		mm.set_instance_color(i, c)
	var crowd := MultiMeshInstance3D.new()
	crowd.name = "Crowd"
	crowd.multimesh = mm
	var crowd_mat := StandardMaterial3D.new()
	crowd_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	crowd_mat.vertex_color_use_as_albedo = true
	crowd.material_override = crowd_mat
	crowd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(crowd)


## Four landmarks beyond the rim, one per trade's great work. Scenery only.
static func skyline(parent: Node3D, radius: float) -> void:
	var far: float = radius + 20.0
	var hazy_a := Color(0.72, 0.70, 0.66)
	var hazy_b := Color(0.64, 0.63, 0.64)
	var root := Node3D.new()
	root.name = "Skyline"
	parent.add_child(root)
	# Stepped stone terrace.
	var terrace := Node3D.new()
	terrace.position = _ring_point(far, deg_to_rad(45))
	terrace.rotation.y = deg_to_rad(45)
	root.add_child(terrace)
	for i: int in 4:
		_block(terrace, Vector3(22.0 - i * 5.0, 4.0, 10.0 - i * 2.0), Vector3(0, 2.0 + i * 4.0, -i * 1.0),
			hazy_a.lerp(Color(0.74, 0.66, 0.5), 0.3), hazy_b)
	# Timber trestle aqueduct.
	var aqueduct := Node3D.new()
	aqueduct.position = _ring_point(far, deg_to_rad(135))
	aqueduct.rotation.y = deg_to_rad(135)
	root.add_child(aqueduct)
	var timber := Color(0.62, 0.52, 0.42)
	_block(aqueduct, Vector3(40.0, 1.2, 2.4), Vector3(0, 15.0, 0), timber, timber.darkened(0.15))
	for i: int in 6:
		var x: float = -17.5 + i * 7.0
		_block(aqueduct, Vector3(0.8, 15.0, 0.8), Vector3(x, 7.5, 0), timber, timber.darkened(0.15))
		var brace: MeshInstance3D = _block(aqueduct, Vector3(0.5, 9.5, 0.5), Vector3(x + 3.5, 9.0, 0), timber, timber.darkened(0.15))
		brace.rotation.z = 0.8 if i % 2 == 0 else -0.8
	# Lattice wind tower with turning sails.
	var tower := Node3D.new()
	tower.position = _ring_point(far, deg_to_rad(225))
	tower.rotation.y = deg_to_rad(225)
	root.add_child(tower)
	var lilac := Color(0.70, 0.69, 0.76)
	for i: int in 4:
		var leg: MeshInstance3D = _block(tower, Vector3(0.7, 24.0, 0.7),
			Vector3(-2.2 if i % 2 == 0 else 2.2, 12.0, -2.2 if i < 2 else 2.2), lilac, lilac.darkened(0.12))
		leg.rotation.z = 0.08 if i % 2 == 0 else -0.08
	for i: int in 5:
		_block(tower, Vector3(5.2 - i * 0.5, 0.4, 5.2 - i * 0.5), Vector3(0, 4.0 + i * 4.5, 0), lilac, lilac.darkened(0.12))
	var sails := WindSails.new()
	sails.position = Vector3(0, 24.0, -3.2)
	tower.add_child(sails)
	for i: int in 4:
		var sail: MeshInstance3D = _block(sails, Vector3(1.6, 8.0, 0.15), Vector3(0, 4.6, 0), Color(0.82, 0.80, 0.74), Color(0.7, 0.68, 0.7))
		var arm := Node3D.new()
		arm.rotation.z = i * PI * 0.5
		sails.add_child(arm)
		sail.reparent(arm, false)
	# Brick bottle kiln stack.
	var kiln := Node3D.new()
	kiln.position = _ring_point(far, deg_to_rad(315))
	root.add_child(kiln)
	var brick := Color(0.74, 0.58, 0.52)
	for i: int in 2:
		var body := CylinderMesh.new()
		body.bottom_radius = 6.0 - i * 1.0
		body.top_radius = 4.6 - i * 2.8
		body.height = 9.0 if i == 0 else 12.0
		body.radial_segments = 14
		var mi := MeshInstance3D.new()
		mi.mesh = body
		mi.material_override = Toon.painted(brick, brick.darkened(0.14), 0.25)
		mi.position = Vector3(0, 4.5 if i == 0 else 15.0, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		kiln.add_child(mi)


static func light_and_sky(parent: Node3D) -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-47, 140, 0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	# The two-tone shaders turn the shadow into a hard edge, so the shadow map
	# has to be smooth before that: a wide enough blur rounds off its texels.
	sun.shadow_blur = BLUR
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 62.0
	sun.directional_shadow_split_1 = 0.1
	sun.directional_shadow_split_2 = 0.25
	sun.directional_shadow_split_3 = 0.5
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.2
	parent.add_child(sun)

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.45, 0.66, 0.82)
	sky_mat.sky_horizon_color = Color(0.93, 0.87, 0.74)
	sky_mat.ground_horizon_color = Color(0.93, 0.87, 0.74)
	sky_mat.ground_bottom_color = Color(0.80, 0.72, 0.60)
	sky_mat.sky_curve = 0.2
	sky_mat.sun_angle_max = 0.0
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
	parent.add_child(world_env)


static func _block(parent: Node3D, size: Vector3, at: Vector3, a: Color, b: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = Toon.painted(a, b, 0.2)
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _ring_point(r: float, angle: float) -> Vector3:
	return Vector3(sin(angle) * r, 0, cos(angle) * r)


## Inner face, flat top ledge and outer face of a ring wall.
static func _ring_wall(inner: float, outer: float, height: float, segments: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in segments:
		var a0: float = TAU * i / segments
		var a1: float = TAU * (i + 1) / segments
		var d0 := Vector3(sin(a0), 0, cos(a0))
		var d1 := Vector3(sin(a1), 0, cos(a1))
		var up := Vector3(0, height, 0)
		_quad(st, d0 * inner, d1 * inner, d1 * inner + up, d0 * inner + up, -(d0 + d1).normalized())
		_quad(st, d0 * inner + up, d1 * inner + up, d1 * outer + up, d0 * outer + up, Vector3.UP)
		_quad(st, d1 * outer, d0 * outer, d0 * outer + up, d1 * outer + up, (d0 + d1).normalized())
	return st.commit()


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	for v: Vector3 in [a, b, c, a, c, d]:
		st.set_normal(n)
		st.add_vertex(v)
	# Both windings, so the wall shows from either side.
	for v: Vector3 in [a, c, b, a, d, c]:
		st.set_normal(n)
		st.add_vertex(v)
