class_name InputRecord
extends RefCounted
## What a player, a bot or the network sends for one fighter on one tick.
## Five bytes on the wire. Directions are in world space on the ground plane
## (x = world X, y = world Z), so the simulation never needs a camera.

const LIGHT: int = 1
const HEAVY: int = 2
const RANGED: int = 4
const GUARD: int = 8
const MOBILITY: int = 16
const SIGNATURE: int = 32
const BUTTON_MASK: int = 63
const _HAS_AIM: int = 64
const BYTES: int = 5

## Desired movement, length 0 to 1.
var move: Vector2 = Vector2.ZERO
## Aim direction, unit length, or zero for "face where I walk".
var aim: Vector2 = Vector2.ZERO
## Bitmask of the six buttons, held state.
var buttons: int = 0


static func button_for_slot(slot: StringName) -> int:
	var i: int = Sim.slot_index(slot)
	return 0 if i < 0 else 1 << i


func is_down(button: int) -> bool:
	return (buttons & button) != 0


func encode() -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(BYTES)
	var m: Vector2 = move.limit_length(1.0)
	b.encode_s8(0, roundi(m.x * 127.0))
	b.encode_s8(1, roundi(m.y * 127.0))
	var flags: int = buttons & BUTTON_MASK
	var angle: int = 0
	if aim.length_squared() > 0.0001:
		angle = roundi(fposmod(aim.angle(), TAU) / TAU * 65536.0) % 65536
		flags |= _HAS_AIM
	b.encode_u16(2, angle)
	b[4] = flags
	return b


static func decode(b: PackedByteArray, offset: int = 0) -> InputRecord:
	var r := InputRecord.new()
	if b.size() < offset + BYTES:
		return r
	r.move = Vector2(b.decode_s8(offset) / 127.0, b.decode_s8(offset + 1) / 127.0)
	var flags: int = b[offset + 4]
	r.buttons = flags & BUTTON_MASK
	if flags & _HAS_AIM:
		r.aim = Vector2.from_angle(b.decode_u16(offset + 2) / 65536.0 * TAU)
	return r


## The record as it will look after a trip over the network. The simulation
## only ever consumes quantized records, so local and remote play agree.
func quantized() -> InputRecord:
	return decode(encode())


func copy() -> InputRecord:
	var r := InputRecord.new()
	r.move = move
	r.aim = aim
	r.buttons = buttons
	return r
