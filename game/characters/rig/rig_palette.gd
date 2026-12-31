class_name RigPalette
extends RefCounted
## Colours of each trade's outfit. Skin, hair and eyes come from the player's
## LookRecord, and the outfit from OUTFITS. Every one of them is a setting:
## pass overrides to RigBody.build(), or call RigBody.set_colour() later, with
## a part's name and a colour. Every fill gets a shadow tone of its own.

const FIXED: Dictionary[StringName, Color] = {
	&"eye": Color("f7f3ea"), &"pupil": Color("1d1620"), &"glint": Color("ffffff"),
	&"line": Color("2a1814"), &"ink": Color("2a1814"), &"mouth": Color("5e1f26"), &"teeth": Color("fbf6ea"), &"tongue": Color("c4605c"),
}
## The colour every ink line leans towards. A warm near-black, never black.
const INK := Color("241411")
## The parts of each body and their colours, sampled from the four pictures
## the fighters are built from (see the design bible's palette).
const OUTFITS: Dictionary[StringName, Dictionary] = {
	# Ochre wrap and trousers, wide brown bands, brown boots with tan seams.
	&"earth": {
		&"tunic": Color("86632a"), &"trousers": Color("86632a"), &"trim": Color("5a4024"), &"sash": Color("3a2817"),
		&"boots": Color("4c321d"), &"soles": Color("2a2019"), &"seam": Color("c29764"), &"tie": Color("b0762f"),
	},
	# Navy wrap over blue sleeves, pale blue edges, everything below it dark.
	&"water": {
		&"tunic": Color("1b3152"), &"sleeves": Color("2f5085"), &"trim": Color("8da3b0"), &"cuffs": Color("8da3b0"),
		&"sash": Color("1a1a1d"), &"trousers": Color("2b2523"), &"band": Color("24406b"), &"boots": Color("1d1f26"),
		&"soles": Color("121316"), &"tie": Color("2f5c94"),
	},
	# White wrap, light blue edges and trousers, slate sash, white boots.
	&"air": {
		&"tunic": Color("f1f3ee"), &"trim": Color("8fc0d6"), &"cuffs": Color("8fc0d6"), &"sash": Color("2f4a60"),
		&"trousers": Color("a9cbdd"), &"boots": Color("eef0ec"), &"soles": Color("b9c6cc"), &"tie": Color("4c93bd"),
	},
	# Wine red wrap and trousers with black bands, black shin wraps and shoes.
	&"fire": {
		&"tunic": Color("6b1f1f"), &"trousers": Color("6b1f1f"), &"trim": Color("231b18"), &"sash": Color("231b18"),
		&"wraps": Color("231b18"), &"band": Color("6b1f1f"), &"shoes": Color("231b18"), &"tie": Color("8e2222"),
	},
}
## The look each trade wears until a player makes their own: the fighters in
## the four pictures. Numbers into LookPalette.SKIN, HAIR and EYES. All four
## have dark hair; earth and fire have the lighter skin.
const DEFAULT_SKIN: Dictionary[StringName, int] = {&"earth": 2, &"water": 3, &"air": 3, &"fire": 2}
const DEFAULT_HAIR: Dictionary[StringName, int] = {&"earth": 0, &"water": 0, &"air": 1, &"fire": 0}
const DEFAULT_EYES: Dictionary[StringName, int] = {&"earth": 0, &"water": 9, &"air": 1, &"fire": 9}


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
	return (OUTFITS.get(trade, {}) as Dictionary).get(mat, Color.MAGENTA)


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
