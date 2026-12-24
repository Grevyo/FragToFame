extends TestSuite
## A human professional and their manager: opinions, warnings before a place is lost, goals, and what can be asked for.

const TEST_ROOT: String = "user://tests/own_manager"
const PROFILE: Dictionary = {"first_name": "Alex", "last_name": "Reed", "nickname": "Reedy", "nation_id": "gb",
	"preferred_role": &"rifler", "difficulty": &"standard", "age": 24}

var repo: CareerRepository
var me: String
var club: String
var rival: String
var _dice := RandomNumberGenerator.new()
var _map: int = 900000


func suite_name() -> String:
	return "My manager"


func run() -> void:
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	_dice.seed = 5
	_test_rules()
	var problem: String = app.call("new_career", "Manager", PROFILE)
	check(problem.is_empty(), "a career starts (%s)" % problem)
	if problem.is_empty():
		var session := app.get("career") as CareerSession
		repo = session.repo
		me = session.human_player_id
		check(OwnManager.picture(repo, me).is_empty() and OwnManager.ask(repo, me, OwnManager.PAY) != "", "a free agent has no manager to talk to")
		check(WorldFinance.ensure(repo, repo.current_day()), "the clubs have money")
		_sign()
		_test_first_day()
		_test_warning()
		_test_missed()
		_test_way_back()
		_test_pay()
		_test_role()
		_test_leave()
		_test_new_leader()
		await _test_page(app)
	app.call("close_career")
	app.set("career_saves", original)
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _test_rules() -> void:
	section("What counts")
	check(OwnManager.work_points(0, 10, {&"professionalism": 15}) < 0.0 and OwnManager.work_points(8, 10, {&"professionalism": 15}) > OwnManager.work_points(8, 10, {&"professionalism": 5}),
		"turning up counts, most of all for a professional")
	check(OwnManager.work_points(0, 3, {&"professionalism": 15}) == 0.0, "but not after three sessions")
	check(OwnManager.target_rating(0.0) < 1.01 and OwnManager.target_rating(50.0) <= OwnManager.HARDEST + 0.001, "a goal is never out of reach")
	check(absf(OwnManager.bond_now({"bond": 20.0, "bond_day": 0}, int(OwnManager.BOND_HALF_LIFE)) - 10.0) < 0.01, "good and bad blood fades")


## A club with a manager, five starters and a substitute; the human takes a place in the five.
func _sign() -> void:
	var leaders := ManagerDecisions.leaders(repo)
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if org.tier == 3 and leaders.has(org.id) and not bool(leaders[org.id]["caretaker"]):
			club = org.id
			break
	var kept := 0
	for member: Dictionary in repo.roster(club):
		var contract := member["contract"] as CareerRecords.ContractRecord
		if kept < 5:
			repo.set_contract_substitute(contract.id, kept == 4)
			rival = contract.player_id
		else:
			repo.end_contract(contract.id, "terminated", repo.current_day())
		kept += 1
	var mine := CareerRecords.ContractRecord.new()
	mine.id = "con_own_manager"
	mine.player_id = me
	mine.organisation_id = club
	mine.role = &"rifler"
	mine.monthly_salary = 100
	mine.start_day = repo.current_day() - 70
	mine.end_day = repo.current_day() + 700
	check(repo.sign_contract(mine) and repo.lineup(club).size() == 5, "the human is one of five, with one substitute behind them")
	for member: Dictionary in repo.roster(club):
		_level((member["player"] as CareerRecords.PlayerRecord).id, 75)
	_level(rival, 50)
	_level(me, 60)


func _level(player_id: String, value: int) -> void:
	var seen: Dictionary = {}
	for ability: StringName in CareerCatalog.ABILITIES:
		seen[ability] = value
	repo.set_perceived(player_id, seen, 60, repo.current_day())


func _play(rating: float, maps: int) -> void:
	for index: int in maps:
		_map += 1
		repo.db.execute("""INSERT INTO sim_player_map (day, career_fixture_id, map_number, player_id, organisation_id, rounds, kills, deaths, assists, damage,
			kast_rounds, opening_kills, clutch_wins, rating, won) VALUES (?, ?, 1, ?, ?, 20, 15, 15, 3, 1500, 14, 2, 0, ?, 1);""",
			[repo.current_day(), "cf_test_%d" % _map, me, club, rating])


func _monday(weeks: int) -> int:
	return TeamWeeks.monday(repo.current_day()) + 7 * weeks


func _starts() -> bool:
	return not repo.active_contract(me).is_substitute


func _test_first_day() -> void:
	section("The first day")
	check(OwnManager.not_now(repo, me, OwnManager.PAY, OwnManager.picture(repo, me)) != "", "nobody asks before they have met")
	check(OwnManager.daily(repo, repo.current_day(), _dice) and not str(repo.standing.of(me)["said"]).is_empty(), "the manager introduces themselves")
	var now := OwnManager.picture(repo, me)
	check(((now["rival"] as Dictionary)["player"] as CareerRecords.PlayerRecord).id == rival, "the substitute is the one to beat")
	check(OwnManager.daily(repo, _monday(1), _dice) and str(repo.standing.of(me)["goal"]).is_empty() and _starts(), "nothing happens between players of the same level")


func _test_warning() -> void:
	section("A warning comes first")
	_level(rival, 90)
	_level(me, 85)
	check(OwnManager.daily(repo, _monday(1), _dice) and str(repo.standing.of(me)["goal"]).is_empty(), "whoever is not the weakest of the five has nothing to fear")
	_level(me, 60)
	check(OwnManager.daily(repo, _monday(1) + 1, _dice) and str(repo.standing.of(me)["goal"]).is_empty(), "the place is looked at on Mondays")
	check(OwnManager.daily(repo, _monday(1), _dice) and _starts(), "a better substitute does not take the place at once")
	var going := OwnManager.progress(repo, me, repo.standing.of(me))
	check(str(going.get("stake", "")) == OwnManager.KEEP and int(going["due_day"]) >= _monday(1) + 14, "the manager names a goal and a day (%s)" % going.get("text", ""))
	check(repo.news_on(_monday(1), WorldSimulation.HEADLINE).any(func(story: Dictionary) -> bool: return str(story["headline"]).contains("warns you")), "and the player hears of it")
	_goal_from_today()
	_play(1.4, OwnManager.FORM_MAPS)
	check(OwnManager.daily(repo, repo.current_day() + 1, _dice) and _starts() and str(repo.standing.of(me)["goal"]).is_empty(), "whoever reaches it keeps the place")
	check(OwnManager.bond_now(repo.standing.of(me), repo.current_day()) > 5.0, "and is thought better of")
	check(OwnManager.daily(repo, _monday(3), _dice) and str(repo.standing.of(me)["goal"]).is_empty(), "and left alone for some weeks")


## The tests play their maps today, so goals count from today.
func _goal_from_today() -> void:
	var standing := repo.standing.of(me)
	var form := repo.form_since(me, repo.current_day())
	repo.standing.set_goal(me, str(standing["goal"]), str(standing["stake"]), float(standing["target"]), repo.current_day(), int(standing["due_day"]),
		Vector2(float(form["maps"]), float(form["rating"]) * float(form["maps"])))


func _test_missed() -> void:
	section("A missed goal")
	repo.standing.set_goal(me, OwnManager.FORM, OwnManager.KEEP, 1.1, repo.current_day(), repo.current_day() + 14, Vector2(OwnManager.FORM_MAPS, 1.4 * OwnManager.FORM_MAPS))
	_play(0.6, OwnManager.FORM_MAPS)
	check(OwnManager.daily(repo, repo.current_day() + 13, _dice) and _starts(), "there is time until the day named")
	_level(rival, 30)
	check(OwnManager.daily(repo, repo.current_day() + 14, _dice) and _starts(), "a goal missed costs nothing when nobody else is better")
	repo.standing.set_goal(me, OwnManager.FORM, OwnManager.KEEP, 1.1, repo.current_day(), repo.current_day() + 14, Vector2.ZERO)
	_level(rival, 90)
	check(OwnManager.daily(repo, repo.current_day() + 14, _dice) and not _starts() and repo.lineup(club).size() == 5, "otherwise the substitute takes over")
	check(repo.lineup(club).any(func(entry: Dictionary) -> bool: return str(entry["player_id"]) == rival), "the one the player was warned about")


func _test_way_back() -> void:
	section("The way back")
	check(OwnManager.ask(repo, me, OwnManager.PLACE).is_empty(), "a player on the bench asks for their place")
	var standing := repo.standing.of(me)
	check(not _starts() and str(standing["stake"]) == OwnManager.EARN, "and hears what it takes")
	check(OwnManager.ask(repo, me, OwnManager.PLACE) != "", "one goal at a time")
	repo.standing.clear_goal(me)
	check(OwnManager.ask(repo, me, OwnManager.PLACE).contains("Ask again"), "and not every day")
	repo.standing.set_goal(me, OwnManager.WORK, OwnManager.EARN, 2.0, repo.current_day(), repo.current_day() + 28, Vector2.ZERO)
	for index: int in 2:
		repo.insert_training(me, repo.current_day(), "recoil", 60, {}, 0, false)
	check(OwnManager.daily(repo, repo.current_day() + 1, _dice) and _starts() and repo.lineup(club).size() == 5, "reaching it brings the place back")


func _test_pay() -> void:
	section("Pay")
	_level(me, 85)
	repo.db.execute("DELETE FROM sim_player_map WHERE player_id = ?;", [me])
	repo.standing.set_bond(me, 20.0, repo.current_day())
	repo.db.execute("UPDATE organisation_finance SET balance = 5000000 WHERE organisation_id = ?;", [club])
	var plan := repo.board.plan(club)
	if not plan.is_empty():
		repo.db.execute("UPDATE club_plan SET wage_budget = 10000000 WHERE organisation_id = ?;", [club])
	var before := repo.active_contract(me).monthly_salary
	var fair := PlayerTalks.raise_for(repo, club, repo.active_contract(me))
	check(fair > before and OwnManager.ask(repo, me, OwnManager.PAY).is_empty() and repo.active_contract(me).monthly_salary == fair,
		"a player who is worth more gets what their level earns there (%d to %d)" % [before, repo.active_contract(me).monthly_salary])
	_forget_talks()
	repo.db.execute("UPDATE organisation_finance SET balance = -10 WHERE organisation_id = ?;", [club])
	check(OwnManager.ask(repo, me, OwnManager.PAY).is_empty() and repo.active_contract(me).monthly_salary == fair and str(repo.standing.of(me)["said"]).contains("no money"),
		"a club without money says so")


func _forget_talks() -> void:
	repo.db.execute("DELETE FROM player_talk WHERE player_id = ?;", [me])


func _test_role() -> void:
	section("Another role")
	check(OwnManager.ask(repo, me, OwnManager.ROLE, "rifler") != "" and OwnManager.ask(repo, me, OwnManager.ROLE, "cook") != "", "only another role can be asked for")
	var holder := ""
	for member: Dictionary in repo.roster(club):
		var contract := member["contract"] as CareerRecords.ContractRecord
		if contract.player_id != me and not contract.is_substitute and holder.is_empty():
			repo.set_contract_role(contract.id, &"sniper")
			holder = contract.player_id
		elif contract.player_id != me and contract.role == &"sniper":
			repo.set_contract_role(contract.id, &"support")
	_level(holder, 99)
	_level(me, 40)
	check(OwnManager.ask(repo, me, OwnManager.ROLE, "sniper").is_empty() and repo.active_contract(me).role == &"rifler", "not when someone better has it")
	_forget_talks()
	_level(me, 99)
	_level(holder, 40)
	check(OwnManager.ask(repo, me, OwnManager.ROLE, "sniper").is_empty() and repo.active_contract(me).role == &"sniper"
		and repo.active_contract(holder).role == &"rifler", "a better one swaps with them")


func _test_leave() -> void:
	section("Asking to leave")
	_forget_talks()
	repo.standing.set_bond(me, 40.0, repo.current_day())
	_level(me, 95)
	check(OwnManager.ask(repo, me, OwnManager.LEAVE).is_empty() and not OwnManager.is_listed(repo.standing.of(me), repo.current_day()), "nobody lets their best player go at once")
	_forget_talks()
	repo.set_contract_substitute(repo.active_contract(me).id, true)
	repo.standing.set_bond(me, -40.0, repo.current_day())
	check(OwnManager.ask(repo, me, OwnManager.LEAVE).is_empty() and OwnManager.is_listed(repo.standing.of(me), repo.current_day(), club), "a substitute out of favour may go")
	check(not OwnManager.is_listed(repo.standing.of(me), repo.current_day(), "org_other"), "which another club knows nothing of after a move")
	repo.set_reputation(me, 90, repo.current_day())
	var tier := repo.get_organisation(club).tier
	var bids: Array[Dictionary] = []
	for attempt: int in 400:
		CareerHumanContracts.daily(repo, repo.get_player(me), repo.active_contract(me), repo.current_day(), _dice)
		bids = repo.offers(me, true).filter(func(offer: Dictionary) -> bool: return str(offer["kind"]) == CareerHumanContracts.KIND_TRANSFER)
		if not bids.is_empty():
			break
	check(bids.size() == 1 and int(bids[0]["tier"]) <= tier and str(bids[0]["organisation_id"]) != club, "and other clubs come")


func _test_new_leader() -> void:
	section("Someone new in charge")
	repo.db.execute("UPDATE player_standing SET leader_id = 'sta_gone' WHERE player_id = ?;", [me])
	check(OwnManager.daily(repo, repo.current_day(), _dice) and float(repo.standing.of(me)["bond"]) == 0.0 and str(repo.standing.of(me)["leader_id"]) != "sta_gone",
		"starts without a past")
	repo.set_contract_substitute(repo.active_contract(me).id, true)
	for member: Dictionary in repo.roster(club):
		var contract := member["contract"] as CareerRecords.ContractRecord
		if contract.player_id == rival:
			repo.end_contract(contract.id, "terminated", repo.current_day())
	check(repo.lineup(club).size() < 5 or _starts() or repo.roster(club).size() < 6, "a starter leaves")
	check(OwnManager.daily(repo, repo.current_day() + 1, _dice) and _starts(), "a short team plays whoever it has")


func _test_page(app: Node) -> void:
	section("The page")
	_forget_talks()
	app.call("open_career_hub")
	await wait_frames(3)
	var hub := tree.current_scene
	hub.call("navigate", &"my_manager")
	await wait_frames(2)
	var page := hub.get("current_page") as CareerMyManagerPage
	check(page != null and page.ask_buttons.has(OwnManager.ROLE) and page.ask_buttons.has(OwnManager.LEAVE) and not page.ask_buttons.has(OwnManager.PLACE),
		"shows what can be asked for now")
	if page == null or not page.ask_buttons.has(OwnManager.LEAVE):
		return
	page.ask_buttons[OwnManager.LEAVE].pressed.emit()
	await wait_frames(3)
	check(repo.standing.last_asked(me, str(repo.standing.of(me)["leader_id"]), OwnManager.LEAVE) == repo.current_day()
		and not (hub.get("current_page") as CareerMyManagerPage).ask_buttons.has(OwnManager.LEAVE), "and an answer is given at once")


func _clean(folder: String) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for sub: String in dir.get_directories():
		_clean(folder.path_join(sub))
	DirAccess.remove_absolute(folder)
