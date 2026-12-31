class_name ArenaDressing
extends RefCounted
## Puts the Quarrelstone's models and paint together, after the picture Mitch
## chose on 2026-12-30 (docs/DECISIONS.md, "Calls made for the arena's look"):
## sand inside a broken stone rim, full stands, red dragon columns, fire bowls
## and a town of green roofs.
##
## Everything has a thin line of ink. Cover, on the floor, has the widest and
## darkest; the town has the thinnest. Every line is a mesh named Line, hung
## under the piece it belongs to. Cover pieces are children named Whole,
## Cracked and Rubble, which Cover shows and hides.

## Twelve bays round the wall, thirty degrees each. Bay 0 is centred behind
## the first start, bay 6 behind the start opposite: those two are the gates
## a duel walks out of. Every other bay from there has a fire bowl.
const BAYS: Array[StringName] = [
	&"BayGate", &"BayBowl", &"BayPlain", &"BayBowl", &"BayPlainB", &"BayBowl",
	&"BayGate", &"BayBowl", &"BayPlain", &"BayBowl", &"BayPlainB", &"BayBowl",
]
const SEATS: Dictionary[StringName, StringName] = {
	&"BayGate": &"StandsGate", &"BayBowl": &"StandsBowl", &"BayPlain": &"Stands", &"BayPlainB": &"StandsBroken",
}
const BAY: float = TAU / 12.0
## Sand inside, flagstones outside. Nothing but cover rises from the sand.
const KERB: float = 15.6
## The sand sinks this far where it meets the kerb, so the stones show a side.
const KERB_DROP: float = 0.055
const BOWL_AT: float = 19.25
const COLUMN_AT: float = 18.55
## The top of the block each column stands on, as modelled.
const PLINTH: float = 1.40

## How people sit; the same numbers the stands are modelled with.
const ROWS: int = 8
const ROW_R0: float = 19.0
const ROW_DEEP: float = 0.86
const ROW_Y0: float = 0.95
const ROW_H: float = 0.43
const AISLE: float = 0.85

## Which way the sunlight travels: from the side and a little behind a player
## on the first start. It stands high, as in the picture, so shadows are short
## and the sand is clear of the rim's.
const SUN_TURN: float = 1.92
const SUN_HEIGHT: float = 0.98
const BLUR: float = 1.5

const COVER_LINE: float = 1.6
const RIM_LINE: float = 0.9
const TOWN_LINE: float = 0.8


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


## A piece with its line of ink. The line hangs under the piece, so every
## one can be called Line.
static func inked(parent: Node3D, model: StringName, material: Material, ink: Color,
		line_px: float = COVER_LINE, piece_name: String = "") -> MeshInstance3D:
	var mi: MeshInstance3D = piece(parent, model, material, piece_name)
	var line: MeshInstance3D = Shapes.hull_instance(ArenaModels.mesh(StringName(String(model) + "Line")), ink, line_px)
	if line_px == RIM_LINE:
		(line.material_override as ShaderMaterial).set_shader_parameter(&"thins", 1.0)
	mi.add_child(line)
	return mi


# ------------------------------------------------------------------ cover ---

static func _state(cover: Cover, state: String) -> Node3D:
	var holder := Node3D.new()
	holder.name = state
	holder.visible = state == "Whole"
	cover.add_child(holder)
	return holder


## What is left of a red column, 4 m high.
static func pillar(cover: Cover, style: int, stone: Material, lacquer: Material) -> void:
	var whole: Node3D = _state(cover, "Whole")
	inked(whole, StringName("Pillar%d" % style), stone, ArenaPaint.STONE_INK)
	inked(whole, StringName("PillarRed%d" % style), lacquer, ArenaPaint.LACQUER_INK)


static func boulder(cover: Cover, style: int, stone: Material) -> void:
	inked(_state(cover, "Whole"), StringName("Boulder%d" % style), stone, ArenaPaint.STONE_INK)
	inked(_state(cover, "Cracked"), StringName("BoulderCracked%d" % style), stone, ArenaPaint.STONE_INK)
	inked(_state(cover, "Rubble"), &"BoulderRubble", stone, ArenaPaint.STONE_INK)


## A length of the old rim, broken off. The one in front of each of the two
## duel starts has a torn red cloth over it.
static func low_wall(cover: Cover, style: int, wedge: int, stone: Material) -> void:
	var whole: Node3D = _state(cover, "Whole")
	inked(whole, StringName("LowWall%d" % style), stone, ArenaPaint.STONE_INK)
	if wedge % 3 == 0:
		inked(whole, &"WallCloth", ArenaPaint.drape(Color("8a2f26"), wedge * 1.3), ArenaPaint.LACQUER_INK)
	inked(_state(cover, "Cracked"), StringName("LowWallCracked%d" % style), stone, ArenaPaint.STONE_INK)
	inked(_state(cover, "Rubble"), &"WallRubble", stone, ArenaPaint.STONE_INK)


## One of the six bowls that stand in the rim, with its fire.
static func fire_bowl(parent: Node3D, bronze: Material, coals: Material) -> void:
	inked(parent, &"FireBowl", bronze, ArenaPaint.BRONZE_INK, RIM_LINE)
	no_shadow(piece(parent, &"Coals", coals))
	var flame := BrazierFlame.new()
	flame.name = "Fire"
	flame.position.y = 1.06
	parent.add_child(flame)


# ----------------------------------------------------------------- ground ---

static func ground(parent: Node3D, radius: float) -> void:
	var sand := MeshInstance3D.new()
	sand.name = "Floor"
	sand.mesh = _disc([Vector2(0.0, 0.0), Vector2(5.0, 0.0), Vector2(10.0, 0.0), Vector2(KERB - 0.75, 0.0),
		Vector2(KERB - 0.2, -KERB_DROP), Vector2(KERB + 0.12, -KERB_DROP)], 128)
	sand.material_override = ArenaPaint.sand()
	no_shadow(sand)
	parent.add_child(sand)
	no_shadow(piece(parent, &"Flags", ArenaPaint.flagstones()))
	# Dark earth and embers under the joints of the flagstones.
	var bed := MeshInstance3D.new()
	bed.name = "Bed"
	bed.mesh = _disc([Vector2(KERB + 0.06, -0.062), Vector2(radius + 9.0, -0.062)], 128)
	bed.material_override = ArenaPaint.bed()
	no_shadow(bed)
	parent.add_child(bed)
	# A wisp of smoke and a few sparks where it still smoulders.
	var wisps: Array[Transform3D] = []
	var sparks: Array[Transform3D] = []
	for e: Vector2 in ArenaPaint.EMBERS:
		var a: float = deg_to_rad(e.x)
		for i: int in 5:
			var at := Transform3D(Basis.IDENTITY, Vector3(sin(a) * e.y + sin(i * 2.4) * 0.3, 0.0, cos(a) * e.y + cos(i * 2.4) * 0.3))
			sparks.append(at)
			if i < 3:
				wisps.append(at)
	parent.add_child(cards("Smoulder", 0, wisps, 0.30, 0.46, {"tone_a": Color("6b5f54"), "tone_b": Color("4f463f"), "thick": 0.30}, 6, true))
	parent.add_child(cards("Sparks", 3, sparks, 0.018, 0.042, {"tone_a": Color("ffd98a"), "tone_b": Color("ff7a26")}, 8))
	parent.add_child(_smoulder_light())
	inked(parent, &"Scatter", ArenaPaint.masonry(), ArenaPaint.STONE_INK, RIM_LINE)
	no_shadow(piece(parent, &"Grass", ArenaPaint.make(ArenaPaint.GRASS)))


## The glow over each of those places, so that a player across the sand can
## tell the rim is still hot. Eight cards, one draw.
static func _smoulder_light() -> MultiMeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(3.0, 1.7)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = ArenaPaint.EMBERS.size()
	for i: int in ArenaPaint.EMBERS.size():
		var a: float = deg_to_rad(ArenaPaint.EMBERS[i].x)
		var r: float = ArenaPaint.EMBERS[i].y
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(sin(a) * r, 0.34, cos(a) * r)))
	var node := MultiMeshInstance3D.new()
	node.name = "SmoulderLight"
	node.multimesh = mm
	node.material_override = ArenaPaint.make(ArenaPaint.GLOW, {"warm": Color(1.0, 0.36, 0.10), "strength": 0.55, "seed": 2.0})
	return no_shadow(node)


# -------------------------------------------------------------------- rim ---

static func rim(parent: Node3D, detail: ArenaDetail) -> void:
	var stone: ShaderMaterial = ArenaPaint.masonry()
	var seats: ShaderMaterial = ArenaPaint.seating()
	var door: ShaderMaterial = ArenaPaint.door()
	var old_red: ShaderMaterial = ArenaPaint.old_lacquer()
	var carving: ShaderMaterial = ArenaPaint.carving()
	var bronze: ShaderMaterial = ArenaPaint.bronze()
	var coals: ShaderMaterial = ArenaPaint.coals()
	var rope: ShaderMaterial = ArenaPaint.timber()
	var wall := Node3D.new()
	wall.name = "Rim"
	parent.add_child(wall)
	for i: int in BAYS.size():
		var turn: float = (i - 0.5) * BAY
		inked(wall, BAYS[i], stone, ArenaPaint.BACK_INK, RIM_LINE, "Bay%d" % i).rotation.y = turn
		no_shadow(inked(wall, SEATS[BAYS[i]], seats, ArenaPaint.BACK_INK, RIM_LINE, "Stands%d" % i)).rotation.y = turn
		if BAYS[i] == &"BayGate":
			no_shadow(inked(wall, &"GateRed", door, ArenaPaint.LACQUER_INK, RIM_LINE, "Doors%d" % i)).rotation.y = turn
		elif BAYS[i] == &"BayBowl":
			var bowl: Node3D = _stand(wall, BOWL_AT, i * 30.0)
			bowl.name = "Bowl%d" % i
			fire_bowl(bowl, bronze, coals)
		# A column between each pair of bays. The dragons are carved in pairs,
		# so the two either side of a gate mirror each other.
		var column: Node3D = _stand(wall, COLUMN_AT, rad_to_deg(turn))
		column.name = "Column%d" % i
		column.position.y = PLINTH
		no_shadow(inked(column, &"Column", stone, ArenaPaint.BACK_INK, RIM_LINE))
		no_shadow(inked(column, &"ColumnRed", old_red, ArenaPaint.LACQUER_INK, RIM_LINE))
		no_shadow(inked(column, StringName("Dragon%d" % (i % 2)), carving, ArenaPaint.LACQUER_INK, RIM_LINE))
		var span: Node3D = Node3D.new()
		span.name = "Span%d" % i
		span.rotation.y = turn
		wall.add_child(span)
		no_shadow(piece(span, StringName("Rope%d" % (i % 2)), rope))
		var cloths: MeshInstance3D = piece(span, StringName("Pennants%d" % (i % 2)), ArenaPaint.pennant(i * 0.83))
		cloths.extra_cull_margin = 0.5
		no_shadow(cloths)
	# All of it makes way for a camera that has to stand where it is.
	for mi: Node in wall.find_children("*", "MeshInstance3D", true, false):
		((mi as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter(&"opens", 1.0)
	_crowd(parent, detail)


## Everyone in the stands, in one draw. Rows run round between the stairs;
## the gates have their own balcony.
static func _crowd(parent: Node3D, detail: ArenaDetail) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var seats: Array[Transform3D] = []
	var looks: Array[Color] = []
	for row: int in ROWS:
		var r: float = ROW_R0 + row * ROW_DEEP + 0.40
		var y: float = ROW_Y0 + row * ROW_H
		var around: int = int(TAU * r / 0.54)
		for i: int in around:
			var a: float = (i + rng.randf_range(-0.22, 0.22)) / around * TAU
			var from_stairs: float = absf(wrapf(a - BAY * 0.5, -BAY * 0.5, BAY * 0.5)) * r
			var bay: int = posmod(roundi(a / BAY), 12)
			var from_middle: float = absf(wrapf(a, -BAY * 0.5, BAY * 0.5)) * r
			if from_stairs < AISLE + 0.42:
				continue
			if BAYS[bay] == &"BayGate" and y < 3.4 and from_middle < 3.75:
				continue
			if BAYS[bay] == &"BayBowl" and row < 2 and from_middle < 2.35:
				continue
			if rng.randf() > 0.96 * detail.crowd:
				continue
			var fire: float = 0.0
			if BAYS[bay] == &"BayBowl":
				fire = clampf(1.0 - Vector2(from_middle, (r - BOWL_AT) * 1.2).length() / 5.0, 0.0, 1.0)
			var lit: float = lerpf(0.72, 0.28, float(row) / (ROWS - 1)) * rng.randf_range(0.82, 1.08) + fire * 0.42
			_seat(seats, looks, rng, a, r + rng.randf_range(-0.10, 0.10), y - 0.03, lit)
	for gate: float in [0.0, PI]:
		for i: int in 9:
			if rng.randf() < 0.9 * detail.crowd:
				_seat(seats, looks, rng, gate + (i - 4) * 0.034 + rng.randf_range(-0.006, 0.006), 20.9 + 0.7 * (i % 2), 3.12, 0.85)
	var card := QuadMesh.new()
	card.size = Vector2(1, 1)
	card.center_offset = Vector3(0, 0.5, 0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = card
	mm.instance_count = seats.size()
	for i: int in seats.size():
		mm.set_instance_transform(i, seats[i])
		mm.set_instance_custom_data(i, looks[i])
	var node := MultiMeshInstance3D.new()
	node.name = "Crowd"
	node.multimesh = mm
	node.material_override = ArenaPaint.make(ArenaPaint.CROWD, {"opens": 1.0, "moving": 1.0 if detail.crowd_moves else 0.0})
	node.extra_cull_margin = 1.0
	no_shadow(node)
	node.add_to_group(&"arena_crowd")
	parent.add_child(node)


static func _seat(seats: Array[Transform3D], looks: Array[Color], rng: RandomNumberGenerator, a: float, r: float, y: float, lit: float) -> void:
	var size: float = rng.randf_range(1.18, 1.38)
	seats.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), Vector3(sin(a) * r, y, cos(a) * r)))
	looks.append(Color(rng.randf(), rng.randf(), rng.randf(), lit))


# --------------------------------------------------------------- the world ---

## The town behind the stands: a gatehouse over each gate, a pagoda on each
## diagonal, a great hall at either side and small roofs between. A player can
## tell which way they face: only the halls have one long roof, and only the
## gates have doors under them. Scenery only.
static func skyline(parent: Node3D, _radius: float) -> void:
	var root := Node3D.new()
	root.name = "Skyline"
	parent.add_child(root)
	var red: ShaderMaterial = ArenaPaint.town_red()
	var trim: ShaderMaterial = ArenaPaint.town_trim()
	var tile: ShaderMaterial = ArenaPaint.make(ArenaPaint.ROOF)
	var footing: ShaderMaterial = ArenaPaint.town_wall()
	# model, metres out, degrees, foot, size, turned
	for spec: Array in [
		[&"Gatehouse", 30.4, 0.0, 7.2, 1.0, 0.0], [&"Gatehouse", 30.4, 180.0, 7.2, 1.0, 0.0],
		[&"Pagoda", 35.5, 41.0, 6.6, 1.0, 8.0], [&"Pagoda", 35.5, 139.0, 6.6, 1.0, -8.0],
		[&"Pagoda", 35.5, 221.0, 6.6, 1.0, 8.0], [&"Pagoda", 35.5, 319.0, 6.6, 1.0, -8.0],
		[&"Hall", 33.5, 90.0, 6.6, 1.05, 0.0], [&"Hall", 33.5, 270.0, 6.6, 1.05, 0.0],
		[&"Lodge", 56.0, 21.0, 8.4, 1.0, 14.0], [&"Lodge", 56.0, 159.0, 8.4, 1.0, -14.0],
		[&"Lodge", 56.0, 201.0, 8.4, 1.0, 14.0], [&"Lodge", 56.0, 339.0, 8.4, 1.0, -14.0],
		[&"Lodge", 47.0, 64.0, 7.4, 1.1, -10.0], [&"Lodge", 47.0, 116.0, 7.4, 1.1, 10.0],
		[&"Lodge", 47.0, 244.0, 7.4, 1.1, -10.0], [&"Lodge", 47.0, 296.0, 7.4, 1.1, 10.0],
	]:
		var at: Node3D = _stand(root, spec[1], spec[2])
		at.name = "%s%d" % [spec[0], int(spec[2])]
		at.position.y = spec[3]
		at.rotation.y += deg_to_rad(spec[5])
		at.scale = Vector3.ONE * float(spec[4])
		var model: String = spec[0]
		no_shadow(piece(at, StringName(model + "Red"), red))
		# What it stands on. The stands hide it, but not every yard has stands.
		var box: AABB = ArenaModels.mesh(StringName(model + "Red")).get_aabb()
		var base := BoxMesh.new()
		base.size = Vector3(box.size.x * 0.96, float(spec[3]) + 0.5, box.size.z * 0.96)
		var under := MeshInstance3D.new()
		under.name = "Base"
		under.mesh = base
		under.position = Vector3(box.get_center().x, box.position.y + 0.5 - base.size.y * 0.5, box.get_center().z)
		under.material_override = footing
		at.add_child(no_shadow(under))
		no_shadow(inked(at, StringName(model + "Tile"), tile, ArenaPaint.TOWN_INK, TOWN_LINE))
		no_shadow(inked(at, StringName(model + "Trim"), trim, ArenaPaint.TOWN_INK, TOWN_LINE))
	var leaf: ShaderMaterial = ArenaPaint.leaves()
	var rng := RandomNumberGenerator.new()
	rng.seed = 19
	for side: float in [58.0, 76.0, 104.0, 122.0, 238.0, 256.0, 284.0, 302.0, 28.0, 152.0, 208.0, 332.0]:
		var at: Node3D = _stand(root, rng.randf_range(41.0, 47.0), side + rng.randf_range(-3.0, 3.0))
		at.position.y = rng.randf_range(5.2, 6.8)
		at.scale = Vector3.ONE * rng.randf_range(1.0, 1.5)
		no_shadow(piece(at, StringName("Tree%d" % (rng.randi() % 2)), leaf, "Tree"))
	var flock: Array[Transform3D] = []
	for i: int in 7:
		flock.append(Transform3D(Basis.IDENTITY, Vector3(-20.0 + i * 2.0, 27.0 + (i % 3) * 1.6, -30.0)))
	root.add_child(cards("Birds", 2, flock, 0.55, 0.8, {"tone_b": Color("4d5560")}, 9, true))


static func _stand(root: Node3D, r: float, degrees: float) -> Node3D:
	var n := Node3D.new()
	var a: float = deg_to_rad(degrees)
	n.position = Vector3(sin(a) * r, 0, cos(a) * r)
	n.rotation.y = a
	root.add_child(n)
	return n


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
	env.background_color = Color(0.720, 0.860, 0.940)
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
	node.extra_cull_margin = 40.0 if mode == 2 else 4.0
	no_shadow(node)
	return node


## A flat disc or ring from (radius, height) steps, middle to edge.
static func _disc(steps: Array[Vector2], segments: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in steps.size() - 1:
		for i: int in segments:
			var corners: Array[Vector3] = []
			for c: Vector2i in [Vector2i(k, i), Vector2i(k + 1, i), Vector2i(k + 1, i + 1), Vector2i(k, i + 1)]:
				var a: float = TAU * c.y / segments
				corners.append(Vector3(sin(a) * steps[c.x].x, steps[c.x].y, cos(a) * steps[c.x].x))
			for j: int in ([0, 2, 1] if steps[k].x <= 0.0 else [0, 2, 1, 0, 3, 2]):
				st.set_normal(Vector3.UP)
				st.add_vertex(corners[j])
	return st.commit()
