extends TestSuite
## What a human wants from a year: offers, choosing, reaching and the page.

const TEST_ROOT: String = "user://tests/goals"
const PLAYER: Dictionary = {"first_name": "Alex", "last_name": "Reed", "nickname": "Goalie", "nation_id": "gb", "preferred_role": &"rifler", "difficulty": &"standard", "age": 18}
const MANAGER: Dictionary = {"career": "manager", "first_name": "Robin", "last_name": "Marsh", "nation_id": "gb", "background": "coach", "age": 38}

var _dice := RandomNumberGenerator.new()


func suite_name() -> String:
	return "Goals for a year"


func run() -> void:
	_dice.seed = 5
	_test_sums()
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	for profile: Dictionary in [PLAYER, MANAGER]:
		var problem: String = app.call("new_career", "Goals %d" % profile.size(), profile)
		check(problem.is_empty(), "a career starts (%s)" % problem)
		if problem.is_empty():
			var session := app.get("career") as CareerSession
			if session.is_manager():
				await _test_manager(session)
			else:
				await _test_player(session)
				await _test_page(app, session)
		app.call("close_career")
	app.set("career_saves", original)
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _test_sums() -> void:
	section("Sums")
	check(YearGoals.rounded(1234) == 1200 and YearGoals.rounded(987654) == 990000 and YearGoals.rounded(7) == 7, "round numbers")
	var place := {"id": "rank", "target": 10.0}
	check(YearGoals.is_met(place, 7) and not YearGoals.is_met(place, 12) and not YearGoals.is_met(place, 0), "a place is better the lower it is, and unranked is none")
	var wins := {"id": "wins", "target": 20.0}
	check(YearGoals.is_met(wins, 20) and not YearGoals.is_met(wins, 19) and is_equal_approx(YearGoals.share(wins, 5), 0.25), "the rest count upwards")


func _test_player(session: CareerSession) -> void:
	section("A player")
	var repo := session.repo
	var me := session.human_id()
	var ids := YearGoals.offers(repo, me, false).map(func(goal: Dictionary) -> String: return str(goal["id"]))
	check(ids.has("club") and ids.has("elo") and not ids.has("titles"), "without a club, a club is a goal and titles are not")
	check(str(await session.act(&"goal", ["moon"])) != "", "only what is offered")
	for id: String in ["club", "elo", "wins"]:
		check(str(await session.act(&"goal", [id])) == "", "chosen: %s" % id)
	check(str(await session.act(&"goal", ["fans"])) != "", "three are enough")
	check(str(await session.act(&"drop_goal", ["wins"])) == "" and repo.social.goals(me, 1).size() == 2, "one can be dropped")
	var monday := 7
	while GameDate.weekday(monday) != 0:
		monday += 1
	repo.db.execute("UPDATE year_goal SET target = 1 WHERE id = 'elo';")
	check(YearGoals.daily(repo, monday + 1, _dice) and int(_goal(repo, me, "elo")["reached_day"]) < 0, "nothing on a Tuesday")
	check(YearGoals.daily(repo, monday, _dice), "Monday")
	check(int(_goal(repo, me, "elo")["reached_day"]) == monday and int(_goal(repo, me, "club")["reached_day"]) < 0, "what is reached is reached, the rest is open")
	check(int(repo.db.scalar("SELECT COUNT(*) FROM world_news WHERE headline LIKE 'You have done what you set out%ELO%';", [], 0)) == 1, "and it is told once")
	check(str(await session.act(&"drop_goal", ["elo"])) != "", "a goal that was reached stays")


func _goal(repo: CareerRepository, human: String, id: String) -> Dictionary:
	for goal: Dictionary in repo.social.goals(human, 1):
		if str(goal["id"]) == id:
			return goal
	return {}


func _test_manager(session: CareerSession) -> void:
	section("A manager")
	var repo := session.repo
	var me := session.human_id()
	check(YearGoals.offers(repo, me, true).size() == 1 and str(await session.act(&"goal", ["club"])) == "", "first of all a club")
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if org.tier == 2 and repo.transaction(func() -> bool: return HumanManager.take_charge(repo, me, org.id, 3000, 900, _dice)):
			break
	var goal := _goal(repo, me, "club")
	check(YearGoals.is_met(goal, YearGoals.value(repo, me, true, goal)), "in charge, it is met")
	var offers := YearGoals.offers(repo, me, true)
	check(offers.size() >= 4, "a club brings goals of its own (%d)" % offers.size())
	for offer: Dictionary in offers:
		offer["year"] = 1
		check(is_finite(YearGoals.value(repo, me, true, offer)), "%s can be measured" % offer["id"])
	check(str(await session.act(&"goal", ["win_rate"])) == "", "win six in ten")
	repo.db.execute("UPDATE year_goal SET target = 0 WHERE id = 'win_rate';")
	var monday := 7
	while GameDate.weekday(monday) != 0:
		monday += 1
	check(YearGoals.daily(repo, monday, _dice) and int(_goal(repo, me, "win_rate")["reached_day"]) < 0, "a share is not decided in January")
	check(YearGoals.daily(repo, 364, _dice) and int(_goal(repo, me, "win_rate")["reached_day"]) == 364, "but on 31 December")


func _test_page(app: Node, session: CareerSession) -> void:
	section("The page")
	app.call("open_career_hub")
	await wait_frames(4)
	var hub := tree.get_first_node_in_group(&"career_hub")
	hub.call("navigate", &"review")
	await wait_frames(3)
	var page := hub.get("current_page") as CareerReviewPage
	check(page != null and page.goal_buttons.has("fans"), "goals are on offer")
	page.goal_buttons["fans"].pressed.emit()
	await wait_frames(4)
	check(not _goal(session.repo, session.human_id(), "fans").is_empty(), "a press chooses one")


func _clean(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for folder: String in dir.get_directories():
		_clean(path.path_join(folder))
	DirAccess.remove_absolute(path)
