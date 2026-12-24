class_name RoomSuite
extends TestSuite
## The world outside the menu: the human's room, the street and the club house, what they show of the career, walking in them, using
## things, talking to people, and the way to the career's interface and back.

const TEST_ROOT: String = "user://tests/room"
const PLAYER: Dictionary = {"first_name": "Alex", "last_name": "Reed", "nickname": "Goalie", "nation_id": "gb", "preferred_role": &"rifler", "difficulty": &"standard", "age": 18}
const MANAGER: Dictionary = {"career": "manager", "first_name": "Robin", "last_name": "Marsh", "nation_id": "gb", "background": "coach", "age": 38}


func suite_name() -> String:
	return "The world outside"


func run() -> void:
	_test_facts()
	_test_talk()
	await _test_every_place()
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	for profile: Dictionary in [PLAYER, MANAGER]:
		var problem: String = app.call("new_career", "Room %d" % profile.size(), profile)
		check(problem.is_empty(), "a career starts (%s)" % problem)
		if problem.is_empty():
			await _test_career(app, app.get("career") as CareerSession)
			await _test_outside(app, app.get("career") as CareerSession)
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


func _test_talk() -> void:
	section("What people say")
	var calm := {"happiness": 0, "wants_move": 0}
	var ahead := {"topic": "match", "other": "Anvil"}
	check(AroundTown.topic_of(calm, 0, ahead) == "match" and AroundTown.topic_of(calm, -60, ahead) == "rival" and AroundTown.topic_of({"happiness": 0, "wants_move": 1}, 30, ahead) == "leave"
		and AroundTown.topic_of({"happiness": -30, "wants_move": 0}, 0, ahead) == "down" and AroundTown.topic_of(calm, 50, {}) == "friend" and AroundTown.topic_of({"happiness": 20}, 0, {}) == "happy", "it depends on how they feel, how they get on with you and what is next")
	check(AroundTown.topic_of({"happiness": 0, "wants_move": 1}, 0, {}) == "plain", "somebody who wants to leave does not tell everybody")
	var whole := true
	for topic: String in AroundTown.LINES:
		for tone: String in ["brash", "humble", "fiery", "measured"]:
			var said := AroundTown.line(topic, tone, "Anvil")
			whole = whole and not said.is_empty() and not said.contains("%")
	check(whole and AroundTown.line("match", "brash", "Anvil").contains("Anvil"), "every line is complete")
	var counts: Array[int] = [0, 0, 0]
	for index: int in 200:
		counts[0] += int(AroundTown.is_there("p%d" % index, 10, 5, 15 * 60, true))
		counts[1] += int(AroundTown.is_there("p%d" % index, 10, 5, 15 * 60, false))
		counts[2] += int(AroundTown.is_there("p%d" % index, 10, 5, 2 * 60, true))
	check(counts[0] == 200 and counts[1] > 40 and counts[1] < 120 and counts[2] == 0, "everybody is there for practice, some at other times, nobody at night (%s)" % [counts])
	check(AroundTown.look("somebody").to_dict() == AroundTown.look("somebody").to_dict(), "somebody always looks the same")


func _test_every_place() -> void:
	section("Every place")
	var places: Array[WorldPlace] = []
	var facts: Array[Dictionary] = []
	for comfort: int in 3:
		places.append(HomeRoom.new())
		facts.append(_facts(comfort, comfort * 4, 13 * 60 + comfort * 300))
	for manager: bool in [false, true]:
		places.append(TownStreet.new())
		facts.append({"club": "Anvil", "colour": Color.ORANGE, "minute": 22 * 60 if manager else 12 * 60, "manager": manager})
		places.append(ClubHouse.new())
		facts.append({"club": "Anvil", "colour": Color.ORANGE, "level": 15 if manager else 3, "cups": 14 if manager else 0, "plan": ["09:00  Scrim"], "practice": "Scrim", "minute": 12 * 60, "manager": manager})
	for index: int in places.size():
		await _test_place(places[index], facts[index], index)


## There is space to stand wherever somebody is meant to, and nobody gets out.
func _test_place(place: WorldPlace, facts: Dictionary, index: int) -> void:
	tree.root.add_child(place)
	place.build(facts)
	var walker := WorldWalker.new()
	tree.root.add_child(walker)
	walker.input_enabled = false
	await wait_physics_frames(2)
	var blocked: Array[String] = []
	for spot: Dictionary in place.spots + place.stands + ([place.start] as Array[Dictionary]):
		walker.place(spot["at"] as Vector3, spot["look"] as Vector3)
		await wait_physics_frames(10)
		if walker.position.distance_to(spot["at"] as Vector3) > 0.12:
			blocked.append("%s %s" % [spot.get("id", spot.get("kind", "start")), spot["at"]])
	check(blocked.is_empty() and place.spots.size() >= 5, "place %d: there is space to stand everywhere (%s)" % [index, blocked])
	var pages := true
	for spot: Dictionary in place.spots:
		var id := spot["id"] as StringName
		pages = pages and (id == TownMap.EXIT or TownMap.ROOMS.has(String(id)) or TownMap.THINGS.has(String(id)))
	check(pages, "place %d: everything in it leads somewhere" % index)
	var ends := Vector2(TownStreet.HALF_LENGTH, TownStreet.FAR_SIDE) if place is TownStreet else (ClubHouse.HALF if place is ClubHouse else HomeRoom.HALF)
	var inside := true
	walker.pace = 8.0
	for way: int in 8:
		walker.place(place.start["at"] as Vector3, place.start["look"] as Vector3)
		walker.arm.rotation.y = 0.0
		walker.scripted_move = Vector2.from_angle(TAU * way / 8.0)
		await wait_physics_frames(170 if place is TownStreet else 60)
		if place is TownStreet and way == 2:
			walker.place(Vector3(1.0, 0.0, 3.6), Vector3(1.0, 1.0, -3.0))
			walker.pace = 1.0
			walker.arm.rotation.y = 0.0
			walker.scripted_move = Vector2(0.0, -1.0)
			await wait_physics_frames(200)
			check(walker.position.z < 0.0 and absf(walker.position.y) < 0.05, "place %d: one can cross the road and get back on the pavement (%s)" % [index, walker.position])
			walker.pace = 8.0
		inside = inside and absf(walker.position.x) < ends.x and absf(walker.position.z) < ends.y and absf(walker.position.y) < 0.35
	check(inside, "place %d: nobody gets out of it" % index)
	walker.queue_free()
	place.queue_free()
	await wait_frames(2)


func _test_career(app: Node, session: CareerSession) -> void:
	section("A manager's room" if session.is_manager() else "A player's room")
	var before := PlaySettings.value(PlaySettings.ROOM)
	PlaySettings.put(PlaySettings.ROOM, 1.0)
	app.call("enter_career")
	await wait_frames(5)
	var scene := tree.current_scene as WorldScene
	check(scene != null, "a career begins in the room")
	if scene == null:
		return
	var facts := HomeLife.of(session)
	check(str(facts["club"]).is_empty() == session.club_id().is_empty() and int(facts["minute"]) == session.repo.clock(), "it knows the club and the time")
	check(scene.place.spot(&"wardrobe").is_empty() == session.is_manager(), "only a player has a wardrobe to choose from")
	check(not scene.walker.avatar.rig.appearance.body.is_empty() and CareerCloset.bodies(CareerCloset.LIFE).has(scene.walker.avatar.rig.appearance.body), "with the everyday model, not the one of matches")
	scene.walker.input_enabled = false
	check(scene.in_reach().is_empty(), "nothing is in reach in the middle of the room")
	var computer := scene.place.spot(&"computer")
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
	scene = tree.current_scene as WorldScene
	check(scene != null and scene.walker.position.distance_to(computer["at"] as Vector3) < 0.2, "getting up puts one back at the desk")
	scene.use(&"calendar")
	await wait_frames(5)
	hub = _hub()
	check(hub != null and hub.current_page_id == &"calendar", "the calendar on the wall opens the calendar")
	app.call("open_career_hub")
	await wait_frames(5)
	check(_hub().current_page_id == &"home", "and only that once")
	var then := session.repo.now()
	app.call("go_to", &"world")
	await wait_frames(5)
	scene = tree.current_scene as WorldScene
	scene.use(&"bed")
	var passed := await wait_until(func() -> bool: return session.repo.now() > then and not scene.leaving, 30.0)
	check(passed and tree.current_scene == scene and scene._notice.is_visible_in_tree() and scene._corner.text.contains(GameDate.clock(session.repo.clock())), "resting lets time pass, right there, and says why it stopped")
	scene.walker.input_enabled = false
	PlaySettings.put(PlaySettings.ROOM, 0.0)
	app.call("enter_career")
	await wait_frames(4)
	check(_hub() != null, "with the setting off a career opens in the menu")
	PlaySettings.put(PlaySettings.ROOM, before)


## Out of the door, into the club house, and what people there say.
func _test_outside(app: Node, session: CareerSession) -> void:
	section("A manager outside" if session.is_manager() else "A player outside")
	app.set("world_place", &"")
	app.set("world_spot", &"")
	app.call("go_to", &"world")
	await wait_frames(5)
	var scene := tree.current_scene as WorldScene
	scene.walker.input_enabled = false
	scene.use(&"home_living")
	check(await wait_until(func() -> bool: return scene.where == &"home_living" and not scene.leaving, 5.0), "a door leads to the next room")
	check(scene.walker.position.distance_to(scene.place.spot(&"home")["at"] as Vector3) < 0.3, "where one stands at the door one came through")
	scene.use(&"exit")
	check(scene.travel.visible and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and scene.travel.buttons.has("mall") == not session.is_manager(), "the front door opens the map")
	check(scene.travel.buttons["home"].disabled and scene.travel.buttons["club"].disabled == session.club_id().is_empty(), "with what is open to them")
	scene.close_travel()
	check(not scene.travel.visible and scene.where == &"home_living", "one can stay")
	session.repo.set_now(Vector2i(session.repo.current_day(), 3 * 60))
	scene.travel_to("arena")
	await wait_frames(3)
	check(scene.where == &"home_living" and not scene.leaving, "nobody gets into a closed place")
	session.repo.set_now(Vector2i(session.repo.current_day(), 13 * 60))
	scene.open_travel()
	scene.travel.buttons["street"].pressed.emit()
	check(await wait_until(func() -> bool: return scene.where == WorldScene.STREET and not scene.leaving, 5.0), "a place on the map is one press away")
	scene.walker.input_enabled = false
	await wait_frames(2)
	check(scene.walker.position.distance_to(scene.place.spot(&"exit")["at"] as Vector3) < 0.3, "one arrives at its way in")
	check(scene.place.spot(&"club").is_empty() == session.club_id().is_empty(), "the club house is open to those who have a club")
	scene.use(&"arena")
	check(await wait_until(func() -> bool: return scene.where == &"arena" and not scene.leaving, 5.0), "a door in the street leads into the arena")
	scene.use(&"competitions")
	await wait_frames(5)
	var hub: Variant = _hub()
	check(hub != null and hub.current_page_id == &"competitions", "the arena shows what is played")
	if session.club_id().is_empty():
		check(AroundTown.club_house(session).is_empty(), "there is no club house without a club")
		_join_a_club(session)
	await _test_club_house(app, session)
	await _test_match_day(app, session)


## Today's match of the club: everybody is at the arena before it, the map and the board say so, and it is played from the stage.
func _test_match_day(app: Node, session: CareerSession) -> void:
	section("Match day")
	var repo := session.repo
	var day := repo.current_day()
	var club := session.club_id()
	repo.db.execute("UPDATE league_fixture SET scheduled_day = ? WHERE home_maps IS NULL AND scheduled_day = ? AND (home_id = ? OR away_id = ?);", [day + 40, day, club, club])
	repo.db.execute("""UPDATE league_fixture SET scheduled_day = ?, kick_off = 1080 WHERE id = (SELECT id FROM league_fixture WHERE home_maps IS NULL AND (home_id = ? OR away_id = ?)
		ORDER BY scheduled_day LIMIT 1);""", [day, club, club])
	repo.set_now(Vector2i(day, 13 * 60))
	check(not MatchNight.gathers(session) and MatchNight.board(repo).any(func(line: String) -> bool: return line.begins_with("18:00")), "the board names today's matches")
	if not session.is_manager():
		var fixture := CareerFixture.new()
		fixture.player_id = session.human_player_id
		fixture.scheduled_day = day
		fixture.kick_off = 18 * 60
		fixture.setup = CareerMatches.practice_setup(repo, session.human_player_id, club, MapTemplates.SANDBOX_ARENA_ID)
		fixture.setup.fixture_id = "room_test"
		fixture.setup.competition = "Test League"
		check(repo.insert_fixture(fixture), "a match is booked")
	repo.set_now(Vector2i(day, 16 * 60 + 30))
	var own := MatchNight.own(session)
	check(str(own.get("place", "")) == TownMap.ARENA and int(own["minute"]) == 18 * 60 and bool(own["due"]) == session.is_manager(), "the match of the day is at the arena (%s)" % own)
	check((AroundTown.club_house(session)["people"] as Array).is_empty() and (AroundTown.room(session, TownMap.TEAM_ROOM)["people"] as Array).size() >= 5, "before it the team is together there, not at the club house")
	var told := false
	for entry: Dictionary in AroundTown.destinations(session, "home"):
		told = told or entry["id"] == TownMap.ARENA and str(entry["match"]).contains("18:00")
	check(told, "the map says so")
	app.set("world_place", &"arena_stage")
	app.call("go_to", &"world")
	await wait_frames(5)
	var scene := tree.current_scene as WorldScene
	scene.walker.input_enabled = false
	check(scene.where == &"arena_stage" and str(scene.place.spot(MatchNight.THING)["label"]) == ("Lead your team" if session.is_manager() else "Wait for your match (18:00)"), "the stage is where it begins")
	if session.is_manager():
		scene.use(MatchNight.THING)
		await wait_frames(6)
		var hub: Variant = _hub()
		check(hub != null and hub.current_page_id == &"match_day", "a manager goes on to lead it")
	else:
		scene.pass_time()
		check(await wait_until(func() -> bool: return not scene.leaving, 30.0) and tree.current_scene == scene, "time passes at the arena too")
		repo.set_now(Vector2i(day, 18 * 60))
		check(MatchNight.label(MatchNight.own(session), false) == "Play your match", "at kick-off it can be played")
	repo.db.execute("DELETE FROM career_fixture WHERE id = 'room_test';", [])


func _join_a_club(session: CareerSession) -> void:
	var repo := session.repo
	var org := str(repo.db.scalar("""SELECT c.organisation_id FROM contract c JOIN staff_contract s ON s.organisation_id = c.organisation_id AND s.status = 'active' AND s.job <> 'manager'
		WHERE c.status = 'active' GROUP BY c.organisation_id HAVING COUNT(DISTINCT c.id) >= 5 ORDER BY c.organisation_id LIMIT 1;""", [], ""))
	if session.is_manager():
		var dice := RandomNumberGenerator.new()
		dice.seed = 3
		HumanManager.take_charge(repo, session.human_manager_id, org, 3000, repo.current_day() + 300, dice)
		return
	var contract := CareerRecords.ContractRecord.new()
	contract.id = "contract_room_test"
	contract.player_id = session.human_player_id
	contract.organisation_id = org
	contract.start_day = repo.current_day()
	contract.end_day = contract.start_day + 300
	contract.is_substitute = true
	repo.sign_contract(contract)


func _test_club_house(app: Node, session: CareerSession) -> void:
	var repo := session.repo
	var day := repo.current_day()
	repo.team.delete_session(session.club_id(), day, 1)
	repo.team.insert_session(session.club_id(), day, 1, TeamSessions.SCRIM, "", "")
	repo.set_now(Vector2i(day, 14 * 60))
	var facts := AroundTown.club_house(session)
	var squad := repo.roster(session.club_id()).filter(func(entry: Dictionary) -> bool: return not (entry["player"] as CareerRecords.PlayerRecord).is_human).size()
	check(not facts.is_empty() and str(facts["practice"]) == "Scrim" and (facts["people"] as Array).size() > squad, "during practice the whole squad and staff are at the club house")
	app.set("world_place", &"club")
	app.call("go_to", &"world")
	await wait_frames(5)
	var scene := tree.current_scene as WorldScene
	scene.walker.input_enabled = false
	check(scene.where == WorldScene.CLUB and scene.people.size() >= mini((facts["people"] as Array).size(), 8), "and can be met there (%d of %d)" % [scene.people.size(), (facts["people"] as Array).size()])
	var person := scene.people[0]
	scene.walker.place(person.position + Vector3(0.0, 0.0, 1.2), person.position + Vector3(0.0, 1.4, 0.0))
	check(scene.in_reach().get("person") == person, "near somebody one can talk to them")
	var before := repo.now()
	scene.talk(person)
	check(person.talking and not str(person.facts["line"]).is_empty() and repo.now() == before and not scene.leaving, "they say something, and nothing changes")
	scene.talk(person)
	await wait_frames(6)
	var hub: Variant = _hub()
	check(hub != null and hub.current_page_id == &"player" and hub.room_button.text == "Walk on", "asked again, the interface shows who they are")
	if hub != null:
		hub.room_button.pressed.emit()
		await wait_frames(5)
		scene = tree.current_scene as WorldScene
		check(scene != null and scene.where == WorldScene.CLUB, "and the way back leads to the club house")
	var twice := 0
	for hour: int in range(8, 24):
		repo.set_now(Vector2i(day, hour * 60))
		var seen: Dictionary[String, bool] = {}
		for place_id: String in TownMap.PLACES:
			for somebody: Dictionary in AroundTown.people(session, place_id):
				twice += int(seen.has(str(somebody["id"])))
				seen[str(somebody["id"])] = true
			var shared := 0
			for room_id: String in TownMap.PLACES[place_id]["rooms"]:
				shared += (AroundTown.room(session, room_id)["people"] as Array).size()
			if shared != AroundTown.people(session, place_id).size() and place_id != "home":
				twice += 100
	check(twice == 0, "everybody is in one room of one place at a time, all day (%d)" % twice)
	repo.set_now(Vector2i(day, 23 * 60 + 30))
	check((AroundTown.club_house(session)["people"] as Array).is_empty(), "at night nobody is there")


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
