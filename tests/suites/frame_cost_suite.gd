class_name FrameCostSuite
extends TestSuite
## What keeps play smooth: weapons stay ready in memory, map meshes are joined, bodies out of view
## are posed less often, throws are worked out over several ticks and the quality levels apply.
## Behaviour only; frame times are measured with tools/measure_performance.gd.


func suite_name() -> String:
	return "Frame cost"


func run() -> void:
	_test_weapons_kept()
	_test_map_batches()
	_test_surfaces_kept()
	_test_gameplay_pieces()
	await _test_pose_pace()
	_test_quality_levels()
	await _test_planned_throw()
	await _test_quality_in_play()


func _test_weapons_kept() -> void:
	section("Weapons stay ready")
	WeaponVisual.warm_up(WeaponModels.all_ids())
	for id: StringName in WeaponModels.all_ids():
		var one := WeaponVisual.new()
		var two := WeaponVisual.new()
		var built := one.setup(id) and two.setup(id)
		var shared := _materials(one)
		check(built and not shared.is_empty() and shared == _materials(two),
			"%s: every copy shares its finish, so a switch compiles nothing" % id)
		one.free()
		two.free()


func _materials(visual: WeaponVisual) -> Array[Material]:
	var list: Array[Material] = []
	for node: Node in visual.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		for surface: int in instance.mesh.get_surface_count():
			var material := instance.get_active_material(surface)
			if material is BaseMaterial3D and not list.has(material):
				list.append(material)
	return list


func _test_map_batches() -> void:
	section("Joined map meshes")
	for map_id: String in OfficialMaps.ids():
		_check_batches(map_id)


func _test_surfaces_kept() -> void:
	section("Painted surfaces are kept")
	SurfaceCache.open()
	var entry := MapMaterials.PALETTE["red_brick"]
	var painted := MapMaterials._textures("red_brick", entry["color"] as Color, str(entry["pattern"]))
	var same := func(kept: Array[Image]) -> bool:
		return kept.size() == 3 and range(3).all(func(i: int) -> bool: return kept[i].get_data() == painted[i].get_data())
	SurfaceCache.write("test_surface", painted)
	check(same.call(SurfaceCache.read("test_surface")), "a kept surface reads back exactly as painted")
	var path := SurfaceCache._path("test_surface")
	var broken := FileAccess.open(path, FileAccess.WRITE)
	broken.store_string("damaged")
	broken.close()
	check(SurfaceCache.read("test_surface").is_empty(), "a damaged one is ignored, so it is painted again")
	DirAccess.remove_absolute(path)
	check(SurfaceCache.read("test_surface").is_empty(), "so is a missing one")
	var doc := OfficialMaps.load_map(OfficialMaps.ids()[0])
	var ready := MapBuilder.materials_of(doc)
	var ahead := true
	var root := MapBuilder.build(doc, MapBuilder.Mode.RUNTIME)
	var used: Dictionary[Material, bool] = {}
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		used[(node as MeshInstance3D).material_override] = true
	for id: String in MapMaterials.ids():
		if used.has(MapMaterials.material(id)) and not ready.has(id):
			ahead = false
	check(ahead, "every surface a map is drawn with is got ready before it is built")
	root.free()


func _check_batches(map_id: String) -> void:
	var doc := OfficialMaps.load_map(map_id)
	var plain := MapBuilder.build(doc, MapBuilder.Mode.RUNTIME)
	var joined := MapBuilder.build(doc, MapBuilder.Mode.RUNTIME)
	var made := MapBatcher.batch(joined)
	var before := plain.find_children("*", "MeshInstance3D", true, false)
	var after := joined.find_children("*", "MeshInstance3D", true, false)
	check(made > 0 and after.size() * 2 < before.size(), "%s: %d meshes are drawn as %d" % [map_id, before.size(), after.size()])
	check(_triangles(before) == _triangles(after), "%s: no triangle is lost or added (%d)" % [map_id, _triangles(after)])
	check(_bounds(plain).is_equal_approx(_bounds(joined)), "%s: everything is where it was" % map_id)
	check(plain.find_children("*", "CollisionShape3D", true, false).size()
		== joined.find_children("*", "CollisionShape3D", true, false).size(), "%s: colliders are untouched" % map_id)
	var clear := func(node: Node) -> bool:
		var material := (node as MeshInstance3D).material_override as BaseMaterial3D
		return material != null and material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	check(before.filter(clear).size() == after.filter(clear).size(), "%s: see-through pieces stay separate" % map_id)
	plain.free()
	joined.free()


func _triangles(nodes: Array[Node]) -> int:
	var total := 0
	for node: Node in nodes:
		@warning_ignore("integer_division")
		total += (node as MeshInstance3D).mesh.get_faces().size() / 3
	return total


## Measured from the corners themselves: the box of a turned mesh is wider than the mesh.
func _bounds(root: Node3D) -> AABB:
	var bounds := AABB()
	var first := true
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var at := (node as MeshInstance3D).transform
		var parent := (node as Node3D).get_parent_node_3d()
		while parent != null and parent != root:
			at = parent.transform * at
			parent = parent.get_parent_node_3d()
		for corner: Vector3 in (node as MeshInstance3D).mesh.get_faces():
			var spot := at * corner
			bounds = AABB(spot, Vector3.ZERO) if first else bounds.expand(spot)
			first = false
	return bounds


func _test_gameplay_pieces() -> void:
	section("Spawns and zones")
	var doc := OfficialMaps.load_map(OfficialMaps.ids()[0])
	var level := SandboxLevel.new()
	tree.root.add_child(level)
	level.load_map(doc, false)
	check(level.gameplay.pieces.size() * 3 < doc.pieces.size(), "the match searches %d pieces, not %d" % [
		level.gameplay.pieces.size(), doc.pieces.size()])
	for team: String in ["attack", "defence"]:
		check(level.spawn_points(team) == MapBuilder.spawn_points(doc, team), "%s spawns are the map's own" % team)
	var same := true
	for site: Dictionary in doc.pieces_of_type("bombsite"):
		var at := site["position"] as Vector3
		same = same and MapZones.bombsite_at(level.gameplay, at) == MapZones.bombsite_at(doc, at)
	check(same, "bombsites are found the same way")
	level.free()


func _test_pose_pace() -> void:
	section("Posing bodies")
	var camera := Camera3D.new()
	tree.root.add_child(camera)
	camera.global_position = Vector3(0, 1.6, 0)
	await wait_frames(1)
	check(CharacterAvatar.pose_interval(null, Vector3.ZERO) == 0.0, "with no camera a body is posed every frame")
	check(CharacterAvatar.pose_interval(camera, Vector3(0, 0, -10)) == 0.0, "so is one in view nearby")
	check(CharacterAvatar.pose_interval(camera, Vector3(0, 0, 2)) == 0.0, "and one at the player's shoulder")
	var far := CharacterAvatar.pose_interval(camera, Vector3(0, 0, -45))
	var behind := CharacterAvatar.pose_interval(camera, Vector3(0, 0, 20))
	check(far > 0.0 and far < behind and behind <= 0.05, "further off less often, behind the player least")
	camera.free()


func _test_quality_levels() -> void:
	section("Quality levels")
	for level: int in VideoSettings.QUALITY.size():
		var chosen := VideoSettings.DEFAULTS.duplicate()
		chosen.merge(VideoSettings.QUALITY[level], true)
		check(VideoSettings.quality_of(chosen) == level, "level %d is recognised from its options" % level)
	var mixed := VideoSettings.DEFAULTS.duplicate()
	mixed["bounce"] = 0
	check(VideoSettings.quality_of(mixed) == VideoSettings.QUALITY.size(), "a mix of options is Custom")
	check(VideoSettings.quality_of(VideoSettings.first_options(RenderingDevice.DEVICE_TYPE_DISCRETE_GPU)) == VideoSettings.QUALITY.size() - 1
		and VideoSettings.quality_of(VideoSettings.first_options(RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU)) == 0,
		"a graphics card starts on High, graphics built into the processor on Low")


func _test_planned_throw() -> void:
	section("Throws worked out over several ticks")
	var level := SandboxLevel.new()
	tree.root.add_child(level)
	level.load_map(MapTemplates.sandbox_arena(), false)
	await wait_physics_frames(5)
	var bot := BotController.new()
	bot.setup("bot_planner", "bot_planner", &"away", BotSkill.preset(&"hard"), Color("8a3c3c"))
	level.add_child(bot)
	bot.respawn_at(Vector3(2, 0.1, 10), 0.0)
	await wait_physics_frames(10)
	var space := level.get_world_3d().direct_space_state
	var target := Vector3(-6, 0.0, 4)
	var whole := UtilityLineup.solve(space, EquipmentCatalog.SMOKE, bot.head.global_position, target, 2.5, bot.weapons.exclude)
	var search := UtilityLineup.Search.new(EquipmentCatalog.SMOKE, bot.head.global_position, target, 2.5, bot.weapons.exclude)
	var ticks := 0
	while not search.advance(space, 5):
		ticks += 1
	check(ticks > 3 and whole != null and search.result != null and is_equal_approx(search.result.error, whole.error)
		and is_equal_approx(search.result.yaw, whole.yaw) and is_equal_approx(search.result.pitch, whole.pitch),
		"a search spread over %d ticks finds the same throw as one done at once" % ticks)
	var failed: Array[int] = [0]
	var count_failure := func() -> void: failed[0] += 1
	check(not bot.plan_throw(EquipmentCatalog.SMOKE, target, 2.5, 1.0, count_failure), "a bot without the grenade plans nothing")
	bot.weapons.give_utility(EquipmentCatalog.SMOKE)
	check(bot.plan_throw(EquipmentCatalog.SMOKE, Vector3(0, 0, -400), 2.5, 1.0, count_failure) and bot.is_throwing(),
		"while it works a throw out the bot counts as throwing")
	await wait_until(func() -> bool: return not bot.is_throwing(), 8.0)
	check(failed[0] == 1 and bot.weapons.utility_count(EquipmentCatalog.SMOKE) == 1, "a throw the map does not allow is reported and the grenade kept")
	bot.plan_throw(EquipmentCatalog.SMOKE, target, 2.5, 1.0, count_failure)
	var bloomed := await wait_until(func() -> bool:
		return level.utility.smokes.any(func(smoke: UtilityField.Smoke) -> bool: return smoke.centre.distance_to(target) <= 3.0), 12.0)
	check(bloomed and failed[0] == 1, "a possible one is thrown and lands on the spot")
	await despawn(level)


func _test_quality_in_play() -> void:
	section("Quality in play")
	var sandbox := spawn_scene("res://scenes/fps_sandbox/fps_sandbox.tscn")
	if sandbox == null:
		return
	await wait_frames(3)
	var graphics: Variant = sandbox.get("graphics")
	graphics.list.config_path = "user://test_fps_video.cfg"
	var sun := sandbox.get_node("Sun") as DirectionalLight3D
	var env := (sandbox.get_node("WorldEnvironment") as WorldEnvironment).environment
	check(int(VideoSettings.DEFAULTS["display"]) == 0, "a match leaves the window as it is unless asked")
	graphics.list.set_quality(2)
	var high_shadows := sun.directional_shadow_mode
	graphics.list.set_quality(0)
	check(tree.root.scaling_3d_scale < 1.0 and not env.sdfgi_enabled and not env.ssao_enabled
		and sun.shadow_enabled and sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
		"Low draws fewer pixels, no bounced light and cheaper shadows, but keeps the shadows")
	var saved := ConfigFile.new()
	check(saved.load("user://test_fps_video.cfg") == OK and int(saved.get_value("video", "scale", 0)) > 0, "the choice is saved")
	graphics.list.set_quality(2)
	check(tree.root.scaling_3d_scale == 1.0 and env.sdfgi_enabled and sun.directional_shadow_mode == high_shadows, "High puts it all back")
	graphics.list.set_quality(0)
	await despawn(sandbox)
	check(tree.root.scaling_3d_scale == 1.0 and Engine.max_fps == 0, "leaving the match leaves the menus at full resolution")
	DirAccess.remove_absolute("user://test_fps_video.cfg")
