extends SceneTree
## Headless test runner. Runs every suite in SUITES and exits with 0 (all passed) or 1.
##
## Run:  <godot> --headless --path <project> --script res://tests/run_tests.gd
## One or more suites only (file name contains the text):  ... run_tests.gd -- --suite=map_creator
## A whole file name picks exactly that suite (tools/validate.ps1 runs one process per suite).
##
## Suites are loaded at runtime (not preloaded) so they can reference autoload singletons such
## as App, which do not exist yet when this script itself is compiled.

const SUITES: Array[String] = [
	"res://tests/suites/foundation_suite.gd",
	"res://tests/suites/closet_suite.gd",
	"res://tests/suites/match_contract_suite.gd",
	"res://tests/suites/career_sync_suite.gd",
	"res://tests/suites/world_db_draft_suite.gd",
	"res://tests/suites/match_session_suite.gd",
	"res://tests/suites/shared_match_suite.gd",
	"res://tests/suites/map_editor_suite.gd",
	"res://tests/suites/combat_suite.gd",
	"res://tests/suites/utility_suite.gd",
	"res://tests/suites/movement_suite.gd",
	"res://tests/suites/match_rules_suite.gd",
	"res://tests/suites/practice_match_suite.gd",
	"res://tests/suites/ai_suite.gd",
	"res://tests/suites/bot_match_suite.gd",
	"res://tests/suites/bot_utility_suite.gd",
	"res://tests/suites/team_call_suite.gd",
	"res://tests/suites/sound_suite.gd",
	"res://tests/suites/settings_suite.gd",
	"res://tests/suites/database_suite.gd",
	"res://tests/suites/career_db_suite.gd",
	"res://tests/suites/career_flow_suite.gd",
	"res://tests/suites/tactic_editor_suite.gd",
	"res://tests/suites/map_creator_suite.gd",
	"res://tests/suites/map_shapes_suite.gd",
	"res://tests/suites/official_map_suite.gd",
	"res://tests/suites/controls_suite.gd",
	"res://tests/suites/cosmetics_suite.gd",
	"res://tests/suites/knife_suite.gd",
	"res://tests/suites/frame_cost_suite.gd",
	"res://tests/suites/character_suite.gd",
	"res://tests/suites/sim_map_suite.gd",
	"res://tests/suites/sim_bake_suite.gd",
	"res://tests/suites/round_plan_suite.gd",
	"res://tests/suites/round_sim_suite.gd",
	"res://tests/suites/sim_events_suite.gd",
	"res://tests/suites/match_people_suite.gd",
	"res://tests/suites/match_timeline_suite.gd",
	"res://tests/suites/match_balance_suite.gd",
	"res://tests/suites/sim_economy_suite.gd",
	"res://tests/suites/career_fixture_suite.gd",
	"res://tests/suites/match_statistics_suite.gd",
	"res://tests/suites/career_development_suite.gd",
	"res://tests/suites/career_competitions_suite.gd",
	"res://tests/suites/career_calendar_suite.gd",
	"res://tests/suites/career_clock_suite.gd",
	"res://tests/suites/world_simulation_suite.gd",
	"res://tests/suites/calendar_run_suite.gd",
	"res://tests/suites/world_foundation_suite.gd",
	"res://tests/suites/team_week_suite.gd",
	"res://tests/suites/competitions_suite.gd",
	"res://tests/suites/management_suite.gd",
	"res://tests/suites/club_business_suite.gd",
	"res://tests/suites/player_market_suite.gd",
	"res://tests/suites/manager_career_suite.gd",
	"res://tests/suites/career_modes_suite.gd",
	"res://tests/suites/match_lobby_suite.gd",
	"res://tests/suites/career_offers_suite.gd",
	"res://tests/suites/own_manager_suite.gd",
	"res://tests/suites/own_agent_suite.gd",
	"res://tests/suites/own_life_suite.gd",
	"res://tests/suites/achievements_suite.gd",
	"res://tests/suites/nations_suite.gd",
	"res://tests/suites/looking_up_suite.gd",
	"res://tests/suites/voices_suite.gd",
	"res://tests/suites/boardroom_suite.gd",
	"res://tests/suites/development_plans_suite.gd",
	"res://tests/suites/year_goals_suite.gd",
	"res://tests/suites/following_suite.gd",
	"res://tests/suites/buyouts_suite.gd",
	"res://tests/suites/season_awards_suite.gd",
	"res://tests/suites/world_seasons_suite.gd",
	"res://tests/suites/world_cups_suite.gd",
	"res://tests/suites/match_engine_suite.gd",
	"res://tests/suites/training_suite.gd",
	"res://tests/suites/aim_trainer_suite.gd",
	"res://tests/suites/room_suite.gd",
	"res://tests/suites/town_suite.gd",
	"res://tests/suites/life_story_suite.gd",
	"res://tests/suites/people_suite.gd",
	"res://tests/suites/press_suite.gd",
	"res://tests/suites/match_viewer_suite.gd",
	"res://tests/suites/community_suite.gd",
	"res://tests/suites/player_growth_suite.gd",
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("== Frag to Fame headless tests ==")
	await process_frame
	var passed := 0
	var failed := 0
	var only: Array[String] = []
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--suite="):
			only.append(argument.trim_prefix("--suite="))
	for path: String in SUITES:
		if not only.is_empty() and not only.any(func(text: String) -> bool:
				return path.get_file() == text if text.ends_with(".gd") else path.get_file().contains(text)):
			continue
		var script := load(path) as GDScript
		var suite: TestSuite = script.new() as TestSuite if script != null and script.can_instantiate() else null
		if suite == null:
			printerr("  FAIL  could not load suite %s" % path)
			failed += 1
			continue
		suite.tree = self
		print("\n## %s" % suite.suite_name())
		await suite.run()
		passed += suite.passed
		failed += suite.failed
	print("\n== %d passed, %d failed ==" % [passed, failed])
	quit(1 if failed > 0 else 0)
