extends TestSuite
## Managers who decide: how a team plays, who starts and who is signed, by the character of the person
## in charge; and what happens to those whose results disappoint.

const TEST_ROOT: String = "user://tests/management"
const PROFILE: Dictionary = {"first_name": "Ines", "last_name": "Holt", "nickname": "Tallow",
	"nation_id": "pt", "preferred_role": &"support", "difficulty": &"standard", "age": 19}


func suite_name() -> String:
	return "Managers who decide"


func run() -> void:
	_clean(ProjectSettings.globalize_path(TEST_ROOT))
	_test_style()
	_test_matches()
	_test_judgement()
	_test_security()
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	await _test_world(app)
	app.call("close_career")
	app.set("career_saves", original)
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _squad(skills: Dictionary, traits: Dictionary) -> Array[Dictionary]:
	var players: Array[Dictionary] = []
	for i: int in 5:
		var all: Dictionary = {}
		for ability: StringName in CareerCatalog.ABILITIES:
			all[ability] = 60
		all.merge(skills, true)
		players.append({"skills": all, "traits": traits})
	return players


func _test_style() -> void:
	section("A way of playing")
	var wild := TeamStyle.nature(_squad({&"reaction": 80, &"movement": 78}, {&"tr_aggressive": 2, &"tr_risk_taker": 1}))
	var drilled := TeamStyle.nature(_squad({&"utility": 80, &"teamwork": 78}, {&"tr_team_player": 1, &"tr_passive": 1}))
	check(wild[TeamStyle.PACE] > 70.0 and drilled[TeamStyle.STRUCTURE] > 65.0 and drilled[TeamStyle.PACE] < 50.0, "squads have a nature of their own")
	var stubborn := {&"tactics": 25, &"pace": 3, &"daring": 4, &"structure": 18}
	var clever := {&"tactics": 90, &"pace": 3, &"daring": 4, &"structure": 18}
	var forced := TeamStyle.choose(stubborn, wild)
	var bent := TeamStyle.choose(clever, wild)
	check(TeamStyle.suits(bent, wild) > TeamStyle.suits(forced, wild) + 0.2, "a good tactician bends an idea to the players; a poor one does not")
	check(TeamStyle.distance(TeamStyle.idea(clever), bent) > 5.0 and TeamStyle.parse({}) == TeamStyle.neutral(), "and gives up part of it for that")
	check(TeamStyle.describe(TeamStyle.neutral()) == "Balanced" and TeamStyle.describe(TeamStyle.idea(stubborn)).begins_with("Slow"), "it can be put into words")


func _team(id: String, style: Dictionary, suits: float = 0.5) -> MatchEngine.SimTeam:
	var team := MatchEngine.SimTeam.new()
	team.id = id
	team.style = style
	team.suits = suits
	for i: int in 5:
		var player := MatchEngine.SimPlayer.new()
		player.id = "%s%d" % [id, i]
		player.name = player.id
		player.role = [&"igl", &"entry", &"support", &"sniper", &"rifler"][i]
		for ability: StringName in CareerCatalog.ABILITIES:
			player.skills[ability] = 62
		team.players.append(player)
	return team


func _test_matches() -> void:
	section("Matches follow it")
	var dice := RandomNumberGenerator.new()
	dice.seed = 8
	var fast := _team("F", {TeamStyle.PACE: 95.0, TeamStyle.DARING: 85.0, TeamStyle.STRUCTURE: 20.0})
	var slow := _team("S", {TeamStyle.PACE: 5.0, TeamStyle.DARING: 15.0, TeamStyle.STRUCTURE: 85.0})
	var engine := MatchEngine.new(dice, 8)
	engine.sim_map = SimMap.for_map(OfficialMaps.DEFAULT_ID)
	engine.prepare_team(fast)
	engine.prepare_team(slow)
	var situation := RoundPlanner.Situation.new()
	var quick := RoundPlanner.new(engine.sim_map, fast, dice)
	var patient := RoundPlanner.new(engine.sim_map, slow, dice)
	var a := quick.attack_weights(situation, 5)
	var b := patient.attack_weights(situation, 5)
	check(a[RoundPlan.RUSH] / a[RoundPlan.DEFAULT] > b[RoundPlan.RUSH] / b[RoundPlan.DEFAULT] * 4.0, "a fast team rushes, a patient one takes its time")
	check(b[RoundPlan.EXECUTE] > a[RoundPlan.EXECUTE], "a rehearsed team runs its set plays")
	check(quick.defence_weights(situation)[RoundPlan.AGGRESSIVE] > patient.defence_weights(situation)[RoundPlan.AGGRESSIVE] and quick.caution() < patient.caution(),
		"a bold one goes looking for the fight")
	for team: MatchEngine.SimTeam in [fast, slow]:
		team.loss_streak = 2
		for player: MatchEngine.SimPlayer in team.players:
			player.money = 1900
	check(SimEconomy.call_buy(fast, "attack", false, 6000.0) == &"force" and SimEconomy.call_buy(slow, "attack", false, 6000.0) == &"eco", "and spends its last money sooner")
	var before := engine.form_points(fast.players[0], fast, 5, 5, false)
	fast.suits = 1.0
	check(engine.form_points(fast.players[0], fast, 5, 5, false) > before + 1.0, "players do better in a style that suits them")
	var setup := MatchSetup.new()
	setup.home_style = {"pace": 80.0}
	check(TeamStyle.parse(MatchSetup.from_dict(setup.to_dict()).style(0))[TeamStyle.PACE] == 80.0, "a match you play carries it for the bots")


func _test_judgement() -> void:
	section("Judging players")
	var romantic := {&"youth_trust": 19, &"loyalty": 6}
	var veteran := {&"youth_trust": 3, &"loyalty": 18}
	check(ManagerDecisions.view(60.0, 18, {}, romantic) > ManagerDecisions.view(60.0, 18, {}, veteran) + 3.0, "some managers believe in young players")
	check(ManagerDecisions.view(60.0, 25, {"maps": 20, "rating": 1.25}, veteran) > ManagerDecisions.view(60.0, 25, {"maps": 2, "rating": 1.25}, veteran),
		"what a player shows counts once there is enough of it")
	check(ManagerDecisions.takeover_margin(25, 26, veteran) > ManagerDecisions.takeover_margin(25, 26, romantic), "loyal managers stand by their players longer")
	check(ManagerDecisions.bargain(100000, 80.0, 40.0) < 100000 and ManagerDecisions.bargain(100000, 40.0, 80.0) > 100000, "negotiators earn their pay")


func _test_security() -> void:
	section("Keeping the job")
	var trust := JobSecurity.ORDINARY
	for week: int in 5:
		trust = JobSecurity.trust_after(trust, [-0.6, -0.5], 10)
	check(trust < JobSecurity.limit(3) and JobSecurity.limit(18) < JobSecurity.limit(3), "losing matches that should be won costs the job, sooner with an impatient owner (%.0f)" % trust)
	var even := JobSecurity.ORDINARY
	for week: int in 20:
		even = JobSecurity.trust_after(even, [0.5, -0.5], 10)
	check(JobSecurity.warning_ends(0, 2) < JobSecurity.warning_ends(0, 18), "a patient owner gives more time after a warning")
	check(absf(even - JobSecurity.ORDINARY) < 6.0, "doing what was expected keeps it")
	check(JobSecurity.trust_after(50.0, [0.1], 19) < JobSecurity.trust_after(50.0, [0.1], 4), "ambitious owners expect more")
	check(JobSecurity.severance(2000, 20) < JobSecurity.severance(2000, 400) and JobSecurity.severance(2000, 400) == 2000 * JobSecurity.SEVERANCE_MONTHS, "a dismissed manager is paid off")


func _test_world(app: Node) -> void:
	section("In a career")
	var problem: String = app.call("new_career", "Managers", PROFILE)
	check(problem.is_empty(), "a career starts (%s)" % problem)
	if not problem.is_empty():
		return
	var session := app.get("career") as CareerSession
	var repo := session.repo
	var dice := RandomNumberGenerator.new()
	dice.seed = 77
	check(CareerCalendar.advance_to(repo, 1, dice), "the first day passes")
	var approaches := repo.management.approaches()
	check(approaches.size() == repo.organisation_count(), "every team has a way of playing")
	var different: Dictionary[String, bool] = {}
	for org_id: String in approaches:
		different[TeamStyle.describe(TeamStyle.parse(approaches[org_id]))] = true
	check(different.size() >= 8, "and they are not all the same (%d)" % different.size())
	var managers := repo.management.managers()
	var org_id := (repo.organisations()[2]["organisation"] as CareerRecords.OrganisationRecord).id
	var manager := managers[org_id]
	var team := CareerSeriesEngine.sim_team(repo, org_id)
	check(is_equal_approx(float(team.style[TeamStyle.PACE]), float(approaches[org_id]["pace"])), "simulated matches use it")

	var contract := CareerRecords.ContractRecord.new()
	contract.id = "ctr_management"
	contract.player_id = session.human_player_id
	contract.organisation_id = org_id
	contract.role = &"support"
	contract.is_substitute = true
	contract.start_day = 1
	contract.end_day = 900
	check(repo.sign_contract(contract), "the human joins a club")
	check(repo.db.execute("UPDATE team_approach SET trust = 1, since_day = -200 WHERE organisation_id = ?;", [org_id]), "whose owner has had enough")
	var system := float(repo.db.scalar("SELECT AVG(understanding) FROM player_condition WHERE organisation_id = ?;", [org_id], 0.0))
	check(CareerCalendar.advance_to(repo, 14, dice), "two weeks pass")
	# They may have found another club since.
	check(repo.world.staff_contracts(str(manager["id"])).any(func(held: Dictionary) -> bool:
		return str(held["organisation_id"]) == org_id and str(held["status"]) == "terminated"), "the manager is dismissed")
	check(repo.news_about("", org_id, 30).any(func(story: Dictionary) -> bool: return str(story["headline"]).contains("dismiss manager")), "which makes the news")
	check(repo.news_about("", org_id, 30).any(func(story: Dictionary) -> bool: return str(story["headline"]).contains("to turn things around")), "after a warning")
	check(CareerCalendar.advance_to(repo, 62, dice), "the club looks for someone new")
	var successor: Dictionary = repo.management.managers().get(org_id, {})
	check(not successor.is_empty() and str(successor["id"]) != str(manager["id"]), "and finds them")
	var approach := repo.management.approach(org_id)
	# Not their trust: weeks of results have moved it since.
	check(not successor.is_empty() and str(approach["manager_id"]) == str(successor["id"]) and int(approach["since_day"]) > 0
		and int(approach["warned_day"]) == 0, "who starts afresh")
	check(system >= 0.0 and int(repo.db.scalar("SELECT COUNT(*) FROM staff_contract WHERE status = 'active' AND job = 'manager';", [], 0)) >= 36, "few clubs are ever without a manager")

	app.call("open_career_hub")
	await wait_frames(3)
	var hub := tree.current_scene
	hub.call("navigate", &"team", {"org_id": org_id, "tab": "club"})
	await wait_frames(2)
	check(_shows(hub, "How they play") and _shows(hub, TeamStyle.word(TeamStyle.PACE, float(approach["pace"]))) and _shows(hub, "Manager's position"),
		"the club page shows how they play and how safe the manager is")
	hub.call("navigate", &"staff", {"staff_id": str(successor.get("id", ""))})
	await wait_frames(2)
	check(_shows(hub, "Idea of the game"), "and a manager's page their idea of the game")


func _shows(root: Node, text: String) -> bool:
	for node: Node in root.find_children("*", "Label", true, false):
		if (node as Label).text.contains(text):
			return true
	return false


func _clean(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for sub: String in DirAccess.get_directories_at(path):
		_clean(path.path_join(sub))
	for file: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
