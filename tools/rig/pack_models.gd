extends SceneTree
## Turns build/rig/<outfit>.bin (from build_models.py) into the RigModel
## resources the game loads.
##
##   godot --headless --path . -s tools/rig/pack_models.gd


func _initialize() -> void:
	var done: int = 0
	for trade: String in ["earth", "earth_porter", "water", "air", "fire"]:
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
			out.bone_rests.append(Vector3(b["at"][0], b["at"][1], b["at"][2]))
		for c: Dictionary in head["chains"]:
			out.chains.append({"name": c["name"], "first": out.bone_names.find("%s0" % c["name"]), "count": int(c["count"]),
				"tip": Vector3(c["tip"][0], c["tip"][1], c["tip"][2]), "radius": c["radius"], "stiff": c["stiff"]})
		var pieces: Dictionary = {}
		var triangles: int = 0
		for p: Dictionary in head["parts"]:
			var key: String = "%s|%s" % [p["node"], p["group"]]
			var surfaces: Dictionary = pieces.get_or_add(key, {})
			var surface: Dictionary = surfaces.get_or_add("%s|%.1f" % [p["mat"], p["line"]],
				{"mat": p["mat"], "line": p["line"], "v": PackedVector3Array(), "n": PackedVector3Array(),
				"s": PackedVector3Array(), "c": PackedVector3Array(),
				"t": PackedInt32Array(), "bi": PackedInt32Array(), "bw": PackedFloat32Array()})
			var base: int = surface["v"].size()
			surface["v"].append_array(_vectors(blob, p["v"]))
			surface["n"].append_array(_vectors(blob, p["n"]))
			if p.has("s"):
				surface["s"].append_array(_vectors(blob, p["s"]))
				surface["c"].append_array(_vectors(blob, p["c"]))
			for i: int in _slice(blob, p["t"]).to_int32_array():
				surface["t"].append(base + i)
			if p.has("bi"):
				surface["bi"].append_array(_slice(blob, p["bi"]).to_int32_array())
				surface["bw"].append_array(_slice(blob, p["bw"]).to_float32_array())
			if p["group"] in ["", "face_calm", "hand_l_fist", "hand_r_fist"]:
				triangles += int(p["t"][1]) / 3
		for key: String in pieces:
			var mesh := ArrayMesh.new()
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
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
				mats.append(s["mat"])
				lines.append(s["line"])
			if key.begins_with("|"):
				# Skinned meshes move further than their rest box.
				mesh.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4))
			out.pieces.append({"mesh": mesh, "node": key.get_slice("|", 0), "group": key.get_slice("|", 1), "mats": mats, "lines": lines})
		var path: String = "res://game/characters/rig/models/%s.res" % trade
		var err: Error = ResourceSaver.save(out, path, ResourceSaver.FLAG_COMPRESS)
		print("packed %s: %d pieces, %d triangles on screen, error %d" % [path, out.pieces.size(), triangles, err])
		done += 1 if err == OK else 0
	quit(0 if done > 0 else 1)


## What drawn_body.gdshader and drawn_line.gdshader read beside the surface
## itself: the drawing normals travel as tangents, which the bones turn; the
## line weight and the shadow bias as vertex colour; the resting place as
## the first custom channel.
func _drawing_channels(arrays: Array, s: Dictionary) -> int:
	var count: int = s["v"].size()
	var tangents := PackedFloat32Array()
	var colours := PackedColorArray()
	var rest := PackedFloat32Array()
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
		colours[i] = Color(c.x, c.y, c.z)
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
