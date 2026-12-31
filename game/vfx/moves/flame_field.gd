class_name FlameField
extends MeshInstance3D
## All the fire one fighter has in the air, as one drawing. Effects let licks
## go into it with lick(); each flies on, is slowed by the air, climbs, burns
## out and is eaten away, and where licks meet they are one flame with one
## outline. It moves on every frame, bodies' time (see Stepped.part()).
##
## Everything here is in the world, not in the space of whoever threw it.

const MOST: int = 64
## How fast the air stops a lick (a second), and how hot air climbs, m/s2.
const DRAG: float = 5.0
const CLIMB: float = 3.0
const TURN: float = 1.0 / Sim.TICK_RATE

class Lick:
	var born: float
	var from: Vector3
	var speed: Vector3
	var lasts: float
	var size: float
	var hot: float
	var long: float
	var drag: float
	var climb: float
	var own: float
	## How far its point leans to a side, -1 to 1.
	var bend: float

## The fighter whose face it never covers, or null.
var owner_fighter: Fighter
## Frees itself once nothing burns any more.
var once: bool = false
var _licks: Array[Lick] = []
var _count: int = 0
var _paint: ShaderMaterial
var _seen: bool = false
var _held := Vector4.ZERO
var _held_way := Vector3.ZERO
var _held_hot: float = 0.0

static var _box: BoxMesh


## The fire of `who`, made the first time it is asked for.
static func of(who: Fighter, root: Node = null) -> FlameField:
	if who.has_meta(&"flame_field"):
		var had: Variant = who.get_meta(&"flame_field")
		if is_instance_valid(had) and not (had as Node).is_queued_for_deletion():
			return had
	var f := FlameField.new()
	f.owner_fighter = who
	who.set_meta(&"flame_field", f)
	var under: Node = root if root != null else MoveFx.root_near(who)
	(under if under != null else who).add_child(f)
	return f


## The fire an effect feeds: its fighter's, or one of its own when it is shown
## without a fight round it.
static func fed_by(effect: Node3D, who: Fighter) -> FlameField:
	if who != null and is_instance_valid(who):
		return of(who)
	for child: Node in effect.get_children():
		if child is FlameField:
			return child
	var f := FlameField.new()
	effect.add_child(f)
	return f


func _init() -> void:
	if _box == null:
		_box = BoxMesh.new()
		_box.size = Vector3.ONE
	mesh = _box
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_paint = ShaderMaterial.new()
	_paint.shader = preload("res://game/vfx/paint/flame_field.gdshader")
	_paint.set_shader_parameter(&"main_color", FireFx.MAIN)
	_paint.set_shader_parameter(&"dark_color", FireFx.DARK)
	_paint.set_shader_parameter(&"core_color", FireFx.CORE)
	_paint.set_shader_parameter(&"hot_color", FireFx.HOT)
	material_override = _paint
	visible = false


## This moment in ticks, between two of them too.
static func now() -> float:
	return Stepped.moment()


## Let one lick go from `from` at `speed` metres a second. `size` is how thick
## it gets, `lasts` seconds, `hot` 0 a red scrap to 1 white at the heart,
## `long` how far its point runs ahead of it (below 0: trails behind).
func lick(from: Vector3, speed: Vector3, size: float, lasts: float, hot: float = 0.7, long: float = 1.0,
		drag: float = DRAG, climb: float = CLIMB, late: float = 0.0) -> void:
	var l := Lick.new()
	l.born = float(Stepped.tick()) + late * Sim.TICK_RATE - 1.0
	l.from = from
	l.speed = speed
	l.size = size
	l.lasts = lasts
	l.hot = hot
	l.long = long
	l.drag = drag
	l.climb = climb
	_count += 1
	l.own = DrawnFx.rnd(_count, 5)
	l.bend = (DrawnFx.rnd(_count, 9) - 0.5) * 2.0
	if _licks.size() >= MOST - 1:
		_licks.pop_front()
	_licks.append(l)


## A flame that is always here, now: the head of something that flies.
func hold(at: Vector3, way: Vector3, size: float, hot: float) -> void:
	_held = Vector4(at.x, at.y, at.z, size * 0.5)
	_held_way = way
	_held_hot = hot


func let_go() -> void:
	_held = Vector4.ZERO
	# Let go before it was ever drawn: it still has to end.
	_seen = true


func _process(_delta: float) -> void:
	draw_now()


func draw_now() -> void:
	var t: float = now()
	var feet := PackedVector4Array()
	var tips := PackedVector4Array()
	var marks := PackedVector4Array()
	var box := AABB()
	for i: int in range(_licks.size() - 1, -1, -1):
		var l: Lick = _licks[i]
		var age: float = (t - l.born) * TURN
		if age >= l.lasts or t < l.born - 120.0:
			_licks.remove_at(i)
			continue
		if age < 0.0:
			continue
		var u: float = age / l.lasts
		var slows: float = exp(-l.drag * age)
		var at: Vector3 = l.from + l.speed * (1.0 - slows) / l.drag + Vector3.UP * l.climb * age * age * 0.5
		var going: Vector3 = l.speed * slows + Vector3.UP * (l.climb * age + 0.8)
		# It is at its full size at once, swells a little, and is eaten rather
		# than shrunk.
		var r: float = l.size * 0.5 * lerpf(0.45, 1.0, minf(age / 0.07, 1.0)) * (1.0 + 0.40 * u) * (1.0 - 0.80 * u * u)
		var run: Vector3 = going.normalized() * r * (2.2 + minf(going.length() * 0.16, 2.6)) * (1.0 + 1.1 * u * u) * l.long
		var tip: Vector3 = at + run
		feet.append(Vector4(at.x, at.y, at.z, r))
		tips.append(Vector4(tip.x, tip.y, tip.z, clampf(l.hot * (1.15 - 0.62 * u), 0.0, 1.2)))
		marks.append(Vector4(l.bend * r * (1.5 + 2.4 * u), smoothstep(0.28, 0.95, u), l.own, 0.0))
		var own := AABB(at, Vector3.ZERO).expand(tip).grow(r * 2.4)
		box = own if feet.size() == 1 else box.merge(own)
	if _held.w > 0.0:
		var at := Vector3(_held.x, _held.y, _held.z)
		var tip: Vector3 = at - _held_way * _held.w * 4.5
		feet.append(_held)
		tips.append(Vector4(tip.x, tip.y, tip.z, _held_hot))
		marks.append(Vector4(0, 0, 0.3, 0))
		var own := AABB(at, Vector3.ZERO).expand(tip).grow(_held.w * 2.4)
		box = own if feet.size() == 1 else box.merge(own)
	visible = not feet.is_empty()
	if not visible:
		if once and _licks.is_empty() and _seen:
			queue_free()
		return
	_seen = true
	global_transform = Transform3D(Basis.from_scale(box.size), box.get_center())
	_paint.set_shader_parameter(&"count", feet.size())
	feet.resize(MOST)
	tips.resize(MOST)
	marks.resize(MOST)
	_paint.set_shader_parameter(&"feet", feet)
	_paint.set_shader_parameter(&"tips", tips)
	_paint.set_shader_parameter(&"marks", marks)
	_paint.set_shader_parameter(&"clock", fposmod(t * TURN, 1000.0))
	var face := Vector4.ZERO
	if is_instance_valid(owner_fighter):
		var rig: FighterRig = MoveFx.rig_of(owner_fighter)
		if rig != null and rig.is_inside_tree():
			var h: Vector3 = rig.point(&"head")
			face = Vector4(h.x, h.y + 0.06, h.z, 0.22)
	_paint.set_shader_parameter(&"head", face)
