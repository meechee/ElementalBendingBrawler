class_name Hewn
extends RefCounted
## Quarried stone, made in code: a block knocked a little out of true, with
## corners and an edge split off by flat cuts, the way stone leaves a quarry
## face. Flat facets and straight edges, the Stonewright's shape language.
##
## block() returns [mesh, hull]: the faceted mesh, and the same shape with
## smooth normals for the outline. A few variants of each size are made once
## and kept, so a signature that raises thirty pillars builds nothing twice.

const VARIANTS: int = 6

static var _kept: Dictionary[String, Array] = {}


static func block(size: Vector3, seed_value: int, cuts: int = 3) -> Array:
	var variant: int = posmod(seed_value, VARIANTS)
	var key: String = "%d,%d,%d,%d,%d" % [roundi(size.x * 25.0), roundi(size.y * 25.0), roundi(size.z * 25.0), variant, cuts]
	if not _kept.has(key):
		var mesh: ArrayMesh = _build(size, variant * 37 + 11, cuts)
		_kept[key] = [mesh, Shapes.smooth_hull(mesh)]
	return _kept[key]


static func _rnd(a: int, b: int) -> float:
	return float(hash([a, b, 311]) % 10000) / 10000.0


static func _build(size: Vector3, seed_value: int, cuts: int) -> ArrayMesh:
	var half: Vector3 = size * 0.5
	var least: float = minf(size.x, minf(size.y, size.z))
	var corners: Array[Vector3] = []
	for i: int in 8:
		var way := Vector3(1.0 if i & 1 else -1.0, 1.0 if i & 2 else -1.0, 1.0 if i & 4 else -1.0)
		var off := Vector3(_rnd(seed_value, i * 3) - 0.5, _rnd(seed_value, i * 3 + 1) - 0.5, _rnd(seed_value, i * 3 + 2) - 0.5)
		corners.append(way * half + off * least * 0.14)
	var tris := PackedVector3Array()
	for quad: Array in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		for idx: int in [0, 1, 2, 0, 2, 3]:
			tris.append(corners[quad[idx]])
	# Split off corners, mostly upper ones: the foot of a raised block is
	# still in the ground and nobody sees it.
	for c: int in cuts:
		var pick: int = int(_rnd(seed_value, 40 + c) * 8.0) % 8
		if _rnd(seed_value, 50 + c) < 0.7:
			pick |= 2
		var way := Vector3(1.0 if pick & 1 else -1.0, 1.0 if pick & 2 else -1.0, 1.0 if pick & 4 else -1.0)
		var normal := (way * Vector3(0.5 + _rnd(seed_value, 60 + c), 0.5 + _rnd(seed_value, 70 + c), 0.5 + _rnd(seed_value, 80 + c))).normalized()
		var depth: float = least * (0.10 + 0.20 * _rnd(seed_value, 90 + c))
		tris = _cut(tris, normal, normal.dot(corners[pick]) - depth)
	# And one long edge taken off the top, so the silhouette is never a box.
	var side: float = 1.0 if _rnd(seed_value, 100) < 0.5 else -1.0
	var along_x: bool = size.x >= size.z
	var edge_normal: Vector3 = (Vector3(0.0, 1.0, side * 0.8) if along_x else Vector3(side * 0.8, 1.0, 0.0)).normalized()
	var edge_at: Vector3 = Vector3(0.0, half.y, side * half.z) if along_x else Vector3(side * half.x, half.y, 0.0)
	tris = _cut(tris, edge_normal, edge_normal.dot(edge_at) - least * (0.07 + 0.08 * _rnd(seed_value, 101)))

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(0, tris.size(), 3):
		var a: Vector3 = tris[i]
		var b: Vector3 = tris[i + 1]
		var c: Vector3 = tris[i + 2]
		var n: Vector3 = (b - a).cross(c - a)
		if n.length_squared() < 1e-12:
			continue
		n = n.normalized()
		# The shape is convex and sits on the origin, so outward is away from it.
		if n.dot((a + b + c) / 3.0) < 0.0:
			n = -n
			var swap: Vector3 = b
			b = c
			c = swap
		# Godot's front faces are wound clockwise.
		for v: Vector3 in [a, c, b]:
			st.set_normal(n)
			st.add_vertex(v)
	return st.commit()


## Keep the part of a convex triangle soup behind the plane n.p = d, and
## close the hole with a flat face.
static func _cut(tris: PackedVector3Array, n: Vector3, d: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var rim: Array[Vector3] = []
	for i: int in range(0, tris.size(), 3):
		var poly: Array[Vector3] = []
		for k: int in 3:
			var p: Vector3 = tris[i + k]
			var q: Vector3 = tris[i + (k + 1) % 3]
			var dp: float = n.dot(p) - d
			var dq: float = n.dot(q) - d
			if dp <= 0.0:
				poly.append(p)
			if (dp < 0.0 and dq > 0.0) or (dp > 0.0 and dq < 0.0):
				var hit: Vector3 = p.lerp(q, dp / (dp - dq))
				poly.append(hit)
				rim.append(hit)
		for k: int in range(1, poly.size() - 1):
			out.append(poly[0])
			out.append(poly[k])
			out.append(poly[k + 1])
	if rim.size() < 3:
		return out
	var centre := Vector3.ZERO
	for p: Vector3 in rim:
		centre += p
	centre /= rim.size()
	var u: Vector3 = n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var v: Vector3 = n.cross(u)
	rim.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return atan2((a - centre).dot(v), (a - centre).dot(u)) < atan2((b - centre).dot(v), (b - centre).dot(u)))
	for k: int in rim.size():
		var a: Vector3 = rim[k]
		var b: Vector3 = rim[(k + 1) % rim.size()]
		if a.distance_squared_to(b) < 1e-10:
			continue
		out.append(centre)
		out.append(a)
		out.append(b)
	return out
