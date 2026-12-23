class_name JoinCareerPanel
extends VBoxContainer
## "Join a friend" on the career select screen: the friend's address and code, and on the first visit the
## person to be in their world.

var address_edit: LineEdit
var code_edit: LineEdit
var port_edit: LineEdit
var join_button: Button
var status_label: Label
## Who to be, shown when the host does not know this game yet.
var human_box: VBoxContainer
var kind_option: OptionButton
var first_name_edit: LineEdit
var last_name_edit: LineEdit
var nation_option: OptionButton
var background_option: OptionButton
var club_option: OptionButton
var age_spin: SpinBox
var nickname_edit: LineEdit
var role_option: OptionButton
var difficulty_option: OptionButton

var _nation_ids: Array[String] = []
var _club_ids: Array[String] = []


func _init() -> void:
	add_theme_constant_override(&"separation", 8)
	add_child(UIFactory.label("JOIN A FRIEND", &"SectionLabel"))
	add_child(UIFactory.label("Be a player or a manager in a friend's career. They open it on their Friends page and give you their address and code.", &"MutedLabel", true))
	var row := UIFactory.hbox(8)
	add_child(row)
	address_edit = _line(row, "Address", 170)
	code_edit = _line(row, "Code", 120)
	port_edit = _line(row, "Port", 70)
	port_edit.text = str(CareerProtocol.DEFAULT_PORT)
	join_button = UIFactory.button("Join")
	join_button.pressed.connect(join)
	row.add_child(join_button)
	status_label = UIFactory.label("", &"WarningLabel", true)
	add_child(status_label)
	_build_human()


func _ready() -> void:
	CareerSync.needs_human.connect(_on_needs_human)
	CareerSync.left.connect(_on_left)


func _exit_tree() -> void:
	# Still at the door: nobody is waiting for an answer any more.
	if not CareerSync.is_guest() and not CareerSync.is_hosting():
		CareerSync.stop()


func join() -> void:
	human_box.hide()
	var address := address_edit.text.strip_edges()
	var code := code_edit.text.strip_edges()
	if address.is_empty() or code.is_empty():
		status_label.text = "Ask your friend for their address and code."
		return
	var port := int(port_edit.text) if port_edit.text.is_valid_int() else CareerProtocol.DEFAULT_PORT
	App.close_career()
	var err := CareerSync.join(address, code, port)
	status_label.text = "Knocking…" if err == OK else "That address does not work."


func _on_left(reason: String) -> void:
	human_box.hide()
	status_label.text = reason


func _on_needs_human(clubs: Array, problem: String) -> void:
	status_label.text = problem if not problem.is_empty() else "You are in. Who are you in this world?"
	human_box.show()
	club_option.clear()
	_club_ids.assign([""])
	club_option.add_item("None: wait for offers")
	for club: Variant in clubs:
		if club is Dictionary:
			var found := club as Dictionary
			_club_ids.append(str(found.get("id", "")))
			club_option.add_item("%s · %s · %s" % [found.get("name", ""), CareerCatalog.tier_name(int(found.get("tier", 4))),
				CareerCatalog.region_name(str(found.get("region_id", "")))])


func plays() -> bool:
	return kind_option.selected == 0


func profile() -> Dictionary:
	var found := {"career": "player" if plays() else "manager", "first_name": first_name_edit.text, "last_name": last_name_edit.text,
		"nation_id": _nation_ids[nation_option.selected], "age": int(age_spin.value)}
	if plays():
		return found.merged({"nickname": nickname_edit.text, "preferred_role": String(CareerCatalog.ROLES[role_option.selected]),
			"difficulty": String(CareerCatalog.DIFFICULTIES.keys()[difficulty_option.selected])})
	return found.merged({"background": HumanManager.BACKGROUNDS.keys()[background_option.selected],
		"organisation_id": _club_ids[club_option.selected] if club_option.selected >= 0 else ""})


## Shows what a player or a manager has to choose.
func show_kind() -> void:
	for field: Control in [nickname_edit, role_option, difficulty_option]:
		field.visible = plays()
	for field: Control in [background_option, club_option]:
		field.visible = not plays()
	age_spin.min_value = 16 if plays() else 21
	age_spin.max_value = 30 if plays() else 60
	age_spin.value = 18 if plays() else 35


func _build_human() -> void:
	human_box = UIFactory.vbox(8)
	human_box.hide()
	add_child(human_box)
	kind_option = OptionButton.new()
	kind_option.add_item("A player")
	kind_option.add_item("A manager")
	kind_option.item_selected.connect(func(_index: int) -> void: show_kind())
	human_box.add_child(kind_option)
	var names := UIFactory.hbox(8)
	human_box.add_child(names)
	first_name_edit = _line(names, "First name", 150)
	last_name_edit = _line(names, "Last name", 150)
	nickname_edit = _line(names, "Nickname", 120)
	age_spin = SpinBox.new()
	age_spin.prefix = "Age"
	names.add_child(age_spin)
	var choices := UIFactory.hbox(8)
	human_box.add_child(choices)
	nation_option = OptionButton.new()
	var nations := CareerCatalog.NATIONS.keys()
	nations.sort_custom(func(a: String, b: String) -> bool: return CareerCatalog.nation_name(a) < CareerCatalog.nation_name(b))
	for nation_id: String in nations:
		_nation_ids.append(nation_id)
		nation_option.add_item(CareerCatalog.nation_name(nation_id))
	nation_option.select(maxi(_nation_ids.find("gb"), 0))
	choices.add_child(nation_option)
	background_option = OptionButton.new()
	for origin: String in HumanManager.BACKGROUNDS:
		background_option.add_item(str(HumanManager.BACKGROUNDS[origin][0]))
	choices.add_child(background_option)
	role_option = OptionButton.new()
	for role: StringName in CareerCatalog.ROLES:
		role_option.add_item(CareerCatalog.role_name(role))
	choices.add_child(role_option)
	difficulty_option = OptionButton.new()
	for level: StringName in CareerCatalog.DIFFICULTIES:
		difficulty_option.add_item(String(level).capitalize())
	difficulty_option.select(maxi(CareerCatalog.DIFFICULTIES.keys().find(&"standard"), 0))
	choices.add_child(difficulty_option)
	club_option = OptionButton.new()
	club_option.clip_text = true
	club_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	human_box.add_child(club_option)
	var start := UIFactory.button("Start here", &"AccentButton")
	start.pressed.connect(func() -> void: CareerSync.client.create_human(profile()))
	human_box.add_child(start)
	show_kind()


static func _line(parent: Control, hint: String, width: float) -> LineEdit:
	var edit := LineEdit.new()
	edit.placeholder_text = hint
	edit.max_length = 64
	edit.custom_minimum_size.x = width
	parent.add_child(edit)
	return edit
