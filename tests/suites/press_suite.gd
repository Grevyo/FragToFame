extends TestSuite
## Rivalries between clubs, the interviews humans give, and what people make of them.

const TEST_ROOT: String = "user://tests/press"
const PROFILE: Dictionary = {"first_name": "Ilse", "last_name": "Marsh", "nickname": "Wren",
	"nation_id": "nl", "preferred_role": &"rifler", "difficulty": &"standard", "age": 20}


func suite_name() -> String:
	return "Rivalries and interviews"


func run() -> void:
	_test_heat()
	_test_reactions()
	_test_nerves()
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	_clean(ProjectSettings.globalize_path(TEST_ROOT))
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	await _test_player(app)
	app.call("close_career")
	await _test_manager(app)
	app.call("close_career")
	app.set("career_saves", original)
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _meetings(count: int, length: int, close: bool, wins: int, day: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for index: int in count:
		found.append({"scheduled_day": day, "won": 1 if index < wins else 0, "close": 1 if close else 0, "length": length, "at_venue": 0})
	return found


func _test_heat() -> void:
	section("What makes a rivalry")
	var none: Array[Dictionary] = []
	check(Rivalries.heat(none, 5, 1.0, 100) == 0, "clubs that never met are no rivals, whatever is said")
	var even := Rivalries.heat(_meetings(6, 3, true, 3, 100), 0, 1.0, 100)
	check(even >= Rivalries.RIVALS and Rivalries.heat(_meetings(2, 3, false, 1, 100), 0, 1.0, 100) < Rivalries.RIVALS, "six close series make one, two do not (%d)" % even)
	check(Rivalries.heat(_meetings(6, 3, true, 6, 100), 0, 1.0, 100) < even, "a one-sided history is less of one")
	check(Rivalries.heat(_meetings(6, 5, true, 3, 100), 0, 1.0, 100) > even and Rivalries.heat(_meetings(6, 1, true, 3, 100), 0, 1.0, 100) < even, "big series count for more")
	check(Rivalries.heat(_meetings(6, 3, true, 3, 100), 3, 1.0, 100) > even and Rivalries.heat(_meetings(6, 3, true, 3, 100), 0, Rivalries.SAME_CITY, 100) > even,
		"harsh words and a shared city stoke it")
	check(Rivalries.heat(_meetings(6, 3, true, 3, 100), 0, 1.0, 100 + Rivalries.MEMORY_DAYS / 2) < even
		and Rivalries.heat(_meetings(6, 3, true, 3, 100), 0, 1.0, 100 + Rivalries.MEMORY_DAYS) == 0, "and it fades when they stop meeting")
	check(Rivalries.refusal({"loyalty": 18}, 90) > Rivalries.refusal({"loyalty": 4}, 90) and Rivalries.refusal({"loyalty": 18}, 30) == 0.0,
		"loyal players mind joining a rival, nobody minds joining a stranger")


func _average(person: Dictionary, tone: String, good: bool) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var total := 0
	for index: int in 200:
		total += PressRoom.reaction(person, tone, good, rng)
	return total / 200.0


func _test_reactions() -> void:
	section("Who likes which words")
	var star := {"ego": 18, "temperament": 10, "professionalism": 8, "sociability": 9}
	var glue := {"ego": 4, "temperament": 12, "professionalism": 12, "sociability": 18}
	var hothead := {"ego": 10, "temperament": 3, "professionalism": 8, "sociability": 10}
	var pro := {"ego": 9, "temperament": 14, "professionalism": 19, "sociability": 10}
	check(_average(star, "brash", true) > 2.0 and _average(glue, "brash", true) < -2.0, "a big ego enjoys a boast, a modest teammate does not")
	check(_average(glue, "humble", true) > _average(star, "humble", true), "credit for the team suits the social ones")
	check(_average(pro, "measured", false) > _average(hothead, "measured", false), "professionals like calm words")
	check(_average(pro, "fiery", false) > 0.0 and _average(hothead, "fiery", false) < -3.0, "criticism after a defeat spurs a professional and hurts a volatile one")
	check(_average(hothead, "fiery", true) > 1.0, "who likes a fight likes a jab at the opponent")
	for topic: String in PressRoom.QUESTIONS:
		check(PressRoom.TONES.all(func(tone: String) -> bool: return PressRoom.QUESTIONS[topic].has(tone)), "every way to answer: %s" % topic)


func _test_nerves() -> void:
	section("In the match")
	var engine := MatchEngine.new(RandomNumberGenerator.new())
	var player := MatchEngine.SimPlayer.new()
	player.skills[&"composure"] = 35
	var calm := engine.nerves(player, false)
	engine.rivalry = 0.9
	check(calm == 0.0 and engine.nerves(player, false) > 0.0, "a rival makes nervous players nervous in every round")


## Books and stores a series between two clubs in a season both of them play.
func _series(repo: CareerRepository, season: Dictionary, round_number: int, home: String, away: String, score: Vector2i, length: int = 3) -> void:
	var day := repo.current_day()
	repo.insert_league_fixtures(str(season["competition_id"]), int(season["season_year"]), [{"round_number": round_number, "scheduled_day": day,
		"home_id": home, "away_id": away, "series_length": length}] as Array[Dictionary])
	var id := int(repo.db.scalar("SELECT MAX(id) FROM league_fixture;", [], 0))
	repo.store_league_score(id, score.x, score.y)
	var rng := RandomNumberGenerator.new()
	rng.seed = round_number
	WorldSimulation.apply_series(repo, home, away, score, length, 2, day, rng)


## Two clubs of one season, the first of which has no other question open.
func _pair(repo: CareerRepository) -> Dictionary:
	var season := repo.db.row("SELECT * FROM league_season ORDER BY (SELECT COUNT(*) FROM league_entrant e WHERE e.competition_id = league_season.competition_id) DESC LIMIT 1;")
	var entrants := repo.league_entrants(str(season["competition_id"]), int(season["season_year"]))
	return {"season": season, "own": str(entrants[0]["organisation_id"]), "other": str(entrants[1]["organisation_id"])}


func _headlines(repo: CareerRepository) -> Array:
	return repo.db.rows("SELECT headline FROM world_news ORDER BY id;").map(func(row: Dictionary) -> String: return str(row["headline"]))


func _test_player(app: Node) -> void:
	section("A professional and the press")
	var problem: String = app.call("new_career", "Press tests", PROFILE)
	check(problem.is_empty(), "creates a disposable career (%s)" % problem)
	if not problem.is_empty():
		return
	var session := app.get("career") as CareerSession
	var repo := session.repo
	var me := session.human_player_id
	var pair := _pair(repo)
	var own := str(pair["own"])
	var other := str(pair["other"])
	for member: Dictionary in repo.roster(own):
		if not (member["contract"] as CareerRecords.ContractRecord).is_substitute:
			repo.end_contract((member["contract"] as CareerRecords.ContractRecord).id, "terminated", 0)
			break
	var contract := CareerRecords.ContractRecord.new()
	contract.id = "con_press_test"
	contract.player_id = me
	contract.organisation_id = own
	contract.role = &"rifler"
	contract.start_day = 0
	contract.end_day = 700
	check(repo.sign_contract(contract), "the test human joins a club")
	check(PressRoom.waiting(repo, me).is_empty() and Rivalries.of(repo, own, repo.current_day()).is_empty(), "nobody asks anything and there are no rivals yet")
	for index: int in 8:
		_series(repo, pair["season"], 101 + index, own, other, Vector2i(2, 1) if index % 2 == 0 else Vector2i(1, 2))
	var rivals := Rivalries.of(repo, own, repo.current_day())
	check(rivals.size() == 1 and str(rivals[0]["organisation_id"]) == other and int(rivals[0]["won"]) == 4 and int(rivals[0]["lost"]) == 4, "eight close series make rivals")
	check(_headlines(repo).filter(func(text: String) -> bool: return text.contains("real rivalry")).size() == 1, "and that is news once")
	var question := PressRoom.waiting(repo, me)
	check(not question.is_empty() and str(question["question"]).contains(repo.get_organisation(other).name) and (question["answers"] as Dictionary).size() == 4,
		"the press ask about it (%s)" % question.get("question", ""))
	if question.is_empty():
		return
	var asked := int(repo.db.scalar("SELECT COUNT(*) FROM press_question;", [], 0))
	check(asked == 1, "once, not after every series")

	app.call("open_career_hub")
	await wait_frames(3)
	var hub := tree.current_scene
	var shown := func(text: String) -> bool: return hub.find_children("*", "Button", true, false).any(func(node: Node) -> bool: return (node as Button).text == text)
	check(shown.call("Talk big") and shown.call("No comment"), "Home shows the question and the ways to answer")
	hub.call("navigate", &"team", {"org_id": own})
	await wait_frames(1)
	check(hub.find_children("*", "Label", true, false).any(func(node: Node) -> bool: return ["Rivals", "Bitter rivals"].has((node as Label).text)), "the club page lists the rival")

	var id := int(question["id"])
	check(str(await session.act(&"interview", [id + 1, "humble"])) != "" and str(await session.act(&"interview", [id, "shouting"])) != "", "only that question, only those answers")
	var bonds_before := repo.relationships().duplicate()
	var heat_before := Rivalries.between(repo, own, other, repo.current_day())
	check(str(await session.act(&"interview", [id, "brash"])).is_empty() and PressRoom.waiting(repo, me).is_empty(), "talking big is an answer")
	check(repo.relationships() != bonds_before, "teammates feel something about it")
	check(Rivalries.between(repo, own, other, repo.current_day()) > heat_before, "the rivalry gets hotter")
	check(_headlines(repo).any(func(text: String) -> bool: return text.begins_with("Your interview:")), "and you hear how it went down")
	check(str(await session.act(&"interview", [id, "humble"])) != "", "nobody answers twice")
	var reputation := repo.reputation(me)
	_series(repo, pair["season"], 120, own, other, Vector2i(0, 2))
	check(repo.reputation(me) < reputation and _headlines(repo).any(func(text: String) -> bool: return text.contains("quoted everywhere")), "losing after a boast costs you")
	reputation = repo.reputation(me)
	_series(repo, pair["season"], 121, own, other, Vector2i(0, 2))
	check(repo.reputation(me) == reputation, "but only once")
	PressRoom.after_title(repo, own, other, repo.current_day())
	question = PressRoom.waiting(repo, me)
	check(str(question.get("topic", "")) == "title" and str(await session.act(&"interview", [int(question["id"]), PressRoom.DECLINED])).is_empty()
		and PressRoom.waiting(repo, me).is_empty(), "a title brings them back, and nobody has to talk")
	var today := repo.current_day()
	var season := pair["season"] as Dictionary
	repo.insert_league_fixtures(str(season["competition_id"]), int(season["season_year"]), [{"round_number": 130, "scheduled_day": today + PressRoom.DAYS_BEFORE,
		"home_id": other, "away_id": own, "series_length": 3}] as Array[Dictionary])
	check(PressRoom.before_matches(repo, today) and PressRoom.waiting(repo, me).is_empty(), "two days before a rival they would ask, but not so soon again")
	repo.db.execute("UPDATE press_question SET day = day - 100;")
	check(PressRoom.before_matches(repo, today) and str(PressRoom.waiting(repo, me).get("topic", "")) == "before_rival", "after some peace they do")
	check(int(PressRoom.waiting(repo, me).get("expires_day", 0)) == today + 1, "and they leave before the match")
	check(CalendarRun.news_for(repo, me, today + 1) != CalendarRun.PRESS and [CalendarRun.PRESS, CareerCalendar.MATCH_DAY].has(CalendarRun.news_for(repo, me, today)),
		"Continue stops the morning they come, and not again (%s)" % CalendarRun.news_for(repo, me, today))
	check(PressRoom.before_matches(repo, today) and int(repo.db.scalar("SELECT COUNT(*) FROM press_question WHERE topic = 'before_rival';", [], 0)) == 1, "one question is enough")


func _test_manager(app: Node) -> void:
	section("A manager and the press")
	app.call("go_to", &"career_select")
	await wait_frames(3)
	var form := tree.current_scene
	(form.get("kind_option") as OptionButton).select(1)
	form.call("_show_kind")
	(form.get("first_name_edit") as LineEdit).text = "Robin"
	(form.get("last_name_edit") as LineEdit).text = "Marsh"
	(form.get("career_name_edit") as LineEdit).text = "Press bench"
	(form.get("club_option") as OptionButton).select(12)
	var problem: String = form.call("create_career")
	check(problem.is_empty(), "creates a disposable manager career (%s)" % problem)
	if not problem.is_empty():
		return
	await wait_frames(3)
	var session := app.get("career") as CareerSession
	var repo := session.repo
	var me := session.human_manager_id
	var own := session.club_id()
	var other := ""
	for entry: Dictionary in repo.organisations():
		if (entry["organisation"] as CareerRecords.OrganisationRecord).id != own:
			other = (entry["organisation"] as CareerRecords.OrganisationRecord).id
			break
	PressRoom.after_title(repo, own, other, repo.current_day())
	var question := PressRoom.waiting(repo, me)
	check(not question.is_empty(), "managers are asked too")
	if question.is_empty():
		return
	var moods := repo.people().values().map(func(person: Dictionary) -> int: return int(person["happiness"]))
	check(str(await session.act(&"interview", [int(question["id"]), "brash"])).is_empty()
		and repo.people().values().map(func(person: Dictionary) -> int: return int(person["happiness"])) != moods, "their players take it to heart, each in their way")
	app.call("open_career_hub")
	await wait_frames(3)
	check(tree.current_scene.get("current_page") is CareerManagerHomePage, "and the manager's home still opens")


func _clean(folder: String) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for child: String in dir.get_directories():
		_clean(folder.path_join(child))
	DirAccess.remove_absolute(folder)
