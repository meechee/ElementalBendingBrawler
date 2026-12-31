class_name FxCurrent
extends DrawnFx
## Turn the Current: what came in goes round. A ribbon swings about the
## Tidewright from where the blow arrived and leaves the way it was sent.

const POINTS: int = 20

var side: float = 1.0
var _ribbon: MeshInstance3D
var _strand: MeshInstance3D


static func make(turned_to: float) -> FxCurrent:
	var c := FxCurrent.new()
	c.side = turned_to
	return c


func _build() -> void:
	drawings = 5
	_ribbon = WaterFx.body(6, 10.0)
	add_child(_ribbon)
	_strand = WaterFx.body(9, 12.0)
	add_child(_strand)


func _draw_age(age: float) -> void:
	var head: float = Stepped.along([120.0, 250.0, 335.0, 375.0, 390.0], age)
	var tail: float = Stepped.along([0.0, 20.0, 120.0, 250.0, 330.0], age)
	_round(_ribbon, head, tail, 1.02, 0.34, age, 0.0)
	_round(_strand, head + 14.0, tail + 30.0, 1.22, 0.13, age, 0.22)
	for mi: MeshInstance3D in [_ribbon, _strand]:
		WaterFx.wear(mi, clampf((age - 2.2) * 0.42, 0.0, 1.0))


func _round(mi: MeshInstance3D, head: float, tail: float, far: float, thick: float, age: float, lift: float) -> void:
	var line := PackedVector3Array()
	for i: int in POINTS:
		var u: float = float(i) / (POINTS - 1)
		var a: float = deg_to_rad(lerpf(head, tail, u)) * side
		# From in front, round the back and out in front again.
		line.append(Vector3(sin(a) * far, 1.02 + lift + 0.30 * sin(a * 0.5 + 0.6) - 0.05 * age, -cos(a) * far * (1.0 + 0.5 * maxf(0.0, (head - 330.0) / 60.0) * (1.0 - u))))
	Bodies.along(mi, line, WaterFx.ribbon_radii(POINTS, thick, 0.35), WaterFx.tip_foam(POINTS), 0.75, Vector3.UP)
