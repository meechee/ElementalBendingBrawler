class_name LookPalette
extends RefCounted
## Swatches a LookRecord's colour numbers point at. Swatches, not a free
## picker: each has a matching shadow tone so any combination stays on style.
## The creator lane owns and extends this.

const SKIN: Array[Color] = [
	Color("f6d7c0"), Color("efc4a4"), Color("e3b08c"), Color("d39c74"), Color("c2875e"),
	Color("ad7450"), Color("946142"), Color("7a4f37"), Color("60402e"), Color("473026"),
]
const CLOTH: Array[Color] = [
	Color("e8dcc0"), Color("cdbb96"), Color("a89878"), Color("8c7a66"), Color("6e6258"),
	Color("b8674a"), Color("c98a4b"), Color("d6b25a"), Color("8fa860"), Color("5f8f6a"),
	Color("4f9aa0"), Color("4a7fa8"), Color("5a66a0"), Color("8a70a8"), Color("b07a9c"),
	Color("c0606a"), Color("9a4a48"), Color("5a4a5e"), Color("3f4a5a"), Color("f2efe6"),
]
const HAIR: Array[Color] = [
	Color("2a2226"), Color("3b2a26"), Color("4f352a"), Color("6a4430"), Color("8a5a38"),
	Color("a8743c"), Color("c8964a"), Color("e0bc6a"), Color("ece0b0"), Color("d8d8d8"),
	Color("a0a0a8"), Color("6a6a74"), Color("7a3a2a"), Color("a84a32"), Color("c86a3a"),
	Color("3a4a5a"), Color("3a5a56"), Color("5a3a5a"), Color("8a3a4a"), Color("f4f0e8"),
	# Ash blond, the Tidewright's own.
	Color("cdb88e"),
]
## Natural eye colours, dark brown to blue, and grey.
const EYES: Array[Color] = [
	Color("4a2f20"), Color("6b4526"), Color("8a6a3c"), Color("a87a34"), Color("6f7f48"),
	Color("5f8a56"), Color("7f8c94"), Color("5f88aa"), Color("437fb4"),
	# Charcoal grey.
	Color("4a484e"),
]


static func skin(look: LookRecord) -> Color:
	return SKIN[look.get_part(&"skin") % SKIN.size()]


static func cloth_a(look: LookRecord) -> Color:
	return CLOTH[look.get_part(&"colour_a") % CLOTH.size()]


static func cloth_b(look: LookRecord) -> Color:
	return CLOTH[look.get_part(&"colour_b") % CLOTH.size()]


static func hair(look: LookRecord) -> Color:
	return HAIR[look.get_part(&"hair_colour") % HAIR.size()]


static func eyes(look: LookRecord) -> Color:
	return EYES[look.get_part(&"eyes") % EYES.size()]
