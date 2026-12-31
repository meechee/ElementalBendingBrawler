extends TestCase
## What a Stonewright sends off is the stone that was just seen to come up: the
## same one, from where it was, and the floor it came out of stays broken.


func _stage(take: StringName) -> MoveStage:
	var stage := MoveStage.new()
	add_child(stage)
	stage.build(&"earth")
	stage.playing = false
	stage.select(stage.take_named(take))
	return stage


func _done(stage: MoveStage) -> void:
	stage.free()
	Stepped.tick_override = -1
	Stepped.part_override = 1.0


## Everything of one kind that is drawn now, asked for this tick's picture.
func _drawn(stage: MoveStage, wanted: Callable) -> Array[Node]:
	var out: Array[Node] = []
	for node: Node in stage.find_children("*", "Node3D", true, false):
		if wanted.call(node) and not node.is_queued_for_deletion():
			node.call(&"_process", 0.0)
			out.append(node)
	return out


func _is_pop(node: Node) -> bool:
	return node is FxCobblePop


## Not what is still there from the rehearsal in which the stage sees how long
## a take is.
func _is_thrown(node: Node) -> bool:
	return node.get_parent() is Projectile and node.get_index() == 0 and not node.get_parent().is_queued_for_deletion()


func _shape(of: Node) -> Mesh:
	return (of.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh


func test_a_cobble_is_struck_where_it_hangs() -> void:
	var stage: MoveStage = _stage(&"light")
	var rig: FighterRig = stage._rigs[0] as FighterRig
	var hung: Dictionary[float, Array] = {}
	var struck: int = 0
	var last: Dictionary[int, bool] = {}
	while stage.tick < 80:
		stage.advance(1)
		for thrown: Node in _drawn(stage, _is_thrown):
			if last.has(thrown.get_instance_id()):
				continue
			last[thrown.get_instance_id()] = true
			var stones: Array = thrown.get(&"_stones")
			for i: int in stones.size():
				var side: float = (thrown.get(&"_sides") as Array)[i]
				var stone: Node3D = stones[i]
				check(hung.has(side), "a cobble hung on side %.0f" % side)
				if not hung.has(side):
					continue
				struck += 1
				var from: Vector3 = hung[side][0]
				var at: Vector3 = stone.global_position
				check(at.distance_to(from) < 0.45, "it leaves from there, not %.2f m away" % at.distance_to(from))
				check(absf(at.y - from.y) < 0.10, "and at that height (%.2f m)" % (at.y - from.y))
				check(_shape(stone) == hung[side][1], "the same stone")
		for node: Node in _drawn(stage, _is_pop):
			var pop := node as FxCobblePop
			if not pop._stone.visible:
				continue
			var at: Vector3 = pop._stone.global_position
			hung[pop.side] = [at, _shape(pop._stone)]
			var off: Vector3 = at - rig.point(&"head")
			var ahead: float = Vector2(off.x, off.z).dot(rig.fighter.facing)
			check(ahead > 0.30 or at.y + pop.size < rig.point(&"head").y - 0.08, "tick %d: it hangs in front of the face or under it (%.2f m ahead)" % [stage.tick, ahead])
	eq(struck, 4, "one, one, and two at once")
	_done(stage)


func test_a_cobble_nobody_strikes_falls_back() -> void:
	Stepped.tick_override = 0
	var pop: FxCobblePop = FxCobblePop.make(ElementRegistry.get_element(&"earth"), 5)
	add_child(pop)
	var top: float = 0.0
	var gone: int = -1
	for i: int in 14:
		Stepped.tick_override = i + 1
		pop._process(0.0)
		if pop._stone.visible:
			check(gone < 0, "it does not come back")
			top = maxf(top, pop._stone.position.y)
		elif gone < 0:
			gone = i
			check(pop._stone.position.y < 0.0, "it is back in its hole when it goes (%.2f m)" % pop._stone.position.y)
	near(top, FxCobblePop.TOP, 0.05, "up to the hand")
	check(gone > 0, "and gone")
	pop.free()
	Stepped.tick_override = -1


func test_the_rock_that_stood_there_is_the_one_that_flies() -> void:
	var stage: MoveStage = _stage(&"ranged")
	var stood: Node3D = null
	var body: Node3D = null
	var flying: Node3D = null
	var was: float = INF
	var climbed: float = 0.0
	var since: int = 0
	while stage.tick < 100 and since < 12:
		stage.advance(1)
		if flying == null:
			for thrown: Node in _drawn(stage, _is_thrown):
				flying = thrown
				check(flying.get(&"_body") == body, "it is the very stone")
				eq(_drawn(stage, func(n: Node) -> bool: return n is FxLoose).size(), 1, "what lay round it stays")
		if flying != null:
			if not is_instance_valid(flying) or flying.is_queued_for_deletion():
				break
			since += 1
			flying._process(0.0)
		else:
			for c: Cover in stage.world.covers():
				if c.kind == Cover.Kind.RAISED and c.is_solid():
					stood = c.get_node(^"Whole") as Node3D
					stood._process(0.0)
					body = stood.get(&"_body")
		if flying != null or (stood != null and not stood.get(&"_rising")):
			var y: float = body.global_position.y
			if was != INF:
				climbed = maxf(climbed, absf(y - was))
			was = y
	check(flying != null, "it was sent")
	check(climbed > 0.0 and climbed < 0.13, "it climbs off the floor, %.2f m a tick at most" % climbed)
	var open: int = 0
	for crack: Node in _drawn(stage, func(n: Node) -> bool: return n is FxCrack):
		open += 1 if (crack as FxCrack).size == 1.15 else 0
	eq(open, 1, "the hole it came out of is still there")
	_done(stage)
