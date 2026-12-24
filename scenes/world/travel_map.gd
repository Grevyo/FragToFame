class_name TravelMap
extends PanelContainer
## The map one sees on leaving a place: where one can go, what is there, who is there now, and what is closed. Travelling takes no time.

signal chosen(place: String)
signal closed()

const SIZE: Vector2 = Vector2(980, 540)
const LAND: Color = Color("223240")
const BLOCK: Color = Color("2c4152")
const ROAD: Color = Color("51697c")
const WATER: Color = Color("1d5577")
const PARK: Color = Color("2f5f4a")

var buttons: Dictionary[String, Button] = {}
var _town: Control
var _about: Label
var _title: Label


func _init() -> void:
	theme_type_variation = &"OverlayPanel"
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	visible = false


func _ready() -> void:
	var column := UIFactory.vbox(12)
	add_child(column)
	_title = UIFactory.label("", &"HeaderLabel")
	column.add_child(_title)
	_town = Control.new()
	_town.custom_minimum_size = SIZE
	_town.clip_contents = true
	_town.draw.connect(_draw_town)
	column.add_child(_town)
	var row := UIFactory.hbox(16)
	column.add_child(row)
	_about = UIFactory.label("", &"MutedLabel", true)
	_about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_about)
	var back := UIFactory.button("Stay here")
	back.pressed.connect(func() -> void: closed.emit())
	row.add_child(back)


## Shows the town. [param entries]: [method AroundTown.destinations].
func open(entries: Array[Dictionary], minute: int) -> void:
	_title.text = "WHERE TO?   %s" % GameDate.clock(minute)
	_about.text = "Pick a place. Getting there takes no time."
	for old: Button in buttons.values():
		old.queue_free()
	buttons.clear()
	var first: Button = null
	for entry: Dictionary in entries:
		var id := str(entry["id"])
		var who := str(entry["who"])
		var why := str(entry["why"])
		var match_ := str(entry.get("match", ""))
		if not match_.is_empty():
			who = match_
		var button := UIFactory.button(str(entry["name"]) + ("\nYou are here" if bool(entry["here"]) else ("\n" + why if not why.is_empty() else ("\n" + who if not who.is_empty() else ""))), &"AccentButton" if bool(entry["here"]) else (&"" if match_.is_empty() else &"PrimaryAction"))
		button.disabled = bool(entry["here"]) or not why.is_empty()
		button.tooltip_text = str(entry["about"])
		button.custom_minimum_size = Vector2(190, 62)
		button.pressed.connect(func() -> void: chosen.emit(id))
		var tell := func() -> void: _about.text = str(entry["about"])
		button.mouse_entered.connect(tell)
		button.focus_entered.connect(tell)
		_town.add_child(button)
		button.reset_size()
		button.position = (entry["at"] as Vector2) * SIZE - button.size / 2.0
		button.position = button.position.clamp(Vector2(6, 6), SIZE - button.size - Vector2(6, 6))
		buttons[id] = button
		if first == null and not button.disabled:
			first = button
	visible = true
	if first != null:
		first.grab_focus()


func _draw_town() -> void:
	_town.draw_rect(Rect2(Vector2.ZERO, SIZE), LAND)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for x: int in 14:
		for y: int in 8:
			if rng.randf() < 0.82:
				var size_ := Vector2(rng.randf_range(38, 58), rng.randf_range(34, 54))
				_town.draw_rect(Rect2(Vector2(x * 70 + 8, y * 68 + 7), size_), BLOCK if rng.randf() < 0.88 else PARK)
	_town.draw_polyline(PackedVector2Array([Vector2(-10, 90), Vector2(170, 130), Vector2(330, 60), Vector2(560, 20), Vector2(700, -10)]), WATER, 34.0, true)
	var hub := Vector2(0.5, 0.55) * SIZE
	for place: String in TownMap.PLACES:
		var to := (TownMap.PLACES[place]["at"] as Vector2) * SIZE
		var points := PackedVector2Array([hub, Vector2(to.x, hub.y), to])
		_town.draw_polyline(points, ROAD, 9.0, true)
	_town.draw_circle(hub, 13.0, ROAD)
