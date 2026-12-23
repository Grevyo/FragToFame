extends TestSuite
## Scouting and transfers: what each club knows for itself, loans, agents, and promises kept or broken.

const TEST_ROOT: String = "user://tests/player_market"
const PROFILE: Dictionary = {"first_name": "Ines", "last_name": "Holt", "nickname": "Tallow",
	"nation_id": "pt", "preferred_role": &"support", "difficulty": &"standard", "age": 19}


func suite_name() -> String:
	return "Scouting and transfers"


func run() -> void:
	_clean(ProjectSettings.globalize_path(TEST_ROOT))
	_test_rules()
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	await _test_world(app)
	app.call("close_career")
	app.set("career_saves", original)
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _test_rules() -> void:
	section("Finding out")
	var rng := _rng(4)
	var error := {90.0: 0.0, 15.0: 0.0}
	var sure := {90.0: 0.0, 15.0: 0.0}
	for judgement: float in error:
		for player: int in 200:
			var report: Dictionary = {}
			for look: int in 4:
				report = ClubKnowledge.after_look(report, 70.0, judgement, 1.0, rng)
			error[judgement] += absf(float(report["estimate"]) - 70.0) / 200.0
			sure[judgement] += float(report["confidence"]) / 200.0
	check(error[90.0] < error[15.0] and sure[90.0] > sure[15.0] and sure[90.0] <= ClubKnowledge.MOST, "good judges are closer and surer (%.1f against %.1f off)" % [error[90.0], error[15.0]])
	check(ClubKnowledge.view(60.0, {}) == 60.0 and absf(ClubKnowledge.view(60.0, {"estimate": 80.0, "confidence": 50.0}) - 70.0) < 0.01, "a club trusts its own report as far as it is sure")

	check(WorldDevelopment.company_bias(75, 4, 40) < -3.0 and WorldDevelopment.company_bias(65, 1, 60) > 2.0
		and absf(WorldDevelopment.company_bias(75, 4, 95)) < absf(WorldDevelopment.company_bias(75, 4, 40)), "the world judges players by their company, less so the ones it knows")

	section("Agents")
	var shark := {"negotiation": 90, "greed": 18}
	check(Agents.salary(5000, shark, 40.0) > Agents.salary(5000, {}, 40.0) and Agents.salary(5000, shark, 95.0) < 5000, "a good negotiator is paid for on either side")
	check(Agents.cut(5000, shark) > Agents.cut(5000, {"negotiation": 90, "greed": 4}) and Agents.cut(5000, {}) == 0, "and a greedy one costs the club more")

	section("Promises")
	var loyal := {&"loyalty": 18, &"motivation": 80}
	var promise := {"organisation_id": "a", "kind": SquadPromises.STARTING}
	check(SquadPromises.weight(promise, "a", loyal) > SquadPromises.weight(promise, "a", {&"loyalty": 3}) and SquadPromises.weight(promise, "b", loyal) == 0.0,
		"loyal managers remember what they promised")
	check(not SquadPromises.persuades({"ambition": 20}, {}, rng), "nobody can promise anything without a manager")


func _test_world(app: Node) -> void:
	section("A club's own eyes")
	check(str(app.call("new_career", "Market", PROFILE)).is_empty(), "a career starts")
	var session := app.get("career") as CareerSession
	var repo := session.repo
	var rng := _rng(5)
	check(CareerCalendar.advance_to(repo, 9, rng), "the first week passes")
	var reports := repo.market.reports()
	var big := repo.organisations()[0]["organisation"] as CareerRecords.OrganisationRecord
	var small := repo.organisations()[-1]["organisation"] as CareerRecords.OrganisationRecord
	check(reports.size() == repo.organisation_count() and (reports[big.id] as Dictionary).size() > (reports[small.id] as Dictionary).size(),
		"every club has looked around, bigger ones wider (%d players against %d)" % [(reports[big.id] as Dictionary).size(), (reports[small.id] as Dictionary).size()])
	var before := float(repo.db.scalar("SELECT AVG(confidence) FROM club_report;", [], 0.0))
	check(ClubKnowledge.monthly(repo) and float(repo.db.scalar("SELECT AVG(confidence) FROM club_report;", [], 0.0)) < before, "what they know fades")
	check(repo.market.agents().size() == Agents.COUNT and int(repo.db.scalar("SELECT COUNT(*) FROM player_agent;", [], 0)) > 50, "agents have clients")

	section("Loans")
	var parent := big
	var host := small
	var talent := _bench_player(repo, parent, rng)
	var place := repo.roster(host.id)[4]
	check(bool(Loans.lend(repo, talent, parent, {"org": host, "weakest": place}, 10, rng)), "a club lends a young player")
	var player_id := (talent["player"] as CareerRecords.PlayerRecord).id
	var there := repo.active_contract(player_id)
	check(there.organisation_id == host.id and not there.is_substitute and int(repo.market.loans()[player_id]["parent_share"]) + there.monthly_salary
		== (talent["contract"] as CareerRecords.ContractRecord).monthly_salary, "who starts there; the two clubs share the wage")
	check(not repo.transfer_pool(400).any(func(found: Dictionary) -> bool: return str(found["player_id"]) == player_id), "nobody can buy them meanwhile")
	check(Loans.settle(repo, 60, rng) and repo.active_contract(player_id).organisation_id == host.id, "the loan runs")
	check(Loans.settle(repo, there.end_day, rng), "until its last day")
	var home := repo.active_contract(player_id)
	check(home != null and home.organisation_id == parent.id and home.end_day == (talent["contract"] as CareerRecords.ContractRecord).end_day
		and not repo.market.loans().has(player_id), "and the old contract goes on at home")

	section("Keeping one's word")
	repo.set_person_mood(player_id, 0, false, "", 60)
	repo.db.execute("UPDATE person SET loyalty = 8 WHERE player_id = ?;", [player_id])
	var starter := (repo.roster(parent.id)[0]["player"] as CareerRecords.PlayerRecord).id
	repo.set_person_mood(starter, 0, false, "", 60)
	for map: int in 6:
		repo.db.execute("""INSERT INTO sim_player_map (day, map_number, player_id, organisation_id, career_fixture_id, rounds, kills, deaths, assists, damage,
			kast_rounds, opening_kills, clutch_wins, rating, won) VALUES (210, ?, ?, ?, 'test', 20, 15, 15, 3, 1500, 14, 2, 0, 1.0, 1);""",
			[map + 1, starter, parent.id])
	check(SquadPromises.make(repo, player_id, parent.id, SquadPromises.CHANCES, 200) and SquadPromises.make(repo, starter, parent.id, SquadPromises.STARTING, 200), "two players are promised something")
	check(SquadPromises.settle(repo, 300, rng) and repo.market.promises().has(player_id), "nothing is decided early")
	check(SquadPromises.settle(repo, 500, rng) and repo.market.promises().is_empty(), "in time it is")
	check(int(repo.person(starter)["happiness"]) > 0 and int(repo.person(player_id)["happiness"]) < 0 and int(repo.person(player_id)["wants_move"]) == 1,
		"the one who played is glad, the one who did not wants to leave")
	check(Agents.weekly(repo, 504, rng), "agents make their calls")

	section("On the pages")
	app.call("go_to", &"career_hub")
	await wait_frames(4)
	var hub := tree.current_scene
	hub.call("navigate", &"player", {"player_id": player_id})
	await wait_frames(2)
	check(_shows(hub, "Agent"), "a player's page says who speaks for them")
	hub.call("navigate", &"team", {"org_id": big.id, "tab": "scouting"})
	await wait_frames(2)
	check(not _shows(hub, "Players the club has watched"), "a stranger cannot see a club's reports")
	var contract := CareerRecords.ContractRecord.new()
	contract.id = "con_market_test"
	contract.player_id = session.human_player_id
	contract.organisation_id = big.id
	contract.role = &"support"
	contract.is_substitute = true
	contract.start_day = 1
	contract.end_day = 900
	check(repo.sign_contract(contract), "someone at the club")
	hub.call("navigate", &"team", {"org_id": big.id, "tab": "scouting"})
	await wait_frames(2)
	check(_shows(hub, "Players the club has watched"), "can")


## A young player on the bench of [param org], as a roster entry.
func _bench_player(repo: CareerRepository, org: CareerRecords.OrganisationRecord, rng: RandomNumberGenerator) -> Dictionary:
	var pool := repo.free_agent_pool()
	var contract := CareerRecords.ContractRecord.new()
	contract.id = Ids.seeded("con", rng)
	contract.player_id = str(pool[0]["id"])
	contract.organisation_id = org.id
	contract.role = &"rifler"
	contract.is_substitute = true
	contract.monthly_salary = 9000
	contract.start_day = 5
	contract.end_day = 900
	repo.sign_contract(contract)
	for member: Dictionary in repo.roster(org.id):
		if (member["contract"] as CareerRecords.ContractRecord).id == contract.id:
			return member
	return {}


func _rng(value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = value
	return rng


func _shows(root: Node, text: String) -> bool:
	for node: Node in root.find_children("*", "Label", true, false):
		if (node as Label).text.contains(text):
			return true
	return false


func _clean(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for sub: String in DirAccess.get_directories_at(path):
		_clean(path.path_join(sub))
	for file: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
