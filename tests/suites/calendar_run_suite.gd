extends TestSuite
## Moving the career on from the Career Hub: Continue on the Calendar page and in the top bar, holidays,
## the days shown on the calendar overlay, and stopping them.

const TEST_ROOT: String = "user://tests/calendar_run"
const PROFILE: Dictionary = {"first_name": "Rowan", "last_name": "Tide", "nickname": "Fathom",
	"nation_id": "ie", "preferred_role": &"rifler", "difficulty": &"standard", "age": 19}


func suite_name() -> String:
	return "Continue and Holiday (Milestone 14)"


func run() -> void:
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	_clean(ProjectSettings.globalize_path(TEST_ROOT))
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	await _test_hub(app)
	app.call("close_career")
	app.set("career_saves", original)
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _test_hub(app: Node) -> void:
	section("News and Continue on the Calendar page")
	var problem: String = app.call("new_career", "Calendar tests", PROFILE)
	check(problem.is_empty(), "creates a disposable career (%s)" % problem)
	if not problem.is_empty():
		return
	var repo := (app.get("career") as CareerSession).repo
	var dice := RandomNumberGenerator.new()
	dice.seed = 77
	check(CareerCalendar.advance_to(repo, 40, dice), "the season gets going")
	app.call("open_career_hub")
	await wait_frames(3)
	var hub := tree.current_scene
	hub.call("show_page", &"news")
	await wait_frames(1)
	var news_page := hub.get("current_page") as CareerNewsPage
	check(news_page != null, "the hub has a News page")
	hub.call("show_page", &"calendar")
	await wait_frames(1)
	var page := hub.get("current_page") as CareerCalendarPage
	check(page != null and page.continue_button != null and page.advance_button != null,
		"the Calendar page offers Next day and Continue")
	if page == null:
		return
	var before_day := repo.current_day()
	var outcome := page.continue_on()
	check(bool(outcome["ok"]) and repo.current_day() == before_day + int(outcome["days"]), "Continue moves the open career on")
	await wait_frames(1)
	check(page.status_label.text.contains(str(outcome["reason"])), "the page says why it stopped")

	section("Top bar: Continue and Holiday")
	var human_id := (app.get("career") as CareerSession).human_player_id
	var top_day := repo.current_day()
	var top := hub.call("continue_on") as Dictionary
	check(repo.current_day() == top_day + int(top["days"]) and not (hub.get("status_label") as Label).text.is_empty(),
		"the top-bar Continue moves the career on and says why it stopped")
	var week_start := repo.current_day()
	var week := hub.call("go_on_holiday", 7, false) as Dictionary
	check(int(week["days"]) <= 7 and repo.current_day() == week_start + int(week["days"])
		and (int(week["days"]) == 7 or repo.pending_fixture(human_id) != null),
		"a one-week holiday runs seven days unless your match stops it (%s)" % week["reason"])
	var inbox_start := repo.current_day()
	repo.add_news(inbox_start + 4, "world", WorldSimulation.HEADLINE, "Something the holiday should stop for.")
	var inbox := CareerCalendar.holiday(repo, human_id, 0, false)
	var stopped_on := repo.news_on(repo.current_day(), WorldSimulation.HEADLINE)
	check(int(inbox["days"]) > 0 and repo.current_day() - inbox_start <= CareerCalendar.HOLIDAY_INBOX_LIMIT
		and (not stopped_on.is_empty() or str(inbox["reason"]).contains(CareerCalendar.MATCH_DAY)),
		"a holiday until the next inbox message stops on a headline (%s)" % inbox["reason"])
	var year_end := GameDate.make(GameDate.year_of(repo.current_day()) + 1, 1, 1) - 1
	var to_year_end := CareerCalendar.holiday(repo, human_id, -1, false)
	check(repo.current_day() == year_end or str(to_year_end["reason"]).contains(CareerCalendar.MATCH_DAY),
		"a holiday to the end of the year lands on 31 December (%s)" % GameDate.format(repo.current_day()))

	section("Days shown on the calendar overlay")
	var overlays: Array[Node] = []
	var spot := func(node: Node) -> void:
		if node is CareerCalendarOverlay:
			overlays.append(node)
	hub.child_entered_tree.connect(spot)
	var shown_start := repo.current_day()
	var run := app.call("begin_holiday", 3, false) as CalendarRun
	var shown: Dictionary = await CareerCalendarOverlay.play(hub, run)
	hub.child_entered_tree.disconnect(spot)
	check(overlays.size() == 1, "a holiday plays its days on the calendar overlay")
	check(int(shown["days"]) == repo.current_day() - shown_start and (int(shown["days"]) == 3 or repo.pending_fixture(human_id) != null),
		"and runs the same days as without it (%s)" % shown["reason"])
	await wait_frames(2)
	check(overlays.size() == 1 and not is_instance_valid(overlays[0]),
		"the overlay goes away when the days are done")
	var stop_start := repo.current_day()
	var stopping := app.call("begin_holiday", 30, false) as CalendarRun
	stopping.step()
	stopping.stop_requested = true
	stopping.run_all()
	check(int(stopping.outcome["days"]) == repo.current_day() - stop_start and repo.current_day() - stop_start <= 1
		and str(stopping.outcome["reason"]).contains(CalendarRun.STOPPED), "Stop ends a run after the day being played")
	app.call("finish_calendar_run", stopping)
	var refused := CalendarRun.refused("why not", false)
	check(refused.is_finished() and not refused.step() and not bool(refused.outcome["ok"]), "a run that cannot start is over before it begins")


func _clean(folder: String) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for child: String in dir.get_directories():
		_clean(folder.path_join(child))
	DirAccess.remove_absolute(folder)
