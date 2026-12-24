extends TestSuite
## Player careers and manager careers are two things: chosen at the start, with pages and goals of their own.
## A manager can start a club, and a player can stop playing and become a manager in the same world.

const TEST_ROOT: String = "user://tests/career_modes"
const PLAYER_ONLY: Array[StringName] = [&"matchmaking", &"training", &"statistics", &"wardrobe", &"armoury", &"crates", &"profile"]
const MANAGER_ONLY: Array[StringName] = [&"squad", &"transfers", &"manager_career", &"match_day"]


func suite_name() -> String:
	return "Player and manager careers"


func run() -> void:
	_clean(ProjectSettings.globalize_path(TEST_ROOT))
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	_test_rules()
	await _test_own_club(app)
	await _test_retirement(app)
	app.call("close_career")
	app.set("career_saves", original)
	app.set("career_kind", "player")
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _test_rules() -> void:
	section("A club of one's own")
	check(OwnClub.validate({"name": "Marsh United", "region_id": "eu_west", "colour": "2f7fd0"}).is_empty() and OwnClub.validate({}).size() == 3,
		"it needs a name, a region and a colour")
	check(OwnClub.backing(60) > OwnClub.backing(20) and OwnClub.backing(20) > OwnClub.backing(0) and OwnClub.backing(0) > 0,
		"the better known the founder, the more people back them")


func _test_own_club(app: Node) -> void:
	section("Starting as a manager with a new club")
	app.call("open_careers", "manager")
	await wait_frames(3)
	var form := tree.current_scene
	check(bool(form.call("is_manager")) and not (form.get("role_option") as OptionButton).visible, "the manager's screen asks a manager's questions")
	form.call("choose_kind", "player")
	check(not (form.get("start_option") as OptionButton).visible and (form.get("role_option") as OptionButton).visible, "the player's screen a player's")
	form.call("choose_kind", "manager")
	var start := form.get("start_option") as OptionButton
	start.select(1)
	start.item_selected.emit(1)
	var new_club := form.get("new_club") as NewClubForm
	check(new_club.visible and not (form.get("club_option") as OptionButton).visible, "a new club instead of a list of clubs")
	(form.get("first_name_edit") as LineEdit).text = "Robin"
	(form.get("last_name_edit") as LineEdit).text = "Marsh"
	(form.get("career_name_edit") as LineEdit).text = "Own club"
	check(not str(form.call("create_career")).is_empty(), "no name, no club")
	new_club.name_edit.text = "Marsh United"
	var problem: String = form.call("create_career")
	check(problem.is_empty(), "the career starts (%s)" % problem)
	if not problem.is_empty():
		return
	await wait_frames(3)
	var session := app.get("career") as CareerSession
	var repo := session.repo
	var me := session.human_manager_id
	var club := session.club_id()
	var org := repo.get_organisation(club)
	check(org != null and org.name == "Marsh United" and org.tier == 4 and repo.roster(club).is_empty() and repo.organisation_balance(club) > 0, "at the bottom, with money and no players")
	check(repo.manager.owner_of(club) == me and str(repo.world.club(club)["owner_name"]) == "Robin Marsh", "and it is theirs")
	check(not OwnClub.start(repo, me, {"name": "Second", "region_id": "na", "colour": "ffffff"}).is_empty(), "one club is enough")
	check(tree.current_scene is WorldScene, "a new career begins in their room")
	app.call("open_career_hub")
	await wait_frames(3)
	_check_pages(tree.current_scene, MANAGER_ONLY, PLAYER_ONLY, "manager")
	var road := CareerRoad.steps(session)
	check(bool(road[0]["done"]) and CareerRoad.current(road) == 1, "the next step is a team")

	var dice := RandomNumberGenerator.new()
	dice.seed = 4
	check(CareerCalendar.advance_to(repo, 1, dice), "the first day passes")
	var signed := 0
	for free: Dictionary in repo.free_agent_pool():
		if signed == 5:
			break
		var id := str(free["id"])
		if not ManagerDeals.bid(repo, club, id, 0).is_empty():
			continue
		var deal := repo.deals.open_for(club, id)
		var talk := ManagerDeals.offer_terms(repo, str(deal["id"]), ManagerDeals.demand(repo, id, club, ""), 1, "")
		signed += 1 if bool(talk["signed"]) else 0
		if not bool(talk["signed"]):
			ManagerDeals.break_off(repo, str(deal["id"]))
	check(signed == 5, "five free players can be signed with the money there is (%d)" % signed)
	check(CareerRoad.current(CareerRoad.steps(session)) == 2, "then the team has to win")
	var entered := int(repo.db.scalar("SELECT COUNT(*) FROM league_fixture WHERE home_id = ? OR away_id = ?;", [club, club], 0))
	check(CareerCalendar.advance_to(repo, 45, dice), "the season begins")
	entered = int(repo.db.scalar("SELECT COUNT(*) FROM league_fixture WHERE home_id = ? OR away_id = ?;", [club, club], 0))
	check(entered > 0, "the new club plays in its first season (%d series)" % entered)
	repo.management.set_trust(club, 0.0)
	for week: int in 4:
		JobSecurity.weekly(repo, 7 * (20 + week), dice)
		repo.management.set_trust(club, 0.0)
	check(repo.manager.club_of(me) == club and JobSecurity.position(repo, club, 0.0) == "Your own club", "nobody dismisses the owner")
	check(HumanManager.resign(repo, me).is_empty() and repo.manager.owner_of(club).is_empty() and str(repo.world.club(club)["owner_name"]) != "Robin Marsh",
		"who leaves hands the club over")


func _test_retirement(app: Node) -> void:
	section("From player to manager")
	var problem: String = app.call("new_career", "Second career", {"first_name": "Alex", "last_name": "Reed", "nickname": "Reedy", "nation_id": "gb",
		"preferred_role": &"igl" if CareerCatalog.ROLES.has(&"igl") else CareerCatalog.ROLES[0], "difficulty": &"standard", "age": 19})
	check(problem.is_empty(), "a player career starts (%s)" % problem)
	if not problem.is_empty():
		return
	app.call("open_career_hub")
	await wait_frames(3)
	var session := app.get("career") as CareerSession
	var repo := session.repo
	var player := session.human_player_id
	_check_pages(tree.current_scene, PLAYER_ONLY, MANAGER_ONLY, "player")
	check(CareerRoad.current(CareerRoad.steps(session)) == 0, "a player starts by being noticed")
	repo.add_player_money(player, 40000, 0, "bonus", "Test")
	repo.set_reputation(player, 50, 0)
	check(CareerFixtures.schedule(repo, player, repo.map_pool()[0]).is_empty() and not str(app.call("become_manager")).is_empty(), "a booked match is played first")
	var dice := RandomNumberGenerator.new()
	dice.seed = 6
	check(bool(CareerMatchSimulator.simulate_pending(repo, player, dice)["ok"]), "it is played")
	problem = app.call("become_manager")
	check(problem.is_empty(), "the player stops (%s)" % problem)
	await wait_frames(3)
	var me := session.human_manager_id
	var person := session.manager()
	check(session.is_manager() and str(person.get("player_id", "")) == player and str(person["last_name"]) == "Reed", "and is a manager, the same person")
	check(repo.get_player(player).status == "retired" and repo.human_players().is_empty() and repo.player_balance(player) >= 40000, "their playing days stay on record")
	check(int(person["reputation"]) >= 30, "part of their name goes with them (%d)" % int(person["reputation"]))
	_check_pages(tree.current_scene, MANAGER_ONLY, PLAYER_ONLY, "manager")
	var listed := (app.get("career_saves") as CareerSaves).list_saves().filter(func(save: Dictionary) -> bool: return str(save["name"]) == "Second career")
	check(listed.size() == 1 and str(listed[0]["career"]) == "manager" and str(listed[0]["human"]) == "Manager Alex Reed", "the save is a manager career now")
	var save_id := session.save_id
	app.call("close_career")
	check(str(app.call("load_career", save_id)).is_empty() and (app.get("career") as CareerSession).human_manager_id == me, "it opens as one")
	session = app.get("career") as CareerSession
	repo = session.repo
	var backing := OwnClub.backing(int(person["reputation"]))
	var saved := repo.player_balance(player)
	var answer := str(await session.act(&"start_club", ["Reed Racing", "na", "aa3311"]))
	var club := session.club_id()
	check(answer.is_empty() and repo.organisation_balance(club) == backing + saved and repo.player_balance(player) == 0, "they can put their savings into a club (%s)" % answer)
	var day := repo.current_day()
	check(CareerCalendar.advance_to(repo, day + 30, dice), "and the world goes on")
	app.call("open_career_hub")
	await wait_frames(3)
	for page: StringName in [&"home", &"manager_career", &"my_team", &"team_week", &"transfers", &"squad", &"inbox"]:
		check(bool(tree.current_scene.call("show_page", page)), "%s opens" % page)


func _check_pages(hub: Node, own: Array[StringName], others: Array[StringName], kind: String) -> void:
	check(own.all(func(id: StringName) -> bool: return not (hub.call("_find_page", id) as Dictionary).is_empty()), "a %s has their own pages" % kind)
	check(others.all(func(id: StringName) -> bool: return (hub.call("_find_page", id) as Dictionary).is_empty()), "and none of the other career's")


func _clean(folder: String) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for child: String in dir.get_directories():
		_clean(folder.path_join(child))
	DirAccess.remove_absolute(folder)
