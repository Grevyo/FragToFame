extends TestSuite
## The time of day in a career: Continue moves through the hours and stops when something comes in, matches take
## hours instead of a day, and what is booked waits for its time.

const TEST_ROOT: String = "user://tests/career_clock"
const PROFILE: Dictionary = {"first_name": "Alex", "last_name": "Reed", "nickname": "Reedy", "nation_id": "gb",
	"preferred_role": &"rifler", "difficulty": &"standard", "age": 19}

var _dice := RandomNumberGenerator.new()


func suite_name() -> String:
	return "Career clock"


func run() -> void:
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	_dice.seed = 12
	_test_rules()
	var problem: String = app.call("new_career", "Clock", PROFILE)
	check(problem.is_empty(), "a career starts (%s)" % problem)
	if problem.is_empty():
		var session := app.get("career") as CareerSession
		_test_messages(session.repo, session.human_player_id)
		_test_matches(session.repo, session.human_player_id)
		_test_booked(session.repo, session.human_player_id)
		_test_night(session.repo, session.human_player_id)
		await _test_hub(app, session)
	app.call("close_career")
	app.set("career_saves", original)
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _test_rules() -> void:
	section("What takes how long")
	check(MatchTimes.end_of(Vector2i(3, 18 * 60), 10) == Vector2i(3, 18 * 60 + 30), "ten rounds and getting ready take half an hour")
	check(MatchTimes.end_of(Vector2i(3, 23 * 60 + 50), 10) == Vector2i(4, 20), "a late match ends after midnight")
	check(CareerOffers.trial_time(Vector2i(3, 14 * 60 + 5)) == Vector2i(3, 15 * 60 + 30), "a trial is later the same day")
	check(CareerOffers.trial_time(Vector2i(3, 21 * 60)) == Vector2i(4, 14 * 60), "or tomorrow, when it is late")
	var times: Dictionary[int, bool] = {}
	for day: int in 20:
		for phase: Dictionary in WorldSimulation.later_phases(day):
			times[int(phase["minute"])] = true
	check(times.size() > 20 and times.keys().all(func(minute: int) -> bool: return minute >= 13 * 60 and minute < 21 * 60 + 10),
		"messages come in at different times of the afternoon and evening")
	check(MatchLobby.busy_hours(10 * 60) < MatchLobby.busy_hours(17 * 60) and MatchLobby.busy_hours(17 * 60) < MatchLobby.busy_hours(21 * 60),
		"more people are online in the evening")


## Something that comes in during the day stops Continue at that minute, and the rest of the day still happens.
func _test_messages(repo: CareerRepository, me: String) -> void:
	section("Something comes in")
	check(repo.clock() == CalendarDay.MIDDAY, "a career starts at midday")
	var today := repo.current_day()
	# The clock of the message is read from the day's events: whatever writes news has the time it happened.
	repo.db.execute("""CREATE TRIGGER clock_test_message AFTER UPDATE OF value ON meta WHEN NEW.key = 'clock' AND CAST(NEW.value AS INTEGER) > %d
		AND NOT EXISTS (SELECT 1 FROM world_news WHERE headline = 'A club calls.')
		BEGIN INSERT INTO world_news (day, minute, kind, importance, headline, human_id) VALUES (%d, CAST(NEW.value AS INTEGER), 'offer', 3, 'A club calls.', '%s'); END;"""
		% [CalendarDay.TRAINING, today, me])
	var outcome := CareerCalendar.continue_until_event(repo, me, _dice)
	check(str(outcome["reason"]) == "A club calls." and int(outcome["days"]) == 0 and repo.current_day() == today and repo.clock() > CalendarDay.TRAINING,
		"Continue stops the same day, at %s" % GameDate.clock(repo.clock()))
	repo.db.execute("DROP TRIGGER clock_test_message;")
	var stopped_at := repo.now()
	var trainings := int(repo.db.scalar("SELECT COUNT(*) FROM team_session WHERE day = ?;", [today], 0))
	outcome = CareerCalendar.continue_until_event(repo, me, _dice)
	check(bool(outcome["ok"]) and repo.now() > stopped_at and str(outcome["reason"]) != "A club calls.", "and goes on from there afterwards (%s)" % outcome["reason"])
	check(int(repo.db.scalar("SELECT COUNT(*) FROM team_session WHERE day = ?;", [today], 0)) == trainings, "without repeating the training of that day")
	_reach_morning(repo, me)
	check(repo.clock() == CareerCalendar.NEW_DAY_AT, "with nothing else, a player's Continue ends in the morning")
	var ended := CareerRecords.ContractRecord.new()
	ended.id = "con_clock"
	ended.player_id = me
	ended.organisation_id = (repo.organisations()[0]["organisation"] as CareerRecords.OrganisationRecord).id
	ended.role = &"rifler"
	ended.is_substitute = true
	ended.start_day = 0
	ended.end_day = repo.current_day()
	check(repo.sign_contract(ended), "a contract until tonight")
	_reach_morning(repo, me)
	check(repo.clock() == CareerCalendar.NEW_DAY_AT and repo.active_contract(me) == null, "what is due at the very minute of the stop has happened")
	var finances := int(repo.db.scalar("SELECT COUNT(*) FROM world_news WHERE day = ?;", [repo.current_day()], 0))
	check(CareerCalendar.advance_until(repo, Vector2i(repo.current_day(), 9 * 60 + 5), _dice)
		and int(repo.db.scalar("SELECT COUNT(*) FROM world_news WHERE day = ?;", [repo.current_day()], 0)) >= finances
		and repo.clock() == 9 * 60 + 5, "time can stop between two things that happen")
	check(CareerCalendar.advance_until(repo, Vector2i(repo.current_day(), 6 * 60), _dice) and repo.clock() == 9 * 60 + 5, "and never goes back")


func _test_matches(repo: CareerRepository, me: String) -> void:
	section("Several matches a day")
	var today := repo.current_day()
	var before := repo.fixture_count(me)
	var times: Array[int] = []
	for number: int in 3:
		check(CareerFixtures.schedule(repo, me, repo.map_pool()[0]).is_empty(), "match %d is found" % (number + 1))
		var fixture := repo.pending_fixture(me)
		check(fixture.scheduled_day == today and fixture.kick_off > repo.clock() and CareerFixtures.can_start(repo, fixture), "it can be played at once")
		times.append(fixture.kick_off)
		check(_play(repo, me, 6, 4).is_empty() and repo.now() == Vector2i(today, fixture.kick_off + 30), "it takes half an hour, not a day")
	check(repo.fixture_count(me) == before + 3 and times[0] < times[1] and times[1] < times[2], "three matches on one day, one after another")


func _test_booked(repo: CareerRepository, me: String) -> void:
	section("A match at its time")
	var today := repo.current_day()
	check(CareerFixtures.schedule(repo, me, repo.map_pool()[0]).is_empty(), "another match is found")
	# The same match, but booked for the evening by a club.
	var id := repo.pending_fixture(me).setup.fixture_id
	repo.db.execute("UPDATE career_fixture SET kick_off = ?, setup_json = replace(setup_json, ?, 'Trial · Test') WHERE id = ?;",
		[repo.clock() + 180, CareerFixtures.COMPETITION, id])
	var booked := repo.pending_fixture(me)
	check(booked.setup.competition == "Trial · Test" and not CareerFixtures.can_start(repo, booked), "a trial is booked for %s and cannot start yet" % GameDate.clock(booked.kick_off))
	check(CareerFixtures.queue_problem(repo, me).is_empty() and CareerFixtures.schedule(repo, me, repo.map_pool()[0]).is_empty()
		and repo.pending_fixtures(me).size() == 2 and repo.pending_fixture(me).setup.fixture_id != id, "there is time for a match before it, which comes first")
	check(_play(repo, me, 6, 4).is_empty() and repo.pending_fixture(me).setup.fixture_id == id, "then the trial is next")
	var outcome := CareerCalendar.continue_until_event(repo, me, _dice)
	for attempt: int in 20:
		if repo.clock() >= booked.kick_off or repo.current_day() != today:
			break
		outcome = CareerCalendar.continue_until_event(repo, me, _dice)
	check(repo.now() == Vector2i(today, booked.kick_off) and str(outcome["reason"]) == CareerCalendar.MATCH_DAY and CareerFixtures.can_start(repo, booked),
		"Continue goes on to its kick-off (%s)" % GameDate.clock(repo.clock()))
	check(str(CareerCalendar.continue_until_event(repo, me, _dice)["reason"]) == CareerCalendar.BLOCKED_BY_FIXTURE and repo.now() == Vector2i(today, booked.kick_off),
		"and waits there until it is played")
	repo.set_now(Vector2i(today, booked.kick_off - 20))
	check(not CareerFixtures.queue_problem(repo, me).is_empty(), "nobody starts another match just before it (%s)" % CareerFixtures.queue_problem(repo, me))
	repo.set_now(Vector2i(today, booked.kick_off))
	check(_play(repo, me, 6, 4).is_empty() and repo.current_day() == today, "it is played the same day")


func _test_night(repo: CareerRepository, me: String) -> void:
	section("Night")
	check(CareerCalendar.advance_until(repo, Vector2i(repo.current_day(), 23 * 60 + 5), _dice), "it gets late")
	check(not CareerFixtures.schedule(repo, me, repo.map_pool()[0]).is_empty() and repo.pending_fixture(me) == null, "nobody queues at 23:05")
	var today := repo.current_day()
	_reach_morning(repo, me)
	check(repo.now() == Vector2i(today + 1, CareerCalendar.NEW_DAY_AT) and CareerFixtures.queue_problem(repo, me).is_empty(), "the next morning they do")
	# With friends in the career the clock waits, but nobody plays two matches at once.
	check(CareerFixtures.schedule(repo, me, repo.map_pool()[0]).is_empty(), "a match with friends in the career")
	var fixture := repo.pending_fixture(me)
	check(_play(repo, me, 6, 4, false).is_empty() and repo.clock() == CareerCalendar.NEW_DAY_AT, "the clock waits for everybody")
	check(CareerFixtures.free_from(repo, me) == fixture.kick_off + 30 and CareerFixtures.schedule(repo, me, repo.map_pool()[0]).is_empty()
		and repo.pending_fixture(me).kick_off > fixture.kick_off + 30 and not CareerFixtures.can_start(repo, repo.pending_fixture(me)), "but the next match comes after the last one")
	repo.db.execute("DELETE FROM career_fixture WHERE player_id = ? AND submission_id IS NULL;", [me])


func _test_hub(app: Node, session: CareerSession) -> void:
	section("On screen")
	app.call("open_career_hub")
	await wait_frames(3)
	var hub := tree.current_scene
	check(_shows(hub, GameDate.clock(session.repo.clock())), "the top bar shows the time")
	var was := session.repo.now()
	var outcome := hub.call("continue_on") as Dictionary
	await wait_frames(1)
	check(bool(outcome["ok"]) and session.repo.now() > was and _shows(hub, GameDate.clock(session.repo.clock())), "and moves on with Continue")
	check((hub.get("status_label") as Label).text.contains(str(outcome["reason"])), "which says why it stopped (%s)" % (hub.get("status_label") as Label).text)


func _shows(node: Node, text: String) -> bool:
	return node.find_children("*", "Label", true, false).any(func(label: Node) -> bool: return (label as Label).text.contains(text))


func _reach_morning(repo: CareerRepository, me: String) -> void:
	var day := repo.current_day()
	for attempt: int in 20:
		if repo.current_day() > day and repo.clock() >= CareerCalendar.NEW_DAY_AT:
			return
		CareerCalendar.continue_until_event(repo, me, _dice)


func _play(repo: CareerRepository, me: String, own: int, other: int, time_passes: bool = true) -> String:
	var fixture := repo.pending_fixture(me)
	var result := MatchResult.create(fixture.setup.fixture_id, own, other, MatchResult.SOURCE_SIMULATION)
	result.map_id = fixture.setup.map_id
	return CareerFixtures.record_result(repo, me, result, true, time_passes)


func _clean(folder: String) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for child: String in dir.get_directories():
		_clean(folder.path_join(child))
	DirAccess.remove_absolute(folder)
