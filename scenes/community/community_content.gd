extends Control
## Community Content: put your own maps, tactics and world databases in one file to pass on, and
## install, update or take out packs other people made ([ContentLibrary], [ContentPack]).

const KIND_NAMES: Dictionary[String, String] = {ContentPack.MAP: "MAPS", ContentPack.TACTIC: "TACTICS", ContentPack.WORLD: "WORLD DATABASES"}

## Tests give the screen a library of their own before it enters the tree.
var library: ContentLibrary
var message: Label
var name_edit: LineEdit
var author_edit: LineEdit
var description_edit: LineEdit
## Ticks of the player's own content and of the opened pack, by item key.
var share_boxes: Dictionary[String, CheckBox] = {}
var install_boxes: Dictionary[String, CheckBox] = {}
var opened: ContentPack

var _share_list: VBoxContainer
var _pack_view: VBoxContainer
var _installed_list: VBoxContainer
var _save_dialog: FileDialog
var _open_dialog: FileDialog
var _confirm: ConfirmationDialog
var _confirmed: Callable
var _back: Button


func _ready() -> void:
	if library == null:
		library = ContentLibrary.new()
	_build()
	refresh()
	_back.grab_focus.call_deferred()


func refresh() -> void:
	_show_shareable()
	_show_pack()
	_show_installed()


## Writes the ticked content to [param path].
func export_pack(path: String) -> String:
	var result := library.make(path, name_edit.text, author_edit.text, description_edit.text, _ticked(share_boxes))
	var error := str(result["error"])
	if error.is_empty():
		var pack := result["pack"] as ContentPack
		_say("Saved %s, version %d, with %s to %s." % [pack.name, pack.version, _count(pack.items.size()), path])
	else:
		_say("Not saved: %s." % error)
	return error


## Reads the pack at [param path] and shows what is in it. Nothing is installed yet.
func open_pack(path: String) -> bool:
	var errors: Array[String] = []
	opened = ContentPack.open(path, errors)
	_say("" if opened != null else "%s: %s." % [path.get_file(), errors[0]])
	_show_pack()
	return opened != null


## Installs what is ticked of the opened pack.
func install_pack() -> Dictionary:
	var keys := _ticked(install_boxes)
	var result := library.install(opened, keys)
	library.prepare_maps(keys, self)
	var done := result["installed"] as Array
	var lines: Array[String] = ["Installed %s." % _count(done.size()) if not done.is_empty() else "Nothing was installed."]
	lines.append_array(result["problems"] as Array)
	refresh()
	_say("\n".join(lines))
	return result


func remove_pack(pack_id: String) -> void:
	var name := str(library.installed[pack_id]["name"])
	var error := library.remove(pack_id)
	refresh()
	_say("Took out %s." % name if error.is_empty() else "%s: %s." % [name, error])


func _ticked(boxes: Dictionary[String, CheckBox]) -> Array[String]:
	var keys: Array[String] = []
	for key: String in boxes:
		if boxes[key].button_pressed:
			keys.append(key)
	return keys


func _say(text: String) -> void:
	message.text = text


static func _count(number: int) -> String:
	return "1 item" if number == 1 else "%d items" % number


# --- lists ---------------------------------------------------------------------------------------

func _show_shareable() -> void:
	var kept := _ticked(share_boxes)
	share_boxes.clear()
	_clear(_share_list)
	var all := library.shareable()
	if all.is_empty():
		_share_list.add_child(UIFactory.label("Nothing to share yet. Maps and tactics come from the Creation Studio, worlds from the Database Editor.", &"MutedLabel", true))
	for kind: String in ContentPack.KINDS:
		var of_kind := all.filter(func(entry: Dictionary) -> bool: return entry["kind"] == kind)
		if of_kind.is_empty():
			continue
		_share_list.add_child(UIFactory.label(KIND_NAMES[kind], &"SectionLabel"))
		for entry: Dictionary in of_kind:
			var problem := str(entry["problem"])
			var box := _tick(_share_list, "%s  ·  %s" % [entry["name"], entry["detail"] if problem.is_empty() else problem], kept.has(entry["key"]))
			box.disabled = not problem.is_empty()
			share_boxes[str(entry["key"])] = box


func _show_pack() -> void:
	install_boxes.clear()
	_clear(_pack_view)
	if opened == null:
		_pack_view.add_child(UIFactory.label("Open a .%s file someone gave you. You see what is in it before anything is installed." % ContentPack.EXTENSION, &"MutedLabel", true))
		return
	_pack_view.add_child(UIFactory.label("%s  ·  version %d%s" % [opened.name, opened.version, "" if opened.author.is_empty() else "  ·  by %s" % opened.author], &"", true))
	if not opened.description.is_empty():
		_pack_view.add_child(UIFactory.label(opened.description, &"MutedLabel", true))
	var states := library.inspect(opened)
	for item: ContentPack.Item in opened.items:
		var state := states[item.key()]
		var kind := str(state["state"])
		var box := _tick(_pack_view, "%s  ·  %s" % [item.name, KIND_NAMES[item.kind].to_lower().trim_suffix("s")], kind in [ContentLibrary.NEW, ContentLibrary.NEWER])
		box.disabled = kind in [ContentLibrary.BLOCKED, ContentLibrary.SAME]
		install_boxes[item.key()] = box
		_pack_view.add_child(UIFactory.label("      " + str(state["note"]),
			&"WarningLabel" if kind in [ContentLibrary.BLOCKED, ContentLibrary.DIFFERENT] else &"MutedLabel", true))
	var button := UIFactory.button("Install what is ticked", &"AccentButton")
	button.pressed.connect(func() -> void: install_pack())
	_pack_view.add_child(button)


func _show_installed() -> void:
	_clear(_installed_list)
	if library.installed.is_empty():
		_installed_list.add_child(UIFactory.label("No packs installed.", &"MutedLabel"))
	for pack_id: String in library.installed:
		var pack := library.installed[pack_id]
		var row := UIFactory.hbox(12)
		var text := UIFactory.label("%s  ·  version %d  ·  %s" % [pack["name"], int(pack["version"]), _count((pack["items"] as Dictionary).size())], &"", true)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		var button := UIFactory.button("Take out")
		button.pressed.connect(_ask_removal.bind(pack_id))
		row.add_child(button)
		_installed_list.add_child(row)


func _ask_removal(pack_id: String) -> void:
	var plan := library.removal(pack_id)
	var goes := plan["delete"] as Array
	var stays := plan["keep"] as Array
	_confirm.dialog_text = "Take out %s?%s%s" % [library.installed[pack_id]["name"],
		"" if goes.is_empty() else "\n\nThis deletes: %s." % ", ".join(goes),
		"" if stays.is_empty() else "\n\nStays, because you changed it, another pack has it too, or it is already gone: %s." % ", ".join(stays)]
	_confirmed = remove_pack.bind(pack_id)
	_confirm.popup_centered()


# --- building ------------------------------------------------------------------------------------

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
	header.add_child(UIFactory.label("Community Content", &"HeaderLabel"))
	header.add_child(UIFactory.expand_spacer())
	_back = UIFactory.button("◂  Main Menu")
	_back.pressed.connect(func() -> void: App.go_to(App.SCENE_MAIN_MENU))
	header.add_child(_back)
	column.add_child(header)
	message = UIFactory.label("", &"WarningLabel", true)
	column.add_child(message)
	var halves := UIFactory.hbox(24)
	halves.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(halves)
	_build_share(_scrolled(halves))
	_build_install(_scrolled(halves))
	_save_dialog = _dialog("Save a content pack", FileDialog.FILE_MODE_SAVE_FILE, export_pack)
	_open_dialog = _dialog("Open a content pack", FileDialog.FILE_MODE_OPEN_FILE, open_pack)
	_confirm = ConfirmationDialog.new()
	_confirm.title = "Take out a pack"
	_confirm.ok_button_text = "Take out"
	_confirm.dialog_autowrap = true
	_confirm.min_size = Vector2i(560, 200)
	_confirm.confirmed.connect(func() -> void: _confirmed.call())
	add_child(_confirm)


func _build_share(parent: VBoxContainer) -> void:
	var card := UIFactory.card(parent, "Share yours")
	card.add_child(UIFactory.label("Tick what goes in the pack. Tactics and worlds bring the maps of yours they need along.", &"MutedLabel", true))
	_share_list = UIFactory.vbox(6)
	card.add_child(_share_list)
	card.add_child(HSeparator.new())
	name_edit = _line(card, "Name of the pack", ContentPack.MAX_NAME)
	author_edit = _line(card, "Made by", ContentPack.MAX_NAME)
	description_edit = _line(card, "What it is", ContentPack.MAX_TEXT)
	name_edit.text_changed.connect(_on_name_changed)
	var button := UIFactory.button("Save the pack…", &"AccentButton")
	button.pressed.connect(func() -> void:
		_save_dialog.current_file = "%s.%s" % [name_edit.text.strip_edges().validate_filename(), ContentPack.EXTENSION]
		_save_dialog.popup_centered_ratio())
	card.add_child(button)


func _build_install(parent: VBoxContainer) -> void:
	var card := UIFactory.card(parent, "Install someone else's")
	var button := UIFactory.button("Open a pack…")
	button.pressed.connect(func() -> void: _open_dialog.popup_centered_ratio())
	card.add_child(button)
	_pack_view = UIFactory.vbox(8)
	card.add_child(_pack_view)
	_installed_list = UIFactory.vbox(8)
	UIFactory.card(parent, "Installed packs").add_child(_installed_list)


## A pack made before under the same name fills in the rest.
func _on_name_changed(text: String) -> void:
	var before := library.made_as(text)
	if before.is_empty():
		return
	if author_edit.text.is_empty():
		author_edit.text = str(before["author"])
	if description_edit.text.is_empty():
		description_edit.text = str(before["description"])


func _scrolled(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var column := UIFactory.vbox(18)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	return column


func _dialog(title: String, mode: FileDialog.FileMode, chosen: Callable) -> FileDialog:
	var dialog := FileDialog.new()
	dialog.title = title
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = mode
	dialog.filters = PackedStringArray(["*.%s ; Frag to Fame content packs" % ContentPack.EXTENSION])
	dialog.file_selected.connect(func(path: String) -> void: chosen.call(path))
	add_child(dialog)
	return dialog


func _line(parent: Control, caption: String, longest: int) -> LineEdit:
	parent.add_child(UIFactory.label(caption, &"MutedLabel"))
	var edit := LineEdit.new()
	edit.max_length = longest
	parent.add_child(edit)
	return edit


func _tick(parent: Control, text: String, on: bool) -> CheckBox:
	var box := CheckBox.new()
	box.text = text
	box.button_pressed = on
	box.clip_text = true
	box.tooltip_text = text
	parent.add_child(box)
	return box


static func _clear(parent: Control) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputActions.PAUSE_MENU):
		App.go_to(App.SCENE_MAIN_MENU)
		get_viewport().set_input_as_handled()
