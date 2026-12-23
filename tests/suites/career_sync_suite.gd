class_name CareerSyncSuite
extends TestSuite
## Friends in one career over real ENet loopback: exact copies of the world, a manager of one's own,
## decisions and matches carried out by the career host, days that pass together, and who is kept out.

const PORT: int = 24661
const BIND: String = "127.0.0.1"
const TEST_ROOT: String = "user://tests/career_sync"
const WAIT: float = 15.0
const HOST_PROFILE: Dictionary = {"career": "manager", "first_name": "Robin", "last_name": "Marsh", "nation_id": "gb", "background": "coach", "age": 38}
const ANNA: Dictionary = {"first_name": "Anna", "last_name": "Vale", "nation_id": "gb", "background": "analyst", "age": 33}
const BO: Dictionary = {"first_name": "Bo", "last_name": "Lind", "nation_id": "gb", "background": "business", "age": 41}

var _saves: CareerSaves
var _career: CareerSession
var _host: CareerSyncHost
var _asked: Array[Array] = []
var _left: Array[String] = []


func suite_name() -> String:
	return "Friends in one career (loopback)"


func run() -> void:
	_clean(ProjectSettings.globalize_path(TEST_ROOT))
	DirAccess.make_dir_recursive_absolute(TEST_ROOT)
	_test_pages()
	_saves = CareerSaves.new(TEST_ROOT)
	_career = _saves.create_career("Together", HOST_PROFILE.merged({"organisation_id": ""}))
	check(_career.is_ok(), "a career to share (%s)" % _career.error)
	if not _career.is_ok():
		return
	var clubs := _clubs()
	check(HumanManager.take_charge(_career.repo, _career.human_manager_id, clubs[0], 500, 700, _dice()), "the host has a club")
	_host = CareerSyncHost.new()
	tree.root.add_child(_host)
	check(_host.start(_career, "LETMEIN2", PORT, BIND) == OK, "the career is open")
	await _test_kept_out()
	var anna := await _come_in("anna", ANNA.merged({"organisation_id": clubs[1]}))
	var bo := await _come_in("bo", BO.merged({"organisation_id": clubs[2]}))
	if anna.is_in() and bo.is_in():
		await _test_decisions(anna, bo)
		await _test_days(anna, bo)
		await _test_match(anna)
		await _test_player()
		await _test_coming_back(anna, bo)
	_test_one_world()
	_test_player_at_a_friends_club()
	for client: CareerSyncClient in [anna, bo]:
		client.queue_free()
	_host.queue_free()
	await wait_frames(2)
	_career.close()
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


func _dice() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	return rng


## Clubs with somebody on the bench.
func _clubs() -> Array[String]:
	var found: Array[String] = []
	for entry: Dictionary in _career.repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if org.active and _career.repo.roster(org.id).size() >= 6:
			found.append(org.id)
	found.reverse()
	return found


func _test_pages() -> void:
	section("What changed in a file")
	var before := PackedByteArray()
	before.resize(SavePages.PAGE * 5 + 100)
	for index: int in before.size():
		before[index] = index % 251
	var after := before.duplicate()
	after[SavePages.PAGE * 2 + 7] = 9
	after[after.size() - 1] = 77
	after.resize(SavePages.PAGE * 6 + 3)
	var change := SavePages.changes(before, after)
	check((change["pages"] as PackedInt32Array) == PackedInt32Array([2, 5, 6]), "only what changed is sent")
	check(SavePages.apply(before, change) == after, "and it makes the same file")
	check(SavePages.apply(after, SavePages.changes(after, before)) == before, "a file that got shorter too")
	check(SavePages.apply(PackedByteArray(), SavePages.changes(PackedByteArray(), after)) == after, "and a whole one")
	var broken := change.duplicate()
	broken["raw"] = 12
	check(SavePages.apply(before, broken).is_empty() and SavePages.apply(before, {}).is_empty(), "nonsense is refused")


func _client(name: String) -> CareerSyncClient:
	var client := CareerSyncClient.new()
	client.name = name
	client.identity = CoopIdentity.of_this_game("%s/%s.cfg" % [TEST_ROOT, name])
	client.copies_root = "%s/%s" % [TEST_ROOT, name]
	client.needs_human.connect(func(clubs: Array, problem: String) -> void: _asked.append([clubs, problem]))
	client.left.connect(func(reason: String) -> void: _left.append(reason))
	tree.root.add_child(client)
	return client


func _test_kept_out() -> void:
	section("At the door")
	var stranger := _client("stranger")
	stranger.connect_to_host(BIND, "WRONG", PORT)
	await wait_until(func() -> bool: return not _left.is_empty(), WAIT)
	check(_left.size() == 1 and _left[0].contains("code") and _host.friends_here().is_empty(), "a wrong code keeps people out (%s)" % str(_left))
	stranger.protocol_version = 99
	stranger.connect_to_host(BIND, "LETMEIN2", PORT)
	await wait_until(func() -> bool: return _left.size() == 2, WAIT)
	check(_left.size() == 2 and _left[1].contains("version"), "and so does another version of the game")
	stranger.queue_free()
	var one := CoopIdentity.of_this_game(TEST_ROOT + "/one.cfg")
	check(one.key_for("wld_a") == CoopIdentity.of_this_game(TEST_ROOT + "/one.cfg").key_for("wld_a") and one.key_for("wld_a") != one.key_for("wld_b"),
		"a game is known again in each world, by another key")


func _come_in(name: String, profile: Dictionary) -> CareerSyncClient:
	section("%s comes in" % profile["first_name"])
	_asked.clear()
	var client := _client(name)
	client.connect_to_host(BIND, "letmein2", PORT)
	await wait_until(func() -> bool: return not _asked.is_empty(), WAIT)
	check(_asked.size() == 1 and (_asked[0][0] as Array).size() > 20, "a new friend is asked who they are")
	client.create_human(profile.merged({"organisation_id": _career.club_id()}, true))
	await wait_until(func() -> bool: return _asked.size() == 2, WAIT)
	check(_asked.size() == 2 and str(_asked[1][1]).contains("friend"), "the host's club is taken")
	client.create_human(profile)
	await wait_until(client.is_in, WAIT)
	check(client.is_in() and client.session.is_ok() and client.session.club_id() == str(profile["organisation_id"]), "and starts at the club they chose")
	check(_same(client), "with an exact copy of the world")
	check(client.session.is_manager() and not client.session.repo.set_meta_value("x", "y"), "which cannot be written to")
	return client


func _same(client: CareerSyncClient) -> bool:
	return client.revision == _host.revision and SavePages.fingerprint(client.get("_image") as PackedByteArray) == str(_host.get("_sha"))


func _five(repo: CareerRepository, club: String, substitutes: bool) -> Array[String]:
	var found: Array[String] = []
	for member: Dictionary in repo.roster(club):
		if (member["contract"] as CareerRecords.ContractRecord).is_substitute == substitutes:
			found.append((member["player"] as CareerRecords.PlayerRecord).id)
	return found


func _test_decisions(anna: CareerSyncClient, bo: CareerSyncClient) -> void:
	section("Decisions from afar")
	var club := anna.session.club_id()
	var starter := _five(anna.session.repo, club, false)[0]
	var bench := _five(anna.session.repo, club, true)[0]
	var answer: Variant = await anna.session.act(&"swap", [starter, bench])
	check(str(answer).is_empty() and _five(_career.repo, club, false).has(bench), "a friend changes their five in the host's world (%s)" % answer)
	check(_five(anna.session.repo, club, false).has(bench), "and sees it when the answer comes")
	await wait_until(func() -> bool: return bo.revision == _host.revision, WAIT)
	check(_five(bo.session.repo, club, false).has(bench) and _same(anna) and _same(bo), "and so does everybody")
	answer = await bo.session.act(&"swap", [bench, starter])
	check(not str(answer).is_empty() and _five(_career.repo, club, false).has(bench), "nobody picks another club's team")
	answer = await bo.session.act(&"meet_price", ["dea_nothing"])
	check(str(answer) == HumanActions.NOT_YOURS, "or meddles in others' talks")
	answer = await bo.session.act(&"no_such_thing", [Vector2.ZERO, {}, null])
	check(str(answer) == HumanActions.NOT_YOURS, "and nonsense does nothing")
	var theirs := _five(_career.repo, club, false)[1]
	answer = await bo.session.act(&"bid", [theirs, 1000000])
	check(not str(answer).is_empty(), "friends' clubs do not trade yet (%s)" % answer)
	var talk: Variant = await bo.session.act(&"offer_terms", ["dea_nothing", 1, 1, ""])
	check(talk is Dictionary and not bool((talk as Dictionary)["ok"]), "talks always get a full answer")
	check(str(await _career.act(&"style", [{"pace": 80.0, "daring": 60.0, "structure": 30.0}])).is_empty(), "the host decides as before")
	var seen := func() -> bool: return float(anna.session.repo.management.approach(_career.club_id()).get("pace", 0.0)) == 80.0
	await wait_until(seen, WAIT)
	check(seen.call() and _same(anna), "and friends see that too")


## Runs days the way the host's hub does.
func _pass_days(until: int) -> CalendarRun:
	_host.set_moving(true)
	var run := CalendarRun.continue_run(_career.repo, "", _dice())
	run.friends = _host.friends_here()
	while run.step():
		if _career.repo.current_day() >= until and until > 0:
			run.stop_requested = true
	_host.set_moving(false)
	return run


func _test_days(anna: CareerSyncClient, bo: CareerSyncClient) -> void:
	section("Days pass together")
	anna.set_ready(true)
	_host.set_ready(true)
	await wait_until(func() -> bool: return _host.people().filter(func(person: Dictionary) -> bool: return bool(person["ready"])).size() == 2, WAIT)
	check(not _host.everyone_ready(), "the days wait for everyone")
	bo.set_ready(true)
	check(await wait_until(_host.everyone_ready, WAIT), "until everyone is ready")
	var day := _career.repo.current_day()
	_host.set_moving(true)
	var held: Variant = await anna.session.act(&"resign")
	check(str(held) == CareerSyncHost.DAYS_PASS, "nothing is decided while they pass")
	_host.set_moving(false)
	var run := _pass_days(0)
	check(bool(run.outcome["ok"]) and _career.repo.current_day() > day, "days pass (%s)" % run.outcome["reason"])
	await wait_until(func() -> bool: return _same(anna) and _same(bo) and not anna.moving and not bo.moving, WAIT)
	check(_same(anna) and _same(bo) and anna.session.repo.current_day() == _career.repo.current_day(), "and everyone is at the same morning")
	check(not anna.ready_on and not _host.host_ready, "with everything to decide again")
	check(_career.repo.add_news(_career.repo.current_day(), WorldSimulation.NEWS_OFFER, WorldSimulation.HEADLINE, "Only for Anna.", "", "", anna.human_id), "news for one")
	await wait_until(func() -> bool: return anna.session.repo.news(1)[0]["headline"] == "Only for Anna.", WAIT)
	check(str(anna.session.repo.news(1)[0]["headline"]) == "Only for Anna." and str(bo.session.repo.news(1)[0]["headline"]) != "Only for Anna."
		and str(_career.repo.news(1)[0]["headline"]) != "Only for Anna.", "is read by one")


func _test_match(anna: CareerSyncClient) -> void:
	section("A match led from afar")
	for attempt: int in 40:
		var next := _career.repo.manager.next_series(anna.session.club_id(), _career.repo.current_day())
		if not next.is_empty() and int(next["scheduled_day"]) == _career.repo.current_day():
			break
		_career.repo.management.set_trust(anna.session.club_id(), 90.0)
		_pass_days(0)
	await wait_until(func() -> bool: return _same(anna), WAIT)
	var refusal := await anna.lead(77)
	check(refusal.is_empty(), "the host sets the match up (%s)" % refusal)
	var dice := RandomNumberGenerator.new()
	dice.seed = 77
	var live := LiveMatch.today(anna.session.repo, anna.human_id, dice)
	check(live != null and _host.is_led(int(live.run.fixture["id"])), "and it is theirs to lead")
	if live == null:
		return
	while live.stage != LiveMatch.Stage.OVER:
		match live.stage:
			LiveMatch.Stage.BEFORE_MAP:
				live.start_map()
			LiveMatch.Stage.PLAYING:
				live.play_round()
				if live.run.round_score() == Vector2i(1, 1):
					live.call_timeout()
			LiveMatch.Stage.BREAK:
				live.talk(TeamTalk.CALM)
				live.change_style({"pace": 70.0, "daring": 40.0, "structure": 60.0})
				live.resume()
	var word := await anna.led(live)
	check(word.is_empty(), "the match on the host's side ends the same (%s)" % word)
	var fixture := _career.repo.manager.series_on(anna.session.club_id(), _career.repo.current_day())
	check(Vector2i(int(fixture["home_maps"]), int(fixture["away_maps"])) == live.run.score, "and is in the world")
	check(_career.repo.sim_maps(int(fixture["id"])).size() == live.run.finished.size() and _same(anna), "with every map, for everyone")
	check(not (await anna.led(live)).is_empty() and not (await anna.lead(5)).is_empty(), "once")


func _booked(repo: CareerRepository, player_id: String) -> CareerFixture:
	return repo.pending_fixture(player_id)


func _test_player() -> void:
	section("A friend as a professional")
	_asked.clear()
	var kay := _client("kay")
	kay.connect_to_host(BIND, "LETMEIN2", PORT)
	await wait_until(func() -> bool: return _asked.size() == 1, WAIT)
	kay.create_human({"career": "player", "first_name": "Kay", "last_name": "Orr", "nation_id": "gb", "age": 19})
	await wait_until(func() -> bool: return _asked.size() == 2, WAIT)
	check(_asked.size() == 2 and str(_asked[1][1]).contains("Nickname"), "the host says what is missing (%s)" % str(_asked[-1][1]))
	kay.create_human({"career": "player", "first_name": "Kay", "last_name": "Orr", "nickname": "kayo", "nation_id": "gb", "age": 19,
		"preferred_role": "rifler", "difficulty": "standard"})
	await wait_until(kay.is_in, WAIT)
	check(kay.is_in() and not kay.session.is_manager() and kay.session.human() != null and kay.session.human().nickname == "kayo", "a new professional is in the world")
	if not kay.is_in():
		return
	var me := kay.human_id
	var repo := _career.repo
	check(not repo.human_profile(me).is_empty() and repo.own_player_id().is_empty() and repo.manager.human_id() == _career.human_manager_id,
		"which stays the host's career")
	check(str(await kay.session.act(&"swap", ["a", "b"])) == HumanActions.NOT_YOURS, "a player does not manage")
	check(not str(await kay.session.act(&"hire_service", ["pr_agent"])).is_empty(), "nor spend money they do not have")
	var talk: Variant = await kay.session.act(&"negotiate", ["ofr_none"])
	check(talk is Dictionary and not bool((talk as Dictionary)["ok"]), "contract talks get a full answer")
	var drill: StringName = TrainingDrills.DRILLS.keys()[0]
	var line := str(await kay.session.act(&"training", [TrainingResult.make(drill, {"kills": 12, "accuracy": 0.4, "average_ms": 600.0, "time": 40.0}, true).to_dict()]))
	check(repo.training_count(me, String(drill), repo.current_day()) == 1 and kay.session.repo.training_count(me, String(drill), repo.current_day()) == 1,
		"training on their computer counts in the world (%s)" % line.left(60))
	check(str(await kay.session.act(&"schedule", [MapTemplates.SANDBOX_ARENA_ID])).is_empty() and _booked(kay.session.repo, me) != null, "a match is booked")
	var day := repo.current_day()
	var run := _pass_days(0)
	check(repo.current_day() == day and str(run.outcome["reason"]).contains("kayo"), "and the days wait for it (%s)" % run.outcome["reason"])
	await wait_until(func() -> bool: return not kay.moving and _same(kay), WAIT)
	var setup := _booked(kay.session.repo, me).setup
	var played := MatchResult.create(setup.fixture_id, setup.rounds_to_win(), 1, MatchResult.SOURCE_FPS_RUNTIME)
	played.map_id = setup.map_id
	var elo := CareerDevelopment.current_elo(repo, me)
	check(not str(await kay.session.act(&"result", [played.to_dict(), ["nonsense"]])).is_empty() and _booked(repo, me) != null, "nonsense is not a result")
	var calls: Array = []
	kay.match_called.connect(func(address: String, port: int, code: String, title: String) -> void: calls.append([address, port, code, title]))
	var called: Array[String] = [me]
	_host.call_to_match(called, 24999, "abcd", "Alphas vs Betas")
	check(await wait_until(func() -> bool: return calls == [[BIND, 24999, "abcd", "Alphas vs Betas"]], WAIT), "the host calls them to a match")
	var word := str(await kay.session.act(&"result", [played.to_dict(), []]))
	check(word.is_empty() and _booked(repo, me) == null and _booked(kay.session.repo, me) == null and repo.current_day() == day,
		"a match played on their computer is saved, and the day stays (%s)" % word)
	check(CareerDevelopment.current_elo(repo, me) >= elo, "and counts")
	await kay.session.act(&"schedule", [MapTemplates.SANDBOX_ARENA_ID])
	var missed := _booked(repo, me).setup.fixture_id
	kay.leave()
	await wait_until(func() -> bool: return _host.friends_here().size() == 2, WAIT)
	run = _pass_days(0)
	check(repo.current_day() > day and repo.fixture_by_id(missed).result != null, "without them the world plays it for them (%s)" % run.outcome["reason"])
	kay.connect_to_host(BIND, "LETMEIN2", PORT)
	check(await wait_until(kay.is_in, WAIT) and kay.session.human_player_id == me, "and they are who they were")
	kay.leave()
	await wait_until(func() -> bool: return _host.friends_here().size() == 2, WAIT)
	kay.queue_free()


func _test_coming_back(anna: CareerSyncClient, bo: CareerSyncClient) -> void:
	section("Leaving and coming back")
	var who := anna.human_id
	anna.leave()
	check(anna.session == null and await wait_until(func() -> bool: return _host.friends_here().size() == 1, WAIT), "a friend leaves")
	check(not bool(_host.people().filter(func(person: Dictionary) -> bool: return str(person["human_id"]) == who)[0]["here"]), "and is away")
	bo.set_ready(true)
	_host.set_ready(true)
	check(await wait_until(_host.everyone_ready, WAIT), "nobody waits for them")
	_pass_days(0)
	_asked.clear()
	anna.connect_to_host(BIND, "LETMEIN2", PORT)
	check(await wait_until(anna.is_in, WAIT) and anna.human_id == who and _asked.is_empty() and _same(anna), "and is known again when they come back")
	_left.clear()
	_host.stop()
	check(await wait_until(func() -> bool: return _left.size() == 2, WAIT) and not anna.is_in() and not bo.is_in(), "when the host closes the career, everyone is out")
	check(str(await bo.act(&"resign")) == CareerSyncClient.LOST, "and a late decision says so")


func _test_one_world() -> void:
	section("The world with three managers")
	var repo := _career.repo
	check(repo.manager.humans().size() == 3 and repo.db.foreign_keys_are_valid() and repo.db.integrity_check() == "ok", "stays sound")
	var again := _saves.backup(_career, "test")
	check(not again.is_empty(), "and is backed up with everyone in it")
	var mine := _career.human_manager_id
	var save_id := _career.save_id
	_career.close()
	_career = _saves.open_career(save_id)
	check(_career.is_ok() and _career.human_manager_id == mine and _career.human_player_id.is_empty(), "opened again, it is still the host's")


## The host is a professional and a friend manages their club.
## An amateur match with a friend on the side: only a free one, and it counts for both.
func _test_amateurs_together(career: CareerSession, friend: String) -> void:
	var repo := career.repo
	var own := career.human_player_id
	var company: Array[String] = [friend, "ply_nobody"]
	check(CareerFixtures._free_friends(repo, own, repo.human_club(own), company).is_empty(), "a friend without the player's club is not in its amateur side")
	var other := HumanCareer.create(repo, {"first_name": "Lou", "last_name": "Fay", "nickname": "loufay", "nation_id": "gb", "age": 20,
		"preferred_role": "support", "difficulty": "standard"}, repo.next_player_slot(), [] as Array[String])
	repo.manager.add_member("l".repeat(64), other, 0)
	company.append(other)
	check(CareerFixtures.schedule(repo, friend, MapTemplates.SANDBOX_ARENA_ID, company).is_empty(), "two free agents look for a match")
	var setup := repo.pending_fixture(friend).setup
	check(setup.home_lineup.size() == 5 and setup.away_lineup.size() == 5
		and setup.home_lineup.any(func(member: Dictionary) -> bool: return str(member["player_id"]) == other), "and are on one side")
	var here: Array[String] = [other]
	var let := CareerMatches.let_in(setup, here)
	check(let.size() == 1 and str(let[0]["name"]) == "loufay" and int(let[0]["team"]) == MatchState.HOME
		and CareerMatches.let_in(setup, here).is_empty(), "the friend plays their own part")
	var elo := CareerDevelopment.current_elo(repo, other)
	var outcome := CareerMatchSimulator.simulate_pending(repo, friend, null, false)
	check(bool(outcome["ok"]) and CareerDevelopment.current_elo(repo, other) != elo, "the result counts for both (%s)" % outcome["message"])


func _test_player_at_a_friends_club() -> void:
	section("A player and a friend as their manager")
	var career := _saves.create_career("Player", {"first_name": "Kit", "last_name": "Hale", "nickname": "kite", "nation_id": "gb",
		"preferred_role": "rifler", "difficulty": "standard", "age": 19})
	check(career.is_ok(), "a player's career (%s)" % career.error)
	if not career.is_ok():
		return
	var repo := career.repo
	var club := ""
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if not repo.manager.next_series(org.id, 0).is_empty():
			club = org.id
			break
	var errors: Array[String] = []
	var friend := HumanManager.create(repo, ANNA.merged({"organisation_id": club}), repo.manager.next_slot(), errors)
	check(not friend.is_empty() and not career.is_manager(), "a friend manages in it (%s)" % str(errors))
	var contract := CareerRecords.ContractRecord.new()
	contract.id = Ids.generate("con")
	contract.player_id = career.human_player_id
	contract.organisation_id = club
	contract.role = &"rifler"
	contract.monthly_salary = 500
	contract.end_day = 700
	for entry: Dictionary in repo.roster(club):
		var other := entry["contract"] as CareerRecords.ContractRecord
		if not other.is_substitute:
			repo.set_contract_substitute(other.id, true)
			break
	check(repo.sign_contract(contract), "the player signs for the same club")
	var second := HumanCareer.create(repo, {"first_name": "Kay", "last_name": "Orr", "nickname": "kayo", "nation_id": "gb", "age": 19,
		"preferred_role": "rifler", "difficulty": "standard"}, repo.next_player_slot(), errors)
	repo.manager.add_member("k".repeat(64), second, 0)
	for entry: Dictionary in repo.roster(club):
		var other := entry["contract"] as CareerRecords.ContractRecord
		if not other.is_substitute and other.player_id != career.human_player_id:
			repo.set_contract_substitute(other.id, true)
			break
	var theirs := CareerRecords.ContractRecord.new()
	theirs.id = Ids.generate("con")
	theirs.player_id = second
	theirs.organisation_id = club
	theirs.role = &"rifler"
	theirs.monthly_salary = 500
	theirs.end_day = 700
	_test_amateurs_together(career, second)
	check(repo.sign_contract(theirs) and repo.humans_at(club).size() == 3, "and so does another friend")
	var fixture: CareerFixture = null
	for attempt: int in 40:
		var run := CalendarRun.continue_run(repo, career.human_player_id, _dice())
		run.friends = [friend]
		run.run_all()
		fixture = repo.pending_fixture(career.human_player_id)
		if fixture != null and not repo.series_map_for_fixture(fixture.setup.fixture_id).is_empty():
			break
	check(fixture != null, "their match day comes")
	if fixture != null:
		var day := repo.current_day()
		var beside: Array = fixture.setup.home_lineup.filter(func(member: Dictionary) -> bool: return str(member["player_id"]) == second)
		check(repo.pending_fixture(second) == null and beside.size() == 1 and not bool(beside[0]["is_human"])
			and int((beside[0]["abilities"] as Dictionary).get("aim", 0)) > 0, "one of them plays it, the computer plays the other")
		check(repo.human_name(second) == "kayo" and repo.human_club(second) == club, "both belong to the club")
		check(LiveMatch.today(repo, friend, _dice()) == null and CalendarRun.news_for(repo, friend, day).contains("themself"),
			"the manager cannot lead what the player plays")
		var maps := 0
		while fixture != null and maps < 6:
			var target := fixture.setup.rounds_to_win()
			var result := MatchResult.create(fixture.setup.fixture_id, target, 2, MatchResult.SOURCE_FPS_RUNTIME)
			result.map_id = fixture.setup.map_id
			var problem := CareerFixtures.record_result(repo, career.human_player_id, result, false, false)
			check(problem.is_empty(), "a map is saved (%s)" % problem)
			maps += 1
			fixture = repo.pending_fixture(career.human_player_id)
		check(repo.current_day() == day and repo.manager.series_on(club, day)["home_maps"] != null, "the match is over and the day is not")
		var run := CalendarRun.continue_run(repo, career.human_player_id, _dice())
		run.friends = [friend]
		run.run_all()
		check(bool(run.outcome["ok"]) and repo.current_day() > day, "until everyone goes on (%s)" % run.outcome["reason"])
	career.close()


func _clean(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for sub: String in dir.get_directories():
		_clean(path.path_join(sub))
		dir.remove(sub)
