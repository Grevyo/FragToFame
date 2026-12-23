extends TestSuite
## The matchmaking lobby: queueing alone, friends made in matches, teammates, who is online, and what playing
## together does to people.

const TEST_ROOT: String = "user://tests/match_lobby"
const PROFILE: Dictionary = {"first_name": "Alex", "last_name": "Reed", "nickname": "Reedy", "nation_id": "gb",
	"preferred_role": &"rifler", "difficulty": &"standard", "age": 19}


func suite_name() -> String:
	return "Matchmaking lobby"


func run() -> void:
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	_test_rules()
	var problem: String = app.call("new_career", "Lobby", PROFILE)
	check(problem.is_empty(), "a career starts (%s)" % problem)
	if problem.is_empty():
		var session := app.get("career") as CareerSession
		_test_meeting(session.repo, session.human_player_id)
		_test_people(session.repo, session.human_player_id)
		_test_club(session.repo, session.human_player_id)
		await _test_page(app, session)
	app.call("close_career")
	app.set("career_saves", original)
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _test_rules() -> void:
	section("What people make of a match")
	check(MatchLobby.felt(true, true, 1.0) > 0.0 and MatchLobby.felt(true, false, 1.0) < 0.0, "winning together brings people closer")
	check(MatchLobby.felt(true, false, 1.5) > MatchLobby.felt(true, false, 0.7) and MatchLobby.felt(false, true, 1.5) > MatchLobby.felt(false, true, 0.7),
		"playing well impresses teammates and opponents")
	check(MatchLobby.accepts(6.0, 0.0, 10) and not MatchLobby.accepts(6.0, 30.0, 10) and not MatchLobby.accepts(-3.0, 0.0, 10)
		and MatchLobby.accepts(-3.0, 0.0, 18),
		"much better players and those who had a bad time say no, the sociable are easier")
	check(MatchLobby.online_chance(18, 0.0, 0.0) > MatchLobby.online_chance(4, 0.0, 0.0) and MatchLobby.online_chance(10, 60.0, 0.0) < MatchLobby.online_chance(10, 0.0, 0.0),
		"the dedicated are online more, the tired less")


func _test_meeting(repo: CareerRepository, me: String) -> void:
	section("Meeting people")
	check(repo.lobby.met(me, 20).is_empty() and MatchLobby.people(repo, me, []).is_empty(), "nobody is known at first")
	check(_play(repo, me, []), "a match alone")
	var met := repo.lobby.met(me, 20)
	check(met.size() == 9 and met.filter(func(person: Dictionary) -> bool: return int(person["together"]) == 1).size() == 4, "nine people are met, four of them teammates")
	var mate := str(met.filter(func(person: Dictionary) -> bool: return int(person["together"]) == 1)[0]["person_id"])
	check(MatchLobby.problem(repo, me, [mate] as Array[String], []) != "", "somebody met is not yet a friend")
	repo.db.execute("UPDATE lobby_contact SET liking = -30 WHERE person_id = ?;", [mate])
	check(not MatchLobby.befriend(repo, me, mate).is_empty(), "they have to like the player")
	repo.db.execute("UPDATE lobby_contact SET liking = 60 WHERE person_id = ?;", [mate])
	check(MatchLobby.befriend(repo, me, mate).is_empty() and repo.lobby.friends(me).size() == 1 and repo.lobby.met(me, 20).size() == 8, "then they become a friend")
	check(not MatchLobby.befriend(repo, me, "ama_nobody").is_empty(), "only people from a match can be asked")


func _test_people(repo: CareerRepository, me: String) -> void:
	section("Queueing with friends")
	for person: Dictionary in repo.lobby.met(me, 20):
		repo.db.execute("UPDATE lobby_contact SET liking = 60, friend = 1 WHERE person_id = ?;", [person["person_id"]])
	var online: Array[String] = []
	var offline := ""
	for person: Dictionary in MatchLobby.people(repo, me, []):
		if str(person["why"]).is_empty():
			online.append(str(person["id"]))
		else:
			offline = str(person["id"])
	check(MatchLobby.people(repo, me, []) == MatchLobby.people(repo, me, []), "who is online stays so for the day")
	if not offline.is_empty():
		check(not CareerFixtures.schedule(repo, me, repo.map_pool()[0], [offline] as Array[String]).is_empty() and repo.pending_fixture(me) == null, "nobody offline can be taken along")
	if online.size() >= 2:
		check(not MatchLobby.problem(repo, me, [online[0], online[0]] as Array[String], []).is_empty(), "nobody comes twice")
		var party: Array[String] = [online[0], online[1]]
		check(CareerFixtures.schedule(repo, me, repo.map_pool()[0], party).is_empty(), "a lobby of three finds a match")
		var setup := repo.pending_fixture(me).setup
		var home: Array = setup.home_lineup.map(func(member: Dictionary) -> String: return str(member["player_id"]))
		var everyone: Dictionary[String, bool] = {}
		for member: Dictionary in setup.home_lineup + setup.away_lineup:
			everyone[str(member["player_id"])] = true
		check(home.slice(0, 3) == [me, online[0], online[1]] and home.size() == 5 and everyone.size() == 10, "they are on the player's side, and nobody plays twice")
		check(setup.home_lineup.slice(1).all(func(member: Dictionary) -> bool: return not (member["abilities"] as Dictionary).is_empty()), "with what they can do")
		check(_finish(repo, me) and int(repo.lobby.contact(me, online[0])["together"]) + int(repo.lobby.contact(me, online[0])["against"]) == 2, "and it is remembered")
	var amateurs := repo.lobby.friends(me).filter(func(person: Dictionary) -> bool: return bool(person["amateur"]))
	if not amateurs.is_empty():
		var id := str(amateurs[0]["person_id"])
		var dice := RandomNumberGenerator.new()
		var professional := WorldRookies.turn_professional(repo, repo.world.amateur(id), repo.current_day(), dice)
		check(repo.lobby.contact(me, id).is_empty() and bool(repo.lobby.contact(me, professional)["friend"]), "a friend who turns professional stays a friend")


func _test_club(repo: CareerRepository, me: String) -> void:
	section("With a club")
	var org := ""
	for entry: Dictionary in repo.organisations():
		if int(entry["roster_size"]) >= 5 and int(entry["roster_size"]) < 7:
			org = (entry["organisation"] as CareerRecords.OrganisationRecord).id
	var contract := CareerRecords.ContractRecord.new()
	contract.id = "ctr_lobby"
	contract.player_id = me
	contract.organisation_id = org
	contract.role = &"rifler"
	contract.is_substitute = true
	contract.start_day = repo.current_day()
	contract.end_day = 900
	check(repo.sign_contract(contract), "the player signs")
	var mates := MatchLobby.people(repo, me, []).filter(func(person: Dictionary) -> bool: return str(person["kind"]) == MatchLobby.TEAMMATE)
	check(mates.size() >= 5, "teammates can be invited (%d)" % mates.size())
	check(_schedule_solo(repo, me), "the player still queues alone")
	var setup := repo.pending_fixture(me).setup
	var squad: Array = repo.roster(org).map(func(member: Dictionary) -> String: return (member["player"] as CareerRecords.PlayerRecord).id)
	check(setup.away_team_id.begins_with("mix_") and setup.home_team_id == "mix_" + me, "with a mix against a mix, not club against club")
	check(setup.home_lineup.slice(1).all(func(member: Dictionary) -> bool: return not squad.has(str(member["player_id"]))), "and nobody from the club unasked")
	check(_finish(repo, me), "it is played")
	for day: int in 30:
		var free := MatchLobby.people(repo, me, []).filter(func(person: Dictionary) -> bool: return str(person["kind"]) == MatchLobby.TEAMMATE and str(person["why"]).is_empty())
		if free.is_empty():
			repo.set_meta_value("current_day", (repo.current_day() + 1))
			continue
		var mate := str(free[0]["id"])
		var bond := repo.relationship(me, mate)
		check(_play(repo, me, [mate] as Array[String]) and repo.relationship(me, mate) > bond, "winning with a teammate helps in the club too")
		repo.set_relationship(me, mate, -60, repo.current_day())
		check(MatchLobby.people(repo, me, []).any(func(person: Dictionary) -> bool: return str(person["id"]) == mate and not str(person["why"]).is_empty()),
			"a teammate who cannot stand the player stays away")
		return
	check(false, "no teammate was online in a month")


func _test_page(app: Node, session: CareerSession) -> void:
	section("The page")
	app.call("open_career_hub")
	await wait_frames(3)
	var hub := tree.current_scene
	hub.call("show_page", &"matchmaking")
	await wait_frames(2)
	var free: Array[Dictionary] = []
	for day: int in 30:
		free = MatchLobby.people(session.repo, session.human_player_id, []).filter(func(person: Dictionary) -> bool: return str(person["why"]).is_empty())
		if not free.is_empty():
			break
		session.repo.set_meta_value("current_day", (session.repo.current_day() + 1))
	hub.call("refresh")
	await wait_frames(2)
	check(_button(hub, "Queue solo") != null, "it offers to queue alone")
	var invite := _button(hub, "Invite")
	check(invite != null and not free.is_empty(), "and people to invite")
	if invite == null:
		return
	invite.pressed.emit()
	await wait_frames(3)
	var queue := _button(hub, "Queue as 2")
	check(queue != null, "with one invited it queues as two")
	if queue != null:
		queue.pressed.emit()
		await wait_frames(3)
		var fixture := session.repo.pending_fixture(session.human_player_id)
		check(fixture != null and fixture.setup.home_team_name == "Reedy's lobby", "and finds a match")
	CareerMatchmakingPage.invited.clear()


func _schedule_solo(repo: CareerRepository, me: String) -> bool:
	return CareerFixtures.schedule(repo, me, repo.map_pool()[0]).is_empty()


func _play(repo: CareerRepository, me: String, party: Array[String]) -> bool:
	return CareerFixtures.schedule(repo, me, repo.map_pool()[0], party).is_empty() and _finish(repo, me)


## Wins the booked match. The day stays, so that the same people are online.
func _finish(repo: CareerRepository, me: String) -> bool:
	var setup := repo.pending_fixture(me).setup
	var result := MatchResult.create(setup.fixture_id, setup.rounds_to_win(), 2, MatchResult.SOURCE_SIMULATION)
	result.map_id = setup.map_id
	var problem := CareerFixtures.record_result(repo, me, result, true, false)
	return problem.is_empty()


func _button(root: Node, text: String) -> Button:
	for button: Node in root.find_children("*", "Button", true, false):
		if (button as Button).text == text and not (button as Button).disabled and (button as Button).is_visible_in_tree():
			return button as Button
	return null


func _clean(folder: String) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for child: String in dir.get_directories():
		_clean(folder.path_join(child))
	DirAccess.remove_absolute(folder)
