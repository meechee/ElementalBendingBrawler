class_name RigPalette
extends RefCounted
## Colours of each trade's work outfit. Skin and hair come from the player's
## LookRecord, eyes from EYES, and the outfit from OUTFITS. Every one of them
## is a setting: pass overrides to RigBody.build(), or call
## RigBody.set_colour() later, with a material's name and a colour. Every
## fill gets its own cool shadow tone from Toon.shadow_of.

const FIXED: Dictionary[StringName, Color] = {
	&"eye": Color("f7f3ea"), &"pupil": Color("1d1620"), &"glint": Color("ffffff"),
	&"line": Color("2b1a22"), &"mouth": Color("7a2b32"),
}
const OUTFITS: Dictionary[StringName, Dictionary] = {
	# Malachite apron over undyed canvas, moss on the weighted hem, stone-grey
	# moleskin trousers. Green is the Stonewright's and nobody else's.
	&"earth": {
		&"cloth_a": Color("e6d9ba"), &"cloth_b": Color("74685a"), &"apron": Color("2fa36b"), &"trim": Color("1e6048"),
		&"hem": Color("9bbf4a"), &"pad": Color("1e5a44"), &"leather": Color("5a3b2e"), &"strap": Color("8a5a38"),
		&"rope": Color("e2c98f"), &"wrap": Color("dcc592"), &"metal": Color("8b9097"),
		&"trade": Color("9bbf4a"),
	},
	&"water": {
		&"cloth_a": Color("ece6d2"), &"cloth_b": Color("2f4f72"), &"cuff": Color("5f82a8"), &"cape": Color("2590d9"),
		&"cape_trim": Color("e0b04e"), &"leather": Color("6b4a35"), &"strap": Color("8a5c3a"), &"cork": Color("d3a873"),
		&"metal": Color("dba63f"), &"trade": Color("2590d9"),
	},
	# Sunny yellow quilting, cream beneath, lavender for everything that flies.
	&"air": {
		&"cloth_a": Color("ffd23f"), &"shirt": Color("fff3c9"), &"cloth_b": Color("9c8fd0"), &"wrap": Color("f6ecd0"),
		&"leather": Color("8b6b57"), &"trade": Color("cfc8f2"),
	},
	&"fire": {
		&"cloth_a": Color("7a2a42"), &"cloth_b": Color("564650"), &"apron": Color("463036"), &"leather": Color("5a3a30"),
		&"glaze": Color("e8633a"), &"wrap": Color("ead9bd"), &"metal": Color("d79a44"), &"glass": Color("7fd0c4"),
		&"trade": Color("ff6a3d"),
	},
}
## Natural eye colours, dark brown to blue. A look picks one by number once
## LookRecord carries an "eyes" field; until then each trade has a default.
const EYES: Array[Color] = [
	Color("4a2f20"), Color("6b4526"), Color("8a6a3c"), Color("a87a34"), Color("6f7f48"),
	Color("5f8a56"), Color("7f8c94"), Color("5f88aa"), Color("437fb4"),
]
## The look each trade wears until a player makes their own: the fighters in
## the approved line-up. Numbers into LookPalette.SKIN, LookPalette.HAIR and
## EYES. Stonewright: light olive skin, chestnut hair and beard, brown eyes.
## Tidewright: light tan skin, ash-blond hair, grey eyes. Galewright: fair
## skin, sandy brown hair, brown eyes. Emberwright: auburn hair, amber eyes.
const DEFAULT_SKIN: Dictionary[StringName, int] = {&"earth": 2, &"water": 3, &"air": 1, &"fire": 3}
const DEFAULT_HAIR: Dictionary[StringName, int] = {&"earth": 3, &"water": 8, &"air": 5, &"fire": 12}
const DEFAULT_EYES: Dictionary[StringName, int] = {&"earth": 1, &"water": 6, &"air": 1, &"fire": 3}
## Colours of a default look that the swatches do not hold yet. Ash blond
## sits between two of the hair swatches; when the creator's palette grows
## one, this entry goes and the number above points at it.
const DEFAULT_TINTS: Dictionary[StringName, Dictionary] = {
	&"water": {&"hair": Color("cdb88e")},
}


## The colour of one named material for a fighter of `trade` with `look`.
## `overrides` (material name -> Color) wins over everything.
static func colour(mat: StringName, trade: StringName, look: LookRecord, overrides: Dictionary = {}) -> Color:
	if overrides.has(mat):
		return overrides[mat]
	var skin: Color = overrides.get(&"skin", LookPalette.skin(look))
	var hair: Color = overrides.get(&"hair", LookPalette.hair(look))
	match mat:
		&"skin":
			return skin
		&"hair":
			return hair
		&"hair_dark":
			return hair.darkened(0.22)
		&"brow":
			return hair.darkened(0.35)
		&"crease":
			return shadow(&"skin", skin).darkened(0.16)
		&"iris":
			return iris(trade, look)
	if FIXED.has(mat):
		return FIXED[mat]
	return (OUTFITS.get(trade, {}) as Dictionary).get(mat, Color.MAGENTA)


## The shadow tone of a material. Cloth and leather take the project's cool
## shadow; skin takes a warm one that stays close to the lit tone, the way
## cel animation paints it, or every face in shadow turns to mud.
static func shadow(mat: StringName, base: Color) -> Color:
	if mat == &"skin":
		return Color.from_hsv(fposmod(base.h - 0.012, 1.0), minf(1.0, base.s * 1.22 + 0.06), base.v * 0.80)
	return Toon.shadow_of(base)


static func iris(trade: StringName, look: LookRecord) -> Color:
	var pick: int = DEFAULT_EYES.get(trade, 1)
	if look != null and look.parts.has(&"eyes"):
		pick = look.get_part(&"eyes")
	return EYES[posmod(pick, EYES.size())]


## Every material name a fighter of this trade can be recoloured by.
static func settings(trade: StringName) -> Array[StringName]:
	var out: Array[StringName] = [&"skin", &"hair", &"iris"]
	for mat: StringName in (OUTFITS.get(trade, {}) as Dictionary):
		out.append(mat)
	return out


## Pass this to RigBody.build() with default_look() to get the trade's own
## fighter exactly as designed.
static func default_tints(trade: StringName) -> Dictionary:
	return (DEFAULT_TINTS.get(trade, {}) as Dictionary).duplicate()


static func default_look(trade: StringName) -> LookRecord:
	var look := LookRecord.new()
	look.set_part(&"skin", DEFAULT_SKIN.get(trade, 3))
	look.set_part(&"hair_colour", DEFAULT_HAIR.get(trade, 1))
	return look
