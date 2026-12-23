extends TestSuite
## The Manager Career: a human in charge of a club inside the living world, what they decide, what the
## world then leaves alone, and how they lose and find jobs.

const TEST_ROOT: String = "user://tests/manager_career"
const PROFILE: Dictionary = {"career": "manager", "first_name": "Robin", "last_name": "Marsh", "nation_id": "gb",
	"background": "coach", "age": 38}


func suite_name() -> String:
	return "Manager career"


func run() -> void:
	_clean(ProjectSettings.globalize_path(TEST_ROOT))
	_test_rules()
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	await _test_start(app)
	await _test_career(app)
	app.call("close_career")
	app.set("career_saves", original)
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _test_rules() -> void:
	section("Who you are and what you ask for")
	check(HumanManager.validate(PROFILE).is_empty() and HumanManager.validate({}).size() == 4, "a manager needs a name, a nationality and a background")
	check(HumanManager.abilities_of("analyst")[&"analysis"] > HumanManager.abilities_of("player")[&"analysis"], "backgrounds differ in what they know")
	var now := TeamPlanner.Situation.new()
	now.manager = {"professionalism": 10, "ambition": 20}
	now.can_afford_camp = true
	now.next_match_in = 9
	now.orders = {"intensity": "staff", "focus": "balanced", "camp": 0}
	check(TeamPlanner.kind_of(now)[0] != TeamPlanner.BOOTCAMP, "nobody books a bootcamp for a human who did not ask")
	now.orders["camp"] = 1
	check(TeamPlanner.kind_of(now)[0] == TeamPlanner.BOOTCAMP, "and one who asked gets it")
	now.orders = {"intensity": "hard", "focus": "map", "camp": 0}
	var hard := TeamPlanner.plan(now, TeamPlanner.TRAINING)
	now.orders = {"intensity": "normal", "focus": "tactics", "camp": 0}
	var normal := TeamPlanner.plan(now, TeamPlanner.TRAINING)
	var count := func(plan: Array[Dictionary], activity: StringName) -> int:
		return plan.filter(func(session: Dictionary) -> bool: return session["activity"] == activity).size()
	check(hard.size() > normal.size(), "a hard week has more sessions (%d, %d)" % [hard.size(), normal.size()])
	check(count.call(hard, TeamSessions.MAP) > count.call(normal, TeamSessions.MAP) and count.call(normal, TeamSessions.TACTICS) >= count.call(hard, TeamSessions.TACTICS),
		"and works on what was asked")


func _test_start(app: Node) -> void:
	section("Starting out")
	app.call("go_to", &"career_select")
	await wait_frames(3)
	var form := tree.current_scene
	(form.get("kind_option") as OptionButton).select(1)
	form.call("_show_kind")
	(form.get("first_name_edit") as LineEdit).text = "Robin"
	(form.get("last_name_edit") as LineEdit).text = "Marsh"
	(form.get("career_name_edit") as LineEdit).text = "Bench"
	var clubs := form.get("club_option") as OptionButton
	check(clubs.item_count > 30 and not (form.get("role_option") as OptionButton).visible, "the form asks a manager for a club, not a role")
	clubs.select(12)
	var club_text := clubs.get_item_text(12)
	var problem: String = form.call("create_career")
	check(problem.is_empty(), "a manager career starts (%s)" % problem)
	if not problem.is_empty():
		return
	await wait_frames(3)
	var session := app.get("career") as CareerSession
	check(session.warning.is_empty() and (app.get("career_saves") as CareerSaves).backups(session.save_id).size() == 1, "with its first backup")
	check(session.is_manager() and session.human_player_id.is_empty() and session.repo.human_players().is_empty(), "without a human player")
	check(club_text.begins_with(session.repo.get_organisation(session.club_id()).name), "at the chosen club")
	check(str((app.get("career_saves") as CareerSaves).list_saves()[0]["human"]) == "Manager Robin Marsh", "and the save says so")
	var save_id := session.save_id
	app.call("close_career")
	check(str(app.call("load_career", save_id)).is_empty() and (app.get("career") as CareerSession).is_manager(), "it opens again")


func _test_career(app: Node) -> void:
	section("In charge")
	var session := app.get("career") as CareerSession
	if session == null:
		return
	var repo := session.repo
	var me := session.human_manager_id
	var club := session.club_id()
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	check(repo.world.staff_at(club).filter(func(person: Dictionary) -> bool: return str(person["current_job"]) == "manager").size() == 1, "one club, one manager")
	check(repo.organisation_has_human(club), "the world knows whose club it is")
	check(CareerCalendar.advance_to(repo, 1, dice), "the first day passes")
	check(repo.management.approaches().size() == repo.organisation_count(), "every team has a way of playing")

	var style := {TeamStyle.PACE: 90.0, TeamStyle.DARING: 80.0, TeamStyle.STRUCTURE: 15.0}
	var knew := float(repo.db.scalar("SELECT AVG(understanding) FROM player_condition WHERE organisation_id = ?;", [club], 0.0))
	check(HumanManager.set_style(repo, club, style).is_empty(), "the manager changes how the team plays")
	check(float(repo.db.scalar("SELECT AVG(understanding) FROM player_condition WHERE organisation_id = ?;", [club], 0.0)) < knew, "which the players have to learn")
	check(is_equal_approx(float(CareerSeriesEngine.sim_team(repo, club).style[TeamStyle.PACE]), 90.0), "and matches use it")

	var starters: Array[String] = []
	var bench: Array[String] = []
	for member: Dictionary in repo.roster(club):
		(bench if (member["contract"] as CareerRecords.ContractRecord).is_substitute else starters).append((member["player"] as CareerRecords.PlayerRecord).id)
	if bench.is_empty():
		var extra := str(repo.free_agent_pool()[0]["id"])
		var contract := CareerRecords.ContractRecord.new()
		contract.id = "ctr_bench"
		contract.player_id = extra
		contract.organisation_id = club
		contract.role = &"rifler"
		contract.is_substitute = true
		contract.start_day = 1
		contract.end_day = 900
		check(repo.sign_contract(contract), "a substitute joins")
		bench.append(extra)
	var role := repo.active_contract(starters[0]).role
	check(HumanManager.swap(repo, club, starters[0], bench[0]).is_empty(), "a substitute comes in")
	check(repo.active_contract(starters[0]).is_substitute and repo.active_contract(bench[0]).role == role, "in the same role")
	check(repo.lineup(club).any(func(member: Dictionary) -> bool: return str(member["player_id"]) == bench[0]), "and plays")
	check(not HumanManager.swap(repo, club, starters[0], bench[0]).is_empty(), "two substitutes cannot swap")
	var other := repo.active_contract(starters[1]).role
	check(HumanManager.set_role(repo, club, bench[0], other).is_empty() and repo.active_contract(bench[0]).role == other
		and repo.active_contract(starters[1]).role == role, "roles change hands")

	check(repo.end_contract(repo.active_contract(starters[2]).id, "terminated", 1) and repo.lineup(club).size() == 5, "a gap in the five is filled from the bench")
	check(HumanManager.promote(repo, club, starters[0]).is_empty() and not repo.active_contract(starters[0]).is_substitute, "until the manager fills it")
	check(not HumanManager.promote(repo, club, bench[0]).is_empty(), "but no sixth starter")

	check(HumanManager.set_orders(repo, club, "hard", "tactics", false).is_empty(), "orders are given")
	check(CareerCalendar.advance_to(repo, 7, dice), "a week passes")
	check(str(repo.team.week(club, 7).get("reason", "")).contains("as you asked"), "the staff plan as they were told")
	var scrims := repo.team.sessions(club, 7, 13).filter(func(found: Dictionary) -> bool: return str(found["activity"]) == "scrim")
	var changed := false
	for day: int in range(7, 14):
		if repo.manager.series_on(club, day).is_empty():
			changed = HumanManager.set_session(repo, club, day, 0, TeamSessions.RECOVERY).is_empty()
			check(changed and str(repo.team.session(club, day, 0)["activity"]) == "recovery", "a session can be changed")
			check(HumanManager.set_session(repo, club, day, 0, &"").is_empty() and repo.team.session(club, day, 0).is_empty(), "or dropped")
			break
	for scrim: Dictionary in scrims:
		if not repo.team.session(club, int(scrim["day"]), int(scrim["slot"])).is_empty():
			check(HumanManager.set_session(repo, club, int(scrim["day"]), int(scrim["slot"]), TeamSessions.TACTICS).is_empty()
				and str(repo.team.session(str(scrim["partner_id"]), int(scrim["day"]), int(scrim["slot"]))["activity"]) == "map", "the partner of a cancelled scrim works alone")
			break
	check(not HumanManager.set_session(repo, club, 3, 0, TeamSessions.TACTICS).is_empty(), "the past cannot be changed")

	section("The world keeps its hands off")
	var picked: Array[String] = []
	for member: Dictionary in repo.lineup(club):
		picked.append(str(member["player_id"]))
	var run := CalendarRun.continue_run(repo, "", dice)
	run.run_all()
	check(bool(run.outcome["ok"]), "Continue works without a player (%s)" % run.outcome["reason"])
	var match_day := false
	for attempt: int in 40:
		run = CalendarRun.continue_run(repo, "", dice)
		run.run_all()
		if not repo.manager.last_series(club, 1).is_empty():
			match_day = true
			break
	check(match_day and (str(run.outcome["reason"]).begins_with("Won") or str(run.outcome["reason"]).begins_with("Lost")), "and stops at the team's matches (%s)" % run.outcome["reason"])
	check(repo.sim_maps(int(repo.manager.last_series(club, 1)[0]["id"])).size() > 0, "which can be watched round by round")
	check(CareerCalendar.advance_to(repo, maxi(repo.current_day(), 70), dice), "two months pass")
	check(is_equal_approx(float(repo.management.approach(club)["pace"]), 90.0) or session.club_id() != club, "the style is still the manager's")
	if session.club_id() == club:
		var kept := picked.filter(func(id: String) -> bool:
			var contract := repo.active_contract(id)
			return contract == null or contract.organisation_id != club or not contract.is_substitute)
		check(kept.size() == picked.size(), "nobody else changed the five")

	section("Losing a job and finding one")
	if session.club_id() == club:
		check(repo.db.execute("UPDATE team_approach SET trust = 1, since_day = -200 WHERE organisation_id = ?;", [club]), "an owner has had enough")
		check(repo.add_organisation_money(club, 500000, repo.current_day(), "income", "Test"), "and can afford it")
		check(CareerCalendar.advance_to(repo, repo.current_day() + 8, dice), "a week later")
	check(session.club_id().is_empty() and repo.world.staff_contracts(me)[0]["status"] == "terminated", "the manager is out")
	await _pages(app, "without a club")
	var offered := false
	for month: int in 14:
		for free: Dictionary in repo.manager.vacancies():
			HumanManager.apply(repo, me, str(free["id"]))
		CareerCalendar.advance_to(repo, repo.current_day() + 7, dice)
		if not repo.manager.offers(me).is_empty():
			offered = true
			break
	if not offered:
		var vacancy := repo.get_organisation((repo.organisations()[-1]["organisation"] as CareerRecords.OrganisationRecord).id)
		check(HumanManager.offer_job(repo, repo.world.staff_member(me), vacancy, 200, repo.current_day() + 400, repo.current_day(), dice), "a club asks")
	var offers := repo.manager.offers(me)
	check(offers.size() > 0, "an offer comes (%s)" % ("by applying" if offered else "made for the test"))
	if offers.is_empty():
		return
	var next_club := str(offers[0]["organisation_id"])
	check(HumanManager.answer(repo, str(offers[0]["id"]), true).is_empty() and session.club_id() == next_club, "and is taken")
	check(not HumanManager.answer(repo, str(offers[0]["id"]), true).is_empty(), "an offer is answered once")
	check(float(repo.management.approach(next_club)["trust"]) == ManagerDecisions.FRESH_TRUST, "with a fresh start")
	await _pages(app, "with a club")
	check(repo.db.execute("UPDATE staff_contract SET end_day = ? WHERE staff_id = ? AND status = 'active';", [repo.current_day() + 45, me]), "a contract runs out")
	check(HumanManager.monthly(repo, repo.current_day(), dice) and str(repo.manager.offers(me)[0]["kind"]) == "renewal", "the club offers a new one in time")
	check(HumanManager.answer(repo, str(repo.manager.offers(me)[0]["id"]), true).is_empty() and int(session.manager()["end_day"]) > repo.current_day() + 100, "which is signed")
	check(HumanManager.resign(repo, me).is_empty() and session.club_id().is_empty(), "a manager may also walk away")


func _pages(app: Node, when: String) -> void:
	app.call("open_career_hub")
	await wait_frames(3)
	var hub := tree.current_scene
	var broken: PackedStringArray = []
	for page: StringName in [&"home", &"inbox", &"calendar", &"manager_career", &"squad", &"team_week", &"my_team", &"competitions", &"players", &"staff"]:
		if not bool(hub.call("show_page", page)) or (hub.get("current_page") as Control).get_child_count() == 0:
			broken.append(String(page))
		await wait_frames(1)
	var repo := (app.get("career") as CareerSession).repo
	hub.call("navigate", &"player", {"player_id": str(repo.free_agent_pool()[0]["id"])})
	await wait_frames(1)
	check(broken.is_empty() and hub.get("current_page_id") == &"player", "every page opens %s (%s)" % [when, ", ".join(broken)])


func _clean(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for sub: String in dir.get_directories():
		_clean(path.path_join(sub))
		dir.remove(sub)
