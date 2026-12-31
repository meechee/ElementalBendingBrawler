class_name StoneWear
extends Node
## Wears a raised stone down in its own drawing. It listens to the cover the
## stone stands for: when half its strength is gone, the stone jolts, cracks
## open across it over three drawings, and it sheds chips and dust.

const OPEN: Array[float] = [0.55, 1.0, 0.86]
const JOLT: Array[float] = [0.0, 0.035, -0.022, 0.0]

var _stone: Node3D
var _body: Node3D
var _size: float = 0.6
var _def: ElementDef
var _since: int = -1
var _shown: float = -1.0


## Start watching, if `stone` is the drawing of a piece of cover. A thrown
## stone is not, and needs none of this.
static func watch(stone: Node3D, body: Node3D, size: float, def: ElementDef) -> void:
	var cover := stone.get_parent() as Cover
	if cover == null:
		return
	var w := StoneWear.new()
	w._stone = stone
	w._body = body
	w._size = size
	w._def = def
	stone.add_child(w)
	cover.state_changed.connect(w._on_state)
	if cover.state == Cover.State.CRACKED:
		EarthFx.crack(body, OPEN[-1])


func _on_state(state: Cover.State) -> void:
	if state == Cover.State.WHOLE:
		EarthFx.crack(_body, 0.0)
	if state != Cover.State.CRACKED:
		return
	_since = Stepped.tick()
	var seed_value: int = int(_stone.global_position.x * 97.0 + _stone.global_position.z * 53.0) if _stone.is_inside_tree() else 0
	var shed: Node3D = EarthFx.chips(5, _size * 1.15, 0.07, seed_value, EarthFx.floor_under(_stone))
	_stone.add_child(shed)
	_stone.add_child(FxDust.make(0.7, seed_value + 1))
	_shown = -1.0
	_step(0)


func _process(_delta: float) -> void:
	if _since >= 0:
		_step(Stepped.age(_since))


func _step(age: float) -> void:
	if age != _shown:
		_shown = age
		EarthFx.crack(_body, Stepped.along(OPEN, age))
	# The cracks are painted and come in pictures. The stone itself rocks.
	var rocks: float = maxf(Stepped.flow(_since), 0.0) * 2.0
	_body.rotation.x = Stepped.curve(JOLT, rocks)
	if age >= OPEN.size() - 1 and rocks >= JOLT.size() - 1:
		_since = -1
