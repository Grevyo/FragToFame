extends TestSuite
## The Feed and what a human says in it, the Hall of Fame's legends, the music, the size of the interface and the hub's keys.

const TEST_ROOT: String = "user://tests/voices"
const PROFILE: Dictionary = {"first_name": "Alex", "last_name": "Reed", "nickname": "Reedy", "nation_id": "gb",
	"preferred_role": &"rifler", "difficulty": &"standard", "age": 24}
const GREAT: Dictionary = {"maps": 3, "rating": 1.4, "won": 1.0}
const AWFUL: Dictionary = {"maps": 3, "rating": 0.6, "won": 0.0}
const NOTHING: Dictionary = {"maps": 0, "rating": 0.0, "won": 0.0}

var repo: CareerRepository
var me: String
var _dice := RandomNumberGenerator.new()


func suite_name() -> String:
	return "The Feed, legends, music and comfort"


func run() -> void:
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	_dice.seed = 9
	_test_voice_rules()
	_test_music()
	_test_size()
	var problem: String = app.call("new_career", "Voices", PROFILE)
	check(problem.is_empty(), "a career starts (%s)" % problem)
	if problem.is_empty():
		var session := app.get("career") as CareerSession
		repo = session.repo
		me = session.human_player_id
		check(WorldFeed.posts(repo, me).is_empty(), "nobody says anything on the first day")
		check(CareerCalendar.advance_to(repo, 40, _dice), "the season gets going")
		repo.set_now(Vector2i(40, 23 * 60))
		_test_feed()
		await _test_posting(session)
		_test_legends()
		await _test_hub(app)
	app.call("close_career")
	app.set("career_saves", original)
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _test_voice_rules() -> void:
	section("How a post goes down")
	check(OwnVoice.taken(OwnVoice.PROUD, GREAT) > 1.0 and OwnVoice.taken(OwnVoice.PROUD, AWFUL) < -1.0, "boasting is for those who have done something")
	check(OwnVoice.taken(OwnVoice.PROUD, NOTHING) < 0.0, "and not for those who have not played")
	check(OwnVoice.taken(OwnVoice.HONEST, AWFUL) > OwnVoice.taken(OwnVoice.HONEST, GREAT), "honesty is for bad days")
	check(OwnVoice.taken(OwnVoice.TEAM, GREAT) > 0.0 and OwnVoice.taken(OwnVoice.THANKS, NOTHING) > 0.0, "kind words do no harm")
	check(OwnVoice.fans(5000, 1.0, 0) > OwnVoice.fans(5000, 1.0, 5) and OwnVoice.fans(50000, 1.0, 0) > OwnVoice.fans(500, 1.0, 0), "who speaks every day is heard less, who is known is heard more")
	check(OwnVoice.mate_feels(OwnVoice.PROUD, {"ego": 19}, GREAT) < OwnVoice.mate_feels(OwnVoice.PROUD, {"ego": 5}, GREAT), "big egos do not like it when you boast")
	check(OwnVoice.mate_feels(OwnVoice.PROUD, {"ego": 5}, AWFUL) < 0.0 and OwnVoice.mate_feels(OwnVoice.TEAM, {"sociability": 18}, GREAT) > 1.0, "nobody does after a defeat, and praise is welcome")
	for tone: String in OwnVoice.TONES:
		check((OwnVoice.WORDS[tone] as Array).size() >= 3, "%s has words" % tone)


func _test_music() -> void:
	section("Music")
	check(MusicPlayer.track_for(&"fps_sandbox").is_empty() and MusicPlayer.track_for(&"career_hub") == MusicPlayer.CAREER and MusicPlayer.track_for(&"settings") == MusicPlayer.MENU, "menus have music, matches do not")
	for track: StringName in MusicScore.TRACKS:
		var stream := SoundLibrary.stream(track)
		check(stream != null and absf(stream.get_length() - MusicScore.seconds(track)) < 0.1, "%s is there (%.0f s)" % [track, MusicScore.seconds(track)])
		if stream is AudioStreamWAV:
			var looped := MusicScore.looped(stream as AudioStreamWAV)
			check(looped.loop_mode == AudioStreamWAV.LOOP_FORWARD and absi(looped.loop_end - roundi(MusicScore.seconds(track) * looped.mix_rate)) < 100, "and loops at its end")
	var player := MusicPlayer.new()
	tree.root.add_child(player)
	player.play(MusicPlayer.MENU)
	player.play(MusicPlayer.CAREER)
	check(player.track == MusicPlayer.CAREER and player.get_child_count() == 2, "one track goes while the next one comes")
	player.play(&"")
	check(player.track.is_empty(), "and it can be silent")
	player.free()


func _test_size() -> void:
	section("Size of the interface")
	var window := tree.root
	var original_path := PlaySettings.file_path
	PlaySettings.file_path = "user://tests/voices_play.json"
	PlaySettings.reread()
	PlaySettings.apply_size(window)
	check(is_equal_approx(window.content_scale_factor, 1.0), "as it comes")
	check(PlaySettings.put(PlaySettings.SIZE, 120) == OK, "larger")
	PlaySettings.apply_size(window)
	check(is_equal_approx(window.content_scale_factor, 1.2), "everything is drawn larger")
	PlaySettings.put(PlaySettings.SIZE, 100)
	PlaySettings.apply_size(window)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PlaySettings.file_path))
	PlaySettings.file_path = original_path
	PlaySettings.reread()


func _test_feed() -> void:
	section("The Feed")
	var posts := WorldFeed.posts(repo, me)
	check(posts.size() > 10, "the scene talks (%d posts)" % posts.size())
	check(posts.all(func(post: Dictionary) -> bool: return not str(post["text"]).is_empty() and not str(post["text"]).contains("{") and int(post["likes"]) >= 0), "in whole sentences")
	check(posts.all(func(post: Dictionary) -> bool: return Vector2i(int(post["day"]), int(post["minute"])) <= repo.now()), "about what has happened")
	check(str(posts) == str(WorldFeed.posts(repo, me)), "and says the same when read again")
	var lines: Dictionary[String, bool] = {}
	for post: Dictionary in posts:
		lines[str(post["line"])] = true
	check(lines.size() == posts.size(), "nobody repeats what somebody else has just said")
	var kinds: Dictionary[String, bool] = {}
	for post: Dictionary in posts:
		kinds[str(post["kind"])] = true
	check(kinds.has(WorldFeed.FAN) and kinds.size() >= 2, "fans are not alone (%s)" % ", ".join(kinds.keys()))
	for list: Array in [WorldFeed.WINNERS, WorldFeed.CLOSE_WINNERS, WorldFeed.LOSERS, WorldFeed.UPSETS, WorldFeed.HUMBLE, WorldFeed.LOUD, WorldFeed.SOUR, WorldFeed.PRESSED]:
		for text: String in list:
			check(not text.format({"winner": "A", "loser": "B", "score": "2–0", "event": "E", "player": "P", "rating": "1.00"}).contains("{"), "\"%s\" is complete" % text.left(24))
	var club := str(repo.stories.talked_about(37, 40, "", 1)[0]["home_id"])
	check(WorldFeed.posts(repo, "", club).any(func(post: Dictionary) -> bool: return str(post["organisation_id"]) == club), "your own club is talked about")


func _test_posting(session: CareerSession) -> void:
	section("Saying something")
	var before := OwnFame.count(repo, me)
	check(str(await session.act(&"post", ["shout"])) != "", "only what there is to say")
	check(str(await session.act(&"post", [OwnVoice.THANKS])) == "", "the player says something")
	check(str(await session.act(&"post", [OwnVoice.THANKS])) != "", "once a day")
	var said := repo.social.post_of(me, repo.current_day())
	check(OwnFame.count(repo, me) == before + int(said["fans"]), "the crowd changes by as much as it says (%d)" % int(said["fans"]))
	check(WorldFeed.posts(repo, me).any(func(post: Dictionary) -> bool: return str(post["kind"]) == WorldFeed.YOU and str(post["text"]) == str(said["text"])), "and it is in the Feed")


func _test_legends() -> void:
	section("Legends")
	check(Legends.belongs({"score": 30.0, "titles": 2, "maps": 400}, 5) and not Legends.belongs({"score": 30.0, "titles": 2, "maps": 400}, 21) and not Legends.belongs({"score": 30.0, "titles": 0, "maps": 400}, 5)
		and not Legends.belongs({"score": 9.0, "titles": 2, "maps": 400}, 1) and not Legends.belongs({"score": 30.0, "titles": 9, "maps": 9}, 1), "one of the best careers, played and won")
	check(Legends.words({"titles": 7, "best_player": 2, "mvps": 1, "maps": 640}) == "7 titles, player of the year twice, most valuable player of an event, 640 maps for clubs", "a career in words")
	var last_evening := 364
	var star := str(repo.search_players({"ai_only": true, "limit": 1})[0]["id"])
	var major := repo.competitions()[0]
	for year: int in range(1, 9):
		repo.db.execute("INSERT OR IGNORE INTO player_honour (player_id, competition_id, season_year, organisation_id, position) VALUES (?, ?, ?, ?, 1);", [star, major.id, year, str((repo.organisations()[0]["organisation"] as CareerRecords.OrganisationRecord).id)])
	repo.transaction(func() -> bool:
		for number: int in Legends.LEAST_MAPS:
			repo.db.execute("""INSERT INTO sim_player_map (day, map_number, player_id, organisation_id, rounds, kills, deaths, assists, damage, kast_rounds, opening_kills, clutch_wins, rating, won)
				VALUES (1, 1, ?, ?, 20, 15, 12, 3, 1500, 14, 2, 0, 1.1, 1);""", [star, str((repo.organisations()[0]["organisation"] as CareerRecords.OrganisationRecord).id)])
		return true)
	check(str(repo.awards.best_careers(1)[0]["player_id"]) == star and int(repo.awards.best_careers(1)[0]["titles"]) >= 8, "their titles count")
	check(Legends.yearly(repo, last_evening, _dice) and repo.awards.legends().is_empty(), "nobody is taken in who still plays")
	repo.retire_player(star, 300)
	check(Legends.yearly(repo, last_evening - 1, _dice) and repo.awards.legends().is_empty(), "or before the last evening")
	check(Legends.yearly(repo, last_evening, _dice) and repo.awards.legends().size() == 1 and str(repo.awards.legends()[0]["player_id"]) == star, "then they are")
	check(Legends.yearly(repo, last_evening + 365, _dice) and repo.awards.legends().size() == 1, "once")


func _test_hub(app: Node) -> void:
	section("In the hub")
	app.call("open_career_hub")
	await wait_frames(4)
	var hub := tree.get_first_node_in_group(&"career_hub")
	hub.call("navigate", &"feed")
	await wait_frames(3)
	var feed := hub.get("current_page") as CareerFeedPage
	check(feed != null and feed.post_count > 10 and feed.tone_buttons.is_empty(), "the Feed opens, and today has been used")
	repo.set_now(Vector2i(41, 9 * 60))
	hub.call("refresh")
	await wait_frames(3)
	feed = hub.get("current_page") as CareerFeedPage
	check(feed.tone_buttons.size() == OwnVoice.TONES.size(), "tomorrow there is something to say again")
	feed.tone_buttons[OwnVoice.TEAM].pressed.emit()
	await wait_frames(4)
	check(not repo.social.post_of(me, 41).is_empty(), "and it is said there")
	hub.call("navigate", &"hall", {"tab": "legends"})
	await wait_frames(3)
	check(hub.get("current_page_id") == &"hall", "legends open")
	var back := InputEventMouseButton.new()
	back.button_index = MOUSE_BUTTON_XBUTTON1
	back.pressed = true
	hub.call("_unhandled_input", back)
	await wait_frames(3)
	check(hub.get("current_page_id") == &"feed", "the side button of the mouse goes back")
	var key := InputEventKey.new()
	key.keycode = KEY_RIGHT
	key.alt_pressed = true
	key.pressed = true
	hub.call("_unhandled_key_input", key)
	await wait_frames(3)
	check(hub.get("current_page_id") == &"hall", "Alt and an arrow go forward")
	check(bool(hub.call("_calm")), "Space may let time pass")
	var clicked := hub.get("guide_button") as Button
	clicked.grab_focus(true)
	check(clicked.has_focus() and not clicked.has_focus(true), "a clicked button does not show its focus")
	(hub.get("holiday_panel") as Window).visible = true
	check(not bool(hub.call("_calm")), "but not with a dialog open")
	(hub.get("holiday_panel") as Window).visible = false


func _clean(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for folder: String in dir.get_directories():
		_clean(path.path_join(folder))
	DirAccess.remove_absolute(path)
