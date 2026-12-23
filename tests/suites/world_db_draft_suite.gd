extends TestSuite
## Editing a world database: drafts, organisations, players, rosters, what is refused, publishing to the
## library and starting a career from the result.

const TEST_ROOT: String = "user://tests/world_db_draft"
const DRAFTS: String = TEST_ROOT + "/drafts"
const CLUB: Dictionary = {"name": "Harbour Nine", "short_name": "H9", "region_id": "", "tier": 4, "colour": "#3366cc", "reputation": Vector2i(10, 20)}
const PLAYER: Dictionary = {"first_name": "Kim", "last_name": "Ode", "nickname": "kode", "nation_id": "gb", "birth_day": -7300,
	"preferred_role": "rifler", "reputation": Vector2i(5, 15)}


func suite_name() -> String:
	return "World database drafts"


func run() -> void:
	_clean(ProjectSettings.globalize_path(TEST_ROOT))
	var library := WorldDatabases.new(TEST_ROOT + "/library")
	var source := library.open_database(WorldDatabases.default_path())
	var errors: Array[String] = []
	var shipped := FileAccess.get_sha256(WorldDatabases.default_path())
	var draft := WorldDbDraft.start(source, "My world", "Tester", errors, DRAFTS)
	check(draft != null, "a draft starts from the shipped world (%s)" % ", ".join(errors))
	if draft == null:
		return
	check(draft.world.database_id() != source.database_id() and draft.world.player_count() == source.player_count() and draft.problems().is_empty(),
		"as a whole copy with an ID of its own")
	source.close()
	_test_organisations(draft)
	_test_players(draft)
	_test_competitions(draft)
	_test_empty()
	_test_publish(draft, library)
	check(FileAccess.get_sha256(WorldDatabases.default_path()) == shipped, "the shipped database is untouched")
	draft.close()
	check(WorldDbDraft.list(DRAFTS).size() == 2, "drafts are found again")
	await _test_editor(library)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _club(changes: Dictionary = {}) -> Dictionary:
	return changes.merged(CLUB.merged({"region_id": CareerCatalog.REGIONS.keys()[0]}, true))


func _test_organisations(draft: WorldDbDraft) -> void:
	section("Organisations")
	var made := draft.add_organisation(_club())
	var id := str(made["id"])
	check(str(made["error"]).is_empty() and str(draft.organisation(id)["name"]) == "Harbour Nine", "one is added")
	check(not draft.problems().is_empty(), "without a team no career can start")
	check(not str(draft.add_organisation(_club({"name": "harbour nine"}))["error"]).is_empty(), "names are used once")
	for wrong: Dictionary in [{"name": " "}, {"region_id": "atlantis"}, {"tier": 9}, {"colour": "blueish"}, {"reputation": Vector2i(30, 20)}]:
		check(not str(draft.add_organisation(_club({"name": "Other"}.merged(wrong, true)))["error"]).is_empty(), "refused: %s" % str(wrong))
	check(draft.change_organisation(id, _club({"tier": 3, "short_name": "HN"})).is_empty() and int(draft.organisation(id)["tier"]) == 3, "one is changed")
	check(draft.remove_organisation(id).is_empty() and draft.organisation(id).is_empty() and draft.problems().is_empty(), "and removed")
	var old := str(draft.world.organisation_rows()[0]["id"])
	var member := str(draft.roster(old)[0]["player_id"])
	check(draft.remove_organisation(old).is_empty() and not draft.player(member).is_empty() and draft.world.db.foreign_keys_are_valid() and draft.problems().is_empty(),
		"its players stay in the world")


func _test_players(draft: WorldDbDraft) -> void:
	section("Players")
	var made := draft.add_player(PLAYER)
	var id := str(made["id"])
	check(str(made["error"]).is_empty() and draft.world.ranges(id).size() == CareerCatalog.ABILITIES.size() + 1 and draft.problems().is_empty(), "one is added, complete")
	for wrong: Dictionary in [{"nickname": ""}, {"nation_id": "xx"}, {"preferred_role": "goalkeeper"}, {"birth_day": "young"}, {"reputation": Vector2i(-1, 5)}]:
		check(not str(draft.add_player(wrong.merged(PLAYER))["error"]).is_empty(), "refused: %s" % str(wrong))
	check(draft.change_player(id, {"nickname": "kodex"}.merged(PLAYER)).is_empty() and str(draft.player(id)["nickname"]) == "kodex", "one is changed")
	check(draft.set_range(id, &"aim", Vector2i(70, 80)).is_empty() and draft.world.ranges(id)[&"aim"] == Vector2i(70, 80), "abilities have a range")
	check(not draft.set_range(id, &"aim", Vector2i(80, 70)).is_empty() and not draft.set_range(id, &"luck", Vector2i(1, 2)).is_empty()
		and not draft.set_range(id, CareerCatalog.POTENTIAL, Vector2i(1, 10)).is_empty(), "but a sensible one")
	check(draft.set_trait(id, &"tr_aggressive", 2).is_empty() and not draft.set_trait(id, &"tr_passive", 1).is_empty(), "opposite traits are refused")
	check(draft.set_trait(id, &"tr_aggressive", 0).is_empty() and draft.set_trait(id, &"tr_passive", 1).is_empty(), "until one goes")

	section("Rosters")
	var club := str(draft.world.organisation_rows()[0]["id"])
	while draft.roster(club).size() > 5:
		draft.release_player(str(draft.roster(club)[-1]["player_id"]))
	check(not draft.sign_player(id, club, &"rifler", false, 500).is_empty(), "a sixth starter is refused")
	check(draft.sign_player(id, club, &"rifler", true, 500).is_empty() and draft.roster(club).size() == 6, "a substitute is not")
	var other := str(draft.world.organisation_rows()[1]["id"])
	var spare := str(draft.roster(other)[0]["player_id"])
	check(draft.release_player(spare).is_empty() and draft.problems().size() == 1, "a team of four is a problem")
	check(draft.sign_player(id, other, &"rifler", false, 600).is_empty() and draft.roster(club).size() == 5 and draft.problems().is_empty(), "a player moves to fill the gap")
	check(draft.sign_player(spare, other, &"support", true, 100).is_empty() and draft.remove_player(spare).is_empty() and draft.player(spare).is_empty()
		and draft.world.db.foreign_keys_are_valid(), "and one is removed")


func _test_competitions(draft: WorldDbDraft) -> void:
	section("Competitions")
	var venue := str(draft.world.foundation_rows("venue")[0]["id"])
	var cup := {"name": "Tide Cup", "short_name": "TC", "kind": "cup", "format": "groups", "region_id": "", "tier": 2, "team_count": 8, "start_month": 9,
		"start_day": 10, "round_days": 3, "at_venue": true, "venue_id": venue, "prize_pool": 5000}
	var made := draft.add_competition(cup)
	var id := str(made["id"])
	check(str(made["error"]).is_empty() and str(draft.competition(id)["venue_id"]) == venue and draft.problems().is_empty(), "one is added, with its venue (%s)" % made["error"])
	for wrong: Dictionary in [{"name": "tide cup"}, {"format": "playoffs"}, {"team_count": 6}, {"region_id": "moon"}, {"start_day": 31}, {"round_days": 1},
			{"venue_id": "nowhere"}, {"kind": "league", "format": "standard", "team_count": 40, "round_days": 14}, {"prize_pool": -1},
			{"format": "swiss", "team_count": 10}, {"format": "double_groups", "team_count": 12}, {"kind": "league", "format": "double"}, {"final_length": 2},
			{"half_rounds": 16}, {"overtime_rounds": 0}]:
		check(not str(draft.add_competition(wrong.merged({"name": "Other Cup"}).merged(cup))["error"]).is_empty(), "refused: %s" % str(wrong))
	var league := draft.add_competition({"name": "Tide League", "kind": "league", "format": "playoffs", "at_venue": false, "region_id": "europe"}.merged(cup))
	var league_id := str(league["id"])
	check(str(league["error"]).is_empty() and str(draft.competition(league_id)["venue_id"]).is_empty(), "a league for an area (%s)" % league["error"])
	check(draft.set_places(league_id, id, 2).is_empty() and int(draft.places_from(league_id)[0]["places"]) == 2, "gives places in the cup")
	check(not draft.set_places(league_id, id, 9).is_empty() and not draft.set_places(id, league_id, 1).is_empty() and not draft.set_places(id, id, 1).is_empty(),
		"but not more than there are, nor in a league")
	check(draft.set_places(league_id, id, 0).is_empty() and draft.places_from(league_id).is_empty(), "and takes them back")
	check(draft.set_places(league_id, id, 1).is_empty() and draft.change_competition(id, {"tier": 1, "at_venue": false}.merged(cup)).is_empty()
		and int(draft.competition(id)["tier"]) == 1 and str(draft.competition(id)["venue_id"]).is_empty(), "one is changed")
	var rules := {"format": "swiss", "team_count": 16, "opening_length": 1, "final_length": 5, "half_rounds": 12, "overtime_rounds": 4}
	check(draft.change_competition(id, rules.merged(cup)).is_empty(), "one gets a format and rules of its own")
	var changed := draft.competition(id)
	check(rules.keys().all(func(key: String) -> bool: return str(changed[key]) == str(rules[key])) and int(changed["series_length"]) == 3
		and CareerRecords.CompetitionRecord.from_row(changed).half_rounds == 12, "and keeps them")
	check(draft.change_competition(id, {"format": "ladder", "round_days": 14}.merged(cup)).is_empty() and draft.change_competition(id, {"format": "double"}.merged(cup)).is_empty(),
		"every format can be chosen")
	check(draft.remove_competition(id).is_empty() and draft.competition(id).is_empty() and draft.places_from(league_id).is_empty() and draft.world.db.foreign_keys_are_valid(),
		"and removed, with the places in it")


func _test_empty() -> void:
	section("From nothing")
	var errors: Array[String] = []
	var empty := WorldDbDraft.start(null, "Blank", "Tester", errors, DRAFTS)
	check(empty != null and not empty.problems().is_empty(), "an empty world has everything to do")
	if empty != null:
		check(not empty.describe(" ", "", "").is_empty(), "and keeps a name")
		_build_small_world(empty)
		check(empty.problems().is_empty(), "six clubs and a league make a world (%s)" % ", ".join(empty.problems()))
		_play(empty, "a world made from nothing")
		empty.close()


func _test_publish(draft: WorldDbDraft, library: WorldDatabases) -> void:
	section("Publishing")
	var club := str(draft.world.organisation_rows()[2]["id"])
	var someone := draft.roster(club)[0]
	draft.release_player(str(someone["player_id"]))
	check(not draft.publish(library).is_empty() and not library.list().any(func(entry: Dictionary) -> bool: return not bool(entry["builtin"])), "not with problems")
	check(draft.sign_player(str(someone["player_id"]), club, StringName(str(someone["role"])), false, 700).is_empty() and draft.publish(library).is_empty(), "a sound one goes into the library")
	check(draft.world.version() == 1 and draft.publish(library).is_empty() and draft.world.version() == 1, "as version 1, also when nothing changed")
	var newcomer := str(draft.add_organisation(_club({"name": "Newcomers", "tier": 3}))["id"])
	_fill(draft, newcomer, 0)
	check(draft.publish(library).is_empty() and draft.world.version() == 2, "a new club can come along, as version 2")
	_play(draft, "the edited world", newcomer)
	var found := library.list().filter(func(entry: Dictionary) -> bool: return not bool(entry["builtin"]))
	check(found.size() == 1 and str(found[0]["name"]) == "My world", "once, under its name")
	var world := library.open_database(str(found[0]["path"]))
	check(world != null and world.organisation_count() == draft.world.organisation_count() and world.validate().is_empty(), "and opens like any other")
	if world != null:
		check(world.version() == draft.world.version(), "with its version")
		world.close()
	var again := library.import_database(str(found[0]["path"]))
	check(bool(again["requires_confirmation"]) and int(again["version"]) == 2 and int(again["old_version"]) == 2, "importing one says which version would replace which")


## The screens, over the same operations.
func _test_editor(library: WorldDatabases) -> void:
	section("The editor")
	var app := tree.root.get_node("App")
	app.call("go_to", &"database_editor")
	await wait_frames(3)
	var editor := tree.current_scene
	editor.set("library", library)
	editor.set("draft_dir", TEST_ROOT + "/screen")
	editor.call("show_drafts")
	(editor.get("name_edit") as LineEdit).text = ""
	check(not str(editor.call("create_draft")).is_empty() and WorldDbDraft.list(TEST_ROOT + "/screen").is_empty(), "a database needs a name, and leaves nothing behind")
	(editor.get("name_edit") as LineEdit).text = "On screen"
	check(str(editor.call("create_draft")).is_empty(), "a copy of the shipped world opens")
	var draft := editor.get("draft") as WorldDbDraft
	var boxes := editor.get("map_boxes") as Dictionary
	check(boxes.size() >= CareerMaps.OFFICIAL.size() and (boxes[CareerMaps.OFFICIAL[0]] as CheckBox).button_pressed, "the maps it is played on are ticked")
	(boxes[CareerMaps.OFFICIAL[0]] as CheckBox).button_pressed = false
	check(draft.map_pool().size() == CareerMaps.OFFICIAL.size() - 1 and not draft.map_pool().has(CareerMaps.OFFICIAL[0]), "and can be left out")
	for id: StringName in [&"organisations", &"players", &"competitions"]:
		editor.call("show_page", id)
		var page := editor.get("records") as RecordsPage
		var first := page.current_id
		check(page.keep() and not first.is_empty() and page.save_button.disabled, "%s: one is shown, nothing to save" % id)
		var made := page.add_record()
		check(not made.is_empty() and page.current_id == made, "one is added")
		var again := page.add_record()
		check(not again.is_empty() and again != made, "and another")
		page.remove_current()
		check(page.current_id != again, "and removed again")
		page.choose(made)
		var key := "nickname" if id == &"players" else "name"
		var edit := page.form.fields[key] as LineEdit
		edit.text = " "
		edit.text_changed.emit(" ")
		page.choose(first)
		check(page.current_id == made and not (editor.get("message") as Label).text.is_empty() and not bool(editor.call("show_page", &"overview")),
			"a change that is refused stays on screen")
		edit.text = "Edited %s" % id
		edit.text_changed.emit(edit.text)
		page.choose(first)
		check(page.current_id == first and page.search_edit.text.is_empty(), "a good one is saved on the way")
		page.search_edit.text = "edited"
		page.refresh_list()
		check(page.list.item_count == 1, "and found by searching")
		if id == &"players":
			page.choose(made)
			var ranges := (page as DbPlayersPage).ranges_form
			((ranges.fields["aim"] as HBoxContainer).get_child(2) as SpinBox).value = 71
			page.choose(first)
			check(draft.world.ranges(made)[&"aim"].y == 71, "abilities are saved on the way too")
		else:
			page.choose(made)
			page.remove_current()
	editor.call("show_page", &"organisations")
	var teams := editor.get("records") as RecordsPage
	var club := teams.current_id
	var member := str(draft.roster(club)[0]["player_id"])
	_press(teams.details, "Release")
	check(draft.roster(club).all(func(row: Dictionary) -> bool: return str(row["player_id"]) != member), "a player is released")
	check(not str(editor.call("publish")).is_empty(), "a gap keeps it from being published")
	editor.call("show_page", &"organisations")
	teams = editor.get("records") as RecordsPage
	teams.choose(club)
	_press(teams.details, "Sign")
	check(draft.problems().is_empty() and str(editor.call("publish")).is_empty(), "until someone signs")
	check(library.list().any(func(entry: Dictionary) -> bool: return str(entry["name"]) == "On screen"), "then it is in the library")
	check(str(editor.call("export_copy", TEST_ROOT + "/shared.f2fdb")).is_empty() and FileAccess.file_exists(TEST_ROOT + "/shared.f2fdb"), "and can be shared")
	check(bool(editor.call("show_drafts")) and editor.get("draft") == null, "back to the list")
	editor.call("delete_draft", str(WorldDbDraft.list(TEST_ROOT + "/screen")[0]["path"]))
	check(WorldDbDraft.list(TEST_ROOT + "/screen").is_empty(), "a draft is deleted")
	app.call("go_to", &"main_menu")
	await wait_frames(3)


func _press(root: Node, text: String) -> void:
	for found: Node in root.find_children("*", "Button", true, false):
		if (found as Button).text == text:
			(found as Button).pressed.emit()
			return


func _fill(draft: WorldDbDraft, org_id: String, number: int) -> void:
	for index: int in WorldDatabase.MIN_STARTERS:
		var made := draft.add_player({"nickname": "new%d_%d" % [number, index], "preferred_role": String(WorldGenerator.ROSTER_ROLES[index])}.merged(PLAYER))
		draft.sign_player(str(made["id"]), org_id, WorldGenerator.ROSTER_ROLES[index], false, 400)


func _build_small_world(draft: WorldDbDraft) -> void:
	for number: int in 6:
		_fill(draft, str(draft.add_organisation(_club({"name": "Club %d" % number}))["id"]), number)
	draft.add_competition({"name": "Only League", "short_name": "OL", "kind": "league", "format": "playoffs", "region_id": "", "tier": 4, "team_count": 6,
		"start_month": 1, "start_day": 20, "round_days": 4, "at_venue": true, "venue_id": "", "prize_pool": 0})


## A career starts from the draft and lives through six weeks.
func _play(draft: WorldDbDraft, what: String, newcomer: String = "") -> void:
	var file := "%s/play/%s.f2fdb" % [TEST_ROOT, Ids.generate("play")]
	check(draft.export_to(file).is_empty(), "%s can be shared" % what)
	var saves := CareerSaves.new(TEST_ROOT + "/careers")
	var session := saves.create_career("Edited", {"first_name": "A", "last_name": "B", "nickname": "ab", "nation_id": "gb", "preferred_role": &"rifler",
		"difficulty": &"standard", "age": 18}, file)
	check(session.error.is_empty(), "a career starts in %s (%s)" % [what, session.error])
	if not session.error.is_empty():
		return
	check(session.repo.world.organisations_without_club().is_empty(), "every club has a home")
	if not newcomer.is_empty():
		check(int(session.repo.db.scalar("SELECT COUNT(*) FROM staff_contract WHERE organisation_id = ?;", [newcomer])) > 0, "the new club has staff")
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	check(CareerCalendar.advance_to(session.repo, 42, dice) and session.repo.current_day() == 42, "and weeks go by (%s)" % session.repo.db.last_error)
	check(int(session.repo.db.scalar("SELECT COUNT(*) FROM league_fixture;")) > 0, "with matches to play")
	session.close()


func _clean(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for folder: String in dir.get_directories():
		_clean(path.path_join(folder))
	for file: String in dir.get_files():
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
