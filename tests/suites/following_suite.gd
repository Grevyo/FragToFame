extends TestSuite
## Keeping an eye on players and clubs: following, notes, what is told about them, and the pages.

const TEST_ROOT: String = "user://tests/following"
const PLAYER: Dictionary = {"first_name": "Alex", "last_name": "Reed", "nickname": "Looker", "nation_id": "gb", "preferred_role": &"rifler", "difficulty": &"standard", "age": 18}
const MANAGER: Dictionary = {"career": "manager", "first_name": "Robin", "last_name": "Marsh", "nation_id": "gb", "background": "coach", "age": 38}


func suite_name() -> String:
	return "Following"


func run() -> void:
	section("Sums")
	check(Following.change(70, 74, false) == "+4" and Following.change(12, 15, true) == "-3" and Following.change(5, 5, false) == "" and Following.change(0, 8, true) == "", "better is plus, for places too")
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	for profile: Dictionary in [PLAYER, MANAGER]:
		var problem: String = app.call("new_career", "Follow %d" % profile.size(), profile)
		check(problem.is_empty(), "a career starts (%s)" % problem)
		if problem.is_empty():
			var session := app.get("career") as CareerSession
			await _test_following(session)
			await _test_pages(app, session)
		app.call("close_career")
	app.set("career_saves", original)
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _test_following(session: CareerSession) -> void:
	section("A manager" if session.is_manager() else "A player")
	var repo := session.repo
	var me := session.human_id()
	var star := str(repo.search_players({"ai_only": true, "limit": 1})[0]["id"])
	var club := (repo.organisations()[0]["organisation"] as CareerRecords.OrganisationRecord).id
	check(str(await session.act(&"follow", ["player", "ply_nobody"])) != "" and str(await session.act(&"follow", ["team", club])) != "", "only who exists")
	check(str(await session.act(&"follow", ["player", me])) != "", "not oneself")
	check(str(await session.act(&"follow", ["player", star])) == "" and str(await session.act(&"follow", ["club", club])) == "", "a player and a club")
	check(repo.social.follows(me).size() == 2 and int(repo.social.followed(me, star)["level"]) == repo.perceived_rating(star), "are kept with where they stood")
	check(str(await session.act(&"follow_note", [star, "  Sign him\none day " + "x".repeat(300)])) == "", "a note")
	var note := str(repo.social.followed(me, star)["note"])
	check(note.begins_with("Sign him one day") and note.length() == Following.NOTE_LENGTH, "is one short line")
	check(str(await session.act(&"follow_note", ["ply_nobody", "?"])) != "", "but not about strangers")
	repo.add_news(5, WorldSimulation.NEWS_PEOPLE, 1, "The star says hello.", star)
	repo.add_news(5, WorldSimulation.NEWS_PEOPLE, 1, "A secret for somebody else.", star, "", "somebody")
	var told := repo.social.news_of_followed(me, 50).map(func(story: Dictionary) -> String: return str(story["headline"]))
	check(told.has("The star says hello.") and not told.has("A secret for somebody else."), "their stories are found, private ones stay private")
	check(Following.situation(repo, repo.get_player(star), repo.active_contract(star).end_day - 10 if repo.active_contract(star) != null else 5) != "", "a contract that ends soon is pointed out")


func _test_pages(app: Node, session: CareerSession) -> void:
	var repo := session.repo
	var me := session.human_id()
	var star := str(repo.search_players({"ai_only": true, "limit": 1})[0]["id"])
	app.call("open_career_hub")
	await wait_frames(4)
	var hub := tree.get_first_node_in_group(&"career_hub")
	hub.call("navigate", &"following")
	await wait_frames(3)
	var page := hub.get("current_page") as CareerFollowingPage
	check(page != null and page.notes.size() == 2, "both are listed")
	page.notes[star].text = "Watch the final"
	page.notes[star].text_submitted.emit("Watch the final")
	await wait_frames(3)
	check(str(repo.social.followed(me, star)["note"]) == "Watch the final", "a note is kept with Enter")
	hub.call("navigate", &"player", {"player_id": star})
	await wait_frames(3)
	var button := _button(hub.get("current_page") as Node, "★ Following")
	check(button != null, "their page knows")
	button.pressed.emit()
	await wait_frames(4)
	check(repo.social.followed(me, star).is_empty() and _button(hub.get("current_page") as Node, "Follow") != null, "a press lets them go")
	var club := (repo.organisations()[0]["organisation"] as CareerRecords.OrganisationRecord).id
	hub.call("navigate", &"team", {"org_id": club})
	await wait_frames(3)
	check(_button(hub.get("current_page") as Node, "★ Following") != null, "a club's page too")
	check(str(await session.act(&"unfollow", [club])) == "", "and it can go")
	hub.call("navigate", &"following")
	await wait_frames(3)
	check((hub.get("current_page") as CareerFollowingPage).notes.is_empty(), "an empty list says what to do")


func _button(root: Node, text: String) -> Button:
	for found: Node in root.find_children("*", "Button", true, false):
		if (found as Button).text == text:
			return found as Button
	return null


func _clean(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for folder: String in dir.get_directories():
		_clean(path.path_join(folder))
	DirAccess.remove_absolute(path)
