extends TestSuite
## Players grow from what happens to them: matches, opposition, team, character and mood; talent can
## bloom or go to waste; and prospects get a road into a team.

const TEST_ROOT: String = "user://tests/player_growth"
const PROFILE: Dictionary = {"first_name": "Mara", "last_name": "Quill", "nickname": "Heron",
	"nation_id": "ie", "preferred_role": &"rifler", "difficulty": &"standard", "age": 20}


func suite_name() -> String:
	return "Player growth (living world)"


func run() -> void:
	_test_learning()
	_test_what_it_shows_in()
	_test_ceiling()
	_test_ageing()
	_test_summary()
	_test_prospect_choice()
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	_clean(ProjectSettings.globalize_path(TEST_ROOT))
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	await _test_world(app)
	app.call("close_career")
	app.set("career_saves", original)
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _rng(value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = value
	return rng


func _truth(value: int, potential: int) -> Dictionary:
	var truth: Dictionary = {}
	for ability: StringName in CareerCatalog.ABILITIES:
		truth[ability] = value
	truth[CareerCatalog.POTENTIAL] = potential
	return truth


func _month(maps: int, opposition: float = 55.0, has_team: bool = true) -> PlayerGrowth.Month:
	var month := PlayerGrowth.Month.new()
	month.age = 19
	month.maps = maps
	month.opposition = opposition
	month.has_team = has_team
	month.kast = 0.7
	month.openings = 2.0
	month.assists = 3.5
	if has_team:
		month.practice = _practice(5.0)
	return month


## A month with [param each] worth of every kind of session.
func _practice(each: float) -> Dictionary:
	var practice: Dictionary = {}
	for activity: StringName in TeamSessions.TEACHES:
		practice[activity] = each
	return practice


## Average level gained in a year of such months, from 55 with a ceiling of 80.
func _year(month: PlayerGrowth.Month) -> float:
	var rng := _rng(5)
	var total := 0.0
	for sample: int in 60:
		var truth := _truth(55, 80)
		for i: int in 12:
			truth.merge(PlayerGrowth.develop(truth, &"rifler", month, rng), true)
		total += WorldDevelopment.overall(truth) - 55
	return total / 60.0


func _test_learning() -> void:
	section("What a player learns from")
	var starter := _year(_month(8))
	var bench := _year(_month(0))
	var alone := _year(_month(0, 0.0, false))
	check(starter > bench * 1.5 and bench > alone and alone > -1.0,
		"a starter learns more than a substitute, who learns more than a player without a team (%.1f, %.1f, %.1f)" % [starter, bench, alone])
	check(PlayerGrowth.match_worth(_month(8, 65.0), 55) > PlayerGrowth.match_worth(_month(8, 55.0), 55)
		and PlayerGrowth.match_worth(_month(8, 55.0), 55) > PlayerGrowth.match_worth(_month(8, 40.0), 55),
		"stronger opponents teach more than weaker ones")
	check(PlayerGrowth.match_worth(_month(4), 55) > PlayerGrowth.match_worth(_month(16), 55) / 2.0, "the first maps of a month teach the most")
	var worker := _month(8)
	worker.person = {"professionalism": 18, "ambition": 16}
	worker.traits = {&"tr_hard_worker": 2}
	var coaster := _month(8)
	coaster.person = {"professionalism": 4, "ambition": 6}
	coaster.traits = {&"tr_coaster": 2}
	check(_year(worker) > _year(coaster) * 1.3, "a hard worker gets more out of the same matches than one who coasts (%.1f vs %.1f)" % [_year(worker), _year(coaster)])
	var unhappy := _month(8)
	unhappy.person = {"happiness": -40}
	check(_year(unhappy) < starter, "an unhappy player learns less")
	var driven := _month(0)
	driven.practice = _practice(9.0)
	var sour := _month(0)
	sour.practice = _practice(2.0)
	check(PlayerGrowth.practice_worth(driven) > PlayerGrowth.practice_worth(sour) * 1.5, "practice is worth what the team makes of it")
	var drilled := _month(0)
	drilled.practice = {TeamSessions.INDIVIDUAL: 20.0, TeamSessions.TACTICS: 2.0}
	check(PlayerGrowth.emphasis(&"aim", 55, &"rifler", drilled) > PlayerGrowth.emphasis(&"aim", 55, &"rifler", _month(0))
		and PlayerGrowth.emphasis(&"teamwork", 55, &"rifler", drilled) < PlayerGrowth.emphasis(&"teamwork", 55, &"rifler", _month(0)),
		"what a team trains is what improves")
	var older := _month(8)
	older.age = 26
	check(_year(older) < starter / 2.0, "it sinks in less easily with age")


func _test_what_it_shows_in() -> void:
	section("Which abilities improve")
	var opener := _month(8)
	opener.openings = 4.0
	check(PlayerGrowth.emphasis(&"aim", 55, &"support", opener) > PlayerGrowth.emphasis(&"aim", 55, &"support", _month(8)),
		"taking the opening fights sharpens aim")
	var clutcher := _month(8)
	clutcher.clutches = 0.5
	check(PlayerGrowth.emphasis(&"composure", 55, &"rifler", clutcher) > PlayerGrowth.emphasis(&"composure", 55, &"rifler", _month(8)),
		"winning clutches builds composure")
	var taught := _month(0)
	taught.teachers = {&"utility": 85}
	check(PlayerGrowth.emphasis(&"utility", 55, &"rifler", taught) > PlayerGrowth.emphasis(&"utility", 55, &"rifler", _month(0)),
		"a teammate who is brilliant at something passes it on")
	var alone := _month(0, 0.0, false)
	check(PlayerGrowth.emphasis(&"aim", 55, &"rifler", alone) > PlayerGrowth.emphasis(&"teamwork", 55, &"rifler", alone) * 2.0,
		"practising alone trains the hands, not the teamwork")


func _test_ceiling() -> void:
	section("Talent blooms or goes to waste")
	var rng := _rng(9)
	var star := _month(8, 60.0)
	star.rating = 1.25
	var ordinary := _month(8, 60.0)
	var wasted := _month(0, 0.0, false)
	wasted.age = 21
	var raised := 0
	var steady := 0
	var sunk := 0
	for i: int in 200:
		raised += PlayerGrowth.ceiling_change(star, 55, 70, rng)
		steady += absi(PlayerGrowth.ceiling_change(ordinary, 55, 70, rng))
		sunk += PlayerGrowth.ceiling_change(wasted, 55, 80, rng)
	check(raised > 30, "standing out against good teams raises what a young player can become (%d of 200 months)" % raised)
	check(steady == 0, "ordinary months leave it alone")
	check(sunk < -10, "talent nobody uses fades (%d in 200 months)" % sunk)
	star.age = 28
	check(range(50).all(func(_i: int) -> bool: return PlayerGrowth.ceiling_change(star, 55, 70, rng) == 0), "late bloomers do not outgrow it")


func _test_ageing() -> void:
	section("Ageing")
	var kept := _month(8)
	kept.person = {"professionalism": 18}
	var careless := _month(0)
	careless.person = {"professionalism": 4}
	check(PlayerGrowth.upkeep(kept) < PlayerGrowth.upkeep(careless), "professionals who keep playing last longer")
	var idle := _month(0, 0.0, false)
	idle.age = 27
	var rng := _rng(3)
	var truth := _truth(70, 70)
	for i: int in 24:
		truth.merge(PlayerGrowth.develop(truth, &"rifler", idle, rng), true)
	check(int(truth[&"aim"]) < 70 or int(truth[&"reaction"]) < 70, "two years without a match leave rust")
	check(int(truth[&"game_sense"]) == 70, "but nobody forgets how the game works")


func _test_summary() -> void:
	section("The public reasons")
	check(PlayerGrowth.summary(_month(0), 55).contains("not playing") and PlayerGrowth.summary(_month(0, 0.0, false), 55).contains("Without a team")
		and PlayerGrowth.summary(_month(8, 65.0), 55).contains("stronger") and PlayerGrowth.summary(_month(8, 40.0), 55).contains("Rarely"),
		"each month is described by what shaped it")


func _test_prospect_choice() -> void:
	section("Prospects")
	var day := 400
	var at := func(age: int, rating: int) -> Dictionary:
		return {"rating": rating, "region_id": "na", "birth_day": day - age * GameDate.DAYS_PER_YEAR - 10}
	var pool: Array[Dictionary] = [at.call(28, 60), at.call(20, 47), at.call(17, 45), at.call(17, 20)]
	check(WorldMarket.best_prospect(pool, 4, "eu_west", day) == 2, "a promising 17-year-old is preferred to a slightly better 20-year-old and to veterans")
	check(WorldMarket.best_prospect(pool, 1, "eu_west", day) == -1, "top organisations do not take players far below their level")


func _test_world(app: Node) -> void:
	section("In a career")
	var problem: String = app.call("new_career", "Growth tests", PROFILE)
	check(problem.is_empty(), "creates a disposable career (%s)" % problem)
	if not problem.is_empty():
		return
	var session := app.get("career") as CareerSession
	var repo := session.repo
	var rng := _rng(11)
	check(CareerPeople.ensure(repo, 1, rng), "everyone has a personality")

	var orgs := repo.organisations()
	var strong := (orgs[0]["organisation"] as CareerRecords.OrganisationRecord).id
	var weak := (orgs[orgs.size() - 1]["organisation"] as CareerRecords.OrganisationRecord).id
	var line := {"rounds": 20, "kills": 15, "deaths": 12, "assists": 4, "damage": 1500, "kast_rounds": 15, "opening_kills": 3,
		"clutch_wins": 1, "rating": 1.2}
	for org_id: String in [strong, weak]:
		for member: Dictionary in repo.lineup(org_id):
			check_quietly(repo.insert_sim_line(20, -1, "test_map", 1, str(member["player_id"]), org_id, line, org_id == strong))
	var months := WorldDevelopment.gather_months(repo, 31, repo.all_abilities(), repo.all_perceived())
	var top := str(repo.lineup(strong)[0]["player_id"])
	var low := str(repo.lineup(weak)[0]["player_id"])
	check(months[top].maps == 1 and is_equal_approx(months[top].rating, 1.2) and is_equal_approx(months[top].kast, 0.75)
		and is_equal_approx(months[top].openings, 3.0), "a month gathers the maps a player played")
	check(months[low].opposition > months[top].opposition + 10.0, "and how strong the other side was (%.0f vs %.0f)" % [months[low].opposition, months[top].opposition])
	check(months[top].has_team and not months[top].teachers.is_empty() and not months[top].person.is_empty(), "and the squad and the person")
	check(months.values().any(func(month: PlayerGrowth.Month) -> bool: return not month.has_team), "free agents have no team")

	check(WorldDevelopment.monthly(repo, 31, rng), "a month of development is applied")
	var kept := repo.growth_months(top)
	check(kept.size() == 1 and int(kept[0]["maps"]) == 1 and not str(kept[0]["note"]).is_empty(), "what shaped it is kept (%s)" % kept[0]["note"])
	check(repo.growth_months(session.human_player_id).is_empty() and repo.abilities(session.human_player_id).is_empty(), "never for the human")
	check(repo.ability_trend("nobody", 0) == 0, "a player without history has no trend")

	var hub := spawn_scene("res://scenes/career_hub/career_hub.tscn")
	await wait_frames(2)
	hub.call("navigate", &"player", {"player_id": top})
	await wait_frames(1)
	check(hub.get("current_page") is CareerPlayerPage and (hub.get("current_page") as CareerPlayerPage).development_card != null, "the player page shows their development")
	hub.call("navigate", &"player", {"player_id": session.human_player_id})
	await wait_frames(1)
	check((hub.get("current_page") as CareerPlayerPage).development_card == null, "but not for the human")
	await despawn(hub)

	section("Earning a place")
	var org := repo.get_organisation(weak)
	var prospect := str(repo.free_agent_pool()[0]["id"])
	check(WorldMarket._sign(repo, rng, prospect, weak, &"rifler", true, org.tier, 50, 31, 1), "a free agent joins the bench")
	var great: Dictionary = {}
	for ability: StringName in CareerCatalog.ABILITIES:
		great[ability] = 95
	check(repo.set_perceived(prospect, great, 50, 31) and ManagerDecisions.review_lineups(repo, 31)
		and not repo.active_contract(prospect).is_substitute, "a substitute who has outgrown a starter takes their place")
	check(repo.roster(weak).filter(func(m: Dictionary) -> bool: return not (m["contract"] as CareerRecords.ContractRecord).is_substitute).size() == 5,
		"and the team still fields five")

	var before := int(repo.db.scalar("SELECT COUNT(*) FROM contract WHERE status = 'active' AND is_substitute = 1;", [], 0))
	check(WorldFinance.ensure(repo, 31), "organisations have money")
	for day: int in range(35, 365, 7):
		check_quietly(WorldMarket.sign_prospects(repo, day, rng))
	var after := int(repo.db.scalar("SELECT COUNT(*) FROM contract WHERE status = 'active' AND is_substitute = 1;", [], 0))
	check(after > before, "organisations fill their benches with prospects (%d to %d)" % [before, after])
	check(int(repo.db.scalar("""SELECT COUNT(*) FROM (SELECT organisation_id FROM contract WHERE status = 'active' AND is_substitute = 1
		GROUP BY organisation_id HAVING COUNT(*) > 3);""", [], 0)) == 0, "without hoarding them")


## Reports only a failure (for steps repeated many times).
func check_quietly(ok: bool) -> void:
	if not ok:
		check(false, "a repeated step succeeded")


func _clean(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for folder: String in DirAccess.get_directories_at(path):
		_clean(path.path_join(folder))
	for file_name: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file_name))
	DirAccess.remove_absolute(path)
