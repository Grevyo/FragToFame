extends TestSuite
## Exercises saved career UI, fixture launches and completed matches on a disposable save.

const TEST_ROOT: String = "user://tests/career_fixtures"
const PROFILE: Dictionary = {"first_name": "Robin", "last_name": "Vale", "nickname": "Chevron",
	"nation_id": "gb", "preferred_role": &"rifler", "difficulty": &"standard", "age": 19}

var _app: Node
var _save_id: String
var _saves: CareerSaves


func suite_name() -> String:
	return "Playable career fixtures (Milestone 10)"


func run() -> void:
	_app = tree.root.get_node("App")
	var original_saves := _app.get("career_saves") as CareerSaves
	_saves = CareerSaves.new(TEST_ROOT.path_join(Ids.generate("test")))
	_app.set("career_saves", _saves)
	await _run_fixture_flow()
	_app.call("close_career")
	_app.set("career_saves", original_saves)
	_app.set("last_match_result", null)
	_app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(_saves.root))


func _run_fixture_flow() -> void:
	section("Career schema and fixture scheduling")
	var created := _saves.create_career("Fixtures", PROFILE)
	check(created.error.is_empty(), "creates an isolated career from the shipped database")
	if not created.error.is_empty():
		return
	_save_id = created.save_id
	var player_id := created.human_player_id
	created.close()
	var problem: String = _app.call("load_career", _save_id)
	var session := _app.get("career") as CareerSession
	check(problem.is_empty() and session != null and session.human_player_id == player_id, "and opens it")
	if not problem.is_empty():
		return
	_app.call("open_career_hub")
	await wait_frames(3)
	var schedule := _button(tree.current_scene, "Queue solo")
	check(schedule != null, "Career Home offers amateur matchmaking")
	if schedule == null:
		return
	schedule.pressed.emit()
	await wait_frames(3)
	var fixture := session.repo.pending_fixture(player_id)
	check(fixture != null, "scheduling from Home persists a fixture")
	var badge := tree.current_scene.get("_action_count") as Label
	check(badge.is_visible_in_tree() and badge.text == "1", "the Inbox count updates on Home after scheduling")
	if fixture == null:
		return
	var id := fixture.setup.fixture_id
	var prior_elo := CareerDevelopment.current_elo(session.repo, player_id)
	var prior_reputation := session.repo.reputation(player_id)
	check(fixture.scheduled_day == session.repo.current_day() and fixture.setup.max_rounds == 5,
		"early fixtures are MR5 on the current career day")
	check(fixture.setup.home_lineup.size() == 5 and fixture.setup.away_lineup.size() == 5
		and fixture.setup.home_lineup[0]["player_id"] == player_id
		and (fixture.setup.home_lineup[0]["abilities"] as Dictionary).is_empty(),
		"the fixture carries full career lineups with no simulated human abilities")
	check(str(_app.call("schedule_career_fixture")).is_empty() and session.repo.fixture_count(player_id) == 1,
		"scheduling twice keeps a single pending fixture")
	var entry := MatchResult.create(id, 5, 0, MatchResult.SOURCE_FPS_RUNTIME)
	entry.map_id = fixture.setup.map_id
	check(not CareerFixtures.record_result(session.repo, player_id, entry).is_empty()
		and session.repo.pending_fixture(player_id) != null, "an incomplete MR5 score is refused")
	entry.home_score = 6
	entry.rounds_played = 6
	entry.source = MatchResult.SOURCE_STUB
	check(not CareerFixtures.record_result(session.repo, player_id, entry).is_empty(),
		"stub results cannot resolve a playable fixture")
	entry.source = MatchResult.SOURCE_FPS_RUNTIME
	check(not CareerFixtures.record_result(session.repo, "another_profile", entry).is_empty(),
		"results must belong to the current career professional")
	entry.map_id = "map_wrong"
	check(not CareerFixtures.record_result(session.repo, player_id, entry).is_empty(),
		"results must match the scheduled map")

	section("Play, leave, reopen and restart")
	var play := _button(tree.current_scene, "Play fixture")
	check(play != null, "the pending fixture is playable from Home")
	if play == null:
		return
	play.pressed.emit()
	await wait_frames(4)
	var runtime := tree.current_scene
	var director := runtime.get("match_director") as MatchDirector
	check(director != null and director.state.setup.fixture_id == id and director.local_player_id == player_id
		and director.player.weapons.shooter_id == player_id and director.state.players.size() == 10,
		"the FPS runtime uses the scheduled fixture and keeps the real career player ID")
	if director == null:
		return
	runtime.call("_on_main_menu_requested")
	await wait_frames(3)
	check(tree.current_scene.scene_file_path.ends_with("career_hub.tscn")
		and session.repo.pending_fixture(player_id) != null and session.repo.current_day() == fixture.scheduled_day,
		"leaving mid-match returns to the hub and keeps the fixture and date")
	_app.call("load_career", _save_id)
	session = _app.get("career") as CareerSession
	check(session != null and session.repo.pending_fixture(player_id).setup.fixture_id == id,
		"the original fixture survives reopening SQLite")
	if session == null:
		return
	check(str(_app.call("start_career_fixture", id)).is_empty(), "the reopened fixture can be played")
	await wait_frames(4)
	runtime = tree.current_scene
	runtime.call("_on_practice_match_requested")
	await wait_frames(4)
	runtime = tree.current_scene
	director = runtime.get("match_director") as MatchDirector
	check(director != null and director.state.setup.fixture_id == id and director.state.rounds_played() == 0,
		"restart keeps the scheduled fixture and resets its score")
	if director == null:
		return

	section("Result, atomic calendar advance and retries")
	session.repo.set_current_day(fixture.scheduled_day)
	check(session.repo.db.execute("""CREATE TRIGGER fixture_test_block_date BEFORE UPDATE OF value ON meta
		WHEN OLD.key = 'clock' BEGIN SELECT RAISE(ABORT, 'test date write failure'); END;"""),
		"injects a failure after the fixture result write")
	_finish_for_team(director, MatchState.HOME)
	check(director.state.phase == MatchState.Phase.MATCH_END and bool(_app.call("has_unsaved_fixture_result")),
		"finishing a real rules-driven FPS match retains its result when writing fails")
	check(session.repo.pending_fixture(player_id) != null and session.repo.current_day() == fixture.scheduled_day,
		"calendar write failure rolls back both the result and day")
	check(int(session.repo.performance_totals(player_id).get("matches", -1)) == 0,
		"failed result publication also rolls back telemetry and ratings")
	check(session.repo.amateur_rating(player_id).is_empty() and session.repo.reputation(player_id) == prior_reputation,
		"failed result publication rolls back career progression")
	check(not director.hud.play_again_button.visible and director.hud.main_menu_button.text == "Return to Career Hub",
		"career match completion offers return to the hub")
	await wait_frames(2)
	director.hud.main_menu_button.pressed.emit()
	await wait_frames(3)
	var retry := _button(tree.current_scene, "Retry saving result")
	check(retry != null, "the hub offers to retry saving the finished result")
	if retry == null:
		return
	session.repo.db.execute("DROP TRIGGER fixture_test_block_date;")
	var over := MatchTimes.end_of(Vector2i(fixture.scheduled_day, fixture.kick_off), 6)
	retry.pressed.emit()
	await wait_frames(3)
	var completed := session.repo.fixture_by_id(id)
	check(completed != null and completed.result != null and completed.result.home_score == 6
		and session.repo.now() == over, "retry saves the final score and moves the clock on once")
	if completed == null or completed.result == null:
		return
	var winning_elo := CareerDevelopment.current_elo(session.repo, player_id)
	var winning_reputation := session.repo.reputation(player_id)
	check(winning_elo > prior_elo and winning_reputation > prior_reputation
		and session.repo.abilities(player_id).is_empty(), "career wins raise amateur ELO and reputation")
	check(CareerFixtures.record_result(session.repo, player_id, completed.result).is_empty()
		and session.repo.now() == over
		and CareerDevelopment.current_elo(session.repo, player_id) == winning_elo
		and session.repo.reputation(player_id) == winning_reputation,
		"resubmission advances neither the calendar nor career progression")
	var conflict := MatchResult.create(id, 0, 6, MatchResult.SOURCE_FPS_RUNTIME)
	conflict.map_id = completed.setup.map_id
	check(not CareerFixtures.record_result(session.repo, player_id, conflict).is_empty()
		and session.repo.fixture_by_id(id).result.home_score == 6, "a different final score cannot replace a result")
	check(not str(_app.call("start_career_fixture", id)).is_empty(), "a finished fixture cannot be replayed into the calendar")

	_app.call("load_career", _save_id)
	session = _app.get("career") as CareerSession
	completed = session.repo.fixture_by_id(id)
	check(completed.result != null and completed.result.home_score == 6 and session.repo.now() == over,
		"the score and the time survive closing and reopening the save")
	tree.current_scene.call("show_page", &"calendar")
	await wait_frames(2)
	check(_has_label(tree.current_scene, "6 – 0"), "Calendar displays the persisted final score")
	var counts := session.repo.performance_totals(player_id)
	var professionals := 0
	for lineup: Array[Dictionary] in [completed.setup.home_lineup, completed.setup.away_lineup]:
		for member: Dictionary in lineup:
			professionals += 1 if session.repo.get_player(str(member["player_id"])) != null else 0
	var recorded_players := int(session.repo.db.scalar(
		"SELECT COUNT(*) FROM career_match_stat WHERE fixture_id = ?;", [id], 0))
	var raw_events := str(session.repo.db.scalar(
		"SELECT events_json FROM career_match_event WHERE fixture_id = ?;", [id], ""))
	check(int(counts["matches"]) == 1 and int(counts["rounds"]) == 6 and int(counts["kills"]) == 30
		and recorded_players == professionals and raw_events.contains("round_ended"),
		"raw events persist, and calculated counts for every professional who played (%d)" % recorded_players)
	var story := PlayedTimeline.of(session.repo, id)
	var told := 0
	for round_data: Dictionary in story["rounds"]:
		told += (round_data["kills"] as Array).size()
	check(story["score"] == [6, 0] and (story["rounds"] as Array).size() == 6 and told >= 30
		and (story["scoreboard"] as Array).size() == completed.setup.home_lineup.size() + completed.setup.away_lineup.size(),
		"a played match can be read round by round (%d kills)" % told)
	tree.current_scene.call("navigate", &"match_view", {"fixture_id": id})
	await wait_frames(2)
	check(_has_label(tree.current_scene, "6 – 0"), "and its report opens")
	var months := WorldDevelopment.gather_months(session.repo, session.repo.current_day() + 1, session.repo.all_abilities(), session.repo.all_perceived())
	var others := session.repo.db.rows("SELECT player_id FROM career_match_stat WHERE fixture_id = ? AND player_id <> ?;", [id, player_id])
	var simulated := session.repo.maps_since(0)
	check(others.size() == professionals - 1 and others.all(func(row: Dictionary) -> bool:
		return months[str(row["player_id"])].maps == simulated.get(str(row["player_id"]), 0) + 1),
		"the other professionals in your match learn from it too, once each")
	var history := session.repo.recent_performance(player_id)
	check(history.size() == 1 and float(history[0]["rating"]) > 0.0
		and int(history[0]["rating_version"]) == MatchStatistics.RATING_VERSION,
		"per-match performance rating occupies a separate versioned record")
	tree.current_scene.call("show_page", &"statistics")
	await wait_frames(2)
	check(_has_label(tree.current_scene, "F2F RATING") and _has_label(tree.current_scene, "30-0-0"),
		"Statistics displays the recorded fixture and calculated rating")
	check(str(_app.call("schedule_career_fixture")).is_empty()
		and session.repo.pending_fixture(player_id).scheduled_day == over.x and session.repo.pending_fixture(player_id).kick_off > over.y
		and session.repo.pending_fixture(player_id).setup.fixture_id != id, "the next fixture is a new match later the same day")

	section("Successful publication and practice isolation")
	var next := session.repo.pending_fixture(player_id)
	if next == null or not str(_app.call("start_career_fixture", next.setup.fixture_id)).is_empty():
		check(false, "launches the next fixture")
		return
	await wait_frames(4)
	runtime = tree.current_scene
	director = runtime.get("match_director") as MatchDirector
	if director == null:
		check(false, "the next fixture starts in the FPS scene")
		return
	_finish_for_team(director, MatchState.AWAY)
	await wait_frames(2)
	check(session.repo.fixture_by_id(next.setup.fixture_id).result != null and session.repo.now() > over
		and not bool(_app.call("has_unsaved_fixture_result")), "completing a fixture normally publishes immediately")
	check(CareerDevelopment.current_elo(session.repo, player_id) < winning_elo,
		"a subsequent loss lowers the persisted amateur ELO")
	director.hud.main_menu_button.pressed.emit()
	await wait_frames(3)
	_app.call("start_practice_match")
	await wait_frames(4)
	director = tree.current_scene.get("match_director") as MatchDirector
	if director == null:
		check(false, "practice still starts")
		return
	_finish_for_team(director, MatchState.HOME)
	await wait_frames(2)
	check(director.state.phase == MatchState.Phase.MATCH_END and session.repo.fixture_count(player_id) == 2
		and session.repo.current_day() == over.x, "ordinary practice results leave career fixtures and date alone")


func _finish_for_team(director: MatchDirector, winner: int) -> void:
	var state := director.state
	var killer := state.teams[winner].player_ids.front() as String
	for round_index: int in state.setup.rounds_to_win():
		state.tick(state.rules.freeze_time + 0.1)
		for victim: String in state.teams[1 - winner].player_ids:
			state.record_kill(victim, killer, WeaponCatalog.AK47, false)
		state.tick(state.rules.round_end_delay + 0.1)


func _button(root: Node, text: String) -> Button:
	for node: Node in root.find_children("*", "Button", true, false):
		var button := node as Button
		if button.text == text:
			return button
	return null


func _has_label(root: Node, text: String) -> bool:
	for node: Node in root.find_children("*", "Label", true, false):
		if (node as Label).text == text:
			return true
	return false


func _clean(folder: String) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for child: String in dir.get_directories():
		_clean(folder.path_join(child))
	DirAccess.remove_absolute(folder)
