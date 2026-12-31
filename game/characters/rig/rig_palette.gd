class_name RigPalette
extends RefCounted
## Colours of each trade's work outfit. Skin, hair and eyes come from the
## player's LookRecord, and the outfit from OUTFITS. Every one of them
## is a setting: pass overrides to RigBody.build(), or call
## RigBody.set_colour() later, with a material's name and a colour. Every
## fill gets its own cool shadow tone from Toon.shadow_of.

const FIXED: Dictionary[StringName, Color] = {
	&"eye": Color("f7f3ea"), &"pupil": Color("1d1620"), &"glint": Color("ffffff"),
	&"line": Color("2a1814"), &"ink": Color("2a1814"), &"mouth": Color("5e1f26"), &"teeth": Color("fbf6ea"), &"tongue": Color("c4605c"),
}
## The colour every ink line leans towards. A warm near-black, never black.
const INK := Color("241411")
const OUTFITS: Dictionary[StringName, Dictionary] = {
	# Malachite apron over an undyed canvas shirt, moss on the weighted hem,
	# umber work trousers. Green is the Stonewright's and nobody else's.
	&"earth": {
		&"cloth_a": Color("f0e6d0"), &"cloth_b": Color("7a5439"), &"apron": Color("2fa36b"), &"tail": Color("b7a685"),
		&"hem": Color("9bbf4a"), &"leather": Color("6e4630"), &"strap": Color("8e5c3a"),
		&"rope": Color("d9b478"), &"wrap": Color("c9b48a"),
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
## The colours another outfit of a trade wears where they differ from the
## first. The porter is the mason turned inside out: dark where the mason is
## pale and pale where the mason is green, so two Stonewrights are told apart
## by light and dark alone, by anyone's eyes and from any side.
const OTHER_OUTFITS: Dictionary[StringName, Dictionary] = {
	&"earth_porter": {
		&"cloth_a": Color("1e4d3b"), &"cloth_b": Color("4d3a36"), &"apron": Color("e9dcc0"), &"tail": Color("1e4d3b"),
		&"hem": Color("2fa36b"), &"leather": Color("8a5a3a"), &"strap": Color("6e4630"),
		&"rope": Color("d9b478"), &"wrap": Color("2fa36b"),
	},
}
## The look each trade wears until a player makes their own: the fighters in
## the approved line-up. Numbers into LookPalette.SKIN, LookPalette.HAIR and
## LookPalette.EYES. Stonewright: light olive skin, chestnut hair and beard,
## brown eyes. Tidewright: light tan skin, ash-blond hair, grey eyes.
## Galewright: fair skin, sandy brown hair, brown eyes. Emberwright: auburn
## hair, amber eyes.
const DEFAULT_SKIN: Dictionary[StringName, int] = {&"earth": 2, &"water": 3, &"air": 1, &"fire": 3}
const DEFAULT_HAIR: Dictionary[StringName, int] = {&"earth": 3, &"water": 20, &"air": 5, &"fire": 12}
const DEFAULT_EYES: Dictionary[StringName, int] = {&"earth": 1, &"water": 6, &"air": 1, &"fire": 3}


## The colour of one named material for a fighter of `trade` with `look`.
## `overrides` (material name -> Color) wins over everything.
static func colour(mat: StringName, trade: StringName, look: LookRecord, overrides: Dictionary = {}) -> Color:
	if overrides.has(mat):
		return overrides[mat]
	if String(mat).ends_with("~") or String(mat).ends_with("^"):
		var of := StringName(String(mat).left(-1))
		var whole: Color = colour(of, trade, look, overrides)
		return shadow(of, whole) if String(mat).ends_with("~") else light(of, whole)
	var skin: Color = overrides.get(&"skin", LookPalette.skin(look))
	var hair: Color = overrides.get(&"hair", LookPalette.hair(look))
	match mat:
		&"skin":
			return skin
		&"hair":
			return hair
		&"hair_dark":
			return cropped(hair)
		&"brow":
			return brow(hair)
		&"crease":
			return crease(skin)
		&"iris":
			return LookPalette.eyes(look)
	if FIXED.has(mat):
		return FIXED[mat]
	var worn: Dictionary = OTHER_OUTFITS.get(RigModel.outfit(trade, look), {})
	return worn.get(mat, (OUTFITS.get(trade, {}) as Dictionary).get(mat, Color.MAGENTA))


## The shadow tone of a material. Cloth and leather take the project's cool
## shadow; skin takes a warm one that stays close to the lit tone, the way
## cel animation paints it, or every face in shadow turns to mud.
static func shadow(mat: StringName, base: Color) -> Color:
	if mat == &"skin":
		return Color.from_hsv(fposmod(base.h - 0.012, 1.0), minf(1.0, base.s * 1.22 + 0.06), base.v * 0.80)
	return Toon.shadow_of(base)


## The shadow tone on a generated body: the same colour with less light on it,
## as in the pictures the fighters come from. Pale cloth loses less than dark.
static func shade(mat: StringName, base: Color) -> Color:
	if mat == &"skin":
		return Color.from_hsv(fposmod(base.h - 0.010, 1.0), minf(1.0, base.s * 1.10 + 0.06), base.v * 0.78)
	var pale: float = clampf(base.get_luminance() * 1.3, 0.0, 1.0)
	var c := Color.from_hsv(base.h, minf(1.0, base.s * 1.05 + 0.02), base.v * lerpf(0.58, 0.80, pale))
	return c.lerp(Color(c.v * 0.80, c.v * 0.88, c.v), 0.10 + 0.25 * pale * (1.0 - base.s))


## The line drawn inside a part of a generated body: near black, with a touch
## of the part's own colour.
static func pen(base: Color) -> Color:
	return Color.from_hsv(base.h, minf(1.0, base.s * 0.8 + 0.2), minf(base.v * 0.30, 0.16)).lerp(INK, 0.35)


## The third tone, where a form faces the light squarely.
static func light(mat: StringName, base: Color) -> Color:
	var up: float = {&"hair": 0.16, &"metal": 0.45, &"glaze": 0.35, &"glass": 0.5}.get(mat, 0.12)
	var c := Color.from_hsv(fposmod(base.h + (0.008 if mat == &"skin" else 0.0), 1.0), base.s * 0.86, minf(1.0, base.v + (1.0 - base.v) * up + 0.05))
	return c


## The edge of light from behind: the late sun, over whatever it touches.
## Dark cloth drinks most of it, or its edge would shine like a wire.
static func rim(base: Color) -> Color:
	return base.lightened(0.35).lerp(Color("ffe6b0"), lerpf(0.18, 0.60, clampf(base.get_luminance() * 1.6, 0.0, 1.0)))


## Ink over a fill: nearly the same dark brown everywhere, leaning towards
## the fill by `own`, so inside lines belong to the cloth they are drawn on.
static func ink(base: Color, own: float) -> Color:
	return INK.lerp(Color.from_hsv(base.h, minf(1.0, base.s * 0.9 + 0.15), base.v * 0.34), own)


static func cropped(hair: Color) -> Color:
	return hair.darkened(0.20)


static func brow(hair: Color) -> Color:
	return hair.darkened(0.45).lerp(INK, 0.25)


static func crease(skin: Color) -> Color:
	return shadow(&"skin", skin).darkened(0.18)


## Every material name a fighter of this trade can be recoloured by.
static func settings(trade: StringName) -> Array[StringName]:
	var out: Array[StringName] = [&"skin", &"hair", &"iris"]
	for mat: StringName in (OUTFITS.get(trade, {}) as Dictionary):
		out.append(mat)
	return out


## The trade's own fighter, exactly as designed.
static func default_look(trade: StringName) -> LookRecord:
	var look := LookRecord.new()
	look.set_part(&"skin", DEFAULT_SKIN.get(trade, 3))
	look.set_part(&"hair_colour", DEFAULT_HAIR.get(trade, 1))
	look.set_part(&"eyes", DEFAULT_EYES.get(trade, 1))
	return look
