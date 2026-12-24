extends TestSuite
## The team week: how a week is planned, what sessions are worth and what they leave on people, and
## a career in which every team works through its weeks, the human included.

const TEST_ROOT: String = "user://tests/team_week"
const PROFILE: Dictionary = {"first_name": "Ines", "last_name": "Holt", "nickname": "Tallow",
	"nation_id": "pt", "preferred_role": &"support", "difficulty": &"standard", "age": 19}


func suite_name() -> String:
	return "Team week (training, tiredness, injuries)"


func run() -> void:
	_clean(ProjectSettings.globalize_path(TEST_ROOT))
	_test_sessions()
	_test_condition()
	_test_planner()
	_test_engine()
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	await _test_world(app)
	app.call("close_career")
	app.set("career_saves", original)
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _rng(value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = value
	return rng


func _test_sessions() -> void:
	section("What a session is worth")
	check(TeamSessions.quality(80.0, 16, 14.0, 30.0) > TeamSessions.quality(40.0, 5, 8.0, -20.0) * 1.6,
		"good staff, facilities and a squad that works and gets on make a better session")
	var coach := {&"tactics": 80, &"mechanics": 40, &"development": 40}
	check(TeamSessions.leader(TeamSessions.TACTICS, [coach]) > TeamSessions.leader(TeamSessions.INDIVIDUAL, [coach])
		and is_equal_approx(TeamSessions.leader(TeamSessions.TACTICS, []), TeamSessions.UNLED), "staff are only good at leading what they know")
	check(TeamSessions.freshness(90.0) < TeamSessions.freshness(20.0), "tired players take in less")


func _test_condition() -> void:
	section("Tiredness, confidence and injuries")
	var worked := 25.0
	var older := 25.0
	var cared := 25.0
	for day: int in 40:
		worked = PlayerCondition.after_day(worked, 11.0, 20, 0.2)
		older = PlayerCondition.after_day(older, 11.0, 33, 0.2)
		cared = PlayerCondition.after_day(cared, 11.0, 20, 0.9)
	check(older > worked and worked > cared, "older players recover more slowly, and good care helps (%.0f, %.0f, %.0f)" % [older, worked, cared])
	check(PlayerCondition.felt_load(10.0, {"professionalism": 18}) < PlayerCondition.felt_load(10.0, {"professionalism": 4}),
		"people who look after themselves tire less")
	var playing := 50.0
	var benched := 50.0
	for day: int in 120:
		playing = PlayerCondition.confidence_after(playing, 2 if day % 7 == 0 else 0, 0.01 if day % 2 == 0 else 0.0)
		benched = PlayerCondition.confidence_after(benched, 0, 0.004 if day % 2 == 0 else 0.0)
	check(playing > 62.0 and benched < playing - 10.0, "playing and preparing build confidence over months; the bench does not (%.0f, %.0f)" % [playing, benched])
	check(PlayerCondition.injury_chance(80.0, 22, 0.5) > PlayerCondition.injury_chance(25.0, 22, 0.5) * 8.0, "overwork, not chance, gets people hurt")
	var fresh := {"tiredness": 20.0, "confidence": 75.0, "out_until": 0}
	var worn := {"tiredness": 80.0, "confidence": 40.0, "out_until": 0}
	check(PlayerCondition.points(fresh, 5) > 0.0 and PlayerCondition.points(worn, 5) < -3.0, "it shows on match day")
	var strains := 0
	var rng := _rng(3)
	for i: int in 200:
		strains += 1 if str(PlayerCondition.roll_injury(80.0, 0.3, rng)["name"]) != "an illness" else 0
	check(strains > 120, "exhausted people strain something or burn out more often than they fall ill (%d of 200)" % strains)


func _situation() -> TeamPlanner.Situation:
	var now := TeamPlanner.Situation.new()
	now.tier = 1
	now.start_day = 7
	now.next_match_in = 9
	now.manager = {&"tactics": 60, &"development": 60, &"professionalism": 12, &"ambition": 12, &"youth_trust": 10}
	now.care = 60.0
	now.analysis = 60.0
	return now


func _count(sessions: Array[Dictionary], activity: StringName) -> int:
	return sessions.filter(func(s: Dictionary) -> bool: return s["activity"] == activity).size()


func _test_planner() -> void:
	section("Planning a week")
	var now := _situation()
	now.match_days = [10]
	var kind: StringName = TeamPlanner.kind_of(now)[0]
	var week := TeamPlanner.plan(now, kind)
	check(kind == TeamPlanner.NORMAL and week.all(func(s: Dictionary) -> bool: return int(s["day"]) != 10), "nobody trains on match day")
	var around := week.filter(func(s: Dictionary) -> bool: return int(s["day"]) in [9, 11])
	check(around.size() <= 2 and _count(around, TeamSessions.SCRIM) == 0, "the days around a match are light")
	check(_count(week, TeamSessions.REVIEW) >= 1, "the next opponent is studied")
	var days: Dictionary[int, bool] = {}
	for session: Dictionary in week:
		days[int(session["day"])] = true
	check(days.size() <= 5, "and there is a day off")
	var idle := _situation()
	idle.can_afford_camp = true
	check(TeamPlanner.kind_of(idle)[0] == TeamPlanner.BOOTCAMP, "a free week before a match is a chance for a bootcamp")
	idle.days_since_camp = 20
	check(TeamPlanner.kind_of(idle)[0] == TeamPlanner.TRAINING, "but not every time")
	idle.next_match_in = -1
	check(TeamPlanner.kind_of(idle)[0] == TeamPlanner.TRAINING, "teams keep working when there are no matches")
	idle.last_match_ago = 5
	check(TeamPlanner.kind_of(idle)[0] == TeamPlanner.LIGHT, "after a break at the end of the season")
	idle.last_match_ago = 100
	idle.tiredness = 70.0
	check(TeamPlanner.kind_of(idle)[0] == TeamPlanner.LIGHT, "a worn-out squad rests instead")
	var tired := _situation()
	tired.match_days = [10]
	tired.tiredness = 60.0
	var careless := _situation()
	careless.match_days = [10]
	careless.tiredness = 60.0
	careless.care = 10.0
	check(TeamPlanner.volume(tired, TeamPlanner.NORMAL) < TeamPlanner.volume(careless, TeamPlanner.NORMAL), "clubs that care notice tired players")
	var amateurs := _situation()
	amateurs.tier = 4
	check(TeamPlanner.volume(amateurs, TeamPlanner.TRAINING) < TeamPlanner.volume(now, TeamPlanner.TRAINING), "smaller teams have less time")
	var tactician := _situation()
	tactician.manager[&"tactics"] = 95
	tactician.manager[&"development"] = 40
	var mentor := _situation()
	mentor.manager[&"tactics"] = 40
	mentor.manager[&"development"] = 95
	mentor.young = 0.8
	var drilled := TeamPlanner.plan(tactician, TeamPlanner.TRAINING)
	var taught := TeamPlanner.plan(mentor, TeamPlanner.TRAINING)
	check(_count(drilled, TeamSessions.TACTICS) > _count(taught, TeamSessions.TACTICS)
		and _count(taught, TeamSessions.INDIVIDUAL) > _count(drilled, TeamSessions.INDIVIDUAL), "managers train what they believe in")


func _test_engine() -> void:
	section("Preparation in a match")
	var engine := MatchEngine.new(_rng(1))
	var player := MatchEngine.SimPlayer.new()
	var team := MatchEngine.SimTeam.new()
	team.players = [player]
	var before := engine.form_points(player, team, 5, 5, false)
	team.drilled = 0.9
	team.studied = 1.0
	player.condition = 2.0
	check(engine.form_points(player, team, 5, 5, false) > before + 3.0, "a drilled, prepared and fresh side plays better")
	check(int(BotSkill.on_the_day({"aim": 60}, -5.0)["aim"]) == 55, "and tired AI players are worse in played matches too")


func _test_world(app: Node) -> void:
	section("Teams at work")
	var problem: String = app.call("new_career", "Team week tests", PROFILE)
	check(problem.is_empty(), "creates a disposable career (%s)" % problem)
	if not problem.is_empty():
		return
	var repo := (app.get("career") as CareerSession).repo
	var human_id := (app.get("career") as CareerSession).human_player_id
	var dice := _rng(12)
	check(repo.team.weeks(0).size() == repo.organisation_count(), "every team has a plan from the first day")
	check(repo.team.players_without_condition().all(func(p: Dictionary) -> bool: return str(p["id"]) == human_id), "and every professional a condition")
	var org_id := str(repo.db.scalar("SELECT id FROM organisation WHERE tier = 2 ORDER BY id LIMIT 1;", [], ""))
	var contract := CareerRecords.ContractRecord.new()
	contract.id = "ctr_week_test"
	contract.player_id = human_id
	contract.organisation_id = org_id
	contract.role = &"support"
	contract.is_substitute = true
	contract.monthly_salary = 100
	contract.start_day = 0
	contract.end_day = 900
	check(repo.sign_contract(contract), "the human joins a team's bench")
	check(CareerCalendar.advance_to(repo, 10, dice), "days pass")
	var odd := int(repo.db.scalar("""SELECT COUNT(*) FROM team_session a WHERE a.activity = 'scrim' AND NOT EXISTS (SELECT 1 FROM team_session b
		WHERE b.organisation_id = a.partner_id AND b.partner_id = a.organisation_id AND b.day = a.day AND b.slot = a.slot);""", [], -1))
	check(odd == 0, "every scrim is in both teams' weeks")
	check(int(repo.db.scalar("SELECT COUNT(*) FROM team_session WHERE quality > 0;", [], 0)) > 40, "sessions take place")
	check(int(repo.db.scalar("SELECT COUNT(*) FROM team_session WHERE day < 10 AND quality IS NULL;", [], -1)) == 0, "none are left behind")
	var mine := repo.team.condition(human_id)
	check(is_zero_approx(float(mine["tiredness"])) and int(mine["out_until"]) == 0, "the human is never tired or injured")
	check(not repo.team.practice().has(human_id), "and gains no hidden abilities from it")
	_test_cover(repo, org_id, human_id)
	_test_joining(repo, org_id, human_id)
	check(CareerCalendar.advance_to(repo, 40, dice), "a month passes")
	check(repo.team.practice().size() > 0 and float(repo.db.scalar("SELECT MAX(understanding) FROM player_condition;", [], 0.0)) > 55.0,
		"teams learn their system")
	var hub := spawn_scene("res://scenes/career_hub/career_hub.tscn")
	if hub != null:
		await wait_frames(2)
		var opened: bool = hub.call("navigate", &"team_week")
		await wait_frames(1)
		var page := hub.get("current_page") as CareerPage
		check(opened and page is CareerTeamWeekPage and page.get_child_count() >= 5, "the hub shows the week")
		await despawn(hub)


## A substitute steps in for someone who is out.
func _test_cover(repo: CareerRepository, org_id: String, human_id: String) -> void:
	# The human is the only one left on the bench, so the cover can only be them.
	repo.db.execute("""UPDATE contract SET status = 'terminated' WHERE organisation_id = ? AND player_id <> ? AND is_substitute = 1
		AND status = 'active';""", [org_id, human_id])
	# Somebody may have been hurt in the days before, and the human would already be covering.
	repo.db.execute("UPDATE player_condition SET injury = '', out_until = 0 WHERE player_id IN (SELECT player_id FROM contract WHERE organisation_id = ? AND status = 'active');", [org_id])
	var starters := repo.lineup(org_id)
	var hurt := str(starters[0]["player_id"])
	check(not repo.organisation_has_human_starter(org_id), "the human is on the bench")
	check(repo.team.set_condition(hurt, 60.0, 60.0, 60.0, org_id, "a wrist strain", repo.current_day() + 20), "a starter is hurt")
	var cover := repo.lineup(org_id)
	check(cover.size() == starters.size() and cover.all(func(m: Dictionary) -> bool: return str(m["player_id"]) != hurt)
		and repo.organisation_has_human_starter(org_id), "and the human steps in")
	check(StringName(str(cover[0]["role"])) == StringName(str(starters[0]["role"])), "in their role")


## A scrim the human plays is the team's scrim.
func _test_joining(repo: CareerRepository, org_id: String, human_id: String) -> void:
	var today := repo.current_day()
	var partner := str(repo.db.scalar("SELECT id FROM organisation WHERE id <> ? ORDER BY id LIMIT 1;", [org_id], ""))
	repo.db.execute("DELETE FROM team_session WHERE day = ? AND organisation_id IN (?, ?);", [today, org_id, partner])
	repo.team.insert_session(org_id, today, 0, TeamSessions.SCRIM, "", partner)
	repo.team.insert_session(partner, today, 0, TeamSessions.SCRIM, "", org_id)
	var metrics := {"won": true, "score_for": 9, "score_against": 4, "opponent": "Somebody else", "kills": 10, "deaths": 8,
		"rating": 1.1, "teammates": []}
	CareerTraining.record(repo, human_id, TrainingResult.make(TrainingDrills.SCRIM, metrics, true))
	check(not TeamWeeks.session_to_play(repo, human_id, TeamSessions.SCRIM).is_empty(), "a scrim against somebody else is not the team's")
	metrics["opponent"] = repo.get_organisation(partner).name
	var text := CareerTraining.record(repo, human_id, TrainingResult.make(TrainingDrills.SCRIM, metrics, true))
	var theirs := repo.team.sessions(partner, today, today)
	check(text.contains("stands as your team's scrim") and TeamWeeks.session_to_play(repo, human_id, TeamSessions.SCRIM).is_empty(),
		"the arranged one is")
	check(int(theirs[0]["score_for"]) == 4 and int(theirs[0]["score_against"]) == 9, "for both teams")


func _clean(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for sub: String in DirAccess.get_directories_at(path):
		_clean(path.path_join(sub))
	for file: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
