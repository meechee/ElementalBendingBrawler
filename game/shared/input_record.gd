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
const _SQUARED: int = 128
const BYTES: int = 5

## Desired movement. Fighters treat anything longer than 1 as 1.
var move: Vector2 = Vector2.ZERO
## Aim direction, unit length, or zero for "the way I walk". Attacks and the
## guard go this way; the body itself faces where it walks.
var aim: Vector2 = Vector2.ZERO
## Stay square to the aim while walking too, stepping sideways and backwards:
## the lock is on, or a second stick is held.
var squared: bool = false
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
	# Each axis is clamped on its own, so encoding a decoded record always
	# gives the same bytes back. The fighter limits the length when it uses
	# the vector (see Fighter.gather_input).
	b.encode_s8(0, clampi(roundi(move.x * 127.0), -127, 127))
	b.encode_s8(1, clampi(roundi(move.y * 127.0), -127, 127))
	var flags: int = buttons & BUTTON_MASK
	var angle: int = 0
	if aim.length_squared() > 0.0001:
		angle = roundi(fposmod(aim.angle(), TAU) / TAU * 65536.0) % 65536
		flags |= _HAS_AIM
	if squared:
		flags |= _SQUARED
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
	r.squared = flags & _SQUARED != 0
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
	r.squared = squared
	r.buttons = buttons
	return r
