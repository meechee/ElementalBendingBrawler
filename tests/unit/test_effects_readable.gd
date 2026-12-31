extends TestCase
## The drawn element of each attack has to be seen from the player's camera,
## which sits behind and above the fighter, and has to be in the bible's
## palette. A second check on real hardware found left clicks reading as a
## hit star: effects too small, flat on to the camera, or hidden by the body.
## These are the parts of that which a test can hold on to.

const CLICKS: Array[StringName] = [&"light", &"heavy"]


func _def(id: StringName) -> ElementDef:
	return ElementRegistry.get_element(id)


## The move's drawn effect, set up and on its first drawing. Fire is let go
## over a few ticks: it is looked at when the blow lands on the fourth.
func _effect(id: StringName, slot: StringName) -> Node3D:
	var def: ElementDef = _def(id)
	var move: MoveData = def.moves[slot]
	var effect: Node3D = move.effect.new()
	effect.call(&"setup", def, move)
	add_child(effect)
	if id == &"fire":
		for t: int in range(1000, 1005):
			Stepped.tick_override = t
			effect._process(Sim.DT)
		for part: Node in effect.get_children():
			if part is FlameField:
				part.call(&"draw_now")
		Stepped.tick_override = -1
	return effect


func _parts(root_node: Node, out: Array[MeshInstance3D] = []) -> Array[MeshInstance3D]:
	for child: Node in root_node.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh != null and (child as MeshInstance3D).is_visible_in_tree():
			out.append(child)
		_parts(child, out)
	return out


## The box round everything the effect draws, in the effect's own space
## (-Z is the way the fighter faces, +Y is up).
func _bounds(effect: Node3D) -> AABB:
	var box := AABB()
	var first: bool = true
	var inverse: Transform3D = effect.global_transform.affine_inverse()
	for part: MeshInstance3D in _parts(effect):
		# A body bent on the graphics card says itself how much room it takes.
		var own: AABB = part.custom_aabb if part.custom_aabb.has_volume() else part.mesh.get_aabb()
		var local: AABB = (inverse * part.global_transform) * own
		box = local if first else box.merge(local)
		first = false
	return box


## Every flat colour the effect uses.
func _colours(effect: Node3D) -> Array[Color]:
	var out: Array[Color] = []
	for part: MeshInstance3D in _parts(effect):
		var mat: StandardMaterial3D = part.material_override as StandardMaterial3D
		if mat != null:
			out.append(Color(mat.albedo_color, 1.0))
		var flame: ShaderMaterial = part.material_override as ShaderMaterial
		if flame != null and flame.get_shader_parameter(&"core_color") != null:
			out.append(flame.get_shader_parameter(&"main_color"))
			out.append(flame.get_shader_parameter(&"core_color"))
		if flame != null and flame.get_shader_parameter(&"edge_color") != null:
			for paint: StringName in [&"main_color", &"line_color", &"edge_color"]:
				out.append(flame.get_shader_parameter(paint))
	return out


func _has(colours: Array[Color], wanted: Color) -> bool:
	for c: Color in colours:
		if c.is_equal_approx(Color(wanted, 1.0)):
			return true
	return false


func test_every_click_attack_is_drawn_big_enough_to_see() -> void:
	for id: StringName in ElementRegistry.ids():
		for slot: StringName in CLICKS:
			var effect: Node3D = _effect(id, slot)
			var size: Vector3 = _bounds(effect).size
			var widest: float = maxf(size.x, maxf(size.y, size.z))
			check(widest >= 0.9, "%s %s is only %.2f m across" % [id, slot, widest])
			effect.free()


func test_fire_and_air_stand_up_to_the_camera() -> void:
	# Seen from behind and above, a shape lying flat or standing edge-on is a
	# thin line. These four were: each now has real height and real width.
	for id: StringName in [&"fire", &"air"]:
		for slot: StringName in CLICKS:
			var effect: Node3D = _effect(id, slot)
			var box: AABB = _bounds(effect)
			check(box.size.y >= 0.6, "%s %s is only %.2f m tall" % [id, slot, box.size.y])
			check(box.size.x >= 0.6, "%s %s is only %.2f m wide" % [id, slot, box.size.x])
			effect.free()


func test_the_fire_heavy_stands_in_front_of_the_fighter() -> void:
	# It was once drawn behind them: a thin line under the feet.
	var effect: Node3D = _effect(&"fire", &"heavy")
	var box: AABB = _bounds(effect)
	var middle: Vector3 = box.get_center()
	check(middle.z < -0.5, "the door of flame is centred %.2f m ahead" % -middle.z)
	check(box.size.y >= 1.0, "and stands %.2f m tall" % box.size.y)
	effect.free()


func test_stone_is_matte_brown_rock_without_ochre() -> void:
	eq(EarthStone.STONE.to_html(false), "7a6852", "the bible's rock colour")
	eq(EarthFx.STONE.to_html(false), "7a6852", "and the drawn effects use the same one")
	for slot: StringName in [&"light", &"heavy", &"ranged"]:
		var effect: Node3D = _effect(&"earth", slot)
		var stones: int = 0
		for part: MeshInstance3D in _parts(effect):
			var stone: ShaderMaterial = part.material_override as ShaderMaterial
			if stone == null or stone.shader != EarthFx.STONE_SHADER:
				continue
			# Broken floor is painted like the floor it came out of.
			if stone.get_shader_parameter(&"base_color") in [EarthFx.PAVING_TONES[0], EarthFx.WHITE_TONES[0], EarthFx.BLACK_TONES[0]]:
				continue
			stones += 1
			for paint: StringName in [&"base_color", &"light_color", &"shade_color", &"deep_color"]:
				# Ochre and flame are one colour to red-green colour-blind eyes,
				# and only glowing stone may look like that.
				var c: Color = stone.get_shader_parameter(paint)
				check(c.s < 0.45, "earth %s: %s is rock, not ochre: %s" % [slot, paint, c.to_html(false)])
				check(c.v < (0.70 if paint == &"light_color" else 0.60), "earth %s: %s is darker than the sand: %s" % [slot, paint, c.to_html(false)])
		check(stones >= 1, "earth %s draws rock" % slot)
		effect.free()


func test_no_stone_is_cut_during_a_fight() -> void:
	# Cutting one takes milliseconds: a dozen at once was a visible stutter.
	Facets.stock()
	for v: int in FxShapes.VARIANTS:
		FxShapes.crack(v, 8, 0.07)
	var cut: int = Facets.cut_so_far()
	check(cut > 0, "%d stones are cut beforehand" % cut)
	for i: int in 40:
		var size: float = 0.07 + i * 0.043
		for made: Node3D in [EarthFx.stone(size, i, Vector3(1.0, 0.8, 1.1)), EarthFx.shard(size * 0.3, i), EarthFx.flag(size, 0.1, i),
				EarthFx.block(Vector3(0.4 + size, 0.2 + size * 0.7, 1.4 - size * 0.5), i), EarthFx.chips(5, 1.0, size * 0.1, i)]:
			made.free()
	eq(Facets.cut_so_far(), cut, "and none for stones of forty other sizes")
	var wide: MeshInstance3D = EarthFx.block(Vector3(1.3, 0.5, 0.9), 4).get_child(0)
	var box: Vector3 = wide.scale * wide.mesh.get_aabb().size
	check(box.x > 1.1 and box.x < 1.45 and box.y > 0.4 and box.y < 0.6 and box.z > 0.75 and box.z < 1.0, "a block is as big as asked: %s" % box)
	wide.get_parent().free()


func test_every_air_shape_carries_a_blue_edge() -> void:
	var air: ElementDef = _def(&"air")
	for slot: StringName in [&"light", &"heavy", &"ranged"]:
		var effect: Node3D = _effect(&"air", slot)
		var edges: int = 0
		var fills: int = 0
		for c: Color in _colours(effect):
			if c.is_equal_approx(Color(air.shadow, 1.0)):
				edges += 1
			elif c.is_equal_approx(Color(air.main, 1.0)):
				fills += 1
		check(fills >= 1, "air %s draws something pale" % slot)
		check(edges >= fills, "air %s: %d pale shapes but only %d blue edges" % [slot, fills, edges])
		effect.free()


func test_fire_is_orange_with_yellow_cores_and_nobody_else_is_yellow() -> void:
	for id: StringName in ElementRegistry.ids():
		var def: ElementDef = _def(id)
		for slot: StringName in [&"light", &"heavy", &"ranged"]:
			var effect: Node3D = _effect(id, slot)
			var colours: Array[Color] = _colours(effect)
			if id == &"fire":
				check(_has(colours, def.accent), "fire %s has a yellow core" % slot)
				check(_has(colours, def.main), "fire %s is orange" % slot)
			else:
				for c: Color in colours:
					# Yellow sits between about 40 and 70 degrees on the colour wheel.
					check(c.s < 0.45 or c.h < 40.0 / 360.0 or c.h > 70.0 / 360.0, "%s %s uses a yellow: %s" % [id, slot, c.to_html(false)])
			effect.free()


func test_the_cobble_is_drawn_on_a_lob_from_the_floor() -> void:
	# The true shot flies straight at chest height, hidden behind the thrower
	# from the player's camera. The drawing starts on the floor beside the
	# front foot, clears head height, and lands on the true line.
	const Cobble := preload("res://game/elements/earth/cobble_effect.gd")
	var start: Vector3 = Cobble.lob_offset(0.0)
	near(Fighter.CHEST + start.y, 0.05, 0.06, "it leaves the floor")
	check(absf(start.x) >= 0.3, "from beside the thrower, not from inside them")
	near(Cobble.lob_offset(1.0).length(), 0.0, 0.001, "it lands on the line the shot really flies")
	var peak: float = 0.0
	for i: int in 21:
		peak = maxf(peak, Fighter.CHEST + Cobble.lob_offset(float(i) / 20.0).y)
	check(peak >= 1.6, "it climbs to %.2f m, about head height" % peak)
	check(Cobble.SIZE >= 0.25, "and is drawn big enough to see")


func test_a_light_hit_gets_a_small_star() -> void:
	for id: StringName in ElementRegistry.ids():
		var def: ElementDef = _def(id)
		var light: float = VfxDirector.hit_size(def.moves[&"light"].damage)
		var heavy: float = VfxDirector.hit_size(def.moves[&"heavy"].damage)
		var signature: float = VfxDirector.hit_size(def.moves[&"signature"].damage)
		check(light <= 0.4, "%s light hit star is %.2f" % [id, light])
		check(light < heavy and heavy < signature, "%s: the star grows with the hit" % id)
		# The star's widest drawing must stay inside the light attack's own
		# shape, so the element is what shows.
		var effect: Node3D = _effect(id, &"light")
		var size: Vector3 = _bounds(effect).size
		var star: float = 0.7 * light * 1.25 * 2.0
		check(star < maxf(size.x, maxf(size.y, size.z)), "%s: a %.2f m star on a %.2f m effect" % [
			id, star, maxf(size.x, maxf(size.y, size.z))])
		effect.free()


func test_a_thrown_stone_does_not_burst_like_broken_cover() -> void:
	# Sending the raised rock used to fire the rubble burst: a star bigger
	# than the fighter, right in front of the camera.
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
	add_fighter(w, &"water", Vector2(0, -8), -1, Vector2(0, 1))
	script_of(a).held.aim = Vector2(0, -1)
	var cues: Array[StringName] = []
	w.cue.connect(func(n: StringName, _p: Vector3, _e: StringName, _d: Dictionary) -> void: cues.append(n))
	script_of(a).tap(InputRecord.RANGED)
	step(w, 45)
	script_of(a).tap(InputRecord.RANGED)
	step(w, 30)
	check(cues.has(&"cover_sent"), "the rock is sent (cues: %s)" % [cues])
	check(not cues.has(&"cover_rubble"), "and does not count as rubble")
	w.free()


func test_a_star_close_to_the_camera_is_held_small() -> void:
	# A knockout star is 1.7 in size; a metre from the lens it would cover the
	# whole picture. Its reach may take a fifth of the picture's height.
	for distance: float in [0.5, 1.0, 2.0, 4.0]:
		var cap: float = VfxDirector.screen_cap(distance, 62.0)
		var share: float = cap * VfxDirector.STAR_REACH / (distance * tan(deg_to_rad(62.0) * 0.5) * 2.0)
		near(share, VfxDirector.MAX_ON_SCREEN, 0.001, "share of the picture's height at %s m" % distance)
	check(VfxDirector.screen_cap(8.0, 62.0) > VfxDirector.hit_size(40.0),
		"at fighting distance the biggest hit is drawn at its full size")
	# Far away, as from the overview camera, nothing is capped.
	check(VfxDirector.screen_cap(30.0, 62.0) > 1.7, "from the overview a knockout star is untouched")
	# And the director applies it: a knockout a metre from the lens.
	var w: SimWorld = make_world()
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 62.0
	cam.global_position = Vector3(0, 1.2, 1.0)
	var director := VfxDirector.new()
	add_child(director)
	director.attach(w, cam)
	director._star(Vector3(0, 1.2, 0), 1.7, Color.WHITE, Color.RED, 11)
	var star: ImpactBurst = director.get_child(director.get_child_count() - 1) as ImpactBurst
	check(star != null, "a star was drawn")
	if star != null:
		near(star._size, VfxDirector.screen_cap(1.0, 62.0), 0.001, "and it is held to the cap")
		check(star._size < 0.5, "which is far smaller than 1.7 (it is %.2f)" % star._size)
	director.free()
	cam.free()
	w.free()
