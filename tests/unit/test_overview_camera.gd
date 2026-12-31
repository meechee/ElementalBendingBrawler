extends TestCase
## The shared camera keeps every standing fighter on screen and out from
## under the HUD's band of cards and clock.


func _watch(elements: Array[StringName], seed_value: int, blend: float) -> Dictionary:
	var m: BrawlMatch = make_match(bot_config(elements, seed_value))
	var cam := OverviewCamera.new()
	cam.world = m.world
	cam.aspect_override = 16.0 / 9.0
	add_child(cam)
	var under_hud: int = 0
	var off_screen: int = 0
	var closest: float = INF
	for i: int in 900:
		m.step()
		cam._place(blend)
		for f: Fighter in m.world.living():
			for p: Vector3 in [f.pos, f.pos + Vector3.UP * Fighter.HEIGHT]:
				var s: Vector3 = cam.frame_point(p, 16.0 / 9.0)
				closest = minf(closest, s.z)
				if s.z <= 0.0 or absf(s.x) > 1.0 or s.y < -1.0 or s.y > 1.0:
					off_screen += 1
				elif s.y > OverviewCamera.TOP_LIMIT + 0.02:
					under_hud += 1
	cam.free()
	return {"under_hud": under_hud, "off_screen": off_screen, "closest": closest}


func test_six_fighters_stay_clear_of_the_hud() -> void:
	# The case the RTX 5080 check caught: six bots, seed 11.
	var r: Dictionary = _watch([&"earth", &"water", &"air", &"fire", &"earth", &"fire"], 11, 1.0)
	eq(r["off_screen"], 0, "points off screen")
	eq(r["under_hud"], 0, "points under the cards and clock")


func test_it_holds_while_the_camera_eases() -> void:
	# In play the camera glides instead of jumping: a fighter knocked away may
	# be near an edge for a moment, but never off the screen.
	var r: Dictionary = _watch([&"earth", &"water", &"air", &"fire", &"earth", &"fire"], 11, 0.05)
	eq(r["off_screen"], 0, "points off screen while easing")


func test_a_duel_is_framed_close() -> void:
	var w: SimWorld = make_world()
	var a: Fighter = add_fighter(w, &"earth", Vector2(-1.5, 0))
	var b: Fighter = add_fighter(w, &"water", Vector2(1.5, 0))
	var cam := OverviewCamera.new()
	cam.world = w
	cam.aspect_override = 16.0 / 9.0
	add_child(cam)
	cam._place(1.0)
	near(cam.global_position.distance_to(Vector3.ZERO), OverviewCamera.NEAR_LIMIT, 1.5, "as close as it goes")
	for f: Fighter in [a, b]:
		var s: Vector3 = cam.frame_point(f.chest(), 16.0 / 9.0)
		check(absf(s.x) < 0.5 and absf(s.y) < 0.5, "fighter %d is near the middle, at %s" % [f.slot, s])


func test_fighters_spread_to_the_walls_still_fit() -> void:
	var w: SimWorld = make_world()
	var places: Array[Vector2] = [Vector2(0, -17.4), Vector2(0, 17.4), Vector2(-17.4, 0), Vector2(17.4, 0)]
	for p: Vector2 in places:
		add_fighter(w, &"air", p)
	var cam := OverviewCamera.new()
	cam.world = w
	add_child(cam)
	for aspect: float in [16.0 / 9.0, 21.0 / 9.0]:
		cam.aspect_override = aspect
		cam._place(1.0)
		for f: Fighter in w.fighters:
			for p: Vector3 in [f.pos, f.pos + Vector3.UP * Fighter.HEIGHT]:
				var s: Vector3 = cam.frame_point(p, aspect)
				check(s.z > 0.0 and absf(s.x) <= 0.93 and s.y >= -0.93 and s.y <= OverviewCamera.TOP_LIMIT + 0.02,
					"fighter %d at %s on a %.2f screen" % [f.slot, s, aspect])


func test_hud_band_holds_the_clock() -> void:
	var m: BrawlMatch = make_match(bot_config([&"earth", &"water", &"air", &"fire", &"earth", &"fire"], 3))
	var hud := Hud.new()
	add_child(hud)
	hud.attach(m, "")
	await get_tree().process_frame
	await get_tree().process_frame
	var clock: Label = hud._clock
	var round_label: Label = hud._round
	check(clock.get_global_rect().end.y <= hud._root.get_global_rect().position.y + Hud.BAND_HEIGHT + 1.0,
		"clock ends at %s, inside the band" % clock.get_global_rect().end.y)
	check(round_label.get_global_rect().end.y <= hud._root.get_global_rect().position.y + Hud.BAND_HEIGHT + 1.0,
		"round line ends at %s, inside the band" % round_label.get_global_rect().end.y)
	for card: Dictionary in hud._cards:
		var r: Rect2 = (card["panel"] as Control).get_global_rect()
		check(r.end.y <= hud._root.get_global_rect().position.y + Hud.BAND_HEIGHT + 1.0, "card ends at %s" % r.end.y)
		check(not r.intersects(clock.get_global_rect()), "a card overlaps the clock")
	check(hud._announce.get_global_rect().position.y >= hud._root.get_global_rect().position.y + Hud.BAND_HEIGHT,
		"the announcer line starts below the band")
	hud.free()


func test_controls_panel_names_the_trades_own_moves() -> void:
	var want: Dictionary[StringName, Array] = {
		&"earth": ["Mason's Three", "Heave the Lintel", "Stomp and Send"],
		&"water": ["Running Line", "Sluice Gate", "Skipping Stones"],
		&"air": ["Threading Palms", "Mill Turn", "Bent Reed"],
		&"fire": ["Bellows Combo", "Kiln Door", "Spark Volley"],
	}
	for id: StringName in want:
		var typed: Array[StringName] = [id, &"water"]
		var m: BrawlMatch = make_match(bot_config(typed, 3))
		var hud := Hud.new()
		add_child(hud)
		hud.attach(m, "")
		hud.show_controls(m.world.fighters[0], false)
		var rows: Array[PackedStringArray] = hud.controls_text()
		eq(rows.size(), 6, "%s: six buttons listed" % id)
		eq(rows[0][0], "Left click", "light button")
		eq(rows[1][0], "Right click", "heavy button")
		eq(rows[2][0], "E", "special button")
		eq(rows[3][0], "Q", "signature button")
		for i: int in 3:
			eq(rows[i][1], want[id][i], "%s row %d" % [id, i])
		eq(rows[0][2], "free", "light costs nothing")
		eq(rows[1][2], "15 breath", "heavy cost")
		eq(rows[2][2], "30 breath", "special cost")
		eq(rows[3][2], "full focus", "signature cost")
		hud.show_controls(m.world.fighters[0], true)
		eq(hud.controls_text()[0][0], "X", "gamepad names")
		hud.free()
		m.world.free()
