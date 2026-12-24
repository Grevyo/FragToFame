class_name SettingsScreen
extends Control
## Everything the player can set, in tabs: mouse, view and crosshair ([PlaySettings]), controls ([InputBindings]),
## sound ([AudioSettings]) and graphics ([VideoSettings]). A top-level scene from the main menu, and an overlay over a
## match's pause menu, where graphics have their own button. Every change is saved at once.
##
## Controls: up to four keys or mouse buttons per action. Click a slot, then press the input. While waiting, Esc
## cancels and Backspace clears the slot.

signal closed

## When true the screen is an overlay: Back emits [signal closed] instead of changing scene.
var embedded: bool = false
var bindings_path: String = InputBindings.DEFAULT_PATH
## Slot buttons per action (four each), for refreshes and tests.
var slot_buttons: Dictionary[StringName, Array] = {}
var back_button: Button
var reset_button: Button
## The action and slot waiting for a key press ("" / -1 when not listening).
var listening_action: StringName = &""
var listening_slot: int = -1

var _status: Label
## Bus -> its volume slider (0..100).
var volume_sliders: Dictionary[StringName, HSlider] = {}
const GAME: StringName = &"game"
const CONTROLS: StringName = &"controls"
const SOUND: StringName = &"sound"
const GRAPHICS: StringName = &"graphics"
const TAB_NAMES: Dictionary[StringName, String] = {GAME: "Mouse, view & crosshair", CONTROLS: "Controls", SOUND: "Sound", GRAPHICS: "Graphics"}
## The mouse the turning distance is told for.
const COMMON_DPI: int = 800
## Sizes of the interface to choose from, in percent.
const SIZES: Array[int] = [80, 90, 100, 110, 120]
var size_option: OptionButton
const LABEL_WIDTH: float = 250.0
var tab: StringName = GAME
var tab_buttons: Dictionary[StringName, Button] = {}
## Setting → its slider, tick box or list.
var fields: Dictionary[StringName, Control] = {}
var graphics_options: GraphicsOptions
var _tabs: Dictionary[StringName, Control] = {}
var _preview: Crosshair
var _turning: Label
const VOLUME_LABELS: Dictionary[StringName, String] = {&"Master": "Master volume", &"Music": "Music", &"Effects": "Game sounds",
	&"UI": "Interface", &"Voice": "Voice"}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	refresh()
	back_button.grab_focus.call_deferred()


func is_listening() -> bool:
	return listening_slot >= 0


## Starts waiting for the input to put in a slot.
func begin_listen(action: StringName, slot: int) -> bool:
	if InputActions.is_locked(action) or not slot_buttons.has(action) or slot < 0 or slot >= InputBindings.MAX_BINDINGS:
		return false
	listening_action = action
	listening_slot = slot
	refresh()
	_status.text = "Press a key or mouse button for \"%s\".  Esc cancels  ·  Backspace clears the slot." % _label(action)
	return true


func cancel_listen() -> void:
	listening_action = &""
	listening_slot = -1
	refresh()


## Handles the input received while listening. Returns true if it ended the capture.
func apply_event(event: InputEvent) -> bool:
	if not is_listening() or not event.is_pressed() or event.is_echo():
		return false
	var action := listening_action
	var slot := listening_slot
	var key := event as InputEventKey
	if key != null and key.physical_keycode == KEY_ESCAPE:
		cancel_listen()
		_status.text = "Cancelled."
		return true
	if key != null and key.physical_keycode == KEY_BACKSPACE:
		InputBindings.clear_slot(action, slot)
		cancel_listen()
		_finish("Cleared a binding of \"%s\"." % _label(action))
		return true
	var binding := InputActions.event_to_binding(event)
	if binding.is_empty():
		return false
	var refusal := InputBindings.refusal(action, binding)
	if not refusal.is_empty():
		_status.text = refusal
		return false
	var unbound: Array[StringName] = InputBindings.assign(action, slot, binding)
	cancel_listen()
	var message := "%s is now bound to \"%s\"." % [InputBindings.label(binding), _label(action)]
	if not unbound.is_empty():
		var names: Array[String] = []
		for other: StringName in unbound:
			names.append(_label(other))
		message += "  Removed it from: %s." % ", ".join(names)
	_finish(message)
	return true


func reset_all() -> void:
	cancel_listen()
	InputBindings.reset_all()
	_finish("All controls reset to defaults.")


func reset_action(action: StringName) -> void:
	cancel_listen()
	InputBindings.reset_action(action)
	_finish("\"%s\" reset to default." % _label(action))


## Updates every slot button from the current bindings.
func refresh() -> void:
	for action: StringName in slot_buttons:
		var current := InputBindings.bindings(action)
		for slot: int in InputBindings.MAX_BINDINGS:
			var button := slot_buttons[action][slot] as Button
			if action == listening_action and slot == listening_slot:
				button.text = "press…"
			else:
				button.text = InputBindings.label(current[slot]) if slot < current.size() else "—"
			# Slots fill from the left: only the first empty one can be bound.
			button.disabled = InputActions.is_locked(action) or slot > current.size()


func _finish(message: String) -> void:
	var err := InputBindings.save(bindings_path)
	_status.text = message if err == OK else "%s  (Could not save: %s)" % [message, error_string(err)]
	refresh()


func _label(action: StringName) -> String:
	return str(InputActions.definition(action).get("label", action))


func _input(event: InputEvent) -> void:
	if not is_listening() or not is_visible_in_tree():
		return
	if event is InputEventKey or event is InputEventMouseButton:
		apply_event(event)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(InputActions.PAUSE_MENU):
		_close()
		get_viewport().set_input_as_handled()


func _close() -> void:
	cancel_listen()
	if embedded:
		closed.emit()
	else:
		App.go_to(App.SCENE_MAIN_MENU)


func _build() -> void:
	var background := PanelContainer.new()
	background.theme_type_variation = &"BackgroundPanel"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := UIFactory.vbox(12)
	column.custom_minimum_size.x = 900
	center.add_child(column)
	column.add_child(UIFactory.label("SETTINGS", &"HeaderLabel"))
	var tabs := UIFactory.hbox(6)
	column.add_child(tabs)
	var contents: Dictionary[StringName, Callable] = {GAME: _build_game, CONTROLS: _build_controls, SOUND: _build_sound, GRAPHICS: _build_graphics}
	for id: StringName in contents:
		if embedded and id == GRAPHICS:
			continue
		var button := UIFactory.button(TAB_NAMES[id])
		button.pressed.connect(func() -> void: show_tab(id))
		tabs.add_child(button)
		tab_buttons[id] = button
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size.y = 560
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		column.add_child(scroll)
		var list := UIFactory.vbox(6)
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(list)
		_tabs[id] = scroll
		contents[id].call(list)
	_status = UIFactory.label("", &"AccentLabel", true)
	column.add_child(_status)
	var footer := UIFactory.hbox(8)
	back_button = UIFactory.button("◂ Back", &"AccentButton")
	back_button.pressed.connect(_close)
	footer.add_child(back_button)
	footer.add_child(UIFactory.expand_spacer())
	reset_button = UIFactory.button("")
	reset_button.pressed.connect(reset_tab)
	footer.add_child(reset_button)
	column.add_child(footer)
	show_tab(tab)


func show_tab(id: StringName) -> void:
	cancel_listen()
	tab = id
	for other: StringName in _tabs:
		_tabs[other].visible = other == id
		tab_buttons[other].theme_type_variation = &"AccentButton" if other == id else &""
	_status.text = ""
	reset_button.text = "Reset %s to defaults" % TAB_NAMES[id].to_lower()


## Puts what the open tab shows back to how the game came.
func reset_tab() -> void:
	match tab:
		CONTROLS:
			reset_all()
		SOUND:
			for bus: StringName in volume_sliders:
				volume_sliders[bus].value = AudioSettings.DEFAULT_VOLUME[bus] * 100.0
		GRAPHICS:
			graphics_options.reset()
			_put(PlaySettings.WINDOW, float(PlaySettings.RANGES[PlaySettings.WINDOW][0]))
			(fields[PlaySettings.WINDOW] as OptionButton).select(0)
			_put(PlaySettings.ROOM, float(PlaySettings.RANGES[PlaySettings.ROOM][0]))
			(fields[PlaySettings.ROOM] as CheckBox).set_pressed_no_signal(true)
			size_option.select(SIZES.find(100))
			_resize(SIZES.find(100))
		GAME:
			PlaySettings.restore(PlaySettings.AIMING)
			PlaySettings.restore(PlaySettings.CROSSHAIR)
			_show_game()


func _build_game(list: VBoxContainer) -> void:
	list.add_child(UIFactory.label("MOUSE", &"SectionLabel"))
	_slider(list, PlaySettings.SENSITIVITY, "Sensitivity", 0.01)
	_turning = UIFactory.label("", &"MutedLabel", true)
	list.add_child(_turning)
	_tick(list, PlaySettings.INVERT, "Invert up and down")
	list.add_child(UIFactory.label("VIEW", &"SectionLabel"))
	_slider(list, PlaySettings.VIEW, "Field of view (up to down)", 1.0)
	list.add_child(UIFactory.label("CROSSHAIR", &"SectionLabel"))
	var back := PanelContainer.new()
	back.theme_type_variation = &"BackgroundPanel"
	back.custom_minimum_size.y = 110
	list.add_child(back)
	_preview = Crosshair.new()
	_preview.gap = 6.0
	back.add_child(_preview)
	_choice(list, PlaySettings.COLOUR, "Colour", PlaySettings.COLOUR_NAMES)
	_slider(list, PlaySettings.LENGTH, "Length", 1.0)
	_slider(list, PlaySettings.THICKNESS, "Thickness", 1.0)
	_slider(list, PlaySettings.GAP, "Gap", 1.0)
	_slider(list, PlaySettings.OPACITY, "Opacity", 5.0)
	_tick(list, PlaySettings.MOVES, "Opens with the spread of your weapon")
	_tick(list, PlaySettings.DOT, "Dot in the middle")
	_tick(list, PlaySettings.OUTLINE, "Dark outline")
	_show_game()


func _build_controls(list: VBoxContainer) -> void:
	list.add_child(UIFactory.label(
		"Each action can have up to four keys or mouse buttons. Click a slot, then press the input. "
		+ "Binding an input that another action in the same mode uses moves it here.", &"MutedLabel", true))
	for group: String in InputActions.GROUP_ORDER:
		list.add_child(UIFactory.label(group.to_upper(), &"SectionLabel"))
		for action: StringName in InputActions.actions_in_group(group):
			list.add_child(_build_row(action))


func _build_sound(list: VBoxContainer) -> void:
	for bus: StringName in AudioSettings.BUSES:
		list.add_child(_build_volume_row(bus))


func _build_graphics(list: VBoxContainer) -> void:
	_choice(list, PlaySettings.WINDOW, "Window", PlaySettings.WINDOW_NAMES)
	(fields[PlaySettings.WINDOW] as OptionButton).item_selected.connect(func(_index: int) -> void: PlaySettings.apply_window(get_window()))
	var names: Array[String] = []
	for size: int in SIZES:
		names.append("%d%%" % size)
	size_option = OptionButton.new()
	for size_name: String in names:
		size_option.add_item(size_name)
	size_option.select(maxi(SIZES.find(int(PlaySettings.value(PlaySettings.SIZE))), 0))
	size_option.item_selected.connect(_resize)
	_field_row(list, "Size of the interface").add_child(size_option)
	_tick(list, PlaySettings.ROOM, "A career opens in your room (off: straight in the menu)")
	list.add_child(UIFactory.label("IN MATCHES", &"SectionLabel"))
	graphics_options = GraphicsOptions.new()
	list.add_child(graphics_options)


## Menus, tables and texts larger or smaller, at once.
func _resize(index: int) -> void:
	if PlaySettings.put(PlaySettings.SIZE, SIZES[index]) != OK:
		_status.text = "Could not save this setting."
	PlaySettings.apply_size(get_window())


func _put(id: StringName, to: float) -> void:
	if PlaySettings.put(id, to) != OK:
		_status.text = "Could not save this setting."
	_show_game()


## Brings every field of the first tab in line with the settings.
func _show_game() -> void:
	for id: StringName in fields:
		var field := fields[id]
		var value := PlaySettings.value(id)
		if field is HSlider:
			(field as HSlider).set_value_no_signal(value)
			(field.get_meta(&"readout") as Label).text = ("%.2f" if (field as HSlider).step < 1.0 else "%.0f") % value
		elif field is CheckBox:
			(field as CheckBox).set_pressed_no_signal(value >= 0.5)
		elif field is OptionButton:
			(field as OptionButton).select(int(value))
	_turning.text = "A full turn takes %.1f cm with a mouse of %d DPI. The size of the window makes no difference." % [PlaySettings.centimetres_per_turn(COMMON_DPI), COMMON_DPI]
	_preview.queue_redraw()


func _field_row(list: VBoxContainer, title: String) -> HBoxContainer:
	var row := UIFactory.hbox(6)
	list.add_child(row)
	var caption := UIFactory.label(title)
	caption.custom_minimum_size.x = LABEL_WIDTH
	row.add_child(caption)
	return row


func _slider(list: VBoxContainer, id: StringName, title: String, step: float) -> void:
	var row := _field_row(list, title)
	var slider := HSlider.new()
	slider.step = step
	slider.min_value = float(PlaySettings.RANGES[id][1])
	slider.max_value = float(PlaySettings.RANGES[id][2])
	slider.custom_minimum_size.x = 420
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var readout := UIFactory.label("", &"MutedLabel")
	slider.set_meta(&"readout", readout)
	slider.value_changed.connect(func(value: float) -> void: _put(id, value))
	row.add_child(slider)
	row.add_child(readout)
	fields[id] = slider


func _tick(list: VBoxContainer, id: StringName, title: String) -> void:
	var box := CheckBox.new()
	box.text = title
	box.toggled.connect(func(on: bool) -> void: _put(id, 1.0 if on else 0.0))
	list.add_child(box)
	fields[id] = box


func _choice(list: VBoxContainer, id: StringName, title: String, names: Array[String]) -> void:
	var dropdown := OptionButton.new()
	dropdown.custom_minimum_size.x = GraphicsOptions.FIELD_WIDTH
	for caption: String in names:
		dropdown.add_item(caption)
	dropdown.select(int(PlaySettings.value(id)))
	dropdown.item_selected.connect(func(index: int) -> void: _put(id, float(index)))
	_field_row(list, title).add_child(dropdown)
	fields[id] = dropdown


func _build_volume_row(bus: StringName) -> Control:
	var row := UIFactory.hbox(6)
	var caption := UIFactory.label(VOLUME_LABELS.get(bus, String(bus)))
	caption.custom_minimum_size.x = 250
	row.add_child(caption)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 1.0
	slider.value = roundf(AudioSettings.volume(bus) * 100.0)
	slider.custom_minimum_size.x = 320
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var amount := UIFactory.label("%d%%" % int(slider.value), &"MutedLabel")
	row.add_child(amount)
	slider.value_changed.connect(func(value: float) -> void:
		amount.text = "%d%%" % int(value)
		AudioSettings.set_volume(bus, value / 100.0))
	volume_sliders[bus] = slider
	return row


func _build_row(action: StringName) -> Control:
	var row := UIFactory.hbox(6)
	var caption := UIFactory.label(_label(action))
	caption.custom_minimum_size.x = 250
	row.add_child(caption)
	var buttons: Array = []
	for slot: int in InputBindings.MAX_BINDINGS:
		var button := UIFactory.button("—")
		button.custom_minimum_size.x = 130
		button.focus_mode = Control.FOCUS_NONE
		button.tooltip_text = "Click, then press a key or mouse button"
		button.pressed.connect(func() -> void: begin_listen(action, slot))
		row.add_child(button)
		buttons.append(button)
	slot_buttons[action] = buttons
	var reset := UIFactory.button("Default")
	reset.focus_mode = Control.FOCUS_NONE
	reset.disabled = InputActions.is_locked(action)
	reset.tooltip_text = "Reset this action"
	reset.pressed.connect(func() -> void: reset_action(action))
	row.add_child(reset)
	return row
