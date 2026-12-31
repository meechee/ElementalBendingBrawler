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
	&"earth": ["7a6852", "c9b99f", "4c3f2f"],
	&"water": ["1456c8", "eaf6ff", "0b2a6b"],
	&"air": ["a6deee", "f7fdff", "5fb3d1"],
	&"fire": ["f07a28", "ffd447", "9a2e14"],
}


func test_palette_is_the_bibles() -> void:
	for id: StringName in PALETTE:
		var def: ElementDef = ElementRegistry.get_element(id)
		var want: Array = PALETTE[id]
		eq(def.main.to_html(false), want[0], "%s main colour" % id)
		eq(def.accent.to_html(false), want[1], "%s accent colour" % id)
		eq(def.shadow.to_html(false), want[2], "%s shadow colour" % id)


## Two pairs share a colour family: fire with earth, air with water. The
## bible tells those apart by how light they are, and fire by its glow.
func test_the_two_warm_and_the_two_cool_trades_differ_in_lightness() -> void:
	for pair: Array in [[&"fire", &"earth"], [&"air", &"water"]]:
		var bright: float = _luminance(ElementRegistry.get_element(pair[0]).main)
		var dark: float = _luminance(ElementRegistry.get_element(pair[1]).main)
		var contrast: float = (bright + 0.05) / (dark + 0.05)
		check(contrast >= 1.8, "%s stands %.1f to 1 against %s" % [pair[0], contrast, pair[1]])


## And on bars and cards every trade has a colour of its own.
func test_every_trade_has_a_badge_colour() -> void:
	var ids: Array[StringName] = ElementRegistry.ids()
	for i: int in ids.size():
		for j: int in range(i + 1, ids.size()):
			var a: Color = ElementRegistry.get_element(ids[i]).badge
			var b: Color = ElementRegistry.get_element(ids[j]).badge
			var gap: float = absf(a.h - b.h)
			gap = minf(gap, 1.0 - gap)
			check(gap > 0.03 or absf(_luminance(a) - _luminance(b)) > 0.12, "%s and %s have badges apart" % [ids[i], ids[j]])


static func _luminance(c: Color) -> float:
	var l: Color = c.srgb_to_linear()
	return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b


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
				# Bodies and effects no longer wait for the next drawing, so any
				# count will do, as long as there is something to see first.
				check(move.slot == Sim.SLOT_GUARD or move.startup >= Sim.POSE_TICKS, "%s gives a warning before it lands" % move.id)


func test_bible_starting_values() -> void:
	var stomp: MoveData = ElementRegistry.get_element(&"earth").moves[Sim.SLOT_RANGED]
	eq(stomp.startup, 15, "raise")
	eq(int(stomp.params["launch_startup"]), 10, "launch")
	eq(stomp.damage, 22.0, "damage")
	eq(ElementRegistry.get_element(&"air").moves[Sim.SLOT_RANGED].damage, 12.0, "Bent Reed")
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
