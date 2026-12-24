extends Control
## Player careers or manager careers, one kind at a time: continue one or start a new one from a world database.

signal career_opened(save_id: String)

var saves_box: VBoxContainer
var status_label: Label
## New-career form fields (exposed for tests).
var career_name_edit: LineEdit
var first_name_edit: LineEdit
var last_name_edit: LineEdit
var nickname_edit: LineEdit
## "player" or "manager" ([method choose_kind]), and the fields only a manager has.
var kind: String = "player"
var kind_buttons: Dictionary[String, Button] = {}
var start_option: OptionButton
var new_club: NewClubForm
var background_option: OptionButton
var club_option: OptionButton
var nation_option: OptionButton
var role_option: OptionButton
var difficulty_option: OptionButton
var age_spin: SpinBox
var create_button: Button
var back_button: Button
## Joining a friend's career.
var join_panel: JoinCareerPanel

const KIND_TEXT: Dictionary[String, String] = {
	"player": "You are the one at the keyboard. Play matchmaking to be noticed, pass a trial, sign for a professional team and win events. When you have had enough of playing, become a manager in the same world.",
	"manager": "You run the club: sign players, pick the five, decide how they play and train, and lead them on match day. You do not play the matches yourself.",
}
## How a manager starts.
const TAKE_OVER: int = 0
const START_CLUB: int = 1
const FIND_JOB: int = 2
const PLAYER_AGES: Vector3i = Vector3i(16, 30, 18)
const MANAGER_AGES: Vector3i = Vector3i(21, 60, 35)

var _nation_ids: Array[String] = []
var _club_ids: Array[String] = []
var _kind_note: Label
var _background_note: Label
var _database_option: OptionButton
var _database_paths: Array[String] = []
var _import_dialog: FileDialog
var _replace_dialog: ConfirmationDialog
var _replacement_source: String
var _restore_button: Button
## Save id → its Manage menu, and the question being asked about one.
var manage_buttons: Dictionary[String, MenuButton] = {}
var manage_dialog: ConfirmationDialog
var name_edit: LineEdit


func _ready() -> void:
	_build()
	refresh_saves()
	status_label.text = App.career_notice
	App.career_notice = ""


func refresh_saves() -> void:
	for child: Node in saves_box.get_children():
		child.queue_free()
	var saves := App.career_saves.list_saves().filter(func(summary: Dictionary) -> bool: return str(summary["career"]) == kind)
	if saves.is_empty():
		saves_box.add_child(UIFactory.label("No %s careers yet: start one on the right." % kind, &"MutedLabel", true))
		return
	for summary: Dictionary in saves:
		var row := UIFactory.hbox(12)
		var info := UIFactory.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(UIFactory.label(str(summary["name"]), &"CardTitleLabel"))
		var detail := "%s · %s" % [str(summary["human"]), GameDate.format(int(summary["current_day"]))]
		if not str(summary["error"]).is_empty():
			detail = str(summary["error"])
		if int(summary["schema"]) > CareerSchema.CURRENT_VERSION:
			detail = "Made by a newer version of the game"
		info.add_child(UIFactory.label(detail, &"MutedLabel"))
		row.add_child(info)
		var open := UIFactory.button("Continue", &"AccentButton")
		open.pressed.connect(continue_career.bind(str(summary["save_id"])))
		row.add_child(open)
		row.add_child(_manage(summary))
		saves_box.add_child(row)


## What else can be done with a save: another name, its latest backup, or the recycle bin.
func _manage(summary: Dictionary) -> MenuButton:
	var id := str(summary["save_id"])
	var menu := MenuButton.new()
	menu.text = "Manage"
	menu.flat = false
	var popup := menu.get_popup()
	for title: String in ["Rename", "Go back to the latest backup", "Delete"]:
		popup.add_item(title)
	popup.set_item_disabled(0, not str(summary["error"]).is_empty())
	popup.set_item_disabled(1, App.career_saves.backups(id).is_empty())
	popup.index_pressed.connect(func(index: int) -> void: ask(id, str(summary["name"]), index))
	manage_buttons[id] = menu
	return menu


## Asks before anything happens to a save ([param what]: 0 rename, 1 backup, 2 delete).
func ask(save_id: String, save_name: String, what: int) -> void:
	if is_instance_valid(manage_dialog):
		manage_dialog.queue_free()
	manage_dialog = ConfirmationDialog.new()
	manage_dialog.title = ["Rename the career", "Go back to the latest backup?", "Delete this career?"][what]
	manage_dialog.ok_button_text = ["Rename", "Go back", "Delete"][what]
	if what == 0:
		name_edit = LineEdit.new()
		name_edit.text = save_name
		name_edit.max_length = 60
		name_edit.custom_minimum_size.x = 360
		manage_dialog.add_child(name_edit)
		manage_dialog.register_text_enter(name_edit)
	else:
		manage_dialog.dialog_text = ("\"%s\" goes back to its latest backup. What happened since then is set aside in the save's folder." if what == 1
			else "\"%s\" and its backups go to the recycle bin of this computer.") % save_name
	manage_dialog.confirmed.connect(func() -> void: manage(save_id, what, name_edit.text if what == 0 else ""))
	add_child(manage_dialog)
	manage_dialog.popup_centered(Vector2i(460, 0))
	if what == 0:
		name_edit.grab_focus()
	else:
		manage_dialog.get_cancel_button().grab_focus()


## Carries it out. Returns "" or the problem shown.
func manage(save_id: String, what: int, save_name: String = "") -> String:
	var problem := ""
	if App.has_career() and App.career.save_id == save_id:
		App.close_career()
	match what:
		0:
			problem = App.career_saves.rename(save_id, save_name)
		1:
			problem = App.career_saves.restore_latest_backup(save_id)
		2:
			problem = App.career_saves.delete(save_id)
	_show_error(problem if not problem.is_empty() else ["", "The backup is in place: press Continue.", "The career is in the recycle bin."][what])
	refresh_saves()
	return problem


## Opens a saved career and goes to the Career Hub. Returns "" or the error shown.
func continue_career(save_id: String) -> String:
	var error := App.load_career(save_id)
	if not error.is_empty():
		_show_error("Could not open the career: %s" % error, save_id)
		return error
	career_opened.emit(save_id)
	App.go_to(App.SCENE_CAREER_HUB)
	return ""


## Creates a career from the form. Returns "" or the error shown.
func create_career() -> String:
	var profile := form_profile()
	status_label.text = "Starting the career…"
	var database_path := _database_paths[_database_option.selected] if _database_option.selected >= 0 else ""
	var error := App.new_career(career_name_edit.text, profile, database_path)
	if not error.is_empty():
		_show_error(error)
		return error
	career_opened.emit(App.career.save_id)
	App.go_to(App.SCENE_CAREER_HUB)
	return ""


func is_manager() -> bool:
	return kind == "manager"


## Shows the careers and the new-career form of one kind.
func choose_kind(wanted: String) -> void:
	kind = wanted
	App.career_kind = wanted
	refresh_saves()
	_show_kind()


func form_profile() -> Dictionary:
	if is_manager():
		var profile := {"career": "manager", "first_name": first_name_edit.text, "last_name": last_name_edit.text,
			"nation_id": _nation_ids[nation_option.selected] if nation_option.selected >= 0 else "",
			"background": HumanManager.BACKGROUNDS.keys()[background_option.selected], "age": int(age_spin.value),
			"organisation_id": _club_ids[club_option.selected] if start_option.selected == TAKE_OVER and club_option.selected >= 0 else ""}
		if start_option.selected == START_CLUB:
			profile["new_club"] = new_club.values()
		return profile
	return {
		"first_name": first_name_edit.text,
		"last_name": last_name_edit.text,
		"nickname": nickname_edit.text,
		"nation_id": _nation_ids[nation_option.selected] if nation_option.selected >= 0 else "",
		"preferred_role": CareerCatalog.ROLES[role_option.selected] if role_option.selected >= 0 else &"",
		"difficulty": CareerCatalog.DIFFICULTIES.keys()[difficulty_option.selected] if difficulty_option.selected >= 0 else &"",
		"age": int(age_spin.value),
	}


func _show_error(text: String, save_id: String = "") -> void:
	status_label.text = text
	if is_instance_valid(_restore_button):
		_restore_button.queue_free()
		_restore_button = null
	if not save_id.is_empty() and not App.career_saves.backups(save_id).is_empty():
		_restore_button = UIFactory.button("Restore the latest backup")
		_restore_button.pressed.connect(func() -> void:
			var problem := App.career_saves.restore_latest_backup(save_id)
			_show_error("Backup restored — press Continue again." if problem.is_empty() else problem,
				"" if problem.is_empty() else save_id)
			if problem.is_empty():
				refresh_saves())
		status_label.get_parent().add_child(_restore_button)


func _build() -> void:
	var background := PanelContainer.new()
	background.theme_type_variation = &"BackgroundPanel"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 48)
	add_child(margin)
	var column := UIFactory.vbox(18)
	margin.add_child(column)
	var header := UIFactory.hbox(16)
	header.add_child(UIFactory.label("CAREERS", &"HeaderLabel"))
	header.add_child(UIFactory.expand_spacer())
	back_button = UIFactory.button("◂  Main Menu")
	back_button.pressed.connect(func() -> void: App.go_to(App.SCENE_MAIN_MENU))
	header.add_child(back_button)
	column.add_child(header)
	status_label = UIFactory.label("", &"WarningLabel", true)
	column.add_child(status_label)
	kind = App.career_kind
	var kinds := UIFactory.hbox(12)
	column.add_child(kinds)
	for entry: Array in [["player", "Player Career"], ["manager", "Manager Career"]]:
		var button := UIFactory.button(str(entry[1]), &"MenuButtonLarge")
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(choose_kind.bind(str(entry[0])))
		kinds.add_child(button)
		kind_buttons[str(entry[0])] = button
	_kind_note = UIFactory.label("", &"", true)
	column.add_child(_kind_note)

	var row := UIFactory.hbox(24)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(row)
	var saves_card := UIFactory.card(row, "Continue a career")
	saves_box = UIFactory.vbox(10)
	saves_card.add_child(saves_box)

	saves_card.add_child(UIFactory.expand_spacer())
	join_panel = JoinCareerPanel.new()
	saves_card.add_child(join_panel)

	var form := UIFactory.card(row, "New career")
	form.add_child(UIFactory.label("Each career has a world of its own.", &"MutedLabel", true))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 16)
	grid.add_theme_constant_override(&"v_separation", 8)
	form.add_child(grid)
	career_name_edit = _line(grid, "Career name", "My career")
	first_name_edit = _line(grid, "First name", "")
	last_name_edit = _line(grid, "Last name", "")
	nickname_edit = _line(grid, "Nickname", "")
	nation_option = _option(grid, "Nationality")
	var nations := CareerCatalog.NATIONS.keys()
	nations.sort_custom(func(a: String, b: String) -> bool: return CareerCatalog.nation_name(a) < CareerCatalog.nation_name(b))
	for nation_id: String in nations:
		_nation_ids.append(nation_id)
		nation_option.add_item(CareerCatalog.nation_name(nation_id))
	nation_option.select(_nation_ids.find("gb"))
	role_option = _option(grid, "Preferred role")
	for role: StringName in CareerCatalog.ROLES:
		role_option.add_item(CareerCatalog.role_name(role))
	role_option.select(0)
	difficulty_option = _option(grid, "Career difficulty")
	for difficulty: StringName in CareerCatalog.DIFFICULTIES:
		difficulty_option.add_item(CareerCatalog.DIFFICULTY_NAMES[difficulty])
	difficulty_option.select(1)
	grid.add_child(UIFactory.label("Age", &"MutedLabel"))
	age_spin = SpinBox.new()
	age_spin.min_value = 16
	age_spin.max_value = 30
	age_spin.value = 18
	grid.add_child(age_spin)
	background_option = _option(grid, "Background")
	for origin: String in HumanManager.BACKGROUNDS:
		background_option.add_item(str(HumanManager.BACKGROUNDS[origin][0]))
	_database_option = _option(grid, "World database")
	start_option = _option(grid, "You start by")
	for choice: String in ["Taking over a club", "Starting your own club", "Looking for a job"]:
		start_option.add_item(choice)
	start_option.item_selected.connect(func(_index: int) -> void: _show_kind())
	club_option = _option(grid, "Club")
	new_club = NewClubForm.new()
	new_club.choose_region(CareerCatalog.nation_region("gb"))
	form.add_child(new_club)
	_background_note = UIFactory.label("", &"MutedLabel", true)
	form.add_child(_background_note)
	nation_option.item_selected.connect(func(index: int) -> void: new_club.choose_region(CareerCatalog.nation_region(_nation_ids[index])))
	background_option.item_selected.connect(func(_index: int) -> void: _show_background())
	_database_option.item_selected.connect(func(_index: int) -> void: _refresh_clubs())
	var import_button := UIFactory.button("Import world template")
	form.add_child(import_button)
	_import_dialog = FileDialog.new()
	_import_dialog.title = "Import a world template"
	_import_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_import_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_import_dialog.filters = PackedStringArray(["*.f2fdb ; Frag to Fame world templates"])
	add_child(_import_dialog)
	import_button.pressed.connect(func() -> void: _import_dialog.popup_centered_ratio())
	_import_dialog.file_selected.connect(func(path: String) -> void: _import_world(path))
	_replace_dialog = ConfirmationDialog.new()
	_replace_dialog.title = "Replace imported world template?"
	_replace_dialog.confirmed.connect(func() -> void: _import_world(_replacement_source, true))
	add_child(_replace_dialog)
	_refresh_databases()
	_show_kind()
	create_button = UIFactory.button("Create career", &"AccentButton")
	create_button.pressed.connect(func() -> void: create_career())
	form.add_child(create_button)


func _refresh_databases(selected_path: String = "") -> void:
	_database_option.clear()
	_database_paths.clear()
	for entry: Dictionary in App.career_saves.databases.list():
		if not str(entry["error"]).is_empty():
			continue
		_database_paths.append(str(entry["path"]))
		_database_option.add_item(str(entry["name"]) + ("  ·  version %d" % entry["version"] if int(entry["version"]) > 0 else ""))
	var selected := _database_paths.find(selected_path)
	if selected < 0:
		selected = _database_paths.find(WorldDatabases.default_path())
	if selected >= 0:
		_database_option.select(selected)
	_refresh_clubs()


## Shows the fields that belong to the chosen kind of career.
func _show_kind() -> void:
	var managing := is_manager()
	for field: Control in [nickname_edit, role_option, difficulty_option]:
		_show_field(field, not managing)
	for field: Control in [background_option, start_option]:
		_show_field(field, managing)
	_show_field(club_option, managing and start_option.selected == TAKE_OVER)
	new_club.visible = managing and start_option.selected == START_CLUB
	for id: String in kind_buttons:
		kind_buttons[id].theme_type_variation = &"PrimaryAction" if id == kind else &"MenuButtonLarge"
	_kind_note.text = KIND_TEXT[kind]
	var ages := MANAGER_AGES if managing else PLAYER_AGES
	if int(age_spin.max_value) != ages.y:
		age_spin.min_value = ages.x
		age_spin.max_value = ages.y
		age_spin.value = ages.z
	_show_background()


func _show_background() -> void:
	_background_note.visible = is_manager()
	_background_note.text = str((HumanManager.BACKGROUNDS.values()[background_option.selected] as Array)[1])


static func _show_field(field: Control, shown: bool) -> void:
	field.visible = shown
	(field.get_parent().get_child(field.get_index() - 1) as Control).visible = shown


## The clubs of the chosen world, highest tier first.
func _refresh_clubs() -> void:
	club_option.clear()
	_club_ids.clear()
	if _database_option.selected < 0:
		return
	var errors: Array[String] = []
	var world := App.career_saves.databases.open_database(_database_paths[_database_option.selected], errors)
	if world == null:
		return
	var clubs := world.organisation_rows()
	world.close()
	clubs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["tier"]) < int(b["tier"]) if int(a["tier"]) != int(b["tier"]) else str(a["name"]) < str(b["name"]))
	for club: Dictionary in clubs:
		_club_ids.append(str(club["id"]))
		club_option.add_item("%s · %s · %s" % [club["name"], CareerCatalog.tier_name(int(club["tier"])), CareerCatalog.region_name(str(club["region_id"]))])


func _import_world(path: String, confirmed: bool = false) -> void:
	var result := App.career_saves.databases.import_database(path, confirmed)
	if bool(result["requires_confirmation"]):
		_replacement_source = path
		_replace_dialog.dialog_text = "Replace '%s' (version %d) with version %d for future careers? The previous file is kept as a backup." % [
			result["name"], result["old_version"], result["version"]]
		_replace_dialog.popup_centered()
	elif not str(result["error"]).is_empty():
		_show_error(str(result["error"]))
	else:
		_refresh_databases(str(result["path"]))
		_show_error("Imported %s." % result["name"])


func _line(grid: GridContainer, caption: String, value: String) -> LineEdit:
	grid.add_child(UIFactory.label(caption, &"MutedLabel"))
	var edit := LineEdit.new()
	edit.text = value
	edit.max_length = 24
	edit.custom_minimum_size.x = 280
	grid.add_child(edit)
	return edit


func _option(grid: GridContainer, caption: String) -> OptionButton:
	grid.add_child(UIFactory.label(caption, &"MutedLabel"))
	var option := OptionButton.new()
	grid.add_child(option)
	return option
