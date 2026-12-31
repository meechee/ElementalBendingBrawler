class_name FxPalmBurst
extends DrawnFx
## Where a palm or a bridge hand meets stone: a hard flat flash and a fan of
## straight grit lines thrown forward. Two drawings.

var element: ElementDef
var seed_value: int = 0
var _flash: MeshInstance3D
var _lines: Array[MeshInstance3D] = []


static func make(def: ElementDef, seed_number: int) -> FxPalmBurst:
	var b := FxPalmBurst.new()
	b.element = def
	b.seed_value = seed_number
	return b


func _build() -> void:
	drawings = 3
	var accent: Color = element.accent if element != null else Color.WHITE
	_flash = flat(Shapes.star(6, 0.12, 0.34), Color.WHITE, Vector3(0, 0, -0.12), true)
	var m: StandardMaterial3D = _flash.material_override
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	for i: int in 7:
		var line: MeshInstance3D = flat(FxShapes.streak(0.5 + 0.5 * rnd(seed_value, i), 0.05), accent if i % 2 == 0 else EarthFx.DUST)
		line.position = Vector3(0, 0, -0.15)
		line.rotation = Vector3((rnd(seed_value, i + 9) - 0.5) * 1.1, (rnd(seed_value, i + 19) - 0.5) * 1.3, rnd(seed_value, i + 29) * TAU)
		_lines.append(line)


func _draw_age(age: int) -> void:
	_flash.visible = age < 2
	_flash.scale = Vector3.ONE * ([1.0, 1.5, 1.0][age])
	(_flash.material_override as StandardMaterial3D).albedo_color = [Color.WHITE, element.accent if element != null else Color.WHITE, Color.WHITE][age]
	for line: MeshInstance3D in _lines:
		line.scale = Vector3.ONE * ([0.6, 1.2, 1.5][age])
		line.visible = age > 0 or true
