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
	_test_swiss()
	_test_double()
	_test_ladder()
	_test_ranking()
	_test_veto()
	_test_rotation()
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


## Plays a season out: [param upset] says whether the worse seed wins a pair. Returns the last state.
func _play_out(format: String, count: int, fixtures: Array[Dictionary], upset: Callable) -> Dictionary:
	var state := CompetitionStages.state("cup", format, _entrants(count), fixtures)
	var guard := 0
	while not (state["next"] as Dictionary).is_empty() and guard < 30:
		guard += 1
		var next: Dictionary = state["next"]
		for pair: Dictionary in next["pairs"]:
			var home_wins := (str(pair["home"]) < str(pair["away"])) != bool(upset.call(int(next["round"]), pair))
			fixtures.append({"round_number": next["round"], "home_id": pair["home"], "away_id": pair["away"], "length": pair["length"],
				"home_maps": 2 if home_wins else 1, "away_maps": 1 if home_wins else 2})
		state = CompetitionStages.state("cup", format, _entrants(count), fixtures)
	return state


func _test_swiss() -> void:
	section("Swiss stage")
	check(SwissStage.takes(16) == 16 and SwissStage.takes(14) == 12 and SwissStage.takes(7) == 0 and SwissStage.round_count(16) == 5
		and SwissStage.round_count(8) == 3, "sixteen teams play up to five rounds, eight up to three")
	var dice := RandomNumberGenerator.new()
	for count: int in [8, 12, 16, 32, 48, 64]:
		var fine := true
		var rematches := 0
		for seed_value: int in 12:
			dice.seed = seed_value * 100 + count
			var fixtures: Array[Dictionary] = []
			var state := _play_out(CompetitionStages.SWISS, count, fixtures, func(_round: int, _pair: Dictionary) -> bool: return dice.randf() < 0.35)
			var opening := int(state["opening"])
			var table: Array = (state["tables"] as Array)[0]
			var needed := SwissStage.target(count)
			var through := table.filter(func(row: Dictionary) -> bool: return str(row["status"]) == "through")
			var out := table.filter(func(row: Dictionary) -> bool: return str(row["status"]) == "out")
			var met: Dictionary[String, bool] = {}
			for fixture: Dictionary in fixtures:
				if int(fixture["round_number"]) > opening:
					continue
				var key := CareerCups.pair_key(0, str(fixture["home_id"]), str(fixture["away_id"]))
				rematches += 1 if met.has(key) else 0
				met[key] = true
			fine = fine and bool(state["over"]) and through.size() * 2 == count and out.size() * 2 == count \
				and table.all(func(row: Dictionary) -> bool: return maxi(int(row["won"]), int(row["lost"])) == needed) \
				and (state["placings"] as Array).size() == count and (state["field"] as Array).size() * 2 == count
		check(fine, "with %d teams half go through and half go home, whatever the results" % count)
		check(rematches == 0, "and nobody meets the same team twice (%d of %d teams)" % [rematches, count])
	var plain: Array[Dictionary] = []
	var last := _play_out(CompetitionStages.SWISS, 16, plain, func(_round: int, _pair: Dictionary) -> bool: return false)
	var first := plain.slice(0, 8)
	check(first.all(func(f: Dictionary) -> bool: return str(f["length"]) == "opening_length") and str(first[0]["home_id"]) == "t00" and str(first[0]["away_id"]) == "t08",
		"the top half starts against the bottom half, in short series")
	check(plain.filter(func(f: Dictionary) -> bool: return int(f["round_number"]) == 3 and str(f["length"]) == "series_length").size() == 4
		and plain.filter(func(f: Dictionary) -> bool: return int(f["round_number"]) == 5).all(func(f: Dictionary) -> bool: return str(f["length"]) == "series_length"),
		"series that send a team through or home are longer")
	check(str(plain[-1]["length"]) == "final_length" and str((last["placings"] as Array)[0]["organisation_id"]) == "t00"
		and str((last["placings"] as Array)[15]["finish"]).contains("Swiss"), "a knockout and its final decide the event")


func _test_double() -> void:
	section("Double elimination")
	var never := func(_round: int, _pair: Dictionary) -> bool: return false
	var dice := RandomNumberGenerator.new()
	for count: int in [4, 5, 6, 8, 11, 16, 23, 32]:
		var fine := true
		for seed_value: int in 12:
			dice.seed = seed_value * 100 + count
			var fixtures: Array[Dictionary] = []
			var state := _play_out(CompetitionStages.DOUBLE, count, fixtures, func(_round: int, _pair: Dictionary) -> bool: return dice.randf() < 0.4)
			var lost: Dictionary[String, int] = {}
			for fixture: Dictionary in fixtures:
				var loser := str(fixture["away_id"] if int(fixture["home_maps"]) > int(fixture["away_maps"]) else fixture["home_id"])
				lost[loser] = lost.get(loser, 0) + 1
			var champion := str((state["bracket"] as Dictionary)["champion"])
			var final := fixtures[-1]
			var runner_up := str(final["away_id"] if champion == str(final["home_id"]) else final["home_id"])
			fine = fine and bool(state["over"]) and lost.get(champion, 0) <= 1 and (state["placings"] as Array).size() == count \
				and str((state["placings"] as Array)[1]["organisation_id"]) == runner_up and str(final["length"]) == "final_length" \
				and lost.keys().all(func(id: String) -> bool: return lost[id] == 2 or id == champion or id == runner_up) \
				and fixtures.size() == 2 * count - 2
		check(fine, "with %d teams everyone but the finalists is out after exactly two defeats" % count)
	var upset: Array[Dictionary] = []
	var state := _play_out(CompetitionStages.DOUBLE, 8, upset, func(round_number: int, _pair: Dictionary) -> bool: return round_number == 1)
	check(str((state["placings"] as Array)[0]["organisation_id"]) == "t00" and str((state["placings"] as Array)[0]["finish"]) == "won",
		"a favourite who loses the first series can still win from the lower bracket")
	var straight: Array[Dictionary] = []
	_play_out(CompetitionStages.DOUBLE, 8, straight, never)
	var rounds: Dictionary[int, int] = {}
	for fixture: Dictionary in straight:
		rounds[int(fixture["round_number"])] = rounds.get(int(fixture["round_number"]), 0) + 1
	check(rounds == ({1: 4, 2: 4, 3: 2, 4: 2, 5: 1, 6: 1} as Dictionary[int, int]) and CompetitionStages.total_rounds("cup", CompetitionStages.DOUBLE, 8) == 6,
		"both brackets of eight teams are played in six rounds")
	check(DoubleElimination.part_name(1, "upper", 8) == "Upper bracket, quarter-finals" and DoubleElimination.part_name(4, "upper", 8) == "Upper bracket final"
		and DoubleElimination.part_name(5, "lower", 8) == "Lower bracket final" and DoubleElimination.part_name(6, "final", 8) == "Grand final", "every part has its name")

	var groups: Array[Dictionary] = []
	state = _play_out(CompetitionStages.DOUBLE_GROUPS, 16, groups, never)
	var tables: Array = state["tables"]
	check(tables.size() == 4 and tables.all(func(table: Array) -> bool: return table.map(func(row: Dictionary) -> String:
		return "%d-%d" % [int(row["won"]), int(row["lost"])]) == ["2-0", "2-1", "1-2", "0-2"]), "groups end 2-0, 2-1, 1-2 and 0-2")
	check(bool(state["over"]) and (state["field"] as Array).size() == 8 and CompetitionStages.total_rounds("cup", CompetitionStages.DOUBLE_GROUPS, 16) == 6
		and str((state["placings"] as Array)[0]["organisation_id"]) == "t00", "their best two play the knockout")
	check(CompetitionStages.takes(CompetitionStages.DOUBLE_GROUPS, 13) == 8 and CompetitionStages.takes(CompetitionStages.STANDARD, 13) == 13
		and CompetitionStages.takes(CompetitionStages.SWISS, 6) == 6 and CompetitionStages.opening_rounds("cup", CompetitionStages.SWISS, 6) == 0,
		"a short field loses its last seeds, and a tiny one plays a plain knockout")


func _test_ladder() -> void:
	section("Universal Ladder")
	var dice := RandomNumberGenerator.new()
	for count: int in [41, 40, 12]:
		dice.seed = count
		var fixtures: Array[Dictionary] = []
		# Lower numbers are better teams: the further apart, the surer the result.
		var state := _play_out(CompetitionStages.LADDER, count, fixtures, func(_round: int, pair: Dictionary) -> bool:
			var gap := absi(str(pair["home"]).substr(1).to_int() - str(pair["away"]).substr(1).to_int())
			return dice.randf() < 0.5 / (1.0 + gap / 6.0))
		var table: Array = (state["tables"] as Array)[0]
		var opening := fixtures.filter(func(f: Dictionary) -> bool: return int(f["round_number"]) <= LadderStage.ROUNDS)
		var played := table.map(func(row: Dictionary) -> int: return int(row["won"]) + int(row["lost"]))
		@warning_ignore("integer_division")
		check(opening.size() == LadderStage.ROUNDS * (count / 2) and int(played.max()) - int(played.min()) <= 1, "%d teams play every round, taking turns to sit out" % count)
		var total := 0.0
		for row: Dictionary in table:
			total += float(row["rating"])
		check(absf(total - LadderStage.START_RATING * count) < 0.1, "what one wins another loses")
		var soon := 0
		for a: Dictionary in opening:
			for b: Dictionary in opening:
				var apart := int(b["round_number"]) - int(a["round_number"])
				if apart > 0 and apart <= 2 and CareerCups.pair_key(0, a["home_id"], a["away_id"]) == CareerCups.pair_key(0, b["home_id"], b["away_id"]):
					soon += 1
		@warning_ignore("integer_division")
		var top := table.slice(0, count / 4).filter(func(row: Dictionary) -> bool: return str(row["organisation_id"]).substr(1).to_int() < count / 2)
		@warning_ignore("integer_division")
		check(top.size() >= count / 4 - 1 and soon * (50 if count >= 40 else 8) <= opening.size(), "good teams climb, and few meet again at once (%d of %d)" % [soon, opening.size()])
		check(bool(state["over"]) and (state["field"] as Array).size() == LadderStage.finalists(count) and (state["placings"] as Array).size() == count
			and str((state["placings"] as Array)[-1]["finish"]).contains("on the ladder"), "the best play the finals and everyone is placed")
	var entrants := _entrants(4)
	var level: Array[Dictionary] = [{"round_number": 1, "home_id": "t00", "away_id": "t01", "home_maps": 1, "away_maps": 0}]
	var rise := LadderStage.ratings_after(entrants, level)["t00"] - LadderStage.START_RATING
	level.append({"round_number": 2, "home_id": "t02", "away_id": "t00", "home_maps": 1, "away_maps": 0})
	level.append({"round_number": 2, "home_id": "t03", "away_id": "t01", "home_maps": 1, "away_maps": 0})
	var later := LadderStage.ratings_after(entrants, level)
	check(rise > 0.0 and later["t02"] > later["t03"], "beating a team that stands higher earns more")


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
	check(CareerMaps.OFFICIAL == OfficialMaps.ids() and CareerMaps.OFFICIAL.all(func(id: String) -> bool: return SimMap.for_map(id) != null),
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


func _test_rotation() -> void:
	section("Maps in play")
	check(MapRotation.is_change_day(GameDate.make(2, 1, 1)) and MapRotation.is_change_day(GameDate.make(1, 7, 1)), "New Year and 1 July are change days")
	check(not MapRotation.is_change_day(0) and not MapRotation.is_change_day(GameDate.make(1, 3, 1)), "the first day of a world and other months are not")
	check(MapRotation.next_change(0) == GameDate.make(1, 7, 1) and MapRotation.next_change(GameDate.make(1, 7, 1)) == GameDate.make(2, 1, 1), "each change knows the next")
	check(CareerMaps.OFFICIAL.size() > MapRotation.IN_PLAY, "there are more official maps than are in play")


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
	var initial_maps := repo.map_pool()
	var reserves := MapRotation.resting(repo)
	check(initial_maps.has(CareerMaps.OFFICIAL.back()) and reserves.size() == CareerMaps.OFFICIAL.size() - MapRotation.IN_PLAY, "The latest map starts in play with the extra maps resting")
	var ranking := repo.circuit.ranking()
	check(ranking.size() == repo.organisations().size(), "everyone is ranked from day one")
	var definitions := repo.competitions()
	var masters: CareerRecords.CompetitionRecord = null
	for competition: CareerRecords.CompetitionRecord in definitions:
		if competition.format == CompetitionStages.SWISS:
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
	# One reserve returns in July. The next returns on New Year's Day, before year two's fixtures.
	var played := used.map(func(row: Dictionary) -> String: return str(row["map_id"]))
	check(initial_maps.all(func(id: String) -> bool: return played.has(id)) and played.has(reserves[0]), "all seven opening maps and the July return were played")
	check(repo.map_pool().has(reserves[1]) and not played.has(reserves[1]), "the second reserve returns for year two")
	check(int(repo.db.scalar("SELECT COUNT(*) FROM world_news WHERE headline LIKE '%comes back into play%';", [], 0)) == 2, "the maps in play changed in July and at New Year")
	check(int(repo.db.scalar("SELECT COUNT(*) FROM world_news WHERE headline LIKE '%comes back into play%banned it in%';", [], 0)) == 2, "both times for the bans of real series")
	check(repo.map_pool().size() == MapRotation.IN_PLAY, "and seven are in play again")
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

	var length_of := func(where: String) -> int: return int(repo.db.scalar("""SELECT COUNT(*) FROM league_fixture f JOIN league_season s
		ON s.competition_id = f.competition_id AND s.season_year = f.season_year WHERE f.competition_id = ? AND """ + where, [masters.id], 0))
	check(length_of.call("f.round_number <= 2 AND f.series_length = 1;") == 16 and length_of.call("f.round_number = 5 AND f.series_length = 3;") == 3
		and length_of.call("f.round_number > 5;") == 7, "the Masters played a Swiss stage of short series and longer deciders, then a knockout")
	var custom := masters.id
	repo.db.execute("UPDATE competition SET half_rounds = 12, overtime_rounds = 2 WHERE id = ?;", [custom])
	# A club may have closed its doors since, and nobody can play against those.
	var someone := int(repo.db.scalar("""SELECT MIN(f.id) FROM league_fixture f WHERE f.competition_id = ?
		AND EXISTS (SELECT 1 FROM contract c WHERE c.organisation_id = f.home_id AND c.status = 'active')
		AND EXISTS (SELECT 1 FROM contract c WHERE c.organisation_id = f.away_id AND c.status = 'active');""", [custom], 0))
	var fixture := repo.league_fixture(someone)
	var run := SeriesRun.begin(repo, fixture, repo.current_day(), dice, true)
	run.start_map()
	while run.step_round():
		pass
	var rounds := run.engine.round_score()
	check(maxi(rounds.x, rounds.y) == MatchEngine.winner_score(mini(rounds.x, rounds.y), 12, 2) and maxi(rounds.x, rounds.y) >= 13,
		"a competition with halves of twelve plays to thirteen (%d-%d)" % [rounds.x, rounds.y])
	repo.db.execute("UPDATE competition SET half_rounds = 8, overtime_rounds = 3 WHERE id = ?;", [custom])
	var invitational := definitions.filter(func(c: CareerRecords.CompetitionRecord) -> bool: return c.format == CompetitionStages.DOUBLE)[0] as CareerRecords.CompetitionRecord
	check(repo.league_fixtures(invitational.id, 1).size() == 14, "the Invitational played both of its brackets")

	var ladder := definitions.filter(func(c: CareerRecords.CompetitionRecord) -> bool: return c.format == CompetitionStages.LADDER)[0] as CareerRecords.CompetitionRecord
	var on_ladder := repo.league_entrants(ladder.id, 1).size()
	check(on_ladder >= repo.organisations().size() - 3 and on_ladder >= 38, "every organisation is on the Universal Ladder (%d)" % on_ladder)
	check(repo.league_fixtures(ladder.id, 1).size() >= 18 * 19 + 7 and repo.league_record(ladder.id, 1).size() == on_ladder, "and it was climbed and finished")

	section("Pages")
	var hub := spawn_scene("res://scenes/career_hub/career_hub.tscn")
	await wait_frames(2)
	hub.call("navigate", &"rankings", {})
	await wait_frames(1)
	var page := hub.get("current_page") as CareerRankingsPage
	check(page != null and page.row_count == repo.organisations().size(), "the ranking page lists every organisation")
	for shown: Array in [[masters.id, ["Swiss stage", "FINAL"]], [championship.id, ["Group A", "FINAL"]],
			[ladder.id, ["Ladder", "FINAL"]], [invitational.id, ["UPPER BRACKET FINAL", "LOWER BRACKET FINAL", "GRAND FINAL"]]]:
		hub.call("navigate", &"competitions", {"competition_id": shown[0], "year": 1})
		await wait_frames(1)
		var labels := hub.find_children("*", "Label", true, false).map(func(node: Node) -> String: return (node as Label).text)
		check((shown[1] as Array).all(func(text: String) -> bool: return labels.has(text)), "an event shows its stages (%s)" % ", ".join(PackedStringArray(shown[1])))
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
