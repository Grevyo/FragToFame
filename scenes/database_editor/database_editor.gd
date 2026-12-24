extends Control
## Database Editor: makes the worlds careers start from. Works on drafts ([WorldDbDraft]); publishing
## puts a finished one in the library the new-career screen offers.

const PAGES: Dictionary[StringName, String] = {&"overview": "Overview", &"organisations": "Organisations", &"players": "Players", &"competitions": "Competitions"}

## Replaceable for tests.
var library := WorldDatabases.new()
var draft_dir: String = WorldDbDraft.DRAFT_DIR
var draft: WorldDbDraft = null
var page_id: StringName = &""
var records: RecordsPage = null
var overview_form: RecordForm = null
var message: Label
## The start screen's fields.
var source_option: OptionButton
var name_edit: LineEdit
var author_edit: LineEdit

var _title: Label
var _tabs: HBoxContainer
var _body: VBoxContainer
var _sources: Array[String] = []
## Ticks of the maps the world is played on, by map ID.
var map_boxes: Dictionary[String, CheckBox] = {}

var _export_dialog: FileDialog
var _confirm: ConfirmationDialog
var _to_delete: String = ""


func _ready() -> void:
	_build()
	show_drafts()


func _exit_tree() -> void:
	if draft != null:
		_keep()
		draft.close()


# --- Drafts ----------------------------------------------------------------------------------

## The start screen: drafts to continue and a form for a new one. False when an edit is refused.
func show_drafts() -> bool:
	if not _keep():
		return false
	if draft != null:
		draft.close()
		draft = null
	_clear()
	_title.text = "DATABASE EDITOR"
	var row := UIFactory.hbox(24)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(row)
	var found := UIFactory.card(row, "Your drafts")
	var drafts := WorldDbDraft.list(draft_dir)
	if drafts.is_empty():
		found.add_child(UIFactory.label("Nothing yet. Start one on the right.", &"MutedLabel", true))
	for entry: Dictionary in drafts:
		_draft_row(found, entry)
	_build_new(UIFactory.card(row, "New database"))
	return true


func open_draft(path: String) -> String:
	var opened := WorldDbDraft.new()
	var error := opened.open(path)
	if error.is_empty():
		draft = opened
		show_page(&"overview")
	_say(error)
	return error


## Starts a draft from the chosen source and opens it.
func create_draft() -> String:
	var errors: Array[String] = []
	var source_path := _sources[source_option.selected]
	var source: WorldDatabase = null
	if not source_path.is_empty():
		source = library.open_database(source_path, errors)
	if errors.is_empty():
		draft = WorldDbDraft.start(source, name_edit.text, author_edit.text, errors, draft_dir)
	if source != null:
		source.close()
	if draft != null:
		show_page(&"overview")
	_say("; ".join(errors))
	return "; ".join(errors)


func delete_draft(path: String) -> void:
	_say("" if DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK else "The draft could not be deleted.")
	show_drafts()


func _draft_row(parent: Control, entry: Dictionary) -> void:
	var row := UIFactory.hbox(12)
	var info := UIFactory.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UIFactory.label(str(entry["name"]), &"CardTitleLabel"))
	var broken := not str(entry["error"]).is_empty()
	info.add_child(UIFactory.label(str(entry["error"]) if broken else _counts(entry), &"MutedLabel", true))
	row.add_child(info)
	var open := UIFactory.button("Open", &"AccentButton")
	open.disabled = broken
	open.pressed.connect(func() -> void: open_draft(str(entry["path"])))
	row.add_child(open)
	var delete := UIFactory.button("Delete")
	delete.pressed.connect(func() -> void:
		_to_delete = str(entry["path"])
		_confirm.dialog_text = "Delete the draft %s? This cannot be undone. A published copy stays in your library." % entry["name"]
		_confirm.popup_centered())
	row.add_child(delete)
	parent.add_child(row)


func _build_new(card: Control) -> void:
	card.add_child(UIFactory.label("A database is the world a career starts in: its organisations, players and competitions. "
		+ "Start from a copy of one you have, or from nothing.", &"MutedLabel", true))
	var form := RecordForm.new()
	card.add_child(form)
	name_edit = form.line("name", "Name")
	author_edit = form.line("author", "Author")
	name_edit.text = "My world"
	_sources.clear()
	var choices: Array[Array] = []
	for entry: Dictionary in library.list():
		if str(entry["error"]).is_empty():
			_sources.append(str(entry["path"]))
			choices.append([str(entry["path"]), "A copy of %s" % entry["name"]])
	_sources.append("")
	choices.append(["", "Nothing: an empty world"])
	source_option = form.option("source", "Start from", choices)
	source_option.select(0)
	var create := UIFactory.button("Create", &"AccentButton")
	create.pressed.connect(func() -> void: create_draft())
	card.add_child(create)


# --- An open draft ---------------------------------------------------------------------------

func show_page(id: StringName) -> bool:
	if not _keep():
		return false
	_clear()
	page_id = id
	_title.text = draft.world.display_name().to_upper()
	for page: StringName in PAGES:
		var tab := UIFactory.button(PAGES[page], &"AccentButton" if page == id else &"")
		tab.pressed.connect(func() -> void: show_page(page))
		_tabs.add_child(tab)
	match id:
		&"organisations":
			records = DbOrganisationsPage.new(draft)
		&"players":
			records = DbPlayersPage.new(draft)
		&"competitions":
			records = DbCompetitionsPage.new(draft)
		_:
			_build_overview()
	if records != null:
		records.said.connect(_say)
		_body.add_child(records)
	return true


## Puts the draft in the library. Returns "" or why not.
func publish() -> String:
	if not _keep():
		return message.text
	var error := draft.publish(library)
	show_page(&"overview")
	_say(error if not error.is_empty() else "Published. You can choose it as the world database of a new career.")
	return error


func export_copy(path: String) -> String:
	if not _keep():
		return message.text
	var error := draft.export_to(path)
	_say(error if not error.is_empty() else "Saved to %s." % path)
	return error


func _build_overview() -> void:
	var row := UIFactory.hbox(24)
	_body.add_child(row)
	var about := UIFactory.card(row, "About")
	overview_form = RecordForm.new()
	overview_form.line("name", "Name")
	overview_form.line("author", "Author")
	overview_form.line("description", "Description")
	overview_form.fill({"name": draft.world.display_name(), "author": draft.world.meta_value("author"), "description": draft.world.meta_value("description")})
	about.add_child(overview_form)
	about.add_child(UIFactory.label(_counts(draft.world.summary()), &"MutedLabel"))
	var state := UIFactory.card(row, "Ready for a career?")
	var problems := draft.problems()
	if problems.is_empty():
		state.add_child(UIFactory.label("Yes. Clubs' homes, staff and amateurs that are missing are made up when a career starts.", &"", true))
	for problem: String in problems:
		state.add_child(UIFactory.label("•  " + problem, &"WarningLabel", true))
	var actions := UIFactory.hbox(12)
	var publish_button := UIFactory.button("Publish to my library", &"AccentButton")
	publish_button.disabled = not problems.is_empty()
	publish_button.pressed.connect(func() -> void: publish())
	actions.add_child(publish_button)
	var share := UIFactory.button("Save a copy to share")
	share.disabled = not problems.is_empty()
	share.pressed.connect(func() -> void:
		_export_dialog.current_file = "%s.%s" % [draft.world.display_name().validate_filename(), WorldDbSchema.FILE_EXTENSION]
		_export_dialog.popup_centered_ratio())
	actions.add_child(share)
	state.add_child(actions)
	_build_maps(UIFactory.card(_body, "Maps matches are played on"))


## Ticks for every map there is, and for those the world names but this computer does not have.
func _build_maps(card: VBoxContainer) -> void:
	map_boxes.clear()
	card.add_child(UIFactory.label("%d to %d maps, official ones or your own. With more than %d, that many are in play and the rest take turns resting, changing twice a year. A map of yours is on the list once it is saved in the Creation Studio with both spawns and a bombsite." % [
		CareerMaps.LEAST, CareerMaps.MOST, MapRotation.IN_PLAY], &"MutedLabel", true))
	var flow := HFlowContainer.new()
	card.add_child(flow)
	var pool := draft.map_pool()
	var names: Dictionary[String, String] = {}
	for entry: Dictionary in CareerMaps.available():
		names[str(entry["map_id"])] = str(entry["name"]) + ("" if bool(entry["official"]) else "  ·  yours")
	var stored := CareerMaps.parse(draft.world.meta_value(CareerMaps.META_KEY))
	for map_id: String in pool:
		if not names.has(map_id):
			names[map_id] = "%s  ·  not on this computer" % stored.get(map_id, map_id)
	for map_id: String in names:
		var box := CheckBox.new()
		box.text = names[map_id]
		box.button_pressed = pool.has(map_id)
		box.toggled.connect(func(on: bool) -> void:
			var error := draft.set_map(map_id, on)
			_say(error)
			if not error.is_empty():
				box.set_pressed_no_signal(not on))
		flow.add_child(box)
		map_boxes[map_id] = box


## Saves what is being edited. False when it is refused.
func _keep() -> bool:
	if draft == null:
		return true
	if records != null:
		return records.keep()
	if overview_form == null:
		return true
	var values := overview_form.values()
	var error := draft.describe(str(values["name"]), str(values["author"]), str(values["description"]))
	_say(error)
	return error.is_empty()


static func _counts(summary: Dictionary) -> String:
	var version := int(summary["version"])
	return "%d organisations  ·  %d players  ·  %d competitions  ·  %s" % [summary["organisations"], summary["players"], summary["competitions"],
		"version %d" % version if version > 0 else "not released yet"]


func _say(text: String) -> void:
	message.text = text


func _clear() -> void:
	records = null
	overview_form = null
	for box: Node in [_tabs, _body]:
		for child: Node in box.get_children():
			box.remove_child(child)
			child.queue_free()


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
	_title = UIFactory.label("", &"HeaderLabel")
	header.add_child(_title)
	header.add_child(UIFactory.expand_spacer())
	var drafts := UIFactory.button("All databases")
	drafts.pressed.connect(func() -> void: show_drafts())
	header.add_child(drafts)
	var back := UIFactory.button("◂  Main Menu")
	back.pressed.connect(func() -> void:
		if _keep():
			App.go_to(App.SCENE_MAIN_MENU))
	header.add_child(back)
	column.add_child(header)
	_tabs = UIFactory.hbox(10)
	column.add_child(_tabs)
	message = UIFactory.label("", &"WarningLabel", true)
	column.add_child(message)
	_body = UIFactory.vbox(18)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_body)
	_export_dialog = FileDialog.new()
	_export_dialog.title = "Save a copy to share"
	_export_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_export_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_export_dialog.filters = PackedStringArray(["*.%s ; Frag to Fame world databases" % WorldDbSchema.FILE_EXTENSION])
	_export_dialog.file_selected.connect(func(path: String) -> void: export_copy(path))
	add_child(_export_dialog)
	_confirm = ConfirmationDialog.new()
	_confirm.confirmed.connect(func() -> void: delete_draft(_to_delete))
	add_child(_confirm)
