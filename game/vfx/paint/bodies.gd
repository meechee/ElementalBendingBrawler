class_name Bodies
extends RefCounted
## Solid shapes that flow, made from lines: a round body along one, or a sheet
## laid across several. The first is one mesh bent on the graphics card; a
## sheet is rebuilt for every drawing, so a wave can curl. In both UV.x is
## metres along the flow and UV.y the share across it; COLOR.r is how much
## foam (or whatever a trade has on its edges).


## Rings and sides of the one mesh every flowing body is bent from.
const RINGS: int = 44
const SIDES: int = 18
const ROUNDING: int = 3
## The most points a line may have: PATH_MOST in flow.gdshaderinc.
const MOST: int = 32

static var _hose: ArrayMesh


## Let `who` be seen through `mi` wherever it passes in front of them: from
## their head as far `down` as that, metres, and so far `round` it. Its paint
## must ask before_them() (see flow.gdshaderinc).
static func keep_clear(mi: MeshInstance3D, who: Fighter, down: float = 0.0, round_it: float = 0.30) -> void:
	if not is_instance_valid(who):
		return
	var rig: FighterRig = MoveFx.rig_of(who)
	var head: Vector3 = rig.point(&"head") + Vector3(0, 0.06, 0) if rig != null else who.pos + Vector3(0, 1.6, 0)
	var paint: ShaderMaterial = mi.material_override
	paint.set_shader_parameter(&"clear_top", Vector4(head.x, head.y, head.z, round_it))
	paint.set_shader_parameter(&"clear_low", Vector3(head.x, maxf(head.y - down, who.pos.y + 0.2), head.z))


## Make `mi` a round body along `points`, head first, smooth however few there
## are. `radii` and `foam` have one value a point. Its material must be one
## that bends (see flow.gdshaderinc). `flat` below 1 presses it flat towards
## `across`; left out, that is the way the whole line faces.
static func along(mi: MeshInstance3D, points: PackedVector3Array, radii: PackedFloat32Array, foam: PackedFloat32Array,
		flat: float = 1.0, across: Vector3 = Vector3.ZERO) -> void:
	var n: int = points.size()
	mi.visible = n >= 2
	if n < 2:
		return
	assert(n <= MOST)
	var path := PackedVector4Array()
	var middle := Vector3.ZERO
	var box := AABB(points[0], Vector3.ZERO)
	var most: float = 0.0
	var long: float = 0.0
	for i: int in n:
		var p: Vector3 = points[i]
		path.append(Vector4(p.x, p.y, p.z, radii[i]))
		middle += p
		box = box.expand(p)
		most = maxf(most, radii[i])
		if i > 0:
			long += p.distance_to(points[i - 1])
	if across == Vector3.ZERO:
		middle /= n
		for i: int in n - 1:
			across += (points[i] - middle).cross(points[i + 1] - middle)
		if across.length_squared() < 0.000001:
			across = Vector3.UP
	mi.mesh = hose()
	mi.custom_aabb = box.grow(most * 1.5 + 0.1)
	var paint: ShaderMaterial = mi.material_override
	paint.set_shader_parameter(&"path", path)
	paint.set_shader_parameter(&"path_foam", foam)
	paint.set_shader_parameter(&"path_count", n)
	paint.set_shader_parameter(&"path_long", long)
	paint.set_shader_parameter(&"path_across", across.normalized())
	paint.set_shader_parameter(&"path_flat", flat)


## The straight hose all of them are bent from, with rounded ends.
static func hose() -> ArrayMesh:
	if _hose != null:
		return _hose
	var uvs := PackedVector2Array()
	var ends := PackedVector2Array()
	var colours := PackedColorArray()
	var at := PackedVector3Array()
	var normals := PackedVector3Array()
	var rows: int = 0
	for i: int in range(-ROUNDING, RINGS + ROUNDING):
		var u: float = clampf(float(i) / (RINGS - 1), 0.0, 1.0)
		var past: float = 0.0
		if i < 0:
			past = float(i) / ROUNDING
		elif i >= RINGS:
			past = float(i - RINGS + 1) / ROUNDING
		var end := Vector2(cos(past * PI * 0.5), sin(past * PI * 0.5))
		rows += 1
		for s: int in SIDES + 1:
			var a: float = TAU * s / SIDES
			uvs.append(Vector2(u, float(s) / SIDES))
			ends.append(end)
			colours.append(Color(0, 0, 0))
			at.append(Vector3(cos(a) * end.x, sin(a) * end.x, u))
			normals.append(Vector3(cos(a) * end.x, sin(a) * end.x, end.y))
	var indices := PackedInt32Array()
	_stitch(indices, rows, SIDES + 1)
	_hose = _mesh(at, normals, uvs, colours, indices, ends)
	return _hose


## A sheet through `rows`, each the same number of points long. The first row
## is the head of the flow. `foam` has one value a row; `ends` more is added
## towards the first and last point of every row.
static func sheet(rows: Array[PackedVector3Array], foam: PackedFloat32Array, ends: float = 0.0) -> ArrayMesh:
	var n: int = rows.size()
	var wide: int = rows[0].size()
	var at := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colours := PackedColorArray()
	var indices := PackedInt32Array()
	var gone: float = 0.0
	for i: int in n:
		if i > 0:
			gone += rows[i][wide / 2].distance_to(rows[i - 1][wide / 2])
		for k: int in wide:
			var along: Vector3 = rows[mini(i + 1, n - 1)][k] - rows[maxi(i - 1, 0)][k]
			var across: Vector3 = rows[i][mini(k + 1, wide - 1)] - rows[i][maxi(k - 1, 0)]
			var up: Vector3 = across.cross(along)
			at.append(rows[i][k])
			normals.append(up.normalized() if up.length_squared() > 0.0000001 else Vector3.UP)
			uvs.append(Vector2(gone, float(k) / (wide - 1)))
			var edge: float = absf(float(k) / (wide - 1) * 2.0 - 1.0)
			colours.append(Color(clampf(foam[i] + ends * edge * edge * edge, 0.0, 1.0), 0, 0))
	_stitch(indices, n, wide)
	return _mesh(at, normals, uvs, colours, indices)


static func _stitch(indices: PackedInt32Array, rows: int, wide: int) -> void:
	for i: int in rows - 1:
		for k: int in wide - 1:
			var a: int = i * wide + k
			for v: int in [a, a + 1, a + wide + 1, a, a + wide + 1, a + wide]:
				indices.append(v)


static func _mesh(at: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array,
		colours: PackedColorArray, indices: PackedInt32Array, ends := PackedVector2Array()) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colours
	if not ends.is_empty():
		arrays[Mesh.ARRAY_TEX_UV2] = ends
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
