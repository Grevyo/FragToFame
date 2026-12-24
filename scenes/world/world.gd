class_name WorldScene
extends Node3D
## The world outside the menu and the matches: the rooms and places of [TownMap], one at a time. Doors lead from room to room, and the
## way out of a place opens the [TravelMap]. The career's interface is the computer at home; other things open its pages, and people say
## what is on their mind ([AroundTown]). A room is a designed scene when there is one ([DesignedRoom]), a built one otherwise. Nothing
## can only be done here.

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
## How long the reason why time stopped stays on the screen (seconds).
const NOTICE_SECONDS: float = 12.0
var where: StringName = HOME
var place: WorldPlace
var people: Array[WorldPerson] = []
var walker: WorldWalker
var prompt: Label
var menu: PanelContainer
var travel: TravelMap
var leaving: bool = false
var _facts: Dictionary = {}
var _screen_view: SubViewport
var _air: Environment
var _world: WorldEnvironment
var _curtain: ColorRect
var _menu_title: Label
var _speaker: WorldPerson = null
var _subtitle: Label
## The time, the next match and what waits, in the corner; and why time stopped, for a while.
var _corner: Label
var _notice: Label
var _notice_left: float = 0.0


func _ready() -> void:
	if not App.has_career():
		App.go_to.call_deferred(App.SCENE_CAREER_SELECT)
		return
	_air = Environment.new()
	_air.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_air.ssao_enabled = true
	_air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_world = WorldEnvironment.new()
	_world.environment = _air
	add_child(_world)
	walker = WorldWalker.new()
	add_child(walker)
	walker.avatar.apply(HomeLife.look(App.career))
	_build_overlay()
	arrive(App.world_place if TownMap.ROOMS.has(String(App.world_place)) else HOME, App.world_spot)
	walker.camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	App.match_call_changed.connect(_on_match_called)
	CareerSync.world_changed.connect(_refresh_screen)
	CareerSync.world_changed.connect(_show_corner)
	_on_match_called()


## Builds a place and puts the human at one of its [member WorldPlace.spots] ("" = where it begins). [param through]: they
## come out of that door and look away from it.
func arrive(to: StringName, at: StringName, through: bool = false) -> void:
	if place != null:
		place.queue_free()
		for person: WorldPerson in people:
			person.queue_free()
		people.clear()
	where = to if _may_be_in(to) else HOME
	_facts = AroundTown.room(App.career, String(where))
	place = make_room(String(where))
	add_child(place)
	place.build(_facts)
	_people(_facts["people"] as Array, not str(_facts.get("practice", "")).is_empty())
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
	_menu_title.text = str(_facts["name"]).to_upper()
	_show_corner()


## The room as it was designed, or as it is until then.
static func make_room(id: String) -> WorldPlace:
	var designed := DesignedRoom.path_of(id)
	if ResourceLoader.exists(designed):
		return DesignedRoom.new(load(designed) as PackedScene)
	match id:
		"home":
			return HomeRoom.new()
		"club":
			return ClubHouse.new()
		"street":
			return TownStreet.new()
	return PlainRoom.new()


## Whether the human has business in a room at all; closing time sends nobody home.
func _may_be_in(room: StringName) -> bool:
	var place_id := TownMap.place_of(String(room))
	return TownMap.closed(place_id, App.career.is_manager(), not App.career.club_id().is_empty(), (TownMap.PLACES[place_id]["open"] as Vector2i).x).is_empty()


## Puts everybody where the place has room for them: at the computers during practice, around otherwise.
func _people(who: Array, practice: bool) -> void:
	var free: Array[Dictionary] = place.stands.duplicate()
	for facts: Dictionary in who:
		var wanted: Array[String] = [""]
		if where == CLUB and not place is DesignedRoom:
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


## Uses [param id]: a door leads to the next room, the way out to the map, the computer opens the career's interface, other things a page of it.
func use(id: StringName) -> void:
	if leaving or place.spot(id).is_empty():
		return
	if id == TownMap.EXIT:
		open_travel()
		return
	if id == &"bed":
		pass_time()
		return
	if id == MatchNight.THING and _play_match():
		return
	leaving = true
	walker.input_enabled = false
	(prompt.get_parent() as Control).visible = false
	if TownMap.ROOMS.has(String(id)):
		await go(id)
		return
	App.world_spot = id
	if id == &"computer":
		await _sit_down()
	App.open_hub_at(page_of(id))


func page_of(thing: StringName) -> StringName:
	for entry: Dictionary in _facts["things"]:
		if entry["id"] == thing:
			return entry["page"] as StringName
	return &""


## Lets time pass where one is, until something needs the human ([CalendarRun]). With friends in the career it passes when everybody is
## ready, which the interface asks for.
func pass_time() -> void:
	if leaving:
		return
	if CareerSync.has_company() or App.career.is_guest():
		App.world_spot = &"bed" if where == HOME else &""
		App.open_hub_at(App.HUB_CONTINUE)
		return
	menu.visible = false
	leaving = true
	walker.input_enabled = false
	(prompt.get_parent() as Control).visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var run := App.begin_continue()
	await CareerCalendarOverlay.play(self, run)
	if not is_inside_tree() or not App.has_career():
		return
	var outcome := App.finish_calendar_run(run)
	var room := where
	var at := walker.position
	var look := at - walker.arm.global_basis.z + Vector3.UP * 1.4
	arrive(where, &"")
	if where == room:
		walker.place(at, look)
	tell(str(outcome["reason"]))
	leaving = false
	set_menu(false)
	_on_match_called()


## Starts the human's match of the day, or lets time pass until it. False when a page has to be opened for it.
func _play_match() -> bool:
	var match_ := _facts["match"] as Dictionary
	if match_.is_empty():
		return true
	if not bool(match_["due"]):
		pass_time()
		return true
	if App.career.is_manager():
		return false
	App.world_spot = MatchNight.THING
	var problem := App.start_career_fixture(str(match_["id"]))
	if not problem.is_empty():
		tell(problem)
	return true


## Shows [param text] at the top for a while.
func tell(text: String) -> void:
	_notice.text = text
	_notice_left = NOTICE_SECONDS
	(_notice.get_parent() as Control).visible = not text.is_empty()


func _show_corner() -> void:
	if not App.has_career():
		return
	var repo := App.career.repo
	var lines: PackedStringArray = ["%s  ·  %s" % [GameDate.format_long(repo.current_day()), GameDate.clock(repo.clock())]]
	var match_ := MatchNight.own(App.career)
	if not match_.is_empty():
		lines.append("%s today: %s, %s" % [GameDate.clock(int(match_["minute"])), match_["title"], TownMap.PLACES[str(match_["place"])]["name"]])
	# A booked match is said above, or not yet of today.
	var waiting := CareerInboxPage.actions(App.career).size() - int(not match_.is_empty() if App.career.is_manager() else repo.pending_fixture(App.career.human_player_id) != null)
	if waiting > 0:
		lines.append("1 thing waits for you in the career menu" if waiting == 1 else "%d things wait for you in the career menu" % waiting)
	_corner.text = "\n".join(lines)


## The map with everywhere one can go.
func open_travel() -> void:
	if leaving or travel.visible:
		return
	menu.visible = false
	tell("")
	walker.input_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	travel.open(AroundTown.destinations(App.career, TownMap.place_of(String(where))), App.career.repo.clock())


func close_travel() -> void:
	travel.visible = false
	set_menu(false)


## To another place of the town, wherever one is.
func travel_to(place_id: String) -> void:
	if leaving or not TownMap.closed(place_id, App.career.is_manager(), not App.career.club_id().is_empty(), App.career.repo.clock()).is_empty():
		return
	close_travel()
	leaving = true
	walker.input_enabled = false
	await go(StringName(TownMap.entrance(place_id)), true)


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


## Into another room, through the door that leads back to where one comes from, or else (and always [param by_map]) by its way out.
func go(to: StringName, by_map: bool = false) -> void:
	var from := where
	await _fade(1.0)
	var closed := TownMap.place_of(String(to)) != TownMap.place_of(String(from)) and not TownMap.closed(TownMap.place_of(String(to)), App.career.is_manager(), not App.career.club_id().is_empty(), App.career.repo.clock()).is_empty()
	if not closed:
		var back := not by_map and (TownMap.ROOMS[String(to)]["doors"] as Array).has(String(from))
		arrive(to, from if back else TownMap.EXIT, true)
	await _fade(0.0)
	leaving = false
	walker.input_enabled = not menu.visible and not travel.visible


func _fade(to: float) -> void:
	var tween := create_tween()
	tween.tween_property(_curtain, ^"color:a", to, FADE)
	await tween.finished


## Escape: the mouse is free and the way out is shown.
func set_menu(open: bool) -> void:
	menu.visible = open
	walker.input_enabled = not open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	if walker == null:
		return
	if _notice_left > 0.0:
		_notice_left -= delta
		if _notice_left <= 0.0:
			(_notice.get_parent() as Control).visible = false
	var heard := not leaving and is_instance_valid(_speaker) and _speaker.talking and _speaker.position.distance_to(walker.position) < HEARD
	_subtitle.text = "%s:  “%s”" % [_speaker.facts["name"], _speaker.facts["line"]] if heard else ""
	(_subtitle.get_parent() as Control).visible = heard
	if leaving:
		return
	var spot := in_reach() if not menu.visible and not travel.visible else {}
	prompt.text = "" if spot.is_empty() else "%s   %s" % [_key(), spot["label"]]
	(prompt.get_parent() as Control).visible = not spot.is_empty()


func _unhandled_input(event: InputEvent) -> void:
	if walker == null or leaving:
		return
	if event.is_action_pressed(InputActions.PAUSE_MENU):
		get_viewport().set_input_as_handled()
		if travel.visible:
			close_travel()
		else:
			set_menu(not menu.visible)
	elif event.is_action_pressed(InputActions.INTERACT) and not menu.visible and not travel.visible:
		var spot := in_reach()
		if not spot.is_empty():
			get_viewport().set_input_as_handled()
			if spot.has("person"):
				talk(spot["person"] as WorldPerson)
			else:
				use(spot["id"] as StringName)


## The picture of the computer at home (null when a designed room has none).
func _monitor() -> MeshInstance3D:
	var built := place as HomeRoom
	return built.screen if built != null else ((place as DesignedRoom).screen() if place is DesignedRoom else null)


## The view goes to the screen before the interface takes its place.
func _sit_down() -> void:
	var eye := walker.camera
	var from := eye.global_transform
	eye.top_level = true
	eye.global_transform = from
	walker.avatar.visible = false
	var shown := _monitor()
	if shown == null:
		return
	var target := shown.global_transform.translated_local(Vector3(0.0, 0.0, 0.3))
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
	if air.has("environment"):
		_world.environment = air["environment"] as Environment
		return
	_world.environment = _air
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
	var shown := _monitor()
	if shown == null:
		return
	if _screen_view != null:
		_screen_view.queue_free()
	_screen_view = SubViewport.new()
	_screen_view.size = Vector2i(960, 540)
	_screen_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_screen_view)
	var picture := StandardMaterial3D.new()
	picture.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	picture.albedo_texture = _screen_view.get_texture()
	shown.material_override = picture
	_refresh_screen()


func _refresh_screen() -> void:
	if not App.has_career() or where != HOME or not is_instance_valid(_screen_view):
		return
	var facts := HomeLife.of(App.career)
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
	column.add_child(UIFactory.label("%s  ·  %s" % [facts["day"], GameDate.clock(int(facts["minute"]))], &"HeaderLabel"))
	var waiting := CareerInboxPage.actions(App.career).size()
	var card := UIFactory.card(column, str(facts["club"]) if not str(facts["club"]).is_empty() else "No club yet", true)
	card.add_child(UIFactory.label("Nothing waits for you." if waiting == 0 else ("1 thing waits for you." if waiting == 1 else "%d things wait for you." % waiting), &"HeaderLabel"))
	if not str(facts["next"]).is_empty():
		card.add_child(UIFactory.label("Next match: " + str(facts["next"]), &"HeaderLabel", true))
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
	var corner := PanelContainer.new()
	corner.theme_type_variation = &"OverlayPanel"
	corner.position = Vector2(24, 24)
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(corner)
	_corner = UIFactory.label("")
	corner.add_child(_corner)
	var told := PanelContainer.new()
	told.theme_type_variation = &"OverlayPanel"
	told.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	told.grow_horizontal = Control.GROW_DIRECTION_BOTH
	told.offset_top = 170.0
	told.mouse_filter = Control.MOUSE_FILTER_IGNORE
	told.visible = false
	layer.add_child(told)
	_notice = UIFactory.label("", &"HeaderLabel", true)
	_notice.custom_minimum_size.x = 620
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	told.add_child(_notice)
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
	for entry: Array in [["Go on", &"PrimaryAction", func() -> void: set_menu(false)], ["Open the career menu", &"", func() -> void: App.open_hub_at(&"")], ["Travel", &"", open_travel], ["Let time pass", &"", pass_time],
			["Main Menu", &"", func() -> void: App.go_to(App.SCENE_MAIN_MENU)]]:
		var button := UIFactory.button(str(entry[0]), entry[1] as StringName)
		button.pressed.connect(entry[2] as Callable)
		column.add_child(button)
	travel = TravelMap.new()
	layer.add_child(travel)
	travel.chosen.connect(travel_to)
	travel.closed.connect(close_travel)
