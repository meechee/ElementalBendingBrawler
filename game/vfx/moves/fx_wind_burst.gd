class_name FxWindBurst
extends DrawnFx
## Air let go all at once: crescents that open as they leave, one after
## another along `way`. A blow landing, a shot shown past, a body gone from
## where it was.

const OUT: Array[float] = [0.15, 0.60, 0.88, 1.0]
const OPEN: Array[float] = [0.35, 0.75, 1.0, 1.1]
const WEAR: Array[float] = [0.0, 0.05, 0.40, 0.82]

var way := Vector3.FORWARD
var count: int = 3
var size: float = 1.0
var seed_value: int = 0
var _bows: Array[MeshInstance3D] = []


static func make(towards: Vector3, bows: int, big: float, any_seed: int) -> FxWindBurst:
	var b := FxWindBurst.new()
	b.way = towards.normalized() if towards.length_squared() > 0.0001 else Vector3.FORWARD
	b.count = bows
	b.size = big
	b.seed_value = any_seed
	return b


func _build() -> void:
	drawings = OUT.size()
	for i: int in count:
		var mi: MeshInstance3D = WindFx.body(seed_value + i * 7, 9.0, 0.18, 3.0)
		add_child(mi)
		_bows.append(mi)
	basis = Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT)


func _draw_age(age: float) -> void:
	for i: int in count:
		var late: float = maxf(age - 0.35 * i, 0.0)
		var share: float = 1.0 - float(i) / count
		var roll: float = (rnd(seed_value, i) - 0.5) * 1.0 + (0.5 if i % 2 == 0 else -0.5)
		_bows[i].rotation = Vector3(0, (rnd(seed_value, i + 9) - 0.5) * 0.5, roll)
		_bows[i].position = Vector3(0, 0, -size * (0.25 + 1.15 * share * Stepped.along(OUT, late)))
		WindFx.crescent(_bows[i], size * (0.55 + 0.75 * share) * Stepped.along(OPEN, late), size * 0.30, size * 0.16, 11, 0.5)
		WindFx.wear(_bows[i], Stepped.along(WEAR, late))
