extends TestSuite
## A human professional away from the server: evenings with teammates, what teammates bring to them, fans and personal sponsors.

const TEST_ROOT: String = "user://tests/own_life"
const PROFILE: Dictionary = {"first_name": "Alex", "last_name": "Reed", "nickname": "Reedy", "nation_id": "gb",
	"preferred_role": &"rifler", "difficulty": &"standard", "age": 24}
const CALM: Dictionary = {"sociability": 10, "professionalism": 10, "ego": 10, "temperament": 10, "loyalty": 10}

var repo: CareerRepository
var me: String
var club: String
var mates: Array[String] = []
var _dice := RandomNumberGenerator.new()


func suite_name() -> String:
	return "Teammates, fans and personal sponsors"


func run() -> void:
	var app := tree.root.get_node("App")
	var original := app.get("career_saves") as CareerSaves
	app.set("career_saves", CareerSaves.new(TEST_ROOT))
	_dice.seed = 21
	_test_rules()
	var problem: String = app.call("new_career", "Life", PROFILE)
	check(problem.is_empty(), "a career starts (%s)" % problem)
	if problem.is_empty():
		var session := app.get("career") as CareerSession
		repo = session.repo
		me = session.human_player_id
		_test_alone()
		_join()
		_test_evening()
		_test_moments()
		_test_answers()
		_test_waiting_too_long()
		_test_fans()
		_test_deals()
		_test_record()
		await _test_pages(app)
	app.call("close_career")
	app.set("career_saves", original)
	app.call("go_to", &"main_menu")
	await wait_frames(3)
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _like(changes: Dictionary) -> Dictionary:
	return CALM.merged(changes, true)


func _test_rules() -> void:
	section("Who enjoys what")
	var quiet := {"bond": 0, "happiness": 0, "match_tomorrow": false, "lately": 0}
	var before := quiet.merged({"match_tomorrow": true}, true)
	check(OwnEvenings.felt(OwnEvenings.OUT, _like({"sociability": 18}), quiet, 0.0) > OwnEvenings.felt(OwnEvenings.OUT, _like({"sociability": 4}), quiet, 0.0), "sociable people like going out")
	check(OwnEvenings.felt(OwnEvenings.OUT, _like({"professionalism": 18}), before, 0.0) < 0, "a professional does not the night before a match")
	check(OwnEvenings.felt(OwnEvenings.GYM, _like({"professionalism": 18}), quiet, 0.0) > OwnEvenings.felt(OwnEvenings.GYM, _like({"professionalism": 4}), quiet, 0.0)
		and OwnEvenings.felt(OwnEvenings.GYM, _like({}), before, 0.0) < OwnEvenings.felt(OwnEvenings.GYM, _like({}), quiet, 0.0), "the gym is for those who look after themselves, and not for the night before a match")
	check(OwnEvenings.felt(OwnEvenings.PRACTISE, _like({"professionalism": 18}), quiet, 0.0) > OwnEvenings.felt(OwnEvenings.PRACTISE, _like({"professionalism": 3}), quiet, 0.0), "but likes to practise")
	check(OwnEvenings.felt(OwnEvenings.OUT, _like({"sociability": 18}), quiet.merged({"lately": 3}, true), 0.0) < OwnEvenings.felt(OwnEvenings.OUT, _like({"sociability": 18}), quiet, 0.0), "the same again is worth less")
	check(OwnEvenings.felt(OwnEvenings.LISTEN, CALM, quiet.merged({"happiness": -40}, true), 0.0) > OwnEvenings.felt(OwnEvenings.LISTEN, CALM, quiet, 0.0), "someone unhappy is glad to be asked")
	check(OwnEvenings.felt(OwnEvenings.MAKE_UP, _like({"temperament": 18}), quiet, 0.0) > OwnEvenings.felt(OwnEvenings.MAKE_UP, _like({"temperament": 2, "ego": 19}), quiet, 0.0), "calm people make up sooner")
	check(DressingRoom.stay_chance(_like({"loyalty": 18}), 60) > DressingRoom.stay_chance(_like({"loyalty": 4}), 0), "loyal friends are easier to keep")
	check(DressingRoom.peace_chance(CALM, CALM, 80.0) > DressingRoom.peace_chance(CALM, CALM, -40.0), "people listen to someone they like")
	section("Fans and money")
	check(OwnFame.following(70, 50000) > OwnFame.following(20, 500), "a name and a big club bring fans")
	var good := OwnFame.changes(5000, 5000, {"maps": 5, "rating": 1.3}, 0, 0)
	var bad := OwnFame.changes(5000, 5000, {"maps": 5, "rating": 0.7}, 0, 0)
	check(good["how you played"] > 0 and bad["how you played"] < 0, "good maps bring them and bad ones lose them")
	check(int(OwnFame.audience(5000, 1.0, 0, 0.5)["viewers"]) > int(OwnFame.audience(5000, 1.0, 4, 0.5)["viewers"]) and int(OwnFame.audience(5000, 1.3, 0, 0.5)["viewers"]) > int(OwnFame.audience(5000, 0.8, 0, 0.5)["viewers"]),
		"people watch who plays well, and not every night")
	check(OwnFame.worth(100000) > OwnFame.worth(2000) and OwnFame.grouped(1234567) == "1,234,567" and OwnFame.grouped(-1200) == "-1,200", "sponsors pay for reach")


func _test_alone() -> void:
	section("Without a team")
	check(DressingRoom.candidates(repo, me, 0).is_empty(), "nobody brings anything")
	check(OwnEvenings.problem(repo, me, OwnEvenings.STREAM).is_empty(), "but anyone can stream")
	check(not OwnEvenings.problem(repo, me, OwnEvenings.OUT, str(repo.organisations().size())).is_empty(), "and nobody goes out with a stranger")


func _join() -> void:
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if org.tier == 3 and repo.roster(org.id).size() >= 5:
			club = org.id
			break
	var contract := CareerRecords.ContractRecord.new()
	contract.id = Ids.seeded("con", _dice)
	contract.player_id = me
	contract.organisation_id = club
	contract.role = &"rifler"
	contract.is_substitute = true
	contract.monthly_salary = 1000
	contract.end_day = 700
	check(repo.sign_contract(contract), "a club signs the player")
	for entry: Dictionary in repo.roster(club):
		var mate := entry["player"] as CareerRecords.PlayerRecord
		if not mate.is_human:
			mates.append(mate.id)
	check(mates.all(func(id: String) -> bool: return not repo.person(id).is_empty()), "the teammates are people")


func _test_evening() -> void:
	section("An evening")
	repo.db.execute("UPDATE person SET sociability = 18, professionalism = 8, happiness = -20 WHERE player_id = ?;", [mates[0]])
	repo.set_relationship(me, mates[0], 0, 0)
	check(OwnEvenings.problem(repo, me, OwnEvenings.MAKE_UP, mates[0]).contains("nothing between you"), "there is nothing to clear up")
	check(OwnEvenings.spend(repo, me, OwnEvenings.LISTEN, mates[0], _dice).is_empty(), "the player asks a teammate how they are")
	check(repo.relationship(me, mates[0]) > 0 and int(repo.person(mates[0])["happiness"]) > -20, "it brings them closer, and helps")
	check(not str(repo.social.evening(me, 0)["text"]).is_empty() and OwnEvenings.spend(repo, me, OwnEvenings.STREAM).contains("already have plans"), "there is one evening a day")
	repo.set_current_day(1)
	check(str(PlayerActions.run(repo, me, &"evening", [OwnEvenings.PRACTISE, mates[1]])).is_empty(), "the hub's action does the same")
	repo.set_current_day(2)
	repo.set_relationship(me, mates[2], -50, 2)
	repo.db.execute("UPDATE person SET temperament = 18, ego = 5 WHERE player_id = ?;", [mates[2]])
	check(OwnEvenings.spend(repo, me, OwnEvenings.MAKE_UP, mates[2], _dice).is_empty() and repo.relationship(me, mates[2]) > -50, "a calm teammate meets the player half way")
	check(OwnEvenings.tip({}, {}).length() > 10 and OwnEvenings.tip({}, {"goal": "form"}).length() > 10, "an older hand always has something to say")


func _test_moments() -> void:
	section("What teammates bring")
	repo.db.execute("UPDATE person SET wants_move = 0;")
	repo.set_relationship(mates[0], mates[1], -60, 2)
	var kinds := _kinds(2)
	check(kinds.has(DressingRoom.ROW), "two who cannot stand each other")
	repo.set_person_mood(mates[3], -30, true, "wants to win things", 2)
	check(_kinds(2).has(DressingRoom.LEAVING), "someone who wants to leave")
	check(DressingRoom.waiting(repo, me).is_empty(), "nothing waits before it comes up")
	var came := false
	for day: int in range(3, 40):
		repo.set_current_day(day)
		if not DressingRoom.daily(repo, day, _dice):
			break
		if not repo.social.open_moment(me).is_empty():
			came = true
			break
	check(came and str(DressingRoom.waiting(repo, me)["question"]).contains(str(DressingRoom.waiting(repo, me)["mate_name"])), "one of them comes to the player")
	check(repo.news(1)[0]["headline"].contains("wants a word"), "and it stops the clock")


func _kinds(day: int) -> Array:
	return DressingRoom.candidates(repo, me, day).map(func(found: Dictionary) -> String: return str(found["kind"]))


## Every kind with every answer: something sensible is told and the moment is over.
func _test_answers() -> void:
	section("Answers")
	var day := repo.current_day()
	repo.db.execute("DELETE FROM own_moment;")
	for kind: String in DressingRoom.MOMENTS:
		for choice: String in DressingRoom.MOMENTS[kind]["answers"]:
			repo.social.add_moment(me, day, day + 4, kind, mates[0], mates[1] if kind == DressingRoom.ROW else "", club)
			var moment := DressingRoom.waiting(repo, me)
			var problem := DressingRoom.answer(repo, me, int(moment.get("id", 0)), choice, _dice)
			var past := repo.social.past_moments(me, 1)
			check(problem.is_empty() and not past.is_empty() and str(past[0]["choice"]) == choice and not str(past[0]["text"]).contains("%"), "%s: %s" % [kind, choice])
	check(not DressingRoom.answer(repo, me, 999999, "go").is_empty(), "nobody asked: no answer")
	repo.set_relationship(me, mates[0], 0, day)
	repo.set_relationship(me, mates[1], 0, day)
	repo.social.add_moment(me, day, day + 4, DressingRoom.ROW, mates[0], mates[1], club)
	check(not DressingRoom.answer(repo, me, int(DressingRoom.waiting(repo, me)["id"]), "teach").is_empty(), "an answer has to fit the question")
	check(str(PlayerActions.run(repo, me, &"answer_teammate", [int(DressingRoom.waiting(repo, me)["id"]), "side_mate"])).is_empty()
		and repo.relationship(me, mates[0]) > 0 and repo.relationship(me, mates[1]) < 0, "taking sides wins one and loses the other")


func _test_waiting_too_long() -> void:
	section("No answer")
	var day := repo.current_day()
	repo.set_relationship(me, mates[0], 10, day)
	repo.social.add_moment(me, day, day + 4, DressingRoom.HELP, mates[0], "", club)
	repo.set_current_day(day + 5)
	check(DressingRoom.waiting(repo, me).is_empty() and DressingRoom.daily(repo, day + 5, _dice) and repo.relationship(me, mates[0]) < 10, "is noticed")
	check(repo.social.open_moment(me).is_empty(), "and it is over")


func _test_fans() -> void:
	section("Fans")
	repo.set_reputation(me, 45, repo.current_day())
	var day := repo.current_day()
	while GameDate.weekday(day) != 0:
		day += 1
	repo.set_current_day(day)
	repo.social.set_fans(me, day - 7, 100, "")
	check(OwnFame.daily(repo, day, _dice) and OwnFame.count(repo, me) > 100, "a player with a name is found by people")
	var before := OwnFame.count(repo, me)
	check(OwnEvenings.spend(repo, me, OwnEvenings.STREAM, "", _dice).is_empty() and OwnFame.count(repo, me) > before, "a stream brings more")


func _test_deals() -> void:
	section("Personal sponsors")
	var first := repo.current_day() + 1
	while GameDate.month_and_day(first).y != 1:
		first += 1
	repo.set_current_day(first)
	repo.social.set_fans(me, first, 40000, "")
	for attempt: int in 20:
		if not repo.social.deals(me, "offered").is_empty():
			break
		OwnFame._offer(repo, me, first, _dice)
	var offered := repo.social.deals(me, "offered")
	check(offered.size() == 1 and int(offered[0]["monthly"]) > 0, "a company turns up")
	if offered.is_empty():
		return
	var id := str(offered[0]["id"])
	check(not OwnFame.sign_deal(repo, "nobody", id).is_empty() and str(PlayerActions.run(repo, me, &"sign_sponsor", [id])).is_empty(), "only the player can sign")
	repo.db.execute("UPDATE own_deal SET demand = 'streams', target = 2, end_day = ? WHERE id = ?;", [first + 300, id])
	var balance := repo.player_balance(me)
	var day := _next_first(first)
	repo.social.add_evening(me, day - 5, OwnEvenings.STREAM, "", 1, "x")
	repo.social.add_evening(me, day - 4, OwnEvenings.STREAM, "", 1, "x")
	repo.set_current_day(day)
	check(OwnFame._settle(repo, me, day, _dice) and repo.player_balance(me) - balance == int(offered[0]["monthly"]) and int(repo.social.deal(id)["strikes"]) == 0, "who keeps the bargain is paid in full")
	balance = repo.player_balance(me)
	day = _next_first(day)
	repo.set_current_day(day)
	check(OwnFame._settle(repo, me, day, _dice) and repo.player_balance(me) - balance < int(offered[0]["monthly"]) and int(repo.social.deal(id)["strikes"]) == 1, "who does not gets half")
	day = _next_first(day)
	repo.set_current_day(day)
	check(OwnFame._settle(repo, me, day, _dice) and str(repo.social.deal(id)["status"]) == "ended", "and loses the sponsor the second time")
	repo.social.add_deal({"id": "dea_x", "player_id": me, "name": "Quiet Chairs", "monthly": 200, "demand": "fans", "target": 100.0, "made_day": day, "end_day": day + 100})
	check(str(PlayerActions.run(repo, me, &"refuse_sponsor", ["dea_x"])).is_empty() and not OwnFame.sign_deal(repo, me, "dea_x").is_empty(), "a refused offer is gone")


func _next_first(day: int) -> int:
	var next := day + 1
	while GameDate.month_and_day(next).y != 1:
		next += 1
	return next


## Simulated maps count too, and slices keep apart what they should.
func _test_record() -> void:
	section("The record")
	var day := repo.current_day()
	for index: int in 3:
		var line := {"rounds": 20, "kills": 10 + index, "deaths": 10, "assists": 2, "damage": 1500, "kast_rounds": 14, "opening_kills": 1, "clutch_wins": 0, "rating": 0.9 + index * 0.2}
		check(repo.insert_sim_line(day - index * 40, -1, "", 1, me, club, line, index > 0, MapTemplates.SANDBOX_ARENA_ID), "a map is recorded")
	var ever := OwnStatistics.matches(repo, me)
	check(ever.size() == 3 and OwnStatistics.wins(ever) == 2 and is_equal_approx(OwnStatistics.rating(ever), 1.1), "every map is in it")
	check(OwnStatistics.matches(repo, me, OwnStatistics.ALL, OwnStatistics.MONTH).size() == 1 and OwnStatistics.matches(repo, me, OwnStatistics.MATCHMAKING).is_empty()
		and OwnStatistics.matches(repo, me, OwnStatistics.CLUB).size() == 3, "by period and by kind of match")
	check(int(OwnStatistics.total(ever)["kills"]) == 33 and int(OwnStatistics.bests(ever)["streak"]) == 2 and OwnStatistics.played(ever).is_empty(), "added up, with the best of them")


func _test_pages(app: Node) -> void:
	section("In the hub")
	app.call("open_career_hub")
	await wait_frames(4)
	var hub := tree.get_first_node_in_group(&"career_hub")
	var day := repo.current_day()
	repo.social.add_moment(me, day, day + 4, DressingRoom.HELP, mates[0], "", club)
	repo.social.add_deal({"id": "dea_y", "player_id": me, "name": "Loud Drinks", "monthly": 300, "demand": "streams", "target": 3.0, "made_day": day, "end_day": day + 100})
	var needs := CareerInboxPage.actions(app.get("career") as CareerSession).map(func(item: Dictionary) -> StringName: return item["route"])
	check(needs.has(&"teammates") and needs.has(&"fame"), "both are in the inbox")
	hub.call("navigate", &"teammates")
	await wait_frames(3)
	var page := hub.get("current_page") as CareerTeammatesPage
	check(page != null and page.evening_buttons.size() == OwnEvenings.NAMES.size(), "the teammates page offers the evening")
	if page != null:
		page.evening_buttons[OwnEvenings.STREAM].pressed.emit()
		await wait_frames(3)
	check(not repo.social.evening(me, day).is_empty(), "and it is spent there")
	hub.call("navigate", &"statistics", {"period": OwnStatistics.MONTH})
	await wait_frames(3)
	var record := hub.get("current_page") as CareerStatisticsPage
	check(record != null and str(record.period_option.get_selected_metadata()) == OwnStatistics.MONTH, "statistics open on a chosen period")
	hub.call("navigate", &"fame")
	await wait_frames(3)
	var fame := hub.get("current_page") as CareerFamePage
	check(fame != null and fame.deal_buttons.size() == 2, "the sponsor waits on Fans & Sponsors")


func _clean(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for folder: String in dir.get_directories():
		_clean(path.path_join(folder))
	DirAccess.remove_absolute(path)
