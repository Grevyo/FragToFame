extends Node
## Application-level state and top-level scene routing. Autoloaded as "App".
##
## Every top-level scene change goes through [method go_to] so that cross-cutting concerns
## (mouse mode, future save prompts, network teardown) live in one place.

signal scene_changed(scene_id: StringName)

const VERSION: String = "0.1.0"

const SCENE_MAIN_MENU: StringName = &"main_menu"
const SCENE_CAREER_HUB: StringName = &"career_hub"
const SCENE_FPS_SANDBOX: StringName = &"fps_sandbox"
const SCENE_CREATION_STUDIO: StringName = &"creation_studio"
const SCENE_CAREER_SELECT: StringName = &"career_select"
const SCENE_MAP_SELECT: StringName = &"map_select"
const SCENE_SETTINGS: StringName = &"settings"
const SCENE_CREDITS: StringName = &"credits"
const SCENE_ARMOURY: StringName = &"armoury"
const SCENE_CHARACTER_CREATOR: StringName = &"character_creator"
const SCENE_DATABASE_EDITOR: StringName = &"database_editor"
const SCENE_COMMUNITY: StringName = &"community_content"
const SCENE_AIM_TRAINER: StringName = &"aim_trainer"
const SCENE_WORLD: StringName = &"world"
## Asks the hub to let time pass at once instead of opening a page ([method open_hub_at]).
const HUB_CONTINUE: StringName = &"continue"

const SCENE_PATHS: Dictionary[StringName, String] = {
	SCENE_MAIN_MENU: "res://scenes/main_menu/main_menu.tscn",
	SCENE_CAREER_HUB: "res://scenes/career_hub/career_hub.tscn",
	SCENE_FPS_SANDBOX: "res://scenes/fps_sandbox/fps_sandbox.tscn",
	SCENE_CREATION_STUDIO: "res://scenes/creation_studio/creation_studio.tscn",
	SCENE_CAREER_SELECT: "res://scenes/career_select/career_select.tscn",
	SCENE_MAP_SELECT: "res://scenes/map_select/map_select.tscn",
	SCENE_SETTINGS: "res://scenes/settings/settings_screen.tscn",
	SCENE_CREDITS: "res://scenes/credits/credits_screen.tscn",
	SCENE_ARMOURY: "res://scenes/armoury/armoury.tscn",
	SCENE_CHARACTER_CREATOR: "res://scenes/character_creator/character_creator.tscn",
	SCENE_DATABASE_EDITOR: "res://scenes/database_editor/database_editor.tscn",
	SCENE_COMMUNITY: "res://scenes/community/community_content.tscn",
	SCENE_AIM_TRAINER: "res://scenes/aim_trainer/aim_trainer.tscn",
	SCENE_WORLD: "res://scenes/world/world.tscn",
}

## Emitted after the open career moves to a later day.
signal career_day_changed()
## Someone in the career called this game to a match ([method open_match_call]).
signal match_call_changed()

## The page the hub opens at next, "" for its first ([method open_hub_at]).
var hub_page: StringName = &""
var hub_args: Dictionary = {}
## Where in the world outside the human is ("" = at home), and at which thing there, to come back to from the interface.
var world_place: StringName = &""
var world_spot: StringName = &""

var current_scene_id: StringName = SCENE_MAIN_MENU
## Map to load in the FPS runtime instead of the default sandbox arena (set by the editor).
var playtest_map: MapDocument = null
## Map chosen on the map select screen for the next FPS Sandbox load (consumed by the runtime;
## null = the development arena).
var sandbox_map: MapDocument = null
## Editor state preserved across a playtest so unsaved work is not lost. Consumed by the studio.
var editor_session: Dictionary = {}
## Playtest choices from the editor: starting team, spawn and whether to run a bot match.
var playtest_options: Dictionary = {}
## Match the FPS runtime should run when it next loads (consumed by the runtime).
var pending_match_setup: MatchSetup = null
var pending_match_rules: MatchRules = null
var pending_match_map: MapDocument = null
## Runtime options for the pending match, e.g. {"opponents": "bots", "skill": "normal"}.
var pending_match_options: Dictionary = {}
## A friend's match the FPS runtime should join when it next loads: {address, port, code, player_id}.
var pending_shared: Dictionary = {}
## The match a friend's computer called this game to: {address, port, code, title, until (msec)}.
var match_call: Dictionary = {}
## Who to call once the match this game runs is open: {ids, port, code, title}.
var _to_call: Dictionary = {}
## Training drill the FPS runtime should run when it next loads: {drill, map, career}.
var pending_training: Dictionary = {}
## The most recent training outcome produced by the FPS runtime.
var last_training_result: TrainingResult = null
## The most recent match outcome produced by the FPS runtime.
var last_match_result: MatchResult = null
## The open career (null when none is loaded). Career data stays inside its repository.
var career: CareerSession = null
var career_saves := CareerSaves.new()
## Something to tell on the career select screen, once.
var career_kind: String = "player"
var career_notice: String = ""

var _active_fixture_id: String = ""
## Save that started the running training drill or scrim ("" = not a career session).
var _training_save_id: String = ""
var _scrim_opponent: String = ""
## How good the opponents of the running scrim are (mean ability).
var _scrim_level: float = 0.0
var _active_fixture_save_id: String = ""
## Holds a result in memory if SQLite could not publish it on the first attempt.
var _unsaved_fixture_results: Dictionary[String, MatchResult] = {}


func _ready() -> void:
	InputActions.register_defaults()
	InputBindings.load_file()  # The player's saved key bindings replace the defaults.
	AudioSettings.apply()  # The audio buses and the player's saved volumes.
	PlaySettings.apply_window(get_window(), true)
	PlaySettings.apply_size(get_window())
	if DisplayServer.get_name() != "headless":
		var music := MusicPlayer.new()
		add_child(music)
		scene_changed.connect(func(scene_id: StringName) -> void: music.play(MusicPlayer.track_for(scene_id)))
		music.play(MusicPlayer.MENU)
	if DisplayServer.get_name() != "headless":
		WeaponVisual.preload_models()  # In the background, ready for the first match.
	var theme := F2FTheme.build()
	get_tree().root.theme = theme
	# Controls under a CanvasLayer do not inherit the Window theme; they fall back to the default
	# theme. Merging ours into it makes HUDs and editor overlays use the same styling.
	ThemeDB.get_default_theme().merge_with(theme)
	_follow_friends.call_deferred()


func _follow_friends() -> void:
	CareerSync.joined.connect(_on_joined_friend)
	CareerSync.left.connect(_on_left_friend)
	CareerSync.match_called.connect(_on_match_called)


## Switches the active top-level scene. Returns OK, or an error if the ID is unknown or loading fails.
func go_to(scene_id: StringName) -> Error:
	if not SCENE_PATHS.has(scene_id):
		push_error("App.go_to: unknown scene id '%s'" % scene_id)
		return ERR_DOES_NOT_EXIST
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var err: Error = get_tree().change_scene_to_file(SCENE_PATHS[scene_id])
	if err != OK:
		push_error("App.go_to: failed to load '%s' (error %d)" % [SCENE_PATHS[scene_id], err])
		return err
	current_scene_id = scene_id
	if scene_id == SCENE_FPS_SANDBOX and CareerSync.has_company():
		CareerSync.set_ready(false)  # Busy: the days wait.
	if scene_id != SCENE_FPS_SANDBOX:
		_active_fixture_id = ""
		_active_fixture_save_id = ""
	scene_changed.emit(scene_id)
	return OK


# --- Career ----------------------------------------------------------------------------------

## A friend's career is open: the hub shows this game's copy of it ([CareerSyncClient]).
func _on_joined_friend() -> void:
	if career != null:
		career.close()
	career = CareerSync.client.session
	go_to(SCENE_CAREER_HUB)


func _on_left_friend(reason: String) -> void:
	if career == null or not career.is_guest():
		return
	career = null
	if reason.is_empty():
		return
	career_notice = reason
	# A match or drill being played goes on.
	if current_scene_id != SCENE_FPS_SANDBOX:
		go_to(SCENE_CAREER_SELECT)


## Main-menu entry: the hub if a career is open, otherwise the career select screen.
## The career screen for "player" or "manager" careers.
func open_careers(kind: String) -> Error:
	career_kind = kind
	return go_to(SCENE_CAREER_SELECT)


## The player of the open career stops and becomes a manager in the same world. Returns "" or why not.
func become_manager() -> String:
	if not has_career() or career.is_manager():
		return "Only a player can do this."
	if career.is_guest() or CareerSync.has_company():
		return "Do this when you are alone in your own career."
	var problem := career_saves.become_manager(career)
	if problem.is_empty():
		go_to(SCENE_CAREER_HUB)
	return problem


func open_career_hub() -> Error:
	return go_to(SCENE_CAREER_HUB if has_career() else SCENE_CAREER_SELECT)


## Where a career begins when it is opened: in the human's room, or straight in the interface ([constant PlaySettings.ROOM]).
func enter_career() -> Error:
	world_place = &""
	world_spot = &""
	return go_to(SCENE_WORLD) if has_career() and PlaySettings.is_on(PlaySettings.ROOM) else open_career_hub()


## Opens the hub at a page ("" = its first), or lets time pass ([constant HUB_CONTINUE]).
func open_hub_at(page: StringName, args: Dictionary = {}) -> Error:
	hub_page = page
	hub_args = args
	return open_career_hub()


## FPS scenes receive the equipped snapshot through App, never a career database.
func match_look() -> CharacterAppearance:
	if has_career() and not career.human_player_id.is_empty():
		return CareerCloset.appearance(CareerCloset.read(career.repo, career.human_player_id), CareerCloset.FPS)
	return CharacterAvatar.player_look()


func match_model(id: StringName) -> StringName:
	if id == EquipmentCatalog.KNIFE and has_career() and not career.human_player_id.is_empty():
		var state := CareerCloset.read(career.repo, career.human_player_id)
		return StringName(state.get("knife", WeaponModels.DEFAULT_KNIFE))
	return CosmeticProfile.current().model_for(id)


func match_loadout(model: StringName) -> Dictionary:
	var kit := CosmeticProfile.current().loadout(model)
	if has_career() and not career.human_player_id.is_empty():
		var state := CareerCloset.read(career.repo, career.human_player_id)
		var magnets: Dictionary = state.get("magnets", {})
		kit["magnets"] = magnets.get(String(model), ["", "", "", "", ""])
		var equipped: Dictionary = state.get("coats", {})
		var coat := str(equipped.get(String(model), kit["coat"]))
		if CoatLibrary.coat(coat).get("source", "") == CoatLibrary.SOURCE_OFFICIAL and not CareerCloset.owns(state, CareerCloset.FPS, "", CareerCloset.COAT + coat):
			coat = ""
		kit["coat"] = coat
	return kit


func has_career() -> bool:
	return career != null and career.is_ok()


## Opens a saved career and makes it current. Returns "" or an error message.
func load_career(save_id: String) -> String:
	close_career()
	var session := career_saves.open_career(save_id)
	if not session.is_ok():
		return session.error
	career = session
	return ""


## Starts a new career from a world database ("" = the shipped default) and makes it current.
## Returns "" or an error message.
func new_career(save_name: String, human_profile: Dictionary, database_path: String = "") -> String:
	var session := career_saves.create_career(save_name, human_profile, database_path)
	if not session.is_ok():
		return session.error
	close_career()
	career = session
	return ""


func close_career() -> void:
	if career != null and is_instance_valid(CareerSync):
		CareerSync.stop()
	if career != null:
		career.close()
	career = null


## Any playable map by ID: an official map, the development arena or a map the player saved.
func map_by_id(map_id: String) -> MapDocument:
	return OfficialMaps.find_map(map_id, MapStorage.new())


## Practice match against an organisation of the open career (bots use the players' abilities).
func start_practice_against(org_id: String, map_id: String = MapTemplates.SANDBOX_ARENA_ID) -> Error:
	if not has_career():
		return ERR_UNCONFIGURED
	var map := map_by_id(map_id)
	if map == null:
		return ERR_DOES_NOT_EXIST
	var setup := CareerMatches.practice_setup(career.repo, career.human_player_id, org_id, map.map_id)
	if setup == null:
		return ERR_DOES_NOT_EXIST
	return start_match(setup, MatchRules.practice(setup.max_rounds), map, {"opponents": "bots"})


## Opens a training drill ([TrainingDrills]) in the FPS runtime. With [param for_career] the
## result is recorded to the open career when it finishes.
func start_training(drill: StringName, for_career: bool = true) -> Error:
	if not TrainingDrills.is_drill(drill):
		return ERR_INVALID_PARAMETER
	var map: MapDocument
	match str(TrainingDrills.DRILLS[drill]["map"]):
		TrainingDrills.MAP_COURSE:
			map = MapTemplates.training_course()
		TrainingDrills.MAP_AIM:
			map = MapTemplates.aim_room(drill == TrainingDrills.PEEK)
		_:
			map = MapTemplates.training_range()
	_active_fixture_id = ""
	_scrim_opponent = ""
	_training_save_id = career.save_id if for_career and has_career() else ""
	playtest_map = null
	pending_training = {"drill": drill, "map": map, "career": not _training_save_id.is_empty()}
	var error := go_to(SCENE_FPS_SANDBOX)
	if error != OK:
		pending_training = {}
	return error


func has_pending_training() -> bool:
	return not pending_training.is_empty()


func consume_pending_training() -> Dictionary:
	var drill := pending_training
	pending_training = {}
	return drill


## True while the runtime's drill or scrim reports to the open career.
func is_career_training() -> bool:
	return not _training_save_id.is_empty()


## Receives a finished drill from the FPS runtime. Returns what happened to it.
func report_training_finished(result: TrainingResult) -> String:
	last_training_result = result
	AimScores.add(result)
	if _training_save_id.is_empty():
		return "Kept with your scores in the Aim Trainer." if result.completed else "Not finished: not kept."
	if not has_career() or career.save_id != _training_save_id:
		return "The career that started this drill is no longer open."
	return await career.act(&"training", [result.to_dict()])


## A 5v5 scrim against an organisation (your own team's players beside you when signed). The
## result is recorded as a training session, never as a fixture.
func start_scrim(org_id: String) -> Error:
	if not has_career():
		return ERR_UNCONFIGURED
	var map := map_by_id(OfficialMaps.DEFAULT_ID)
	if map == null:
		map = MapTemplates.sandbox_arena()
	var setup := CareerMatches.practice_setup(career.repo, career.human_player_id, org_id, map.map_id, 8)
	if setup == null:
		return ERR_DOES_NOT_EXIST
	setup.competition = "Scrim"
	var error := start_match(setup, MatchRules.practice(setup.max_rounds), map, {"opponents": "bots", "scrim": true})
	if error == OK:
		_training_save_id = career.save_id
		_scrim_opponent = setup.away_team_name
		_scrim_level = CareerMatchSimulator.lineup_strength(setup.away_lineup, {})
	return error


## A Continue to run an event at a time ([CalendarRun]); finished already when it cannot start.
## Pass it to [method finish_calendar_run] once it is over.
func begin_continue() -> CalendarRun:
	var problem := _calendar_blocker()
	if not problem.is_empty():
		return CalendarRun.refused(problem, false)
	return CalendarRun.continue_run(career.repo, career.human_player_id)


## A holiday to run an event at a time ([method CalendarRun.holiday_run]): a set number of days, 0 = until
## the next inbox message, -1 = to the end of the year.
func begin_holiday(days: int, simulate_matches: bool = false) -> CalendarRun:
	var problem := _calendar_blocker()
	if not problem.is_empty():
		return CalendarRun.refused(problem, true)
	return CalendarRun.holiday_run(career.repo, career.human_player_id, days, simulate_matches and can_skip_matches())


## Announces the new date after a finished run and returns its outcome.
func finish_calendar_run(run: CalendarRun) -> Dictionary:
	if bool(run.outcome.get("ok", false)):
		career_day_changed.emit()
	return run.outcome


func _calendar_blocker() -> String:
	if not has_career():
		return "Open a career first."
	if has_unsaved_fixture_result():
		return "Save the completed match result before moving on."
	return ""


## Accepts a trial invitation (books the trial match) or a contract offer (signs). "" or why not.
func accept_career_offer(offer_id: String) -> String:
	if not has_career():
		return "Open a career first."
	var problem := str(await career.act(&"accept_offer", [offer_id]))
	if problem.is_empty():
		career_day_changed.emit()
	return problem


## Contract talks on an offer: asks once for more, or ([param about] "ask_promise") for a starting place. Returns {ok, message}.
func negotiate_career_offer(offer_id: String, about: StringName = &"negotiate") -> Dictionary:
	if not has_career():
		return {"ok": false, "message": "Open a career first."}
	return await career.act(about, [offer_id])


func decline_career_offer(offer_id: String) -> String:
	if not has_career():
		return "Open a career first."
	return await career.act(&"decline_offer", [offer_id])


## Whether the player may have their own matches simulated: a help for testing, in the editor and in builds
## made with the "playtest" feature (the owner's local build).
func can_skip_matches() -> bool:
	return OS.is_debug_build() or OS.has_feature("playtest")


## TESTING OPTION: simulates the pending career match (and the rest of a league series)
## instead of playing it. Returns {ok, message}.
func simulate_career_fixture() -> Dictionary:
	if not has_career():
		return {"ok": false, "message": "Open a career first."}
	if has_unsaved_fixture_result():
		return {"ok": false, "message": "Save the completed match result first."}
	var outcome := CareerMatchSimulator.simulate_pending(career.repo, career.human_player_id, null, not CareerSync.has_company())
	if bool(outcome["ok"]):
		career_day_changed.emit()
	return outcome


## Spending the human's own money ([CareerSpending]). Each returns "" or why not.
func hire_career_service(service_id: String) -> String:
	return await career.act(&"hire_service", [service_id]) if has_career() else "Open a career first."


func cancel_career_service(service_id: String) -> String:
	return await career.act(&"cancel_service", [service_id]) if has_career() else "Open a career first."


func buy_career_bootcamp() -> String:
	return await career.act(&"bootcamp") if has_career() else "Open a career first."


## [param party]: who queues with the player ([MatchLobby]).
func schedule_career_fixture(map_id: String = MapTemplates.SANDBOX_ARENA_ID, party: Array[String] = []) -> String:
	if not has_career():
		return "Open a career first."
	if map_by_id(map_id) == null:
		return "The chosen map is unavailable."
	if CareerSync.is_hosting():
		return CareerFixtures.schedule(career.repo, career.human_player_id, map_id, party, CareerSync.others_here())
	return await career.act(&"schedule", [map_id, party])


func start_career_fixture(fixture_id: String) -> String:
	if not has_career():
		return "Open a career first."
	if has_unsaved_fixture_result():
		return "Save the completed match result before playing another fixture."
	if CareerSync.client.moving:
		return CareerSyncHost.DAYS_PASS
	var fixture := career.repo.fixture_by_id(fixture_id)
	if fixture == null or fixture.player_id != career.human_player_id or fixture.result != null:
		return "This fixture is unavailable or already completed."
	if not CareerFixtures.can_start(career.repo, fixture):
		return "This match starts at %s. Continue goes on to it." % GameDate.format_at(fixture.scheduled_day, fixture.kick_off)
	var setup := fixture.setup
	var map := map_by_id(setup.map_id)
	if map == null:
		return "You do not have %s, the map of this match. Install the pack this world came in (main menu, Community Content)." % CareerMaps.name_of(setup.map_id)
	var options := {"opponents": "bots", "career_fixture": true}
	if CareerSync.has_company():
		_invite_friends(setup, options)
	var err := start_match(setup, MatchRules.competitive(setup.max_rounds), map, options)
	if err != OK:
		return "Could not open the FPS runtime: %s." % error_string(err)
	_active_fixture_id = fixture_id
	_active_fixture_save_id = career.save_id
	return ""


func has_unsaved_fixture_result() -> bool:
	return has_career() and _unsaved_fixture_results.has(career.save_id)


func retry_career_result() -> String:
	if not has_unsaved_fixture_result():
		return "There is no match result waiting to be saved."
	var result := _unsaved_fixture_results[career.save_id]
	var error := ""
	if career.is_guest():
		error = await career.act(&"result", [result.to_dict(), result.events])
	else:
		error = CareerFixtures.record_result(career.repo, career.human_player_id, result, false, not CareerSync.has_company())
	if error.is_empty():
		_unsaved_fixture_results.erase(career.save_id)
	return error


## Receives the same result signal from every FPS match. Only an active career fixture may write.
func report_match_finished(result: MatchResult) -> String:
	last_match_result = result
	if not _scrim_opponent.is_empty():
		return await _record_scrim(result)
	if _active_fixture_id.is_empty():
		return ""
	if career == null and result.fixture_id == _active_fixture_id and _active_fixture_save_id.begins_with("coop_"):
		_unsaved_fixture_results[_active_fixture_save_id] = result
		return "Your friend's career is closed. Join it again and save this match from Home."
	if not has_career() or career.save_id != _active_fixture_save_id or result.fixture_id != _active_fixture_id:
		return "The finished match does not match the active career fixture."
	_unsaved_fixture_results[career.save_id] = result
	var error := await retry_career_result()
	return "Result saved to your career." if error.is_empty() else error


func _record_scrim(result: MatchResult) -> String:
	var opponent := _scrim_opponent
	_scrim_opponent = ""
	if not has_career() or career.save_id != _training_save_id:
		return "The career that started this scrim is no longer open."
	var counts := MatchStatistics.calculate(result)
	var human: Dictionary = counts.get(career.human_player_id, {})
	var metrics := {"won": result.winner_side() == "home",
		"score_for": result.home_score, "score_against": result.away_score, "opponent": opponent, "level": roundi(_scrim_level),
		"kills": int(human.get("kills", 0)), "deaths": int(human.get("deaths", 0)),
		"rating": MatchStatistics.rating(human) if not human.is_empty() else 0.0,
		"teammates": _scrim_teammates(result, counts)}
	return await career.act(&"training", [TrainingResult.make(TrainingDrills.SCRIM, metrics, true).to_dict()])


## The human's side in a scrim: [{player_id, kills, deaths, rating}] for each teammate who played.
func _scrim_teammates(result: MatchResult, counts: Dictionary[String, Dictionary]) -> Array[Dictionary]:
	var mates: Array[Dictionary] = []
	var lineup: Variant = (result.events.front() as Dictionary).get("lineup") if not result.events.is_empty() else null
	if not lineup is Dictionary or not (lineup as Dictionary).has(career.human_player_id):
		return mates
	var side := int(lineup[career.human_player_id])
	for player: Variant in lineup:
		var id := str(player)
		if id != career.human_player_id and int(lineup[player]) == side and counts.has(id):
			mates.append({"player_id": id, "kills": int(counts[id]["kills"]), "deaths": int(counts[id]["deaths"]),
				"rating": MatchStatistics.rating(counts[id])})
	return mates


## Opens the FPS runtime on [param doc]; [param session] is restored when the editor reopens.
func start_playtest(doc: MapDocument, session: Dictionary, options: Dictionary = {}) -> Error:
	_active_fixture_id = ""
	_active_fixture_save_id = ""
	playtest_map = doc
	playtest_options = options
	editor_session = session
	return start_playtest_with_bots() if bool(options.get("bots", false)) else go_to(SCENE_FPS_SANDBOX)


## Opens the FPS Sandbox on [param doc] (free roam; chosen on the map select screen).
func start_sandbox(doc: MapDocument) -> Error:
	_active_fixture_id = ""
	_active_fixture_save_id = ""
	playtest_map = null
	sandbox_map = doc
	return go_to(SCENE_FPS_SANDBOX)


func is_playtesting() -> bool:
	return playtest_map != null


func end_playtest() -> Error:
	playtest_map = null
	playtest_options = {}
	return go_to(SCENE_CREATION_STUDIO)


## Starts or restarts a bot match on the current editor snapshot.
func start_playtest_with_bots() -> Error:
	if playtest_map == null:
		return ERR_UNCONFIGURED
	return start_practice_match(playtest_map, &"normal", {
		"editor_playtest": true,
		"playtest_team": playtest_options.get("team", "attack"),
		"playtest_spawn": playtest_options.get("spawn", 0),
	})


## Starts a local practice match (MR3, 5v5 with bot teammates and opponents) on [param doc], or the sandbox arena.
func start_practice_match(doc: MapDocument = null, skill: StringName = &"normal", options: Dictionary = {}) -> Error:
	var map := doc if doc != null else MapTemplates.sandbox_arena()
	var setup := MatchSetup.new()
	setup.fixture_id = Ids.generate("practice")
	setup.competition = "Practice"
	setup.home_team_id = "team_practice_player"
	setup.home_team_name = "You"
	setup.away_team_id = "team_practice_bots"
	setup.away_team_name = "Practice Bots"
	setup.max_rounds = 3
	setup.map_id = map.map_id
	var match_options := {"opponents": "bots", "skill": String(skill)}
	match_options.merge(options)
	return start_match(setup, MatchRules.practice(setup.max_rounds), map, match_options)


## Opens the FPS runtime to play [param setup] under [param rules] on [param map].
func start_match(setup: MatchSetup, rules: MatchRules, map: MapDocument, options: Dictionary = {}) -> Error:
	_active_fixture_id = ""
	_active_fixture_save_id = ""
	_training_save_id = ""
	_scrim_opponent = ""
	last_match_result = null
	pending_match_options = options
	pending_match_setup = setup
	pending_match_rules = rules
	pending_match_map = map
	if not bool(options.get("editor_playtest", false)):
		playtest_map = null
	var error := go_to(SCENE_FPS_SANDBOX)
	if error != OK:
		consume_pending_match()
	return error


## Joins a match a friend's computer runs ([SharedMatch]). Nothing is recorded here: the
## computer that runs the match does that.
func join_shared_match(address: String, port: int, code: String, player_id: String) -> Error:
	_active_fixture_id = ""
	_active_fixture_save_id = ""
	_training_save_id = ""
	_scrim_opponent = ""
	playtest_map = null
	pending_shared = {"address": address, "port": port, "code": code, "player_id": player_id}
	var error := go_to(SCENE_FPS_SANDBOX)
	if error != OK:
		pending_shared = {}
	return error


## Friends who are here and in the line-ups play the match themselves, on this computer's match.
func _invite_friends(setup: MatchSetup, options: Dictionary) -> void:
	_to_call = {}
	var friends := CareerMatches.let_in(setup, CareerSync.others_here())
	if friends.is_empty():
		return
	var ids: Array[String] = []
	for friend: Dictionary in friends:
		ids.append(str(friend["player_id"]))
	var port := CareerSync.match_port()
	var code := Crypto.new().generate_random_bytes(8).hex_encode()
	options["shared"] = {"friends": friends, "own_name": career.repo.human_name(career.human_player_id), "port": port, "code": code}
	_to_call = {"ids": ids, "port": port, "code": code,
		"title": "%s: %s vs %s" % [setup.competition, setup.home_team_name, setup.away_team_name]}


## The FPS runtime opened the match for friends (or could not: bots then play for them).
func shared_match_opened(open: bool) -> void:
	if open and not _to_call.is_empty() and CareerSync.has_company():
		CareerSync.call_to_match(_to_call["ids"] as Array[String], int(_to_call["port"]), str(_to_call["code"]), str(_to_call["title"]))
	_to_call = {}


## Someone in the career is starting a match this game's player is in. The hub asks ([signal match_call_changed]).
func _on_match_called(address: String, port: int, code: String, title: String) -> void:
	match_call = {"address": address, "port": port, "code": code, "title": title,
		"until": Time.get_ticks_msec() + int(MatchFriends.WAIT_SECONDS * 1000.0)}
	match_call_changed.emit()


## The call still open ({} when there is none or the host has stopped waiting).
func open_match_call() -> Dictionary:
	if not match_call.is_empty() and Time.get_ticks_msec() >= int(match_call["until"]):
		match_call = {}
	return match_call


func answer_match_call() -> Error:
	var call := open_match_call()
	match_call = {}
	if call.is_empty() or not has_career():
		return ERR_UNAVAILABLE
	return join_shared_match(str(call["address"]), int(call["port"]), str(call["code"]), career.human_player_id)


func consume_pending_shared() -> Dictionary:
	var invitation := pending_shared
	pending_shared = {}
	return invitation


func has_pending_match() -> bool:
	return pending_match_setup != null


## Hands the pending match to the runtime exactly once: [setup, rules, map, options].
func consume_pending_match() -> Array:
	var match_data: Array = [pending_match_setup, pending_match_rules, pending_match_map, pending_match_options]
	pending_match_setup = null
	pending_match_rules = null
	pending_match_map = null
	pending_match_options = {}
	return match_data


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		close_career()


func quit_game() -> void:
	get_tree().quit()
