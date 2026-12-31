extends SceneTree
## Turns build/rig/<name>.bin (from figure.py, or build_models.py for the
## bodies modelled in code) into the RigModel resources the game loads.
##
##   godot --headless --path . -s tools/rig/pack_models.gd -- [name ...]

## Metres a layer is lifted at most: see lift in the shaders.
const LIFT: float = 0.08


func _initialize() -> void:
	var done: int = 0
	var names: PackedStringArray = OS.get_cmdline_user_args()
	if names.is_empty():
		names = ["earth", "earth_porter", "water", "air", "fire"]
	for trade: String in names:
		var f: FileAccess = FileAccess.open("res://build/rig/%s.bin" % trade, FileAccess.READ)
		if f == null:
			continue
		var head: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
		var blob: PackedByteArray = f.get_buffer(f.get_length() - f.get_position())
		var out := RigModel.new()
		out.trade = StringName(trade.get_slice("_", 0))
		for b: Dictionary in head["bones"]:
			out.bone_parents.append(out.bone_names.find(b["parent"]) if b["parent"] != "" else -1)
			out.bone_names.append(b["name"])
			out.bone_rests.append(_vector(b["at"]))
		_read_flesh(out, head)
		for c: Dictionary in head["chains"]:
			out.chains.append({"name": c["name"], "first": out.bone_names.find("%s0" % c["name"]), "count": int(c["count"]),
				"tip": _vector(c["tip"]), "radius": c["radius"], "stiff": c["stiff"], "beside": out.bone_names.find("%s0" % c.get("beside", "")),
				"slide": _vector(c.get("slide", [0, 0, 0]))})
		var pieces: Dictionary = {}
		var triangles: int = 0
		for p: Dictionary in head["parts"]:
			var key: String = "%s|%s" % [p["node"], p["group"]]
			var surfaces: Dictionary = pieces.get_or_add(key, {})
			var surface: Dictionary = surfaces.get_or_add("%s|%.1f" % [p["mat"], p["line"]],
				{"mat": p["mat"], "line": p["line"], "v": PackedVector3Array(), "n": PackedVector3Array(),
				"s": PackedVector3Array(), "c": PackedVector3Array(), "uv": PackedVector2Array(), "painted": p.get("painted", false),
				"t": PackedInt32Array(), "bi": PackedInt32Array(), "bw": PackedFloat32Array(), "up": PackedFloat32Array()})
			var base: int = surface["v"].size()
			surface["v"].append_array(_vectors(blob, p["v"]))
			surface["n"].append_array(_vectors(blob, p["n"]))
			if p.has("s"):
				surface["s"].append_array(_vectors(blob, p["s"]))
				surface["c"].append_array(_vectors(blob, p["c"]))
			if p.has("up"):
				surface["up"].append_array(_slice(blob, p["up"]).to_float32_array())
			if p.has("uv"):
				var flat: PackedFloat32Array = _slice(blob, p["uv"]).to_float32_array()
				for i: int in flat.size() / 2:
					surface["uv"].append(Vector2(flat[i * 2], flat[i * 2 + 1]))
			for i: int in _slice(blob, p["t"]).to_int32_array():
				surface["t"].append(base + i)
			if p.has("bi"):
				surface["bi"].append_array(_slice(blob, p["bi"]).to_int32_array())
				surface["bw"].append_array(_slice(blob, p["bw"]).to_float32_array())
			if p["group"] in ["", "face_calm", "hand_l_fist", "hand_r_fist"]:
				triangles += int(p["t"][1]) / 3
		for key: String in pieces:
			var mesh := ArrayMesh.new()
			var painted: bool = false
			var mats := PackedStringArray()
			var lines := PackedFloat32Array()
			for s: Dictionary in pieces[key].values():
				var arrays: Array = []
				arrays.resize(Mesh.ARRAY_MAX)
				arrays[Mesh.ARRAY_VERTEX] = s["v"]
				arrays[Mesh.ARRAY_NORMAL] = s["n"]
				arrays[Mesh.ARRAY_INDEX] = s["t"]
				var flags: int = 0
				if not s["s"].is_empty():
					flags = _drawing_channels(arrays, s)
				if not s["bi"].is_empty():
					arrays[Mesh.ARRAY_BONES] = s["bi"]
					arrays[Mesh.ARRAY_WEIGHTS] = s["bw"]
					if s["bi"].size() == s["v"].size() * 8:
						flags |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
				var lods: Dictionary = {}
				if s["painted"]:
					painted = true
					arrays[Mesh.ARRAY_TEX_UV] = s["uv"]
					lods = _fewer(arrays, flags)
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods, flags)
				mats.append(s["mat"])
				lines.append(s["line"])
			if key.begins_with("|"):
				# Skinned meshes move further than their rest box.
				mesh.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4))
			out.pieces.append({"mesh": mesh, "node": key.get_slice("|", 0), "group": key.get_slice("|", 1), "mats": mats, "lines": lines, "painted": painted})
		var path: String = "res://game/characters/rig/models/%s.res" % trade
		var err: Error = ResourceSaver.save(out, path, ResourceSaver.FLAG_COMPRESS)
		print("packed %s: %d pieces, %d triangles on screen, error %d" % [path, out.pieces.size(), triangles, err])
		done += 1 if err == OK else 0
	quit(0 if done > 0 else 1)


## What a generated body has beside its bones: see figure.py and skeleton.py.
func _read_flesh(out: RigModel, head: Dictionary) -> void:
	if not head.has("regions"):
		return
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


## What drawn_body.gdshader and drawn_line.gdshader read beside the surface
## itself: the drawing normals travel as tangents, which the bones turn; the
## line weight, the shadow bias, the rim and how far a layer is lifted as
## vertex colour; the resting place as the first custom channel.
func _drawing_channels(arrays: Array, s: Dictionary) -> int:
	var count: int = s["v"].size()
	var tangents := PackedFloat32Array()
	var colours := PackedColorArray()
	var rest := PackedFloat32Array()
	var up: bool = not s["up"].is_empty()
	tangents.resize(count * 4)
	colours.resize(count)
	rest.resize(count * 3)
	for i: int in count:
		var d: Vector3 = s["s"][i]
		var c: Vector3 = s["c"][i]
		var v: Vector3 = s["v"][i]
		tangents[i * 4] = d.x
		tangents[i * 4 + 1] = d.y
		tangents[i * 4 + 2] = d.z
		tangents[i * 4 + 3] = 1.0
		colours[i] = Color(c.x, c.y, c.z, 1.0 - (s["up"][i] / LIFT if up else 0.0))
		rest[i * 3] = v.x
		rest[i * 3 + 1] = v.y
		rest[i * 3 + 2] = v.z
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
