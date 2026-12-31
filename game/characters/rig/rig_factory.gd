class_name RigFactory
extends RefCounted
## Chooses what draws a fighter: the real rig for every trade that has a
## model and a full set of clips, the placeholder mannequin for the rest.
## A trade switches over by itself once its clips are written.


static func for_fighter(f: Fighter) -> FighterVisual:
	if f != null and f.element != null and ready(f.element.id):
		return FighterRig.new()
	return Mannequin.new()


## True when the trade can be drawn by the real rig in a match.
static func ready(trade: StringName) -> bool:
	return missing(trade).is_empty()


## What the trade still lacks, in plain words. Empty when it is complete.
static func missing(trade: StringName) -> PackedStringArray:
	var out := PackedStringArray()
	if not ResourceLoader.exists("res://game/characters/rig/models/%s.res" % trade):
		out.append("no model")
	var clips: Dictionary[StringName, RigClip] = RigLibrary.trade(trade)
	for needed: StringName in RigLibrary.STATES:
		if not clips.has(needed):
			out.append("no '%s' clip" % needed)
	var def: ElementDef = ElementRegistry.get_element(trade)
	if def != null:
		for move: MoveData in def.moves.values():
			if move.slot == Sim.SLOT_GUARD:
				continue  # the guard state has its own clip
			if not clips.has(move.id) and not clips.has(StringName("slot_" + String(move.slot))):
				out.append("no clip for %s" % move.id)
	return out
