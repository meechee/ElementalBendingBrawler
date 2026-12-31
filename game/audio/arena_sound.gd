class_name ArenaSound
extends Node3D
## What a match sounds like. It listens to the same cues and events the
## effects are drawn from and plays each where it happened: blows, stone,
## feet and the crowd. It never changes anything in the fight.

## The music should change: &"wait", &"fight" or &"peak".
signal mood_changed(mood: StringName)
## Something big happened: the music makes room for it.
signal shook(size: float)

## How loud each sound is played, in decibels. The biggest blows are at 0 and
## everything else is set against them.
const LEVELS: Dictionary[StringName, float] = {
	&"hit_big": 0.0, &"quarry_ring": 0.0, &"hit_heavy": -1.5, &"slam": -1.5, &"guard_break": -2.0,
	&"hit_light": -4.0, &"guard": -4.0, &"perfect_guard": -5.0,
	&"throw": -12.0, &"stomp": -9.0, &"rock_rise": -5.0, &"rock_send": -6.0, &"lintel": -4.0,
	&"terrace": -8.0, &"swell": -8.0, &"quarry_call": -5.0,
	&"stone_hit": -7.0, &"stone_crack": -6.0, &"stone_break": -3.0,
	&"step": -19.0, &"fall": -8.0, &"cloth": -22.0,
	&"water": -9.0, &"air": -10.0, &"fire": -9.0, &"steam": -16.0,
	&"water_light": -9.0, &"water_heavy": -4.0, &"water_shot": -10.0, &"water_skip": -9.0, &"water_gather": -5.0,
	&"water_blast": -1.0, &"water_dash": -11.0, &"water_guard": -7.0, &"water_hit": -8.0,
	&"fire_light": -7.0, &"fire_heavy": -3.0, &"fire_shot": -10.0, &"fire_burst": -4.0, &"fire_gather": -5.0,
	&"fire_blast": 0.0, &"fire_dash": -8.0, &"fire_guard": -6.0, &"fire_hit": -8.0,
	&"air_light": -10.0, &"air_heavy": -6.0, &"air_shot": -8.0, &"air_gather": -6.0,
	&"air_blast": -2.0, &"air_dash": -11.0, &"air_guard": -8.0, &"air_hit": -9.0,
	&"crowd_bed": -18.0, &"crowd_cheer": -9.0, &"crowd_gasp": -13.0,
	&"gong": -6.0, &"fight": -5.0, &"knockout": -3.0, &"win": -6.0, &"lose": -6.0,
	&"refused": -12.0, &"last_seconds": -10.0,
}
## What a cue sounds like when nothing below says otherwise.
const CUES: Dictionary[StringName, StringName] = {
	&"slam": &"slam", &"quarry_ring": &"quarry_ring", &"cover_cracked": &"stone_crack",
	&"cover_rubble": &"stone_break", &"cover_sent": &"rock_send", &"impact_cover": &"stone_hit",
	&"stone_burst": &"stone_break", &"splash": &"water", &"steam": &"steam", &"fire_laid": &"fire",
	&"fire_fed": &"fire", &"steam_cleared": &"air", &"skip": &"water_skip", &"column_lands": &"water_blast",
	&"dart_bursts": &"fire_burst", &"backdraft": &"fire_burst", &"flying_kick": &"fire_light", &"cone": &"fire_blast",
	&"updraft": &"air_dash", &"slips_behind": &"air_dash", &"stone_whirled": &"rock_rise",
	&"tower_rises": &"air_blast", &"tower_throws": &"air_heavy",
}
## What an attack from each button is called in the bank, after the trade's
## own name: water_light, fire_blast. Earth's are named for what they do.
const KINDS: Dictionary[StringName, StringName] = {
	Sim.SLOT_LIGHT: &"light", Sim.SLOT_HEAVY: &"heavy", Sim.SLOT_RANGED: &"shot", Sim.SLOT_SIGNATURE: &"blast",
	Sim.SLOT_MOBILITY: &"dash", Sim.SLOT_GUARD: &"guard",
}
## What a scene shows with the body, by the kind of the clip's event, and the
## kinds that are the element itself.
const SHOWN: Dictionary[StringName, StringName] = {
	&"crack": &"stomp", &"stone_set": &"stone_hit", &"thud": &"fall", &"splash": &"water",
}
const ELEMENT_SHOWN: Array[StringName] = [&"element_on", &"element_round", &"spark_flash", &"flame_jet"]
const SPEAKERS: int = 28
## The same sound again within this many ticks is one sound.
const TOGETHER: int = 3
## Metres between footfalls, walking and running.
const STRIDE: Vector2 = Vector2(1.15, 1.75)
## From here on a blow is a heavy one, and from here the biggest there is.
const HEAVY_FROM: float = 8.0
const BIG_FROM: float = 25.0
## The crowd lets this many ticks go by before it speaks up again.
const CROWD_REST: int = 200
## How far a fighter has to fall behind before the music rises.
const PEAK_AT: float = 0.25

var world: SimWorld
var brawl: BrawlMatch
## The player's fighter, or null when nobody at this machine is fighting.
var mine: Fighter
## Hears nothing for now: ticks are being played that nobody is watching.
var deaf: bool = false
## How fast the world is being run, 1 for full speed. Slow motion is heard too.
var pace: float = 1.0
## What was last played, newest last, for tests and tools.
var played: Array[StringName] = []
var _speakers: Array[AudioStreamPlayer3D] = []
var _next: int = 0
var _flat: AudioStreamPlayer
var _crowd: AudioStreamPlayer
var _bed: AudioStreamPlayer
var _last_tick: Dictionary[StringName, int] = {}
var _walked: Dictionary[int, float] = {}
var _was_up: Dictionary[int, bool] = {}
## Fighters whose body says when a foot comes down.
var _own_feet: Dictionary[int, bool] = {}
var _crowd_after: int = 0
var _mood: StringName = &""
var _ticked: int = 0
var _excited: float = 0.0


## Listen to a whole match: the fight, the crowd round it and the calls.
func attach(match_node: BrawlMatch, player: Fighter) -> void:
	brawl = match_node
	var bus: StringName = AudioServer.get_bus_name(PlayerSettings.bus_index(&"Effects"))
	_crowd = _plain(bus, 2)
	_bed = _plain(bus, 1)
	_bed.stream = SoundBank.take(&"crowd_bed")
	_bed.volume_db = LEVELS[&"crowd_bed"]
	_bed.play()
	listen(brawl.world, player)
	brawl.phase_changed.connect(_on_phase)
	brawl.round_started.connect(func(_n: int) -> void: _walked.clear())


## Listen to a world with no match round it, as the move viewer has: blows,
## stone, the elements and feet.
func listen(to: SimWorld, player: Fighter) -> void:
	world = to
	mine = player
	var bus: StringName = AudioServer.get_bus_name(PlayerSettings.bus_index(&"Effects"))
	for i: int in SPEAKERS:
		var s := AudioStreamPlayer3D.new()
		s.bus = bus
		# Full strength out to where duels are fought, half at twice that.
		s.unit_size = 7.0
		s.max_db = 0.0
		s.panning_strength = 0.7
		s.attenuation_filter_cutoff_hz = 9000.0
		add_child(s)
		_speakers.append(s)
	_flat = _plain(bus, 4)
	world.cue.connect(_on_cue)
	world.combat_event.connect(_on_event)
	for f: Fighter in world.fighters:
		for child: Node in f.get_children():
			if child is FighterRig:
				_own_feet[f.slot] = true
				(child as FighterRig).stepped.connect(_footfall)
				(child as FighterRig).showed.connect(_shown.bind(f))


func _plain(bus: StringName, voices: int) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.max_polyphony = voices
	add_child(p)
	return p


## Play `name` where it happened.
func at(name: StringName, where: Vector3, louder: float = 0.0, pitch: float = 1.0) -> void:
	if deaf or world.tick - _last_tick.get(name, -1000) < TOGETHER:
		return
	var stream: AudioStream = SoundBank.take(name)
	if stream == null:
		return
	_note(name)
	var s: AudioStreamPlayer3D = _free_speaker()
	s.stream = stream
	s.position = where
	s.volume_db = LEVELS.get(name, -6.0) + louder
	s.pitch_scale = pitch * randf_range(0.95, 1.05) * _slowed()
	s.play()


## Play `name` for everybody, from nowhere.
func over_all(name: StringName) -> void:
	if deaf:
		return
	var stream: AudioStream = SoundBank.take(name)
	if stream == null:
		return
	_note(name)
	_flat.stream = stream
	_flat.volume_db = LEVELS.get(name, -6.0)
	_flat.play()


func _note(name: StringName) -> void:
	_last_tick[name] = world.tick
	played.append(name)
	if played.size() > 64:
		played.pop_front()


## Slow motion is heard too: everything started in it drops in pitch.
func _slowed() -> float:
	return lerpf(0.72, 1.0, clampf(pace * Engine.physics_ticks_per_second / Sim.TICK_RATE, 0.0, 1.0))


func _free_speaker() -> AudioStreamPlayer3D:
	for i: int in SPEAKERS:
		var s: AudioStreamPlayer3D = _speakers[(_next + i) % SPEAKERS]
		if not s.playing:
			_next = (_next + i + 1) % SPEAKERS
			return s
	_next = (_next + 1) % SPEAKERS
	return _speakers[_next]


func crowd(name: StringName, always: bool = false) -> void:
	if _crowd == null or deaf or (world.tick < _crowd_after and not always):
		return
	_crowd_after = world.tick + CROWD_REST
	_excited = 1.0
	_note(name)
	_crowd.stream = SoundBank.take(name)
	_crowd.volume_db = LEVELS[name]
	_crowd.pitch_scale = randf_range(0.95, 1.05)
	_crowd.play()


func _on_event(e: CombatEvent) -> void:
	match e.type:
		CombatEvent.Type.MOVE_STARTED:
			var f: Fighter = world.fighter_in_slot(e.source)
			if f != null and f.current_slot == Sim.SLOT_SIGNATURE:
				at(&"quarry_call" if e.element_id == &"earth" else StringName("%s_gather" % e.element_id), e.position)
		CombatEvent.Type.HIT:
			# A slam has its own cue.
			if e.move_id != &"slam":
				at(hit_name(e.amount), e.position)
				if e.element_id != &"earth":
					at(StringName("%s_hit" % e.element_id), e.position, 0.12 * e.amount)
				if e.amount >= HEAVY_FROM:
					shook.emit(e.amount / 35.0)
				if e.amount >= 12.0:
					crowd(&"crowd_gasp" if e.target == _slot_of_mine() else &"crowd_cheer")
		CombatEvent.Type.GUARD:
			at(&"guard", e.position)
		CombatEvent.Type.PERFECT_GUARD:
			at(&"perfect_guard", e.position)
			var turner: Fighter = world.fighter_in_slot(e.target)
			if turner != null and turner.element != null and turner.element.id != &"earth":
				at(StringName("%s_guard" % turner.element.id), e.position)
			crowd(&"crowd_cheer")
		CombatEvent.Type.GUARD_BREAK:
			at(&"guard_break", e.position)
			shook.emit(0.4)
		CombatEvent.Type.KNOCKOUT:
			over_all(&"knockout")
			crowd(&"crowd_cheer", true)
			shook.emit(1.0)


func _slot_of_mine() -> int:
	return mine.slot if mine != null else -1


static func hit_name(damage: float) -> StringName:
	if damage >= BIG_FROM:
		return &"hit_big"
	return &"hit_heavy" if damage >= HEAVY_FROM else &"hit_light"


func _on_cue(cue_name: StringName, where: Vector3, element: StringName, info: Dictionary) -> void:
	match cue_name:
		&"no_breath", &"no_focus":
			if mine != null and int(info.get("slot", -1)) == mine.slot:
				over_all(&"refused")
		&"launch", &"swing":
			at(&"throw" if element in [&"earth", &""] else _own(element, info), where)
		&"dash":
			at(&"swell" if element == &"earth" else (StringName("%s_dash" % element) if element != &"" else &"cloth"), where)
		&"skid":
			at(&"step", where, 5.0, 0.8)
		&"land":
			at(&"fall" if float(info.get("speed", 0.0)) > 7.0 else &"step", where, 4.0)
		&"tech":
			at(&"cloth", where, 8.0)
			at(&"step", where, 5.0)
		&"near_miss":
			# The blow going by, close to the ear.
			at(&"air", where, 1.0, 1.35)
		&"shrugged":
			at(&"stone_hit", where, 2.0, 0.85)
		&"stomp":
			if not _heaving(where):
				at(&"stomp", where)
		&"rock_raised":
			if _heaving(where):
				at(&"lintel", where)
				shook.emit(0.3)
			else:
				at(&"rock_rise", where)
		_:
			if CUES.has(cue_name):
				at(CUES[cue_name], where)


## The trade's own sound for the attack the fighter in `info` is making.
func _own(element: StringName, info: Dictionary) -> StringName:
	var f: Fighter = world.fighter_in_slot(int(info.get("slot", -1)))
	return StringName("%s_%s" % [element, KINDS.get(f.current_slot if f != null else &"", &"light")])


## Is this stone coming up under a heavy attack rather than a special?
func _heaving(where: Vector3) -> bool:
	for f: Fighter in world.fighters:
		if f.current_slot == Sim.SLOT_HEAVY and f.pos.distance_to(Vector3(where.x, 0, where.z)) < f.current.data.reach + 1.0:
			return true
	return false


func _on_phase(p: BrawlMatch.Phase) -> void:
	match p:
		BrawlMatch.Phase.WARMUP:
			over_all(&"gong")
			_set_mood(&"wait")
		BrawlMatch.Phase.FIGHT:
			over_all(&"fight")
			_ticked = 0
			_set_mood(_fight_mood())
		BrawlMatch.Phase.ROUND_END:
			_set_mood(&"wait")
		BrawlMatch.Phase.MATCH_END:
			_set_mood(&"wait")
			over_all(&"lose" if mine != null and brawl.match_winner != mine.team else &"win")
			crowd(&"crowd_cheer", true)


## The whole theme for the last round, or when somebody is nearly done.
func _fight_mood() -> StringName:
	var need: int = brawl.config.rounds_to_win
	if need > 1 and brawl.wins.size() > 1 and brawl.wins.values().all(func(n: int) -> bool: return n == need - 1):
		return &"peak"
	for f: Fighter in world.fighters:
		if f.health < f.max_health * PEAK_AT:
			return &"peak"
	return &"fight"


func _set_mood(to: StringName) -> void:
	if to != _mood:
		_mood = to
		mood_changed.emit(to)


func _physics_process(_delta: float) -> void:
	if world == null:
		return
	_feet()
	if brawl == null:
		return
	if brawl.phase == BrawlMatch.Phase.FIGHT:
		if _mood == &"fight":
			_set_mood(_fight_mood())
		var left: int = brawl.seconds_left()
		if left <= 10 and left > 0 and left != _ticked:
			_ticked = left
			over_all(&"last_seconds")
	_excited = maxf(0.0, _excited - 0.004)
	_bed.volume_db = LEVELS[&"crowd_bed"] + 5.0 * _excited


## Part of an entrance or a win: a heel, a block that is set down, the element
## as it comes up. In a fight all of this has a cue.
func _shown(kind: StringName, where: Vector3, size: float, who: Fighter) -> void:
	if kind in ELEMENT_SHOWN and who.element != null and who.element.id != &"earth":
		at(StringName("%s_dash" % who.element.id), where)
	elif SHOWN.has(kind):
		at(SHOWN[kind], where, 6.0 * log(maxf(size, 0.25)) / log(2.0))


## A foot of the drawn body has met the floor, softly at a walk.
func _footfall(where: Vector3, weight: float) -> void:
	at(&"step", where, lerpf(-7.0, 3.0, weight))


## Bodies hitting the floor, and footfalls by distance covered for a fighter
## whose body does not tell.
func _feet() -> void:
	for f: Fighter in world.fighters:
		var up: bool = f.pos.y > 0.05
		if _was_up.get(f.slot, false) and not up and (f.fallen or f.is_knocked_out()):
			at(&"fall", f.pos)
		_was_up[f.slot] = up
		var pace: float = Vector2(f.vel.x, f.vel.z).length()
		if up or f.hit_pause > 0 or pace < 0.8 or f.status not in [Fighter.Status.FREE, Fighter.Status.MOVE] \
				or f.current_slot == Sim.SLOT_MOBILITY or _own_feet.has(f.slot):
			continue
		_walked[f.slot] = _walked.get(f.slot, 0.0) + pace * Sim.DT
		if _walked[f.slot] >= (STRIDE.y if f.is_running() else STRIDE.x):
			_walked[f.slot] = 0.0
			at(&"step", f.pos, 3.0 if f.is_running() else 0.0)
