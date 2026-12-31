class_name MoveTake
extends RefCounted
## One thing the move viewer can play: who presses what, and when. A take is
## played by the real simulation, so what the viewer shows is what a match
## would show for the same presses.

## Who a press belongs to.
const FIGHTER: int = 0
const PARTNER: int = 1

var id: StringName
var title: String = ""
## The button or key a player uses, for the move card.
var input: String = ""
## The move on show, if the take shows one.
var move: MoveData
## Metres between the two when the take starts.
var gap: float = 2.2
## Extra metres the fighter starts further back, for runs and dashes.
var lead: float = 0.0
var focus: float = 0.0
var partner_focus: float = 0.0
var health: float = Fighter.MAX_HEALTH
## True when the camera should stay on the fighter and let the partner fall
## out of the picture: stance and footwork.
var solo: bool = false
## The fighter has its back to the partner.
var turned: bool = false
## A scene the fighter plays instead of a move (see FighterRig.perform), and
## one for the partner. Nobody presses anything.
var scene: StringName = &""
var partner_scene: StringName = &""
## Ticks in the take. 0 until the stage has measured it.
var length: int = 0
## {who, at, tap} presses once. {who, at, until, hold} keeps buttons down.
## {who, at, until, walk} pushes the stick; x is towards the partner.
## {who, at, until, walk, round} turns the stick through that many full
## circles on the way. {who, at, falling} presses just before a fall ends.
var presses: Array[Dictionary] = []
## Filled by the stage when it first plays the take: the beat the fighter's
## move is in on every tick (-1 none, 0 gather, 1 strike, 2 settle), and the
## ticks on which somebody was hit, guarded or knocked out.
var beats := PackedInt32Array()
var marks := PackedInt32Array()


static func make(take_id: StringName, take_title: String, key: String = "", take_gap: float = 2.2) -> MoveTake:
	var t := MoveTake.new()
	t.id = take_id
	t.title = take_title
	t.input = key
	t.gap = take_gap
	return t


func tap(at: int, buttons: int, who: int = FIGHTER) -> MoveTake:
	presses.append({"who": who, "at": at, "tap": buttons})
	return self


func hold(at: int, until: int, buttons: int, who: int = FIGHTER) -> MoveTake:
	presses.append({"who": who, "at": at, "until": until, "hold": buttons})
	return self


func walk(at: int, until: int, stick: Vector2, who: int = FIGHTER) -> MoveTake:
	presses.append({"who": who, "at": at, "until": until, "walk": stick})
	return self


## Push the stick `way` and turn it steadily, `turns` times all the way round.
func circle(at: int, until: int, way: Vector2, turns: float, who: int = FIGHTER) -> MoveTake:
	presses.append({"who": who, "at": at, "until": until, "walk": way, "round": turns})
	return self


## Press as whoever was thrown comes down.
func catch_floor(from: int, buttons: int, who: int = FIGHTER) -> MoveTake:
	presses.append({"who": who, "at": from, "falling": buttons})
	return self


## The tick after which nobody presses anything.
func last_press() -> int:
	var last: int = 0
	for p: Dictionary in presses:
		last = maxi(last, int(p.get("until", p["at"])))
	return last


## Every take for a trade: its stance and footwork, its six buttons, what it
## looks like when it is the one being hit, and how it comes on and goes off. `partner` is the trade of the
## sparring partner, who does the attacking where this one is hit.
static func all_for(def: ElementDef, partner: ElementDef) -> Array[MoveTake]:
	var out: Array[MoveTake] = []
	var first: int = 10
	out.append(make(&"idle", "Stance", "", 3.0))
	out[-1].length = 80
	out[-1].solo = true

	var run: MoveTake = make(&"run", "Run", "WASD", 9.0).walk(first, first + 64, Vector2(1, 0))
	run.lead = 2.0
	run.solo = true
	out.append(run)

	# All the way round, eyes on the partner, then a throw off the run and a
	# planted blow: how the feet, the turns and the moves join up.
	var around: MoveTake = make(&"around", "All the way round, into an attack", "WASD, left click, right click", 6.4)
	around.circle(first, first + 126, Vector2(0, 1), 1.0).walk(first + 126, first + 168, Vector2(1, 0))
	around.tap(first + 104, InputRecord.LIGHT).tap(first + 132, InputRecord.LIGHT).tap(first + 164, InputRecord.HEAVY)
	out.append(around)

	var mobility: MoveData = def.moves.get(Sim.SLOT_MOBILITY)
	if mobility != null:
		var dash: MoveTake = make(&"mobility", "Dash: " + _name(mobility, def, "Ground Swell"), "Space", 7.0)
		dash.move = mobility
		dash.walk(first - 2, first + 4, Vector2(1, 0)).tap(first, InputRecord.MOBILITY)
		dash.solo = true
		out.append(dash)
		# A dodge that is another one with the stick at rest keeps that one
		# among its numbers.
		for other: Variant in mobility.params.values():
			if other is MoveData:
				var still: MoveTake = make(&"mobility_still", "Dash on the spot: " + (other as MoveData).display_name, "Space, standing still", 7.0)
				still.move = other
				still.tap(first, InputRecord.MOBILITY)
				still.solo = true
				out.append(still)

	# The partner throws one light, so the guard has something to stop.
	var guard: MoveTake = make(&"guard", "Guard: " + _guard_name(def), "Shift", 2.3)
	guard.hold(first, first + 66, InputRecord.GUARD).tap(first + 16, InputRecord.LIGHT, PARTNER)
	out.append(guard)

	var light: MoveData = def.moves.get(Sim.SLOT_LIGHT)
	if light != null:
		var t: MoveTake = make(&"light", "Light: " + light.display_name, "Left click", minf(light.reach * 0.88, 3.0))
		t.move = light
		# Three in a row: each press is made a little before the last strike ends.
		var each: int = light.total_ticks()
		for i: int in 3:
			t.tap(first + i * each - (4 if i > 0 else 0), InputRecord.LIGHT)
		out.append(t)

	var heavy: MoveData = def.moves.get(Sim.SLOT_HEAVY)
	if heavy != null:
		var t: MoveTake = make(&"heavy", "Heavy: " + heavy.display_name, "Right click", clampf(heavy.reach, 1.6, 4.0))
		t.move = heavy
		t.tap(first, InputRecord.HEAVY)
		out.append(t)

	var special: MoveData = def.moves.get(Sim.SLOT_RANGED)
	if special != null:
		var t: MoveTake = make(&"ranged", "Special: " + special.display_name, "E", 5.2)
		t.move = special
		t.tap(first, InputRecord.RANGED)
		if special.params.has("launch_startup"):
			# A second press sends what the first one raised.
			t.tap(first + special.total_ticks() + 12, InputRecord.RANGED)
			t.input = "E, then E again"
		out.append(t)

	var signature: MoveData = def.moves.get(Sim.SLOT_SIGNATURE)
	if signature != null:
		var t: MoveTake = make(&"signature", "Signature: " + signature.display_name, "Q, with full focus", minf(signature.reach * 0.6, 3.2))
		t.move = signature
		t.focus = Fighter.MAX_FOCUS
		t.tap(first, InputRecord.SIGNATURE)
		out.append(t)

	var their_light: MoveData = partner.moves.get(Sim.SLOT_LIGHT)
	var their_heavy: MoveData = partner.moves.get(Sim.SLOT_HEAVY)
	if their_light != null:
		out.append(make(&"hit", "Taking a hit", "", minf(their_light.reach * 0.88, 3.0)).tap(first, InputRecord.LIGHT, PARTNER))
		var down: MoveTake = make(&"knockdown", "Knocked down", "", minf(their_light.reach * 0.88, 3.0)).tap(first, InputRecord.LIGHT, PARTNER)
		down.health = 2.0
		if their_heavy != null:
			out.append(make(&"hit_heavy", "Taking a heavy hit", "", clampf(their_heavy.reach, 1.6, 4.0)).tap(first, InputRecord.HEAVY, PARTNER))
		var throw: MoveData = _throw_of(partner)
		if throw != null:
			var button: int = InputRecord.HEAVY if throw == their_heavy else InputRecord.SIGNATURE
			var far: float = clampf(throw.reach, 1.6, 4.0) if throw == their_heavy else minf(throw.reach * 0.6, 3.2)
			for rolls: bool in [false, true]:
				if not rolls and throw == their_heavy:
					continue
				var t: MoveTake = make(&"roll_up" if rolls else &"thrown", "Thrown, and rolling straight up" if rolls else "Thrown off your feet",
					"Space as you land" if rolls else "", far)
				t.partner_focus = Fighter.MAX_FOCUS
				t.tap(first, button, PARTNER)
				if rolls:
					t.catch_floor(first, InputRecord.MOBILITY)
				out.append(t)
		var behind: MoveTake = make(&"hit_back", "Hit from behind", "", minf(their_light.reach * 0.88, 3.0)).tap(first, InputRecord.LIGHT, PARTNER)
		behind.turned = true
		out.append(behind)
		out.append(down)

	for scene_name: Array in [[&"intro", "Entrance", &"intro"], [&"win", "Winning", &"lose"], [&"lose", "Losing", &"win"]]:
		if RigFactory.ready(def.id) and RigLibrary.has_clip(def.id, scene_name[0]):
			var t: MoveTake = make(scene_name[0], scene_name[1], "", 4.6)
			t.scene = scene_name[0]
			t.partner_scene = scene_name[2]
			out.append(t)
	return out


## The first of a trade's big blows that throws whoever it hits onto their back.
static func _throw_of(def: ElementDef) -> MoveData:
	for slot: StringName in [Sim.SLOT_HEAVY, Sim.SLOT_SIGNATURE]:
		var move: MoveData = def.moves.get(slot)
		if move != null and move.lift > Fighter.HARD_LANDING:
			return move
	return null


static func _name(move: MoveData, def: ElementDef, _own: String) -> String:
	# The shared dash has no name of its own; each trade's is the bible's.
	if move.id == &"dash":
		return {&"earth": "Ground Swell", &"water": "Slipstream", &"air": "Updraft", &"fire": "Flue Jump"}.get(def.id, move.display_name)
	return move.display_name


static func _guard_name(def: ElementDef) -> String:
	return {&"earth": "Terrace", &"water": "Turn the Current", &"air": "Weathervane", &"fire": "Backdraft"}.get(def.id, "Guard")
