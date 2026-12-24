class_name RoomSuite
extends TestSuite
## The human's own room: what it shows of the career, walking in it, using things, and the way to the career's interface and back.

const TEST_ROOT: String = "user://tests/room"
const PLAYER: Dictionary = {"first_name": "Alex", "last_name": "Reed", "nickname": "Goalie", "nation_id": "gb", "preferred_role": &"rifler", "difficulty": &"standard", "age": 18}
const MANAGER: Dictionary = {"career": "manager", "first_name": "Robin", "last_name": "Marsh", "nation_id": "gb", "background": "coach", "age": 38}


func suite_name() -> String:
	return "Your room"


func run() -> void:
	_test_facts()
	await _test_every_room()
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	for profile: Dictionary in [PLAYER, MANAGER]:
		var problem: String = app.call("new_career", "Room %d" % profile.size(), profile)
		check(problem.is_empty(), "a career starts (%s)" % problem)
		if problem.is_empty():
			await _test_career(app, app.get("career") as CareerSession)
		app.call("close_career")
	app.set("career_saves", original)
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _test_facts() -> void:
	section("What it shows")
	check(HomeLife.comfort(0, 0) == HomeLife.Comfort.SMALL and HomeLife.comfort(3, 0) == HomeLife.Comfort.OWN and HomeLife.comfort(1, 0) == HomeLife.Comfort.LARGE
		and HomeLife.comfort(0, 6) == HomeLife.Comfort.LARGE, "a better club or cups make a better home")
	check(HomeRoom.is_day(12 * 60) and not HomeRoom.is_day(22 * 60) and not HomeRoom.is_day(3 * 60), "day and night")


func _facts(comfort: int, cups: int, minute: int) -> Dictionary:
	return {"manager": false, "club": "Anvil", "short": "ANV", "colour": Color.ORANGE, "cups": cups, "every_cup": cups, "medals": cups, "day": "Monday", "date": Vector2i(3, 14),
		"minute": minute, "comfort": comfort, "name": "Test", "next": ""}


func _test_every_room() -> void:
	section("Every kind of room")
	for comfort: int in 3:
		var room := HomeRoom.new()
		tree.root.add_child(room)
		room.build(_facts(comfort, comfort * 4, 13 * 60 + comfort * 300))
		var walker := WorldWalker.new()
		tree.root.add_child(walker)
		walker.input_enabled = false
		await wait_physics_frames(2)
		var reached := 0
		for spot: Dictionary in room.spots:
			walker.place(spot["at"] as Vector3, spot["look"] as Vector3)
			await wait_physics_frames(12)
			var stood := walker.position.distance_to(spot["at"] as Vector3)
			if stood < 0.12:
				reached += 1
			else:
				check(false, "standing at %s moved them by %.2f m" % [spot["id"], stood])
		check(reached == room.spots.size() and reached == 5, "room %d: there is space to stand at everything in it" % comfort)
		# Against every wall and corner: nobody leaves the room.
		walker.place(Vector3(0.2, 0.0, 1.0), Vector3.ZERO)
		var inside := true
		for way: int in 8:
			walker.scripted_move = Vector2.from_angle(TAU * way / 8.0)
			await wait_physics_frames(110)
			inside = inside and absf(walker.position.x) < HomeRoom.HALF.x and absf(walker.position.z) < HomeRoom.HALF.y and absf(walker.position.y) < 0.1
		check(inside, "room %d: its walls hold" % comfort)
		walker.queue_free()
		room.queue_free()
		await wait_frames(2)


func _test_career(app: Node, session: CareerSession) -> void:
	section("A manager's room" if session.is_manager() else "A player's room")
	var before := PlaySettings.value(PlaySettings.ROOM)
	PlaySettings.put(PlaySettings.ROOM, 1.0)
	RoomScene.last_spot = &""
	app.call("enter_career")
	await wait_frames(5)
	var scene := tree.current_scene as RoomScene
	check(scene != null, "a career begins in the room")
	if scene == null:
		return
	var facts := HomeLife.of(session)
	check(str(facts["club"]).is_empty() == session.club_id().is_empty() and int(facts["minute"]) == session.repo.clock(), "it knows the club and the time")
	check(scene.room.spot(&"wardrobe").is_empty() == session.is_manager(), "only a player has a wardrobe to choose from")
	check(not scene.walker.avatar.rig.appearance.body.is_empty() and CareerCloset.bodies(CareerCloset.LIFE).has(scene.walker.avatar.rig.appearance.body), "with the everyday model, not the one of matches")
	scene.walker.input_enabled = false
	check(scene.in_reach().is_empty(), "nothing is in reach in the middle of the room")
	var computer := scene.room.spot(&"computer")
	scene.walker.place(computer["at"] as Vector3, computer["look"] as Vector3)
	await wait_frames(3)
	check(scene.in_reach().get("id") == &"computer" and scene.prompt.text.contains("computer"), "at the desk the computer can be used")
	scene.walker.place(computer["at"] as Vector3, (computer["at"] as Vector3) + Vector3(0.0, 1.0, 2.0))
	check(scene.in_reach().is_empty(), "but not with one's back to it")
	scene.walker.set_distance(0.0)
	await wait_frames(2)
	check(scene.walker.sees_own_eyes() and not scene.walker.avatar.visible, "the view can be their own eyes")
	scene.set_menu(true)
	check(scene.menu.visible and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Escape frees the mouse")
	scene.set_menu(false)
	scene.walker.input_enabled = false
	scene.use(&"computer")
	scene.use(&"bed")
	var opened := await wait_until(func() -> bool: return _hub() != null, 5.0)
	var hub: Variant = _hub()
	check(opened and hub.current_page_id == &"home", "the computer opens the career menu, once")
	if not opened:
		return
	hub.room_button.pressed.emit()
	await wait_frames(5)
	scene = tree.current_scene as RoomScene
	check(scene != null and scene.walker.position.distance_to(computer["at"] as Vector3) < 0.2, "getting up puts one back at the desk")
	scene.use(&"calendar")
	await wait_frames(5)
	hub = _hub()
	check(hub != null and hub.current_page_id == &"calendar", "the calendar on the wall opens the calendar")
	app.call("open_career_hub")
	await wait_frames(5)
	check(_hub().current_page_id == &"home", "and only that once")
	var then := session.repo.now()
	app.call("go_to", &"room")
	await wait_frames(5)
	(tree.current_scene as RoomScene).use(&"bed")
	var passed := await wait_until(func() -> bool: return session.repo.now() > then, 20.0)
	check(passed, "resting lets time pass")
	PlaySettings.put(PlaySettings.ROOM, 0.0)
	app.call("enter_career")
	await wait_frames(4)
	check(_hub() != null, "with the setting off a career opens in the menu")
	PlaySettings.put(PlaySettings.ROOM, before)


## The career's interface, when it is what is open.
func _hub() -> Variant:
	return tree.current_scene if tree.current_scene != null and tree.current_scene.is_in_group(&"career_hub") else null


func _clean(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for folder: String in dir.get_directories():
		_clean(path.path_join(folder))
	DirAccess.remove_absolute(path)
