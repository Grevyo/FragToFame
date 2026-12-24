extends TestSuite
## Achievements of players and managers, and the guide to the career.

const TEST_ROOT: String = "user://tests/achievements"
const PLAYER: Dictionary = {"first_name": "Alex", "last_name": "Reed", "nickname": "Reedy", "nation_id": "gb",
	"preferred_role": &"rifler", "difficulty": &"standard", "age": 20}

var _dice := RandomNumberGenerator.new()


func suite_name() -> String:
	return "Achievements and the guide"


func run() -> void:
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	_dice.seed = 4
	_test_lists()
	_test_guide()
	var problem: String = app.call("new_career", "Deeds", PLAYER)
	check(problem.is_empty(), "a career starts (%s)" % problem)
	if problem.is_empty():
		_test_player((app.get("career") as CareerSession))
		await _test_pages(app)
	app.call("close_career")
	app.set("career_saves", original)
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _test_lists() -> void:
	section("The lists")
	for manager: bool in [false, true]:
		var ids: Dictionary[String, bool] = {}
		var groups: Array[String] = []
		var closed := true
		for entry: Dictionary in Achievements.list(manager):
			ids[str(entry["id"])] = true
			if groups.is_empty() or groups[-1] != str(entry["group"]):
				closed = closed and not groups.has(str(entry["group"]))
				groups.append(str(entry["group"]))
		check(ids.size() == Achievements.list(manager).size() and closed, "every id is used once and groups stay together (%d)" % ids.size())


func _test_guide() -> void:
	section("The guide")
	for manager: bool in [false, true]:
		var pages: Dictionary[StringName, int] = {}
		for topic: Dictionary in CareerGuide.topics(manager):
			for page: StringName in topic["pages"]:
				pages[page] = pages.get(page, 0) + 1
		check(pages.values().all(func(count: int) -> bool: return count == 1), "every page has one topic")
	check(CareerGuide.for_page(&"home", false) == "start_player" and CareerGuide.for_page(&"home", true) == "start_manager", "players and managers read different things")
	check(CareerGuide.search(false, "sponsor").size() >= 1 and CareerGuide.search(false, "xyzzy").is_empty() and CareerGuide.search(true, "").size() == CareerGuide.topics(true).size(), "it can be searched")


func _test_player(session: CareerSession) -> void:
	section("Reached and kept")
	var repo := session.repo
	var me := session.human_player_id
	var day := repo.current_day()
	check(Achievements.daily(repo, day, _dice) and repo.social.achieved(me).is_empty(), "a new career has none")
	repo.social.set_fans(me, day, 20000, "")
	check(Achievements.daily(repo, day, _dice) and repo.social.achieved(me).keys() == ["fans_10k"], "ten thousand fans are one")
	check(str(repo.news(1)[0]["headline"]).contains("A name"), "and it is told")
	repo.social.set_fans(me, day, 50, "")
	var stories := repo.news(50).size()
	check(Achievements.daily(repo, day + 1, _dice) and repo.social.achieved(me)["fans_10k"] == day and repo.news(50).size() == stories, "it stays, and is told once")
	var facts := Achievements.facts(repo, me, false)
	for entry: Dictionary in Achievements.list(false):
		check(facts.has(str(entry["fact"])), "%s is counted" % entry["fact"])
	var staff := str((repo.world.staff_at(str((repo.organisations()[0]["organisation"] as CareerRecords.OrganisationRecord).id))[0] as Dictionary)["id"])
	var led := Achievements.facts(repo, staff, true)
	for entry: Dictionary in Achievements.list(true):
		check(led.has(str(entry["fact"])), "%s is counted for managers" % entry["fact"])


func _test_pages(app: Node) -> void:
	section("In the hub")
	app.call("open_career_hub")
	await wait_frames(4)
	var hub := tree.get_first_node_in_group(&"career_hub")
	hub.call("navigate", &"achievements")
	await wait_frames(2)
	check(hub.get("current_page") is CareerAchievementsPage, "achievements have a page")
	hub.call("navigate", &"matchmaking")
	await wait_frames(2)
	(hub.get("guide_button") as Button).pressed.emit()
	await wait_frames(2)
	var page := hub.get("current_page") as CareerGuidePage
	check(page != null and str(page.args["topic"]) == "matchmaking", "the question mark opens the topic of the page")
	hub.call("navigate", &"guide")
	await wait_frames(2)
	page = hub.get("current_page") as CareerGuidePage
	page.search_edit.text = "sponsor"
	page.search_edit.text_changed.emit("sponsor")
	check(not (hub.get("guide_button") as Button).visible and page.search_edit != null, "the whole guide has a search")


func _clean(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for folder: String in dir.get_directories():
		_clean(path.path_join(folder))
	DirAccess.remove_absolute(path)
