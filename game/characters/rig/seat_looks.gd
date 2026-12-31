class_name SeatLooks
extends RefCounted
## What a seat wears until the character creator exists: its trade's own
## fighter from the approved line-up. When several seats share a trade, the
## second and later ones get other hair, skin and eyes, and another outfit
## where the trade has one modelled (the Stonewright's is the porter) or
## their kit in another of the trade's own three colours where it has not.
## Two Stonewrights in one match are never twins, and neither stops reading
## as a Stonewright.

## [skin, hair colour, eyes] for the first, second, third... seat of a trade.
## The first row of each is RigPalette's default look.
const PEOPLE: Dictionary[StringName, Array] = {
	&"earth": [[2, 3, 1], [4, 0, 0], [0, 7, 7], [4, 12, 4], [8, 1, 0], [3, 10, 6]],
	&"water": [[3, 20, 6], [7, 1, 1], [1, 13, 5], [5, 4, 2], [9, 0, 0], [2, 11, 7]],
	&"air": [[1, 5, 1], [5, 0, 0], [8, 2, 1], [0, 8, 8], [3, 13, 4], [6, 10, 6]],
	&"fire": [[3, 12, 3], [8, 0, 0], [1, 6, 7], [5, 2, 1], [0, 14, 5], [6, 11, 2]],
}
## Kit colours for the second and third seat of a trade (the fourth wears
## the first kit again, with its own hair and skin). Only the trade's own
## main, accent and shadow colours are moved about.
const KITS: Dictionary[StringName, Array] = {
	&"earth": [
		{},
		{},
		{&"apron": Color("9bbf4a"), &"hem": Color("1e4d3b")},
		{&"cloth_a": Color("9bbf4a"), &"tail": Color("9bbf4a"), &"apron": Color("1e4d3b")},
	],
	&"water": [
		{},
		{&"cape": Color("143f6e"), &"cape_trim": Color("e6fbf7")},
		{&"cape": Color("e6fbf7"), &"cape_trim": Color("2590d9"), &"cuff": Color("2590d9")},
	],
	&"air": [
		{},
		{&"cloth_a": Color("fff3c9"), &"shirt": Color("ffd23f")},
		{&"cloth_a": Color("9c8fd0"), &"cloth_b": Color("ffd23f")},
	],
	&"fire": [
		{},
		{&"cloth_a": Color("ff6a3d"), &"glaze": Color("ffe2c4")},
		{&"cloth_a": Color("4a2a36"), &"apron": Color("7a1f3d")},
	],
}
## Cloth swatches for the placeholder body, which is dressed from the look
## alone: [top, bottom] numbers into LookPalette.CLOTH, near each trade's kit.
const PLACEHOLDER_CLOTH: Dictionary[StringName, Array] = {
	&"earth": [0, 4], &"water": [19, 11], &"air": [7, 13], &"fire": [16, 17],
}
const PLACEHOLDER_BUILD: Dictionary[StringName, int] = {&"earth": 3, &"water": 1, &"air": 0, &"fire": 2}


## The look for the `nth` seat of `trade`, counting from 0.
static func look(trade: StringName, nth: int = 0) -> LookRecord:
	var out: LookRecord = RigPalette.default_look(trade)
	var people: Array = PEOPLE.get(trade, [])
	if not people.is_empty():
		var person: Array = people[posmod(nth, people.size())]
		out.set_part(&"skin", person[0])
		out.set_part(&"hair_colour", person[1])
		out.set_part(&"eyes", person[2])
	var cloth: Array = PLACEHOLDER_CLOTH.get(trade, [0, 4])
	out.set_part(&"colour_a", cloth[0])
	out.set_part(&"colour_b", cloth[1])
	out.set_part(&"build", PLACEHOLDER_BUILD.get(trade, 1))
	out.set_part(&"height", 1)
	out.set_part(&"hair", nth)
	out.set_part(&"top", nth)
	return out


## Kit colours for the `nth` seat of `trade`: material name -> Color, to
## pass to RigBody.build(). Empty for the first seat.
static func kit(trade: StringName, nth: int = 0) -> Dictionary:
	var kits: Array = KITS.get(trade, [])
	if kits.is_empty():
		return {}
	return (kits[posmod(nth, kits.size())] as Dictionary).duplicate()


## How many fighters of the same trade sit before this one.
static func nth_of(fighter: Fighter) -> int:
	if fighter == null or fighter.world == null or fighter.element == null:
		return 0
	var count: int = 0
	for other: Fighter in fighter.world.fighters:
		if other != fighter and other.slot < fighter.slot and other.element != null \
				and other.element.id == fighter.element.id:
			count += 1
	return count


## Give every seat in a match its trade's look.
static func dress(cfg: MatchConfig) -> void:
	var seen: Dictionary[StringName, int] = {}
	for c: CombatantConfig in cfg.combatants:
		var nth: int = seen.get(c.element_id, 0)
		c.look = look(c.element_id, nth)
		seen[c.element_id] = nth + 1
