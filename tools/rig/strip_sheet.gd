extends SubViewport
## A row of drawings of the same place at different moments, over a floor
## with a line every half metre and a stronger one every metre. For tools:
## preload it, add it, look() and shoot() once a drawing, then finish().

const FLOOR: String = "
shader_type spatial;
render_mode unshaded, shadows_disabled;
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 g = abs(fract(at.xz * 2.0 + 0.5) - 0.5) / max(fwidth(at.xz * 2.0), vec2(0.0001));
	float whole = 1.0 - step(0.02, min(abs(fract(at.x + 0.5) - 0.5), abs(fract(at.z + 0.5) - 0.5)));
	float line = 1.0 - smoothstep(0.6, 1.6, min(g.x, g.y));
	ALBEDO = mix(vec3(0.63, 0.55, 0.42), vec3(0.42, 0.35, 0.26), line * mix(0.45, 1.0, whole));
}"

var cam := Camera3D.new()
var _ground := MeshInstance3D.new()
var _label := Label.new()
var _shots: Array[Image] = []


## `cell` is the size of one drawing and `metres` the height it covers.
## `black` is for bare outlines: no floor, on white.
func open(world: World3D, cell: Vector2i, metres: float, black: bool = false) -> void:
	size = cell
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world_3d = world
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	_ground.mesh = plane
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = FLOOR
	_ground.material_override = paint
	_ground.position.y = -0.004
	_ground.visible = not black
	add_child(_ground)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = metres
	cam.environment = Environment.new()
	cam.environment.background_mode = Environment.BG_COLOR
	cam.environment.background_color = Color.WHITE if black else Color("cfc9bb")
	add_child(cam)
	cam.current = true
	var layer := CanvasLayer.new()
	_label.add_theme_color_override(&"font_color", Color.BLACK)
	_label.add_theme_font_size_override(&"font_size", 20)
	_label.position = Vector2(6, 2)
	layer.add_child(_label)
	add_child(layer)


## Look at `middle` from `yaw` degrees round someone who faces `ahead`: 0 is
## face on, 90 their left side.
func look(middle: Vector3, ahead: Vector3, yaw: float, tilt: float) -> void:
	var way: Vector3 = ahead.rotated(Vector3.UP, deg_to_rad(-yaw))
	way = way.rotated(way.cross(Vector3.UP), deg_to_rad(tilt))
	cam.look_at_from_position(middle + way * 9.0, middle)


func shoot(words: String) -> void:
	_label.text = words
	await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	# The first drawing waits for the shaders to be ready.
	for k: int in (4 if _shots.is_empty() else 1):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var shot: Image = get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	_shots.append(shot)
	# Nothing is drawn while the tool plays on to the next one. This relies
	# on --fixed-fps.
	RenderingServer.render_loop_enabled = false


func finish(path: String, across: int) -> void:
	var cols: int = mini(across, _shots.size())
	var sheet := Image.create_empty(size.x * cols, size.y * ceili(_shots.size() / float(cols)), false, Image.FORMAT_RGB8)
	for i: int in _shots.size():
		sheet.blit_rect(_shots[i], Rect2i(Vector2i.ZERO, size), Vector2i(i % cols, i / cols) * size)
	sheet.save_png(path)
	RenderingServer.render_loop_enabled = true
