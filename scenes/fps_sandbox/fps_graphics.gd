extends CenterContainer
## Match presentation. Keep authored map resources and the menu viewport unchanged.
## Mipmap bias per "Distant textures" choice (negative is sharper).
const MIPMAP_BIAS: Array[float] = [-0.4, 0.0, 0.5]
const SCALES: Array[float] = [1.0, 0.85, 0.75, 0.67, 0.5]
## Frames per second per "Frame limit" choice (0 = none); the first choice is VSync.
const LIMITS: Array[int] = [0, 0, 60, 120, 144, 240]
## Share of the shadow distance the near one of two shadow ranges covers.
const NEAR_SHADOWS: float = 0.22
const SHADOW_SIZES: Array[int] = [2048, 4096, 4096]
const SHADOW_FILTERS: Array[RenderingServer.ShadowQuality] = [RenderingServer.SHADOW_QUALITY_HARD,
	RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW]
var config_path := VideoSettings.FILE
## The options in use (kept by the list that shows them).
var options: Dictionary:
	get: return list.options
	set(value): list.options = value
var list: GraphicsOptions
var _env: Environment
var _ambient: Color
var _energy: float
var _ink: MeshInstance3D
var _hud: SandboxHud
var _menu: Control
var _viewport: Viewport
var _original: Array = []
## Whether the Display option put the window in fullscreen for this match.
var _forced_full: bool = false
var _sun: DirectionalLight3D
var _sun_mode: DirectionalLight3D.ShadowMode
var _sun_split: float = 0.1


func install(hud: SandboxHud, env: Environment, camera: Camera3D) -> void:
	name = "Graphics"
	_hud = hud
	_env = env
	_ambient = env.ambient_light_color
	_energy = env.ambient_light_energy
	_ink = camera.get_node("Ink") as MeshInstance3D
	_viewport = camera.get_viewport()
	_original = [_viewport.msaa_3d, _viewport.screen_space_aa, _viewport.use_taa, _viewport.texture_mipmap_bias,
		_viewport.anisotropic_filtering_level, camera.get_window().mode]
	_sun = hud.get_parent().get_node_or_null(^"Sun") as DirectionalLight3D
	if _sun != null:
		_sun_mode = _sun.directional_shadow_mode
		_sun_split = _sun.directional_shadow_split_1
	_menu = hud.pause_overlay.get_child(0) as Control
	hud.pause_overlay.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	var row := UIFactory.hbox(8)
	var column := hud.settings_button.get_parent()
	var index := hud.settings_button.get_index()
	column.add_child(row)
	column.move_child(row, index)
	hud.settings_button.reparent(row, false)
	hud.settings_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var button := UIFactory.button("Graphics")
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(button)
	button.pressed.connect(open)
	hud.pause_overlay.visibility_changed.connect(func() -> void:
		if not hud.pause_overlay.visible:
			close())
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"OverlayPanel"
	add_child(panel)
	var column_inside := UIFactory.vbox(10)
	column_inside.custom_minimum_size.x = 440
	panel.add_child(column_inside)
	column_inside.add_child(UIFactory.label("GRAPHICS", &"HeaderLabel"))
	list = GraphicsOptions.new(config_path)
	list.changed.connect(apply_options)
	column_inside.add_child(list)
	var actions := UIFactory.hbox(10)
	column_inside.add_child(actions)
	var reset := UIFactory.button("Restore defaults")
	reset.pressed.connect(list.reset)
	actions.add_child(reset)
	var done := UIFactory.button("Back", &"AccentButton")
	done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	done.pressed.connect(close)
	actions.add_child(done)
	apply_options()


func open() -> void:
	_menu.hide()
	show()
	list.quality.grab_focus()


func close() -> void:
	hide()
	_menu.show()
	if _hud.pause_overlay.visible:
		_hud.settings_button.grab_focus()


func apply_options() -> void:
	if DisplayServer.get_name() != "headless":
		var window := get_window()
		# Only the player's own choice changes the window; otherwise it stays as it was in the menus.
		if options.display == 1:
			_forced_full = true
			window.mode = Window.MODE_FULLSCREEN
		elif _forced_full:
			_forced_full = false
			window.mode = _original[5]
	_viewport.msaa_3d = Viewport.MSAA_4X if options.aa in [3, 5] else (Viewport.MSAA_2X if options.aa == 2 else Viewport.MSAA_DISABLED)
	# SMAA keeps texture detail that FXAA smears; FXAA and TAA stay available as soft options.
	_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if options.aa == 3 \
		else (Viewport.SCREEN_SPACE_AA_FXAA if options.aa == 1 else Viewport.SCREEN_SPACE_AA_DISABLED)
	_viewport.use_taa = options.aa == 4
	_viewport.scaling_3d_scale = SCALES[options.scale]
	_viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if options.scale > 0 else Viewport.SCALING_3D_MODE_BILINEAR
	_pace(options.limit)
	_set_shadows(options.sun)
	_viewport.texture_mipmap_bias = MIPMAP_BIAS[options.distance]
	_viewport.anisotropic_filtering_level = Viewport.ANISOTROPY_16X
	_ink.visible = options.ink != 0
	var ink_material := _ink.mesh.material as ShaderMaterial
	ink_material.set_shader_parameter("fade_distance", options.ink in [1, 3])
	ink_material.set_shader_parameter("fine_ink", options.ink == 3)
	fill_shadows(_env, options.shadow, options.exposure, _ambient, _energy)
	_env.ssao_enabled = options.ao > 0
	_env.ssao_intensity = 2.2 if options.ao == 2 else 1.1
	_env.ssao_power = 1.6 if options.ao == 2 else 1.15
	_env.sdfgi_enabled = options.bounce == 1
	_hud.get_parent().set_meta(&"player_contrast", options.players)
	for rig: Node in get_tree().get_nodes_in_group(&"fps_character_rigs"):
		if _hud.get_parent().is_ancestor_of(rig):
			rig.call("apply_contrast", options.players)


static func _pace(limit: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Engine.max_fps = LIMITS[limit]
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if limit == 0 else DisplayServer.VSYNC_DISABLED)


## Lifts the dark parts of a map's own light by [param level]; the match viewer uses it too.
static func fill_shadows(env: Environment, level: int, exposure: int, ambient: Color, energy: float) -> void:
	var fill: float = [0.0, 0.4, 0.62][level]
	# At maximum shadow fill, use the map's lifted ambient colour even under dark skies.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if level == 2 or env.sky == null else Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = ambient.lerp(Color("dce6fa"), fill)
	env.ambient_light_energy = energy + fill
	env.adjustment_contrast = [1.06, 0.995, 0.955][level]
	env.ambient_light_sky_contribution = 0.45 - fill * 0.5
	env.tonemap_exposure = 1.05 * float(exposure) / 100.0


## Below High the sun's shadow is drawn over two ranges instead of the map's own four, which
## nearly halves what has to be drawn each frame.
func _set_shadows(level: int) -> void:
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_SIZES[level], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(SHADOW_FILTERS[level])
	RenderingServer.positional_soft_shadow_filter_set_quality(SHADOW_FILTERS[level])
	if is_instance_valid(_sun):
		_sun.directional_shadow_mode = _sun_mode if level == 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		_sun.directional_shadow_split_1 = _sun_split if level == 2 else NEAR_SHADOWS


func _exit_tree() -> void:
	_pace(0)
	_set_shadows(2)
	if is_instance_valid(_viewport) and not _original.is_empty():
		_viewport.msaa_3d = _original[0]
		_viewport.screen_space_aa = _original[1]
		_viewport.use_taa = _original[2]
		_viewport.texture_mipmap_bias = _original[3]
		_viewport.anisotropic_filtering_level = _original[4]
		_viewport.scaling_3d_scale = 1.0
		_viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		if _viewport is Window and _forced_full:
			(_viewport as Window).mode = _original[5]

