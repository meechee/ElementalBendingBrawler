class_name FxSceneTrail
extends FxHandTrail
## The element on a fighter's limbs in an entrance or a win: a flame held on
## a fist or streaming off a leg, water or wind drawn along behind the hands.
## It looks as it does in a fight, but no move is behind it. It lasts as many
## ticks as the scene says and goes when the scene does.

## Ticks it takes to catch and to die down.
const CATCHES: float = 7.0
const DIES: float = 9.0
## How fast water runs off a hand, metres a second, each second: slower than
## in life, because the hands it follows are slow as well.
const FALLS: float = 8.0

var _ends: int = 0
var _big: float = 1.0


## `e` is the clip's event: `bones` it is on, `for` how many ticks, `size`.
static func on(body: FighterRig, e: Dictionary) -> FxSceneTrail:
	var out := FxSceneTrail.new()
	out.fighter = body.fighter
	out.rig = body
	out._trade = body.fighter.element.id
	out._began = Stepped.tick()
	out._ends = out._began + int(e["for"])
	out._big = float(e.get("size", 1.0))
	var limbs: Array[StringName] = []
	limbs.assign(e["bones"])
	out.bones = limbs
	if out._trade == &"fire":
		out._long = 9
		out.width = 0.33
		return out
	# Hands move slowly here and with a purpose: long ribbons show the way
	# they have come.
	out._long = Bodies.MOST
	out.full_at = 1.7
	out.width = (0.24 if out._trade == &"air" else 0.13) * out._big
	return out


## The scene that brought it has ended.
func leave() -> void:
	if _over < 0:
		_over = Stepped.tick()


func _is_over() -> bool:
	return Stepped.tick() >= _ends


func burns(which: int) -> float:
	var now: int = Stepped.tick()
	var alive: float = clampf((now - _began + 2.0) / CATCHES, 0.0, 1.0) * clampf((_ends - now) / DIES, 0.0, 1.0)
	if bones[which] in [&"foot_l", &"foot_r"]:
		return super.burns(which) * alive * _big
	# By the face it burns small.
	var out: float = smoothstep(TUCKED.x, TUCKED.y, _paths[which][-1].distance_to(rig.point(&"chest")))
	return lerpf(PILOT, 0.85, out) * alive * _big


func _goes_far(path: PackedVector3Array) -> bool:
	var long: float = 0.0
	for i: int in range(1, path.size()):
		long += path[i].distance_to(path[i - 1])
	return long >= 0.25


## Water that a hand has let go of falls, so a hand that comes to rest still
## has some running off it. Wind only spreads.
func _ribbon(mi: MeshInstance3D, path: PackedVector3Array) -> void:
	if _trade == &"water":
		path = path.duplicate()
		var n: int = path.size()
		for i: int in n:
			var ago: float = (n - 1 - i) * Sim.DT
			path[i].y = maxf(path[i].y - 0.5 * FALLS * ago * ago, rig.fighter.pos.y + 0.04)
	super(mi, path)
