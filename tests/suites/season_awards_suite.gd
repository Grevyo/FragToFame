extends TestSuite
## The prizes of a year, the best player of an event, the records and a career told year by year.

const TEST_ROOT: String = "user://tests/season_awards"
const PROFILE: Dictionary = {"first_name": "Alex", "last_name": "Reed", "nickname": "Reedy", "nation_id": "gb",
	"preferred_role": &"rifler", "difficulty": &"standard", "age": 20}
const LAST_EVENING: int = GameDate.DAYS_PER_YEAR - 1

var repo: CareerRepository
var me: String
var _series: Dictionary
var _dice := RandomNumberGenerator.new()


func suite_name() -> String:
	return "Prizes, records and careers"


func run() -> void:
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	_dice.seed = 11
	_test_rules()
	var problem: String = app.call("new_career", "Prizes", PROFILE)
	check(problem.is_empty(), "a career starts (%s)" % problem)
	if problem.is_empty():
		var session := app.get("career") as CareerSession
		repo = session.repo
		me = session.human_player_id
		_series = repo.db.row("SELECT f.*, c.tier, c.name AS competition_name FROM league_fixture f JOIN competition c ON c.id = f.competition_id ORDER BY f.id LIMIT 1;")
		check(not _series.is_empty(), "there is an event to play")
		_test_empty_year()
		_test_event()
		_test_year()
		_test_records()
		await _test_pages(app)
	app.call("close_career")
	app.set("career_saves", original)
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _line(rating: float, tier: float, titles: float, maps: int) -> float:
	return SeasonAwards.worth({"rating": rating, "level": SeasonAwards.LEVEL[roundi(tier)], "titles": titles, "maps": maps})


func _test_rules() -> void:
	section("What a year is worth")
	check(_line(1.1, 1, 0, 60) > _line(1.15, 3, 0, 60), "the same form counts for more against better opponents")
	check(_line(1.1, 1, 2, 60) > _line(1.15, 1, 0, 60), "titles count")
	check(_line(1.1, 1, 0, 90) > _line(1.1, 1, 0, 40) and _line(1.1, 1, 0, 150) == _line(1.1, 1, 0, 400), "so does being there, up to a point")
	check(SeasonAwards.climb(10, 2) > SeasonAwards.climb(60, 50) and SeasonAwards.climb(5, 9) < 0.0, "a climb near the top is worth more")
	var five := SeasonAwards.best_five([_named("a", "rifler", 1.5), _named("b", "sniper", 1.4), _named("c", "sniper", 1.39), _named("d", "entry", 1.3), _named("e", "support", 1.2),
		_named("f", "lurker", 1.1), _named("g", "igl", 0.9)])
	check(", ".join(five.map(func(line: Dictionary) -> String: return str(line["player_id"]))) == "a, b, d, e, g", "the team of the year has one sniper and a leader")


func _named(id: String, role: String, value: float) -> Dictionary:
	return {"player_id": id, "role": role, "worth": value}


func _test_empty_year() -> void:
	section("Before anything happened")
	check(SeasonAwards.yearly(repo, 100, _dice) and repo.awards.years().is_empty(), "prizes are given on the last evening only")
	check(repo.awards.best_maps(5).is_empty() and repo.awards.seasons_of(me).is_empty() and CareerProfilePage.career_line(repo, me).begins_with("Your story"), "a new world has no records")
	check(WorldSimulation.later_phases(LAST_EVENING).size() == WorldSimulation.later_phases(100).size() + 1, "the calendar knows the evening")


## [param maps] maps for a club in the first event.
func _play(player_id: String, org_id: String, rating: float, maps: int, first_day: int = 30) -> void:
	for number: int in maps:
		repo.insert_sim_line(first_day + number, int(_series["id"]), "", number + 1, player_id, org_id, {"rounds": 20, "kills": roundi(rating * 15.0), "deaths": 14, "assists": 3, "damage": 1500,
			"kast_rounds": 14, "opening_kills": 2, "clutch_wins": 0, "rating": rating}, true)


func _table() -> Array[Dictionary]:
	var table: Array[Dictionary] = []
	for side: String in ["home_id", "away_id"]:
		table.append({"organisation_id": str(_series[side])})
	return table


func _test_event() -> void:
	section("The best of an event")
	var home := repo.roster(str(_series["home_id"]))
	var star := (home[0]["player"] as CareerRecords.PlayerRecord).id
	var third := ""
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if org.id != str(_series["home_id"]) and org.id != str(_series["away_id"]) and not repo.roster(org.id).is_empty():
			third = org.id
			break
	var elsewhere := (repo.roster(third)[0]["player"] as CareerRecords.PlayerRecord).id
	_play(star, str(_series["home_id"]), 1.4, 30)
	_play((home[1]["player"] as CareerRecords.PlayerRecord).id, str(_series["home_id"]), 1.1, 30)
	_play(elsewhere, third, 1.6, 4)
	_play((home[2]["player"] as CareerRecords.PlayerRecord).id, str(_series["home_id"]), 2.0, 1)
	var before := repo.reputation(star)
	check(SeasonAwards.after_event(repo, str(_series["competition_id"]), 1, "Test Cup", 1, _table(), 60), "an event ends")
	var given := repo.awards.of_player(star)
	check(given.size() == 1 and str(given[0]["kind"]) == SeasonAwards.EVENT and str(given[0]["competition_name"]) == str(_series["competition_name"]),
		"its best player comes from the final, over several maps")
	check(repo.reputation(star) > before, "and is better known for it")
	check(repo.life.memories_of(star).any(func(memory: Dictionary) -> bool: return str(memory["kind"]) == "prize"), "and remembers it")


func _test_year() -> void:
	section("The prizes of a year")
	var home := repo.roster(str(_series["home_id"]))
	var star := (home[0]["player"] as CareerRecords.PlayerRecord).id
	# The human played well too, but not as well.
	_play(me, str(_series["home_id"]), 1.3, 30)
	var lines := SeasonAwards.lines(repo, 1)
	check(lines.size() == 3 and str(lines[0]["player_id"]) == star and str(lines[1]["player_id"]) == me, "a season's worth of maps counts, humans included")
	check(SeasonAwards.yearly(repo, LAST_EVENING, _dice), "the last evening of the year")
	var kinds: Dictionary[String, String] = {}
	for award: Dictionary in repo.awards.of_year(1):
		if str(award["kind"]) != SeasonAwards.TEAM and award["player_id"] != null:
			kinds[str(award["kind"])] = str(award["player_id"])
	check(kinds.get(SeasonAwards.PLAYER, "") == star, "the best player of the year is named")
	check(repo.awards.of_player(me).any(func(award: Dictionary) -> bool: return str(award["kind"]) == SeasonAwards.TEAM), "the human is in the team of the year")
	check(repo.news_on(LAST_EVENING, WorldSimulation.HEADLINE, true).any(func(story: Dictionary) -> bool: return str(story["human_id"]) == me), "and hears of it")


func _test_records() -> void:
	section("Records and careers")
	check(repo.awards.best_ratings(20, 5).size() == 3 and int(repo.awards.best_maps(1)[0]["kills"]) == 30, "the best careers and the best map are found")
	check(repo.awards.most_kills(1)[0]["player_id"] == repo.awards.best_ratings(20, 1)[0]["player_id"], "and the most kills")
	repo.add_honour(me, str(_series["competition_id"]), 1, 1, str(_series["home_id"]))
	check(repo.awards.most_titles(3).size() == 1 and repo.awards.most_titles(3)[0]["player_id"] == me, "titles are counted")
	_play(me, str(_series["away_id"]), 0.9, 5, GameDate.DAYS_PER_YEAR + 10)
	var seasons := repo.awards.seasons_of(me)
	check(seasons.size() == 2 and int(seasons[0]["year_index"]) == 1 and int(seasons[1]["maps"]) == 30, "a career is told year by year")
	repo.add_player_money(me, 500, 20, "salary", "January")
	check(repo.awards.earnings_of(me).get(0, 0) == 500, "with what it paid")
	var line := CareerProfilePage.career_line(repo, me)
	check(line.contains("35 maps") and line.contains("1 title ") and line.contains("prize"), "and in one line (%s)" % line)


func _test_pages(app: Node) -> void:
	section("On the pages")
	app.call("go_to", &"career_hub")
	await wait_frames(4)
	var hub := tree.current_scene
	for route: Array in [[&"hall", {"year": 1}, "PRIZES OF YEAR 1"], [&"hall", {"tab": "records"}, "MOST KILLS ON ONE MAP"], [&"player", {"player_id": me, "tab": "career"}, "YEAR BY YEAR"], [&"player", {"player_id": me}, "PRIZES"],
			[&"profile", {}, "YOUR CAREER SO FAR"]]:
		hub.call("navigate", route[0], route[1])
		await wait_frames(2)
		var text := "\n".join((hub.get("current_page") as Node).find_children("*", "Label", true, false).map(func(node: Node) -> String: return (node as Label).text)).to_upper()
		check(text.contains(str(route[2])), "%s shows %s" % [route[0], str(route[2]).to_lower()])


func _clean(path: String) -> void:
	for file: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	for folder: String in DirAccess.get_directories_at(path):
		_clean(path.path_join(folder))
	DirAccess.remove_absolute(path)
