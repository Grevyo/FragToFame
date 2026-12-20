extends CenterContainer
## Match presentation. Keep authored map resources and the menu viewport unchanged.
const FILE := "user://fps_video.cfg"
## Settings saved before this version kept FXAA and softened textures; they are reset once.
const SETTINGS_VERSION: int = 2
## Options a settings file older than [constant SETTINGS_VERSION] does not keep.
const RESET_OPTIONS: Array[String] = ["aa", "distance"]
## Mipmap bias per "Distant textures" choice (negative is sharper).
const MIPMAP_BIAS: Array[float] = [-0.4, 0.0, 0.5]
const DEFAULTS := {"aa": 3, "distance": 1, "exposure": 110, "shadow": 1, "players": 1,
	"ink": 1, "ao": 1, "bounce": 1}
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


func install(hud: SandboxHud, env: Environment, camera: Camera3D) -> void:
	name = "Graphics"
	_hud = hud
	_env = env
	_ambient = env.ambient_light_color
	_energy = env.ambient_light_energy
	_ink = camera.get_node("Ink") as MeshInstance3D
	_viewport = camera.get_viewport()
	_original = [_viewport.msaa_3d, _viewport.screen_space_aa, _viewport.use_taa, _viewport.texture_mipmap_bias,
		_viewport.anisotropic_filtering_level]
	var cfg := ConfigFile.new()
	if cfg.load(config_path) == OK:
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
	_choice(list, "aa", "Anti-aliasing", ["Off", "FXAA (soft)", "MSAA 2×", "MSAA 4× + SMAA", "TAA (soft)"])
	_choice(list, "distance", "Distant textures", ["Extra sharp", "Sharp", "Smooth"])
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
	_choice(list, "ink", "Ink outlines", ["Off", "Distance fade", "Full"])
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


func reset_defaults() -> void:
	options = DEFAULTS.duplicate()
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
	_viewport.msaa_3d = Viewport.MSAA_4X if options.aa == 3 else (Viewport.MSAA_2X if options.aa == 2 else Viewport.MSAA_DISABLED)
	# SMAA keeps texture detail that FXAA smears; FXAA and TAA stay available as soft options.
	_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if options.aa == 3 \
		else (Viewport.SCREEN_SPACE_AA_FXAA if options.aa == 1 else Viewport.SCREEN_SPACE_AA_DISABLED)
	_viewport.use_taa = options.aa == 4
	_viewport.texture_mipmap_bias = MIPMAP_BIAS[options.distance]
	_viewport.anisotropic_filtering_level = Viewport.ANISOTROPY_16X
	_ink.visible = options.ink != 0
	(_ink.mesh.material as ShaderMaterial).set_shader_parameter("fade_distance", options.ink == 1)
	var fill: float = [0.0, 0.4, 0.62][options.shadow]
	_env.ambient_light_color = _ambient.lerp(Color("dce6fa"), fill)
	_env.ambient_light_energy = _energy + fill
	_env.adjustment_contrast = [1.06, 0.995, 0.955][options.shadow]
	_env.ambient_light_sky_contribution = 0.45 - fill * 0.5
	_env.tonemap_exposure = 1.05 * float(options.exposure) / 100.0
	_env.ssao_enabled = options.ao > 0
	_env.ssao_intensity = 2.2 if options.ao == 2 else 1.1
	_env.ssao_power = 1.6 if options.ao == 2 else 1.15
	_env.sdfgi_enabled = options.bounce == 1
	_hud.get_parent().set_meta(&"player_contrast", options.players)
	for rig: Node in get_tree().get_nodes_in_group(&"fps_character_rigs"):
		if _hud.get_parent().is_ancestor_of(rig):
			rig.call("apply_contrast", options.players)


func _exit_tree() -> void:
	if is_instance_valid(_viewport) and not _original.is_empty():
		_viewport.msaa_3d = _original[0]
		_viewport.screen_space_aa = _original[1]
		_viewport.use_taa = _original[2]
		_viewport.texture_mipmap_bias = _original[3]
		_viewport.anisotropic_filtering_level = _original[4]

