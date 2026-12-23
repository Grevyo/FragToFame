extends TestSuite

const PROFILE: Dictionary = {"first_name": "Robin", "last_name": "Vale", "nickname": "Chevron",
	"nation_id": "gb", "preferred_role": &"rifler", "difficulty": &"standard", "age": 19}


func suite_name() -> String:
	return "Published league seasons (Milestone 13)"


func run() -> void:
	_test_schedule()
	_test_career()


func _test_schedule() -> void:
	section("Round-robin pairing")
	var entrants: Array[String] = ["alpha", "bravo", "charlie", "delta", "echo"]
	var fixtures := CareerCompetitions.round_robin(entrants, 31)
	var teams_by_round: Dictionary[int, Dictionary] = {}
	var pairs: Dictionary = {}
	var valid := true
	for fixture: Dictionary in fixtures:
		var round_number := int(fixture["round_number"])
		var home := str(fixture["home_id"])
		var away := str(fixture["away_id"])
		var pair := [home, away]
		pair.sort()
		if not teams_by_round.has(round_number):
			teams_by_round[round_number] = {}
		var used := teams_by_round[round_number]
		if home == away or used.has(home) or used.has(away) or pairs.has(pair):
			valid = false
		used[home] = true
		used[away] = true
		pairs[pair] = true
		var into_round := int(fixture["scheduled_day"]) - (31 + (round_number - 1) * 7)
		if into_round < 0 or into_round >= MatchTimes.ROUND_DAYS or int(fixture["kick_off"]) < 12 * 60 or int(fixture["kick_off"]) > 22 * 60:
			valid = false
	check(valid and fixtures.size() == 10 and teams_by_round.size() == 5 and entrants.size() == 5,
		"five entrants have one meeting per pair, a rotating bye and published dates")
	var round_days: Dictionary[int, bool] = {}
	var kick_offs: Dictionary[int, bool] = {}
	var bigger: Array[String] = entrants.duplicate()
	bigger.append_array(["foxtrot", "golf", "hotel"])
	var later_league := CareerCompetitions.round_robin(bigger, 31, 1)
	for fixture: Dictionary in later_league:
		if int(fixture["round_number"]) == 1:
			round_days[int(fixture["scheduled_day"])] = true
			kick_offs[int(fixture["kick_off"])] = true
	check(round_days.size() == MatchTimes.ROUND_DAYS and kick_offs.size() >= 2 and not round_days.has(31),
		"a round is spread over several days at different kick-offs, and the next league plays on other days")
	var maximum: Array[String] = []
	for idx: int in 64:
		maximum.append("org_%d" % idx)
	var large := CareerCompetitions.round_robin(maximum, 365)
	check(large.size() == 2016 and large.back()["scheduled_day"] < 730,
		"a maximum-size league fits before the next anniversary")


func _test_career() -> void:
	section("Authored league seasons, scores and recovery")
	var root := "user://tests/career_competitions".path_join(Ids.generate("test"))
	var saves := CareerSaves.new(root)
	var session := saves.create_career("Competition test", PROFILE)
	check(session.is_ok(), "creates a career with the published league calendars")
	if not session.is_ok():
		return
	var repo := session.repo
	var pro_id := _competition_id(repo, "Equinox Pro Series Spring")
	var west_id := _competition_id(repo, "Europe Challenger League Spring")
	var oceania_id := _competition_id(repo, "Asia-Pacific Challenger League Spring")
	var cup_id := _competition_id(repo, "Horizon Masters")
	var fixtures := repo.league_fixtures(pro_id, 1)
	var entrants := repo.league_entrants(pro_id, 1)
	check(fixtures.size() == 120 and entrants.size() == 16
		and repo.league_season(pro_id, 1).get("start_day") == GameDate.make(1, 2, 1),
		"the pro league opens in its authored month with all unique series")
	var small := repo.league_entrants(oceania_id, 1).size()
	check(repo.league_entrants(west_id, 1).size() >= 10 and small >= CareerCompetitions.MIN_LEAGUE_TEAMS and repo.league_season(cup_id, 1).is_empty()
		and repo.league_fixtures(oceania_id, 1).size() == small * (small - 1) / 2 * CompetitionStages.meetings(small),
		"area leagues publish, a small one meets several times and a summer event is not drawn yet")
	if fixtures.is_empty():
		session.close()
		return
	var fixture := fixtures[0]
	var id := int(fixture["id"])
	check(CareerCompetitions.publish_due(repo, 0) and repo.league_fixtures(pro_id, 1) == fixtures,
		"re-publishing preserves the locked schedule and fixture IDs")
	check(not CareerCompetitions.record_league_result(repo, id, 2, 1), "a future fixture cannot be resolved")
	repo.set_current_day(int(fixture["scheduled_day"]))
	check(not CareerCompetitions.record_league_result(repo, id, 1, 1)
		and not CareerCompetitions.record_league_result(repo, id, 3, 0)
		and not CareerCompetitions.record_league_result(repo, id, 2, -1)
		and not CareerCompetitions.record_league_result(repo, 0, 2, 0), "invalid BO3 scores and unknown fixture IDs are refused")
	check(CareerCompetitions.record_league_result(repo, id, 0, 2)
		and CareerCompetitions.record_league_result(repo, id, 0, 2)
		and not CareerCompetitions.record_league_result(repo, id, 2, 0), "series publication accepts retries and rejects conflicting scores")
	var standings := CareerCompetitions.standings(entrants, repo.league_fixtures(pro_id, 1))
	var home: Dictionary = {}
	for org: Dictionary in standings:
		if org["organisation_id"] == fixture["home_id"]:
			home = org
	check(standings[0]["organisation_id"] == fixture["away_id"] and standings[0]["won"] == 1
		and standings[0]["map_diff"] == 2 and home.get("lost") == 1 and home.get("map_diff") == -2,
		"the away win and map differential affect both teams exactly once")

	var year_two := GameDate.make(2, 1, 1)
	check(CareerCompetitions.publish_due(repo, year_two) and repo.league_fixtures(pro_id, 2).size() == 120,
		"a year later the next season is published a month ahead")

	check(repo.db.execute("""CREATE TRIGGER block_test_league BEFORE INSERT ON league_fixture
		WHEN NEW.season_year = 3 BEGIN SELECT RAISE(ABORT, 'blocked league fixture'); END;"""),
		"installs a failing league write in the disposable save")
	check(not CareerCompetitions.publish_due(repo, GameDate.make(3, 1, 1)) and repo.league_season(pro_id, 3).is_empty()
		and repo.league_season(west_id, 3).is_empty() and repo.league_entrants(pro_id, 3).is_empty(),
		"a failed fixture write rolls back the edition and its entrants")
	var save_id := session.save_id
	session.close()
	session = saves.open_career(save_id)
	check(session.is_ok() and session.repo.league_years(pro_id) == [2, 1]
		and session.repo.league_fixture(id).get("away_maps") == 2 and session.repo.db.foreign_keys_are_valid(),
		"current and historic seasons, fixture identity and scores survive reopening")
	session.close()


func _competition_id(repo: CareerRepository, name: String) -> String:
	for competition: CareerRecords.CompetitionRecord in repo.competitions():
		if competition.name == name:
			return competition.id
	return ""
