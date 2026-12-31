extends TestCase
## The drawing of the marks: one node to a mark, and what the player may not
## see is not drawn. Nothing here looks at pixels; tools/ground_shots.gd does.


func _scene() -> Dictionary:
	var w: SimWorld = make_world()
	var own: Fighter = add_fighter(w, &"earth", Vector2(0, 6), 0)
	var foe: Fighter = add_fighter(w, &"water", Vector2(0, -2), 1)
	var cam := FollowCamera.new()
	add_child(cam)
	cam.follow(own, w)
	var view := GroundView.new()
	view.attach(w, cam)
	add_child(view)
	return {"w": w, "own": own, "foe": foe, "cam": cam, "view": view}


## Redraw now, `times` drawings in a row, without waiting for the clock.
func _draw(view: GroundView, times: int = 1) -> void:
	for i: int in times:
		view._last_drawing = -1
		view._process(0.0)


func _add(w: SimWorld, kind: Ground.Kind, at: Vector2) -> void:
	w.ground._add(kind, at, [2.0, 1.5, 3.0][kind], 300, -1)


func test_one_drawing_for_each_mark() -> void:
	var s: Dictionary = _scene()
	var w: SimWorld = s["w"]
	var view: GroundView = s["view"]
	_add(w, Ground.Kind.WET, Vector2(5, 0))
	_add(w, Ground.Kind.FIRE, Vector2(-5, 0))
	_add(w, Ground.Kind.STEAM, Vector2(9, 9))
	_draw(view, 3)
	eq(view._marks.size(), 3, "three marks, three drawings")
	var first: Node3D = view._marks.values()[0]
	near(first.position.x, 5.0, 0.001, "in its place")
	check(first.position.y > 0.0 and first.position.y < 0.06, "on the floor")
	w.ground.clear()
	_draw(view)
	eq(view._marks.size(), 0, "gone with the marks")


## Water that boils off at once is not gone from one frame to the next.
func test_a_mark_taken_away_breaks_up() -> void:
	var s: Dictionary = _scene()
	var w: SimWorld = s["w"]
	var view: GroundView = s["view"]
	_add(w, Ground.Kind.WET, Vector2(5, 0))
	Stepped.tick_override = 100
	_draw(view)
	var pool: GroundView.FloorNode = view._marks.values()[0]
	Stepped.tick_override = 160
	w.ground.clear()
	var before: float = -1.0
	var frames: int = 0
	while frames < 40:
		_draw(view)
		if pool.is_queued_for_deletion():
			break
		var worn: float = pool._paint.get_shader_parameter(&"worn")
		check(worn >= before and worn - before < 0.12, "worn %.2f, then %.2f" % [before, worn]) if frames > 0 else eq(worn, 0.0, "whole at first")
		before = worn
		frames += 1
		Stepped.tick_override += 1
	check(frames > 8 and frames < 20, "it took %d ticks" % frames)
	Stepped.tick_override = -1


func test_a_fighter_steam_hides_is_not_drawn() -> void:
	var s: Dictionary = _scene()
	var w: SimWorld = s["w"]
	var view: GroundView = s["view"]
	var own: Fighter = s["own"]
	var foe: Fighter = s["foe"]
	_draw(view)
	check(foe.visible, "seen in the open")
	_add(w, Ground.Kind.STEAM, foe.pos2())
	_draw(view)
	check(not foe.visible, "not drawn in steam")
	check(own.visible, "the player always is")
	foe.shown_ticks = 30
	_draw(view)
	check(foe.visible, "drawn when an attack gives them away")
	foe.shown_ticks = 0
	view.camera = null
	_draw(view)
	check(foe.visible, "a shared camera hides nobody")


func test_steam_round_the_player_thins_to_mist() -> void:
	var s: Dictionary = _scene()
	var w: SimWorld = s["w"]
	var view: GroundView = s["view"]
	_add(w, Ground.Kind.STEAM, (s["own"] as Fighter).pos2())
	_add(w, Ground.Kind.STEAM, Vector2(0, -8))
	_draw(view, 5)
	var clouds: Array = view._marks.values()
	eq((clouds[0] as GroundView.SteamNode)._thin, 1.0, "the cloud they stand in")
	eq((clouds[1] as GroundView.SteamNode)._thin, 0.0, "not the one across the floor")


func test_mud_and_heat_show_on_the_stone_and_clear_again() -> void:
	var s: Dictionary = _scene()
	var w: SimWorld = s["w"]
	var view: GroundView = s["view"]
	var stone: Cover = Cover.spawn_raised(w, Vector2(4, 0), 0.6, 1.4, 30.0, 6000, 0)
	var whole := Node3D.new()
	whole.name = "Whole"
	var body := MeshInstance3D.new()
	body.mesh = BoxMesh.new()
	whole.add_child(body)
	stone.add_child(whole)
	_draw(view)
	eq(body.material_overlay, null, "plain stone")
	stone.heat(60)
	_draw(view)
	check(body.material_overlay != null, "glowing")
	step(w, 70)
	_draw(view)
	eq(body.material_overlay, null, "cold again")
	stone.soak(0.5)
	_draw(view)
	check(body.material_overlay != null, "muddy")
	stone.crumble(0)
	_draw(view)
	check(view._stones.is_empty(), "nothing kept for a stone that fell")


## Mud and heat belong on the rock. Dust on it is paint, and would be flat dark
## boxes in any other material. What came up with the rock lies on the floor.
func test_mud_leaves_the_dust_round_a_stone_alone() -> void:
	var s: Dictionary = _scene()
	var w: SimWorld = s["w"]
	var view: GroundView = s["view"]
	script_of(s["own"]).tap(InputRecord.RANGED)
	var rock: Cover = null
	for i: int in 60:
		step(w)
		if rock == null and not w.covers().is_empty():
			rock = w.covers()[0]
			break
	check(rock != null, "a rock is up")
	var raised: Array[Node] = w.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n is FxDust)
	check(not raised.is_empty() and not raised.any(rock.is_ancestor_of), "its dust is on the floor, not on the rock")
	rock.get_node(^"Whole").add_child(FxDust.make(0.7, 1))
	rock.soak(0.5)
	_draw(view)
	var wet: int = 0
	var dust: int = 0
	for part: Node in rock.find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		if Paint.is_paint(mesh):
			dust += 1
			eq(mesh.material_overlay, null, "dust stays dust")
		elif mesh.material_overlay != null:
			wet += 1
	check(wet > 0, "the rock is wet (%d parts)" % wet)
	check(dust > 0, "there was dust on it (%d)" % dust)


func test_a_painted_stone_may_vanish_at_any_time() -> void:
	var s: Dictionary = _scene()
	var w: SimWorld = s["w"]
	var view: GroundView = s["view"]
	var stone: Cover = Cover.spawn_raised(w, Vector2(4, 0), 0.6, 1.4, 30.0, 6000, 0)
	stone.heat(60)
	_draw(view)
	eq(view._stones.size(), 1, "painted")
	w.entities.erase(stone)
	stone.free()
	_draw(view)
	check(view._stones.is_empty(), "forgotten once it is freed")
