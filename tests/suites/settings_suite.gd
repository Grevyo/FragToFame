extends TestSuite
## The player's own settings: mouse, view, crosshair, window and graphics, on the Settings screen and in a match.

const TEST_PATH: String = "user://tests/play_settings.json"
const FPS_SANDBOX_SCENE: String = "res://scenes/fps_sandbox/fps_sandbox.tscn"
const VIDEO_PATH: String = "user://tests/video.cfg"


func suite_name() -> String:
	return "Settings"


func run() -> void:
	var original := PlaySettings.file_path
	PlaySettings.file_path = TEST_PATH
	_remove()
	PlaySettings.reread()
	_test_values()
	_test_video()
	await _test_screen()
	await _test_match()
	_remove()
	PlaySettings.file_path = original
	PlaySettings.reread()


func _remove() -> void:
	for path: String in [TEST_PATH, VIDEO_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _test_values() -> void:
	section("Mouse and crosshair")
	check(absf(PlaySettings.turn(Vector2(1, 0)).x - 0.0022) < 0.00001, "a new player turns as fast as before there was a setting")
	var before := PlaySettings.centimetres_per_turn(800)
	check(PlaySettings.put(PlaySettings.SENSITIVITY, 2.0) == OK and PlaySettings.centimetres_per_turn(800) > before, "a lower sensitivity needs more desk")
	check(is_equal_approx(PlaySettings.centimetres_per_turn(800) / PlaySettings.centimetres_per_turn(1600), 2.0), "and twice as much with half the DPI")
	var down := PlaySettings.turn(Vector2(0, 10)).y
	PlaySettings.put(PlaySettings.INVERT, 1.0)
	check(is_equal_approx(PlaySettings.turn(Vector2(0, 10)).y, -down) and PlaySettings.turn(Vector2(10, 0)).x > 0.0, "inverting turns up and down around only")
	check(PlaySettings.put(PlaySettings.SENSITIVITY, 900.0) == OK and PlaySettings.value(PlaySettings.SENSITIVITY) == 20.0, "values stay within their range")
	check(PlaySettings.put(&"aimbot", 1.0) != OK and PlaySettings.put(PlaySettings.VIEW, NAN) != OK, "anything else is refused")
	PlaySettings.put(PlaySettings.VIEW, 80.0)
	PlaySettings.reread()
	check(PlaySettings.value(PlaySettings.VIEW) == 80.0 and PlaySettings.is_on(PlaySettings.INVERT), "they are saved and read back")
	var file := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({"format": PlaySettings.FORMAT, "format_version": 1, "values": {"field_of_view": 9000.0, "sensitivity": "fast"}}))
	file.close()
	PlaySettings.reread()
	check(PlaySettings.value(PlaySettings.VIEW) == 100.0 and PlaySettings.value(PlaySettings.SENSITIVITY) == 5.73, "a damaged file cannot break the game")
	var cross := Crosshair.new()
	cross.gap = 20.0
	check(cross.opening() == 20.0, "the crosshair opens with the spread")
	PlaySettings.put(PlaySettings.MOVES, 0.0)
	check(cross.opening() == 4.0, "or stands still")
	cross.free()
	for id: StringName in PlaySettings.RANGES:
		var limits: Array = PlaySettings.RANGES[id]
		if float(limits[0]) < float(limits[1]) or float(limits[0]) > float(limits[2]):
			check(false, "%s starts outside its range" % id)
	check(PlaySettings.COLOURS.size() == PlaySettings.COLOUR_NAMES.size() and PlaySettings.COLOURS.size() == int(PlaySettings.RANGES[PlaySettings.COLOUR][2]) + 1
		and PlaySettings.WINDOWS.size() == PlaySettings.WINDOW_NAMES.size(), "every colour and window has a name")
	PlaySettings.restore(PlaySettings.CROSSHAIR)
	check(PlaySettings.is_on(PlaySettings.MOVES) and PlaySettings.value(PlaySettings.VIEW) == 100.0, "part of them can be put back alone")


func _test_video() -> void:
	section("Graphics options")
	var list := GraphicsOptions.new(VIDEO_PATH)
	var told: Array[int] = [0]
	list.changed.connect(func() -> void: told[0] += 1)
	list.set_quality(0)
	check(VideoSettings.quality_of(VideoSettings.read(VIDEO_PATH)) == 0 and told[0] == 1 and list.quality.selected == 0, "a quality level is saved and told")
	list.use({"bounce": 1, "exposure": 130})
	check(list.quality.selected == VideoSettings.QUALITY.size() and int(VideoSettings.read(VIDEO_PATH)["exposure"]) == 130, "a mix of options is Custom")
	var config := ConfigFile.new()
	config.set_value("video", "version", VideoSettings.SETTINGS_VERSION)
	config.set_value("video", "aa", 99)
	config.save(VIDEO_PATH)
	check(int(VideoSettings.read(VIDEO_PATH)["aa"]) == 5, "an option that does not exist is not used")
	list.free()


func _test_screen() -> void:
	section("The Settings screen")
	var screen := SettingsScreen.new()
	tree.root.add_child(screen)
	await wait_frames(2)
	check(screen.tab_buttons.size() == 4 and screen.fields[PlaySettings.SENSITIVITY].is_visible_in_tree(), "it has four tabs and opens on the mouse")
	(screen.fields[PlaySettings.SENSITIVITY] as HSlider).value = 1.5
	(screen.fields[PlaySettings.DOT] as CheckBox).button_pressed = true
	(screen.fields[PlaySettings.COLOUR] as OptionButton).item_selected.emit(4)
	check(PlaySettings.value(PlaySettings.SENSITIVITY) == 1.5 and PlaySettings.is_on(PlaySettings.DOT) and PlaySettings.crosshair_colour().b > 0.9, "every field changes its setting")
	screen.reset_button.pressed.emit()
	check(PlaySettings.value(PlaySettings.SENSITIVITY) == 5.73 and not (screen.fields[PlaySettings.DOT] as CheckBox).button_pressed, "and can be put back")
	screen.tab_buttons[SettingsScreen.GRAPHICS].pressed.emit()
	check(screen.graphics_options.is_visible_in_tree() and not screen.fields[PlaySettings.SENSITIVITY].is_visible_in_tree(), "graphics are on a tab of their own")
	screen.free()
	var over := SettingsScreen.new()
	over.embedded = true
	tree.root.add_child(over)
	check(not over.tab_buttons.has(SettingsScreen.GRAPHICS), "over a match, graphics stay with the pause menu")
	over.free()


func _test_match() -> void:
	section("In a match")
	PlaySettings.put(PlaySettings.VIEW, 75.0)
	(tree.root.get_node("App")).set("pending_match_setup", null)
	var sandbox := spawn_scene(FPS_SANDBOX_SCENE)
	if sandbox == null:
		return
	await wait_physics_frames(3)
	var player := sandbox.get_node("Player") as FirstPersonController
	var hud := sandbox.get_node("Hud") as SandboxHud
	check(player.camera.fov == 75.0, "the view is as wide as the player wants")
	hud.open_settings()
	await wait_frames(2)
	(hud.settings_screen.fields[PlaySettings.VIEW] as HSlider).value = 95.0
	hud.settings_screen.back_button.pressed.emit()
	await wait_frames(2)
	check(player.camera.fov == 95.0, "and changes when they come back from the settings")
	PlaySettings.put(PlaySettings.SENSITIVITY, 1.0)
	var yaw := player.rotation.y
	player.look(Vector2(100, 0))
	check(is_equal_approx(yaw - player.rotation.y, deg_to_rad(2.2)), "the mouse turns the view by their own measure")
	await despawn(sandbox)
