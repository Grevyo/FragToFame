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
	form.call("choose_kind", "manager")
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
	var looking := (app.get("career_saves") as CareerSaves).create_career("Looking", PROFILE)
	check(looking.error.is_empty() and looking.club_id().is_empty(), "a career can start without a club (%s)" % looking.error)
	if looking.error.is_empty():
		var free := looking.repo.manager.vacancies()
		var told := looking.repo.news_on(looking.repo.current_day(), WorldSimulation.HEADLINE).filter(func(story: Dictionary) -> bool: return str(story["human_id"]) == looking.human_manager_id)
		check(free.size() > 0 and free.size() <= HumanManager.FIRST_JOBS and told.size() == free.size(), "with a few free jobs to ask for, and word of each (%d, %d)" % [free.size(), told.size()])
		looking.repo.close()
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

	# An unhappy substitute knocks on the door.
	var unhappy := starters[0]
	repo.db.execute("UPDATE person SET happiness = -20, wants_move = 0, mood_reason = 'wants more playing time' WHERE player_id = ?;", [unhappy])
	check(PlayerTalks.waiting(repo, me).is_empty(), "nobody is waiting to talk")
	var talk_id := repo.talks.open(unhappy, club, me, repo.current_day(), repo.current_day() + PlayerTalks.ANSWER_DAYS, PlayerTalks.TOPIC_PLACE)
	var talk := PlayerTalks.waiting(repo, me)
	check((talk["options"] as Dictionary).has(PlayerTalks.PLACE) and not (talk["options"] as Dictionary).has(PlayerTalks.LET_GO), "a substitute can be promised a place")
	check(str(await session.act(&"talk", [talk_id, PlayerTalks.RAISE])) != "", "only what is on the table can be answered")
	check(str(await session.act(&"talk", [talk_id, PlayerTalks.PLACE])).is_empty() and repo.market.promises().has(unhappy)
		and PlayerTalks.waiting(repo, me).is_empty(), "the manager promises a place and will be held to it")
	check(int(repo.person(unhappy)["happiness"]) > -20, "which helps")
	repo.market.drop_promise(unhappy)
	talk_id = repo.talks.open(unhappy, club, me, repo.current_day(), repo.current_day() + PlayerTalks.ANSWER_DAYS, PlayerTalks.TOPIC_LEVEL)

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

	_test_deals(repo, club, dice)
	await _pages(app, "in the middle of talks")

	section("The world keeps its hands off")
	var picked: Array[String] = []
	for member: Dictionary in repo.lineup(club):
		picked.append(str(member["player_id"]))
	var run := CalendarRun.continue_run(repo, "", dice)
	run.run_all()
	check(bool(run.outcome["ok"]), "Continue works without a player (%s)" % run.outcome["reason"])
	# Other news may stop the calendar in between.
	var match_day := false
	for attempt: int in 40:
		run = CalendarRun.continue_run(repo, "", dice)
		run.run_all()
		if str(run.outcome["reason"]).begins_with("Won") or str(run.outcome["reason"]).begins_with("Lost"):
			match_day = not repo.manager.last_series(club, 1).is_empty()
			break
	check(match_day, "and stops at the team's matches (%s)" % run.outcome["reason"])
	check(repo.sim_maps(int(repo.manager.last_series(club, 1)[0]["id"])).size() > 0, "which can be watched round by round")
	# A run of bad luck may not cost the job here: the match day tests need the club.
	while repo.current_day() < 70:
		if not repo.management.set_trust(club, 90.0) or not CareerCalendar.advance_to(repo, mini(repo.current_day() + 7, 70), dice):
			break
	check(repo.current_day() >= 70 and session.club_id() == club, "two months pass")
	check(is_equal_approx(float(repo.management.approach(club)["pace"]), 90.0), "the style is still the manager's")
	check(HumanManager.weekly(repo, repo.current_day()) and repo.news_on(repo.current_day(), WorldSimulation.HEADLINE).all(func(story: Dictionary) -> bool: return not str(story["headline"]).contains("need five")), "a manager with a five is not told to find one")
	if session.club_id() == club:
		var kept := picked.filter(func(id: String) -> bool:
			var contract := repo.active_contract(id)
			return contract == null or contract.organisation_id != club or not contract.is_substitute)
		check(kept.size() == picked.size(), "nobody else changed the five")

	if session.club_id() == club:
		await _test_match_day(app, repo, club, dice)

	section("Losing a job and finding one")
	if session.club_id() == club:
		check(repo.db.execute("UPDATE team_approach SET trust = 1, since_day = -200 WHERE organisation_id = ?;", [club]), "an owner has had enough")
		check(repo.add_organisation_money(club, 500000, repo.current_day(), "income", "Test"), "and can afford it")
		check(CareerCalendar.advance_to(repo, repo.current_day() + 15, dice), "a warning and two weeks later")
	check(session.club_id().is_empty() and repo.world.staff_contracts(me)[0]["status"] == "terminated", "the manager is out")
	await _pages(app, "without a club")
	var free_club := (repo.organisations()[-1]["organisation"] as CareerRecords.OrganisationRecord).id
	repo.db.execute("UPDATE staff_contract SET status = 'terminated', end_day = ? WHERE organisation_id = ? AND job = 'manager' AND status = 'active';", [repo.current_day(), free_club])
	repo.set_organisation_reputation(free_club, int(repo.world.staff_member(me)["reputation"]), repo.current_day())
	var heard := func() -> int: return repo.news_on(repo.current_day(), WorldSimulation.HEADLINE).filter(func(story: Dictionary) -> bool: return str(story["organisation_id"]) == free_club and str(story["human_id"]) == me).size()
	check(HumanManager.weekly(repo, repo.current_day()) and heard.call() == 1 and HumanManager.weekly(repo, repo.current_day()) and heard.call() == 1, "somebody without a club hears of a free job, once (%d)" % heard.call())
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
	await _test_friends_on_screen(app, repo, next_club)
	check(repo.db.execute("UPDATE staff_contract SET end_day = ? WHERE staff_id = ? AND status = 'active';", [repo.current_day() + 45, me]), "a contract runs out")
	check(HumanManager.monthly(repo, repo.current_day(), dice) and str(repo.manager.offers(me)[0]["kind"]) == "renewal", "the club offers a new one in time")
	check(HumanManager.answer(repo, str(repo.manager.offers(me)[0]["id"]), true).is_empty() and int(session.manager()["end_day"]) > repo.current_day() + 100, "which is signed")
	check(HumanManager.resign(repo, me).is_empty() and session.club_id().is_empty(), "a manager may also walk away")


## A match led by the manager, then one walked out on.
func _test_match_day(app: Node, repo: CareerRepository, club: String, dice: RandomNumberGenerator) -> void:
	section("Match day")
	var hot := {"professionalism": 6, "ambition": 6, "temperament": 2, "ego": 10}
	var keen := {"professionalism": 18, "ambition": 18, "temperament": 14, "ego": 8}
	check(TeamTalk.reaction(TeamTalk.DEMAND, keen, -0.8, 0.0) > 0.5 and TeamTalk.reaction(TeamTalk.DEMAND, hot, -0.2, 0.6) < -0.5, "demands wake up some and upset others")
	check(TeamTalk.reaction(TeamTalk.CALM, hot, -0.5, 0.8) > 0.5 and TeamTalk.reaction(TeamTalk.CALM, keen, 0.9, 0.0) < 0.0, "calm words help who is rattled")
	check(TeamTalk.points(0.5, 90.0, 0) > TeamTalk.points(0.5, 20.0, 0) and TeamTalk.points(0.5, 90.0, 1) < TeamTalk.points(0.5, 90.0, 0), "a good speaker gets more across, and less each time")

	if not _to_match_day(repo, club, dice):
		check(false, "a match comes")
		return
	var live := LiveMatch.today(repo, repo.manager.human_id(), dice)
	check(live != null and live.own_team().id == club and live.own_team().players.size() == 5, "the manager goes to the match")
	var first := live.run.maps[0]
	_test_opponent_report(repo, club, live.rival().id)
	check(HumanManager.set_map_plan(repo, club, first, {TeamStyle.PACE: 5.0, TeamStyle.DARING: 10.0, TeamStyle.STRUCTURE: 95.0}).is_empty(), "with a plan for the first map")
	live.start_map()
	check(is_equal_approx(float(live.own_team().style[TeamStyle.PACE]), 5.0), "which the team follows")
	check(not live.change_style(TeamStyle.neutral()).is_empty() and live.talk(TeamTalk.CALM).is_empty(), "nothing is said while they play")
	live.play_round()
	check(live.call_timeout() and live.stage == LiveMatch.Stage.BREAK and live.timeouts[club] == LiveMatch.TIMEOUTS - 1, "a time-out")
	var drilled := live.own_team().drilled
	check(live.change_style({TeamStyle.PACE: 95.0, TeamStyle.DARING: 90.0, TeamStyle.STRUCTURE: 5.0}).is_empty() and live.own_team().drilled < drilled, "a new way of playing, less rehearsed")
	check(live.talk(TeamTalk.PRAISE).size() == 5 and live.talk(TeamTalk.PRAISE).is_empty(), "one talk a break")
	live.resume()
	var half := false
	while live.stage != LiveMatch.Stage.OVER:
		match live.stage:
			LiveMatch.Stage.BEFORE_MAP:
				live.start_map()
			LiveMatch.Stage.BREAK:
				half = half or live.break_name == "Half-time"
				live.talk(TeamTalk.DEMAND)
				live.resume()
			_:
				live.play_round()
	check(half, "half-time comes")
	check(not live.timeline().is_empty() and repo.sim_maps(int(live.run.fixture["id"])).is_empty(), "nothing is written before the end")
	check(live.save() and live.save(), "the match is saved, once")
	var id := int(live.run.fixture["id"])
	var kept := repo.manager.last_series(club, 1)[0]
	check(int(kept["id"]) == id and Vector2i(int(kept["home_maps"]), int(kept["away_maps"])) == live.run.score and repo.sim_maps(id).size() == live.run.finished.size(), "with every map")
	check(LiveMatch.today(repo, repo.manager.human_id(), dice) == null, "and cannot be played again")
	check(HumanManager.set_map_plan(repo, club, first, {}).is_empty() and repo.manager.map_plan(club, first).is_empty(), "a plan is dropped")
	var run := CalendarRun.continue_run(repo, "", dice)
	run.run_all()
	check(not str(run.outcome["reason"]).contains("%d-%d" % [live.maps_won().x, live.maps_won().y]) or int(repo.manager.last_series(club, 1)[0]["id"]) != id, "and is no news the next morning")

	if not _to_match_day(repo, club, dice):
		return
	app.call("open_career_hub")
	await wait_frames(3)
	var hub := tree.current_scene
	hub.call("navigate", &"match_day", {})
	await wait_frames(2)
	var page := hub.get("current_page") as CareerMatchDayPage
	var series := int(page.live.run.fixture["id"])
	hub.call("navigate", &"home", {})
	await wait_frames(1)
	check(repo.sim_maps(series).is_empty(), "looking in does not start the match")
	hub.call("navigate", &"match_day", {})
	await wait_frames(1)
	page = hub.get("current_page") as CareerMatchDayPage
	page.start_map()
	page.step()
	page.skip()
	check(page.live.stage == LiveMatch.Stage.BREAK, "the page plays to half-time")
	page.speak(TeamTalk.CALM)
	await wait_frames(1)
	await _test_watching(page, club)
	hub.call("navigate", &"squad", {"map": first})
	await wait_frames(1)
	check(repo.sim_maps(series).size() > 0 and not repo.manager.next_series(club, repo.current_day()).get("id", 0) == series, "walking out leaves the rest to the staff")


## The second half in 3D, a time-out from there, and back to the bench.
func _test_watching(page: CareerMatchDayPage, club: String) -> void:
	page.watch()
	check(not page._watching, "nothing to watch in the break")
	page._wish(["resume"])
	var rounds := page.live.run.engine.rounds_log.size()
	page.watch()
	for frame: int in 600:
		await wait_frames(1)
		if page._viewer.is_playing():
			break
	check(page._viewer.is_playing() and page.live.run.engine.rounds_log.size() == rounds + 1, "the next round is played and shown in 3D")
	await wait_frames(5)
	check(page.live.run.engine.rounds_log.size() == rounds + 1, "and the match waits for it to be seen")
	var left: int = page.live.timeouts[club]
	if page.live.stage != LiveMatch.Stage.PLAYING:
		# An 8-0 half: that round was the map's last.
		page._viewer.hud.pressed.emit(&"skip")
		await wait_frames(2)
		check(not page._viewer.visible, "the end of the map leads back to the bench")
		return
	page._viewer.hud.pressed.emit(&"timeout")
	page._viewer.hud.pressed.emit(&"skip")
	await wait_frames(2)
	check(page.live.stage == LiveMatch.Stage.BREAK and page.live.timeouts[club] == left - 1 and not page._viewer.visible, "a time-out leads back to the bench")
	page._wish(["resume"])
	for frame: int in 300:
		await wait_frames(1)
		if page._viewer.is_playing():
			break
	check(page._viewer.visible, "and play goes on in 3D")
	page._viewer.hud.pressed.emit(&"close")
	check(not page._watching and not page._viewer.visible, "until the manager closes it")


## Runs the calendar to the morning of the club's next match.
func _test_opponent_report(repo: CareerRepository, club: String, rival: String) -> void:
	var day := repo.current_day()
	check(repo.db.execute("DELETE FROM team_session WHERE organisation_id = ? AND partner_id = ?;", [club, rival]), "nobody has studied the opponent")
	var report := OpponentReport.read(repo, club, rival, day)
	var maps: Array = report["maps"]
	check(not maps.is_empty() and maps.all(func(entry: Dictionary) -> bool: return int(entry["won"]) >= 0 and int(entry["won"]) <= int(entry["played"])), "their maps are on record")
	var style: Dictionary = report["style"]
	check(float(report["studied"]) == 0.0 and style.is_empty(), "how they play is not known without studying them")
	check(repo.db.execute("INSERT OR REPLACE INTO team_session (organisation_id, day, slot, activity, partner_id, quality) VALUES (?, ?, 0, 'review', ?, 0.8);", [club, day - 1, rival]), "a study session")
	style = OpponentReport.read(repo, club, rival, day)["style"]
	check(TeamStyle.distance(style, TeamStyle.parse(repo.management.approach(rival))) == 0.0, "shows how they play")


func _to_match_day(repo: CareerRepository, club: String, dice: RandomNumberGenerator) -> bool:
	for attempt: int in 6:
		var next := repo.manager.next_series(club, repo.current_day())
		if not repo.management.set_trust(club, 90.0):
			return false
		if not next.is_empty():
			return CareerCalendar.advance_to(repo, int(next["scheduled_day"]), dice) and repo.manager.club_of(repo.manager.human_id()) == club
		CareerCalendar.advance_to(repo, repo.current_day() + 7, dice)
	return false


## Signing, selling, renewing and hiring by hand.
func _test_deals(repo: CareerRepository, club: String, dice: RandomNumberGenerator) -> void:
	section("Transfers and contracts")
	var day := repo.current_day()
	check(repo.add_organisation_money(club, 3000000, day, "income", "Test") and repo.board.set_plan(club, 10, 400000, 2000000, day), "the owner is generous")
	while repo.roster(club).size() > 5:
		var spare := (repo.roster(club)[-1]["player"] as CareerRecords.PlayerRecord).id
		var before := repo.organisation_balance(club)
		check(ManagerDeals.release(repo, club, spare).is_empty() and repo.active_contract(spare) == null and repo.organisation_balance(club) <= before, "a player is released and paid off")

	var free := ""
	for found: Dictionary in repo.free_agent_pool():
		if ManagerDeals.interest(repo, str(found["id"]), club) >= 0.0:
			free = str(found["id"])
			break
	check(ManagerDeals.bid(repo, club, free, 0).is_empty(), "talks with a free agent open at once")
	check(not ManagerDeals.bid(repo, club, free, 0).is_empty(), "but only once")
	var deal := repo.deals.open_for(club, free)
	var wanted := ManagerDeals.demand(repo, free, club)
	check(ManagerDeals.demand(repo, free, club, SquadPromises.STARTING) <= wanted, "a promise is worth something")
	var answer := ManagerDeals.offer_terms(repo, str(deal["id"]), 50, 2, "")
	check(bool(answer["ok"]) and not bool(answer["signed"]), "a poor offer is turned down (%s)" % answer["message"])
	answer = ManagerDeals.offer_terms(repo, str(deal["id"]), wanted, 2, SquadPromises.CHANCES)
	var contract := repo.active_contract(free)
	check(bool(answer["signed"]) and contract != null and contract.organisation_id == club and contract.monthly_salary == wanted, "what they asked for is accepted")
	check(repo.market.promises().has(free), "and the promise stands")
	check(repo.deals.open(club).is_empty() and repo.deals.finished(club, 5).any(func(row: Dictionary) -> bool: return str(row["player_id"]) == free and str(row["stage"]) == "done"), "the talks are over")

	var target := ""
	for found: Dictionary in repo.transfer_pool(day - WorldMarket.SETTLE_DAYS):
		if str(found["organisation_id"]) != club and ManagerDeals.interest(repo, str(found["player_id"]), club) > 0.0:
			target = str(found["player_id"])
			break
	check(not target.is_empty(), "someone at another club would come")
	if not target.is_empty():
		var seller := repo.active_contract(target).organisation_id
		check(repo.board.set_plan(club, 10, 400000, 0, day) and not ManagerDeals.bid(repo, club, target, 5000).is_empty(), "no bid beyond the owner's budget")
		check(repo.board.set_plan(club, 10, 400000, 2000000, day), "which grows again")
		var price := ManagerDeals.asking_price(repo, target, club)
		check(ManagerDeals.bid(repo, club, target, roundi(price * 0.8)).is_empty(), "a bid is made")
		var asked := repo.deals.open_for(club, target)
		check(str(asked["stage"]) == "bid" and ManagerDeals.daily(repo, day + 4, dice), "and thought about")
		asked = repo.deals.open_for(club, target)
		check(str(asked.get("stage", "")) == "counter" and int(asked["fee"]) == price, "their club names its price")
		check(ManagerDeals.meet_price(repo, str(asked["id"])).is_empty(), "which is met")
		var funds := repo.organisation_balance(seller)
		answer = ManagerDeals.offer_terms(repo, str(asked["id"]), ManagerDeals.demand(repo, target, club), 3, "")
		check(bool(answer["signed"]) and repo.active_contract(target).organisation_id == club and repo.organisation_balance(seller) == funds + price, "the player signs and the fee is paid (%s)" % answer["message"])

	section("An owner who is careful with money")
	check(repo.board.set_plan(club, 10, 0, 2000000, day), "no more wages allowed")
	while repo.roster(club).size() > ManagerDeals.NEEDED_SQUAD:
		check(ManagerDeals.release(repo, club, (repo.roster(club)[-1]["player"] as CareerRecords.PlayerRecord).id).is_empty(), "a full squad makes room")
	for found: Dictionary in repo.free_agent_pool():
		if ManagerDeals.interest(repo, str(found["id"]), club) >= 0.0:
			free = str(found["id"])
			break
	check(ManagerDeals.bid(repo, club, free, 0).is_empty(), "talks with one more free agent")
	deal = repo.deals.open_for(club, free)
	check(repo.roster(club).size() >= ManagerDeals.NEEDED_SQUAD and not bool(ManagerDeals.offer_terms(repo, str(deal["id"]), 5000, 1, "")["ok"]), "no money for a luxury")
	var spare_id := (repo.roster(club)[-1]["player"] as CareerRecords.PlayerRecord).id
	while repo.roster(club).size() >= ManagerDeals.NEEDED_SQUAD:
		check(ManagerDeals.release(repo, club, spare_id).is_empty(), "someone leaves")
		spare_id = (repo.roster(club)[-1]["player"] as CareerRecords.PlayerRecord).id
	check(bool(ManagerDeals.offer_terms(repo, str(deal["id"]), ManagerDeals.demand(repo, free, club), 1, "")["signed"]), "but a team has to be fielded")
	check(repo.board.set_plan(club, 10, 400000, 2000000, day), "and better days return")

	section("Our own players")
	var own := (repo.roster(club)[0]["player"] as CareerRecords.PlayerRecord).id
	check(repo.db.execute("UPDATE contract SET end_day = ? WHERE player_id = ? AND status = 'active';", [day + 60, own]) and ManagerDeals.monthly(repo, day), "a contract runs down, with a warning")
	check(repo.set_person_mood(own, 20, false, "test", day) and ManagerDeals.open_renewal(repo, club, own).is_empty(), "a new one is talked about")
	answer = ManagerDeals.offer_terms(repo, str(repo.deals.open_for(club, own)["id"]), ManagerDeals.demand(repo, own, club), 2, "")
	check(bool(answer["signed"]) and repo.active_contract(own).end_day == day + 2 * GameDate.DAYS_PER_YEAR, "and signed")
	var buyer: CareerRecords.OrganisationRecord = null
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if org.id != club and org.tier == 1:
			buyer = org
			break
	check(repo.add_organisation_money(buyer.id, 2000000, day, "income", "Test") and repo.board.set_plan(buyer.id, 5, 400000, 1500000, day)
		and repo.set_person_mood(own, 0, true, "test", day), "a rich club likes an unsettled player")
	var row := {"player_id": own, "nickname": repo.get_player(own).nickname}
	check(ManagerDeals.receive_bid(repo, club, buyer, row, 100000, day, dice), "and bids")
	var bid := repo.deals.open_for(club, own)
	check(str(bid["stage"]) == "offered" and repo.active_contract(own).organisation_id == club, "nothing happens without the manager")
	# Someone this unhappy goes to whoever will have them.
	repo.db.execute("UPDATE person SET happiness = -50, wants_move = 1, loyalty = 1 WHERE player_id = ?;", [own])
	repo.db.execute("DELETE FROM memory WHERE player_id = ?;", [own])
	repo.db.execute("DELETE FROM relationship WHERE ? IN (a_id, b_id);", [own])
	answer = ManagerDeals.ask_more(repo, str(bid["id"]), 105000)
	check(bool(answer["signed"]) and repo.active_contract(own).organisation_id == buyer.id, "who gets a little more and sells (%s)" % answer["message"])

	section("Staff and scouts")
	var helper := ""
	for person: Dictionary in repo.world.active_staff():
		if person["contract_id"] == null and int(person["reputation"]) <= repo.organisation_reputation(club):
			helper = str(person["id"])
			break
	for person: Dictionary in repo.world.staff_at(club):
		if str(person["current_job"]) == "scout":
			check(HumanManager.dismiss(repo, club, str(person["id"])).is_empty(), "a scout is let go")
	check(HumanManager.hire(repo, club, helper, &"scout").is_empty() and str(repo.world.staff_member(helper)["organisation_id"]) == club, "another is hired")
	check(not HumanManager.hire(repo, club, helper, &"analyst").is_empty(), "who cannot do two jobs")
	var far := str(repo.transfer_pool(day)[-1]["player_id"])
	check(repo.deals.watch(club, far, day) and ClubKnowledge.weekly(repo, day - GameDate.weekday(day) + 7, dice), "the staff are sent to watch someone")
	check((repo.market.reports().get(club, {}) as Dictionary).has(far), "and report back")
	var last := (repo.roster(club)[0]["player"] as CareerRecords.PlayerRecord).id
	check(repo.db.execute("UPDATE contract SET end_day = ? WHERE player_id = ? AND status = 'active';", [day + 100, last]) and ManagerDeals.open_renewal(repo, club, last).is_empty(), "more talks are open")


## What a manager sees of a friend's bid, and of talks with a friend who plays.
func _test_friends_on_screen(app: Node, repo: CareerRepository, club: String) -> void:
	var day := repo.current_day()
	var errors: Array[String] = []
	var other := ""
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if org.id != club and other.is_empty():
			other = org.id
	var boss := HumanManager.create(repo, PROFILE.merged({"first_name": "Bo", "organisation_id": other}, true), repo.manager.next_slot(), errors)
	var friend := HumanCareer.create(repo, {"first_name": "Lou", "last_name": "Fay", "nickname": "loufay", "nation_id": "gb", "age": 20,
		"preferred_role": "support", "difficulty": "standard"}, repo.next_player_slot(), errors)
	check(not boss.is_empty() and not friend.is_empty(), "friends join as a manager and as a player (%s)" % ", ".join(errors))
	var ours := (repo.roster(club)[0]["player"] as CareerRecords.PlayerRecord)
	check(repo.deals.insert(Ids.generate("dea"), other, ours.id, "buy", club, "bid", 30000, day, day, day + 20)
		and repo.deals.insert(Ids.generate("dea"), club, friend, "buy", "", "terms", 0, day, day, day + 20), "both have business with us")
	check(FriendDeals.offer_contract(repo, repo.deals.open_for(club, friend), 250, 1)["ok"] as bool, "the player has an offer")
	var hub := tree.current_scene
	hub.call("navigate", &"transfers", {})
	await wait_frames(2)
	var page := hub.get("current_page") as Control
	check(_shows(page, "A bid for %s" % ours.nickname) and _shows(page, "waits for their answer") and _shows(page, FriendDeals.DECIDES), "transfers show both")
	hub.call("navigate", &"player", {"player_id": friend})
	await wait_frames(2)
	check(_shows(hub.get("current_page") as Control, "Talks with loufay"), "and so does the friend's page")
	hub.call("navigate", &"inbox", {})
	await wait_frames(2)
	check(_shows(hub.get("current_page") as Control, "made a bid"), "the inbox points at the bid")
	check(ManagerDeals.break_off(repo, str(repo.deals.open_for(club, friend)["id"])).is_empty() and HumanManager.resign(repo, boss).is_empty(), "both go their way")


func _shows(root: Node, text: String) -> bool:
	return root.find_children("*", "Label", true, false).any(func(found: Node) -> bool: return (found as Label).text.contains(text)) \
		or root.find_children("*", "LinkButton", true, false).any(func(found: Node) -> bool: return (found as LinkButton).text.contains(text))


func _pages(app: Node, when: String) -> void:
	app.call("open_career_hub")
	await wait_frames(3)
	var hub := tree.current_scene
	var broken: PackedStringArray = []
	for page: StringName in [&"home", &"inbox", &"calendar", &"manager_career", &"squad", &"match_day", &"transfers", &"team_week", &"my_team", &"competitions", &"players", &"staff"]:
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
