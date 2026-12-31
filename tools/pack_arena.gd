extends SceneTree
## Turns the .glb written by art/arena/build_quarrelstone.py into the packed
## meshes the game loads. Plain files, not Git LFS: a computer without
## git-lfs would check out small text pointers and show an empty arena.
##
##   godot --headless --path . -s tools/pack_arena.gd -- <file.glb>


func _initialize() -> void:
	var path: String = OS.get_cmdline_user_args()[0]
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		print("PACK FAILED: cannot read ", path)
		quit(1)
		return
	var pack := ArenaModels.new()
	var triangles: int = 0
	for gltf_mesh: GLTFMesh in state.get_meshes():
		var from: ImporterMesh = gltf_mesh.mesh
		var out := ArrayMesh.new()
		for s: int in from.get_surface_count():
			var arrays: Array = from.get_surface_arrays(s)
			# Tangents are worked out on import and nothing here uses them.
			arrays[Mesh.ARRAY_TANGENT] = null
			triangles += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		var id: String = from.resource_name if from.resource_name != "" else gltf_mesh.original_name
		out.resource_name = id
		pack.meshes[StringName(gltf_mesh.original_name if gltf_mesh.original_name != "" else id)] = out
	DirAccess.make_dir_recursive_absolute("res://game/arena/models")
	var err: Error = ResourceSaver.save(pack, ArenaModels.PATH, ResourceSaver.FLAG_COMPRESS)
	print("PACK_RESULT meshes=%d triangles=%d bytes=%d err=%d" % [pack.meshes.size(), triangles,
		FileAccess.get_file_as_bytes(ArenaModels.PATH).size(), err])
	print(pack.meshes.keys())
	quit(0 if err == OK else 1)
