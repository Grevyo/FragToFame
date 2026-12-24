class_name WorldScene
extends Node3D
## The world outside the menu and the matches: the human's room ([HomeRoom]), the street outside ([TownStreet]) and their club's house
## ([ClubHouse]). The career's interface is the computer on the desk at home; other things and doors lead to its pages or to the next
## place, and people say what is on their mind ([AroundTown]). Nothing can only be done here.

const HOME: StringName = &"home"
const STREET: StringName = &"street"
const CLUB: StringName = &"club"
## How near one has to stand to use something, and how far it may be from where one looks.
const REACH: float = 1.15
const FACING: float = 0.35
const TALKING_REACH: float = 1.7
const HEARD: float = 5.0
const SIT_DOWN: float = 0.45
const FADE: float = 0.18
const OUTDOOR_PACE: float = 1.45
const NAMES: Dictionary[StringName, String] = {HOME: "YOUR ROOM", STREET: "OUTSIDE", CLUB: "THE CLUB HOUSE"}
## Thing → page of the hub ("" = where it opens anyway); the second one is a manager's.
const PAGES: Dictionary[StringName, Array] = {
	&"computer": [&"", &""], &"wardrobe": [&"wardrobe", &""], &"shelf": [&"achievements", &"achievements"], &"calendar": [&"calendar", &"calendar"], &"bed": [App.HUB_CONTINUE, App.HUB_CONTINUE],
	&"shops": [&"shopping", &""], &"cafe": [&"matchmaking", &"amateurs"], &"arena": [&"competitions", &"competitions"], &"kiosk": [&"news", &"news"],
	&"practice": [&"training", &""], &"tactics": [&"my_team", &"squad"], &"plan": [&"team_week", &"team_week"], &"cups": [&"my_team", &"my_team"], &"office": [&"my_manager", &"boardroom"],
}
const PLACES: Array[StringName] = [HOME, STREET, CLUB]

var where: StringName = HOME
var place: WorldPlace
var people: Array[WorldPerson] = []
var walker: WorldWalker
var prompt: Label
var menu: PanelContainer
var leaving: bool = false
var _facts: Dictionary = {}
var _screen_view: SubViewport
var _air: Environment
var _curtain: ColorRect
var _menu_title: Label
var _speaker: WorldPerson = null
var _subtitle: Label


func _ready() -> void:
	if not App.has_career():
		App.go_to.call_deferred(App.SCENE_CAREER_SELECT)
		return
	_air = Environment.new()
	_air.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_air.ssao_enabled = true
	_air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var world := WorldEnvironment.new()
	world.environment = _air
	add_child(world)
	walker = WorldWalker.new()
	add_child(walker)
	walker.avatar.apply(HomeLife.look(App.career))
	_build_overlay()
	arrive(App.world_place if PLACES.has(App.world_place) else HOME, App.world_spot)
	walker.camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	App.match_call_changed.connect(_on_match_called)
	CareerSync.world_changed.connect(_refresh_screen)
	_on_match_called()


## Builds a place and puts the human at one of its [member WorldPlace.spots] ("" = where it begins). [param through]: they
## come out of that door and look away from it.
func arrive(to: StringName, at: StringName, through: bool = false) -> void:
	if place != null:
		place.queue_free()
		for person: WorldPerson in people:
			person.queue_free()
		people.clear()
	where = to
	var facts := AroundTown.club_house(App.career) if to == CLUB else {}
	if to == CLUB and facts.is_empty():
		# The club is no longer theirs.
		where = STREET
		at = &""
	match where:
		CLUB:
			place = ClubHouse.new()
		STREET:
			place = TownStreet.new()
			facts = AroundTown.street(App.career)
		_:
			place = HomeRoom.new()
			_facts = HomeLife.of(App.career)
			facts = _facts
	add_child(place)
	place.build(facts)
	_people(facts.get("people", []) as Array, not str(facts.get("practice", "")).is_empty())
	if where == HOME:
		_build_screen()
	_light(place.air())
	walker.pace = OUTDOOR_PACE if where == STREET else 1.0
	var from := place.spot(at)
	if from.is_empty():
		from = place.start
	walker.place(from["at"] as Vector3, from["look"] as Vector3)
	if through:
		var at_door := from["at"] as Vector3
		walker.place(at_door, at_door + (at_door - (from["look"] as Vector3)) * Vector3(4.0, 0.0, 4.0) + Vector3.UP * 1.4)
	App.world_place = where
	App.world_spot = at
	_menu_title.text = NAMES[where]


## Puts everybody where the place has room for them: at the computers during practice, around otherwise.
func _people(who: Array, practice: bool) -> void:
	var free: Array[Dictionary] = place.stands.duplicate()
	for facts: Dictionary in who:
		var wanted: Array[String] = [""]
		if where == CLUB:
			if str(facts["kind"]) == "staff":
				wanted.assign(["manager", "staff", "rest"] if str(facts["job"]) == "manager" else ["staff", "rest"])
			else:
				wanted.assign(["player", "rest"] if practice else ["rest", "player"])
		for kind: String in wanted:
			var index := free.find_custom(func(stand: Dictionary) -> bool: return str(stand["kind"]) == kind)
			if index < 0:
				continue
			var person := WorldPerson.new(facts)
			add_child(person)
			person.avatar.apply(AroundTown.look(str(facts["id"])))
			person.stand(free[index]["at"] as Vector3, free[index]["look"] as Vector3)
			people.append(person)
			free.remove_at(index)
			break
	var street := place as TownStreet
	if street == null:
		return
	for index: int in street.passers.size():
		var passer := WorldPerson.new()
		add_child(passer)
		passer.avatar.apply(AroundTown.look("passer %d %d" % [App.career.repo.current_day(), index]))
		passer.walk_between(street.passers[index][0] as Vector3, street.passers[index][1] as Vector3, 0.2 + 0.25 * index)
		people.append(passer)


## What can be used from here, or {}. People come before things.
func in_reach() -> Dictionary:
	if walker == null or leaving:
		return {}
	var best: Dictionary = {}
	var nearest := REACH
	var view := -walker.arm.global_basis.z
	var here := Vector2(walker.position.x, walker.position.z)
	var ahead := Vector2(view.x, view.z).normalized()
	for person: WorldPerson in people:
		var to := Vector2(person.position.x, person.position.z) - here
		if not person.facts.is_empty() and to.length() < TALKING_REACH and ahead.dot(to.normalized()) > 0.6 and (best.is_empty() or to.length() < nearest):
			nearest = to.length()
			best = {"id": &"person", "person": person, "label": ("About %s" if person.talking else "Talk to %s") % person.facts["name"]}
	if not best.is_empty():
		return best
	for spot: Dictionary in place.spots:
		var away := here.distance_to(Vector2((spot["at"] as Vector3).x, (spot["at"] as Vector3).z))
		var to := (spot["look"] as Vector3) - (walker.position + Vector3.UP * WorldWalker.EYE)
		if away < nearest and ahead.dot(Vector2(to.x, to.z).normalized()) > FACING:
			best = spot
			nearest = away
	return best


## Uses [param id]: a door leads to the next place, the computer opens the career's interface, other things a page of it.
func use(id: StringName) -> void:
	if leaving or place.spot(id).is_empty():
		return
	leaving = true
	walker.input_enabled = false
	(prompt.get_parent() as Control).visible = false
	if PLACES.has(id):
		await _go(id)
		return
	App.world_spot = id
	if id == &"computer":
		await _sit_down()
	App.open_hub_at(PAGES[id][1 if App.career.is_manager() else 0] as StringName)


## They turn and say what is on their mind; asked again, the interface shows who they are, or what they want.
func talk(person: WorldPerson) -> void:
	if not person.talking:
		person.face(walker.position)
		person.say()
		_speaker = person
		return
	leaving = true
	var id := str(person.facts["id"])
	match str(person.facts["kind"]):
		"word":
			App.open_hub_at(&"teammates")
		"player":
			App.open_hub_at(&"player", {"player_id": id})
		"staff":
			App.open_hub_at(&"staff")
		_:
			App.open_hub_at(&"amateurs")


func _go(to: StringName) -> void:
	var from := where
	await _fade(1.0)
	arrive(to, from if to == STREET else STREET, true)
	await _fade(0.0)
	leaving = false
	walker.input_enabled = not menu.visible


func _fade(to: float) -> void:
	var tween := create_tween()
	tween.tween_property(_curtain, ^"color:a", to, FADE)
	await tween.finished


## Escape: the mouse is free and the way out is shown.
func set_menu(open: bool) -> void:
	menu.visible = open
	walker.input_enabled = not open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED


func _process(_delta: float) -> void:
	if walker == null:
		return
	var heard := not leaving and is_instance_valid(_speaker) and _speaker.talking and _speaker.position.distance_to(walker.position) < HEARD
	_subtitle.text = "%s:  “%s”" % [_speaker.facts["name"], _speaker.facts["line"]] if heard else ""
	(_subtitle.get_parent() as Control).visible = heard
	if leaving:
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
			if spot.has("person"):
				talk(spot["person"] as WorldPerson)
			else:
				use(spot["id"] as StringName)


## The view goes to the screen before the interface takes its place.
func _sit_down() -> void:
	var eye := walker.camera
	var from := eye.global_transform
	eye.top_level = true
	eye.global_transform = from
	walker.avatar.visible = false
	var target := (place as HomeRoom).screen.global_transform.translated_local(Vector3(0.0, 0.0, 0.3))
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


func _light(air: Dictionary) -> void:
	_air.ambient_light_color = air["colour"] as Color
	_air.ambient_light_energy = float(air["energy"])
	if air["sky"] == null:
		_air.background_mode = Environment.BG_COLOR
		_air.background_color = Color("05070c")
		return
	var look := ProceduralSkyMaterial.new()
	look.sky_top_color = (air["sky"] as Array)[0] as Color
	look.sky_horizon_color = (air["sky"] as Array)[1] as Color
	look.ground_horizon_color = look.sky_horizon_color
	look.ground_bottom_color = look.sky_horizon_color.darkened(0.4)
	_air.sky = Sky.new()
	_air.sky.sky_material = look
	_air.background_mode = Environment.BG_SKY


## What the monitor shows while nobody sits there.
func _build_screen() -> void:
	if _screen_view != null:
		_screen_view.queue_free()
	_screen_view = SubViewport.new()
	_screen_view.size = Vector2i(960, 540)
	_screen_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_screen_view)
	((place as HomeRoom).screen.material_override as StandardMaterial3D).albedo_texture = _screen_view.get_texture()
	_refresh_screen()


func _refresh_screen() -> void:
	if not App.has_career() or where != HOME or (leaving and not is_instance_valid(_screen_view)):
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
	_curtain = ColorRect.new()
	_curtain.color = Color(0.0, 0.0, 0.0, 0.0)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_curtain)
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
	var spoken := PanelContainer.new()
	spoken.theme_type_variation = &"OverlayPanel"
	spoken.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	spoken.grow_horizontal = Control.GROW_DIRECTION_BOTH
	spoken.grow_vertical = Control.GROW_DIRECTION_BEGIN
	spoken.offset_bottom = -110.0
	spoken.visible = false
	layer.add_child(spoken)
	_subtitle = UIFactory.label("", &"HeaderLabel")
	spoken.add_child(_subtitle)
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
	_menu_title = UIFactory.label("", &"HeaderLabel")
	column.add_child(_menu_title)
	column.add_child(UIFactory.label("Walk with the movement keys, hurry with the walk key, use things and talk to people with %s. The mouse wheel brings the view closer, up to your own eyes." % _key(), &"MutedLabel", true))
	for entry: Array in [["Go on", &"PrimaryAction", func() -> void: set_menu(false)], ["Open the career menu", &"", func() -> void: App.open_hub_at(&"")], ["Go home", &"", _go_home],
			["Main Menu", &"", func() -> void: App.go_to(App.SCENE_MAIN_MENU)]]:
		var button := UIFactory.button(str(entry[0]), entry[1] as StringName)
		button.pressed.connect(entry[2] as Callable)
		column.add_child(button)


func _go_home() -> void:
	set_menu(false)
	if where == HOME or leaving:
		return
	leaving = true
	walker.input_enabled = false
	await _go(HOME)
