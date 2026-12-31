class_name YardDressing
extends RefCounted
## Builds the pieces of the viewer's yard. Cover is flat colour with a line,
## like the fighters, and is put together from separate stones so its shape
## says how it was made: drums for a pillar, staggered courses for a wall.
## Everything behind the cover is painted and has no line.

const CROWD: Array[Color] = [Color("9c7f64"), Color("af9273"), Color("857060")]


static func lined(parent: Node3D, mesh: Mesh, base: Color, shadow: Color, at: Vector3 = Vector3.ZERO,
		line_px: float = Toon.LINE_SILHOUETTE) -> Node3D:
	var holder := Node3D.new()
	holder.position = at
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Toon.material(base, shadow, 0.0)
	holder.add_child(mi)
	holder.add_child(Shapes.hull_instance(Shapes.smooth_hull(mesh), Toon.line_of(shadow), line_px))
	parent.add_child(holder)
	return holder


## A pillar of stacked drums on a stepped foot, under a square cap.
static func pillar(cover: Cover, radius: float, height: float) -> void:
	var whole := Node3D.new()
	whole.name = "Whole"
	cover.add_child(whole)
	var base: Color = ViewerYard.STONE
	var shade: Color = ViewerYard.STONE_SHADOW
	var foot: float = 0.34
	var cap: float = 0.42
	var plinth := BoxMesh.new()
	plinth.size = Vector3(radius * 2.5, foot * 0.55, radius * 2.5)
	lined(whole, plinth, base.darkened(0.06), shade, Vector3(0, foot * 0.275, 0)).rotation.y = 0.2
	var step := CylinderMesh.new()
	step.top_radius = radius * 1.08
	step.bottom_radius = radius * 1.18
	step.height = foot * 0.45
	step.radial_segments = 14
	lined(whole, step, base, shade, Vector3(0, foot * 0.775, 0), Toon.LINE_FINE)
	var drums: int = 5
	var each: float = (height - foot - cap) / drums
	for i: int in drums:
		var drum := CylinderMesh.new()
		drum.bottom_radius = radius * (1.0 - 0.02 * i)
		drum.top_radius = radius * (1.0 - 0.02 * (i + 1))
		drum.height = each - 0.03
		drum.radial_segments = 14
		drum.rings = 1
		var d: Node3D = lined(whole, drum, base.lerp(ViewerYard.STONE_DARK, 0.35 * DrawnFx.rnd(41, i)), shade,
			Vector3((DrawnFx.rnd(42, i) - 0.5) * 0.04, foot + each * (i + 0.5), (DrawnFx.rnd(43, i) - 0.5) * 0.04))
		d.rotation.y = DrawnFx.rnd(44, i) * TAU
	var neck := CylinderMesh.new()
	neck.top_radius = radius * 1.12
	neck.bottom_radius = radius * 0.92
	neck.height = cap * 0.45
	neck.radial_segments = 14
	lined(whole, neck, base, shade, Vector3(0, height - cap + cap * 0.225, 0), Toon.LINE_FINE)
	var slab := BoxMesh.new()
	slab.size = Vector3(radius * 2.5, cap * 0.55, radius * 2.5)
	lined(whole, slab, base.lerp(Color.WHITE, 0.1), shade, Vector3(0, height - cap * 0.275, 0)).rotation.y = 0.2
	# A few fallen chips at the foot.
	for i: int in 3:
		var a: float = 0.7 + i * 2.2
		var r: float = 0.10 + 0.07 * DrawnFx.rnd(45, i)
		var chip := Node3D.new()
		chip.position = Vector3(cos(a), 0, sin(a)) * (radius * 1.55 + 0.2 * i) + Vector3(0, r * 0.5, 0)
		var mi := MeshInstance3D.new()
		mi.mesh = Shapes.rock(r, 60 + i, Vector3(1, 0.7, 1.1), 0.3)
		mi.material_override = Toon.material(ViewerYard.STONE_DARK, shade, 0.0)
		chip.add_child(mi)
		chip.add_child(Shapes.hull_instance(Shapes.rock_hull(r, 60 + i, Vector3(1, 0.7, 1.1), 0.3), Toon.line_of(shade), Toon.LINE_FINE))
		whole.add_child(chip)


## A low wall in three staggered courses, with a timber rail along the top
## and a cloth thrown over it.
static func low_wall(cover: Cover, half: Vector2, height: float, canvas: Color) -> void:
	var whole := Node3D.new()
	whole.name = "Whole"
	cover.add_child(whole)
	var shade: Color = ViewerYard.STONE_SHADOW
	var rail_h: float = 0.13
	var courses: int = 3
	var each: float = (height - rail_h) / courses
	for row: int in courses:
		var count: int = 4 if row % 2 == 0 else 3
		var x: float = -half.x
		for i: int in count:
			var share: float = (1.0 / count) * (0.86 + 0.28 * DrawnFx.rnd(70 + row, i))
			if i == count - 1:
				share = (half.x - x) / (half.x * 2.0)
			var w: float = half.x * 2.0 * share
			var block := BoxMesh.new()
			block.size = Vector3(w - 0.035, each - 0.03, half.y * 2.0 * (0.94 + 0.1 * DrawnFx.rnd(71 + row, i)))
			var tone: Color = ViewerYard.STONE_DARK.lerp(ViewerYard.STONE, DrawnFx.rnd(72 + row, i))
			var b: Node3D = lined(whole, block, tone, shade, Vector3(x + w * 0.5, each * (row + 0.5), 0), Toon.LINE_FINE)
			b.rotation = Vector3(0, (DrawnFx.rnd(73 + row, i) - 0.5) * 0.06, (DrawnFx.rnd(74 + row, i) - 0.5) * 0.02)
			x += w
	var rail := BoxMesh.new()
	rail.size = Vector3(half.x * 2.0 + 0.34, rail_h, half.y * 2.0 + 0.18)
	lined(whole, rail, ViewerYard.TIMBER, ViewerYard.TIMBER_SHADOW, Vector3(0, height - rail_h * 0.5, 0), Toon.LINE_FINE)
	# The cloth: a strip over the rail that hangs further down the front.
	var over := BoxMesh.new()
	over.size = Vector3(0.95, 0.05, half.y * 2.0 + 0.26)
	lined(whole, over, canvas, Toon.shadow_of(canvas), Vector3(half.x * 0.42, height + 0.02, 0), Toon.LINE_FINE)
	for side: float in [-1.0, 1.0]:
		var hang := BoxMesh.new()
		hang.size = Vector3(0.95, 0.62 if side > 0.0 else 0.34, 0.05)
		var h: Node3D = lined(whole, hang, canvas, Toon.shadow_of(canvas),
			Vector3(half.x * 0.42, height - hang.size.y * 0.5 + 0.04, side * (half.y + 0.13)), Toon.LINE_FINE)
		h.rotation.x = side * 0.06


## A boulder with two smaller stones settled against it.
static func boulder(cover: Cover, radius: float, seed_value: int) -> void:
	var whole := Node3D.new()
	whole.name = "Whole"
	cover.add_child(whole)
	var shade: Color = ViewerYard.STONE_SHADOW
	var sizes: Array[float] = [radius * 1.12, radius * 0.42, radius * 0.3]
	var places: Array[Vector3] = [Vector3(0, radius * 0.82, 0), Vector3(radius * 1.05, radius * 0.25, radius * 0.5),
		Vector3(-radius * 0.9, radius * 0.18, radius * 0.75)]
	for i: int in sizes.size():
		var squash := Vector3(1.0, 0.92 if i == 0 else 0.75, 1.0)
		var node := Node3D.new()
		node.position = places[i]
		var mi := MeshInstance3D.new()
		mi.mesh = Shapes.rock(sizes[i], seed_value + i, squash, 0.26)
		mi.material_override = Toon.material(ViewerYard.STONE_DARK.lerp(ViewerYard.STONE, 0.3 + 0.3 * i), shade, 0.0)
		node.add_child(mi)
		node.add_child(Shapes.hull_instance(Shapes.rock_hull(sizes[i], seed_value + i, squash, 0.26), Toon.line_of(shade),
			Toon.LINE_SILHOUETTE if i == 0 else Toon.LINE_FINE))
		whole.add_child(node)


## Inner face, flat top and outer face of a ring wall.
static func ring_wall(inner: float, outer: float, height: float, segments: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in segments:
		var a0: float = TAU * i / segments
		var a1: float = TAU * (i + 1) / segments
		var d0 := Vector3(sin(a0), 0, cos(a0))
		var d1 := Vector3(sin(a1), 0, cos(a1))
		var up := Vector3(0, height, 0)
		_quad(st, d0 * inner, d1 * inner, d1 * inner + up, d0 * inner + up, -d0, -d1)
		_quad(st, d0 * inner + up, d1 * inner + up, d1 * outer + up, d0 * outer + up, Vector3.UP, Vector3.UP)
		_quad(st, d1 * outer, d0 * outer, d0 * outer + up, d1 * outer + up, d1, d0)
	return st.commit()


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n0: Vector3, n1: Vector3) -> void:
	var corners: Array[Vector3] = [a, b, c, a, c, d]
	var normals: Array[Vector3] = [n0, n1, n1, n0, n1, n0]
	for i: int in 6:
		st.set_normal(normals[i])
		st.add_vertex(corners[i])


## Piers standing out from the wall, two to a wedge, so the long curve is
## broken into bays and each bay gets a shadow down one side.
static func piers(parent: Node3D, radius: float, height: float, material: Material) -> void:
	for i: int in 12:
		var a: float = (i + 0.5) * TAU / 12.0
		var pier := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.7, height + 0.3, 0.9)
		pier.mesh = box
		pier.material_override = material
		pier.position = Vector3(sin(a), 0, cos(a)) * (radius + 0.1) + Vector3(0, (height + 0.3) * 0.5, 0)
		pier.rotation.y = a
		parent.add_child(pier)


## Canvas awnings on poles above the wall, one to a wedge.
static func awnings(parent: Node3D, radius: float, height: float, canvas: Array[Color]) -> void:
	for i: int in 6:
		var a: float = (i + 0.5) * TAU / 6.0
		var out := Vector3(sin(a), 0, cos(a))
		var cloth := MeshInstance3D.new()
		cloth.mesh = _awning(7.6, 3.6, 7)
		cloth.material_override = Toon.painted(canvas[i], canvas[i].darkened(0.14), 0.7)
		cloth.position = out * (radius + 3.0) + Vector3(0, height + 3.3, 0)
		cloth.rotation = Vector3(0, a, 0)
		parent.add_child(cloth)
		for side: float in [-1.0, 1.0]:
			var pole := MeshInstance3D.new()
			var stick := CylinderMesh.new()
			stick.top_radius = 0.07
			stick.bottom_radius = 0.09
			stick.height = 3.0
			stick.radial_segments = 6
			pole.mesh = stick
			pole.material_override = Toon.painted(ViewerYard.TIMBER, ViewerYard.TIMBER_SHADOW, 0.5)
			pole.position = out * (radius + 0.9) + Vector3(cos(a), 0, -sin(a)) * side * 3.5 + Vector3(0, height + 1.5, 0)
			pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(pole)


## A sagging cloth with a scalloped front edge, lower at the front.
static func _awning(wide: float, deep: float, scallops: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols: int = scallops * 4
	var rows: int = 4
	for x: int in cols:
		for z: int in rows:
			var pts: Array[Vector3] = []
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var u: float = float(x + corner.x) / cols
				var v: float = float(z + corner.y) / rows
				var sag: float = -0.35 * sin(u * PI) * sin(v * PI)
				# v = 0 is the front edge, towards the arena, and hangs lowest.
				var front: float = (1.0 - v)
				var scallop: float = 0.28 * absf(sin(u * PI * scallops)) * (1.0 if corner.y == 0 and z == 0 else 0.0)
				pts.append(Vector3((u - 0.5) * wide, sag - front * 1.1, -(0.5 - v) * deep - (scallop - 0.28) * (1.0 if z == 0 and corner.y == 0 else 0.0)))
			for idx: int in [0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]:
				st.set_normal(Vector3.UP)
				st.add_vertex(pts[idx])
	return st.commit()


## The crowd: two rows of heads and shoulders along the top of the wall, flat
## and kept in middle browns so they never pull the eye off the floor.
static func crowd(parent: Node3D, radius: float, height: float) -> void:
	var st := SurfaceTool.new()
	var chest := SphereMesh.new()
	chest.radius = 0.30
	chest.height = 1.10
	chest.radial_segments = 10
	chest.rings = 5
	var head := SphereMesh.new()
	head.radius = 0.135
	head.height = 0.31
	head.radial_segments = 8
	head.rings = 5
	st.append_from(chest, 0, Transform3D(Basis.IDENTITY.scaled(Vector3(1.12, 1, 0.7)), Vector3(0, 0.06, 0)))
	st.append_from(head, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.70, 0)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = st.commit()
	mm.instance_count = 230
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i: int in mm.instance_count:
		var a: float = rng.randf() * TAU
		var row: int = i % 2
		var r: float = radius + 0.8 + row * 1.0 + rng.randf_range(-0.15, 0.15)
		var t := Transform3D(Basis(Vector3.UP, a).scaled(Vector3(1.0, rng.randf_range(0.92, 1.12), 1.0) * rng.randf_range(0.88, 1.08)),
			Vector3(sin(a) * r, height + 0.10 + row * 0.40, cos(a) * r))
		mm.set_instance_transform(i, t)
		mm.set_instance_color(i, CROWD[row].lerp(CROWD[2], rng.randf() * 0.55))
	var node := MultiMeshInstance3D.new()
	node.name = "Crowd"
	node.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


## The buildings beyond, all but lost in the light: one pale tone each.
static func far_off(skyline: Node3D) -> void:
	var tones: Array[Color] = [Color("e9d3a2"), Color("e2c997"), Color("eed9ab"), Color("dcc190")]
	var which: int = 0
	for group: Node in skyline.get_children():
		which += 1
		for part: Node in group.find_children("*", "MeshInstance3D", true, false):
			(part as MeshInstance3D).material_override = Toon.flat(tones[which % tones.size()])
			(part as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
