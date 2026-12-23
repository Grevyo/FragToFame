extends CenterContainer
## Match presentation. Keep authored map resources and the menu viewport unchanged.
const FILE := "user://fps_video.cfg"
## Settings saved before this version kept softer image options; they are reset once.
const SETTINGS_VERSION: int = 4
## Options a settings file older than [constant SETTINGS_VERSION] does not keep.
const RESET_OPTIONS: Array[String] = ["aa", "distance", "ink", "display"]
## Mipmap bias per "Distant textures" choice (negative is sharper).
const MIPMAP_BIAS: Array[float] = [-0.4, 0.0, 0.5]
const DEFAULTS := {"aa": 5, "distance": 0, "exposure": 110, "shadow": 1, "players": 1,
	"display": 0, "ink": 3, "ao": 1, "bounce": 1, "sun": 2, "scale": 0, "limit": 0}
## What each quality level sets; everything else (brightness, outlines…) is the player's taste.
const QUALITY: Array[Dictionary] = [
	{"aa": 1, "ao": 0, "bounce": 0, "sun": 0, "scale": 2},
	{"aa": 2, "ao": 1, "bounce": 0, "sun": 1, "scale": 0},
	{"aa": 5, "ao": 1, "bounce": 1, "sun": 2, "scale": 0},
]
const SCALES: Array[float] = [1.0, 0.85, 0.75, 0.67, 0.5]
## Frames per second per "Frame limit" choice (0 = none); the first choice is VSync.
const LIMITS: Array[int] = [0, 0, 60, 120, 144, 240]
## Share of the shadow distance the near one of two shadow ranges covers.
const NEAR_SHADOWS: float = 0.22
const SHADOW_SIZES: Array[int] = [2048, 4096, 4096]
const SHADOW_FILTERS: Array[RenderingServer.ShadowQuality] = [RenderingServer.SHADOW_QUALITY_HARD,
	RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW]
var options := DEFAULTS.duplicate()
var config_path := FILE
var _env: Environment
var _ambient: Color
var _energy: float
var _ink: MeshInstance3D
var _hud: SandboxHud
var _menu: Control
var _viewport: Viewport
var _original: Array = []
var _controls: Dictionary = {}
var _readout: Label
var _quality: OptionButton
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
	options = first_options(RenderingServer.get_video_adapter_type())
	var cfg := ConfigFile.new()
	if cfg.load(config_path) == OK:
		options = DEFAULTS.duplicate()
		var current := int(cfg.get_value("video", "version", 1)) >= SETTINGS_VERSION
		for key: String in options:
			var value: Variant = cfg.get_value("video", key, options[key])
			if value is int and (current or key not in RESET_OPTIONS):
				options[key] = value
	_menu = hud.pause_overlay.get_child(0) as Control
	hud.pause_overlay.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	var row := UIFactory.hbox(8)
	var column := hud.controls_button.get_parent()
	var index := hud.controls_button.get_index()
	column.add_child(row)
	column.move_child(row, index)
	hud.controls_button.reparent(row, false)
	hud.controls_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	var list := UIFactory.vbox(10)
	list.custom_minimum_size.x = 440
	panel.add_child(list)
	list.add_child(UIFactory.label("GRAPHICS", &"HeaderLabel"))
	_quality = OptionButton.new()
	_quality.custom_minimum_size.x = 205
	for caption: String in ["Low (fastest)", "Medium", "High", "Custom"]:
		_quality.add_item(caption)
	_quality.set_item_disabled(QUALITY.size(), true)
	_quality.item_selected.connect(set_quality)
	_line(list, "Quality").add_child(_quality)
	_choice(list, "scale", "Render resolution", ["100%", "85%", "75%", "67%", "50%"])
	_choice(list, "limit", "Frame limit", ["VSync", "Unlimited", "60", "120", "144", "240"])
	_choice(list, "display", "Display", ["Same as menus", "Fullscreen in matches"])
	_choice(list, "aa", "Anti-aliasing", ["Off", "FXAA (soft)", "MSAA 2×", "MSAA 4× + SMAA", "TAA (soft)", "MSAA 4× (native)"])
	_choice(list, "distance", "Distant textures", ["Extra sharp", "Sharp", "Smooth"])
	_choice(list, "sun", "Shadow quality", ["Low", "Medium", "High"])
	_choice(list, "shadow", "Shadow detail", ["Map lighting", "Lift shadows", "Extra fill"])
	var line := _line(list, "Brightness")
	var slider := HSlider.new()
	slider.min_value = 80
	slider.max_value = 145
	slider.step = 5
	slider.custom_minimum_size.x = 142
	options.exposure = clampi(options.exposure, 80, 145)
	slider.value = options.exposure
	line.add_child(slider)
	_controls.exposure = slider
	_readout = UIFactory.label("%d%%" % options.exposure)
	line.add_child(_readout)
	slider.value_changed.connect(func(v: float) -> void: _set_option("exposure", int(v)))
	_choice(list, "players", "Player contrast", ["Standard", "Enhanced", "High"])
	_choice(list, "ink", "Ink outlines", ["Off", "Distance fade", "Full", "Fine ink"])
	_choice(list, "ao", "Ambient occlusion", ["Off", "Soft", "Strong"])
	_choice(list, "bounce", "Global illumination", ["Off", "On"])
	var actions := UIFactory.hbox(10)
	list.add_child(actions)
	var reset := UIFactory.button("Restore defaults")
	reset.pressed.connect(reset_defaults)
	actions.add_child(reset)
	var done := UIFactory.button("Back", &"AccentButton")
	done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	done.pressed.connect(close)
	actions.add_child(done)
	apply_options()


func _line(list: VBoxContainer, title: String) -> HBoxContainer:
	var row := UIFactory.hbox(12)
	list.add_child(row)
	var label := UIFactory.label(title)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	return row


func _choice(list: VBoxContainer, key: String, title: String, labels: Array[String]) -> void:
	var dropdown := OptionButton.new()
	dropdown.custom_minimum_size.x = 205
	for caption: String in labels:
		dropdown.add_item(caption)
	options[key] = clampi(options[key], 0, labels.size() - 1)
	dropdown.select(options[key])
	dropdown.item_selected.connect(func(i: int) -> void: _set_option(key, i))
	_line(list, title).add_child(dropdown)
	_controls[key] = dropdown


func open() -> void:
	_menu.hide()
	show()
	_controls.aa.grab_focus()


func close() -> void:
	hide()
	_menu.show()
	if _hud.pause_overlay.visible:
		_hud.controls_button.grab_focus()


## What a player who has never opened the menu gets: everything on, except on graphics built into
## the processor, which start on Low.
static func first_options(adapter: RenderingDevice.DeviceType) -> Dictionary:
	var first := DEFAULTS.duplicate()
	if adapter in [RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, RenderingDevice.DEVICE_TYPE_CPU]:
		first.merge(QUALITY[0], true)
	return first


## The quality level the options add up to, or [code]QUALITY.size()[/code] for a mix of their own.
static func quality_of(chosen: Dictionary) -> int:
	for level: int in QUALITY.size():
		if QUALITY[level].keys().all(func(key: String) -> bool: return chosen[key] == QUALITY[level][key]):
			return level
	return QUALITY.size()


func set_quality(level: int) -> void:
	if level < QUALITY.size():
		_use(QUALITY[level])


func reset_defaults() -> void:
	_use(DEFAULTS)


func _use(values: Dictionary) -> void:
	options.merge(values, true)
	for key: String in _controls:
		if key == "exposure":
			_controls[key].set_value_no_signal(options[key])
		else:
			_controls[key].select(options[key])
	_set_option("exposure", options.exposure)


func _set_option(key: String, value: int) -> void:
	options[key] = value
	_readout.text = "%d%%" % options.exposure
	apply_options()
	var cfg := ConfigFile.new()
	cfg.set_value("video", "version", SETTINGS_VERSION)
	for id: String in options:
		cfg.set_value("video", id, options[id])
	if cfg.save(config_path) != OK:
		push_warning("Could not save graphics settings")


func apply_options() -> void:
	_quality.select(quality_of(options))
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

