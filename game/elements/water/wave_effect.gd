extends Node3D
## Sluice Gate: a waist-high swell rolling across the floor, with a pale lip.
## It is the body of the projectile, so it is centred at chest height and
## drawn downwards from there.

var _body: MeshInstance3D
var _lip: MeshInstance3D
var _radius: float = 1.0


func setup(def: ElementDef, data: MoveData) -> void:
	_radius = data.radius * 1.25
	_body = _part(def.main)
	_lip = _part(def.accent)
	var foam := MeshInstance3D.new()
	foam.mesh = Shapes.crescent(_radius * 1.05, 0.34, 150.0)
	foam.material_override = Toon.flat(Color(def.accent, 0.85))
	foam.position = Vector3(0, -Fighter.CHEST + 0.04, _radius * 0.9)
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(foam)
	_draw(0)


func _part(colour: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.material_override = Toon.flat(colour)
	mi.position = Vector3(0, -Fighter.CHEST, _radius * 0.9)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _process(_delta: float) -> void:
	_draw(Stepped.drawing())


func _draw(d: int) -> void:
	var swell: float = 1.0 + 0.08 * float(d % 2)
	_body.mesh = Shapes.arc_wall(_radius, 0.95 * swell, 150.0, 0.0)
	# The lip sits just in front and a little taller, scalloped, so the crest
	# reads as rounded beads of foam.
	_lip.mesh = Shapes.arc_wall(_radius * 1.03, 1.08 * swell, 150.0, 0.16 + 0.05 * float(d % 2))
	_lip.position.y = -Fighter.CHEST + 0.02
	_body.position.y = -Fighter.CHEST
	_lip.scale = Vector3(1, 1, 1)
	_body.scale = Vector3(0.985, 0.9, 0.985)
