class_name FxDust
extends DrawnFx
## A puff of dust kicked off the floor: a few lumpy clouds that step outward
## and up, redrawn each drawing so they boil like drawn smoke, then thin out.

var size: float = 1.0
var seed_value: int = 0
var _puffs: Array[MeshInstance3D] = []
var _dirs: Array[Vector3] = []


static func make(puff_size: float, seed_number: int) -> FxDust:
	var d := FxDust.new()
	d.size = puff_size
	d.seed_value = seed_number
	return d


func _build() -> void:
	drawings = 5
	# A bigger stamp throws more puffs further, not bigger ones: dust that
	# stands taller than a knee hides the fighter who raised it.
	var count: int = clampi(roundi(4.0 * size), 4, 11)
	for i: int in count:
		var a: float = TAU * (i + rnd(seed_value, i)) / count
		_dirs.append(Vector3(cos(a), 0.0, sin(a)))
		var shade: MeshInstance3D = flat(null, EarthFx.DUST_SHADE)
		var puff: MeshInstance3D = flat(null, EarthFx.DUST)
		for mi: MeshInstance3D in [shade, puff]:
			var m: StandardMaterial3D = mi.material_override
			m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			m.billboard_keep_scale = true
		_puffs.append(shade)
		_puffs.append(puff)


func _draw_age(age: int) -> void:
	var out: float = [0.25, 0.55, 0.78, 0.92, 1.0][age] * size
	var puff_size: float = clampf(size, 0.5, 1.1)
	var scale_now: float = [0.7, 1.0, 0.95, 0.7, 0.4][age] * puff_size
	for i: int in _dirs.size():
		var far: float = 0.75 + 0.5 * rnd(seed_value + i, 21)
		var at: Vector3 = _dirs[i] * out * 0.8 * far + Vector3(0, 0.12 * puff_size + [0.0, 0.06, 0.12, 0.19, 0.25][age] * puff_size, 0)
		for k: int in 2:
			var mi: MeshInstance3D = _puffs[i * 2 + k]
			mi.mesh = FxShapes.puff(seed_value + i * 13 + age * 101, 5, 0.34)
			mi.position = at + Vector3(0, -0.035 if k == 0 else 0.0, 0) + _dirs[i] * (0.03 if k == 0 else 0.0)
			mi.scale = Vector3.ONE * scale_now * (1.08 if k == 0 else 1.0)
