extends CareerPage
## Fitting room previews do not edit the equipped look.
const Shot := preload("res://scenes/career_hub/pages/portrait.gd")
const NAMES := ["Clip House", "Side Street", "Pace", "Frame Lab", "Afterhours", "Atelier 01", "Team Supply"]
var cat := CharacterCatalog.shared()
var state: Dictionary
var look: CharacterAppearance
var store := "Streetwear"
var selected := ""
var busy := false
var balance: Label
var feedback: Label
var rack: VBoxContainer
var fitting: VBoxContainer


func get_page_title() -> String:
	return "Shopping"


func build_page() -> void:
	if add_no_career_notice():
		return
	state = CareerCloset.read(career().repo, career().human_player_id)
	look = CareerCloset.appearance(state, CareerCloset.LIFE)
	var bodies := CareerCloset.bodies(CareerCloset.LIFE)
	var body := str(args.get("body", look.body))
	if look.body != body and bodies.has(body):
		look = CharacterWardrobe.default_appearance(cat, body)
	var top := UIFactory.hbox(14)
	add_child(top)
	top.add_child(UIFactory.label("FITTING ROOM", &"Kicker"))
	var picker := OptionButton.new()
	for id: String in bodies:
		picker.add_item(cat.display_name(id))
	picker.select(bodies.find(look.body))
	picker.item_selected.connect(func(i: int) -> void:
		if not busy:
			look = CharacterWardrobe.default_appearance(cat, bodies[i])
			_show_store(store))
	top.add_child(picker)
	top.add_child(UIFactory.expand_spacer())
	top.add_child(link("My wardrobe", &"wardrobe", {}))
	balance = UIFactory.label("", &"AccentLabel")
	top.add_child(balance)
	var row := UIFactory.hbox(16)
	add_child(row)
	var nav := UIFactory.card(row, "Stores")
	nav.size_flags_horizontal = Control.SIZE_FILL
	nav.custom_minimum_size.x = 205
	for label: String in CareerCloset.STORES:
		var b := UIFactory.button(label, &"SidebarButton")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		b.custom_minimum_size.y = 46
		b.pressed.connect(_show_store.bind(label))
		nav.add_child(b)
	rack = UIFactory.vbox(12)
	rack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(rack)
	fitting = UIFactory.card(row)
	fitting.size_flags_stretch_ratio = 0.85
	feedback = UIFactory.label("", &"WarningLabel", true)
	add_child(feedback)
	_show_store(store)


func _clear(box: Control) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _show_store(label: String) -> void:
	if busy:
		return
	store = label
	for node: Node in find_children("*", "Button", true, false):
		if node is Button and (node as Button).theme_type_variation == &"SidebarButton":
			(node as Button).set_pressed_no_signal((node as Button).text == store)
	_clear(rack)
	feedback.text = ""
	balance.text = "Balance   " + CareerCatalog.format_money(career().repo.player_balance(career().human_player_id))
	var list := UIFactory.card(rack, NAMES[CareerCloset.STORES.find(store)])
	list.add_child(UIFactory.label(store.to_upper(), &"Kicker"))
	var first := ""
	for id: String in cat.items:
		if CareerCloset.shop(id) != store or not CareerCloset.available(look.body, id) or CareerCloset.starter(look.body, id):
			continue
		if first.is_empty():
			first = id
		var line := UIFactory.hbox(10)
		list.add_child(line)
		var b := UIFactory.button(cat.display_name(id))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_preview.bind(id))
		line.add_child(b)
		line.add_child(UIFactory.label("Owned" if _owned(id) else CareerCatalog.format_money(CareerCloset.cost(id)), &"AccentLabel"))
	if first.is_empty():
		list.add_child(UIFactory.label("No compatible stock for this body in the installed packs.", &"MutedLabel", true))
	_preview(first)


func _owned(id: String) -> bool:
	return CareerCloset.owns(state, CareerCloset.LIFE, look.body, id)


func _preview(id: String) -> void:
	if busy:
		return
	selected = id
	_clear(fitting)
	var trial := look.duplicate_appearance()
	var focus := "full"
	if not id.is_empty():
		CharacterWardrobe.equip(cat, trial, id)
		focus = str(cat.item(id)["slot"])
		if focus in ["upper_body", "outerwear"]:
			focus = "full"
	fitting.add_child(UIFactory.label(cat.display_name(id) if not id.is_empty() else "Your look", &"CardTitleLabel"))
	var image := Shot.add_to(fitting, trial, focus)
	image.custom_minimum_size.y = 380
	if id.is_empty():
		return
	if _owned(id):
		fitting.add_child(link("Try in wardrobe", &"wardrobe", {"item": id, "body": trial.body}))
	else:
		var buy := UIFactory.button("Buy   " + CareerCatalog.format_money(CareerCloset.cost(id)), &"PrimaryAction")
		buy.pressed.connect(_purchase)
		fitting.add_child(buy)


func _purchase() -> void:
	if busy or selected.is_empty():
		return
	busy = true
	var problem := str(await career().act(&"closet", ["buy", look.body, selected]))
	if not is_inside_tree():
		return
	busy = false
	if not problem.is_empty():
		feedback.text = problem
		SoundPlayer.play_ui(&"ui_denied")
		return
	var id := selected
	state = CareerCloset.read(career().repo, career().human_player_id)
	_show_store(store)
	_preview(id)
	feedback.text = cat.display_name(id) + " added to your wardrobe."
	SoundPlayer.play_ui(&"ui_buy")
