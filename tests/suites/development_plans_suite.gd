extends TestSuite
## Plans a human manager makes for single players: attention, new roles and mentors.

const TEST_ROOT: String = "user://tests/plans"
const PROFILE: Dictionary = {"career": "manager", "first_name": "Robin", "last_name": "Marsh", "nation_id": "gb", "background": "coach", "age": 38}

var repo: CareerRepository
var club: String
var _dice := RandomNumberGenerator.new()


func suite_name() -> String:
	return "Plans for single players"


func run() -> void:
	_dice.seed = 8
	_test_attention()
	_test_people()
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	var problem: String = app.call("new_career", "Plans", PROFILE)
	check(problem.is_empty(), "a manager starts (%s)" % problem)
	if problem.is_empty():
		var session := app.get("career") as CareerSession
		repo = session.repo
		for entry: Dictionary in repo.organisations():
			var org := entry["organisation"] as CareerRecords.OrganisationRecord
			if org.tier == 2 and repo.transaction(func() -> bool: return HumanManager.take_charge(repo, session.human_manager_id, org.id, 3000, 900, _dice)):
				break
		club = session.club_id()
		check(not club.is_empty() and CareerCalendar.advance_to(repo, 3, _dice), "in charge of a club")
		await _test_club(session)
		await _test_page(app)
	app.call("close_career")
	app.set("career_saves", original)
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _month(focus: String) -> PlayerGrowth.Month:
	var month := PlayerGrowth.Month.new()
	month.age = 18
	month.maps = 10
	month.opposition = 60.0
	month.kast = 0.7
	month.openings = 2.0
	month.assists = 3.5
	month.has_team = true
	month.practice = {TeamSessions.MAP: 12.0, TeamSessions.TACTICS: 12.0}
	month.focus = DevelopmentPlans.FOCUSES[focus][1]
	return month


func _test_attention() -> void:
	section("Where the attention goes")
	var even: Dictionary[StringName, float] = {}
	for ability: StringName in CareerCatalog.ABILITIES:
		even[ability] = 1.0
	var turned := DevelopmentPlans.turned(even, DevelopmentPlans.FOCUSES["nerve"][1], 1.0)
	var total := 0.0
	for ability: StringName in turned:
		total += turned[ability]
	check(turned[&"composure"] > 1.2 and turned[&"aim"] < 1.0 and absf(total - even.size()) < 0.001, "what one thing gains the others lose")
	check(DevelopmentPlans.turned(even, DevelopmentPlans.FOCUSES["nerve"][1], 1.5)[&"composure"] > turned[&"composure"], "a hard worker takes it further")
	var ends: Dictionary[String, Dictionary] = {}
	for focus: String in ["", "nerve"]:
		var level := 0.0
		var nerve := 0.0
		for player: int in 60:
			var truth: Dictionary = {CareerCatalog.POTENTIAL: 80}
			for ability: StringName in CareerCatalog.ABILITIES:
				truth[ability] = 50
			for month: int in 24:
				truth.merge(PlayerGrowth.develop(truth, &"rifler", _month(focus), _dice), true)
			level += WorldDevelopment.overall(truth) / 60.0
			nerve += (int(truth[&"composure"]) + int(truth[&"consistency"])) / 120.0
		ends[focus] = {"level": level, "nerve": nerve}
	check(float(ends["nerve"]["nerve"]) > float(ends[""]["nerve"]) + 2.0, "after two years it shows (%.1f, %.1f)" % [ends["nerve"]["nerve"], ends[""]["nerve"]])
	check(absf(float(ends["nerve"]["level"]) - float(ends[""]["level"])) < 1.5, "but the player is no better for it (%.1f, %.1f)" % [ends["nerve"]["level"], ends[""]["level"]])


func _test_people() -> void:
	section("People")
	var warm := {"professionalism": 16, "sociability": 16, "temperament": 14, "ego": 8}
	var cold := {"professionalism": 16, "sociability": 3, "temperament": 4, "ego": 17}
	check(DevelopmentPlans.gets_through(warm, warm, 40) > DevelopmentPlans.gets_through(cold, warm, 0) and DevelopmentPlans.gets_through(cold, cold.merged({"sociability": 18}, true), -80) < 0.1, "it depends on who they are and how they get on")
	var plays := _month("")
	var watches := _month("")
	watches.maps = 0
	check(DevelopmentPlans.role_step(plays, 5.0) > DevelopmentPlans.role_step(watches, 5.0) and DevelopmentPlans.role_step(plays, 10.0) > DevelopmentPlans.role_step(plays, -10.0), "a role is learnt by playing it, and sooner by who suits it")
	check(DevelopmentPlans.role_step(plays, 0.0) * 2.0 < 100.0 and DevelopmentPlans.role_step(plays, 0.0) * 9.0 > 100.0, "it takes months, not years")


func _test_club(session: CareerSession) -> void:
	section("Plans at the club")
	var squad: Array[CareerRecords.PlayerRecord] = []
	for member: Dictionary in repo.roster(club):
		squad.append(member["player"] as CareerRecords.PlayerRecord)
	squad.sort_custom(func(a: CareerRecords.PlayerRecord, b: CareerRecords.PlayerRecord) -> bool: return a.birth_day > b.birth_day)
	var pupil := squad[0]
	var mentor := squad[-1]
	repo.db.execute("UPDATE player SET birth_day = ? WHERE id = ?;", [-17 * 365, pupil.id])
	repo.db.execute("UPDATE player SET birth_day = ? WHERE id = ?;", [-30 * 365, mentor.id])
	check(str(await session.act(&"plan", [pupil.id, "juggling", ""])) != "", "only what there is to work on")
	check(str(await session.act(&"plan", [mentor.id, "", pupil.id])) != "", "the young do not teach the old")
	check(str(await session.act(&"plan", [pupil.id, "shooting", mentor.id])) == "", "a plan and a mentor")
	var row := repo.team.plans()[pupil.id]
	check(str(row["focus"]) == "shooting" and str(row["mentor_id"]) == mentor.id, "are kept")
	repo.db.execute("UPDATE contract SET role = 'rifler' WHERE player_id = ?;", [pupil.id])
	repo.set_preferred_role(pupil.id, &"rifler")
	check(str(await session.act(&"plan", [pupil.id, DevelopmentPlans.ROLE, mentor.id])) != "", "nobody learns the role they have")
	repo.db.execute("UPDATE contract SET role = 'support' WHERE player_id = ?;", [pupil.id])
	check(str(await session.act(&"plan", [pupil.id, DevelopmentPlans.ROLE, mentor.id])) == "", "but another one")
	repo.db.execute("UPDATE person SET professionalism = 18, sociability = 16 WHERE player_id = ?;", [mentor.id])
	repo.db.execute("UPDATE person SET sociability = 16 WHERE player_id = ?;", [pupil.id])
	repo.set_relationship(pupil.id, mentor.id, 60, 3)
	var truths := repo.all_abilities()
	var months: Dictionary[String, PlayerGrowth.Month] = {pupil.id: _month("")}
	var needed := 0
	while repo.get_player(pupil.id).preferred_role == &"rifler" and needed < 12:
		needed += 1
		check(DevelopmentPlans.monthly(repo, 3 + needed * 30, months, truths, _dice), "month %d" % needed)
	check(repo.get_player(pupil.id).preferred_role == &"support" and needed >= 2, "after %d months they are at home in the new role" % needed)
	check(int(repo.db.scalar("SELECT COUNT(*) FROM memory WHERE player_id = ? AND kind = 'mentored' AND other_id = ?;", [pupil.id, mentor.id], 0)) >= 1, "and the mentor has left a mark")
	repo.db.execute("UPDATE contract SET status = 'terminated' WHERE player_id = ?;", [mentor.id])
	check(DevelopmentPlans.monthly(repo, 400, months, truths, _dice) and repo.team.plans()[pupil.id]["mentor_id"] == null, "a mentor who leaves is one no longer")
	check(str(await session.act(&"plan", [pupil.id, "", ""])) == "" and not repo.team.plans().has(pupil.id), "a plan can be dropped")
	check(WorldDevelopment.monthly(repo, 31, _dice), "the monthly review runs")


func _test_page(app: Node) -> void:
	section("The page")
	app.call("open_career_hub")
	await wait_frames(4)
	var hub := tree.get_first_node_in_group(&"career_hub")
	hub.call("navigate", &"squad")
	await wait_frames(3)
	var page := hub.get("current_page") as CareerSquadPage
	check(page != null and page.plan_options.size() >= 4, "every player has a line")
	var id: String = page.plan_options.keys()[0]
	var focus := page.plan_options[id][0] as OptionButton
	focus.select(2)
	focus.item_selected.emit(2)
	await wait_frames(4)
	check(str(repo.team.plans().get(id, {}).get("focus", "")) == "moving", "and choosing sets the plan")


func _clean(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for folder: String in dir.get_directories():
		_clean(path.path_join(folder))
	DirAccess.remove_absolute(path)
