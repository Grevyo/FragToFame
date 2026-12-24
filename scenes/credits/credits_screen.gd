class_name CreditsScreen
extends Control
## Who made what the game is built from ([Credits]), and the licences that ask to be shown.

var back_button: Button


func _ready() -> void:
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
	header.add_child(UIFactory.label("CREDITS", &"HeaderLabel"))
	header.add_child(UIFactory.expand_spacer())
	back_button = UIFactory.button("◂  Main Menu")
	back_button.pressed.connect(func() -> void: App.go_to(App.SCENE_MAIN_MENU))
	header.add_child(back_button)
	column.add_child(header)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var body := UIFactory.vbox(18)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	_models(body)
	_software(body)


func _models(parent: Control) -> void:
	var weapons := UIFactory.card(parent, "Weapon and knife models")
	var rows: Array[PackedStringArray] = []
	for entry: Array in Credits.WEAPONS:
		rows.append(PackedStringArray([str(entry[0]), "%s by %s" % [entry[1], entry[2]], Credits.CC_BY]))
	rows.append(PackedStringArray(["All knives", "%s by %s" % [Credits.KNIVES[0], Credits.KNIVES[1]], Credits.CC_BY]))
	UIFactory.table(weapons, PackedStringArray(["In the game", "Model", "Licence"]), rows)
	weapons.add_child(UIFactory.label("%s %s: %s" % [Credits.CHANGES, Credits.CC_BY, Credits.CC_BY_LINK], &"MutedLabel", true))
	var characters := UIFactory.card(parent, "Characters")
	rows = []
	for entry: Array in Credits.CHARACTERS:
		rows.append(PackedStringArray([str(entry[0]), str(entry[1]), str(entry[2])]))
	UIFactory.table(characters, PackedStringArray(["Pack", "By", "Licence"]), rows)


func _software(parent: Control) -> void:
	var card := UIFactory.card(parent, "Software")
	card.add_child(UIFactory.label("Made with Godot Engine %s." % Engine.get_version_info()["string"], &"", true))
	card.add_child(UIFactory.label(Credits.SQLITE, &"", true))
	var engine := UIFactory.card(parent, "Godot Engine licence")
	engine.add_child(UIFactory.label(Engine.get_license_text(), &"MutedLabel", true))
	var library := UIFactory.card(parent, "godot-sqlite licence")
	library.add_child(UIFactory.label(Credits.SQLITE_LICENCE, &"MutedLabel", true))
	var parts := UIFactory.card(parent, "Other parts of the engine")
	for part: Dictionary in Engine.get_copyright_info():
		var holders: PackedStringArray = []
		var licence := ""
		for piece: Dictionary in part["parts"]:
			licence = str(piece["license"])
			for holder: String in piece["copyright"]:
				if not holders.has(holder):
					holders.append(holder)
		parts.add_child(UIFactory.label("%s (%s): %s" % [part["name"], licence, "; ".join(holders)], &"MutedLabel", true))
