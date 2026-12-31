class_name SeatLooks
extends RefCounted
## What a seat wears until the character creator exists: its trade's own
## fighter. When several seats share a trade, the second and later ones get
## other hair, skin and eyes, and the second and fourth wear the outfit with
## its light and dark parts changed about. Two of a trade in one match are
## told apart by light and dark alone, by anyone's eyes and from any side,
## and neither stops reading as that trade.

## [skin, hair colour, eyes] for the first, second, third... seat of a trade.
## The first row of each is RigPalette's default look.
const PEOPLE: Dictionary[StringName, Array] = {
	&"earth": [[2, 0, 0], [5, 2, 1], [0, 4, 7], [7, 0, 0], [4, 12, 4], [3, 10, 6]],
	&"water": [[3, 0, 9], [1, 3, 7], [7, 0, 1], [5, 1, 2], [0, 20, 6], [9, 0, 0]],
	&"air": [[3, 1, 1], [1, 5, 8], [8, 0, 1], [5, 0, 0], [0, 7, 5], [6, 10, 6]],
	&"fire": [[2, 0, 9], [7, 0, 1], [1, 12, 3], [5, 2, 1], [0, 13, 5], [8, 11, 2]],
}
## Kit colours by seat of a trade, over and over. Only the trade's own
## colours are moved about.
const KITS: Dictionary[StringName, Array] = {
	&"earth": [
		{},
		{
			&"tunic": Color("49321f"), &"trousers": Color("49321f"), &"trim": Color("b98d3e"), &"sash": Color("9a7430"),
			&"boots": Color("2f231a"), &"soles": Color("1b1511"), &"seam": Color("b98d3e"), &"tie": Color("c9b99f"),
		},
	],
	&"water": [
		{},
		{
			&"tunic": Color("8da3b0"), &"sleeves": Color("d5dfe4"), &"trim": Color("1b3152"), &"cuffs": Color("1b3152"),
			&"sash": Color("1b3152"), &"trousers": Color("2c4163"), &"band": Color("8da3b0"), &"tie": Color("d5dfe4"),
		},
	],
	&"air": [
		{},
		{
			&"tunic": Color("8fbcd2"), &"trim": Color("f1f3ee"), &"cuffs": Color("f1f3ee"), &"trousers": Color("eef0ec"),
			&"boots": Color("47677f"), &"soles": Color("2f4a60"), &"tie": Color("f1f3ee"),
		},
	],
	&"fire": [
		{},
		{
			&"tunic": Color("2a201f"), &"trousers": Color("2a201f"), &"trim": Color("a5392b"), &"sash": Color("a5392b"),
			&"wraps": Color("6b1f1f"), &"band": Color("a5392b"), &"shoes": Color("1a1410"), &"tie": Color("d98a3a"),
		},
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
