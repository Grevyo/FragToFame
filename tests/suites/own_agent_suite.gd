extends TestSuite
## What a signed human professional has outside the team talk: an agent, a loan to a smaller club, and promises that
## come with a contract.

const TEST_ROOT: String = "user://tests/own_agent"
const PROFILE: Dictionary = {"first_name": "Alex", "last_name": "Reed", "nickname": "Reedy", "nation_id": "gb",
	"preferred_role": &"rifler", "difficulty": &"standard", "age": 20}

var repo: CareerRepository
var me: String
var club: String
var _dice := RandomNumberGenerator.new()


func suite_name() -> String:
	return "My agent, loans and promises"


func run() -> void:
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	_dice.seed = 9
	_test_rules()
	var problem: String = app.call("new_career", "Agent", PROFILE)
	check(problem.is_empty(), "a career starts (%s)" % problem)
	if problem.is_empty():
		var session := app.get("career") as CareerSession
		repo = session.repo
		me = session.human_player_id
		check(WorldFinance.ensure(repo, 0) and Agents.ensure(repo, 0, _dice), "clubs have money and agents are around")
		_test_hire()
		_test_promise()
		_test_pay()
		_test_looking()
		_test_faded()
		_test_loan()
		_test_promise_due()
		await _test_page(app)
	app.call("close_career")
	app.set("career_saves", original)
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _agent(negotiation: int, greed: int, contacts: int) -> Dictionary:
	return {"id": "agt_%d_%d_%d" % [negotiation, greed, contacts], "first_name": "Sam", "last_name": "Vale", "nation_id": "gb", "negotiation": negotiation,
		"greed": greed, "contacts": contacts, "clients": 0}


func _test_rules() -> void:
	section("Agents and what they want")
	check(OwnAgent.bar(_agent(90, 10, 19)) > OwnAgent.bar(_agent(50, 10, 10)) and OwnAgent.takes(_agent(30, 5, 4), 5.0) and not OwnAgent.takes(_agent(90, 10, 19), 20.0),
		"the best agents want known players, the others take beginners")
	check(OwnAgent.share(_agent(50, 20, 10)) > OwnAgent.share(_agent(50, 2, 10)) and OwnAgent.share({}) == 0.0, "greedy ones keep more")
	check(OwnAgent.reach(_agent(50, 5, 20)) > OwnAgent.reach(_agent(50, 5, 5)) and OwnAgent.reach({}) == 0.0, "contacts make clubs look")


func _test_hire() -> void:
	section("Signing with an agent")
	for row: Dictionary in [_agent(95, 10, 20), _agent(80, 20, 8)]:
		repo.market.insert_agent(row)
	repo.set_reputation(me, 30, 0)
	check(OwnAgent.hire(repo, me, "agt_95_10_20").contains("see more of you"), "the best one says no")
	var without := OwnAgent.talk_chance(repo, me, "")
	check(OwnAgent.hire(repo, me, "agt_80_20_8").is_empty() and str(repo.market.agent_of(me)["id"]) == "agt_80_20_8", "another says yes")
	check(OwnAgent.talk_chance(repo, me, "") > without and OwnAgent.salary(repo, me, "", 1000) > Agents.salary(1000, {}, 40.0), "who talks better gets more")
	check(OwnAgent.dismiss(repo, me) != "" and OwnAgent.hire(repo, me, "agt_95_10_20") != "", "it is for three months at least")
	check(CareerOffers.seen_by_clubs(repo, me) > CareerOffers.own_visibility(repo, me), "more clubs hear of the player")


## Offers of a contract from [member club]: a tier 3 team with a manager, and room.
func _offer(id: String) -> void:
	repo.insert_offer({"id": id, "player_id": me, "organisation_id": club, "kind": CareerOffers.KIND_CONTRACT, "role": "rifler", "monthly_salary": 2000, "years": 3,
		"created_day": repo.current_day(), "expires_day": repo.current_day() + 7})


func _level(player_id: String, value: int) -> void:
	var seen: Dictionary = {}
	for ability: StringName in CareerCatalog.ABILITIES:
		seen[ability] = value
	repo.set_perceived(player_id, seen, 60, repo.current_day())


func _test_promise() -> void:
	section("A promise instead of money")
	var leaders := ManagerDecisions.leaders(repo)
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if org.tier == 3 and leaders.has(org.id) and int(entry["roster_size"]) >= 5 and int(entry["roster_size"]) < WorldMarket.MAX_SQUAD:
			club = org.id
	_level(me, 99)
	_offer("ofr_promise")
	var answer := CareerOffers.ask_promise(repo, me, "ofr_promise", _dice)
	check(bool(answer["ok"]) and str(repo.offer("ofr_promise")["promise"]) == SquadPromises.STARTING, "a manager promises a place to someone better than the five (%s)" % answer["message"])
	check(not bool(CareerOffers.negotiate(repo, me, "ofr_promise", _dice)["ok"]) and int(repo.offer("ofr_promise")["monthly_salary"]) == 2000, "then the money is final")
	check(CareerOffers.accept(repo, me, "ofr_promise").is_empty() and str(repo.market.promises().get(me, {}).get("kind", "")) == SquadPromises.STARTING,
		"the promise counts from the signature")


func _test_pay() -> void:
	section("The agent's share")
	var before := repo.player_balance(me)
	check(WorldFinance.monthly(repo, repo.current_day()) and repo.player_balance(me) == before + 2000 - roundi(2000 * OwnAgent.share(repo.market.agent_of(me))),
		"is kept from the salary each month")


func _test_looking() -> void:
	section("Behind the manager's back")
	OwnManager.daily(repo, repo.current_day(), _dice)
	check(OwnAgent.set_looking(repo, me, true).is_empty() and OwnAgent.is_looking(repo, me), "the agent looks for another club")
	repo.set_reputation(me, 80, repo.current_day())
	_level(me, 70)
	var bids := 0
	for attempt: int in 300:
		CareerHumanContracts.daily(repo, repo.get_player(me), repo.active_contract(me), repo.current_day(), _dice)
		bids = repo.offers(me, true).size()
		if bids > 0:
			break
	check(bids == 1, "clubs make a bid although the player has only just signed")
	for offer: Dictionary in repo.offers(me, true):
		repo.set_offer_status(str(offer["id"]), "declined", repo.current_day())
	var monday := TeamWeeks.monday(repo.current_day()) + 7
	for week: int in 100:
		OwnAgent.daily(repo, monday, _dice)
		if float(repo.standing.of(me)["bond"]) < 0.0:
			break
	check(float(repo.standing.of(me)["bond"]) < 0.0 and str(repo.standing.of(me)["said"]).contains("agent"), "sooner or later the manager hears of it")
	check(OwnAgent.set_looking(repo, me, false).is_empty() and not OwnAgent.is_looking(repo, me), "it can be stopped")


func _test_faded() -> void:
	section("Agents come and go")
	repo.set_reputation(me, 0, repo.current_day())
	repo.db.execute("UPDATE player_agent SET since_day = -400 WHERE player_id = ?;", [me])
	repo.db.execute("UPDATE agent SET contacts = 20, negotiation = 95 WHERE id = 'agt_80_20_8';")
	var first := 0
	while GameDate.month_and_day(first).y != 1 or first == 0:
		first += 1
	check(OwnAgent.daily(repo, first, _dice) and repo.market.agent_of(me).is_empty(), "nobody keeps a client who is forgotten")
	repo.set_reputation(me, 60, repo.current_day())
	check(OwnAgent.daily(repo, first, _dice) and not str(repo.standing.agent_talks(me)["approached_by"]).is_empty()
		and repo.news_on(first, WorldSimulation.HEADLINE).any(func(story: Dictionary) -> bool: return str(story["headline"]).contains("your agent")), "a known player is asked by one")
	var asked := repo.news_on(first, WorldSimulation.HEADLINE).size()
	check(OwnAgent.daily(repo, first, _dice) and repo.news_on(first, WorldSimulation.HEADLINE).size() == asked, "who does not ask again at once")


func _test_loan() -> void:
	section("On loan")
	repo.db.execute("DELETE FROM squad_promise WHERE player_id = ?;", [me])
	check(OwnManager.not_now(repo, me, OwnManager.LOAN, OwnManager.picture(repo, me)) != "", "starters are not lent")
	repo.set_contract_substitute(repo.active_contract(me).id, true)
	check(OwnManager.ask(repo, me, OwnManager.LOAN).is_empty(), "a substitute asks for a loan")
	var offers := repo.offers(me, true)
	check(offers.size() == 1 and str(offers[0]["kind"]) == CareerOffers.KIND_LOAN and int(offers[0]["tier"]) > 3, "the manager finds a smaller club (%s)" % repo.standing.of(me)["said"])
	if offers.is_empty():
		return
	check(not bool(CareerOffers.negotiate(repo, me, str(offers[0]["id"]), _dice)["ok"]), "a loan has nothing to negotiate")
	var host := str(offers[0]["organisation_id"])
	var problem := CareerOffers.accept(repo, me, str(offers[0]["id"]))
	var contract := repo.active_contract(me)
	check(problem.is_empty() and contract.organisation_id == host and not contract.is_substitute and repo.lineup(host).size() == CareerFixtures.TEAM_SIZE, "the player starts there (%s)" % problem)
	var before := repo.player_balance(me)
	check(WorldFinance.monthly(repo, repo.current_day()) and repo.player_balance(me) == before + 2000, "for the same pay")
	OwnManager.daily(repo, repo.current_day(), _dice)
	check(OwnManager.not_now(repo, me, OwnManager.LEAVE, OwnManager.picture(repo, me)).contains("loan"), "contracts are a matter for the club at home")
	check(CareerHumanContracts.daily(repo, repo.get_player(me), contract, contract.end_day - CareerHumanContracts.RENEWAL_NOTICE, _dice) and repo.offers(me, true).is_empty(),
		"and nobody offers to renew a loan")
	var until := int(repo.market.loans()[me]["until_day"])
	check(Loans.settle(repo, until - 1, _dice) and repo.active_contract(me).organisation_id == host, "it lasts as long as was said")
	check(Loans.settle(repo, until, _dice) and repo.active_contract(me).organisation_id == club and repo.active_contract(me).monthly_salary == 2000, "then the player is back")


func _test_promise_due() -> void:
	section("When a promise is due")
	OwnManager.daily(repo, repo.current_day(), _dice)
	var due := repo.current_day()
	var series := int(repo.db.scalar("SELECT MIN(id) FROM league_fixture;", [], 0))
	repo.db.execute("""INSERT INTO sim_player_map (day, league_fixture_id, map_number, player_id, organisation_id, rounds, kills, deaths, assists, damage,
		kast_rounds, opening_kills, clutch_wins, rating, won) VALUES (?, ?, 1, ?, ?, 20, 15, 15, 3, 1500, 14, 2, 0, 1.0, 1);""",
		[due, series, (repo.roster(club)[0]["player"] as CareerRecords.PlayerRecord).id, club])
	repo.market.set_promise(me, club, SquadPromises.STARTING, due - 10, due)
	check(SquadPromises.settle(repo, due, _dice) and OwnManager.is_listed(repo.standing.of(me), due, club) and not repo.market.promises().has(me),
		"a manager who breaks their word lets the player go")
	# The same map, but played by the human in first person.
	repo.db.execute("DELETE FROM sim_player_map WHERE league_fixture_id = ?;", [series])
	for sql: Array in [["INSERT INTO career_fixture (id, player_id, scheduled_day, setup_json, submission_id, result_json) VALUES ('cf_own', ?, ?, ?, 'sub_own', ?);",
			[me, due, JSON.stringify({"home_team_id": club, "away_team_id": "org_x", "home_lineup": [{"player_id": me}]}), JSON.stringify({"home_score": 9, "away_score": 4})]],
			["INSERT INTO career_match_event VALUES ('cf_own', 1, '[]');", []],
			["INSERT INTO career_match_stat VALUES ('cf_own', ?, ?);", [me, JSON.stringify({"rounds": 13, "kills": 20, "deaths": 9})]],
			["INSERT INTO career_match_rating VALUES ('cf_own', ?, 2, 1.4);", [me]]]:
		check(repo.db.execute(str(sql[0]), sql[1] as Array), "a played match is stored")
	repo.insert_series_map(series, 1, "cf_own", true)
	var played := repo.db.row("SELECT * FROM club_map_line WHERE player_id = ? AND league_fixture_id = ?;", [me, series])
	check(str(played.get("organisation_id", "")) == club and int(played.get("won", 0)) == 1 and int(played.get("kills", 0)) == 20 and repo.market.share_played(me, club, due) == 1.0,
		"matches played in first person count like simulated ones")
	var before := float(repo.standing.of(me)["bond"])
	repo.market.set_promise(me, club, SquadPromises.STARTING, due - 10, due)
	check(SquadPromises.settle(repo, due, _dice) and float(repo.standing.of(me)["bond"]) > before, "one who keeps it is trusted more")


func _test_page(app: Node) -> void:
	section("The page")
	app.call("open_career_hub")
	await wait_frames(3)
	var hub := tree.current_scene
	hub.call("navigate", &"my_agent")
	await wait_frames(2)
	var page := hub.get("current_page") as CareerMyAgentPage
	check(page != null and not page.hire_buttons.is_empty(), "lists agents who would have the player")
	if page == null or page.hire_buttons.is_empty():
		return
	var id: String = page.hire_buttons.keys()[0]
	page.hire_buttons[id].pressed.emit()
	await wait_frames(3)
	check(str(repo.market.agent_of(me)["id"]) == id and (hub.get("current_page") as CareerMyAgentPage).look_button != null, "and one press signs with them")


func _clean(folder: String) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for sub: String in dir.get_directories():
		_clean(folder.path_join(sub))
	DirAccess.remove_absolute(folder)
