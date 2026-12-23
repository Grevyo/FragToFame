extends TestSuite
## Money and boards: sponsors, owners who plan, expect and build, academies, and clubs that come and go.

const TEST_ROOT: String = "user://tests/club_business"
const PROFILE: Dictionary = {"first_name": "Ines", "last_name": "Holt", "nickname": "Tallow",
	"nation_id": "pt", "preferred_role": &"support", "difficulty": &"standard", "age": 19}


func suite_name() -> String:
	return "Money and boards"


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
	section("What owners decide")
	var fans := WorldStaff.fan_base(60)
	check(Sponsors.worth(60, fans * 3) > Sponsors.worth(60, fans) and Sponsors.worth(70, fans) > Sponsors.worth(60, fans), "sponsors pay for a name and a following")
	check(ClubBoard.target_for(10, 18) < 10 and ClubBoard.target_for(10, 3) > 10 and ClubBoard.target_for(1, 20) == 1, "ambition asks for more")
	var money := {"income": 100000, "costs": 60000}
	check(ClubBoard.transfer_budget(money, 100000, 10) == 0 and ClubBoard.transfer_budget(money, 900000, 16) > ClubBoard.transfer_budget(money, 900000, 5),
		"nothing is spent on transfers until the bills are safe, then by ambition")
	check(ClubBoard.wage_budget(money, 2000000, 10) > ClubBoard.wage_budget(money, 100000, 10), "savings loosen the wage budget")
	check(ClubBoard.build_cost(16) > ClubBoard.build_cost(6) * 5, "the best facilities are far dearer")
	check(ClubBoard.takeover_chance(80) > ClubBoard.takeover_chance(15) and ClubBoard.rescue_chance({"owner_kind": "investor", "ambition": 15})
		> ClubBoard.rescue_chance({"owner_kind": "founder", "ambition": 5}), "a known club finds help sooner")
	check(ClubBoard.verdict(3, 8) != ClubBoard.verdict(12, 8), "a year is judged by what was asked")
	check(Academies.places(20) == 5 and Academies.places(3) == 1 and Academies.worth(18, 70.0) > Academies.worth(3, 30.0) and Academies.worth(1, 0.0) > 1.0,
		"better academies take more and teach more")


func _test_world(app: Node) -> void:
	section("A club's business")
	check(str(app.call("new_career", "Business", PROFILE)).is_empty(), "a career starts")
	var repo := (app.get("career") as CareerSession).repo
	var dice := _rng(5)
	check(CareerCalendar.advance_to(repo, 2, dice), "the first days pass")
	var first := repo.organisations()[0]["organisation"] as CareerRecords.OrganisationRecord
	check(repo.board.sponsors(first.id).size() == 1 + Sponsors.PARTNERS and repo.board.plans().size() == repo.organisation_count(), "every club has sponsors and a plan")

	var deal := repo.board.sponsors(first.id)[0]
	repo.db.execute("UPDATE sponsor SET end_day = 31, target = 99 WHERE id = ?;", [deal["id"]])
	repo.db.execute("DELETE FROM world_ranking;")
	repo.circuit.set_ranking([{"organisation_id": first.id, "points": 100.0}] as Array[Dictionary], 30)
	var before := repo.organisation_balance(first.id)
	check(Sponsors.monthly(repo, 31, _rng(1)) and repo.organisation_balance(first.id) == before + int(deal["bonus"])
		and int(deal["bonus"]) > 0, "a sponsor whose hopes came true pays the bonus")

	section("Building")
	repo.add_organisation_money(first.id, 20000000, 31, "income", "Test")
	var level := repo.world.club(first.id)
	var started := false
	for attempt: int in 20:
		repo.db.execute("DELETE FROM facility_work;")
		ClubBoard.plan(repo, GameDate.make(1, 7, 2), _rng(attempt))
		started = not repo.board.work_at(first.id).is_empty()
		if started:
			break
	var work := repo.board.work_at(first.id)
	check(started and repo.organisation_balance(first.id) < before + 20000000 + int(deal["bonus"]), "a rich club improves itself and pays for it")
	if started:
		var facility := str(work["facility"])
		check(ClubBoard.finish_works(repo, int(work["done_day"])) and int(repo.world.club(first.id)[facility]) == int(level[facility]) + 1
			and repo.board.work_at(first.id).is_empty(), "and has something better when it is done")

	section("Academies")
	var rng := _rng(8)
	for month: int in 6:
		Academies.monthly(repo, 31 + month * 30, rng)
	var members := repo.board.academy(first.id)
	check(not members.is_empty() and members.size() <= Academies.places(int(repo.world.club(first.id)["youth_level"])), "academies fill up (%d here)" % members.size())
	if members.is_empty():
		return
	var talent := str(members[0]["id"])
	check(float(Academies.worths(repo)[talent]) > 1.0, "their players learn more")
	var rookies: Array[String] = []
	check(WorldRookies.generate(repo, 5, 300, rng, rookies) and rookies.size() == 5 and repo.board.academy_places().has(talent), "clubs keep theirs at New Year")
	repo.db.execute("UPDATE amateur SET believed = 80, level = 80, ceiling = 90, birth_day = ? WHERE id = ?;", [300 - 17 * GameDate.DAYS_PER_YEAR, talent])
	for member: Dictionary in repo.roster(first.id).slice(5):
		repo.end_contract((member["contract"] as CareerRecords.ContractRecord).id, "terminated", 300)
	var nickname := str(members[0]["nickname"])
	check(Academies.monthly(repo, 300, rng) and repo.roster(first.id).any(func(member: Dictionary) -> bool:
		return (member["player"] as CareerRecords.PlayerRecord).nickname == nickname), "a ready one signs for the club")
	check(not repo.board.academy_places().has(talent), "and leaves the academy")

	section("Trouble")
	var orgs := repo.organisations()
	var poor := orgs[orgs.size() - 1]["organisation"] as CareerRecords.OrganisationRecord
	repo.add_organisation_money(poor.id, -repo.organisation_balance(poor.id) - 50000, 300, "expense", "Test")
	for month: int in 14:
		ClubBoard.help(repo, 301 + month * 30, rng)
		if repo.organisation_balance(poor.id) >= 0:
			break
	check(repo.organisation_balance(poor.id) >= 0 and int(repo.board.plan(poor.id)["debt_months"]) == 0, "in time an owner or a buyer steps in")

	section("Clubs come and go")
	var count := repo.organisation_count()
	var sizes := _tiers(repo)
	var closing := orgs.filter(func(entry: Dictionary) -> bool: return (entry["organisation"] as CareerRecords.OrganisationRecord).tier == 3)[0]["organisation"] as CareerRecords.OrganisationRecord
	var player_id := (repo.roster(closing.id)[0]["player"] as CareerRecords.PlayerRecord).id
	check(ClubLife.close(repo, closing, 320) and repo.active_contract(player_id) == null and not repo.get_organisation(closing.id).active
		and repo.world.staff_at(closing.id).is_empty() and repo.board.sponsors(closing.id).is_empty(), "a club that closes lets everyone go")
	check(ClubLife.fill_gap(repo, 3, closing.name, 320), "the tier's gap is filled from below")
	var fresh := ClubLife.found(repo, 320, rng)
	check(not fresh.is_empty() and repo.organisation_count() == count and _tiers(repo) == sizes, "a new club keeps the world its size")
	check(repo.roster(fresh).size() == 5 and not repo.world.club(fresh).is_empty() and repo.organisation_balance(fresh) > 0, "with a team, a home and some money")

	section("When an owner has had enough")
	var hopes := {"target": 14, "debt_months": 0}
	check(ClubLife.weariness(hopes, {"patience": 8}, 14) == 0.0 and ClubLife.weariness(hopes, {"patience": 1}, 5) == 0.0,
		"an owner who got what they asked for never gives up")
	check(ClubLife.weariness(hopes, {"patience": 8}, 24) > ClubLife.weariness(hopes, {"patience": 8}, 18)
		and ClubLife.weariness(hopes, {"patience": 4}, 20) > ClubLife.weariness(hopes, {"patience": 18}, 20), "let-downs count, sooner for the impatient")
	check(ClubLife.weariness({"target": 14, "debt_months": 2}, {"patience": 8}, 14) > 0.0, "and so do debts")
	var sold := repo.get_organisation(fresh)
	var held := repo.organisation_balance(fresh)
	var seller := str(repo.world.club(fresh)["owner_name"])
	check(ClubBoard.take_over(repo, sold, 0, 321, rng) and repo.organisation_balance(fresh) == held
		and str(repo.world.club(fresh)["owner_name"]) != seller and repo.get_organisation(fresh).active, "a club out of debt can be sold and lives on")

	section("On the club's page")
	app.call("go_to", &"career_hub")
	await wait_frames(4)
	var hub := tree.current_scene
	for page: Array in [["finances", "The owner's plan"], ["club", "Academy"]]:
		hub.call("navigate", &"team", {"org_id": first.id, "tab": page[0]})
		await wait_frames(2)
		check(_shows(hub, str(page[1])), "the %s tab shows it" % page[0])


func _tiers(repo: CareerRepository) -> Dictionary[int, int]:
	var sizes: Dictionary[int, int] = {}
	for entry: Dictionary in repo.organisations():
		var tier := (entry["organisation"] as CareerRecords.OrganisationRecord).tier
		sizes[tier] = sizes.get(tier, 0) + 1
	return sizes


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
