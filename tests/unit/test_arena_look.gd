extends TestCase
## The arena's looks must never mislead a fight: nothing that looks solid is
## walk-through, the floor is flat, and shade is one colour everywhere.


func _build(tier: StringName = &"") -> Quarrelstone:
	var before: GraphicsTier = GraphicsSettings.current
	if tier != &"":
		GraphicsSettings.current = GraphicsSettings.tier(tier)
	var arena := Quarrelstone.new()
	add_child(arena)
	arena.build(make_world(), true)
	GraphicsSettings.current = before
	return arena


## Everything drawn: the scenery under the arena, the cover under the world.
func _drawn(arena: Arena) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for from: Node in [arena, arena.world]:
		for n: Node in from.find_children("*", "MeshInstance3D", true, false):
			out.append(n as MeshInstance3D)
	return out


func _in_cover(n: Node) -> bool:
	while n != null:
		if n is Cover:
			return true
		n = n.get_parent()
	return false


func test_arena_and_effects_shade_with_one_tint() -> void:
	# The marks on the floor take their shade from painted.gdshader.
	var arena: String = _tint(FileAccess.get_file_as_string("res://game/arena/paint/shade.gdshaderinc"), "SHADE_TINT ")
	var effects: String = _tint(FileAccess.get_file_as_string("res://game/vfx/painted.gdshader"), "shadow_tint : source_color = ")
	check(arena != "", "the arena's tint is where the test looks for it")
	eq(effects, arena, "shade in painted.gdshader")


func _tint(code: String, before: String) -> String:
	var found: RegExMatch = RegEx.create_from_string(before + "(vec3\\([\\d., ]+\\))").search(code)
	return found.get_string(1) if found != null else ""


func test_nothing_looks_solid_without_being_cover() -> void:
	# On the sand, anything drawn above a centimetre must be a Cover:
	# otherwise players dodge behind things that do not stop a rock.
	var arena: Quarrelstone = _build()
	var looked: int = 0
	for mi: MeshInstance3D in _drawn(arena):
		if _in_cover(mi) or mi.name == &"SkyDome" or mi.mesh == null:
			continue
		var to: Transform3D = arena.global_transform.affine_inverse() * mi.global_transform
		var box: AABB = to * mi.mesh.get_aabb()
		if box.end.y < 0.01 or box.position.y > 4.0:
			continue
		var worst: float = 0.0
		for s: int in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
				var p: Vector3 = to * v
				if p.y > 0.01 and p.y < 4.0 and Vector2(p.x, p.z).length() < ArenaDressing.KERB:
					worst = maxf(worst, p.y)
		looked += 1
		eq(worst, 0.0, "%s rises from the fighting floor" % mi.name)
	check(looked > 10, "the rim was looked at (%d pieces)" % looked)


func test_every_ink_line_is_called_line_and_cover_has_the_widest() -> void:
	# Mud and heat are painted over cover by skipping meshes named Line. And
	# the scenery's lines stay finer than cover's, so what stops a rock is
	# drawn in front of what does not.
	var lines: int = 0
	var cover_finest: float = INF
	var scenery_widest: float = 0.0
	for mi: MeshInstance3D in _drawn(_build()):
		var paint := mi.material_override as ShaderMaterial
		var is_line: bool = paint != null and paint.shader.resource_path.ends_with("outline.gdshader")
		lines += int(is_line)
		eq(is_line, mi.name == &"Line", "%s is named for what it is" % mi.get_path())
		if is_line:
			var width: float = paint.get_shader_parameter(&"width_px")
			if _in_cover(mi):
				cover_finest = minf(cover_finest, width)
			else:
				scenery_widest = maxf(scenery_widest, width)
	check(lines >= 12, "every piece of cover has a line (%d)" % lines)
	check(scenery_widest > 0.0 and scenery_widest < cover_finest,
		"scenery is drawn with a finer line (%.1f) than cover (%.1f)" % [scenery_widest, cover_finest])


func test_the_rim_makes_way_for_a_camera_and_cover_never_does() -> void:
	# A camera in the stands must not find the wall, the seats or the crowd
	# between it and the fighter; and cover may never vanish from a picture.
	var arena: Quarrelstone = _build()
	check(arena.world.collision.camera_room > FollowCamera.BASE_DISTANCE, "there is room for the camera behind the rim")
	var rim: Node = arena.get_node(^"Rim")
	var opening: int = 0
	for n: Node in arena.find_children("*", "GeometryInstance3D", true, false) + arena.world.find_children("*", "GeometryInstance3D", true, false):
		var paint := (n as GeometryInstance3D).material_override as ShaderMaterial
		if paint == null:
			continue
		var opens: bool = float(paint.get_shader_parameter(&"opens") if paint.get_shader_parameter(&"opens") != null else 0.0) > 0.5
		eq(opens, rim.is_ancestor_of(n) or n.name == &"Crowd", "%s opens" % n.get_path())
		if opens and paint.shader != ArenaPaint.CLOTH:
			check("opening.gdshaderinc" in paint.shader.code, "%s knows how to" % paint.shader.resource_path)
			opening += 1
	check(opening > 60, "the rim was looked at (%d pieces)" % opening)


func test_one_sun_casts_the_shadows() -> void:
	var suns: Array[Node] = _build().find_children("*", "DirectionalLight3D", true, false)
	eq(suns.size(), 1, "directional lights")
	check((suns[0] as DirectionalLight3D).shadow_enabled, "the sun casts shadows")


func test_graphics_tiers_change_background_life_only() -> void:
	var seen: Dictionary[StringName, PackedStringArray] = {}
	var made_up := RegEx.create_from_string("@\\d+")
	for tier: StringName in [&"low", &"ultra"]:
		var arena: Quarrelstone = _build(tier)
		var names := PackedStringArray()
		for mi: MeshInstance3D in _drawn(arena):
			names.append("%s %s" % [made_up.sub(String(arena.get_path_to(mi)).replace(String(arena.world.name), "World"), "", true), mi.global_position.snappedf(0.001)])
		seen[tier] = names
		arena.world.free()
		arena.free()
	check(seen[&"low"].size() > 60, "the arena was built")
	check(seen[&"low"] == seen[&"ultra"], "the same things stand in the same places on every tier")
