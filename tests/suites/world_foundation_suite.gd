extends TestSuite
## The world around the players: clubs, staff, places, earlier careers and the amateur scene. They
## come with a world database, are completed in saves and databases that lack them, and live on.

const TEST_ROOT: String = "user://tests/world_foundation"
const PROFILE: Dictionary = {"first_name": "Tove", "last_name": "Marsh", "nickname": "Lintel",
	"nation_id": "se", "preferred_role": &"support", "difficulty": &"standard", "age": 19}


func suite_name() -> String:
	return "World foundation (clubs, staff, amateurs)"


func run() -> void:
	_clean(ProjectSettings.globalize_path(TEST_ROOT))
	_test_vocabulary()
	_test_amateur_rules()
	_test_staff_rules()
	_test_older_world_file()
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


func _test_vocabulary() -> void:
	section("Vocabulary")
	check(CareerCatalog.NATIONS.keys().all(func(id: String) -> bool: return PlacePools.CITIES.has(id)), "every nation has cities")
	check(PlacePools.VENUE_WORDS.size() >= PlacePools.CITIES.size(), "every venue can have a name of its own")
	var analyst: Dictionary = {}
	for ability: StringName in StaffCatalog.ABILITIES:
		analyst[ability] = 50
	analyst[&"analysis"] = 80
	check(StaffCatalog.best_job(analyst) == &"analyst" and StaffCatalog.known_for(analyst).begins_with("Studying opponents"),
		"people are known for, and suit, what they are good at")
	check(StaffCatalog.salary(1, &"manager", 80.0) > StaffCatalog.salary(1, &"manager", 66.0)
		and StaffCatalog.salary(1, &"manager", 74.0) > StaffCatalog.salary(2, &"manager", 74.0), "better staff and bigger clubs cost more")


func _test_amateur_rules() -> void:
	section("Amateur rules")
	var rng := _rng(4)
	var keen := 0.0
	var casual := 0.0
	var older := 0.0
	for i: int in 300:
		keen += WorldAmateurs.month_of(35.0, 70, 16, 18, rng)
		casual += WorldAmateurs.month_of(35.0, 70, 16, 4, rng)
		older += WorldAmateurs.month_of(35.0, 70, 21, 18, rng)
	check(keen > casual * 1.4 and keen > older, "those who take it seriously learn more, and the young learn faster")
	check(is_zero_approx(WorldAmateurs.month_of(70.0, 70, 16, 18, rng)), "nobody outgrows their ceiling")


func _test_staff_rules() -> void:
	section("Staff rules")
	var rng := _rng(8)
	var leader := {&"leadership": 85, &"game_sense": 85, &"communication": 80}
	var gunner := {&"leadership": 35, &"game_sense": 45, &"communication": 40, &"aim": 95}
	check(WorldStaff.second_career_chance(leader, {"professionalism": 14}) > 0.8 and WorldStaff.second_career_chance(gunner, {"professionalism": 14}) < 0.1,
		"leaders who read the game stay in it; pure aimers do not")
	var free: Array[Dictionary] = []
	var opinions: Dictionary[String, Dictionary] = {}
	for entry: Array in [["a", "manager", 60, 20], ["b", "manager", 75, 25], ["c", "manager", 95, 90], ["d", "analyst", 90, 20]]:
		free.append({"id": entry[0], "job": entry[1], "reputation": entry[3], "nation_id": "gb"})
		opinions[str(entry[0])] = {}
		for ability: StringName in StaffCatalog.ABILITIES:
			opinions[str(entry[0])][ability] = entry[2]
	check(WorldStaff.best_candidate(free, opinions, &"manager", "na", 20, rng) == 1,
		"a club appoints the best manager who would come: not an analyst, nor someone far above it")
	check(WorldStaff.best_candidate(free, opinions, &"scout", "na", 20, rng) == -1, "and leaves a job open rather than fill it with anyone")


## A file from before these records has none of the tables and still makes a complete world.
func _test_older_world_file() -> void:
	section("Older world databases")
	var path := TEST_ROOT + "/older.f2fdb"
	check(WorldGenerator.build(path, 21, "older_test", "Older world", "", {1: 2, 2: 2, 3: 2, 4: 2}, 10).is_empty(), "drafts a small world")
	var world := WorldDatabase.new()
	check(world.open(path).is_empty() and world.foundation_rows("club").size() == 8 and world.validate().is_empty(), "with its clubs and staff, and valid")
	world.close()
	var db := CareerDatabase.new()
	db.open(path, false, false)
	db.execute("PRAGMA foreign_keys = OFF;")
	var names := FoundationStore.NAMES.duplicate()
	names.reverse()
	for table: String in names:
		db.execute("DROP TABLE %s;" % table)
	db.set_user_version(1)
	db.close()
	check(world.open(path).is_empty() and world.foundation_rows("club").is_empty(), "a version 1 file still opens")
	world.close()
	var saves := CareerSaves.new(TEST_ROOT + "/older")
	var session := saves.create_career("Older", PROFILE, path)
	check(session.is_ok() and session.repo.world.count("club") == 8 and session.repo.world.count("staff_contract") == 24
		and session.repo.world.count("amateur") == WorldAmateurs.SIZE, "a career from it drafts what it lacks (%s)" % session.error)
	if not session.is_ok():
		return
	# A save from before: the tables exist after migration, but are empty.
	for table: String in names:
		session.repo.db.execute("DELETE FROM %s;" % table)
	var id := session.save_id
	session.close()
	var reopened := saves.open_career(id)
	check(reopened.is_ok() and reopened.warning.is_empty() and reopened.repo.world.count("club") == 8 and reopened.repo.world.count("staff") > 24,
		"a save without them gets them when it is opened")
	var staff_before := reopened.repo.world.count("staff")
	reopened.close()
	var again := saves.open_career(id)
	check(again.repo.world.count("staff") == staff_before, "once only")
	again.close()


func _test_world(app: Node) -> void:
	section("In a career")
	var problem: String = app.call("new_career", "Foundation tests", PROFILE)
	check(problem.is_empty(), "creates a disposable career (%s)" % problem)
	if not problem.is_empty():
		return
	var session := app.get("career") as CareerSession
	var repo := session.repo
	var world := repo.world
	var orgs := repo.organisations()
	var first := (orgs[0]["organisation"] as CareerRecords.OrganisationRecord)
	var shipped := WorldDatabases.new().open_database(WorldDatabases.default_path())
	var same := shipped.foundation_rows("staff").map(func(row: Dictionary) -> String: return str(row["id"]))
	shipped.close()
	check(world.table_rows("staff").map(func(row: Dictionary) -> String: return str(row["id"])) == same, "the shipped world's staff are in every career")
	var settled := func(entry: Dictionary) -> bool:
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		var club := world.club(org.id)
		return not club.is_empty() and CareerCatalog.nation_region(str(club["nation_id"])) == org.region_id \
			and not world.staff_at(org.id).is_empty()
	check(orgs.all(settled), "every organisation has a home in its region, an owner and staff")
	check(int(repo.db.scalar("SELECT COUNT(*) FROM past_club p JOIN organisation o ON o.id = p.organisation_id WHERE p.start_day < o.founded_day;", [], 0)) == 0,
		"nobody played for a club before it was founded")
	check(int(repo.db.scalar("""SELECT COUNT(*) FROM past_club a JOIN past_club b ON b.person_id = a.person_id AND b.start_day > a.start_day
		WHERE a.end_day > b.start_day;""", [], 0)) == 0, "or for two at once")
	check(int(repo.db.scalar("""SELECT COUNT(*) FROM competition c LEFT JOIN competition_venue v ON v.competition_id = c.id
		WHERE c.at_venue = 1 AND v.venue_id IS NULL;""", [], 0)) == 0, "every event played at a venue has one")

	section("Pages")
	var hub := spawn_scene("res://scenes/career_hub/career_hub.tscn")
	await wait_frames(2)
	hub.call("navigate", &"staff", {})
	await wait_frames(1)
	check((hub.get("current_page") as CareerStaffPage).listed > 50, "staff are listed")
	var manager := world.staff_at(first.id)[0]
	hub.call("navigate", &"staff", {"staff_id": str(manager["id"])})
	await wait_frames(1)
	check((hub.get("current_page") as CareerStaffPage).get_page_title().contains(str(manager["last_name"])), "and each has a page")
	hub.call("navigate", &"team", {"org_id": first.id, "tab": "club"})
	await wait_frames(1)
	check(_shows(hub, str(world.club(first.id)["city_name"])) and _shows(hub, "In development"),
		"a club's page shows its home and staff, and says what does not count yet")
	hub.call("navigate", &"amateurs", {})
	await wait_frames(1)
	check((hub.get("current_page") as CareerAmateursPage).listed == CareerAmateursPage.LIST_LIMIT, "the amateur scene is listed")
	await despawn(hub)

	section("Life goes on")
	var rng := _rng(12)
	check(WorldFinance.ensure(repo, 31), "organisations have money")
	var wages: int = world.staff_wages().get(first.id, 0)
	var expected := repo.organisation_balance(first.id) + WorldFinance.monthly_income(first.tier, repo.organisation_reputation(first.id)) \
		- repo.wage_bill(first.id) - wages
	check(wages > 0 and WorldFinance.monthly(repo, 31) and repo.organisation_balance(first.id) == expected, "staff are paid")
	var level := float(repo.db.scalar("SELECT AVG(level) FROM amateur;", [], 0.0))
	check(WorldAmateurs.monthly(repo, 31, rng) and float(repo.db.scalar("SELECT AVG(level) FROM amateur;", [], 0.0)) > level, "amateurs improve by playing")
	check(world.end_staff_contract(str(manager["contract_id"]), "terminated", 31) and WorldStaff.monthly(repo, 31, rng)
		and world.staff_at(first.id).any(func(p: Dictionary) -> bool: return str(p["current_job"]) == str(manager["current_job"])), "an empty job is filled")
	for contract: Dictionary in world.staff_contracts(str(manager["id"])):
		check(int(contract["end_day"]) >= int(contract["start_day"]), "and the old job stays in the history")

	var star := world.best_amateurs(1, 365 - WorldRookies.MIN_AGE * GameDate.DAYS_PER_YEAR, WorldAmateurs.YOUTH_PROMISE)[0]
	var created: Array[String] = []
	check(WorldRookies.generate(repo, 12, 365, rng, created) and created.size() == 12, "amateurs turn professional")
	var rookie := repo.get_player(created[0])
	check(rookie.nickname == str(star["nickname"]) and rookie.birth_day == int(star["birth_day"])
		and repo.abilities(rookie.id)[CareerCatalog.POTENTIAL] >= int(star["ceiling"]), "the most promising first, as the person they were")
	check(created.all(func(id: String) -> bool: return repo.get_player(id).age(365) >= WorldRookies.MIN_AGE), "nobody turns professional under age")
	check(WorldAmateurs.new_year(repo, 365, rng) and world.count("amateur") == WorldAmateurs.SIZE, "and new teenagers take their place")

	var veteran := str((repo.roster(first.id)[0]["player"] as CareerRecords.PlayerRecord).id)
	var wise: Dictionary = {}
	for ability: StringName in CareerCatalog.ABILITIES:
		wise[ability] = 92
	wise[CareerCatalog.POTENTIAL] = 92
	check(repo.set_abilities(veteran, wise) and repo.retire_player(veteran, 365), "a player retires")
	var retired: Array[Dictionary] = [{"id": veteran, "nickname": "x", "reputation": 80, "age": 33, "org_name": first.name}]
	for attempt: int in 20:
		if world.staff_of_player(veteran).is_empty():
			check_quietly(WorldStaff.new_year(repo, retired, 365, rng))
	var second := world.staff_of_player(veteran)
	check(not second.is_empty() and str(second["last_name"]) == repo.get_player(veteran).last_name, "and starts a second career in the game")
	check(repo.db.foreign_keys_are_valid(), "every record still belongs to something")


## Reports only a failure (for steps repeated many times).
func check_quietly(ok: bool) -> void:
	if not ok:
		check(false, "a repeated step succeeded")


func _shows(node: Node, text: String) -> bool:
	if node is Label and (node as Label).text.contains(text):
		return true
	return node.get_children().any(func(child: Node) -> bool: return _shows(child, text))


func _clean(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for folder: String in DirAccess.get_directories_at(path):
		_clean(path.path_join(folder))
	for file_name: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file_name))
	DirAccess.remove_absolute(path)
