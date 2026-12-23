class_name RecordForm
extends GridContainer
## A two-column form over a dictionary: fields are added by key, [method fill] shows values and
## [method values] reads them back. [signal edited] tells when the person changed something.

signal edited()

var fields: Dictionary[String, Control] = {}
var _choices: Dictionary[String, Array] = {}
var _filling: bool = false


func _init() -> void:
	columns = 2
	add_theme_constant_override(&"h_separation", 16)
	add_theme_constant_override(&"v_separation", 8)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func line(key: String, caption: String) -> LineEdit:
	var edit := LineEdit.new()
	edit.text_changed.connect(func(_text: String) -> void: _touched())
	_add(key, caption, edit)
	return edit


## [param choices]: [value, text] pairs.
func option(key: String, caption: String, choices: Array[Array]) -> OptionButton:
	var button := OptionButton.new()
	button.fit_to_longest_item = false
	button.item_selected.connect(func(_index: int) -> void: _touched())
	_add(key, caption, button)
	set_choices(key, choices)
	return button


func set_choices(key: String, choices: Array[Array]) -> void:
	var button := fields[key] as OptionButton
	button.clear()
	var ids: Array[Variant] = []
	for choice: Array in choices:
		ids.append(choice[0])
		button.add_item(str(choice[1]))
	_choices[key] = ids


func number(key: String, caption: String, limits: Vector2i, step: int = 1) -> SpinBox:
	var spin := _spin(limits, step)
	_add(key, caption, spin)
	return spin


## Two numbers, lowest first, as one Vector2i.
func span(key: String, caption: String, limits: Vector2i) -> HBoxContainer:
	var row := UIFactory.hbox(8)
	row.add_child(_spin(limits, 1))
	row.add_child(UIFactory.label("to", &"MutedLabel"))
	row.add_child(_spin(limits, 1))
	_add(key, caption, row)
	return row


func toggle(key: String, caption: String, text: String) -> CheckBox:
	var box := CheckBox.new()
	box.text = text
	box.toggled.connect(func(_on: bool) -> void: _touched())
	_add(key, caption, box)
	return box


func colour(key: String, caption: String) -> ColorPickerButton:
	var button := ColorPickerButton.new()
	button.edit_alpha = false
	button.custom_minimum_size = Vector2(0, 32)
	button.color_changed.connect(func(_colour: Color) -> void: _touched())
	_add(key, caption, button)
	return button


func show_field(key: String, shown: bool) -> void:
	fields[key].visible = shown
	(get_child(fields[key].get_index() - 1) as Control).visible = shown


func fill(record: Dictionary) -> void:
	_filling = true
	for key: String in fields:
		if record.has(key):
			_put(key, record[key])
	_filling = false


func values() -> Dictionary:
	var found: Dictionary = {}
	for key: String in fields:
		found[key] = _read(key)
	return found


func _put(key: String, value: Variant) -> void:
	var field := fields[key]
	if field is LineEdit:
		(field as LineEdit).text = str(value)
	elif field is ColorPickerButton:
		(field as ColorPickerButton).color = Color.from_string(str(value), Color.WHITE)
	elif field is OptionButton:
		(field as OptionButton).select(_choices[key].find(value))
	elif field is CheckBox:
		(field as CheckBox).button_pressed = bool(value)
	elif field is SpinBox:
		(field as SpinBox).value = int(value)
	else:
		(field.get_child(0) as SpinBox).value = (value as Vector2i).x
		(field.get_child(2) as SpinBox).value = (value as Vector2i).y


func _read(key: String) -> Variant:
	var field := fields[key]
	if field is LineEdit:
		return (field as LineEdit).text
	if field is ColorPickerButton:
		return "#" + (field as ColorPickerButton).color.to_html(false)
	if field is OptionButton:
		var index := (field as OptionButton).selected
		return _choices[key][index] if index >= 0 else ""
	if field is CheckBox:
		return (field as CheckBox).button_pressed
	if field is SpinBox:
		return int((field as SpinBox).value)
	return Vector2i(int((field.get_child(0) as SpinBox).value), int((field.get_child(2) as SpinBox).value))


func _spin(limits: Vector2i, step: int) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = limits.x
	spin.max_value = limits.y
	spin.step = step
	spin.update_on_text_changed = true
	spin.value_changed.connect(func(_value: float) -> void: _touched())
	return spin


func _add(key: String, caption: String, field: Control) -> void:
	add_child(UIFactory.label(caption, &"MutedLabel"))
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(field)
	fields[key] = field


func _touched() -> void:
	if not _filling:
		edited.emit()
