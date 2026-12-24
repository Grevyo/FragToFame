extends TestSuite
## Finding and looking back: the search in the top bar, the filters for players, news by topic, the team of the week and the year in review.

const TEST_ROOT: String = "user://tests/looking_up"
const PROFILE: Dictionary = {"first_name": "Alex", "last_name": "Reed", "nickname": "Reedy", "nation_id": "gb",
	"preferred_role": &"rifler", "difficulty": &"standard", "age": 24}

var repo: CareerRepository
var _dice := RandomNumberGenerator.new()


func suite_name() -> String:
	return "Search, filters, the team of the week and the year in review"


func run() -> void:
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	_dice.seed = 6
	_test_fit()
	var problem: String = app.call("new_career", "Look", PROFILE)
	check(problem.is_empty(), "a career starts (%s)" % problem)
	if problem.is_empty():
		var session := app.get("career") as CareerSession
		repo = session.repo
		_test_search()
		_test_filters()
		check(CareerCalendar.advance_to(repo, 42, _dice), "six weeks pass")
		_test_week()
		_test_news()
		_test_review(session)
		await _test_hub(app)
	app.call("close_career")
	app.set("career_saves", original)
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _test_fit() -> void:
	section("What fits")
	check(CareerSearch.how_well("Nova", "nova") == 4 and CareerSearch.how_well("Novak", "nova") == 3 and CareerSearch.how_well("Team Nova", "nova") == 2
		and CareerSearch.how_well("Supernova", "nova") == 1 and CareerSearch.how_well("Vane", "nova") == 0, "whole names come before beginnings, words and the rest")


func _test_search() -> void:
	section("Search")
	var club := repo.organisations()[0]["organisation"] as CareerRecords.OrganisationRecord
	var found := CareerSearch.find(repo, club.name.to_upper())
	check(not found.is_empty() and str(found[0]["kind"]) == "club" and str((found[0]["args"] as Dictionary)["org_id"]) == club.id, "a club by its name, in any case")
	var player := repo.search_players({"limit": 1})[0]
	check(CareerSearch.find(repo, str(player["nickname"])).any(func(one: Dictionary) -> bool: return (one["args"] as Dictionary).get("player_id") == player["id"]), "a player by nickname")
	check(CareerSearch.find(repo, str(player["last_name"])).any(func(one: Dictionary) -> bool: return str(one["kind"]) == "player"), "or by surname")
	check(str(CareerSearch.find(repo, "argentina")[0]["route"]) == "nations", "a nation")
	check(CareerSearch.find(repo, "equinox").any(func(one: Dictionary) -> bool: return str(one["kind"]) == "competition"), "a competition")
	check(CareerSearch.find(repo, "a").is_empty() and CareerSearch.find(repo, "%%").is_empty() and CareerSearch.find(repo, "'; drop").is_empty(), "nonsense finds nothing")
	check(CareerSearch.find(repo, "er").size() == CareerSearch.MOST, "never more than fit on the screen")


func _test_filters() -> void:
	section("Filters")
	var today := repo.current_day()
	var young := repo.search_players({"day": today, "youngest": 20, "oldest": 23, "limit": 1000})
	check(not young.is_empty() and young.all(func(row: Dictionary) -> bool: return GameDate.age(int(row["birth_day"]), today) in [20, 21, 22, 23]), "by age (%d)" % young.size())
	var all := repo.search_players({"day": today, "limit": 5000})
	check(young.size() == all.filter(func(row: Dictionary) -> bool: return GameDate.age(int(row["birth_day"]), today) in [20, 21, 22, 23]).size(), "nobody of that age is missing")
	var polish := repo.search_players({"nation": "pl", "least_rating": 60, "limit": 1000})
	check(not polish.is_empty() and polish.all(func(row: Dictionary) -> bool: return str(row["nation_id"]) == "pl" and int(row["rating"]) >= 60), "by nation and level")
	var ending := repo.search_players({"day": today, "ends_by": today + 365, "sort": "contract", "limit": 1000})
	check(not ending.is_empty() and ending.all(func(row: Dictionary) -> bool: return row["end_day"] != null and int(row["end_day"]) <= today + 365)
		and int(ending[0]["end_day"]) <= int(ending[-1]["end_day"]), "by contracts that end, the first to end first")
	for sort: String in CareerRepository.PLAYER_SORTS:
		check(repo.search_players({"day": today, "sort": sort, "limit": 5}).size() == 5, "sorted by %s" % sort)
	check(repo.search_players({"sort": "drop table"}).is_empty(), "but only by what is known")


func _test_week() -> void:
	section("The team of the week")
	var day := repo.current_day()
	check(GameDate.weekday(WeekBest.last_monday(day)) == 0 and WeekBest.last_monday(day) + 7 <= day, "it is about a week that is over")
	var five_told := repo.news(1000).filter(func(story: Dictionary) -> bool: return str(story["headline"]).begins_with("Team of the week"))
	check(not five_told.is_empty() and five_told.all(func(story: Dictionary) -> bool: return GameDate.weekday(int(story["day"])) == 0), "Mondays name it (%d)" % five_told.size())
	if not five_told.is_empty():
		var five := SeasonAwards.best_five(WeekBest.lines(repo, WeekBest.last_monday(int(five_told[0]["day"]))))
		check(five.size() == 5 and five.all(func(line: Dictionary) -> bool: return int(line["maps"]) >= WeekBest.LEAST_MAPS), "five players who played enough")


func _test_news() -> void:
	section("News by topic")
	var staff := repo.news(50, 1, 0, ["staff"] as Array[String])
	check(staff.all(func(story: Dictionary) -> bool: return str(story["kind"]) == "staff"), "only the topic asked for")
	var first := repo.news(5)
	var second := repo.news(5, 1, 5)
	check(first.size() == 5 and second.size() == 5 and int(second[0]["id"]) < int(first[-1]["id"]), "older stories follow")


func _test_review(session: CareerSession) -> void:
	section("The year in review")
	var me := session.human_player_id
	check(YearReview.daily(repo, 365, _dice) and repo.awards.year_stories(me, 365, 5).size() == 1, "1 January says that it is there")
	check(YearReview.daily(repo, 366, _dice) and repo.awards.year_stories(me, 365, 5).size() == 1, "once")
	check(int(YearReview.player_year(repo, me, 1, OwnStatistics.matches(repo, me))["maps"]) == 0, "a year without a map is empty")
	var played: Dictionary = {}
	for entry: Dictionary in repo.organisations():
		var year := YearReview.club_year(repo, (entry["organisation"] as CareerRecords.OrganisationRecord).id, 1)
		if int(year["won"]) + int(year["lost"]) > int(played.get("won", 0)) + int(played.get("lost", 0)):
			played = year
	check(int(played.get("won", 0)) + int(played.get("lost", 0)) > 0 and int(played["position"]) > 0, "a club has its series and its place")
	var won := 0
	var lost := 0
	for entry: Dictionary in repo.organisations():
		var record := repo.awards.club_record((entry["organisation"] as CareerRecords.OrganisationRecord).id, 0, 364)
		won += int(record["won"])
		lost += int(record["lost"])
	check(won == lost and won > 0, "what some won others lost (%d)" % won)
	check(repo.awards.champions(1).all(func(row: Dictionary) -> bool: return not str(row["name"]).is_empty()), "champions have names")


func _test_hub(app: Node) -> void:
	section("In the hub")
	app.call("open_career_hub")
	await wait_frames(4)
	var hub := tree.get_first_node_in_group(&"career_hub")
	var edit := hub.get("search_edit") as LineEdit
	var results := hub.get("search_results") as VBoxContainer
	edit.grab_focus()
	edit.text = "hall of"
	edit.text_changed.emit(edit.text)
	await wait_frames(2)
	check(results.is_visible_in_tree() and results.get_child_count() >= 1, "typing shows what fits")
	edit.text_submitted.emit(edit.text)
	await wait_frames(3)
	check(hub.get("current_page_id") == &"hall" and not results.is_visible_in_tree() and edit.text.is_empty(), "Enter opens the first and closes the search")
	edit.text = "qqqq"
	edit.text_changed.emit(edit.text)
	await wait_frames(1)
	check(results.get_child_count() == 1 and results.get_child(0) is Label, "or says that there is nothing")
	hub.call("close_search")
	for page: Array in [[&"review", {}], [&"hall", {"tab": "week"}], [&"news", {"topic": 1}], [&"news", {"page": 1}]]:
		hub.call("navigate", page[0], page[1])
		await wait_frames(3)
		check(hub.get("current_page") is CareerPage, "%s opens %s" % page)
	hub.call("navigate", &"players", {})
	await wait_frames(3)
	var players := hub.get("current_page") as CareerPlayersPage
	players.role_option.select(2)
	players.role_option.item_selected.emit(2)
	check(players.result_count > 0 and players.filter()["role"] == String(CareerCatalog.ROLES[1]), "players can be filtered")
	hub.call("navigate", &"news", {})
	await wait_frames(3)
	hub.call("go_back")
	await wait_frames(3)
	check((hub.get("current_page") as CareerPlayersPage).role_option.selected == 2, "and the filter is still there afterwards")
	CareerPlayersPage.chosen = {}


func _clean(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for folder: String in dir.get_directories():
		_clean(path.path_join(folder))
	DirAccess.remove_absolute(path)
