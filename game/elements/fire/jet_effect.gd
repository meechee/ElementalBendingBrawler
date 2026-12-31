extends SwingEffect
## Bellows Combo: flame let out of the fist, or off the foot for the kick
## that ends it. A spear of licks leaves the hand over a few ticks: the first
## are the fastest and reach the end of the blow, the last hang back, climb
## and come apart. Two smaller ones peel off its sides.

## Ticks the hand goes on letting it out.
const POURS: int = 5
const LICKS: int = 5

var _blow: int = 0
var _poured: int = 0
var _last: int = -1


func _build() -> void:
	drawings = 3
	_blow = int(data.params.get("blow", 0))


func _show(_age: float) -> void:
	pass


func _process(delta: float) -> void:
	if fighter != null and is_instance_valid(fighter) and Stepped.tick() != _last and _poured < POURS:
		_last = Stepped.tick()
		_pour()
	super(delta)


func _pour() -> void:
	var fire: FlameField = FlameField.of(fighter)
	var bone: StringName = [&"hand_l", &"hand_r", &"foot_r"][_blow]
	var root: Vector3 = to_global(from_hand(bone, Vector3(-0.1 if _blow == 0 else 0.1, Fighter.CHEST + (0.1 if _blow == 2 else 0.0), -0.75)))
	var kick: float = 1.25 if _blow == 2 else 1.0
	var end: Vector3 = to_global(Vector3(0, Fighter.CHEST + 0.05, -data.reach))
	var way: Vector3 = end - root
	var part: float = float(_poured) / POURS
	var many: int = roundi(LICKS * (1.0 - 0.5 * part))
	for i: int in many:
		var n: int = _poured * 10 + i + _blow * 60 + int(fighter.pos.x * 7.0)
		var side: float = (DrawnFx.rnd(n, 1) - 0.5) * 2.0
		var up: float = (DrawnFx.rnd(n, 2) - 0.4) * 1.4
		# How far this one gets before the air has stopped it.
		var far: float = lerpf(1.0, 0.35, part) * lerpf(0.55, 1.12, DrawnFx.rnd(n, 3))
		var going: Vector3 = way * far
		going += global_basis * Vector3(side * 0.34, up * 0.26, 0.0) * way.length() * (0.4 + 0.6 * part)
		var drag: float = 11.0
		var heart: bool = i == 0
		fire.lick(root + going * 0.08, going * drag, (0.62 if heart else lerpf(0.26, 0.46, DrawnFx.rnd(n, 4))) * kick * (1.0 - 0.25 * part),
			lerpf(0.24, 0.42, DrawnFx.rnd(n, 5)), 1.15 if heart else 0.75, 1.15, drag, 6.0)
	if _poured == 0:
		FireFx.sparks(fire, root + way * 0.4, way.normalized() * 7.0, 7, _blow * 11 + Stepped.tick())
	_poured += 1
