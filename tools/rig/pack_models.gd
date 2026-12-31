extends SceneTree
## Turns build/rig/<name>.bin and its three sheets (from figure.py) into the
## RigModel resources the game loads.
##
##   godot --headless --path . -s tools/rig/pack_models.gd -- [name ...]

## Metres a layer is lifted at most: see lift in the shaders.
const LIFT: float = 0.08


func _initialize() -> void:
	var done: int = 0
	var names: PackedStringArray = OS.get_cmdline_user_args()
	if names.is_empty():
		names = ["earth", "water", "air", "fire"]
	for trade: String in names:
		var f: FileAccess = FileAccess.open("res://build/rig/%s.bin" % trade, FileAccess.READ)
		if f == null:
			continue
		var head: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
		var blob: PackedByteArray = f.get_buffer(f.get_length() - f.get_position())
		var out := RigModel.new()
		out.trade = StringName(trade)
		for b: Dictionary in head["bones"]:
			out.bone_parents.append(out.bone_names.find(b["parent"]) if b["parent"] != "" else -1)
			out.bone_names.append(b["name"])
			out.bone_rests.append(_vector(b["at"]))
		_read_flesh(out, head)
		for c: Dictionary in head["chains"]:
			out.chains.append({"name": c["name"], "first": out.bone_names.find("%s0" % c["name"]), "count": int(c["count"]),
				"tip": _vector(c["tip"]), "radius": c["radius"], "stiff": c["stiff"], "beside": out.bone_names.find("%s0" % c.get("beside", "")),
				"slide": _vector(c.get("slide", [0, 0, 0]))})
		out.mesh = _mesh(blob, head["mesh"])
		var path: String = "res://game/characters/rig/models/%s.res" % trade
		var err: Error = ResourceSaver.save(out, path, ResourceSaver.FLAG_COMPRESS)
		print("packed %s: %d triangles, error %d" % [path, int(head["mesh"]["t"][1]) / 3, err])
		done += 1 if err == OK else 0
	quit(0 if done > 0 else 1)


## The whole body as one surface, with simpler versions of it for when it is
## small on the screen.
func _mesh(blob: PackedByteArray, m: Dictionary) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vectors(blob, m["v"])
	arrays[Mesh.ARRAY_NORMAL] = _vectors(blob, m["n"])
	arrays[Mesh.ARRAY_INDEX] = _slice(blob, m["t"]).to_int32_array()
	arrays[Mesh.ARRAY_BONES] = _slice(blob, m["bi"]).to_int32_array()
	arrays[Mesh.ARRAY_WEIGHTS] = _slice(blob, m["bw"]).to_float32_array()
	var uv := PackedVector2Array()
	var flat: PackedFloat32Array = _slice(blob, m["uv"]).to_float32_array()
	for i: int in flat.size() / 2:
		uv.append(Vector2(flat[i * 2], flat[i * 2 + 1]))
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var flags: int = _drawing_channels(arrays, _vectors(blob, m["s"]), _slice(blob, m["dark"]).to_float32_array(), _slice(blob, m["up"]).to_float32_array())
	flags |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], _fewer(arrays, flags), flags)
	# Skinned meshes move further than their rest box.
	mesh.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4))
	return mesh


## What a body has beside its bones: see figure.py and skeleton.py.
func _read_flesh(out: RigModel, head: Dictionary) -> void:
	out.regions = PackedStringArray(head["regions"])
	out.shines = PackedFloat32Array(head["shines"])
	for part: String in head["sizes"]:
		out.sizes[StringName(part)] = PackedFloat32Array(head["sizes"][part])
	for bone: String in head["turns"]:
		var t: Array = head["turns"][bone]
		# Written row by row; Godot's Basis takes the three axes.
		out.turns[out.bone(bone)] = Basis(Vector3(t[0], t[3], t[6]), Vector3(t[1], t[4], t[7]), Vector3(t[2], t[5], t[8]))
	for h: Dictionary in head["helpers"]:
		out.helpers.append({"bone": out.bone(h["bone"]), "a": out.bone(h["a"]), "b": out.bone(h["b"]), "kind": StringName(h["kind"]), "share": float(h["share"])})
	for f: Dictionary in head["fingers"]:
		out.fingers.append({"bone": out.bone(f["bone"]), "hand": out.bone(f["hand"]), "finger": int(f["finger"]), "joint": int(f["joint"]),
			"curl": _vector(f["curl"]), "fan": _vector(f["fan"]), "along": _vector(f["along"]), "rest": float(f["rest"]), "fanned": float(f["fanned"])})
	out.pairs = _sheet("res://build/rig/%s_pairs.png" % head["name"], Image.FORMAT_RG8, false)
	out.field = _sheet("res://build/rig/%s_field.png" % head["name"], Image.FORMAT_RGB8, true)
	if not (head["face"] as Array).is_empty():
		out.faces = _sheet("res://build/rig/%s_faces.png" % head["name"], Image.FORMAT_RGBA8, true)
		out.face_box = PackedFloat32Array(head["face"])


func _sheet(path: String, format: Image.Format, mipmaps: bool) -> Texture2D:
	var image: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
	image.convert(format)
	if mipmaps:
		image.generate_mipmaps()
	var t := PortableCompressedTexture2D.new()
	# Or there is nothing left to save.
	t.keep_compressed_buffer = true
	t.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	return t


## Simpler versions of a mesh for when it is small on the screen.
func _fewer(arrays: Array, flags: int) -> Dictionary:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, null, "", flags)
	im.generate_lods(25.0, 60.0, [])
	var out: Dictionary = {}
	for i: int in im.get_surface_lod_count(0):
		out[im.get_surface_lod_size(0, i)] = im.get_surface_lod_indices(0, i)
	return out


func _vector(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## What painted_body.gdshader and drawn_line.gdshader read beside the surface
## itself: the drawing normals travel as tangents, which the bones turn; the
## line's weight, the push towards shadow, the rim and how far a layer is
## lifted as vertex colour; the resting place as the first custom channel.
func _drawing_channels(arrays: Array, calm: PackedVector3Array, dark: PackedFloat32Array, up: PackedFloat32Array) -> int:
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var tangents := PackedFloat32Array()
	var colours := PackedColorArray()
	var rest := PackedFloat32Array()
	for i: int in at.size():
		tangents.append_array([calm[i].x, calm[i].y, calm[i].z, 1.0])
		colours.append(Color(1.0, dark[i], 1.0, 1.0 - up[i] / LIFT))
		rest.append_array([at[i].x, at[i].y, at[i].z])
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_CUSTOM0] = rest
	return Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT


func _slice(blob: PackedByteArray, at: Array) -> PackedByteArray:
	return blob.slice(int(at[0]), int(at[0]) + int(at[1]) * 4)


func _vectors(blob: PackedByteArray, at: Array) -> PackedVector3Array:
	var f: PackedFloat32Array = _slice(blob, at).to_float32_array()
	var out := PackedVector3Array()
	out.resize(f.size() / 3)
	for i: int in out.size():
		out[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2])
	return out
