class_name MatchViewerHud
extends Control
## What is written over a watched match: score and clock, both teams with their health, the kill feed, and the
## buttons. It only shows what it is told and reports what is pressed.

signal pressed(what: StringName)

const FEED_LINES: int = 5
const FEED_SECONDS: float = 6.0

var clock: Label
var score: Label
var caption: Label
var banner: Label
var watching: Label
var buttons: Dictionary[StringName, Button] = {}
var _names: Array[Label] = []
var _health: Array[ProgressBar] = []
var _lines: Array[Label] = []
var _feed: VBoxContainer
var _sides: Array[VBoxContainer] = []


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	var top := _panel(Control.PRESET_CENTER_TOP, Vector2(-220, 12), Vector2(440, 0))
	score = _centred(top, &"CardTitleLabel")
	clock = _centred(top, &"AccentLabel")
	caption = _centred(top, &"MutedLabel")
	for side: int in 2:
		var box := _panel(Control.PRESET_CENTER_LEFT if side == 0 else Control.PRESET_CENTER_RIGHT, Vector2(12, -150), Vector2(260, 0))
		_sides.append(box)
	_feed = UIFactory.vbox(4)
	_feed.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_feed.offset_left = -460
	_feed.offset_right = -16
	_feed.offset_top = 16
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feed)
	banner = UIFactory.label("", &"HeaderLabel", true)
	banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	banner.offset_left = -500
	banner.offset_right = 500
	banner.offset_top = -160
	banner.offset_bottom = -60
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_constant_override(&"outline_size", 10)
	banner.add_theme_color_override(&"font_outline_color", F2FTheme.BG)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(banner)
	var bottom := _panel(Control.PRESET_CENTER_BOTTOM, Vector2(-520, -108), Vector2(1040, 0))
	watching = _centred(bottom, &"")
	var row := UIFactory.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_child(row)
	for entry: Array in [[&"pause", "Pause"], [&"speed", "Speed 1x"], [&"camera", "Camera: action"], [&"previous", "Previous player"],
			[&"next", "Next player"], [&"skip", "Skip round"], [&"timeout", "Time-out"], [&"close", "Back to the bench"]]:
		var what: StringName = entry[0]
		var button := UIFactory.button(str(entry[1]))
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(func() -> void: pressed.emit(what))
		row.add_child(button)
		buttons[what] = button


func _panel(preset: Control.LayoutPreset, at: Vector2, minimum: Vector2) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"CardPanel"
	panel.custom_minimum_size = minimum
	panel.set_anchors_preset(preset)
	panel.position = at
	panel.offset_left = at.x
	panel.offset_top = at.y
	panel.modulate.a = 0.92
	if at.x < -20.0 and preset != Control.PRESET_CENTER_RIGHT:
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		panel.offset_left = -minimum.x / 2.0
		panel.offset_right = minimum.x / 2.0
	if preset == Control.PRESET_CENTER_RIGHT:
		panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		panel.offset_left = 0.0
		panel.offset_right = -12.0
	add_child(panel)
	var box := UIFactory.vbox(4)
	panel.add_child(box)
	return box


func _centred(parent: Control, variation: StringName) -> Label:
	var made := UIFactory.label("", variation)
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(made)
	return made


## Lists a round's players: [param names] by index, [param teams] who plays where.
func show_players(replay: RoundReplay, team_names: Array[String], colours: Array[Color]) -> void:
	for side: VBoxContainer in _sides:
		for child: Node in side.get_children():
			side.remove_child(child)
			child.queue_free()
	_names.clear()
	_health.clear()
	for side: int in 2:
		var title := UIFactory.label("%s · %s" % [team_names[side].to_upper(), "attack" if side == replay.attackers else "defence"], &"SectionLabel")
		title.add_theme_color_override(&"font_color", colours[side].lightened(0.35))
		_sides[side].add_child(title)
	for player: Dictionary in replay.players:
		var box := _sides[int(player["team"])]
		var line := UIFactory.label("%s   %s" % [player["name"], MatchTimeline.weapon_name(str(player["weapon"]))])
		box.add_child(line)
		var bar := ProgressBar.new()
		bar.max_value = 100
		bar.value = 100
		bar.show_percentage = false
		bar.custom_minimum_size.y = 6
		box.add_child(bar)
		_names.append(line)
		_health.append(bar)


func set_health(player: int, value: int) -> void:
	_health[player].value = value
	_names[player].modulate = Color(1, 1, 1, 0.4 if value <= 0 else 1.0)


func add_kill(text: String) -> void:
	var line := UIFactory.label(text)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_theme_constant_override(&"outline_size", 6)
	line.add_theme_color_override(&"font_outline_color", F2FTheme.BG)
	_feed.add_child(line)
	_lines.append(line)
	while _lines.size() > FEED_LINES:
		_drop(_lines[0])
	# The timer goes with its line when that is dropped early.
	var timer := Timer.new()
	timer.one_shot = true
	timer.timeout.connect(_drop.bind(line))
	line.add_child(timer)
	timer.start(FEED_SECONDS)


func _drop(line: Label) -> void:
	if is_instance_valid(line) and _lines.has(line):
		_lines.erase(line)
		line.queue_free()


func clear_feed() -> void:
	while not _lines.is_empty():
		_drop(_lines[0])
