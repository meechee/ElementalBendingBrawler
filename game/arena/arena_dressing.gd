class_name ArenaDressing
extends RefCounted
## Puts the Quarrelstone's models and paint together. The split comes from
## the bible: everything behind the fight is painted, keeps to middle values
## and has no line; cover on the floor has a line, like the fighters.
##
## Cover pieces are children named Whole, Cracked and Rubble, which Cover
## shows and hides. Every line is a mesh named Line.

## Twelve bays round the wall, thirty degrees each. Bay 0 is centred behind
## the first start, bay 6 behind the start opposite: those two are the gates
## a duel walks out of.
const BAYS: Array[StringName] = [
	&"BayGate", &"BayPlain", &"BayNiche", &"BaySluice", &"BayNiche", &"BayPlainB",
	&"BayGate", &"BayPlain", &"BayNiche", &"BaySluice", &"BayNiche", &"BayPlainB",
]
## Bays where the rear wall has come down and the world shows over it.
const FALLEN: Array[int] = [1, 5, 7, 10]
const SLUICES: Array[int] = [3, 9]
const BAY: float = TAU / 12.0
const CHANNEL_INNER: float = 15.6
const CHANNEL_OUTER: float = 16.7
const WATER_LEVEL: float = -0.045

## Which way the sunlight travels: from the side and a little behind a
## player on the first start, 38 degrees up. The rim's shadow then lies
## across about a third of the floor, short of the brazier.
const SUN_TURN: float = 1.92
const SUN_HEIGHT: float = 0.665
const BLUR: float = 1.5


static func piece(parent: Node3D, model: StringName, material: Material, piece_name: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = piece_name if piece_name != "" else String(model)
	mi.mesh = ArenaModels.mesh(model)
	mi.material_override = material
	parent.add_child(mi)
	return mi


static func no_shadow(mi: GeometryInstance3D) -> GeometryInstance3D:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# ------------------------------------------------------------------ cover ---

static func _state(cover: Cover, state: String) -> Node3D:
	var holder := Node3D.new()
	holder.name = state
	holder.visible = state == "Whole"
	cover.add_child(holder)
	return holder


static func _inked(parent: Node3D, model: StringName, material: Material, ink: Color,
		line_px: float = Toon.LINE_SILHOUETTE) -> void:
	# The line hangs under its own piece, so every one can be called Line.
	piece(parent, model, material).add_child(
		Shapes.hull_instance(ArenaModels.mesh(StringName(String(model) + "Line")), ink, line_px))


static func pillar(cover: Cover, style: int, stone: Material) -> void:
	_inked(_state(cover, "Whole"), StringName("Pillar%d" % style), stone, ArenaPaint.STONE_INK, 2.4)


static func boulder(cover: Cover, style: int, stone: Material) -> void:
	_inked(_state(cover, "Whole"), StringName("Boulder%d" % style), stone, ArenaPaint.STONE_INK)
	_inked(_state(cover, "Cracked"), StringName("BoulderCracked%d" % style), stone, ArenaPaint.STONE_INK)
	_inked(_state(cover, "Rubble"), &"BoulderRubble", stone, ArenaPaint.STONE_INK, 2.0)


static func low_wall(cover: Cover, style: int, wedge: int, stone: Material, timber: Material) -> void:
	var whole: Node3D = _state(cover, "Whole")
	_inked(whole, StringName("LowWall%d" % style), stone, ArenaPaint.STONE_INK, 2.2)
	_inked(whole, &"WallTimber", timber, ArenaPaint.TIMBER_INK, 2.2)
	var colour: Color = ArenaPaint.CLOTHS[wedge % ArenaPaint.CLOTHS.size()]
	_inked(whole, &"WallCloth", ArenaPaint.cloth(colour, colour.darkened(0.28), 0.0, wedge * 1.3, false),
		Toon.line_of(colour), 2.2)
	var cracked: Node3D = _state(cover, "Cracked")
	_inked(cracked, StringName("LowWallCracked%d" % style), stone, ArenaPaint.STONE_INK, 2.2)
	_inked(cracked, &"WallTimberCracked", timber, ArenaPaint.TIMBER_INK, 2.2)
	_inked(_state(cover, "Rubble"), &"WallRubble", stone, ArenaPaint.STONE_INK, 2.0)


static func brazier(cover: Cover) -> void:
	var whole: Node3D = _state(cover, "Whole")
	_inked(whole, &"Brazier", ArenaPaint.brazier_stone(), ArenaPaint.STONE_INK)
	no_shadow(piece(whole, &"Coals", ArenaPaint.make(ArenaPaint.STONE, {
		"dark": Color("5a1c22"), "mid": Color("c2412f"), "pale": Color("ff8a5c"), "lip_light": Color("ffd2b0"),
		"lip_dark": Color("43151d"), "growth": 0.0, "tucked": 0.0, "cracks": 0.0, "brush_scale": 1.2, "bounce": 0.6})))
	var flame := BrazierFlame.new()
	flame.position.y = 1.02
	whole.add_child(flame)


# ----------------------------------------------------------------- ground ---

static func ground(parent: Node3D, radius: float) -> void:
	var floor_node: MeshInstance3D = piece(parent, &"Floor", ArenaPaint.paving())
	no_shadow(floor_node)
	# The sand the stones are bedded in, either side of the channel.
	var bed: ShaderMaterial = ArenaPaint.make(ArenaPaint.BED)
	for band: Vector2 in [Vector2(0.0, CHANNEL_INNER), Vector2(CHANNEL_OUTER, radius + 0.7)]:
		var mi := MeshInstance3D.new()
		mi.name = "Bed%d" % int(band.x)
		mi.mesh = _band(band.x, band.y, 96)
		mi.material_override = bed
		mi.position.y = -0.03 if band.x == 0.0 else -0.018
		no_shadow(mi)
		parent.add_child(mi)
	var water := MeshInstance3D.new()
	water.name = "Channel"
	water.mesh = _band(CHANNEL_INNER - 0.05, CHANNEL_OUTER + 0.05, 128)
	water.material_override = ArenaPaint.make(ArenaPaint.WATER, {"kerb_width": CHANNEL_OUTER - CHANNEL_INNER + 0.1})
	water.position.y = WATER_LEVEL
	no_shadow(water)
	parent.add_child(water)
	piece(parent, &"Scatter", ArenaPaint.masonry())
	no_shadow(piece(parent, &"Grass", ArenaPaint.make(ArenaPaint.GRASS)))


# ------------------------------------------------------------------- rim ----

static func rim(parent: Node3D, detail: ArenaDetail) -> void:
	var stone: ShaderMaterial = ArenaPaint.masonry()
	var seats: ShaderMaterial = ArenaPaint.seating()
	var timber: ShaderMaterial = ArenaPaint.timber()
	var canvas: Array[Color] = [Color("e8cda2"), Color("dcbd92"), Color("ecd6ae"), Color("d8b488")]
	var wall := Node3D.new()
	wall.name = "CisternWall"
	parent.add_child(wall)
	for i: int in BAYS.size():
		var turn: float = (i - 0.5) * BAY
		var fallen: bool = i in FALLEN
		piece(wall, BAYS[i], stone, "Bay%d" % i).rotation.y = turn
		piece(wall, &"StandsRuined" if fallen else &"Stands", seats, "Stands%d" % i).rotation.y = turn
		if i in SLUICES:
			_sluice(wall, i * BAY)
		# A pole on every pier that holds up a corner of canvas.
		if not (fallen and (i + 11) % 12 in FALLEN):
			var pole: MeshInstance3D = piece(wall, &"AwningPole", timber, "Pole%d" % i)
			pole.rotation = Vector3(0, turn, 0.0)
		if fallen:
			continue
		var cloth: MeshInstance3D = piece(wall, &"Awning", ArenaPaint.cloth(canvas[i % 4], canvas[i % 4].darkened(0.16),
			4.5 if i % 3 == 0 else 0.0, i * 0.83, true), "Awning%d" % i)
		cloth.rotation.y = turn
		cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		cloth.extra_cull_margin = 0.5
	for i: int in FALLEN:
		_bunting(wall, (i - 0.5) * BAY, i)
	# A banner on each pier beside the two gates, above the heads of anyone
	# fighting below.
	for i: int in 4:
		_banner(wall, (0.5 if i % 2 == 0 else -0.5) * BAY + (PI if i > 1 else 0.0), ArenaPaint.CLOTHS[0 if i < 2 else 1], i)
	_crowd(parent, detail)


## A line of small flags where a bay has lost its awning.
static func _bunting(parent: Node3D, from: float, seed_value: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rope: ShaderMaterial = ArenaPaint.timber()
	var flags: int = 13
	var span: float = BAY
	var last := Vector3.ZERO
	var cord := SurfaceTool.new()
	cord.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in flags * 2 + 1:
		var s: float = float(i) / (flags * 2)
		var a: float = from + span * s
		var p := Vector3(sin(a) * 18.6, 8.75 - 1.15 * 4.0 * s * (1.0 - s), cos(a) * 18.6)
		if i > 0:
			for v: Vector3 in [last, p, p + Vector3(0, 0.035, 0), last, p + Vector3(0, 0.035, 0), last + Vector3(0, 0.035, 0)]:
				cord.set_normal(Vector3.UP)
				cord.set_color(Color(0.8, 0.5, 1, 0))
				cord.add_vertex(v)
		if i % 2 == 1:
			var side: Vector3 = Vector3(cos(a), 0, -sin(a)) * 0.24
			var inward := Vector3(-sin(a), 0, -cos(a))
			for c: Array in [[p - side, 0.0, 0.0], [p + side, 1.0, 0.0], [p + Vector3(0, -0.58, 0), 0.5, 1.0]]:
				st.set_normal(inward)
				st.set_uv(Vector2(c[1] + i * 0.37, c[2] * 0.8))
				st.set_uv2(Vector2(c[2] * 2.2, 0))
				st.add_vertex(c[0])
		last = p
	var line := MeshInstance3D.new()
	line.name = "FlagLine%d" % seed_value
	line.mesh = cord.commit()
	line.material_override = rope
	no_shadow(line)
	parent.add_child(line)
	var node := MeshInstance3D.new()
	node.name = "Flags%d" % seed_value
	node.mesh = st.commit()
	var colour: Color = ArenaPaint.CLOTHS[[0, 4, 1, 3][seed_value % 4]]
	node.material_override = ArenaPaint.cloth(colour, colour.darkened(0.2), 0.0, seed_value * 2.1, false)
	node.extra_cull_margin = 0.5
	# Their shadows would read as marks on the fighting floor.
	no_shadow(node)
	parent.add_child(node)


static func _banner(parent: Node3D, angle: float, colour: Color, seed_value: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: int = 10
	var half: float = 0.44
	for i: int in rows:
		for k: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			var v: float = (i + k.y) / rows
			st.set_normal(Vector3(0, 0, -1))
			st.set_uv(Vector2(k.x * 0.5 + 0.5, v * 0.97))
			st.set_uv2(Vector2(v * 1.2, 0))
			st.add_vertex(Vector3(k.x * half, 5.32 - v * 2.35, 17.99 - v * 0.03))
	var node := MeshInstance3D.new()
	node.name = "Banner%d" % seed_value
	node.mesh = st.commit()
	node.rotation.y = angle
	node.material_override = ArenaPaint.cloth(colour, colour.darkened(0.3), 0.0, seed_value * 1.9, false)
	node.extra_cull_margin = 0.5
	parent.add_child(node)
	var rod := MeshInstance3D.new()
	rod.name = "Rod%d" % seed_value
	var bar := BoxMesh.new()
	bar.size = Vector3(1.12, 0.07, 0.07)
	rod.mesh = bar
	rod.material_override = Toon.painted(Color("8a5f42"), Color("6f4a35"), 0.8)
	rod.position = Basis(Vector3.UP, angle) * Vector3(0, 5.34, 18.0)
	rod.rotation.y = angle
	parent.add_child(rod)


## A sheet of water from the spout to the floor, the wet fan it leaves on
## its way to the channel, and a little spray.
static func _sluice(parent: Node3D, angle: float) -> void:
	var holder := Node3D.new()
	holder.name = "Sluice"
	holder.rotation.y = angle
	parent.add_child(holder)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: int = 12
	var half: float = 0.62
	var points: Array[Vector2] = []  # x how far in from the lip, y height
	for i: int in rows + 1:
		var t: float = float(i) / rows
		points.append(Vector2(0.20 * t, 2.46 * (1.0 - t * t) + 0.005))
	for i: int in rows:
		_strip(st, 17.80 - points[i].x, points[i].y, 17.80 - points[i + 1].x, points[i + 1].y,
			half * (1.0 + 0.12 * i / rows), half * (1.0 + 0.12 * (i + 1) / rows), float(i) / rows, float(i + 1) / rows, 1.0)
	for i: int in 5:
		_strip(st, 17.66 - i * 0.23, 0.007, 17.66 - (i + 1) * 0.23, 0.007 if i < 4 else -0.03,
			0.80 + 0.10 * i, 0.80 + 0.10 * (i + 1), i / 5.0, (i + 1) / 5.0, 0.0)
	var sheet := MeshInstance3D.new()
	sheet.name = "Fall"
	sheet.mesh = st.commit()
	sheet.material_override = ArenaPaint.make(ArenaPaint.FALL)
	no_shadow(sheet)
	holder.add_child(sheet)
	var drops: Array[Transform3D] = []
	for i: int in 26:
		drops.append(Transform3D(Basis.IDENTITY, Vector3((i / 25.0 - 0.5) * 1.35, 0.03, 17.58)))
	holder.add_child(cards("Spray", 4, drops, 0.035, 0.10, {"tone_a": Color("f1faf3"), "tone_b": Color("9fd0d8")}, 40))


static func _strip(st: SurfaceTool, r0: float, y0: float, r1: float, y1: float, w0: float, w1: float,
		v0: float, v1: float, sheet: float) -> void:
	var across: int = 6
	for j: int in across:
		var a: float = float(j) / across * 2.0 - 1.0
		var b: float = float(j + 1) / across * 2.0 - 1.0
		var quad: Array[Array] = [[a * w0, y0, r0, v0, a], [b * w0, y0, r0, v0, b], [b * w1, y1, r1, v1, b], [a * w1, y1, r1, v1, a]]
		for k: int in [0, 1, 2, 0, 2, 3]:
			var c: Array = quad[k]
			st.set_normal(Vector3(0, 0.5, -0.86) if sheet > 0.5 else Vector3.UP)
			st.set_color(Color(sheet, 0, 0, 1.0 if sheet > 0.5 else clampf(1.25 - c[3], 0.0, 1.0)))
			st.set_uv(Vector2(c[0], c[3]))
			st.set_uv2(Vector2(1.0 - absf(c[4]), 0))
			st.add_vertex(Vector3(c[0], c[1], c[2]))


static func _crowd(parent: Node3D, detail: ArenaDetail) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var seats: Array[Array] = [[], [], []]
	for row: int in 4:
		var r: float = 19.05 + row * 0.98 + 0.42
		var y: float = 4.95 + row * 0.62
		var around: int = int(TAU * r / 0.72)
		for i: int in around:
			# People sit in knots with gaps, never in an even row.
			var a: float = (i + rng.randf_range(-0.25, 0.25)) / around * TAU
			var knot: float = sin(a * 9.0 + row * 1.7) + sin(a * 23.0 + row * 4.1) * 0.6
			if rng.randf() > (0.72 if knot > 0.30 else 0.05) * detail.crowd:
				continue
			var turn: float = a + PI + rng.randf_range(-0.3, 0.3)
			var size: float = rng.randf_range(0.88, 1.12)
			var sit: float = -0.30 if rng.randf() < 0.4 and row > 0 else 0.0
			var t := Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(size, size * rng.randf_range(0.95, 1.06), size)),
				Vector3(sin(a) * (r + rng.randf_range(-0.12, 0.12)), y + sit, cos(a) * r))
			seats[rng.randi() % 3].append([t, Color(rng.randf(), rng.randf(), rng.randf(), size)])
	var paint: ShaderMaterial = ArenaPaint.make(ArenaPaint.CROWD, {"moving": 1.0 if detail.crowd_moves else 0.0})
	for kind: int in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = ArenaModels.mesh(StringName("Person%d" % kind))
		mm.instance_count = seats[kind].size()
		for i: int in mm.instance_count:
			mm.set_instance_transform(i, seats[kind][i][0])
			mm.set_instance_custom_data(i, seats[kind][i][1])
		var node := MultiMeshInstance3D.new()
		node.name = "Crowd%d" % kind
		node.multimesh = mm
		node.material_override = paint
		node.extra_cull_margin = 1.0
		no_shadow(node)
		node.add_to_group(&"arena_crowd")
		parent.add_child(node)


# --------------------------------------------------------------- the world ---

## Four landmarks beyond the rim, one per trade's great work, spaced round so
## they tell a player which way they face. Scenery only.
static func skyline(parent: Node3D, _radius: float) -> void:
	var root := Node3D.new()
	root.name = "Skyline"
	parent.add_child(root)
	var timber: ShaderMaterial = ArenaPaint.far_away(Color("8f623f"), Color("b08054"), Color("c99a6a"), 0.32)
	var plaster: ShaderMaterial = ArenaPaint.far_away(Color("a98b68"), Color("dcc7a0"), Color("eedfbd"), 0.42)
	var tile: ShaderMaterial = ArenaPaint.far_away(Color("a5664a"), Color("ba7b57"), Color("cc946b"), 0.42)
	var brick: ShaderMaterial = ArenaPaint.far_away(Color("a7674c"), Color("bb7c5a"), Color("cd946c"), 0.40)
	var leaf: ShaderMaterial = ArenaPaint.far_away(Color("7d8356"), Color("979a68"), Color("b1b07d"), 0.48)
	# Tidewrights: the timber aqueduct, a long curve behind the far wall.
	far_piece(root, &"Aqueduct", timber)
	# Galewrights: the wind tower.
	var tower: Node3D = _stand(root, 46.0, 216.0)
	tower.name = "WindTower"
	far_piece(tower, &"WindTower", plaster)
	var sails := WindSails.new()
	sails.position = Vector3(0.0, 18.2, -3.4)
	tower.add_child(sails)
	far_piece(sails, &"WindSails", ArenaPaint.far_away(Color("80604a"), Color("a88663"), Color("efe2c4"), 0.36))
	# Emberwrights: the bottle kiln and its smoke.
	var oven: Node3D = _stand(root, 45.0, 318.0)
	far_piece(oven, &"Kiln", brick)
	var puffs: Array[Transform3D] = []
	for i: int in 9:
		puffs.append(Transform3D(Basis.IDENTITY, Vector3(0, 21.8, 0)))
	oven.add_child(cards("Smoke", 0, puffs, 2.2, 3.0, {"tone_a": Color("efe4cc"), "tone_b": Color("d3c4ac")}, 5, true))
	# Stonewrights: the terraces, and a smaller village across from them.
	for spec: Array in [[0, 44.0, 42.0], [1, 47.0, 262.0], [1, 50.0, 172.0]]:
		var village: Node3D = _stand(root, spec[1], spec[2])
		far_piece(village, StringName("Town%d" % spec[0]), plaster)
		far_piece(village, StringName("Roofs%d" % spec[0]), tile)
	var rng := RandomNumberGenerator.new()
	rng.seed = 19
	for i: int in 22:
		var at: Node3D = _stand(root, rng.randf_range(33.0, 41.0), rng.randf() * 360.0)
		at.position.y = rng.randf_range(4.5, 7.5)
		at.scale = Vector3.ONE * rng.randf_range(0.8, 1.25)
		far_piece(at, StringName("Tree%d" % (i % 2)), leaf)
	var flock: Array[Transform3D] = []
	for i: int in 7:
		flock.append(Transform3D(Basis.IDENTITY, Vector3(-20.0 + i * 2.0, 27.0 + (i % 3) * 1.6, -30.0)))
	root.add_child(cards("Birds", 3, flock, 0.55, 0.8, {"tone_b": Color("6d6058")}, 9, true))


static func _stand(root: Node3D, r: float, degrees: float) -> Node3D:
	var n := Node3D.new()
	var a: float = deg_to_rad(degrees)
	n.position = Vector3(sin(a) * r, 0, cos(a) * r)
	n.rotation.y = a
	root.add_child(n)
	return n


static func far_piece(parent: Node3D, model: StringName, material: Material) -> void:
	no_shadow(piece(parent, model, material))


static func light_and_sky(parent: Node3D) -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	var travel := Vector3(sin(SUN_TURN) * cos(SUN_HEIGHT), -sin(SUN_HEIGHT), cos(SUN_TURN) * cos(SUN_HEIGHT))
	sun.basis = Basis.looking_at(travel)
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

	var dome := MeshInstance3D.new()
	dome.name = "SkyDome"
	var ball := SphereMesh.new()
	ball.radius = 330.0
	ball.height = 660.0
	ball.radial_segments = 48
	ball.rings = 24
	dome.mesh = ball
	dome.material_override = ArenaPaint.make(ArenaPaint.SKY)
	no_shadow(dome)
	parent.add_child(dome)

	# The dome does the sky's work; this only sets the clear colour and turns
	# off light the painted shaders do not want.
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.985, 0.915, 0.745)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world_env := WorldEnvironment.new()
	world_env.name = "Sky"
	world_env.environment = env
	parent.add_child(world_env)


## Dust hanging in the sun above the floor.
static func air(parent: Node3D, detail: ArenaDetail) -> void:
	if detail.dust <= 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var spots: Array[Transform3D] = []
	for i: int in detail.dust:
		var a: float = rng.randf() * TAU
		var r: float = sqrt(rng.randf()) * 16.0
		spots.append(Transform3D(Basis.IDENTITY, Vector3(sin(a) * r, rng.randf_range(0.6, 6.5), cos(a) * r)))
	parent.add_child(cards("Dust", 1, spots, 0.012, 0.028, {"tone_a": Color("fff6dc")}, 3))


## A cloud of small camera-facing cards, one draw call. `mode` is the kind,
## as numbered in drift.gdshader.
static func cards(node_name: String, mode: int, spots: Array[Transform3D], smallest: float, largest: float,
		colours: Dictionary, seed_value: int, evenly: bool = false) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = spots.size()
	for i: int in spots.size():
		mm.set_instance_transform(i, spots[i])
		var phase: float = float(i) / spots.size() if evenly else rng.randf()
		mm.set_instance_custom_data(i, Color(phase, rng.randf_range(smallest, largest), rng.randf(), 0))
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = mm
	var values: Dictionary = {"mode": mode}
	values.merge(colours)
	node.material_override = ArenaPaint.make(ArenaPaint.DRIFT, values)
	node.extra_cull_margin = 40.0 if mode in [0, 3] else 4.0
	no_shadow(node)
	return node


## A flat ring. UV.x runs round it in metres, UV.y across it from 0 to 1.
static func _band(inner: float, outer: float, segments: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around: float = roundf(TAU * (inner + outer) * 0.5 * 0.16) / 0.16
	for i: int in segments:
		var a: float = TAU * i / segments
		var b: float = TAU * (i + 1) / segments
		var corners: Array[Array] = [[inner, a, 0.0], [outer, a, 1.0], [outer, b, 1.0], [inner, b, 0.0]]
		for k: int in [0, 2, 1, 0, 3, 2]:
			var c: Array = corners[k]
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(c[1] / TAU * around, c[2]))
			st.add_vertex(Vector3(sin(c[1]) * c[0], 0, cos(c[1]) * c[0]))
	return st.commit()
