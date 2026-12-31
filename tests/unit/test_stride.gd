extends TestCase
## Bursts of movement gather speed and give it up over a few ticks, and still
## take the fighter as far, in the same time.


func test_a_stride_covers_the_whole_way() -> void:
	for count: int in [1, 3, 5, 9, 16, 24]:
		for burst: float in [0.0, 0.35, 0.5]:
			var sum: float = 0.0
			var left: float = 1.0
			var before: float = 0.0
			var step_up: float = 0.0
			for i: int in count:
				var share: float = Stride.share(i, count, burst)
				sum += share
				# Asked for a share of what is left each time it comes to the same.
				near(left * Stride.of_the_rest(i, count, burst), share, 0.0001, "step %d of %d" % [i, count])
				left -= share
				step_up = maxf(step_up, absf(share - before) * count)
				before = share
			near(sum, 1.0, 0.0001, "%d ticks, burst %.2f" % [count, burst])
			if count >= 9:
				check(step_up < 0.85, "never more than %.2f of its average speed at once" % step_up)


## From a stand to the end of it, no tick changes a dash by more than half of
## its top speed.
func test_a_dash_gathers_speed() -> void:
	for trade: StringName in [&"earth", &"water", &"fire"]:
		var w: SimWorld = make_world()
		var f: Fighter = add_fighter(w, trade, Vector2.ZERO)
		step(w, 5)
		script_of(f).held.move = Vector2(1, 0)
		script_of(f).tap(InputRecord.MOBILITY)
		var speeds: Array[float] = []
		for i: int in 40:
			step(w)
			speeds.append(Vector2(f.vel.x, f.vel.z).length())
		var top: float = speeds.max()
		check(top > 15.0, "%s: %.1f m/s at its fastest" % [trade, top])
		for i: int in range(1, speeds.size()):
			check(absf(speeds[i] - speeds[i - 1]) < top * 0.52, "%s, tick %d: from %.1f to %.1f m/s" % [trade, i, speeds[i - 1], speeds[i]])
		w.free()


## Somebody who runs off while they are being gone round does not drag the
## other one along with them.
func test_going_round_somebody_who_leaves_is_no_leap() -> void:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"air", Vector2(0, 2.5))
	var b: Fighter = add_fighter(w, &"earth", Vector2.ZERO)
	a.go_round(b, 1.0, 9, 2.0)
	for i: int in 9:
		if i == 5:
			b.set_pos2(Vector2(0, -4))
		var was: Vector2 = a.pos2()
		step(w)
		check(a.pos2().distance_to(was) < 0.75, "tick %d: %.2f m at once" % [i, a.pos2().distance_to(was)])
	w.free()
