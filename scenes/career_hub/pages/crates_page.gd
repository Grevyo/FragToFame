extends CareerPage
const Shot := preload("res://scenes/career_hub/pages/portrait.gd")
const Equipment := preload("res://scenes/career_hub/pages/equipment_page.gd")
const Badge := preload("res://src/ui/rarity_label.gd")
var cat := CharacterCatalog.shared()
var state: Dictionary
var look: CharacterAppearance
var pack := ""
var busy := false
var quick := false
var wallet: Label
var status: Label
var reel: CrateReel
var _reward := ""
var _message := ""


func get_page_title() -> String:
	return "Crates"


func build_page() -> void:
	if add_no_career_notice():
		return
	state = CareerCloset.read(career().repo, career().human_player_id)
	look = CareerCloset.appearance(state, CareerCloset.FPS)
	_build()


func _build() -> void:
	_clear(self)
	var top := UIFactory.hbox(16)
	add_child(top)
	if pack.is_empty():
		top.add_child(UIFactory.label("CHOOSE A COLLECTION", &"Kicker"))
	else:
		var back := UIFactory.button("‹   Collections")
		back.pressed.connect(_pick.bind(""))
		top.add_child(back)
		top.add_child(UIFactory.label(DropCatalog.PACKS[pack][0], &"CardTitleLabel"))
	top.add_child(UIFactory.expand_spacer())
	top.add_child(link("FPS Locker", &"locker", {}))
	top.add_child(link("Armoury", &"armoury", {}))
	wallet = UIFactory.label("", &"AccentLabel")
	top.add_child(wallet)
	_money()
	status = UIFactory.label(_message, &"WarningLabel", true)
	add_child(status)
	if not pack.is_empty():
		_crates()
		return
	var body_row := UIFactory.hbox(14)
	body_row.add_child(UIFactory.label("Preview drops for", &"MutedLabel"))
	_bodies(body_row)
	add_child(body_row)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override(&"h_separation", 14)
	grid.add_theme_constant_override(&"v_separation", 14)
	add_child(grid)
	for key: String in DropCatalog.PACKS:
		var data: Array = DropCatalog.PACKS[key]
		var all := CareerCloset.pool({}, look.body, key)
		if all.is_empty():
			continue
		var choices := CareerCloset.pool(state, look.body, key)
		var card := UIFactory.card(grid)
		card.add_child(UIFactory.label(data[0], &"CardTitleLabel"))
		var art := CrateReel.new()
		art.cover = true
		art.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		art.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_pick(key))
		art.accent = Color(data[3])
		card.add_child(art)
		card.add_child(UIFactory.label(data[2], &"MutedLabel", true))
		var open := UIFactory.button("%d / %d owned     •     View %s" % [all.size() - choices.size(), all.size(), CareerCatalog.format_money(data[1])])
		open.pressed.connect(_pick.bind(key))
		card.add_child(open)
	add_child(UIFactory.label("Choose a collection to see every remaining item and its current odds. Each purchase awards one new item.", &"MutedLabel", true))
	if state.has("last"):
		var last := UIFactory.button("Last unlock   /   " + CareerCloset.title(state["last"]))
		last.pressed.connect(func() -> void:
			_reward = state["last"]
			_try_reward())
		add_child(last)


func _pick(key: String) -> void:
	if busy:
		return
	pack = key
	_message = ""
	_build()


func _money() -> void:
	wallet.text = "Career balance   " + CareerCatalog.format_money(career().repo.player_balance(career().human_player_id))


func _clear(node: Node) -> void:
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _bodies(parent: Control) -> void:
	var picker := OptionButton.new()
	var ids: Array[String] = []
	for body: String in CareerCloset.bodies(CareerCloset.FPS):
		if cat.is_available(body):
			ids.append(body)
			picker.add_item(cat.display_name(body))
	picker.select(ids.find(look.body))
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.item_selected.connect(func(i: int) -> void:
		if busy:
			return
		look = CharacterWardrobe.default_appearance(cat, ids[i])
		pack = ""
		_message = "Only compatible collections are shown."
		_build())
	parent.add_child(picker)


func _crates() -> void:
	var box := UIFactory.card(self)
	var header := UIFactory.hbox(10)
	box.add_child(header)
	header.add_child(UIFactory.label(cat.display_name(look.body), &"Kicker"))
	header.add_child(UIFactory.expand_spacer())
	var reduce := CheckButton.new()
	reduce.text = "Reduced motion"
	reduce.button_pressed = quick
	reduce.toggled.connect(func(on: bool) -> void: quick = on)
	header.add_child(reduce)
	var choices := CareerCloset.pool(state, look.body, pack)
	reel = CrateReel.new()
	reel.accent = Color(DropCatalog.PACKS[pack][3])
	box.add_child(reel)
	var controls := UIFactory.hbox(12)
	box.add_child(controls)
	var open := UIFactory.button("Open crate   " + CareerCatalog.format_money(DropCatalog.PACKS[pack][1]), &"PrimaryAction")
	open.disabled = choices.is_empty()
	controls.add_child(open)
	var info := "Collection complete for this body." if choices.is_empty() else "%d items left   /   No duplicates   /   See odds below" % choices.size()
	var odds := UIFactory.label(info, &"MutedLabel")
	controls.add_child(odds)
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
		result.text = "Open Armoury" if "/" in _reward else "Try reward"
		controls.add_child(Badge.badge(DropCatalog.tier(_reward)))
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
		status.text = "Reward saved to your collection."
		if quick:
			reel.start(choices, _reward, true)
		else:
			_cinema(choices))
	box.add_child(UIFactory.label("POSSIBLE DROPS", &"Kicker"))
	box.add_child(UIFactory.label("Odds adjust when a tier sells out. Each item within a tier has the same chance.", &"MutedLabel", true))
	var chances := DropCatalog.odds(choices)
	var grid := GridContainer.new()
	grid.columns = 5
	box.add_child(grid)
	for id: String in choices:
		var column := UIFactory.vbox(4)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(column)
		if id.begins_with(DropCatalog.MAGNET):
			var frame := TextureRect.new()
			frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			frame.custom_minimum_size.y = 136
			frame.texture = MagnetCatalog.texture(id.trim_prefix(DropCatalog.MAGNET))
			column.add_child(frame)
			reel.pictures[id] = frame.texture
		elif id.begins_with(DropCatalog.KNIFE):
			var knife := StringName(id.trim_prefix(DropCatalog.KNIFE))
			reel.pictures[id] = Equipment.weapon_photo(column, knife, {}, false, true).texture
		elif id.begins_with(CareerCloset.COAT):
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
			var photo := Shot.add_to(column, mannequin, str(cat.item(id)["slot"]), true, true)
			photo.custom_minimum_size.y = 136
			reel.pictures[id] = photo.texture
		var label := UIFactory.label(CareerCloset.title(id), &"MutedLabel", true)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
		column.add_child(Badge.badge(DropCatalog.tier(id)))
		var chance := UIFactory.label("%.3f%%" % (chances[id] * 100.0), &"SectionLabel")
		chance.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(chance)


func _cinema(choices: Array[String]) -> void:
	var stage := CanvasLayer.new()
	stage.layer = 40
	add_child(stage)
	var show := CrateReel.new()
	show.accent = reel.accent
	show.collection = str(DropCatalog.PACKS[pack][0])
	show.pictures = reel.pictures
	stage.add_child(show)
	show.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var skip := UIFactory.button("Skip reveal")
	show.add_child(skip)
	skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	skip.position -= Vector2(28, 24)
	skip.pressed.connect(show.skip)
	skip.grab_focus()
	show.finished.connect(func() -> void:
		stage.queue_free()
		reel.start(choices, _reward, true))
	show.start(choices, _reward, false)


func _try_reward() -> void:
	if "/" in _reward:
		go(&"armoury", {"item": _reward})
	else:
		go(&"locker", {"item": _reward, "body": state["last_body"]})
