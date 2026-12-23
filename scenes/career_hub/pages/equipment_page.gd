extends CareerPage
## The career loadout is independent of the unrestricted sandbox editor.
var state: Dictionary
var model: StringName = &"wpn_ak47"
var index := 0
var busy := false
var controls: VBoxContainer
var preview: VBoxContainer
var status: Label


func get_page_title() -> String:
	return "Armoury"


func build_page() -> void:
	if add_no_career_notice():
		return
	state = CareerCloset.read(career().repo, career().human_player_id)
	var reward := str(args.get("item", ""))
	if reward.begins_with(DropCatalog.KNIFE):
		model = StringName(reward.trim_prefix(DropCatalog.KNIFE))
	elif reward.begins_with(DropCatalog.COAT):
		model = StringName(CoatLibrary.coat(reward.trim_prefix(DropCatalog.COAT)).get("weapon_id", model))
	var top := UIFactory.hbox(12)
	add_child(top)
	var weapon := OptionButton.new()
	weapon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ids := WeaponModels.ids()
	for knife: StringName in WeaponModels.KNIVES:
		if knife == WeaponModels.DEFAULT_KNIFE or _owned(DropCatalog.KNIFE + String(knife)):
			ids.append(knife)
	if not ids.has(model):
		model = ids[0]
	for id: StringName in ids:
		weapon.add_item(WeaponModels.display_name(id))
	weapon.select(ids.find(model))
	weapon.item_selected.connect(func(i: int) -> void:
		model = ids[i]
		index = 0
		_update())
	top.add_child(weapon)
	top.add_child(link("Open crates", &"crates", {}))
	var row := UIFactory.hbox(16)
	add_child(row)
	preview = UIFactory.card(row)
	preview.size_flags_stretch_ratio = 1.5
	controls = UIFactory.card(row)
	status = UIFactory.label("", &"WarningLabel", true)
	add_child(status)
	_update()


func _owned(id: String) -> bool:
	return (state.get("fps_owned", []) as Array).has(id)


func _update() -> void:
	for box: VBoxContainer in [controls, preview]:
		for child: Node in box.get_children():
			box.remove_child(child)
			child.queue_free()
	preview.add_child(UIFactory.label(WeaponModels.display_name(model), &"HeaderLabel"))
	var kit := App.match_loadout(model)
	var photo := weapon_photo(preview, model, kit, true)
	photo.custom_minimum_size.y = 385
	preview.add_child(UIFactory.label("Carried knife   /   " + WeaponModels.display_name(App.match_model(EquipmentCatalog.KNIFE)), &"Kicker"))
	var body := CareerCloset.appearance(state, CareerCloset.FPS).body
	if WeaponModels.is_knife(model):
		var use := UIFactory.button("Equip knife", &"PrimaryAction")
		use.disabled = App.match_model(EquipmentCatalog.KNIFE) == model
		use.pressed.connect(_save.bind(["knife", body, String(model)]))
		controls.add_child(use)
	controls.add_child(UIFactory.label("COATS", &"Kicker"))
	var coats := OptionButton.new()
	var keys: Array[String] = [""]
	coats.add_item("Factory finish")
	for coat: Dictionary in CoatLibrary.coats_for(model):
		var id := str(coat["id"])
		if _owned(DropCatalog.COAT + id) or coat["source"] == CoatLibrary.SOURCE_CUSTOM:
			keys.append(id)
			coats.add_item(str(coat["name"]))
	coats.select(maxi(0, keys.find(kit["coat"])))
	coats.item_selected.connect(func(i: int) -> void: _save(["coat", body, keys[i], String(model)]))
	controls.add_child(coats)
	if WeaponModels.has_slots(model):
		controls.add_child(UIFactory.label("MAGNETS", &"Kicker"))
		var slots := OptionButton.new()
		for i: int in WeaponModels.SLOT_COUNT:
			var id := str(kit["magnets"][i])
			slots.add_item("Slot %d   /   %s" % [i + 1, "Empty" if id.is_empty() else MagnetCatalog.display_name(id)])
		slots.select(index)
		slots.item_selected.connect(func(i: int) -> void:
			index = i
			_update())
		controls.add_child(slots)
		var remove := UIFactory.button("Clear slot")
		remove.disabled = str(kit["magnets"][index]).is_empty()
		remove.pressed.connect(_save.bind(["magnet", body, "", String(model), index]))
		controls.add_child(remove)
		var grid := GridContainer.new()
		grid.columns = 4
		controls.add_child(grid)
		for id: String in MagnetCatalog.ids():
			if not _owned(DropCatalog.MAGNET + id):
				continue
			var tile := UIFactory.button("")
			tile.icon = MagnetCatalog.texture(id)
			tile.expand_icon = true
			tile.custom_minimum_size = Vector2(84, 78)
			tile.tooltip_text = MagnetCatalog.display_name(id)
			tile.pressed.connect(_save.bind(["magnet", body, id, String(model), index]))
			grid.add_child(tile)
		if grid.get_child_count() == 0:
			controls.add_child(UIFactory.label("Open a Magnet Capsule to unlock your first decal.", &"MutedLabel", true))


func _save(command: Array) -> void:
	if busy:
		return
	busy = true
	var problem := str(await career().act(&"closet", command))
	if not is_inside_tree():
		return
	busy = false
	state = CareerCloset.read(career().repo, career().human_player_id)
	status.text = problem if not problem.is_empty() else "Career loadout saved."
	_update()


static func weapon_photo(parent: Control, id: StringName, kit: Dictionary, large: bool = false, cutout: bool = false) -> TextureRect:
	var frame := TextureRect.new()
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.custom_minimum_size.y = 136
	parent.add_child(frame)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = cutout
	view.size = Vector2i(1024, 576) if large else Vector2i(288, 320)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	frame.add_child(view)
	var visual := WeaponVisual.new()
	view.add_child(visual)
	visual.setup(id)
	visual.rotation = Vector3(0.10, 1.50, 0.12 if large else 0.65)
	visual.apply_loadout(kit)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position.z = 3
	camera.size = maxf(0.2, visual.size.z * (0.78 if large else 1.33))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("182d45")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 1.0
	camera.environment = env
	view.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-30, 30, 0)
	light.light_energy = 1.8
	view.add_child(light)
	frame.texture = view.get_texture()
	return frame
