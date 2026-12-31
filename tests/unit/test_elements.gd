extends TestCase


func test_four_elements_in_order() -> void:
	eq(ElementRegistry.ids(), [&"earth", &"water", &"air", &"fire"] as Array[StringName], "ids")
	eq(Array(ElementRegistry.problems()), [], "data problems")


func test_each_element_has_names_and_its_own_palette() -> void:
	var mains: Array[Color] = []
	for id: StringName in ElementRegistry.ids():
		var def: ElementDef = ElementRegistry.get_element(id)
		eq(def.id, id, "id matches folder")
		check(def.trade_name != "" and def.element_name != "" and def.blurb != "", "%s has names" % id)
		check(not mains.has(def.main), "%s main colour is unique" % id)
		mains.append(def.main)
		check(def.shadow.v < def.main.v, "%s shadow is darker than main" % id)
	eq(ElementRegistry.get_element(&"earth").trade_name, "Stonewright", "earth trade")
	eq(ElementRegistry.get_element(&"fire").trade_name, "Emberwright", "fire trade")


## The bible's palette (Art direction, Palette), as main / accent / shadow.
## A change here is a change to the bible first.
const PALETTE: Dictionary = {
	&"earth": ["2fa36b", "9bbf4a", "1e4d3b"],
	&"water": ["2590d9", "e6fbf7", "143f6e"],
	&"air": ["ffd23f", "fff3c9", "9c8fd0"],
	&"fire": ["ff6a3d", "ffe2c4", "7a1f3d"],
}


func test_palette_is_the_bibles() -> void:
	for id: StringName in PALETTE:
		var def: ElementDef = ElementRegistry.get_element(id)
		var want: Array = PALETTE[id]
		eq(def.main.to_html(false), want[0], "%s main colour" % id)
		eq(def.accent.to_html(false), want[1], "%s accent colour" % id)
		eq(def.shadow.to_html(false), want[2], "%s shadow colour" % id)
	# Four separate hues: no two mains within a twelfth of the colour wheel.
	var ids: Array = PALETTE.keys()
	for i: int in ids.size():
		for j: int in range(i + 1, ids.size()):
			var a: float = ElementRegistry.get_element(ids[i]).main.h
			var b: float = ElementRegistry.get_element(ids[j]).main.h
			var gap: float = absf(a - b)
			gap = minf(gap, 1.0 - gap)
			check(gap > 1.0 / 12.0, "%s and %s read as different hues (%.2f apart)" % [ids[i], ids[j], gap])


func test_every_element_fills_the_playable_slots() -> void:
	for id: StringName in ElementRegistry.ids():
		var def: ElementDef = ElementRegistry.get_element(id)
		for slot: StringName in [Sim.SLOT_LIGHT, Sim.SLOT_HEAVY, Sim.SLOT_RANGED, Sim.SLOT_MOBILITY]:
			check(def.moves.has(slot), "%s is missing %s" % [id, slot])
			if def.moves.has(slot):
				eq(def.moves[slot].slot, slot, "%s %s slot field" % [id, slot])


func test_each_element_has_its_own_ranged_move() -> void:
	var seen: Array[StringName] = []
	for id: StringName in ElementRegistry.ids():
		var move: MoveData = ElementRegistry.get_element(id).moves[Sim.SLOT_RANGED]
		check(String(move.id).begins_with(String(id) + "_"), "%s ranged id is %s" % [id, move.id])
		check(not seen.has(move.id), "unique")
		seen.append(move.id)
		check(move.effect != null, "%s ranged has its own effect drawing" % id)
	check(ElementRegistry.get_element(&"earth").moves[Sim.SLOT_RANGED].behaviour != null,
		"Stomp and Send has its own behaviour script")


func test_move_numbers_are_sane() -> void:
	for id: StringName in ElementRegistry.ids():
		for move: MoveData in ElementRegistry.get_element(id).moves.values():
			check(move.id != &"" and move.display_name != "", "%s has a name" % move.resource_path)
			check(move.startup >= 0 and move.active >= 1 and move.recovery >= 0, "%s timing" % move.id)
			check(move.damage >= 0.0 and move.breath_cost >= 0.0 and move.breath_cost <= 100.0, "%s cost" % move.id)
			if move.slot != Sim.SLOT_MOBILITY:
				eq(move.startup % Sim.POSE_TICKS, 0, "%s startup lands on a drawing" % move.id)


func test_bible_starting_values() -> void:
	var stomp: MoveData = ElementRegistry.get_element(&"earth").moves[Sim.SLOT_RANGED]
	eq(stomp.startup, 15, "raise")
	eq(int(stomp.params["launch_startup"]), 10, "launch")
	eq(stomp.damage, 22.0, "damage")
	eq(ElementRegistry.get_element(&"air").moves[Sim.SLOT_RANGED].damage, 16.0, "Bent Reed")
	eq(int(ElementRegistry.get_element(&"fire").moves[Sim.SLOT_RANGED].params["count"]), 4, "Spark Volley shots")
	eq(int(ElementRegistry.get_element(&"water").moves[Sim.SLOT_RANGED].params["count"]), 3, "Skipping Stones beads")
	check(ElementRegistry.get_element(&"earth").walk_speed_scale < ElementRegistry.get_element(&"water").walk_speed_scale, "earth walks slowest")
	check(ElementRegistry.get_element(&"air").walk_speed_scale > ElementRegistry.get_element(&"fire").walk_speed_scale, "air walks fastest")


func test_unknown_element() -> void:
	check(not ElementRegistry.has_element(&"plasma"), "no such element")
	eq(ElementRegistry.get_element(&"plasma"), null, "null")


func test_graphics_tiers() -> void:
	var tiers: Array[GraphicsTier] = GraphicsSettings.tiers()
	var ids: Array[StringName] = []
	for t: GraphicsTier in tiers:
		ids.append(t.id)
	eq(ids, [&"ultra", &"high", &"medium", &"low"] as Array[StringName], "tiers")
	eq(GraphicsSettings.tier(&"ultra").msaa, 8, "ultra msaa")
	eq(GraphicsSettings.tier(&"ultra").target_resolution, Vector2i(3440, 1440), "ultra target")
	eq(GraphicsSettings.tier(&"high").msaa, 4, "high msaa")
	eq(GraphicsSettings.tier(&"medium").msaa, 2, "medium msaa")
	var low: GraphicsTier = GraphicsSettings.tier(&"low")
	eq(low.render_scale, 0.75, "low scale")
	check(low.fxaa and low.msaa == 0 and not low.debris and low.extra_shadow_lights == 0, "low tier cuts")
	for i: int in range(1, tiers.size()):
		check(tiers[i].shadow_size <= tiers[i - 1].shadow_size, "shadow size never rises down the tiers")
