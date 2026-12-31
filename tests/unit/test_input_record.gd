extends TestCase


func test_encodes_to_five_bytes() -> void:
	eq(InputRecord.new().encode().size(), InputRecord.BYTES, "size")
	eq(InputRecord.BYTES, 5, "wire size")


func test_buttons_survive_a_round_trip() -> void:
	for mask: int in 64:
		var r := InputRecord.new()
		r.buttons = mask
		eq(InputRecord.decode(r.encode()).buttons, mask, "mask %d" % mask)


func test_each_slot_has_its_own_button() -> void:
	var seen: Dictionary[int, bool] = {}
	for slot: StringName in Sim.SLOTS:
		var b: int = InputRecord.button_for_slot(slot)
		check(b > 0 and not seen.has(b), "slot %s needs a unique button" % slot)
		seen[b] = true
	eq(InputRecord.button_for_slot(&"light"), InputRecord.LIGHT, "light")
	eq(InputRecord.button_for_slot(&"signature"), InputRecord.SIGNATURE, "signature")
	eq(InputRecord.button_for_slot(&"nonsense"), 0, "unknown slot")


func test_move_is_quantized_closely() -> void:
	for v: Vector2 in [Vector2(1, 0), Vector2(-0.3, 0.7), Vector2(0.01, -0.99), Vector2.ZERO]:
		var r := InputRecord.new()
		r.move = v
		var back: Vector2 = r.quantized().move
		check(back.distance_to(v) < 0.012, "move %s came back as %s" % [v, back])


func test_oversized_move_is_clamped_per_axis() -> void:
	var r := InputRecord.new()
	r.move = Vector2(3, -4)
	eq(r.quantized().move, Vector2(1, -1), "each axis clamps to one")


func test_encoding_a_decoded_record_gives_the_same_bytes() -> void:
	# Regression: clamping the length inside encode() once changed the bytes
	# on a second pass, which made replays drift from the original match.
	for x: int in range(-127, 128, 3):
		for y: int in range(-127, 128, 3):
			var bytes := PackedByteArray([0, 0, 0, 0, 0])
			bytes.encode_s8(0, x)
			bytes.encode_s8(1, y)
			if InputRecord.decode(bytes).encode() != bytes:
				check(false, "(%d, %d) changed on re-encoding" % [x, y])
				return
	check(true)


func test_aim_round_trip_keeps_direction() -> void:
	for deg: int in range(0, 360, 7):
		var r := InputRecord.new()
		r.aim = Vector2.from_angle(deg_to_rad(deg))
		var back: Vector2 = r.quantized().aim
		check(absf(back.angle_to(r.aim)) < 0.001, "aim %d degrees drifted" % deg)
		near(back.length(), 1.0, 0.0001, "aim length")


func test_no_aim_stays_no_aim() -> void:
	eq(InputRecord.new().quantized().aim, Vector2.ZERO, "aim")


func test_quantizing_twice_changes_nothing() -> void:
	var r := InputRecord.new()
	r.move = Vector2(0.333, -0.777)
	r.aim = Vector2(0.2, 0.9).normalized()
	r.buttons = InputRecord.RANGED | InputRecord.GUARD
	r.squared = true
	var once: InputRecord = r.quantized()
	eq(once.quantized().encode(), once.encode(), "second pass")
	check(once.squared and once.copy().squared, "staying square survives")
	check(not InputRecord.new().quantized().squared, "and is off unless asked for")


func test_decode_of_short_data_is_neutral() -> void:
	var r: InputRecord = InputRecord.decode(PackedByteArray([1, 2]))
	eq(r.buttons, 0, "buttons")
	eq(r.move, Vector2.ZERO, "move")
