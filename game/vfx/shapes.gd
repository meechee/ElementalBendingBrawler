class_name Shapes
extends RefCounted
## Meshes made in code. Placeholder art until modelled assets arrive, but the
## facet, hull and star helpers are meant to stay.


## A faceted boulder: a coarse sphere pushed in and out by seeded noise and
## shaded flat, so it reads as chunky straight-edged stone.
static func rock(radius: float, seed_value: int, squash: Vector3 = Vector3.ONE,
		roughness: float = 0.28) -> ArrayMesh:
	return _rock(radius, seed_value, squash, roughness, false)


## A boulder with a band of faces round it as a second surface (surface 1),
## for stone with a vein of another colour. `band` is the lowest and highest
## part of the unit sphere the band covers, measured along an axis leaning
## `tilt` radians from upright. Same shape as rock() for the same numbers.
static func banded_rock(radius: float, seed_value: int, squash: Vector3 = Vector3.ONE,
		roughness: float = 0.28, band: Vector2 = Vector2(-0.12, 0.3), tilt: float = 0.5) -> ArrayMesh:
	return _rock(radius, seed_value, squash, roughness, false, band, tilt)


## The same boulder with smooth normals, for use as an outline hull.
static func rock_hull(radius: float, seed_value: int, squash: Vector3 = Vector3.ONE,
		roughness: float = 0.28) -> ArrayMesh:
	return _rock(radius, seed_value, squash, roughness, true)


## A copy of any mesh with normals averaged at shared positions. Faceted
## meshes need this for inverted-hull lines, or the shell splits at each edge.
static func smooth_hull(mesh: Mesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var sums: Dictionary[Vector3i, Vector3] = {}
		for i: int in verts.size():
			var key := Vector3i((verts[i] * 1000.0).round())
			sums[key] = sums.get(key, Vector3.ZERO) + normals[i]
		var smooth := PackedVector3Array()
		smooth.resize(verts.size())
		for i: int in verts.size():
			smooth[i] = sums[Vector3i((verts[i] * 1000.0).round())].normalized()
		var fresh: Array = []
		fresh.resize(Mesh.ARRAY_MAX)
		fresh[Mesh.ARRAY_VERTEX] = verts
		fresh[Mesh.ARRAY_NORMAL] = smooth
		fresh[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, fresh)
	return out


## A MeshInstance3D that draws only the line around `mesh`.
static func hull_instance(hull: Mesh, line: Color, width_px: float = Toon.LINE_SILHOUETTE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Line"
	mi.mesh = hull
	mi.material_override = Toon.outline(line, width_px)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## A flat spiky star in the XY plane, for drawn impact marks.
static func star(points: int, inner: float, outer: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in points * 2:
		var a0: float = TAU * i / (points * 2)
		var a1: float = TAU * (i + 1) / (points * 2)
		var r0: float = outer if i % 2 == 0 else inner
		var r1: float = inner if i % 2 == 0 else outer
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(cos(a0), sin(a0), 0) * r0)
		st.add_vertex(Vector3(cos(a1), sin(a1), 0) * r1)
	return st.commit()


## A flat ring in the XZ plane.
static func ring(inner: float, outer: float, segments: int = 24) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in segments:
		var a0: float = TAU * i / segments
		var a1: float = TAU * (i + 1) / segments
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		st.add_vertex(d0 * inner)
		st.add_vertex(d1 * outer)
		st.add_vertex(d0 * outer)
		st.add_vertex(d0 * inner)
		st.add_vertex(d1 * inner)
		st.add_vertex(d1 * outer)
	return st.commit()


## A flat crescent in the XZ plane, opening towards +Z, tapering to points.
static func crescent(radius: float, thickness: float, arc_degrees: float = 150.0,
		segments: int = 14) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half: float = deg_to_rad(arc_degrees) * 0.5
	var prev_in := Vector3.ZERO
	var prev_out := Vector3.ZERO
	for i: int in segments + 1:
		var u: float = float(i) / segments
		var a: float = lerpf(-half, half, u) - PI * 0.5
		var w: float = thickness * sin(u * PI)
		var d := Vector3(cos(a), 0, sin(a))
		var p_in: Vector3 = d * (radius - w * 0.5)
		var p_out: Vector3 = d * (radius + w * 0.5)
		if i > 0:
			st.add_vertex(prev_in)
			st.add_vertex(prev_out)
			st.add_vertex(p_out)
			st.add_vertex(prev_in)
			st.add_vertex(p_out)
			st.add_vertex(p_in)
		prev_in = p_in
		prev_out = p_out
	return st.commit()


## A flat pointed tongue in the XZ plane: wide at z = 0, a point at -Z.
## `lean` pushes the point sideways, for a flicker.
static func tongue(length: float, width: float, lean: float = 0.0, segments: int = 6) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev_l := Vector3(-width * 0.5, 0, 0)
	var prev_r := Vector3(width * 0.5, 0, 0)
	for i: int in range(1, segments + 1):
		var u: float = float(i) / segments
		# Belly out a little before tapering to the point.
		var w: float = width * 0.5 * (1.0 - u) * (1.0 + 0.9 * u)
		var mid := Vector3(lean * u * u, 0, -length * u)
		var l: Vector3 = mid + Vector3(-w, 0, 0)
		var r: Vector3 = mid + Vector3(w, 0, 0)
		for v: Vector3 in [prev_l, prev_r, r, prev_l, r, l]:
			st.add_vertex(v)
		prev_l = l
		prev_r = r
	return st.commit()


## A drawn flame standing in the XY plane, a metre tall from y = 0: a full
## belly, then a tip that hooks over. `hook` is how far the tip swings.
static func flame(width: float, hook: float, segments: int = 9) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left := Vector3(-width * 0.28, 0, 0)
	var right := Vector3(width * 0.28, 0, 0)
	for i: int in range(1, segments + 1):
		var u: float = float(i) / segments
		var half: float = width * 0.5 * pow(1.0 - u, 0.8) * (0.56 + 2.3 * u * (1.0 - u) + 0.9 * u)
		var mid: float = hook * (sin(u * PI * 1.25 - 0.35) * 0.55 + u * u * 0.75)
		var l := Vector3(mid - half, u, 0)
		var r := Vector3(mid + half, u, 0)
		for v: Vector3 in [left, right, r, left, r, l]:
			st.add_vertex(v)
		left = l
		right = r
	return st.commit()


## A flat ribbon in the XZ plane from z = 0 to -Z, swaying side to side and
## tapering to a point. `phase` shifts the sway, for a new drawing.
static func ribbon(length: float, width: float, sway: float, phase: float = 0.0,
		segments: int = 14) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	for i: int in segments + 1:
		var u: float = float(i) / segments
		var x: float = sin(u * TAU * 1.25 + phase) * sway * u
		var w: float = width * 0.5 * (1.0 - u * 0.85)
		var l := Vector3(x - w, 0, -length * u)
		var r := Vector3(x + w, 0, -length * u)
		if i > 0:
			for v: Vector3 in [prev_l, prev_r, r, prev_l, r, l]:
				st.add_vertex(v)
		prev_l = l
		prev_r = r
	return st.commit()


## An upright curved strip: a piece of a cylinder wall opening towards +Z,
## from y = 0 up to `height`. `scallop` dips the top edge between crests.
static func arc_wall(radius: float, height: float, arc_degrees: float = 140.0, scallop: float = 0.0,
		segments: int = 12) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half: float = deg_to_rad(arc_degrees) * 0.5
	var prev_low := Vector3.ZERO
	var prev_high := Vector3.ZERO
	for i: int in segments + 1:
		var u: float = float(i) / segments
		var a: float = lerpf(-half, half, u) - PI * 0.5
		var d := Vector3(cos(a), 0, sin(a))
		# Lower at the two ends, so it reads as a swell and not a fence.
		var h: float = height * (0.35 + 0.65 * sin(u * PI)) - scallop * absf(sin(u * PI * 4.0))
		var low: Vector3 = d * radius
		var high: Vector3 = d * radius + Vector3(0, h, 0)
		if i > 0:
			for v: Vector3 in [prev_low, prev_high, high, prev_low, high, low]:
				st.add_vertex(v)
		prev_low = low
		prev_high = high
	return st.commit()


static func _rock(radius: float, seed_value: int, squash: Vector3, roughness: float,
		smooth: bool, band: Vector2 = Vector2.ZERO, band_tilt: float = 0.0) -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 9
	sphere.rings = 5
	var arrays: Array = sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var moved := PackedVector3Array()
	moved.resize(verts.size())
	for i: int in verts.size():
		var dir: Vector3 = verts[i].normalized()
		# Hash the direction, not the index, so seam vertices stay together.
		var key := Vector3i((dir * 64.0).round())
		var n: float = float(hash([key, seed_value]) % 10000) / 10000.0
		moved[i] = dir * radius * (1.0 - roughness * 0.5 + roughness * n) * squash
	# Faces whose middle lies inside the band go to a second surface, so the
	# band can take its own colour. The band is a tilted slice of the sphere.
	var banded: bool = band != Vector2.ZERO
	var across := Vector3(sin(band_tilt), cos(band_tilt), 0.0)
	var tools: Array[SurfaceTool] = [SurfaceTool.new(), SurfaceTool.new()]
	for st: SurfaceTool in tools:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var used: Array[bool] = [false, false]
	for i: int in range(0, indices.size(), 3):
		var which: int = 0
		if banded:
			var middle: Vector3 = (verts[indices[i]] + verts[indices[i + 1]] + verts[indices[i + 2]]).normalized()
			var h: float = middle.dot(across)
			which = 1 if h >= band.x and h <= band.y else 0
		used[which] = true
		for k: int in 3:
			var v: Vector3 = moved[indices[i + k]]
			if smooth:
				tools[which].set_normal((v / squash).normalized())
			else:
				tools[which].set_smooth_group(-1)
			tools[which].add_vertex(v)
	var out := ArrayMesh.new()
	for which: int in 2:
		if not used[which]:
			continue
		if not smooth:
			tools[which].generate_normals()
		tools[which].commit(out)
	return out
