extends TestSuite
## National teams and the Nations Cup: selection, coaches, a whole year of it, and a human playing for or coaching their country.

const TEST_ROOT: String = "user://tests/nations"
const PLAYER: Dictionary = {"first_name": "Alex", "last_name": "Reed", "nickname": "Reedy", "nation_id": "gb",
	"preferred_role": &"rifler", "difficulty": &"standard", "age": 24}
const MANAGER: Dictionary = {"career": "manager", "first_name": "Robin", "last_name": "Marsh", "nation_id": "gb", "background": "coach", "age": 38}

var repo: CareerRepository
var _dice := RandomNumberGenerator.new()


func suite_name() -> String:
	return "National teams and the Nations Cup"


func run() -> void:
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	_dice.seed = 44
	_test_rules()
	for profile: Dictionary in [PLAYER, MANAGER]:
		var problem: String = app.call("new_career", "Country", profile)
		check(problem.is_empty(), "a career starts (%s)" % problem)
		if not problem.is_empty():
			continue
		var session := app.get("career") as CareerSession
		repo = session.repo
		if session.is_manager():
			await _test_coach(app, session)
		else:
			await _test_player(app, session)
		app.call("close_career")
	app.set("career_saves", original)
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _pro(id: String, rating: float, role: String = "rifler", form: float = 1.0) -> Dictionary:
	return {"player_id": id, "rating": rating, "role": role, "form": form, "form_maps": 20, "reputation": 50}


func _test_rules() -> void:
	section("Selection and draw")
	var people: Array = []
	for index: int in 8:
		people.append(_pro("p%d" % index, 80.0 - index))
	people.append(_pro("leader", 70.0, "igl"))
	people.append(_pro("sniper", 40.0, "sniper"))
	var squad := NationTeams.choose(people)
	var five := squad.filter(func(member: Dictionary) -> bool: return bool(member["starter"])).map(func(member: Dictionary) -> String: return str(member["player_id"]))
	check(squad.size() == NationTeams.SQUAD and five.size() == NationTeams.FIVE, "seven go and five start")
	check(five.has("leader") and not five.has("sniper"), "a leader is worth a few points, a weak sniper is not")
	check(NationTeams.worth(_pro("a", 70.0, "rifler", 1.3)) > NationTeams.worth(_pro("a", 70.0, "rifler", 0.8)), "form counts")
	check(NationTeams.worth(_pro("a", 70.0), true) < NationTeams.worth(_pro("a", 70.0)), "and so does having said no")
	check(NationsCup.field_size(31) == 16 and NationsCup.field_size(9) == 8 and NationsCup.field_size(3) == 0, "the field fits the nations there are")
	var groups: Array[int] = []
	for index: int in 8:
		groups.append(NationsCup.snake(index, 4))
	check(str(groups) == "[0, 1, 2, 3, 3, 2, 1, 0]", "groups are balanced")
	for size: int in NationsCup.ROUND_ROBIN:
		var met: Dictionary[String, bool] = {}
		for matchday: Array in NationsCup.ROUND_ROBIN[size]:
			var today: Array = []
			for pair: Array in matchday:
				today.append_array(pair)
				met["%d%d" % [mini(int(pair[0]), int(pair[1])), maxi(int(pair[0]), int(pair[1]))]] = true
			check(today.size() == today.reduce(func(seen: Dictionary, team: int) -> Dictionary: return seen.merged({team: true}), {}).size(), "nobody plays twice on a day (%d teams)" % size)
		@warning_ignore("integer_division")
		check(met.size() == size * (size - 1) / 2, "everybody meets once (%d teams)" % size)
	for nation: String in CareerCatalog.NATIONS:
		check(NationTeams.COLOURS.has(nation), "%s has a colour" % nation)


## One day of the Cup alone: the morning, then the matches nobody plays by hand.
func _day(day: int, book: bool = false) -> bool:
	repo.set_now(Vector2i(day, 8 * 60))
	if not NationsCup.daily(repo, day, _dice) or (book and not NationsCup.book(repo, day)):
		return false
	repo.set_now(Vector2i(day, 23 * 60))
	for phase: Dictionary in NationsCup.phases(repo, day):
		if not (phase["work"] as Callable).call(repo, day, _dice):
			return false
	return true


func _days(from: int, to: int, book: bool = false) -> bool:
	for day: int in range(from, to + 1):
		if not _day(day, book):
			return false
	return true


func _headlines(text: String, human: String) -> int:
	return int(repo.db.scalar("SELECT COUNT(*) FROM world_news WHERE COALESCE(human_id, '') = ? AND headline LIKE ?;", [human, "%" + text + "%"], 0))


func _test_player(app: Node, session: CareerSession) -> void:
	section("A player is called up")
	var me := session.human_player_id
	check(not repo.nations.professionals(0).get("gb", []).any(func(player: Dictionary) -> bool: return str(player["player_id"]) == me), "without a club nobody calls")
	var club := repo.organisations()[0]
	var contract := CareerRecords.ContractRecord.new()
	contract.id = Ids.generate("con")
	contract.player_id = me
	contract.organisation_id = str((club["organisation"] as CareerRecords.OrganisationRecord).id)
	contract.role = &"rifler"
	contract.start_day = 0
	contract.end_day = 900
	check(repo.sign_contract(contract), "they sign for a club")
	var best: Dictionary = {}
	for row: Dictionary in repo.db.rows("SELECT DISTINCT ability FROM player_perceived;"):
		best[str(row["ability"])] = 97
	repo.set_perceived(me, best, 90, 0)
	repo.set_reputation(me, 80, 0)
	check(_day(NationsCup.COACHES), "coaches are found")
	var teams := repo.nations.teams()
	check(teams.size() >= 16 and teams.filter(func(team: Dictionary) -> bool: return team["coach_id"] != null).size() > 5, "nations have teams and coaches (%d)" % teams.size())
	# Weak on paper, so that they have to qualify; strong on the server.
	repo.nations.set_points("gb", 1.0)
	check(_day(NationsCup.QUALIFYING_SQUADS), "squads are named")
	var call := NationsCup.waiting(repo, me)
	check(str(call.get("nation_id", "")) == "gb" and str(call.get("event", "")) == NationsCup.QUALIFYING and _headlines("call you up", me) == 1, "the human is asked")
	await _open(app, [[&"home", {}], [&"inbox", {}]])
	check(str(await session.act(&"answer_country", [true])).is_empty() and NationsCup.waiting(repo, me).is_empty(), "and says yes")
	check(not str(await session.act(&"answer_country", [true])).is_empty(), "once")
	var first := NationsCup.QUALIFYING_DAYS[0]
	check(_days(NationsCup.QUALIFYING_SQUADS + 1, first, true), "qualifying begins")
	var mine := repo.db.rows("SELECT * FROM nation_map WHERE human_id = ?;", [me])
	check(mine.size() <= 1, "one map is booked at a time")
	section("Playing it")
	var played := 0
	for day: int in range(first, NationsCup.QUALIFYING_DAYS[-1] + 2):
		if day > first and not _day(day, true):
			check(false, "day %d passes" % day)
		for guard: int in 5:
			var open := repo.db.rows("SELECT match_key FROM nation_map WHERE human_id = ? AND home_rounds IS NULL;", [me])
			if open.is_empty():
				break
			var fixture := repo.fixture_by_id(str(open[0]["match_key"]))
			if played == 0:
				check(fixture.setup.home_team_id == "nat_gb" and fixture.setup.home_team_name == CareerCatalog.nation_name("gb"), "they play for their country")
				check(fixture.setup.home_lineup.any(func(member: Dictionary) -> bool: return str(member["player_id"]) == me) and fixture.setup.away_lineup.size() == 5, "with four others against five")
				check(CareerKits.colour_of(repo, "nat_gb") == NationTeams.COLOURS["gb"], "in their colours")
			played += 1
			check(not CareerMatchSimulator.simulate_pending(repo, me, _dice, false).is_empty(), "the series is played")
	check(played >= 1 and int(repo.nations.record_of(me).get("caps", 0)) >= 1, "it counts as matches for their country (%d)" % played)
	check(int(Achievements.facts(repo, me, false)["caps"]) >= 1, "and for the achievement")
	check(int(repo.db.scalar("SELECT COUNT(*) FROM club_map_line WHERE organisation_id LIKE 'nat_%' OR organisation_id LIKE 'mix_%';", [], 0)) == 0, "but not for a club")
	var lines := OwnStatistics.matches(repo, me)
	check(lines.any(func(line: Dictionary) -> bool: return OwnStatistics.kind_of(line) == OwnStatistics.COUNTRY), "their statistics know it")
	var qualifying := repo.nations.series_of(1, NationsCup.QUALIFYING)
	check(qualifying.size() > 8 and qualifying.all(func(one: Dictionary) -> bool: return one["home_maps"] != null), "qualifying is complete (%d)" % qualifying.size())
	var there := repo.nations.entries(1).filter(func(entry: Dictionary) -> bool: return str(entry["result"]).is_empty()).size()
	check(there == NationsCup.field_size(teams.size()), "the finals are full (%d)" % there)
	section("Saying no")
	check(repo.nations.call_up(1, NationsCup.FINALS, "gb", me, true, "called"), "asked again")
	for player: Dictionary in NationTeams.choose(repo.nations.professionals(0)["gb"], {}, 5):
		if str(player["player_id"]) != me:
			repo.nations.call_up(1, NationsCup.FINALS, "gb", str(player["player_id"]), true, "in")
	check(str(await session.act(&"answer_country", [false])).is_empty(), "they stay at home")
	var squad := repo.nations.squad(1, NationsCup.FINALS, "gb")
	check(not squad.any(func(member: Dictionary) -> bool: return str(member["player_id"]) == me) and squad.filter(func(member: Dictionary) -> bool: return int(member["starter"]) == 1).size() == 5, "somebody else plays")
	check(repo.nations.refused_since(1).has(me), "it is remembered")
	var ahead := CareerCalendarPage.season_ahead(repo, repo.current_day(), "")
	check(ahead.size() == CareerCalendarPage.DATES_SHOWN and int(ahead[0]["day"]) >= repo.current_day() and int(ahead[0]["day"]) <= int(ahead[-1]["day"]), "the calendar shows what comes next")
	await _open(app, [[&"calendar", {}], [&"nations", {}], [&"nations", {"nation": "gb"}], [&"player", {"player_id": me}], [&"statistics", {}]])


func _test_coach(app: Node, session: CareerSession) -> void:
	section("A manager is asked to coach")
	var me := session.human_manager_id
	repo.db.execute("UPDATE staff SET reputation = 99 WHERE id = ?;", [me])
	check(_day(NationsCup.COACHES), "coaches are found")
	check(str(repo.nations.asking(me).get("nation_id", "")) == "gb" and _headlines("want you as their national coach", me) == 1, "their nation asks them")
	await _open(app, [[&"home", {}], [&"inbox", {}]])
	check(str(await session.act(&"answer_nation", [true])).is_empty() and repo.nations.coached_by(me) == "gb", "they take it")
	section("A whole Cup")
	repo.nations.set_points("gb", 5000.0)
	check(_days(NationsCup.QUALIFYING_SQUADS, NationsCup.QUALIFYING_DAYS[-1] + 1), "qualifying is played")
	check(_day(NationsCup.FINALS_SQUADS), "the finals are drawn")
	var open := NationsCup.open_squad(repo, "gb")
	var squad := repo.nations.squad(1, NationsCup.FINALS, "gb")
	check(str(open.get("event", "")) == NationsCup.FINALS and squad.size() >= 5, "the coach can still change the squad")
	var others: Array = repo.nations.professionals(0)["gb"].filter(func(player: Dictionary) -> bool:
		return not squad.any(func(member: Dictionary) -> bool: return str(member["player_id"]) == str(player["player_id"])))
	if not others.is_empty():
		check(str(await session.act(&"nation_swap", [str(squad[0]["player_id"]), str(others[0]["player_id"])])).is_empty(), "somebody else goes")
		check(not str(await session.act(&"nation_swap", [str(squad[0]["player_id"]), str(others[0]["player_id"])])).is_empty(), "not twice")
	squad = repo.nations.squad(1, NationsCup.FINALS, "gb")
	if squad.size() > 5:
		check(str(await session.act(&"nation_start", [str(squad[0]["player_id"]), str(squad[-1]["player_id"])])).is_empty(), "somebody from the bench starts")
		check(NationTeams.lineup(repo, 1, NationsCup.FINALS, "gb", NationsCup.GROUP_DAYS[0]).any(func(member: Dictionary) -> bool: return str(member["player_id"]) == str(squad[-1]["player_id"])), "and is in the five")
	await _open(app, [[&"nations", {"nation": "gb"}]])
	var before := repo.nations.teams().reduce(func(total: float, team: Dictionary) -> float: return total + float(team["points"]), 0.0) as float
	check(_days(NationsCup.GROUP_DAYS[0], NationsCup.KNOCKOUT_DAYS[NationsCup.FINAL] + 1), "the finals are played")
	for expected: Array in [[NationsCup.GROUP, 24], [NationsCup.QUARTER, 4], [NationsCup.SEMI, 2], [NationsCup.FINAL, 1]]:
		check(repo.nations.series_of(1, str(expected[0])).size() == int(expected[1]), "%s: %d series" % expected)
	var cups := repo.nations.cups()
	check(cups.size() == 1 and cups[0]["mvp_id"] != null and _headlines("win the Nations Cup", "") == 1, "there is a champion and a best player")
	var results := repo.nations.entries(1).map(func(entry: Dictionary) -> String: return str(entry["result"]))
	check(results.count("winner") == 1 and results.count("runner_up") == 1 and results.count(NationsCup.SEMI) == 2 and results.count(NationsCup.QUARTER) == 4 and results.count(NationsCup.GROUP) == 8 and not results.has(""), "everybody knows how far they came")
	var after := repo.nations.teams().reduce(func(total: float, team: Dictionary) -> float: return total + float(team["points"]), 0.0) as float
	check(absf(before - after) < 0.01, "points only change hands")
	check(repo.nations.leaders(1, NationsCup.FINALS, 3, 200).size() == 80, "every starter is in the statistics")
	check(int(Achievements.facts(repo, me, true)["coaches_nation"]) == 1, "the coach has their achievement")
	check(_headlines("Nations Cup, group", me) == 3, "the coach reads how their matches went")
	await _open(app, [[&"nations", {}], [&"nations", {"tab": "teams"}], [&"nations", {"tab": "history"}], [&"nations", {"nation": "gb"}],
		[&"match_view", {"key": "N%d:1" % int(repo.nations.series_of(1, NationsCup.FINAL)[0]["id"])}], [&"player", {"player_id": str(cups[0]["mvp_id"])}]])
	check(str(await session.act(&"leave_nation", [])).is_empty() and repo.nations.coached_by(me).is_empty() and repo.nations.team("gb")["coach_id"] != null, "they step down and somebody follows")
	check(_days(364, 366), "a new year begins")


func _open(app: Node, pages: Array[Array]) -> void:
	app.call("open_career_hub")
	await wait_frames(4)
	var hub := tree.get_first_node_in_group(&"career_hub")
	for page: Array in pages:
		hub.call("navigate", page[0], page[1])
		await wait_frames(3)
		check(hub.get("current_page") is CareerPage, "%s opens %s" % [page[0], page[1]])


func _clean(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for folder: String in dir.get_directories():
		_clean(path.path_join(folder))
	DirAccess.remove_absolute(path)
