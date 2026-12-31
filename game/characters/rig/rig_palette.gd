class_name RigPalette
extends RefCounted
## Colours of each trade's work outfit. Skin and hair come from the player's
## LookRecord; the rest is fixed until the character creator takes over.
## Every fill gets its own cool shadow tone from Toon.shadow_of.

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
		&"rope": Color("e2c98f"), &"wrap": Color("dcc592"), &"metal": Color("8b9097"), &"iris": Color("3f9a5f"),
		&"trade": Color("9bbf4a"),
	},
	&"water": {
		&"cloth_a": Color("ece6d2"), &"cloth_b": Color("2f4f72"), &"cuff": Color("5f82a8"), &"cape": Color("2590d9"),
		&"cape_trim": Color("e0b04e"), &"leather": Color("6b4a35"), &"strap": Color("8a5c3a"), &"cork": Color("d3a873"),
		&"metal": Color("dba63f"), &"iris": Color("2590d9"), &"trade": Color("2590d9"),
	},
	# Sunny yellow quilting, cream beneath, lavender for everything that flies.
	&"air": {
		&"cloth_a": Color("ffd23f"), &"shirt": Color("fff3c9"), &"cloth_b": Color("9c8fd0"), &"wrap": Color("f6ecd0"),
		&"leather": Color("8b6b57"), &"trade": Color("cfc8f2"), &"iris": Color("8a78c8"),
	},
	&"fire": {
		&"cloth_a": Color("7a2a42"), &"cloth_b": Color("564650"), &"apron": Color("463036"), &"leather": Color("5a3a30"),
		&"glaze": Color("e8633a"), &"wrap": Color("ead9bd"), &"metal": Color("d79a44"), &"glass": Color("7fd0c4"),
		&"trade": Color("ff6a3d"), &"iris": Color("c8641f"),
	},
}
## A look that suits each trade, for the viewer and for screenshots.
const DEFAULT_SKIN: Dictionary[StringName, int] = {&"earth": 5, &"water": 7, &"air": 2, &"fire": 3}
const DEFAULT_HAIR: Dictionary[StringName, int] = {&"earth": 1, &"water": 15, &"air": 5, &"fire": 12}


static func colour(mat: StringName, trade: StringName, skin: Color, hair: Color) -> Color:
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
			return Toon.shadow_of(skin).darkened(0.12)
	if FIXED.has(mat):
		return FIXED[mat]
	return (OUTFITS.get(trade, {}) as Dictionary).get(mat, Color.MAGENTA)


static func default_look(trade: StringName) -> LookRecord:
	var look := LookRecord.new()
	look.set_part(&"skin", DEFAULT_SKIN.get(trade, 3))
	look.set_part(&"hair_colour", DEFAULT_HAIR.get(trade, 1))
	return look
