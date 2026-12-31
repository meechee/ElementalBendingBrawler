class_name LookRecord
extends RefCounted
## The character creator's output: a short list of part numbers. Everything
## here is cosmetic. It travels to other players as a few bytes and can be
## shared as text. The creator lane owns the meaning of each number; this
## file only fixes the fields, their limits and the encoding.

## Field name -> number of options. Order is the wire order. Append only.
const FIELDS: Array[Array] = [
	["build", 4], ["height", 3], ["face", 6], ["brow", 6], ["mark", 5],
	["hair", 12], ["beard", 5], ["skin", 10], ["top", 5], ["bottom", 5],
	["footwear", 5], ["accessory", 7], ["colour_a", 20], ["colour_b", 20],
	["hair_colour", 21], ["eyes", 10],
]
const VERSION: int = 1
const _ALPHABET: String = "ABCDEFGHJKMNPQRSTUVWXYZ23456789a"

var parts: Dictionary[StringName, int] = {}


func _init() -> void:
	for f: Array in FIELDS:
		parts[StringName(f[0])] = 0


func get_part(field: StringName) -> int:
	return parts.get(field, 0)


func set_part(field: StringName, value: int) -> void:
	for f: Array in FIELDS:
		if StringName(f[0]) == field:
			parts[field] = posmod(value, int(f[1]))
			return
	push_error("LookRecord: unknown field %s" % field)


func encode() -> PackedByteArray:
	var b := PackedByteArray()
	b.append(VERSION)
	for f: Array in FIELDS:
		b.append(parts[StringName(f[0])])
	return b


static func decode(b: PackedByteArray) -> LookRecord:
	var r := LookRecord.new()
	if b.size() < 1 or b[0] != VERSION:
		return r
	for i: int in FIELDS.size():
		if i + 1 < b.size():
			r.set_part(StringName(FIELDS[i][0]), b[i + 1])
	return r


## Text form, five bits a character, for pasting to a friend.
func to_code() -> String:
	var bytes: PackedByteArray = encode()
	var out := ""
	var acc: int = 0
	var bits: int = 0
	for byte: int in bytes:
		acc = (acc << 8) | byte
		bits += 8
		while bits >= 5:
			bits -= 5
			out += _ALPHABET[(acc >> bits) & 31]
	if bits > 0:
		out += _ALPHABET[(acc << (5 - bits)) & 31]
	return out


static func from_code(code: String) -> LookRecord:
	var bytes := PackedByteArray()
	var acc: int = 0
	var bits: int = 0
	for ch: String in code:
		var v: int = _ALPHABET.find(ch)
		if v < 0:
			return LookRecord.new()
		acc = (acc << 5) | v
		bits += 5
		if bits >= 8:
			bits -= 8
			bytes.append((acc >> bits) & 255)
	return decode(bytes)


static func randomised(seed_value: int) -> LookRecord:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var r := LookRecord.new()
	for f: Array in FIELDS:
		r.parts[StringName(f[0])] = rng.randi_range(0, int(f[1]) - 1)
	return r


func equals(other: LookRecord) -> bool:
	return other != null and encode() == other.encode()
