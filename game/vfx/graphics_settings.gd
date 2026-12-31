class_name GraphicsSettings
extends RefCounted
## Picks, applies and remembers the graphics tier. The four presets live in
## game/vfx/tiers/. Later threads add effects against GraphicsSettings.current
## rather than inventing their own quality switches.

const TIER_DIR: String = "res://game/vfx/tiers"
## Suns that have been set up, so a change of tier in the middle of a match
## reaches them.
const SUNS: StringName = &"tier_suns"
const ORDER: Array[StringName] = [&"ultra", &"high", &"medium", &"low"]

## Where the choice is kept. A variable so tests can use a scratch file.
static var save_path: String = "user://settings.cfg"
static var current: GraphicsTier
static var _tiers: Dictionary[StringName, GraphicsTier] = {}


static func tiers() -> Array[GraphicsTier]:
	_ensure()
	var out: Array[GraphicsTier] = []
	for id: StringName in ORDER:
		if _tiers.has(id):
			out.append(_tiers[id])
	return out


static func tier(id: StringName) -> GraphicsTier:
	_ensure()
	return _tiers.get(id)


## The saved choice, or a default: Medium on a Mac, High elsewhere.
static func load_choice() -> GraphicsTier:
	_ensure()
	var cfg := ConfigFile.new()
	var id: StringName = &"medium" if OS.get_name() == "macOS" else &"high"
	if cfg.load(save_path) == OK:
		id = StringName(str(cfg.get_value("graphics", "tier", id)))
	return _tiers.get(id, _tiers.get(&"medium"))


static func save_choice(t: GraphicsTier) -> void:
	var cfg := ConfigFile.new()
	cfg.load(save_path)
	cfg.set_value("graphics", "tier", String(t.id))
	cfg.save(save_path)


## Apply renderer-wide settings. Scene-specific parts (the sun's cascades,
## which lights cast shadows) are applied by the scene from `current`.
static func apply(t: GraphicsTier, viewport: Viewport) -> void:
	current = t
	if viewport == null or t == null:
		return
	var samples: Dictionary[int, Viewport.MSAA] = {
		0: Viewport.MSAA_DISABLED, 2: Viewport.MSAA_2X, 4: Viewport.MSAA_4X, 8: Viewport.MSAA_8X,
	}
	viewport.msaa_3d = samples.get(t.msaa, Viewport.MSAA_2X)
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if t.fxaa else Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.scaling_3d_scale = t.render_scale
	RenderingServer.directional_shadow_atlas_set_size(t.shadow_size, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(
		clampi(t.shadow_filter, 1, 5) as RenderingServer.ShadowQuality)
	Engine.max_fps = t.max_fps


## Set up a sun for the current tier. `reach` is how far the scene's camera
## can ever see lit ground, in metres; the tier's own distance is the cap.
static func apply_to_sun(sun: DirectionalLight3D, reach: float = 0.0) -> void:
	if current == null or sun == null:
		return
	sun.add_to_group(SUNS)
	sun.set_meta(&"reach", reach)
	match current.shadow_splits:
		1:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		2:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		_:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = current.shadow_distance if reach <= 0.0 \
		else minf(current.shadow_distance, reach)
	sun.directional_shadow_blend_splits = current.shadow_blend


static func _ensure() -> void:
	if not _tiers.is_empty():
		return
	for file: String in ResourceLoader.list_directory(TIER_DIR):
		if file.ends_with(".tres"):
			var t: GraphicsTier = load(TIER_DIR + "/" + file) as GraphicsTier
			if t != null:
				_tiers[t.id] = t
	if current == null:
		current = _tiers.get(&"medium")
