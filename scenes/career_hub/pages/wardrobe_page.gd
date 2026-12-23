class_name CareerWardrobePage
extends CareerPage

const Shot := preload("res://scenes/career_hub/pages/portrait.gd")
var cat := CharacterCatalog.shared()
var state: Dictionary
var side := CareerCloset.LIFE
var look: CharacterAppearance
var slot := ""
var busy := false
var preview: VBoxContainer
var details: VBoxContainer
var status: Label
var wallet: Label
var _close_up := false
var _message := ""


func get_page_title() -> String:
	return "FPS Locker" if str(args.get("_page", "")) == "locker" else "Wardrobe"


func build_page() -> void:
	if add_no_career_notice():
		return
	side = CareerCloset.FPS if str(args.get("_page", "")) == "locker" else CareerCloset.LIFE
	_load()


func _load() -> void:
	state = CareerCloset.read(career().repo, career().human_player_id)
	look = CareerCloset.appearance(state, side)
	slot = ""
	var item := str(args.get("item", ""))
	if not item.is_empty():
		args.erase("item")
		var body := str(args.get("body", look.body))
		if CareerCloset.bodies(side).has(body) and CareerCloset.available(body, item) and CareerCloset.owns(state, side, body, item):
			if look.body != body:
				look = CharacterWardrobe.default_appearance(cat, body)
			slot = str(cat.item(item)["slot"])
			CharacterWardrobe.equip(cat, look, item)
			_message = "Trying " + CareerCloset.title(item) + ". Save & equip to keep this outfit."
	_build()


func _build() -> void:
	_clear(self)
	var top := UIFactory.hbox(10)
	add_child(top)
	if side == CareerCloset.FPS:
		top.add_child(link("Browse crates", &"crates", {}))
		top.add_child(link("Weapon loadout", &"armoury", {}))
	else:
		top.add_child(link("Go shopping", &"shopping", {"body": look.body}))
	top.add_child(UIFactory.expand_spacer())
	top.add_child(link("My Profile", &"profile", {}))
	wallet = UIFactory.label("", &"AccentLabel")
	top.add_child(wallet)
	_money()
	status = UIFactory.label(_message, &"WarningLabel", true)
	add_child(status)
	var row := UIFactory.hbox(18)
	add_child(row)
	preview = UIFactory.card(row)
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.size_flags_stretch_ratio = 0.75
	preview.custom_minimum_size.x = 355
	details = UIFactory.card(row)
	_editor()
	_preview()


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
	for body: String in CareerCloset.bodies(side):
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
	details.add_child(UIFactory.label("Your clothes and hairstyles. Find new items in Shopping." if side == CareerCloset.LIFE else "Your unlocked FPS items. Open crates for tactical gear and costumes.", &"MutedLabel", true))
	var slots := OptionButton.new()
	var ids: Array[String] = []
	for key: String in cat.body_slots(look.body):
		if not cat.items_for(key, look.body).any(_owned):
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
		if not _owned(id):
			continue
		var line := UIFactory.hbox(8)
		list.add_child(line)
		var item := UIFactory.button(cat.display_name(id), &"AccentButton" if id == worn else &"")
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.pressed.connect(_try.bind(id))
		line.add_child(item)
		if side == CareerCloset.FPS and not CareerCloset.starter(look.body, id):
			line.add_child(preload("res://src/ui/rarity_label.gd").badge(DropCatalog.tier(id)))
		else:
			line.add_child(UIFactory.label("Preview" if id == worn else "Owned", &"Kicker"))
	if not worn.is_empty():
		_tints(worn)


func _owned(id: String) -> bool:
	return CareerCloset.available(look.body, id) and CareerCloset.owns(state, side, look.body, id)


func _tints(id: String) -> void:
	var grid := GridContainer.new()
	grid.columns = 4
	details.add_child(grid)
	for channel: Dictionary in cat.colour_channels(id):
		var key := str(channel["id"])
		grid.add_child(UIFactory.label(str(channel.get("label", key)), &"MutedLabel"))
		var picker := ColorPickerButton.new()
		picker.color = look.colour(id, key, Color.from_string(str(channel.get("default", "")), Color.WHITE))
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
	status.text = "Saved to your career."
	_update()
