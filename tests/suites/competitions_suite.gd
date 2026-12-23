extends TestSuite
## The season calendar: formats, qualification, the world ranking, journeys and the map veto, then a
## whole year in which every competition is played to its end.

const TEST_ROOT: String = "user://tests/competitions"
const PROFILE: Dictionary = {"first_name": "Ada", "last_name": "Rook", "nickname": "Lumen",
	"nation_id": "se", "preferred_role": &"sniper", "difficulty": &"standard", "age": 20}


func suite_name() -> String:
	return "Competitions (formats, qualification, ranking, travel, veto)"


func run() -> void:
	_clean(ProjectSettings.globalize_path(TEST_ROOT))
	_test_stages()
	_test_ranking()
	_test_veto()
	_test_travel()
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	await _test_year(app)
	app.call("close_career")
	app.set("career_saves", original)
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _entrants(count: int) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for index: int in count:
		list.append({"organisation_id": "t%02d" % index, "name": "Team %d" % index})
	return list


## Plays a round of [param pairs] so that the better seed wins.
func _play(fixtures: Array[Dictionary], round_number: int, pairs: Array) -> void:
	for pair: Array in pairs:
		var home_better := str(pair[0]) < str(pair[1])
		fixtures.append({"round_number": round_number, "home_id": pair[0], "away_id": pair[1],
			"home_maps": 2 if home_better else 0, "away_maps": 0 if home_better else 2})


func _test_stages() -> void:
	section("Formats")
	check(CompetitionStages.meetings(16) == 1 and CompetitionStages.meetings(8) == 2 and CompetitionStages.meetings(4) == 4,
		"small leagues meet more often")
	var ids: Array[String] = []
	for entrant: Dictionary in _entrants(16):
		ids.append(str(entrant["organisation_id"]))
	var groups := CompetitionStages.groups(ids)
	check(groups.size() == 4 and groups.all(func(group: Array) -> bool: return group.size() == 4) and groups[0] == ["t00", "t07", "t08", "t15"],
		"sixteen seeds are dealt into four even groups")
	var fixtures: Array[Dictionary] = []
	for group: Array[String] in groups:
		var rounds := CareerCompetitions.pairings(group)
		for index: int in rounds.size():
			_play(fixtures, index + 1, rounds[index])
	var state := CompetitionStages.state("cup", CompetitionStages.GROUPS, _entrants(16), fixtures)
	var field: Array[String] = state["field"]
	check(bool(state["opening_done"]) and not bool(state["over"]) and field.size() == 8 and field.slice(0, 4) == ["t00", "t01", "t02", "t03"],
		"group winners lead the knockout")
	var slots := CareerCups.slots(field)
	var group_of := func(id: String) -> int: return groups.find_custom(func(group: Array) -> bool: return group.has(id))
	check([0, 2, 4, 6].all(func(pair: int) -> bool: return group_of.call(slots[pair]) != group_of.call(slots[pair + 1])),
		"and do not meet anyone from their own group straight away")
	for round_number: int in [4, 5, 6]:
		var alive: Array = (CompetitionStages.state("cup", CompetitionStages.GROUPS, _entrants(16), fixtures)["bracket"] as Dictionary)["rounds"][-1]
		var pairs: Array = []
		for pair: int in range(0, alive.size(), 2):
			pairs.append([alive[pair], alive[pair + 1]])
		_play(fixtures, round_number, pairs)
	state = CompetitionStages.state("cup", CompetitionStages.GROUPS, _entrants(16), fixtures)
	var placings: Array[Dictionary] = state["placings"]
	check(bool(state["over"]) and placings.size() == 16 and str(placings[0]["organisation_id"]) == "t00" and str(placings[0]["finish"]) == "won"
		and str(placings[1]["organisation_id"]) == "t01" and str(placings[15]["finish"]).contains("group stage"), "the final decides the event and everyone is placed")

	var league: Array[Dictionary] = []
	var once := CareerCompetitions.pairings(ids)
	for index: int in once.size():
		_play(league, index + 1, once[index])
	state = CompetitionStages.state("league", CompetitionStages.STANDARD, _entrants(16), league)
	check(bool(state["over"]) and str((state["placings"] as Array)[0]["organisation_id"]) == "t00", "a plain league is over with its last round")
	state = CompetitionStages.state("league", CompetitionStages.PLAYOFFS, _entrants(16), league)
	check(not bool(state["over"]) and state["field"] == ["t00", "t01", "t02", "t03"], "with playoffs its best four go on")
	league.append({"round_number": 16, "home_id": "t00", "away_id": "t03", "home_maps": 1, "away_maps": 2})
	league.append({"round_number": 16, "home_id": "t01", "away_id": "t02", "home_maps": 2, "away_maps": 0})
	league.append({"round_number": 17, "home_id": "t03", "away_id": "t01", "home_maps": 3, "away_maps": 2})
	placings = CompetitionStages.state("league", CompetitionStages.PLAYOFFS, _entrants(16), league)["placings"]
	check(placings.slice(0, 5).map(func(row: Dictionary) -> String: return str(row["organisation_id"])) == ["t03", "t01", "t00", "t02", "t04"],
		"the fourth team can still win the title; the others keep their league order")


func _test_ranking() -> void:
	section("World ranking")
	check(WorldRankings.freshness(30) == 1.0 and WorldRankings.freshness(200) < 0.7 and WorldRankings.freshness(365) == 0.0, "results fade over a year")
	var names: Dictionary[String, int] = {"giant": 90, "strong": 75, "small": 40, "minnow": 20}
	var none: Dictionary[String, float] = {}
	var before := WorldRankings.rank(names, none, [], [], 400)
	check(before.map(func(r: Dictionary) -> String: return str(r["organisation_id"])) == ["giant", "strong", "small", "minnow"],
		"with no results a team stands where its name puts it")
	var results: Array[Dictionary] = []
	for index: int in 16:
		results.append({"home_id": "small", "away_id": "giant" if index % 2 == 0 else "strong", "home_maps": 2, "away_maps": 0,
			"scheduled_day": 380, "tier": 1, "at_venue": 0})
		results.append({"home_id": "strong", "away_id": "minnow", "home_maps": 2, "away_maps": 0, "scheduled_day": 380, "tier": 1, "at_venue": 0})
	var after := WorldRankings.rank(names, none, results, [], 400)
	check(str(after[0]["organisation_id"]) == "small", "beating the best matters more than beating the worst as often")
	var prize: Array[Dictionary] = [{"organisation_id": "strong", "prize": 400000, "completed_day": 390}]
	var points := func(rows: Array[Dictionary], id: String) -> int: return int(rows.filter(func(r: Dictionary) -> bool: return str(r["organisation_id"]) == id)[0]["points"])
	check(points.call(WorldRankings.rank(names, none, results, prize, 400), "strong") > points.call(after, "strong"), "prize money counts too")


func _test_veto() -> void:
	section("Map veto")
	check(CareerLeagueMatches.MAP_POOL == OfficialMaps.ids() and CareerLeagueMatches.MAP_POOL.all(func(id: String) -> bool: return SimMap.for_map(id) != null),
		"every official map is in the pool and can be simulated")
	var pool: Array[String] = ["a", "b", "c", "d", "e", "f", "g"]
	var home: Dictionary[String, float] = {"a": 90.0, "b": 60.0, "c": 50.0, "d": 50.0, "e": 50.0, "f": 40.0, "g": 10.0}
	var away: Dictionary[String, float] = {"a": 20.0, "b": 50.0, "c": 50.0, "d": 50.0, "e": 80.0, "f": 60.0, "g": 70.0}
	var steps := MapVeto.run(pool, 3, home, away)
	check(steps.size() == 7 and str(steps[0]["map_id"]) == "g" and str(steps[1]["map_id"]) == "a", "each side first bans the map that suits the other")
	check(str(steps[2]["action"]) == MapVeto.PICK and str(steps[2]["map_id"]) == "b" and str(steps[3]["map_id"]) == "e", "then picks one that suits itself")
	var maps := MapVeto.played_maps(steps, 3)
	check(maps.size() == 3 and maps[0] == "b" and maps[1] == "e" and str(steps[-1]["action"]) == MapVeto.DECIDER, "the map left over decides")
	var seen: Dictionary[String, bool] = {}
	for step: Dictionary in MapVeto.run(pool, 5, home, away):
		seen[str(step["map_id"])] = true
	check(seen.size() == 7 and MapVeto.played_maps(MapVeto.run(pool, 1, home, away), 1).size() == 1, "best of five and of one use the whole pool once")
	check(MapVeto.played_maps(MapVeto.run(["a", "b"], 3, home, away), 3) == ["a", "b", "a"]
		and MapVeto.played_maps(MapVeto.run(["a"], 5, home, away), 5).size() == 5, "a small pool comes round again")


func _test_travel() -> void:
	section("Journeys")
	check(absf(TeamTravel.distance("gb", "us") - 6360.0) < 200.0 and TeamTravel.distance("gb", "gb") == 0.0, "distances are right (%d km from London to Chicago)" % roundi(TeamTravel.distance("gb", "us")))
	check(TeamTravel.load_points(TeamTravel.distance("nz", "pt")) > 3.0 * TeamTravel.load_points(TeamTravel.distance("de", "pl"))
		and TeamTravel.cost(9000.0, 7) > TeamTravel.cost(500.0, 7), "a long journey costs more energy and money")


func _test_year(app: Node) -> void:
	section("A year of competitions")
	var problem: String = app.call("new_career", "Competition year", PROFILE)
	check(problem.is_empty(), "creates a disposable career (%s)" % problem)
	if not problem.is_empty():
		return
	var repo := (app.get("career") as CareerSession).repo
	var ranking := repo.circuit.ranking()
	check(ranking.size() == repo.organisations().size(), "everyone is ranked from day one")
	var definitions := repo.competitions()
	var masters: CareerRecords.CompetitionRecord = null
	for competition: CareerRecords.CompetitionRecord in definitions:
		if competition.format == CompetitionStages.GROUPS and competition.team_count == 16:
			masters = competition
	var dice := RandomNumberGenerator.new()
	dice.seed = 5150
	var start := CareerCompetitions.start_of(masters, 1)
	check(CareerCalendar.advance_to(repo, start - 1, dice), "the spring is played")
	var seeds := repo.cup_seeds(masters.id, 1)
	var earned := CareerCompetitions.earned_places(repo, masters, 1)
	check(seeds.size() == 16 and earned.size() == 10 and earned.all(func(id: String) -> bool: return seeds.has(id)),
		"ten teams earned their place in the Masters, the ranking invited the rest")
	var world := repo.circuit.ranking().map(func(row: Dictionary) -> String: return str(row["organisation_id"]))
	var far: Array[Dictionary] = repo.circuit.arrivals(int(repo.db.scalar("SELECT MIN(scheduled_day) FROM league_fixture WHERE competition_id = ?;", [masters.id], 0)))
	check(not far.is_empty() and int(repo.db.scalar("SELECT COUNT(*) FROM finance_ledger WHERE note LIKE 'Travel to%' || ?;", [masters.name], 0)) >= 8,
		"teams travelled to the venue")
	check(world.size() == repo.organisations().size(), "the ranking still covers everyone")
	check(CareerCalendar.advance_to(repo, GameDate.DAYS_PER_YEAR + 5, dice), "the year is played out")
	var unfinished: PackedStringArray = []
	for competition: CareerRecords.CompetitionRecord in definitions:
		if repo.league_record(competition.id, 1).is_empty():
			unfinished.append(competition.name)
	check(unfinished.is_empty(), "every competition was held and finished (%s)" % ", ".join(unfinished))
	check(int(repo.db.scalar("""SELECT COUNT(*) FROM league_fixture a JOIN league_fixture b ON a.id < b.id AND a.scheduled_day = b.scheduled_day
		AND (a.home_id IN (b.home_id, b.away_id) OR a.away_id IN (b.home_id, b.away_id));""", [], 0)) == 0, "nobody had to play two series on one day")
	var used := repo.db.rows("SELECT map_id, COUNT(*) AS maps FROM sim_map GROUP BY map_id;")
	check(used.size() == CareerLeagueMatches.MAP_POOL.size(), "every map of the pool is played")
	check(int(repo.db.scalar("SELECT COUNT(*) FROM league_fixture f LEFT JOIN series_veto v ON v.league_fixture_id = f.id WHERE f.home_maps IS NOT NULL AND v.steps_json IS NULL;", [], 0)) == 0,
		"every series had its veto")
	var quiet := 0
	for month: int in range(1, 13):
		if repo.league_fixtures_between(GameDate.make(1, month, 1), GameDate.make(1, month, 28)).is_empty():
			quiet += 1
	check(quiet == 0, "there is something to play in every month")
	var championship := definitions.filter(func(c: CareerRecords.CompetitionRecord) -> bool: return c.start_month == 12)[0] as CareerRecords.CompetitionRecord
	check(int(repo.db.scalar("SELECT COUNT(*) FROM league_fixture WHERE competition_id = ? AND venue_id IS NOT NULL AND series_length = 5;", [championship.id], 0)) == 1,
		"the championship final was a best of five at the venue")

	section("Pages")
	var hub := spawn_scene("res://scenes/career_hub/career_hub.tscn")
	await wait_frames(2)
	hub.call("navigate", &"rankings", {})
	await wait_frames(1)
	var page := hub.get("current_page") as CareerRankingsPage
	check(page != null and page.row_count == repo.organisations().size(), "the ranking page lists every organisation")
	for args: Dictionary in [{"competition_id": masters.id, "year": 1}, {"competition_id": championship.id, "year": 1}]:
		hub.call("navigate", &"competitions", args)
		await wait_frames(1)
		var labels := hub.find_children("*", "Label", true, false).map(func(node: Node) -> String: return (node as Label).text)
		check(labels.any(func(text: String) -> bool: return text == "Group A") and labels.has("FINAL"), "an event shows its groups and bracket")
	hub.queue_free()


func _clean(folder: String) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for child: String in dir.get_directories():
		_clean(folder.path_join(child))
	DirAccess.remove_absolute(folder)
