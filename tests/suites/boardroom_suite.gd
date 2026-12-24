extends TestSuite
## A human manager and the owner: asking, budgets and building, what scouts are told to look for, and a club's book of records.

const TEST_ROOT: String = "user://tests/boardroom"
const PROFILE: Dictionary = {"career": "manager", "first_name": "Robin", "last_name": "Marsh", "nation_id": "gb", "background": "coach", "age": 38}
const RICH: Dictionary = {"will": 1.0, "ambition": 12, "funds": 2000000, "income": 60000, "costs": 40000, "transfer_budget": 100000}

var repo: CareerRepository
var club: String
var _dice := RandomNumberGenerator.new()


func suite_name() -> String:
	return "The boardroom and the scouts"


func run() -> void:
	_dice.seed = 6
	_test_rules()
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	var profile := PROFILE.duplicate()
	var problem: String = app.call("new_career", "Board", profile)
	check(problem.is_empty(), "a manager starts (%s)" % problem)
	if problem.is_empty():
		var session := app.get("career") as CareerSession
		repo = session.repo
		var clubs := repo.organisations()
		club = session.club_id()
		if club.is_empty():
			for entry: Dictionary in clubs:
				var org := entry["organisation"] as CareerRecords.OrganisationRecord
				if org.tier == 2 and repo.transaction(func() -> bool: return HumanManager.take_charge(repo, session.human_manager_id, org.id, 3000, 900, _dice)):
					club = session.club_id()
					break
		check(not club.is_empty(), "in charge of a club")
		check(CareerCalendar.advance_to(repo, 9, _dice), "the owner makes plans")
		await _test_owner(session)
		await _test_scouts(session)
		await _test_page(app)
		await _test_own_club(session)
	app.call("close_career")
	app.set("career_saves", original)
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _with(changes: Dictionary) -> Dictionary:
	var now := RICH.duplicate()
	now.merge(changes, true)
	return now


func _test_rules() -> void:
	section("What an owner agrees to")
	check(Boardroom.will(90.0, 10) > Boardroom.will(50.0, 10) and Boardroom.will(10.0, 10) == 0.0, "trust opens doors")
	check(Boardroom.will(50.0, 18) > Boardroom.will(50.0, 2), "patience as well")
	check(Boardroom.more_transfers(RICH) > Boardroom.more_transfers(_with({"will": 0.4})), "a trusted manager gets more")
	check(Boardroom.more_transfers(_with({"ambition": 18})) > Boardroom.more_transfers(_with({"ambition": 5})), "and so does one with an ambitious owner")
	check(Boardroom.more_transfers(_with({"funds": 100000})) == 0 and Boardroom.more_wages(_with({"funds": 0, "income": 30000})) == 0, "nobody gives what is not there")
	check(Boardroom.more_transfers(RICH) + int(RICH["transfer_budget"]) < int(RICH["funds"]), "never all of it")
	check(Boardroom.kept_for_building(RICH) < Boardroom.kept_for_building(_with({"will": 0.0})), "a trusted manager gets things built sooner")
	section("Whom the scouts look at")
	var player := {"preferred_role": "sniper", "region_id": "eu_west", "birth_day": -20 * 365, "organisation_id": "org", "end_day": 700}
	var brief := {"role": "sniper", "region_id": "", "max_age": 22, "easy": 0}
	check(ScoutBrief.fits(brief, player, 0) and ScoutBrief.fits({}, player, 0), "who fits")
	check(not ScoutBrief.fits(brief.merged({"role": "igl"}, true), player, 0) and not ScoutBrief.fits(brief.merged({"max_age": 19}, true), player, 0)
		and not ScoutBrief.fits(brief.merged({"region_id": "na"}, true), player, 0) and not ScoutBrief.fits(brief.merged({"easy": 1}, true), player, 0), "and who does not")
	check(ScoutBrief.fits(brief.merged({"easy": 1}, true), player, 600), "an ending contract makes somebody easy to get")


func _test_owner(session: CareerSession) -> void:
	section("One meeting a month")
	repo.add_organisation_money(club, 5000000, repo.current_day(), "income", "Test")
	repo.management.set_trust(club, 95.0)
	var before := repo.board.plan(club)
	check(str(await session.act(&"ask_owner", ["a yacht"])) != "", "only what there is to ask for")
	check(str(await session.act(&"ask_owner", [Boardroom.TRANSFERS])) == "", "the manager asks for transfer money")
	var meeting := repo.board.last_meeting(club, session.human_manager_id)
	check(int(meeting["granted"]) == 1 and int(repo.board.plan(club)["transfer_budget"]) > int(before["transfer_budget"]), "and gets it: %s" % meeting["text"])
	check(str(await session.act(&"ask_owner", [Boardroom.WAGES])) != "", "not twice in a month")
	_later()
	repo.db.execute("UPDATE club_plan SET wage_budget = ? WHERE organisation_id = ?;", [repo.wage_bill(club), club])
	check(str(await session.act(&"ask_owner", [Boardroom.WAGES])) == "" and int(repo.board.plan(club)["wage_budget"]) > repo.wage_bill(club), "room for wages")
	_later()
	repo.db.execute("UPDATE club_plan SET wage_budget = ? WHERE organisation_id = ?;", [repo.wage_bill(club) * 3, club])
	await session.act(&"ask_owner", [Boardroom.WAGES])
	check(int(repo.board.last_meeting(club, session.human_manager_id)["granted"]) == 0, "but not for somebody who has room left")
	_later()
	repo.board.finish_work(club)
	var level := int(repo.world.club(club)["youth_level"])
	var funds := repo.organisation_balance(club)
	await session.act(&"ask_owner", [Boardroom.BUILD, "youth_level"])
	var work := repo.board.work_at(club)
	check(not work.is_empty() and funds - repo.organisation_balance(club) == ClubBoard.build_cost(level + 1), "the owner pays for a better academy")
	check(ClubBoard.finish_works(repo, int(work["done_day"])) and int(repo.world.club(club)["youth_level"]) == level + 1, "and one day it is ready")
	_later()
	repo.db.execute("UPDATE club_plan SET target = 1 WHERE organisation_id = ?;", [club])
	var fair := ClubBoard.target_for(Boardroom.place_of(repo, club), int(repo.world.club(club)["ambition"]))
	await session.act(&"ask_owner", [Boardroom.GOAL])
	if fair > 2:
		check(int(repo.board.plan(club)["target"]) > 1 and float(repo.management.approach(club)["trust"]) < 95.0, "a goal within reach costs some trust")
	_later()
	repo.management.set_trust(club, 5.0)
	await session.act(&"ask_owner", [Boardroom.TRANSFERS])
	check(int(repo.board.last_meeting(club, session.human_manager_id)["granted"]) == 0, "nobody hands money to a manager they do not trust")
	repo.management.set_trust(club, 70.0)

	section("Moving money")
	repo.db.execute("UPDATE club_plan SET transfer_budget = 12000, wage_budget = ? WHERE organisation_id = ?;", [repo.wage_bill(club), club])
	check(str(await session.act(&"shift_budget", [1000])) == "" and int(repo.board.plan(club)["transfer_budget"]) == 0 and int(repo.board.plan(club)["wage_budget"]) == repo.wage_bill(club) + 1000, "transfer money becomes wages")
	check(str(await session.act(&"shift_budget", [100])) != "", "as long as there is any")
	check(str(await session.act(&"shift_budget", [-1000])) == "" and int(repo.board.plan(club)["transfer_budget"]) == 12000, "and back")
	check(str(await session.act(&"shift_budget", [-1000])) != "", "but not the pay of those who are here")
	check(str(await session.act(&"own_budgets", [1, 1])) == HumanActions.NOT_YOURS and str(await session.act(&"build", ["youth_level"])) == HumanActions.NOT_YOURS, "a manager is not the owner")
	var months := repo.board.months(club, repo.current_day(), 12)
	check(months.size() == 1 and int(months[0]["came"]) >= 5000000 and int(months[0]["went"]) > 0, "the month's money")
	check(repo.board.months(club, 400, 12).size() == 12 and str(repo.board.months(club, 400, 12)[-1]["label"]) == "Feb", "a year has twelve")


## As if the last meeting had been a month ago.
func _later() -> void:
	repo.db.execute("UPDATE board_meeting SET day = day - 40;")


func _test_scouts(session: CareerSession) -> void:
	section("Telling the scouts")
	check(str(await session.act(&"scout_brief", ["goalkeeper", "", 0, false])) != "", "a role there is")
	check(str(await session.act(&"scout_brief", ["sniper", "", 26, false])) == "", "a sniper, not too old")
	var before: Dictionary = repo.market.reports().get(club, {})
	var day := repo.current_day()
	while GameDate.weekday(day) != 0:
		day += 1
	check(ClubKnowledge.weekly(repo, day, _dice), "a Monday")
	var looked := 0
	var fitting := 0
	for id: String in repo.market.reports().get(club, {}):
		var now: Dictionary = repo.market.reports()[club][id]
		if int(now["updated_day"]) != day or (before.has(id) and is_equal_approx(float((before[id] as Dictionary)["confidence"]), float(now["confidence"]))):
			continue
		looked += 1
		var who := repo.get_player(id)
		if who.preferred_role == &"sniper" and who.age(day) <= 26:
			fitting += 1
	check(fitting >= 1, "they watch snipers (%d of %d)" % [fitting, looked])
	# The staff know a brilliant one well.
	var star := ""
	for player: Dictionary in repo.transfer_pool(day + 1):
		if WorldMarket.wants_move(int(player["tier"]), int(player["org_reputation"]), repo.get_organisation(club).tier, repo.organisation_reputation(club)) and str(player["preferred_role"]) == "sniper" and str(player["organisation_id"]) != club and GameDate.age(int(player["birth_day"]), day) <= 26:
			star = str(player["player_id"])
			break
	repo.market.set_report(club, star, 99.0, 90.0, day)
	var org := repo.get_organisation(club)
	var pool := repo.transfer_pool(day + 1)
	var squad := pool.filter(func(player: Dictionary) -> bool: return str(player["organisation_id"]) == club)
	check(ScoutBrief.report(repo, org, repo.market.reports()[club], pool, squad, day), "they report")
	check(repo.board.tips(club).has(star), "and name the best they have seen")
	repo.reader = session.human_manager_id
	check(repo.news(20, 3).any(func(story: Dictionary) -> bool: return str(story["player_id"]) == star and str(story["headline"]).contains("recommend")), "in the news for the manager")
	var count := repo.board.tips(club).size()
	check(ScoutBrief.report(repo, org, {star: repo.market.reports()[club][star]}, pool, squad, day + 7) and repo.board.tips(club).size() == count, "once")
	check(str(await session.act(&"no_brief", [])) == "" and repo.board.brief(club).is_empty(), "and they can choose for themselves again")


func _test_page(app: Node) -> void:
	section("The page")
	_later()
	app.call("open_career_hub")
	await wait_frames(4)
	var hub := tree.get_first_node_in_group(&"career_hub")
	hub.call("navigate", &"boardroom")
	await wait_frames(3)
	var page := hub.get("current_page") as CareerBoardroomPage
	check(page != null and page.ask_buttons.size() == 3 and page.build_buttons.size() == 4 and page.shift_buttons.size() == 6, "the boardroom")
	page.ask_buttons[Boardroom.TRANSFERS].pressed.emit()
	await wait_frames(4)
	page = hub.get("current_page") as CareerBoardroomPage
	check(page.ask_buttons.is_empty() and page.build_buttons.values().all(func(button: Button) -> bool: return button.disabled), "after a meeting the owner has no time")
	hub.call("navigate", &"transfers")
	await wait_frames(3)
	var transfers := hub.get("current_page") as CareerTransfersPage
	transfers.brief_role.select(1)
	transfers.brief_button.pressed.emit()
	await wait_frames(4)
	check(str(repo.board.brief(club).get("role", "")) == String(CareerCatalog.ROLES[0]), "scouts are sent from Transfers")
	check(CareerCalendar.advance_to(repo, 40, _dice), "a month goes by")
	var records := repo.stories.club_records(club)
	check(records.size() >= 3 and str(records[0]["what"]) == "Most maps", "the club has records (%d)" % records.size())
	hub.call("navigate", &"team", {"org_id": club, "tab": "history"})
	await wait_frames(3)
	check(hub.get("current_page_id") == &"team", "shown under its history")


func _test_own_club(session: CareerSession) -> void:
	section("A club of one's own")
	repo.manager.set_owned(session.human_manager_id, club)
	check(str(await session.act(&"ask_owner", [Boardroom.TRANSFERS])) != "", "an owner asks nobody")
	check(str(await session.act(&"own_budgets", [50000, 9000])) == "" and int(repo.board.plan(club)["transfer_budget"]) == 50000 and int(repo.board.plan(club)["wage_budget"]) == 9000, "and sets the budgets")
	check(str(await session.act(&"own_budgets", [1 << 40, 0])) != "" and str(await session.act(&"own_budgets", [-5, 0])) != "", "within what there is")
	repo.board.finish_work(club)
	check(str(await session.act(&"build", ["training_level"])) == "" and not repo.board.work_at(club).is_empty(), "has things built")
	check(str(await session.act(&"build", ["youth_level"])) != "", "one at a time")
	repo.board.finish_work(club)
	check(ClubBoard.plan(repo, GameDate.make(1, 7, 3), _dice), "July comes")
	check(int(repo.board.plan(club)["transfer_budget"]) == 50000 and repo.board.work_at(club).is_empty(), "and nobody decides for them")


func _clean(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for folder: String in dir.get_directories():
		_clean(path.path_join(folder))
	DirAccess.remove_absolute(path)
