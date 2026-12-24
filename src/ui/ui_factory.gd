class_name UIFactory
extends RefCounted
## Small helpers for building consistently themed UI in code.


static func label(text: String, variation: StringName = &"", autowrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	if variation != &"":
		l.theme_type_variation = variation
	if autowrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func button(text: String, variation: StringName = &"") -> Button:
	var b := Button.new()
	b.text = text
	if variation != &"":
		b.theme_type_variation = variation
	b.pressed.connect(SoundPlayer.play_ui.bind(&"ui_click"))
	return b


static func vbox(separation: int = 8) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", separation)
	return box


static func hbox(separation: int = 8) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override(&"separation", separation)
	return box


static func expand_spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


## Adds a card panel to [param parent] and returns its inner content container.
static func card(parent: Control, title: String = "", featured: bool = false) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"FeaturePanel" if featured else &"CardPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var content := vbox(10)
	panel.add_child(content)
	if title != "":
		content.add_child(label(title, &"CardTitleLabel"))
		content.add_child(HSeparator.new())
	return content


## Adds a two-column key/value grid. Each row is [key, value].
static func key_value_grid(parent: Control, rows: Array[PackedStringArray]) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 32)
	grid.add_theme_constant_override(&"v_separation", 6)
	for row: PackedStringArray in rows:
		grid.add_child(label(row[0], &"MutedLabel"))
		grid.add_child(label(row[1]))
	parent.add_child(grid)
	return grid


## Adds a simple table. Every row must have as many cells as [param headers].
static func table(parent: Control, headers: PackedStringArray, rows: Array[PackedStringArray]) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = headers.size()
	grid.add_theme_constant_override(&"h_separation", 0)
	grid.add_theme_constant_override(&"v_separation", 0)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for header: String in headers:
		grid.add_child(_cell(header.to_upper(), &"TableHeaderPanel", &"SectionLabel"))
	for i: int in rows.size():
		for value: String in rows[i]:
			grid.add_child(_cell(value, row_style(i), &""))
	parent.add_child(grid)
	return grid


## Adds a stat tile (caption + big value) to [param parent].
static func stat_tile(parent: Control, caption: String, value: String) -> VBoxContainer:
	var content := card(parent)
	content.add_child(label(caption.to_upper(), &"SectionLabel"))
	content.add_child(label(value, &"StatValueLabel"))
	return content


## Adds a labelled 0–100 bar row.
static func rating_bar(parent: Control, caption: String, value: int) -> void:
	var row := hbox(16)
	var caption_label := label(caption, &"MutedLabel")
	caption_label.custom_minimum_size.x = 220
	row.add_child(caption_label)
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 100
	bar.value = value
	bar.theme_type_variation = &"StrongRating" if value >= 80 else (&"BaseRating" if value < 50 else &"")
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 9)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	var value_label := label(str(value))
	value_label.custom_minimum_size.x = 36
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	parent.add_child(row)


static func _cell(text: String, panel_variation: StringName, label_variation: StringName) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = panel_variation
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(label(text, label_variation))
	return panel


static func row_style(index: int) -> StringName:
	return &"TableStripe" if index % 2 else &"TableRowPanel"


## Original 20 px line icons. Rasterise each path just once per session.
static var _icons: Dictionary[StringName, Texture2D] = {}
const PATHS: Dictionary[StringName, String] = {
	&"home": "M3 9L10 3L17 9V17H12V12H8V17H3Z",
	&"inbox": "M2 5H18V16H2Z M2 5L10 11L18 5",
	&"calendar": "M3 5H17V17H3Z M6 3V7M14 3V7M3 9H17",
	&"coop": "M7 10a3 3 0 1 0 0 -6a3 3 0 1 0 0 6 M2 16Q7 9 12 16M13 8H19M16 5V11",
	&"profile": "M10 10a4 4 0 1 0 0 -8a4 4 0 1 0 0 8 M3 18Q10 6 17 18",
	&"manager_career": "M2 7H18V17H2Z M7 7V4H13V7M2 11H18M10 11V13",
	&"shopping": "M4 6H16L18 17H2Z M7 8V5Q10 0 13 5V8",
	&"locker": "M3 2H17V18H3Z M10 2V18M5 6H8M12 6H15M6 11V13M14 11V13",
	&"crates": "M2 5H18V16H2Z M2 9H8V12H12V9H18M5 5V16M15 5V16",
	&"wardrobe": "M6 3L2 6L4 10L6 9V17H14V9L16 10L18 6L14 3Q10 8 6 3Z",
	&"matchmaking": "M4 3L16 15M16 3L4 15M3 12L7 16M17 12L13 16",
	&"training": "M10 16a6 6 0 1 0 0 -12a6 6 0 1 0 0 12 M10 1V6M10 14V19M1 10H6M14 10H19",
	&"squad": "M3 3H17V17H3Z M6 14L14 6M9 6H14V11",
	&"transfers": "M2 6H17L14 3 M18 14H3L6 17",
	&"team_week": "M3 4H17V17H3Z M6 10L9 13L14 7",
	&"my_agent": "M2 8L6 5L10 7L14 5L18 8V13L13 17L10 15L7 17L2 13Z M10 7L7 10L10 12L14 10",
	&"my_manager": "M7 9a3 3 0 1 0 0 -6a3 3 0 1 0 0 6 M1 17Q7 7 13 17 M12 3H18V9H15L13 11V9H12Z",
	&"my_team": "M3 4L10 2L17 4V10Q17 14 10 18Q3 14 3 10Z",
	&"competitions": "M6 3H14V8Q10 17 6 8Z M6 5H2Q2 10 7 10M14 5H18Q18 10 13 10M10 13V17M6 17H14",
	&"teammates": "M6 9a3 3 0 1 0 0 -6a3 3 0 1 0 0 6 M14 9a3 3 0 1 0 0 -6a3 3 0 1 0 0 6 M1 17Q6 9 10 16Q14 9 19 17",
	&"fame": "M3 8V12H6L14 17V3L6 8ZM16 7Q19 10 16 13",
	&"achievements": "M10 13a5 5 0 1 0 0 -10a5 5 0 1 0 0 10 M7 12L5 18L10 15L15 18L13 12",
	&"guide": "M10 18a8 8 0 1 0 0 -16a8 8 0 1 0 0 16 M7.5 7.5Q8 5 10 5Q13 5 12.5 8Q12 9.5 10 10.5V12M10 14V15",
	&"nations": "M5 2H6.5V18H5Z M6.5 3C10 1.5 12 5 16.5 3.2V11C12 12.8 10 9.3 6.5 10.8Z",
	&"boardroom": "M3 17H17 M5 17V7L10 3L15 7V17 M8 17V12H12V17",
	&"following": "M10 3L12 8H17L13 11.5L14.5 17L10 13.5L5.5 17L7 11.5L3 8H8Z",
	&"feed": "M3 4H17V13H9L5 17V13H3Z M6 7H14 M6 10H11",
	&"review": "M10 3A7 7 0 1 1 4 6.5 M4 3V7H8 M10 6.5V10.5L13 12",
	&"hall": "M10 2L12.4 7.2L18 7.9L13.9 11.7L15 17.3L10 14.5L5 17.3L6.1 11.7L2 7.9L7.6 7.2Z",
	&"rankings": "M2 17V10H7V17M7 17V4H13V17M13 17V12H18V17Z M2 17H18",
	&"teams": "M2 4H8V10H2Z M12 4H18V10H12Z M5 10V14H15V10M10 14V18",
	&"players": "M7 10a3 3 0 1 0 0 -6a3 3 0 1 0 0 6 M2 16Q7 9 12 16M13 4Q19 7 13 10M14 12Q17 13 18 16",
	&"staff": "M3 11V9a7 7 0 0 1 14 0V14H14V9H17M3 9H6V14H3ZM17 14L13 17H10",
	&"amateurs": "M10 2L12 8H18L13 12L15 18L10 14L5 18L7 12L2 8H8Z",
	&"news": "M3 3H15V17H3Z M15 7H18V16L15 17M6 7H12M6 10H12M6 13H9",
	&"statistics": "M2 3V17H18M5 12L9 8L12 11L18 4",
	&"studio": "M2 6L10 2L18 6V14L10 18L2 14Z M2 6L10 10L18 6M10 10V18",
	&"database": "M3 5Q10 0 17 5V15Q10 20 3 15Z M3 5Q10 10 17 5M3 10Q10 15 17 10",
	&"armoury": "M3 4H17V8L14 12H6L3 8Z M6 12V17H14V12M7 7H13",
}


static func icon(id: StringName) -> Texture2D:
	if not _icons.has(id):
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20"><path fill="none" stroke="white" stroke-width="1.6" stroke-linejoin="round" stroke-linecap="round" d="%s"/></svg>'
		var image := Image.new()
		image.load_svg_from_string(svg % PATHS.get(id, PATHS[&"home"]))
		_icons[id] = ImageTexture.create_from_image(image)
	return _icons[id]
