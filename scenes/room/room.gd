class_name RoomScene
extends Node3D
## The human's own room ([HomeRoom]) in the world outside the menu and the matches. The career's interface is the computer on the desk;
## the other things lead to its pages. Nothing can only be done here.

## How near one has to stand to use something, and how far it may be from where one looks.
const REACH: float = 1.15
const FACING: float = 0.35
const SIT_DOWN: float = 0.45
## Thing → page of the hub ("" = where it opens anyway).
const PAGES: Dictionary[StringName, StringName] = {&"computer": &"", &"wardrobe": &"wardrobe", &"shelf": &"achievements", &"calendar": &"calendar", &"bed": App.HUB_CONTINUE}

## Where the player was last, to come back to.
static var last_spot: StringName = &""

var room: HomeRoom
var walker: WorldWalker
var prompt: Label
var menu: PanelContainer
var leaving: bool = false
var _facts: Dictionary = {}
var _screen_view: SubViewport


func _ready() -> void:
	if not App.has_career():
		App.go_to.call_deferred(App.SCENE_CAREER_SELECT)
		return
	_facts = HomeLife.of(App.career)
	var world := WorldEnvironment.new()
	world.environment = _air()
	add_child(world)
	room = HomeRoom.new()
	add_child(room)
	room.build(_facts)
	_build_screen()
	walker = WorldWalker.new()
	add_child(walker)
	walker.avatar.apply(HomeLife.look(App.career))
	var from := room.spot(last_spot)
	if from.is_empty():
		walker.place(Vector3(0.2, 0.0, 1.1), room.spot(&"computer")["look"] as Vector3)
	else:
		walker.place(from["at"] as Vector3, from["look"] as Vector3)
	walker.camera.make_current()
	_build_overlay()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	App.match_call_changed.connect(_on_match_called)
	CareerSync.world_changed.connect(_refresh_screen)
	_on_match_called()


## What can be used from here, or {}.
func in_reach() -> Dictionary:
	if walker == null or leaving:
		return {}
	var best: Dictionary = {}
	var nearest := REACH
	var view := -walker.arm.global_basis.z
	for spot: Dictionary in room.spots:
		var away := Vector2(walker.position.x, walker.position.z).distance_to(Vector2((spot["at"] as Vector3).x, (spot["at"] as Vector3).z))
		var to := (spot["look"] as Vector3) - (walker.position + Vector3.UP * WorldWalker.EYE)
		if away < nearest and Vector2(view.x, view.z).normalized().dot(Vector2(to.x, to.z).normalized()) > FACING:
			best = spot
			nearest = away
	return best


## Uses [param id]: the computer opens the career's interface, other things a page of it.
func use(id: StringName) -> void:
	if leaving or room.spot(id).is_empty():
		return
	leaving = true
	last_spot = id
	walker.input_enabled = false
	prompt.text = ""
	if id == &"computer":
		await _sit_down()
	App.open_hub_at(PAGES[id])


## Escape: the mouse is free and the way out is shown.
func set_menu(open: bool) -> void:
	menu.visible = open
	walker.input_enabled = not open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED


func _process(_delta: float) -> void:
	if walker == null or leaving:
		return
	var spot := in_reach() if not menu.visible else {}
	prompt.text = "" if spot.is_empty() else "%s   %s" % [_key(), spot["label"]]
	(prompt.get_parent() as Control).visible = not spot.is_empty()


func _unhandled_input(event: InputEvent) -> void:
	if walker == null or leaving:
		return
	if event.is_action_pressed(InputActions.PAUSE_MENU):
		get_viewport().set_input_as_handled()
		set_menu(not menu.visible)
	elif event.is_action_pressed(InputActions.INTERACT) and not menu.visible:
		var spot := in_reach()
		if not spot.is_empty():
			get_viewport().set_input_as_handled()
			use(spot["id"] as StringName)


## The view goes to the screen before the interface takes its place.
func _sit_down() -> void:
	var eye := walker.camera
	var from := eye.global_transform
	eye.top_level = true
	eye.global_transform = from
	walker.avatar.visible = false
	var target := room.screen.global_transform.translated_local(Vector3(0.0, 0.0, 0.3))
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(eye, ^"global_transform", target, SIT_DOWN)
	await tween.finished


## A friend starts a match: the hub asks whether to come.
func _on_match_called() -> void:
	if not App.open_match_call().is_empty() and not leaving:
		leaving = true
		App.open_hub_at(&"")


func _key() -> String:
	var keys := InputBindings.bindings(InputActions.INTERACT)
	return InputBindings.label(keys[0]) if not keys.is_empty() else "—"


func _air() -> Environment:
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color("05070c")
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var day := HomeRoom.is_day(int(_facts["minute"]))
	air.ambient_light_color = Color("cfdae8") if day else Color("8c9cc4")
	air.ambient_light_energy = 0.55 if day else 0.3
	air.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	air.ssao_enabled = true
	return air


## What the monitor shows while nobody sits there.
func _build_screen() -> void:
	_screen_view = SubViewport.new()
	_screen_view.size = Vector2i(960, 540)
	_screen_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_screen_view)
	(room.screen.material_override as StandardMaterial3D).albedo_texture = _screen_view.get_texture()
	_refresh_screen()


func _refresh_screen() -> void:
	if not App.has_career() or leaving:
		return
	_facts = HomeLife.of(App.career)
	for old: Node in _screen_view.get_children():
		old.queue_free()
	var back := PanelContainer.new()
	back.theme_type_variation = &"BackgroundPanel"
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen_view.add_child(back)
	var margin := MarginContainer.new()
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 40)
	back.add_child(margin)
	var column := UIFactory.vbox(18)
	margin.add_child(column)
	column.add_child(UIFactory.label("FRAG TO FAME", &"MenuTitle"))
	column.add_child(UIFactory.label("%s  ·  %s" % [_facts["day"], GameDate.clock(int(_facts["minute"]))], &"HeaderLabel"))
	var waiting := CareerInboxPage.actions(App.career).size()
	var card := UIFactory.card(column, str(_facts["club"]) if not str(_facts["club"]).is_empty() else "No club yet", true)
	card.add_child(UIFactory.label("Nothing waits for you." if waiting == 0 else ("1 thing waits for you." if waiting == 1 else "%d things wait for you." % waiting), &"HeaderLabel"))
	if not str(_facts["next"]).is_empty():
		card.add_child(UIFactory.label("Next match: " + str(_facts["next"]), &"HeaderLabel", true))
	_screen_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _build_overlay() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var hint := PanelContainer.new()
	hint.theme_type_variation = &"OverlayPanel"
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.offset_bottom = -28.0
	hint.visible = false
	layer.add_child(hint)
	prompt = UIFactory.label("", &"HeaderLabel")
	hint.add_child(prompt)
	menu = PanelContainer.new()
	menu.theme_type_variation = &"OverlayPanel"
	menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	menu.custom_minimum_size.x = 420
	menu.visible = false
	layer.add_child(menu)
	var column := UIFactory.vbox(12)
	menu.add_child(column)
	column.add_child(UIFactory.label("YOUR ROOM", &"HeaderLabel"))
	column.add_child(UIFactory.label("Walk with the movement keys, hurry with the walk key, use things with %s. The mouse wheel brings the view closer, up to your own eyes." % _key(), &"MutedLabel", true))
	for entry: Array in [["Go on", &"PrimaryAction", func() -> void: set_menu(false)], ["Open the career menu", &"", func() -> void: App.open_hub_at(&"")],
			["Main Menu", &"", func() -> void: App.go_to(App.SCENE_MAIN_MENU)]]:
		var button := UIFactory.button(str(entry[0]), entry[1] as StringName)
		button.pressed.connect(entry[2] as Callable)
		column.add_child(button)
