extends TestSuite
## Buy-out clauses: who gets one, what it is worth, and what happens when somebody pays it.

const TEST_ROOT: String = "user://tests/buyouts"
const MANAGER: Dictionary = {"career": "manager", "first_name": "Robin", "last_name": "Marsh", "nation_id": "gb", "background": "coach", "age": 38}
const PLAYER: Dictionary = {"first_name": "Alex", "last_name": "Reed", "nickname": "Clause", "nation_id": "gb", "preferred_role": &"rifler", "difficulty": &"standard", "age": 18}

var _dice := RandomNumberGenerator.new()


func suite_name() -> String:
	return "Buy-out clauses"


func run() -> void:
	_dice.seed = 11
	section("Sums")
	check(Buyouts.chance(18, 6, 10, 70.0, 30.0) > 0.4 and Buyouts.chance(8, 15, -20, 30.0, 60.0) == 0.0, "the ambitious and well known get one, the loyal at a big club do not")
	check(Buyouts.times(80.0, 30.0, 10) < Buyouts.times(30.0, 80.0, 10), "a good bargainer on the club's side makes it dear")
	check(Buyouts.worth_to(18, 100000, 100000) > Buyouts.worth_to(18, 300000, 100000) and Buyouts.worth_to(4, 100000, 100000) == 0.0 and Buyouts.worth_to(18, 0, 100000) == 0.0, "it is worth most when it is in reach, and only to the ambitious")
	check(Buyouts.tempting(100000, 90000) and not Buyouts.tempting(200000, 90000) and not Buyouts.tempting(0, 90000), "nobody pays a clause far above the price")
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	for profile: Dictionary in [MANAGER, PLAYER]:
		var problem: String = app.call("new_career", "Buyouts %d" % profile.size(), profile)
		check(problem.is_empty(), "a career starts (%s)" % problem)
		if problem.is_empty():
			var session := app.get("career") as CareerSession
			if session.is_manager():
				await _test_manager(app, session)
			else:
				await _test_player(session)
		app.call("close_career")
	app.set("career_saves", original)
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _contracted(repo: CareerRepository, club: String) -> Dictionary:
	for row: Dictionary in repo.search_players({"ai_only": true, "limit": 400}):
		if row["organisation_id"] != null and str(row["organisation_id"]) != club and ManagerDeals.interest(repo, str(row["id"]), club) > 0.0:
			return row
	return {}


func _test_manager(app: Node, session: CareerSession) -> void:
	section("A manager")
	var repo := session.repo
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if org.tier == 1 and repo.transaction(func() -> bool: return HumanManager.take_charge(repo, session.human_manager_id, org.id, 3000, 900, _dice)):
			break
	var club := session.club_id()
	repo.db.execute("UPDATE contract SET start_day = -400 WHERE status = 'active';")
	repo.db.execute("UPDATE club_plan SET transfer_budget = 90000000, wage_budget = 9000000;")
	repo.add_organisation_money(club, 50000000, 3, "income", "Test")
	while repo.roster(club).size() >= WorldMarket.MAX_SQUAD:
		var last := repo.roster(club)[-1]["contract"] as CareerRecords.ContractRecord
		repo.end_contract(last.id, "terminated", 3)
	var target := _contracted(repo, club)
	var id := str(target["id"])
	check(Buyouts.put(repo, id, 40000) and repo.market.buyout_of(id) == 40000 and repo.market.buyouts()[id] == 40000, "a clause is kept")
	check(ManagerDeals.asking_price(repo, id, club) <= 40000, "no club asks for more than the clause")
	check(str(await session.act(&"bid", [id, 40000])) == "", "the clause is bid")
	var deal := repo.deals.open_for(club, id)
	check(str(deal.get("stage", "")) == "terms", "and the player talks at once")
	repo.db.execute("UPDATE person SET ambition = 19 WHERE player_id = ?;", [id])
	var worth := Buyouts.value(repo, id, repo.current_day(), 2)
	var plain := ManagerDeals.demand(repo, id, club)
	var with_clause := ManagerDeals.demand(repo, id, club, "", Buyouts.written(worth, 1.0))
	check(with_clause < plain, "the ambitious ask for less with one (%d, %d)" % [with_clause, plain])
	var cheap: Dictionary = await session.act(&"offer_terms", [str(deal["id"]), plain, 2, "", 5000])
	check(worth <= 7000 or not bool(cheap["ok"]), "but the owner does not give them away")
	var signed: Dictionary = await session.act(&"offer_terms", [str(deal["id"]), plain, 2, "", Buyouts.written(worth, 1.5)])
	check(bool(signed["signed"]), "signed (%s)" % signed["message"])
	check(repo.active_contract(id).organisation_id == club and repo.market.buyout_of(id) == Buyouts.written(worth, 1.5), "with the new clause, and without the old one")
	_test_paid(repo, club, id)
	app.call("open_career_hub")
	await wait_frames(4)
	var hub := tree.get_first_node_in_group(&"career_hub")
	var other := _contracted(repo, club)
	Buyouts.put(repo, str(other["id"]), 65000)
	hub.call("navigate", &"player", {"player_id": str(other["id"])})
	await wait_frames(3)
	var texts := (hub.get("current_page") as Node).find_children("*", "Label", true, false).filter(func(label: Node) -> bool: return (label as Label).text.contains("buy-out of"))
	check(not texts.is_empty(), "their page tells of it")


## Clubs of the world come for a player with a small clause: the human is told, not asked.
func _test_paid(repo: CareerRepository, club: String, id: String) -> void:
	section("Paid by others")
	repo.db.execute("UPDATE contract SET start_day = -400 WHERE status = 'active';")
	Buyouts.put(repo, id, 5000)
	for entry: Dictionary in repo.organisations():
		repo.add_organisation_money((entry["organisation"] as CareerRecords.OrganisationRecord).id, 5000000, 3, "income", "Test")
	var day := 7
	while not WorldMarket.is_market_day(day):
		day += 1
	var step := 0
	while repo.active_contract(id) != null and repo.active_contract(id).organisation_id == club and step < 40:
		step += 1
		if not WorldMarket.transfers(repo, day, _dice):
			check(false, "market day %d" % step)
			break
	var bids := int(repo.db.scalar("SELECT COUNT(*) FROM player_deal WHERE organisation_id = ? AND player_id = ? AND kind = 'sell';", [club, id], 0))
	check(bids == 0, "nobody asks the club about a player with a clause within reach")
	if repo.active_contract(id).organisation_id != club:
		check(int(repo.db.scalar("SELECT COUNT(*) FROM world_news WHERE player_id = ? AND headline LIKE '%cannot refuse%';", [id], 0)) == 1, "and it is told")
	else:
		check(true, "nobody wanted them in this world after %d market days" % step)
	check(repo.market.buyouts().size() > 1, "contracts of the world have clauses too (%d)" % repo.market.buyouts().size())


func _test_player(session: CareerSession) -> void:
	section("A player")
	var repo := session.repo
	var me := session.human_player_id
	var org := repo.organisations()[-1]["organisation"] as CareerRecords.OrganisationRecord
	var agreed := 0
	for index: int in 40:
		var offer := {"id": "ofr_test%d" % index, "player_id": me, "organisation_id": org.id, "kind": CareerOffers.KIND_CONTRACT, "role": "rifler", "monthly_salary": 500, "years": 2,
			"created_day": repo.current_day(), "expires_day": repo.current_day() + 7}
		repo.insert_offer(offer)
		var answer := Buyouts.ask(repo, me, str(offer["id"]), _dice)
		var row := repo.offer(str(offer["id"]))
		if bool(answer["ok"]):
			agreed += 1
		if index < 2:
			check(bool(answer["ok"]) == (int(row["buyout"]) > 0) and int(row["negotiated"]) == 1, "what is said is what is written")
		if index < 39:
			repo.set_offer_status(str(offer["id"]), "declined", repo.current_day())
	check(agreed > 0 and agreed < 40, "some clubs agree, some do not (%d of 40)" % agreed)
	check(not bool((await session.act(&"ask_buyout", ["ofr_test39"]))["ok"]), "one can ask once")
	repo.db.execute("UPDATE career_offer SET buyout = 25000 WHERE id = 'ofr_test39';")
	check(CareerOffers.sign_human(repo, me, repo.offer("ofr_test39")).is_empty() and repo.market.buyout_of(me) == 25000, "signing puts it into the contract")


func _clean(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for folder: String in dir.get_directories():
		_clean(path.path_join(folder))
	DirAccess.remove_absolute(path)
