class_name FighterState
extends RefCounted
## Snapshot of one fighter on one tick. Used for replays, state hashes and,
## later, network snapshots and corrections.

var slot: int = 0
var position: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO
var knock: Vector2 = Vector2.ZERO
var glide: Vector2 = Vector2.ZERO
var facing: Vector2 = Vector2(0, -1)
var health: float = 100.0
var breath: float = 100.0
var focus: float = 0.0
var status: int = 0
var guarding: bool = false
var guard_ticks: int = 0
var guard_rest: int = 0
var fallen: bool = false
var thrown_by: int = -1
var run_ticks: int = 0
var square_ticks: int = 0
var landed: bool = false
var in_stride: bool = false
var string_step: int = 0
var string_ticks: int = 0
var combo: int = 0
var combo_use: int = -1
var invulnerable_ticks: int = 0
## Index into Sim.SLOTS of the move in progress, or -1.
var move_slot: int = -1
var move_tick: int = 0
var stun_ticks: int = 0
var hit_pause: int = 0
var shown_ticks: int = 0
var clean: bool = false
var slow_ticks: int = 0
var round_slot: int = -1
var round_ticks: int = 0
var round_count: int = 0
var round_turn: float = 0.0
var round_far: float = 0.0


func encode() -> PackedByteArray:
	var s := StreamPeerBuffer.new()
	s.put_u8(slot)
	for v: float in [position.x, position.y, position.z, velocity.x, velocity.y, velocity.z,
			knock.x, knock.y, glide.x, glide.y, facing.x, facing.y, health, breath, focus]:
		s.put_float(v)
	s.put_u8(status)
	s.put_u8((1 if guarding else 0) | (2 if fallen else 0) | (4 if landed else 0) | (8 if in_stride else 0) \
		| (16 if clean else 0))
	s.put_u8(guard_ticks)
	s.put_u8(guard_rest)
	s.put_u8(invulnerable_ticks)
	s.put_8(move_slot)
	s.put_u16(move_tick)
	s.put_u16(stun_ticks)
	s.put_u8(hit_pause)
	s.put_u8(shown_ticks)
	s.put_8(thrown_by)
	s.put_u8(run_ticks)
	s.put_u8(square_ticks)
	s.put_u8(string_step)
	s.put_u8(string_ticks)
	s.put_u8(combo)
	s.put_32(combo_use)
	s.put_u8(slow_ticks)
	s.put_8(round_slot)
	s.put_u8(round_ticks)
	s.put_u8(round_count)
	s.put_float(round_turn)
	s.put_float(round_far)
	return s.data_array


static func decode(bytes: PackedByteArray) -> FighterState:
	var s := StreamPeerBuffer.new()
	s.data_array = bytes
	var f := FighterState.new()
	f.slot = s.get_u8()
	f.position = Vector3(s.get_float(), s.get_float(), s.get_float())
	f.velocity = Vector3(s.get_float(), s.get_float(), s.get_float())
	f.knock = Vector2(s.get_float(), s.get_float())
	f.glide = Vector2(s.get_float(), s.get_float())
	f.facing = Vector2(s.get_float(), s.get_float())
	f.health = s.get_float()
	f.breath = s.get_float()
	f.focus = s.get_float()
	f.status = s.get_u8()
	var flags: int = s.get_u8()
	f.guarding = flags & 1 != 0
	f.fallen = flags & 2 != 0
	f.landed = flags & 4 != 0
	f.in_stride = flags & 8 != 0
	f.clean = flags & 16 != 0
	f.guard_ticks = s.get_u8()
	f.guard_rest = s.get_u8()
	f.invulnerable_ticks = s.get_u8()
	f.move_slot = s.get_8()
	f.move_tick = s.get_u16()
	f.stun_ticks = s.get_u16()
	f.hit_pause = s.get_u8()
	f.shown_ticks = s.get_u8()
	f.thrown_by = s.get_8()
	f.run_ticks = s.get_u8()
	f.square_ticks = s.get_u8()
	f.string_step = s.get_u8()
	f.string_ticks = s.get_u8()
	f.combo = s.get_u8()
	f.combo_use = s.get_32()
	f.slow_ticks = s.get_u8()
	f.round_slot = s.get_8()
	f.round_ticks = s.get_u8()
	f.round_count = s.get_u8()
	f.round_turn = s.get_float()
	f.round_far = s.get_float()
	return f
