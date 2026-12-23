class_name CareerWardrobePage
extends CareerPage

const Shot := preload("res://scenes/career_hub/pages/portrait.gd")
var cat := CharacterCatalog.shared()
var state: Dictionary
var side := CareerCloset.LIFE
var look: CharacterAppearance
var slot := ""
var pack := "Outfits"
var opening := false
var busy := false
var quick := false
var preview: VBoxContainer
var details: VBoxContainer
var status: Label
var wallet: Label
var reel: CrateReel
var _close_up := false
var _reward := ""
var _message := ""


func get_page_title() -> String:
	return "Wardrobe & Crates"


func build_page() -> void:
	if add_no_career_notice():
		return
	side = str(args.get("side", CareerCloset.LIFE))
	_load()


func _load() -> void:
	state = CareerCloset.read(career().repo, career().human_player_id)
	look = CareerCloset.appearance(state, side)
	slot = ""
	_build()


func _build() -> void:
	_clear(self)
	var top := UIFactory.hbox(10)
	add_child(top)
	for title: String in ["Everyday shop", "FPS locker", "Open crates"]:
		var tab := UIFactory.button(title)
		tab.toggle_mode = true
		tab.button_pressed = (title == "Open crates" if opening else title == ("Everyday shop" if side == CareerCloset.LIFE else "FPS locker"))
		tab.disabled = busy
		tab.pressed.connect(_tab.bind(title))
		top.add_child(tab)
	top.add_child(UIFactory.expand_spacer())
	top.add_child(link("My Profile", &"profile", {}))
	wallet = UIFactory.label("", &"AccentLabel")
	top.add_child(wallet)
	_money()
	status = UIFactory.label(_message, &"WarningLabel", true)
	add_child(status)
	if opening:
		_crates()
		return
	var row := UIFactory.hbox(18)
	add_child(row)
	preview = UIFactory.card(row)
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.size_flags_stretch_ratio = 0.75
	preview.custom_minimum_size.x = 355
	details = UIFactory.card(row)
	_editor()
	_preview()


func _tab(title: String) -> void:
	if busy:
		return
	opening = title == "Open crates"
	side = CareerCloset.LIFE if title == "Everyday shop" else CareerCloset.FPS
	_message = ""
	_load()


func _money() -> void:
	wallet.text = "Career balance   " + CareerCatalog.format_money(career().repo.player_balance(career().human_player_id))


func _clear(node: Node) -> void:
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _preview() -> void:
	_clear(preview)
	preview.add_child(UIFactory.label("EVERYDAY" if side == CareerCloset.LIFE else "FPS CHARACTER", &"Kicker"))
	var image := Shot.add_to(preview, look, slot if _close_up else "full", side == CareerCloset.FPS)
	image.custom_minimum_size.y = 405
	var save := UIFactory.button("Save & equip", &"PrimaryAction")
	save.pressed.connect(_act.bind(["wear", look.body, side, look.to_dict()]))
	preview.add_child(save)
	var zoom := UIFactory.button("Full body" if _close_up else "Zoom to item")
	zoom.pressed.connect(func() -> void:
		_close_up = not _close_up
		_preview())
	preview.add_child(zoom)
	var reset := UIFactory.button("Undo preview")
	reset.pressed.connect(_load)
	preview.add_child(reset)


func _bodies(parent: Control) -> void:
	var picker := OptionButton.new()
	var ids: Array[String] = []
	for body: String in cat.body_ids():
		if cat.is_available(body):
			ids.append(body)
			picker.add_item(cat.display_name(body))
	picker.select(ids.find(look.body))
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.item_selected.connect(func(i: int) -> void:
		if busy:
			return
		look = CharacterWardrobe.default_appearance(cat, ids[i])
		slot = ""
		_message = "Previewing the starter outfit for this body."
		_build())
	parent.add_child(picker)


func _editor() -> void:
	_clear(details)
	var row := UIFactory.hbox(12)
	details.add_child(row)
	_bodies(row)
	var skin := ColorPickerButton.new()
	skin.custom_minimum_size.x = 72
	skin.color = Color.from_string(look.skin_tone, Color("d4a182"))
	skin.edit_alpha = false
	skin.popup_closed.connect(func() -> void:
		look.skin_tone = "#" + skin.color.to_html(false)
		_preview())
	row.add_child(UIFactory.label("Skin tone", &"MutedLabel"))
	row.add_child(skin)
	var reset := UIFactory.button("Reset tone")
	reset.pressed.connect(func() -> void:
		look.skin_tone = ""
		_update())
	row.add_child(reset)
	var textures := CharacterWardrobe.skin_textures(cat, look.body)
	if not textures.is_empty():
		var texture := OptionButton.new()
		texture.add_item("Original skin")
		for info: Dictionary in textures:
			texture.add_item(str(info.get("name", info["id"])))
			if info["id"] == look.skin_texture:
				texture.select(texture.item_count - 1)
		texture.item_selected.connect(func(i: int) -> void:
			look.skin_texture = "" if i == 0 else str(textures[i - 1]["id"])
			_preview())
		details.add_child(texture)
	details.add_child(UIFactory.label("Try anything. Buy once, then save the outfit." if side == CareerCloset.LIFE else "Try anything. New FPS items come from crates. Save to wear them in matches.", &"MutedLabel", true))
	var slots := OptionButton.new()
	var ids: Array[String] = []
	for key: String in cat.body_slots(look.body):
		if cat.items_for(key, look.body).is_empty():
			continue
		ids.append(key)
		slots.add_item(cat.slot_label(key))
	if ids.is_empty():
		return
	if not ids.has(slot):
		slot = ids[0]
	slots.select(ids.find(slot))
	slots.item_selected.connect(func(i: int) -> void:
		slot = ids[i]
		_editor()
		if _close_up:
			_preview())
	details.add_child(slots)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 235
	scroll.follow_focus = true
	details.add_child(scroll)
	var list := UIFactory.vbox(5)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var worn := look.item_in(slot)
	if not cat.is_required(look.body, slot):
		var remove := UIFactory.button("None")
		remove.pressed.connect(func() -> void:
			CharacterWardrobe.unequip(cat, look, slot)
			_update())
		list.add_child(remove)
	for id: String in cat.items_for(slot, look.body):
		if not cat.is_available(id) or not cat.fit_problem(id, look.body).is_empty():
			continue
		var line := UIFactory.hbox(8)
		list.add_child(line)
		var item := UIFactory.button(cat.display_name(id), &"AccentButton" if id == worn else &"")
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.pressed.connect(_try.bind(id))
		line.add_child(item)
		if CareerCloset.owns(state, side, look.body, id):
			line.add_child(UIFactory.label("Owned", &"Kicker"))
		elif side == CareerCloset.LIFE:
			var buy := UIFactory.button("Buy   " + CareerCatalog.format_money(CareerCloset.cost(id)))
			buy.pressed.connect(_act.bind(["buy", look.body, id]))
			line.add_child(buy)
		else:
			line.add_child(UIFactory.label("Outfits crate" if CareerCloset.CLOTHES.has(slot) else "Headgear crate", &"MutedLabel"))
	if not worn.is_empty():
		_tints(worn)
	if side == CareerCloset.FPS:
		for key: String in state.get("fps_owned", []):
			if key.begins_with(CareerCloset.COAT):
				var coat := CoatLibrary.coat(key.trim_prefix(CareerCloset.COAT))
				if coat.is_empty():
					continue
				var model := str(coat["weapon_id"])
				var equipped: bool = state.get("coats", {}).get(model) == coat["id"]
				var use := UIFactory.button(("Remove " if equipped else "Equip ") + str(coat["name"]) + "  /  " + model)
				use.pressed.connect(_act.bind(["coat", look.body, "" if equipped else coat["id"], model]))
				details.add_child(use)


func _tints(id: String) -> void:
	var grid := GridContainer.new()
	grid.columns = 4
	details.add_child(grid)
	for channel: Dictionary in cat.colour_channels(id):
		var key := str(channel["id"])
		grid.add_child(UIFactory.label(str(channel.get("label", key)), &"MutedLabel"))
		var picker := ColorPickerButton.new()
		picker.color = look.colour(id, key)
		picker.edit_alpha = false
		picker.custom_minimum_size.x = 64
		picker.popup_closed.connect(func() -> void:
			look.set_colour(id, key, picker.color)
			_preview())
		grid.add_child(picker)
	if grid.get_child_count() > 0:
		var reset := UIFactory.button("Restore item colours")
		reset.pressed.connect(func() -> void:
			look.clear_colour(id)
			_update())
		details.add_child(reset)


func _update() -> void:
	CharacterWardrobe.sanitize(cat, look)
	var pos := 0
	for child: Node in details.get_children():
		if child is ScrollContainer:
			pos = (child as ScrollContainer).scroll_vertical
	_preview()
	_editor()
	for child: Node in details.get_children():
		if child is ScrollContainer:
			child.set_deferred("scroll_vertical", pos)


func _try(id: String) -> void:
	status.text = CharacterWardrobe.equip(cat, look, id)
	_update()


func _act(command: Array) -> void:
	if busy:
		return
	busy = true
	var problem := str(await career().act(&"closet", command))
	if not is_inside_tree():
		return
	busy = false
	if not problem.is_empty():
		status.text = problem
		SoundPlayer.play_ui(&"ui_denied")
		return
	state = CareerCloset.read(career().repo, career().human_player_id)
	_money()
	SoundPlayer.play_ui(&"ui_buy")
	if command[0] == "buy":
		_try(command[2])
		status.text = "Purchased " + CareerCloset.title(command[2]) + ". Save & equip to keep this outfit."
	else:
		status.text = "Saved to your career."
		_update()


func _crates() -> void:
	var box := UIFactory.card(self)
	var header := UIFactory.hbox(10)
	box.add_child(header)
	_bodies(header)
	var packs := OptionButton.new()
	for name_text: String in CareerCloset.PACKS:
		if name_text != "Coats" or CoatLibrary.all().any(func(c: Dictionary) -> bool: return c["source"] == CoatLibrary.SOURCE_OFFICIAL):
			packs.add_item(name_text)
	packs.select(CareerCloset.PACKS.find(pack))
	packs.item_selected.connect(func(i: int) -> void:
		if not busy:
			pack = CareerCloset.PACKS[i]
			_message = ""
			_build())
	header.add_child(packs)
	var reduce := CheckButton.new()
	reduce.text = "Reduced motion"
	reduce.button_pressed = quick
	reduce.toggled.connect(func(on: bool) -> void: quick = on)
	header.add_child(reduce)
	var choices := CareerCloset.pool(state, look.body, pack)
	reel = CrateReel.new()
	box.add_child(reel)
	var controls := UIFactory.hbox(12)
	box.add_child(controls)
	var open := UIFactory.button("Open crate   " + CareerCatalog.format_money(CareerCloset.PRICE), &"PrimaryAction")
	open.disabled = choices.is_empty()
	controls.add_child(open)
	var info := "Collection complete for this body." if choices.is_empty() else "%d unowned items   /   Equal chance (%.2f%% each)   /   No duplicates" % [choices.size(), 100.0 / choices.size()]
	var odds := UIFactory.label(info, &"MutedLabel")
	controls.add_child(odds)
	var skip := UIFactory.button("Skip reveal")
	skip.visible = false
	skip.pressed.connect(reel.skip)
	controls.add_child(skip)
	var result := UIFactory.button("Try reward", &"PrimaryAction")
	result.visible = false
	result.pressed.connect(_try_reward)
	controls.add_child(result)
	var again := UIFactory.button("Back to crates")
	again.visible = false
	again.pressed.connect(_build)
	controls.add_child(again)
	reel.finished.connect(func() -> void:
		busy = false
		skip.hide()
		result.text = "View Coat" if _reward.begins_with(CareerCloset.COAT) else "Try reward"
		result.show()
		again.show()
		_message = "Unlocked   /   " + CareerCloset.title(_reward)
		status.text = _message)
	open.pressed.connect(func() -> void:
		if busy:
			return
		busy = true
		open.disabled = true
		for node: Node in header.get_children():
			if node is BaseButton:
				(node as BaseButton).disabled = true
		var problem := str(await career().act(&"closet", ["open", look.body, pack, int(state.get("serial", 0)), choices]))
		if not is_inside_tree():
			return
		if not problem.is_empty():
			busy = false
			_message = problem
			_build()
			return
		state = CareerCloset.read(career().repo, career().human_player_id)
		_reward = str(state["last"])
		if not choices.has(_reward):
			choices.append(_reward)
		_money()
		open.hide()
		odds.hide()
		skip.visible = not quick
		status.text = "Reward saved to your FPS locker."
		reel.start(choices, _reward, quick))
	if state.has("last"):
		var last := UIFactory.button("Last unlock   /   " + CareerCloset.title(state["last"]))
		last.pressed.connect(func() -> void:
			if not busy:
				_reward = state["last"]
				_try_reward())
		box.add_child(last)
	box.add_child(UIFactory.label("POSSIBLE DROPS", &"Kicker"))
	var grid := GridContainer.new()
	grid.columns = 5
	box.add_child(grid)
	for id: String in choices:
		var column := UIFactory.vbox(4)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(column)
		if id.begins_with(CareerCloset.COAT):
			var coat := CoatLibrary.coat(id.trim_prefix(CareerCloset.COAT))
			var texture := CoatLibrary.texture(StringName(coat["weapon_id"]), str(coat["id"]))
			if texture != null:
				var frame := TextureRect.new()
				frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				frame.custom_minimum_size.y = 136
				frame.texture = texture
				column.add_child(frame)
				reel.pictures[id] = texture
		else:
			var mannequin := CharacterWardrobe.default_appearance(cat, look.body)
			CharacterWardrobe.equip(cat, mannequin, id)
			var photo := Shot.add_to(column, mannequin, str(cat.item(id)["slot"]), true)
			photo.custom_minimum_size.y = 136
			reel.pictures[id] = photo.texture
		var label := UIFactory.label(CareerCloset.title(id), &"MutedLabel", true)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)


func _try_reward() -> void:
	opening = false
	side = CareerCloset.FPS
	look = CareerCloset.appearance(state, side)
	if _reward.begins_with(CareerCloset.COAT):
		_message = "Choose Equip below to use this Coat."
	else:
		if not cat.fit_problem(_reward, look.body).is_empty():
			look = CharacterWardrobe.default_appearance(cat, str(state["last_body"]))
		slot = str(cat.item(_reward)["slot"])
		CharacterWardrobe.equip(cat, look, _reward)
		_close_up = true
		_message = "Previewing " + CareerCloset.title(_reward) + ". Save & equip to wear it."
	_build()
