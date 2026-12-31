class_name Mannequin
extends FighterVisual
## Placeholder fighter made of capsules and spheres, about 6.5 heads tall
## with slightly large hands and feet. It exists so the foundation can show
## posing "on twos", hit flashes and readable silhouettes before any real
## character art. Every pose below is a held drawing: no blending.

const KEY_LIGHT := Vector3(0.45, 0.8, 0.4)
## Every pose family this rig can draw. A move whose `pose` is not listed
## here would show the idle stance, so a test checks the data against it.
const POSES: Array[StringName] = [
	&"idle", &"walk", &"guard", &"hitstun", &"ko", &"strike", &"punch", &"heavy",
	&"stomp", &"send", &"flick", &"sweep", &"dash", &"kick",
]

var _hips: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _materials: Array[ShaderMaterial] = []
var _last_drawing: int = -1
var _last_key: StringName = &""
var _walk_frame: int = 0


func bind(target: Fighter) -> void:
	super(target)
	_build()


func _build() -> void:
	var look: LookRecord = fighter.look
	var skin: Color = LookPalette.skin(look)
	var top: Color = LookPalette.cloth_a(look)
	var bottom: Color = LookPalette.cloth_b(look)
	var hair: Color = LookPalette.hair(look)
	var trade: Color = fighter.element.main if fighter.element != null else Color.GRAY
	var trade_shadow: Color = fighter.element.shadow if fighter.element != null else Color.DIM_GRAY
	var width: float = [0.9, 1.0, 1.12, 1.22][look.get_part(&"build") % 4]
	scale = Vector3.ONE * [0.96, 1.0, 1.04][look.get_part(&"height") % 3]

	_hips = Node3D.new()
	_hips.name = "Hips"
	_hips.position.y = 0.92
	add_child(_hips)
	_capsule(_hips, 0.2 * width, 0.62, Vector3(0, 0.3, 0), top)
	var sash := CylinderMesh.new()
	sash.top_radius = 0.215 * width
	sash.bottom_radius = 0.215 * width
	sash.height = 0.12
	sash.radial_segments = 12
	_part(_hips, sash, Vector3(0, 0.03, 0), trade, trade_shadow, Toon.LINE_FINE)
	var head := SphereMesh.new()
	head.radius = 0.17
	head.height = 0.36
	head.radial_segments = 16
	head.rings = 8
	_part(_hips, head, Vector3(0, 0.82, 0), skin)
	_build_hair(look.get_part(&"hair") % 3, hair)

	_arm_l = _limb(Vector3(-0.27 * width, 0.55, 0), 0.07, 0.56, top, skin, false)
	_arm_r = _limb(Vector3(0.27 * width, 0.55, 0), 0.07, 0.56, top, skin, false)
	_leg_l = _limb(Vector3(-0.11 * width, 0.0, 0), 0.09, 0.88, bottom, bottom.darkened(0.35), true)
	_leg_r = _limb(Vector3(0.11 * width, 0.0, 0), 0.09, 0.88, bottom, bottom.darkened(0.35), true)
	# Trade-coloured wrist wraps: the element reads whatever the outfit is.
	for arm: Node3D in [_arm_l, _arm_r]:
		var wrap := CylinderMesh.new()
		wrap.top_radius = 0.082
		wrap.bottom_radius = 0.082
		wrap.height = 0.12
		wrap.radial_segments = 10
		_part(arm, wrap, Vector3(0, -0.46, 0), trade, trade_shadow, Toon.LINE_FINE)


func _build_hair(style: int, colour: Color) -> void:
	var cap := SphereMesh.new()
	cap.radius = 0.185
	cap.height = 0.3
	cap.radial_segments = 14
	cap.rings = 6
	_part(_hips, cap, Vector3(0, 0.9, 0.03), colour, Color(0, 0, 0, 0), Toon.LINE_FINE)
	if style == 1:
		var knot := SphereMesh.new()
		knot.radius = 0.08
		knot.height = 0.16
		knot.radial_segments = 10
		knot.rings = 5
		_part(_hips, knot, Vector3(0, 1.07, 0.02), colour, Color(0, 0, 0, 0), Toon.LINE_FINE)
	elif style == 2:
		var tail := CapsuleMesh.new()
		tail.radius = 0.06
		tail.height = 0.4
		tail.radial_segments = 10
		_part(_hips, tail, Vector3(0, 0.7, 0.2), colour, Color(0, 0, 0, 0), Toon.LINE_FINE)


func _limb(at: Vector3, radius: float, length: float, colour: Color, end_colour: Color,
		is_leg: bool) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = at
	_hips.add_child(pivot)
	_capsule(pivot, radius, length, Vector3(0, -length * 0.5 + radius, 0), colour)
	if is_leg:
		var foot := CapsuleMesh.new()
		foot.radius = 0.075
		foot.height = 0.3
		foot.radial_segments = 10
		var node: MeshInstance3D = _part(pivot, foot, Vector3(0, -length + 0.05, -0.07), end_colour)
		node.rotation.x = PI * 0.5
	else:
		var hand := SphereMesh.new()
		hand.radius = 0.088
		hand.height = 0.176
		hand.radial_segments = 10
		hand.rings = 5
		_part(pivot, hand, Vector3(0, -length + 0.02, 0), end_colour, Color(0, 0, 0, 0), Toon.LINE_FINE)
	return pivot


func _capsule(parent: Node3D, radius: float, height: float, at: Vector3, colour: Color) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 14
	mesh.rings = 5
	return _part(parent, mesh, at, colour)


func _part(parent: Node3D, mesh: Mesh, at: Vector3, colour: Color,
		shadow: Color = Color(0, 0, 0, 0), line_px: float = Toon.LINE_SILHOUETTE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	var mat: ShaderMaterial = Toon.material(colour, shadow, line_px)
	mat.set_shader_parameter(&"key_dir", KEY_LIGHT.normalized())
	mat.set_shader_parameter(&"rim_width", 0.28)
	mat.set_shader_parameter(&"rim_color", colour.lightened(0.5))
	mi.material_override = mat
	_materials.append(mat)
	parent.add_child(mi)
	return mi


func _process(_delta: float) -> void:
	if fighter == null or _hips == null:
		return
	_update_light_and_flash()
	var key: StringName = StringName("%s/%d" % [pose_family(), pose_phase()])
	var drawing: int = Stepped.drawing()
	# A new pose shows at once so hits land on a new drawing; otherwise the
	# current drawing is held until the 12-a-second clock moves on.
	if key == _last_key and drawing == _last_drawing:
		return
	if drawing != _last_drawing:
		_walk_frame += 1
	_last_key = key
	_last_drawing = drawing
	_apply_pose(pose_family(), pose_phase(), _walk_frame)


func _update_light_and_flash() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var key: Vector3 = KEY_LIGHT.normalized()
	if cam != null:
		var b: Basis = cam.global_transform.basis
		key = (b.x * 0.45 + Vector3.UP * 0.75 + b.z * 0.5).normalized()
	var flash: float = 0.0
	var flash_colour := Color.WHITE
	if fighter.world != null and fighter.world.tick - fighter.last_hit_tick <= 3 and fighter.hit_pause > 0:
		flash = 1.0
		var def: ElementDef = ElementRegistry.get_element(fighter.last_hit_element)
		if def != null:
			flash_colour = def.accent
	for m: ShaderMaterial in _materials:
		m.set_shader_parameter(&"key_dir", key)
		m.set_shader_parameter(&"flash", flash)
		m.set_shader_parameter(&"flash_color", flash_colour)


func _apply_pose(family: StringName, phase: int, frame: int) -> void:
	var hips_y: float = 0.92
	var lean: float = 0.0
	var twist: float = 0.0
	var al := Vector3(8, 0, -7)
	var ar := Vector3(8, 0, 7)
	var ll: float = 0.0
	var lr: float = 0.0
	var lie: float = 0.0
	match family:
		&"idle":
			hips_y = 0.92 - 0.015 * float(frame / 3 % 2)
			al = Vector3(18, 0, -12)
			ar = Vector3(30, 0, 10)
			ll = 8.0
			lr = -10.0
			twist = 12.0
		&"walk":
			var steps: Array[float] = [38.0, 8.0, -38.0, -8.0]
			var s: float = steps[frame % 4]
			ll = s
			lr = -s
			al = Vector3(-s * 0.9, 0, -8)
			ar = Vector3(s * 0.9, 0, 8)
			lean = 10.0
			hips_y = 0.9 + (0.04 if frame % 2 == 1 else 0.0)
		&"guard":
			hips_y = 0.84
			al = Vector3(125, 0, 18)
			ar = Vector3(125, 0, -18)
			ll = 18.0
			lr = -22.0
			lean = -4.0
		&"hitstun":
			lean = -24.0
			hips_y = 0.86
			al = Vector3(-30, 0, -55)
			ar = Vector3(40, 0, 60)
			ll = 25.0
			lr = -10.0
		&"ko":
			lie = -86.0
			hips_y = 0.2
			al = Vector3(0, 0, -70)
			ar = Vector3(0, 0, 60)
			ll = 12.0
			lr = -8.0
		&"strike", &"punch":
			var left: bool = family == &"punch" and (frame % 2 == 0)
			var lead := Vector3.ZERO
			var rear := Vector3(40, 0, 10)
			if phase == 0:
				lead = Vector3(-45, 0, 12)
				twist = 28.0
				hips_y = 0.86
			elif phase == 1:
				lead = Vector3(96, 0, -6)
				twist = -26.0
				lean = 14.0
				hips_y = 0.84
				ll = 30.0
				lr = -28.0
			else:
				lead = Vector3(60, 0, 4)
				twist = -10.0
				lean = 6.0
			if left:
				al = Vector3(lead.x, 0, -lead.z)
				ar = Vector3(rear.x, 0, rear.z)
				twist = -twist
			else:
				ar = lead
				al = Vector3(rear.x, 0, -rear.z)
		&"heavy":
			if phase == 0:
				hips_y = 0.7
				al = Vector3(-30, 0, -20)
				ar = Vector3(-30, 0, 20)
				ll = 35.0
				lr = -35.0
				lean = 18.0
			else:
				hips_y = 0.8 if phase == 1 else 0.86
				al = Vector3(140, 0, -10)
				ar = Vector3(140, 0, 10)
				ll = 30.0
				lr = -30.0
				lean = -8.0
		&"stomp":
			if phase == 0:
				# Knee lifts high.
				lr = 85.0
				al = Vector3(20, 0, -50)
				ar = Vector3(20, 0, 50)
				hips_y = 0.96
			else:
				# Heel is down, weight sunk into a wide stance.
				hips_y = 0.68 if phase == 1 else 0.76
				ll = 0.0
				lr = 0.0
				al = Vector3(60, 0, -40)
				ar = Vector3(60, 0, 40)
				lean = 6.0
		&"send":
			if phase == 0:
				ar = Vector3(-50, 0, 20)
				al = Vector3(70, 0, -10)
				twist = 35.0
				hips_y = 0.8
			else:
				ar = Vector3(98, 0, -4)
				al = Vector3(-20, 0, -25)
				twist = -30.0
				lean = 16.0
				hips_y = 0.76
				ll = 34.0
				lr = -34.0
		&"flick":
			hips_y = 0.86
			if phase == 0:
				al = Vector3(70, 0, 40)
				ar = Vector3(100, 0, -40)
				twist = 30.0
			else:
				var alt: bool = frame % 2 == 0
				al = Vector3(95 if alt else 40, 0, -10)
				ar = Vector3(40 if alt else 95, 0, 10)
				twist = -20.0 if alt else 20.0
				ll = 15.0
				lr = -15.0
		&"sweep":
			hips_y = 0.84
			if phase == 0:
				twist = 70.0
				ar = Vector3(60, 0, 70)
				al = Vector3(30, 0, -20)
			else:
				twist = -55.0
				ar = Vector3(92, 0, -50)
				al = Vector3(-20, 0, -40)
				lean = 8.0
				ll = 22.0
				lr = -22.0
		&"kick":
			if phase == 0:
				# Turn away and chamber the knee.
				twist = 80.0
				lr = 70.0
				hips_y = 0.88
				al = Vector3(40, 0, -30)
				ar = Vector3(-20, 0, 40)
			else:
				# Heel through a wide arc, body leaning away from the leg.
				twist = -70.0 if phase == 1 else -40.0
				lr = 96.0 if phase == 1 else 60.0
				ll = -12.0
				lean = -22.0
				hips_y = 0.9
				al = Vector3(-30, 0, -50)
				ar = Vector3(30, 0, 55)
		&"dash":
			lean = 36.0
			hips_y = 0.78
			al = Vector3(-55, 0, -14)
			ar = Vector3(-55, 0, 14)
			ll = 40.0
			lr = -45.0
	_hips.position.y = hips_y
	_hips.rotation_degrees = Vector3(-lean + lie, twist, 0)
	_arm_l.rotation_degrees = al
	_arm_r.rotation_degrees = ar
	_leg_l.rotation_degrees = Vector3(ll, 0, 0)
	_leg_r.rotation_degrees = Vector3(lr, 0, 0)
