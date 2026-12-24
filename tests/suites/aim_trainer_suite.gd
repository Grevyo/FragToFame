class_name AimTrainerSuite
extends TestSuite
## The aim trainer: its drills' rules and scores, the record kept beside the settings, a drill in the FPS runtime shot with the real
## weapon, and the measured level simulated matches go by.

const FPS_SANDBOX_SCENE: String = "res://scenes/fps_sandbox/fps_sandbox.tscn"
const TEST_ROOT: String = "user://tests/aim_career"
const PROFILE: Dictionary = {"first_name": "Alex", "last_name": "Reed", "nickname": "Goalie", "nation_id": "gb", "preferred_role": &"rifler", "difficulty": &"standard", "age": 18}
const SCORES: String = "user://tests/aim_scores.json"


func suite_name() -> String:
	return "Aim trainer"


func run() -> void:
	AimScores.path = SCORES
	DirAccess.make_dir_recursive_absolute("user://tests")
	if FileAccess.file_exists(SCORES):
		DirAccess.remove_absolute(SCORES)
	_test_drills()
	_test_ends()
	_test_scores()
	_test_record()
	await _test_runtime()
	await _test_screen()
	_test_level_rules()
	_test_career()


func _session(drill: StringName) -> AimSession:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var session := AimSession.new(drill, 0, rng)
	session.tick(TrainingDrills.COUNTDOWN + 0.01)
	return session


## Shoots target [param index] of those that are up.
func _shoot(session: AimSession, index: int = 0) -> void:
	session.record_shot()
	session.record_target_hit(session.targets[index].id)


func _test_drills() -> void:
	section("The drills")
	var grid := _session(TrainingDrills.GRID)
	var apart := true
	for shot: int in 40:
		_shoot(grid, shot % 3)
		for a: AimSession.Target in grid.targets:
			for b: AimSession.Target in grid.targets:
				apart = apart and (a == b or a.at.distance_to(b.at) > 0.6)
	check(grid.targets.size() == 3 and grid.kills == 40 and apart, "grid: always three targets, never one in another")
	var micro := _session(TrainingDrills.MICRO)
	var near := true
	for shot: int in 60:
		var before := micro.targets[0].at
		_shoot(micro)
		var away := micro.targets[0].at.distance_to(before)
		near = near and away >= 0.35 and away < 1.7 and absf(micro.targets[0].at.x) <= AimSession.HALF_WIDTH
	check(near, "small corrections: the next target is close, but not the same place")
	var switching := _session(TrainingDrills.SWITCH)
	var first := switching.targets[0]
	for shot: int in 4:
		_shoot(switching)
	check(switching.targets.has(first) and switching.kills == 0, "target switching: four hits are not enough")
	_shoot(switching)
	check(not switching.targets.has(first) and switching.kills == 1 and switching.targets.size() == 4, "the fifth clears it and another comes")
	var inside := true
	for tick: int in 1500:
		switching.tick(1.0 / 50.0)
		for target: AimSession.Target in switching.targets:
			inside = inside and absf(target.at.x) < AimSession.HALF_WIDTH + 0.2 and target.at.y > 0.6 and target.at.y < 4.0
	check(inside, "drifting targets stay on the wall")
	var spray := _session(TrainingDrills.SPRAY)
	for shot: int in 10:
		spray.record_shot()
		if shot != 9:
			spray.record_target_hit(spray.targets[0].id)
		spray.tick(0.1)
	check(spray.late_shots == 6 and spray.late_hits == 5 and spray.targets.size() == 1, "spray control: bullets five to ten are the spray")
	spray.tick(0.5)
	spray.record_shot()
	check(spray.late_shots == 6, "a pause starts a new spray")
	var strafe := _session(TrainingDrills.STRAFE)
	strafe.speed = 5.0
	var side := signf(strafe.targets[0].at.x)
	_shoot(strafe)
	strafe.tick(0.1)
	check(strafe.targets.is_empty() and strafe.still_shots == 0, "stop and shoot: no new target before running, and a shot on the move is noticed")
	strafe.tick(0.3)
	check(strafe.targets.size() == 1 and signf(strafe.targets[0].at.x) == -side, "after the run the next one is on the other side")
	strafe.speed = 0.0
	_shoot(strafe)
	strafe.tick(5.0)
	check(strafe.targets.is_empty() and strafe.still_shots == 1, "who stands still gets no target")


func _test_ends() -> void:
	section("How they end")
	var grid := _session(TrainingDrills.GRID)
	grid.tick(60.1)
	check(grid.phase == TrainingSession.Phase.DONE and grid.result().completed and grid.targets.is_empty(), "a timed drill ends by the clock")
	var peek := _session(TrainingDrills.PEEK)
	var seen := 0
	for tick: int in 20000:
		peek.tick(1.0 / 60.0)
		if peek.phase == TrainingSession.Phase.DONE:
			break
		if not peek.targets.is_empty() and peek.rep % 2 == 0 and peek.targets[0].age > 0.3:
			seen += 1
			_shoot(peek)
	check(peek.phase == TrainingSession.Phase.DONE and peek.rep == 20 and peek.kills == 10 and peek.escaped == 10, "twenty peekers, half of them hit: %d and %d" % [peek.kills, peek.escaped])
	check(absf(float(peek.metrics()["average_ms"]) - 310.0) < 30.0 and seen == 10, "the time to hit them is measured")
	var nerve := _session(TrainingDrills.NERVE)
	var sizes: Array[float] = []
	for tick: int in 20000:
		nerve.tick(1.0 / 60.0)
		if nerve.phase == TrainingSession.Phase.DONE:
			break
		if not nerve.targets.is_empty() and nerve.targets[0].age > 0.6:
			sizes.append(nerve.targets[0].radius)
			_shoot(nerve)
	check(nerve.phase == TrainingSession.Phase.DONE and nerve.lives == 0 and nerve.escaped == 3 and nerve.kills > 20, "pressure ends with the third miss, after %d targets" % nerve.kills)
	check(sizes[0] > sizes[-1], "and the targets get smaller")
	check(not _session(TrainingDrills.NERVE).abandon().completed, "leaving is not finishing")


func _test_scores() -> void:
	section("Scores")
	var good := {TrainingDrills.GRID: {"kills": 90, "accuracy": 0.92, "duration": 60.0}, TrainingDrills.MICRO: {"kills": 50, "accuracy": 0.9, "duration": 45.0},
		TrainingDrills.SWITCH: {"kills": 28, "accuracy": 0.6, "duration": 60.0}, TrainingDrills.SPRAY: {"late_accuracy": 0.7, "accuracy": 0.75, "late_shots": 200},
		TrainingDrills.PEEK: {"kills": 18, "reps": 20, "average_ms": 480.0}, TrainingDrills.STRAFE: {"kills": 40, "accuracy": 0.8, "still": 0.9, "duration": 60.0}, TrainingDrills.NERVE: {"kills": 48, "accuracy": 0.9}}
	var weak := {TrainingDrills.GRID: {"kills": 25, "accuracy": 0.5, "duration": 60.0}, TrainingDrills.MICRO: {"kills": 12, "accuracy": 0.4, "duration": 45.0},
		TrainingDrills.SWITCH: {"kills": 7, "accuracy": 0.25, "duration": 60.0}, TrainingDrills.SPRAY: {"late_accuracy": 0.2, "accuracy": 0.3, "late_shots": 200},
		TrainingDrills.PEEK: {"kills": 7, "reps": 20, "average_ms": 850.0}, TrainingDrills.STRAFE: {"kills": 12, "accuracy": 0.4, "still": 0.4, "duration": 60.0}, TrainingDrills.NERVE: {"kills": 14, "accuracy": 0.6}}
	var fair := true
	var nothing := true
	for id: StringName in TrainingDrills.ids():
		if TrainingDrills.is_aim(id):
			var high := TrainingDrills.score(id, good[id])
			var low := TrainingDrills.score(id, weak[id])
			fair = fair and high >= 70 and high < 100 and low >= 10 and low <= 45
			if not (high >= 70 and high < 100 and low >= 10 and low <= 45):
				check(false, "%s: %d and %d" % [id, high, low])
			nothing = nothing and TrainingDrills.score(id, _session(id).metrics()) <= 5 and not TrainingDrills.describe(id, good[id]).is_empty()
	check(fair, "a very good run and a weak one are told apart in every drill")
	check(nothing, "doing nothing scores next to nothing")
	check(TrainingDrills.grade(100) == "World class" and TrainingDrills.grade(62) == "Semi-pro" and TrainingDrills.grade(1) == "Beginner", "a score has a name")


func _test_record() -> void:
	section("The record")
	check(AimScores.all().is_empty() and AimScores.rating(AimScores.all()) == Vector2i.ZERO, "nothing played, nothing rated")
	for score: int in 70:
		var result := TrainingResult.make(TrainingDrills.GRID, {"kills": 30 + score, "accuracy": 0.8, "duration": 60.0}, true)
		AimScores.add(result)
	check(not AimScores.add(TrainingResult.make(TrainingDrills.GRID, {}, false)), "an unfinished run is not kept")
	var scores := AimScores.all()
	var grid := scores[String(TrainingDrills.GRID)]
	check(grid.size() == AimScores.KEPT and AimScores.best(grid) == int(grid[-1]) and AimScores.trend(grid) > 0, "the latest are kept, with the best and the way it goes")
	check(AimScores.form([10, 50, 50, 50, 50, 50]) == 50 and AimScores.trend([50, 60]) == 0, "form is the last five")
	check(AimTrainer.advice(scores).contains(TrainingDrills.drill_name(TrainingDrills.MICRO)), "what was not tried comes next")
	for id: StringName in TrainingDrills.ids():
		scores[String(id)] = [70]
	scores[String(TrainingDrills.SPRAY)] = [40]
	check(AimTrainer.advice(scores).contains("Spray control") and AimTrainer.TIPS.size() == TrainingDrills.ids().size(), "then the weakest, with how to get better")


func _test_runtime() -> void:
	section("In the FPS runtime")
	var app := tree.root.get_node("App")
	app.set("pending_training", {"drill": TrainingDrills.GRID, "map": MapTemplates.aim_room(false), "career": false})
	var sandbox := spawn_scene(FPS_SANDBOX_SCENE)
	if sandbox == null:
		return
	await wait_physics_frames(3)
	var director := sandbox.get("training_director") as AimDirector
	check(director != null and director.session is AimSession, "the runtime runs an aim drill")
	if director == null:
		await despawn(sandbox)
		return
	var player := sandbox.get_node("Player") as FirstPersonController
	player.input_enabled = false
	director.session.tick(TrainingDrills.COUNTDOWN + 0.01)
	await wait_physics_frames(3)
	check(director.get("_shown").size() == 3, "its three targets stand there")
	var run := director.aim()
	for shot: int in 3:
		var target := run.targets[0]
		player.face_point(target.at)
		await wait_physics_frames(2)
		player.weapons.trigger = true
		await wait_physics_frames(2)
		player.weapons.trigger = false
		await wait_physics_frames(25)
	check(run.shots == 3 and run.kills == 3 and run.hits == 3, "three aimed shots clear three: %d shots, %d hits" % [run.shots, run.hits])
	check(director.get("_shown").size() == 3 and director.status_text().contains("3 cleared"), "new ones take their place and the HUD counts")
	check(player.weapons.current().ammo == player.weapons.current().definition.magazine_size, "nobody has to reload")
	var before := AimScores.all().get(String(TrainingDrills.GRID), []).size() as int
	var last: Array = AimScores.all().get(String(TrainingDrills.GRID), [])
	run.tick(61.0)
	await wait_frames(2)
	var kept: Array = AimScores.all()[String(TrainingDrills.GRID)]
	check(before == kept.size() and int(kept[-1]) == run.result().score and kept != last, "the score is kept without a career")
	check(director.result_message.contains("Aim Trainer"), "and the result says so")
	await despawn(sandbox)


func _test_screen() -> void:
	section("The screen")
	var screen := spawn_scene(App.SCENE_PATHS[App.SCENE_AIM_TRAINER]) as AimTrainer
	await wait_frames(2)
	check(screen != null and screen.start_buttons.size() == TrainingDrills.ids().size(), "every drill can be started")
	check(screen.rating_label.text.contains("/ 100") and not screen.advice_label.text.is_empty(), "with a rating and advice")
	await despawn(screen)


func _test_level_rules() -> void:
	section("The measured level")
	check(OwnSkill.blend(50, Vector2.ZERO, Vector2.ZERO) == 50, "without evidence it is what people believe")
	var some := OwnSkill.blend(50, Vector2(2.0, 2.0 * 90.0), Vector2.ZERO)
	var much := OwnSkill.blend(50, Vector2(6.0, 6.0 * 90.0), Vector2.ZERO)
	check(some > 55 and much > some and much < 90, "the more evidence, the closer to it: %d, %d" % [some, much])
	check(OwnSkill.fresh(0) == 1.0 and is_equal_approx(OwnSkill.fresh(30), 0.5), "old evidence fades")
	check(OwnSkill.against(70.0, 1.0) == 70.0 and OwnSkill.against(50.0, 1.4) > OwnSkill.against(50.0, 0.8), "a rating speaks of the level it was made against")


func _test_career() -> void:
	section("In a career")
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	var problem: String = app.call("new_career", "Aim", PROFILE)
	check(problem.is_empty(), "a career starts %s" % problem)
	if problem.is_empty():
		_check_level(app.get("career") as CareerSession)
	app.call("close_career")
	app.set("career_saves", original)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _check_level(session: CareerSession) -> void:
	var repo := session.repo
	var human := session.human_player_id
	var believed := repo.perceived(human)
	check(OwnSkill.levels(repo, human)[&"spray_control"] == int(believed.get(&"spray_control", 50)), "a newcomer is as good as people think")
	for run: int in 4:
		CareerTraining.record(repo, human, TrainingResult.make(TrainingDrills.SPRAY, {"late_accuracy": 0.95, "accuracy": 0.9, "late_shots": 200}, true))
	var levels := OwnSkill.levels(repo, human)
	check(levels[&"spray_control"] > int(repo.perceived(human)[&"spray_control"]), "good runs raise the level more than the opinion")
	check(levels[&"utility"] == int(believed.get(&"utility", 50)), "and only the skill they show")
	var member := {"player_id": human, "name": "Aimer", "is_human": true}
	check(CareerSeriesEngine.sim_player(repo, member).skills[&"spray_control"] == levels[&"spray_control"], "a simulated match goes by it")
	var before := levels[&"game_sense"]
	CareerTraining.record(repo, human, TrainingResult.make(TrainingDrills.SCRIM, {"won": true, "score_for": 13, "score_against": 5, "opponent": "Others", "kills": 25, "deaths": 9, "rating": 1.6, "level": 78, "teammates": []}, true))
	check(OwnSkill.levels(repo, human)[&"game_sense"] > before, "a strong scrim against good players speaks for everything")


func _clean(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for folder: String in dir.get_directories():
		_clean(path.path_join(folder))
	DirAccess.remove_absolute(path)
