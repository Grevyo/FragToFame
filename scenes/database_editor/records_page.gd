class_name RecordsPage
extends HBoxContainer
## A searchable list of records beside the form of the one chosen. Changes are saved when another
## record, page or action is chosen, or with the Save button; what the draft refuses stays on
## screen with the reason. Pages for organisations, players and competitions fill in the `_` hooks.

## Something to tell the person ("" clears it).
signal said(text: String)
signal changed()

const LIST_WIDTH: float = 340.0

var draft: WorldDbDraft
var current_id: String = ""
var form: RecordForm
var search_edit: LineEdit
var list: ItemList
var save_button: Button
var remove_button: Button
var details: VBoxContainer
var _ids: Array[String] = []
var _dirty: bool = false
## Edits below the form not saved yet, in the order they were made: key → Callable returning "" or why not.
var _pending: Dictionary[String, Callable] = {}
var _editor: Control
var _confirm: ConfirmationDialog


func _init(world_draft: WorldDbDraft) -> void:
	draft = world_draft
	add_theme_constant_override(&"separation", 24)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := UIFactory.vbox(10)
	left.custom_minimum_size.x = LIST_WIDTH
	add_child(left)
	search_edit = LineEdit.new()
	search_edit.placeholder_text = "Search"
	search_edit.clear_button_enabled = true
	search_edit.text_changed.connect(func(_text: String) -> void: refresh_list())
	left.add_child(search_edit)
	list = ItemList.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.item_selected.connect(func(index: int) -> void: choose(_ids[index]))
	left.add_child(list)
	var add_button := UIFactory.button("Add %s" % _what())
	add_button.pressed.connect(func() -> void: add_record())
	left.add_child(add_button)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	_editor = UIFactory.vbox(16)
	_editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_editor)
	var card := UIFactory.card(_editor)
	form = RecordForm.new()
	form.edited.connect(func() -> void: _set_dirty(true))
	card.add_child(form)
	_build_form()
	var actions := UIFactory.hbox(12)
	save_button = UIFactory.button("Save changes", &"AccentButton")
	save_button.pressed.connect(func() -> void: keep())
	actions.add_child(save_button)
	remove_button = UIFactory.button("Remove %s" % _what().trim_prefix("a ").trim_prefix("an "))
	remove_button.pressed.connect(_ask_to_remove)
	actions.add_child(remove_button)
	card.add_child(actions)
	details = UIFactory.vbox(16)
	_editor.add_child(details)
	_confirm = ConfirmationDialog.new()
	_confirm.confirmed.connect(func() -> void: remove_current())
	add_child(_confirm)


func _ready() -> void:
	refresh_list()
	if not _ids.is_empty():
		choose(_ids[0])
	else:
		_show()


## Saves what was changed in the form. False when the draft refused it.
func keep() -> bool:
	for key: String in _pending.keys():
		var refused := str(_pending[key].call())
		if not refused.is_empty():
			said.emit(refused)
			return false
		_pending.erase(key)
		if not _dirty and _pending.is_empty():
			_after("")
	if not _dirty:
		return true
	var error := _change(current_id, form.values())
	said.emit(error)
	if not error.is_empty():
		return false
	_set_dirty(false)
	refresh_list()
	_show_details()
	changed.emit()
	return true


func choose(id: String) -> void:
	if id != current_id and not keep():
		_mark_current()
		return
	current_id = id
	_show()


func add_record() -> String:
	if not keep():
		return ""
	var made := _add_new()
	said.emit(str(made["error"]))
	if str(made["error"]).is_empty():
		search_edit.text = ""
		current_id = str(made["id"])
		refresh_list()
		_show()
		changed.emit()
	return str(made["id"])


func remove_current() -> void:
	# Its successor is the next in the list, so several can go in a row.
	var place := _ids.find(current_id)
	_pending.clear()
	_after(_remove(current_id))
	if _record(current_id).is_empty():
		_set_dirty(false)
		refresh_list()
		current_id = "" if _ids.is_empty() else _ids[clampi(place, 0, _ids.size() - 1)]
		_show()


func refresh_list() -> void:
	_ids.clear()
	list.clear()
	var wanted := search_edit.text.strip_edges().to_lower()
	for row: Dictionary in _rows():
		var text := str(row["text"])
		if wanted.is_empty() or text.to_lower().contains(wanted):
			_ids.append(str(row["id"]))
			list.add_item(text)
	_mark_current()


## Saves what is open, then does [param work] (returns "" or why not) and shows the result.
func _do(work: Callable) -> void:
	if keep():
		_after(str(work.call()))


## Says how an action on the shown record went and shows its details again.
func _after(error: String) -> void:
	said.emit(error)
	_show_details()
	if error.is_empty():
		changed.emit()


func _show() -> void:
	_editor.visible = not current_id.is_empty()
	if not current_id.is_empty():
		form.fill(_record(current_id))
	_set_dirty(false)
	_mark_current()
	_show_details()


func _show_details() -> void:
	_pending.clear()
	for child: Node in details.get_children():
		details.remove_child(child)
		child.queue_free()
	if not current_id.is_empty():
		_add_details()


func _mark_current() -> void:
	list.deselect_all()
	var place := _ids.find(current_id)
	if place >= 0:
		list.select(place)
		list.ensure_current_is_visible()


func _set_dirty(dirty: bool) -> void:
	_dirty = dirty
	save_button.disabled = not dirty


func _ask_to_remove() -> void:
	_confirm.dialog_text = _removal_question()
	_confirm.popup_centered()


## A small row: text on the left, controls on the right.
func _row(parent: Control, text: String, controls: Array[Control]) -> void:
	var row := UIFactory.hbox(10)
	var caption := UIFactory.label(text)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(caption)
	for control: Control in controls:
		row.add_child(control)
	parent.add_child(row)


static func region_choices(areas: bool) -> Array[Array]:
	var found: Array[Array] = []
	if areas:
		found.append(["", "The whole world"])
		for id: String in CareerCatalog.AREAS:
			found.append([id, CareerCatalog.region_name(id)])
	for id: String in CareerCatalog.REGIONS:
		found.append([id, CareerCatalog.region_name(id)])
	return found


static func tier_choices() -> Array[Array]:
	var found: Array[Array] = []
	for tier: int in range(1, 5):
		found.append([tier, "%d · %s" % [tier, CareerCatalog.tier_name(tier)]])
	return found


static func role_choices() -> Array[Array]:
	var found: Array[Array] = []
	for role: StringName in CareerCatalog.ROLES:
		found.append([String(role), CareerCatalog.role_name(role)])
	return found


## A name nobody has yet: "New club", "New club 2" ...
func _free_name(base: String, taken: Array[Dictionary]) -> String:
	var names := taken.map(func(row: Dictionary) -> String: return str(row["name"]).to_lower())
	var name := base
	var number := 2
	while names.has(name.to_lower()):
		name = "%s %d" % [base, number]
		number += 1
	return name


# --- For each kind of record -------------------------------------------------------------------

func _what() -> String:
	return ""


func _build_form() -> void:
	pass


## [{id, text}] in the order shown.
func _rows() -> Array[Dictionary]:
	return []


## The form's values for [param _id], {} when it is gone.
func _record(_id: String) -> Dictionary:
	return {}


func _add_new() -> Dictionary:
	return {}


func _change(_id: String, _values: Dictionary) -> String:
	return ""


func _remove(_id: String) -> String:
	return ""


func _removal_question() -> String:
	return ""


func _add_details() -> void:
	pass
