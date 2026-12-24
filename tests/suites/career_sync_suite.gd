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

var _rng: RandomNumberGenerator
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
		await _test_match_between_friends(anna, bo)
		await _test_player()
		await _test_coming_back(anna, bo)
	_test_one_world()
	_test_player_at_a_friends_club()
	_test_deals_between_friends()
	for client: CareerSyncClient in [anna, bo]:
		client.queue_free()
	_host.queue_free()
	await wait_frames(2)
	_career.close()
	_clean(ProjectSettings.globalize_path(TEST_ROOT))


## The same dice for the whole suite: starting over for every run would draw the same contract ids again.
func _dice() -> RandomNumberGenerator:
	if _rng == null:
		_rng = RandomNumberGenerator.new()
		_rng.seed = 11
	return _rng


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
	var shown := Time.get_ticks_msec()
	while run.step():
		# The hub shows frames meanwhile, which keeps the connections alive.
		if Time.get_ticks_msec() - shown > 50:
			await tree.process_frame
			shown = Time.get_ticks_msec()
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
	var was := _career.repo.now()
	_host.set_moving(true)
	var held: Variant = await anna.session.act(&"resign")
	check(str(held) == CareerSyncHost.DAYS_PASS, "nothing is decided while they pass")
	_host.set_moving(false)
	var run := await _pass_days(0)
	check(bool(run.outcome["ok"]) and _career.repo.now() > was, "time passes (%s)" % run.outcome["reason"])
	await wait_until(func() -> bool: return _same(anna) and _same(bo) and not anna.moving and not bo.moving, WAIT)
	check(_same(anna) and _same(bo) and anna.session.repo.now() == _career.repo.now(), "and everyone is at the same time")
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
		await _pass_days(0)
	await wait_until(func() -> bool: return _same(anna), WAIT)
	var refusal := await anna.lead()
	check(refusal.is_empty() and anna.led != null, "the match opens on the host's computer (%s)" % refusal)
	if anna.led == null:
		return
	var live := anna.led
	var match_now := _host.match_of(anna.human_id)
	check(match_now != null and live != match_now.live and live.club == anna.session.club_id(), "and is theirs to lead")
	while live.stage != LiveMatch.Stage.OVER:
		match live.stage:
			LiveMatch.Stage.BEFORE_MAP:
				await anna.wish(["start"])
			LiveMatch.Stage.PLAYING:
				await anna.wish(["rounds", 5])
				if live.run.round_score().x + live.run.round_score().y == 5:
					check((await anna.wish(["timeout"])).is_empty() and live.stage == LiveMatch.Stage.BREAK, "a time-out from afar")
			LiveMatch.Stage.BREAK:
				await anna.wish(["talk", TeamTalk.CALM])
				await anna.wish(["style", {"pace": 70.0, "daring": 40.0, "structure": 60.0}])
				await anna.wish(["resume"])
	check(match_now.closed and match_now.live.run.score == live.run.score and match_now.live.steps == live.steps, "both games saw the same match")
	var fixture := _career.repo.manager.series_on(anna.session.club_id(), _career.repo.current_day())
	check(Vector2i(int(fixture["home_maps"]), int(fixture["away_maps"])) == live.run.score, "and it is in the world")
	check(await wait_until(func() -> bool: return _same(anna), WAIT) and _career.repo.sim_maps(int(fixture["id"])).size() == live.run.finished.size(), "with every map, for everyone")
	check(not (await anna.wish(["start"])).is_empty() and not (await anna.lead()).is_empty(), "once")


## Two friends' clubs meet: each leads their own team, and nobody speaks for the other.
func _test_match_between_friends(anna: CareerSyncClient, bo: CareerSyncClient) -> void:
	section("Friends lead against each other")
	var repo := _career.repo
	var ours := anna.session.club_id()
	var theirs := bo.session.club_id()
	repo.management.set_trust(ours, 90.0)
	repo.management.set_trust(theirs, 90.0)
	# A series to come, ours if there is one, in a competition where the two have not met. Rather a
	# league's: other clubs in the middle of a cup would upset its next draw.
	var next := repo.db.row("""SELECT f.* FROM league_fixture f JOIN competition c ON c.id = f.competition_id WHERE f.home_maps IS NULL AND f.scheduled_day > ?
		AND NOT EXISTS (SELECT 1 FROM league_fixture g WHERE g.competition_id = f.competition_id AND g.season_year = f.season_year AND g.id <> f.id
			AND MIN(g.home_id, g.away_id) = MIN(?, ?) AND MAX(g.home_id, g.away_id) = MAX(?, ?))
		ORDER BY c.kind = 'league' DESC, (f.home_id = ? OR f.away_id = ?) DESC, f.scheduled_day LIMIT 1;""",
		[repo.current_day(), ours, theirs, ours, theirs, ours, ours])
	check(not next.is_empty() and [ours, theirs].all(func(club: String) -> bool:
		return repo.db.execute("INSERT OR IGNORE INTO league_entrant VALUES (?, ?, ?);", [next["competition_id"], next["season_year"], club])) and repo.db.execute("DELETE FROM league_fixture WHERE scheduled_day = ? AND home_maps IS NULL AND (home_id = ? OR away_id = ?);", [
		repo.current_day(), theirs, theirs]) and repo.db.execute("UPDATE league_fixture SET home_id = ?, away_id = ?, scheduled_day = ? WHERE id = ?;", [
		ours, theirs, repo.current_day(), int(next["id"])]), "their clubs meet today")
	await wait_until(func() -> bool: return _host.publish() and _same(anna) and _same(bo), WAIT)
	check((await anna.lead()).is_empty() and _host.people().any(func(person: Dictionary) -> bool: return str(person["waits_for"]) == bo.human_id), "one comes, the other is missed")
	var real := _host.match_of(anna.human_id)
	await anna.wish(["start"])
	await anna.wish(["rounds", 3])
	check((await bo.lead()).is_empty() and bo.led.run.round_score() == anna.led.run.round_score() and bo.led.club == theirs, "the other comes later and sees what has happened")
	check(await wait_until(func() -> bool: return anna.led.led.size() == 2, WAIT) and real.missing().is_empty(), "both lead now")
	check(not (await anna.wish(["rounds", 5])).is_empty(), "nobody hurries the other")
	var before := real.count
	check(await wait_until(func() -> bool: return real.count >= before + 2, WAIT), "rounds follow by themselves")
	check((await bo.wish(["timeout"])).is_empty() and real.live.timeouts[theirs] == LiveMatch.TIMEOUTS - 1 and real.live.timeouts[ours] == LiveMatch.TIMEOUTS, "a time-out belongs to who takes it")
	check((await bo.wish(["talk", TeamTalk.CALM])).is_empty() and (await anna.wish(["talk", TeamTalk.DEMAND])).is_empty() and not (await anna.wish(["talk", TeamTalk.CALM])).is_empty(),
		"each speaks to their own team, once")
	check((await bo.wish(["resume"])).is_empty() and real.live.stage == LiveMatch.Stage.BREAK and real.ready.has(theirs), "one is ready")
	await anna.wish(["resume"])
	check(real.live.stage == LiveMatch.Stage.PLAYING, "both are: play goes on")
	check(await wait_until(func() -> bool: return bo.led.steps == real.live.steps and anna.led.steps == real.live.steps, WAIT), "everyone saw the same")
	bo.leave_match()
	check(await wait_until(func() -> bool: return anna.led.led.size() == 1, WAIT) and not real.closed, "one leaves, their staff take over")
	check((await anna.wish(["rounds", 2])).is_empty(), "the other has the pace again")
	var copy := anna.led
	anna.leave_match()
	check(await wait_until(func() -> bool: return real.closed, WAIT) and real.problem.is_empty() and copy != null, "when nobody is left the match is played out")
	check(repo.manager.is_played(int(next["id"])) and repo.manager.has_seen(bo.human_id, int(next["id"])), "and is in the world")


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
	check(CareerCalendar.advance_to(repo, repo.current_day() + 1, _dice()), "the next midday comes")
	check(str(await kay.session.act(&"schedule", [MapTemplates.SANDBOX_ARENA_ID])).is_empty() and _booked(kay.session.repo, me) != null, "a match is booked")
	var day := repo.current_day()
	var run := await _pass_days(0)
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
	await _test_friends_call(kay, repo, setup)
	var word := str(await kay.session.act(&"result", [played.to_dict(), []]))
	check(word.is_empty() and _booked(repo, me) == null and _booked(kay.session.repo, me) == null and repo.current_day() == day,
		"a match played on their computer is saved, and the day stays (%s)" % word)
	check(CareerDevelopment.current_elo(repo, me) >= elo, "and counts")
	await kay.session.act(&"schedule", [MapTemplates.SANDBOX_ARENA_ID])
	var missed := _booked(repo, me).setup.fixture_id
	kay.leave()
	await wait_until(func() -> bool: return _host.friends_here().size() == 2, WAIT)
	for attempt: int in 12:
		if repo.current_day() > day:
			break
		run = await _pass_days(day + 1)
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
	await _pass_days(0)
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
## A match the host's player is not in runs on a friend's computer, and another friend is called to it.
func _test_friends_call(kay: CareerSyncClient, repo: CareerRepository, setup: MatchSetup) -> void:
	var lee := _client("lee")
	lee.connect_to_host(BIND, "LETMEIN2", PORT)
	await wait_until(func() -> bool: return lee.state == CareerSyncClient.State.CHOOSING, WAIT)
	lee.create_human({"career": "player", "first_name": "Lee", "last_name": "Ash", "nickname": "leash", "nation_id": "gb", "age": 20,
		"preferred_role": "support", "difficulty": "standard"})
	check(await wait_until(func() -> bool: return lee.is_in() and kay.others_here().has(lee.human_id), WAIT), "a second professional is here")
	var calls: Array = []
	lee.match_called.connect(func(address: String, port: int, code: String, title: String) -> void: calls.append([address, port, code, title]))
	var ids: Array[String] = [lee.human_id]
	kay.call_to_match(ids, 24998, "none", "Not theirs")
	check(not setup.home_lineup.any(func(member: Dictionary) -> bool: return str(member["player_id"]) == lee.human_id), "who was not there when the match was booked")
	await wait_frames(20)
	check(calls.is_empty(), "is not called to it")
	check(str(await lee.session.act(&"schedule", [MapTemplates.SANDBOX_ARENA_ID])).is_empty(), "they book their own")
	var theirs := _booked(repo, lee.human_id).setup
	check(not theirs.home_lineup.any(func(member: Dictionary) -> bool: return str(member["player_id"]) == kay.human_id), "without a friend who has a match waiting")
	repo.db.execute("DELETE FROM career_fixture WHERE id = ?;", [setup.fixture_id])
	repo.db.execute("DELETE FROM career_fixture WHERE id = ?;", [theirs.fixture_id])
	check(str(await kay.session.act(&"schedule", [MapTemplates.SANDBOX_ARENA_ID, [lee.human_id]])).is_empty(), "then both are free, and one invites the other")
	var shared := _booked(repo, kay.human_id).setup
	check(shared.home_lineup.any(func(member: Dictionary) -> bool: return str(member["player_id"]) == lee.human_id), "and in one side")
	check(CareerMatches.let_in(_booked(kay.session.repo, kay.human_id).setup, kay.others_here()).size() == 1, "which the friend's own game knows")
	kay.call_to_match(ids, 24998, "wxyz", "Alphas vs Gammas")
	check(await wait_until(func() -> bool: return calls == [[BIND, 24998, "wxyz", "Alphas vs Gammas"]], WAIT), "now the call arrives (%s)" % str(calls))
	repo.db.execute("DELETE FROM career_fixture WHERE id = ?;", [shared.fixture_id])
	var fixture := CareerFixture.new()
	fixture.player_id = kay.human_id
	fixture.scheduled_day = repo.current_day()
	fixture.setup = setup
	check(repo.insert_fixture(fixture), "the first match is put back")
	lee.leave()
	await wait_until(func() -> bool: return not _host.friends_here().has(ids[0]), WAIT)
	lee.queue_free()


func _test_amateurs_together(career: CareerSession, friend: String) -> void:
	var repo := career.repo
	var own := career.human_player_id
	var company: Array[String] = [friend, "ply_nobody"]
	check(MatchLobby.problem(repo, own, [friend] as Array[String], company).is_empty() and not MatchLobby.problem(repo, own, [friend] as Array[String], []).is_empty(),
		"a friend who is here can be invited, whatever their club")
	var other := HumanCareer.create(repo, {"first_name": "Lou", "last_name": "Fay", "nickname": "loufay", "nation_id": "gb", "age": 20,
		"preferred_role": "support", "difficulty": "standard"}, repo.next_player_slot(), [] as Array[String])
	repo.manager.add_member("l".repeat(64), other, 0)
	company.append(other)
	check(CareerFixtures.schedule(repo, friend, MapTemplates.SANDBOX_ARENA_ID, [other] as Array[String], company).is_empty(), "two free agents look for a match")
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


## Two friends' clubs trade, and one of them signs a friend who plays.
func _test_deals_between_friends() -> void:
	section("Friends' clubs deal with each other")
	var career := _saves.create_career("Dealer", {"first_name": "Kit", "last_name": "Hale", "nickname": "kite", "nation_id": "gb",
		"preferred_role": "rifler", "difficulty": "standard", "age": 19})
	check(career.is_ok(), "a career (%s)" % career.error)
	if not career.is_ok():
		return
	var repo := career.repo
	var errors: Array[String] = []
	var clubs: Array[String] = []
	var bosses: Array[String] = []
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if clubs.size() < 2 and org.tier == 3:
			clubs.append(org.id)
			bosses.append(HumanManager.create(repo, ANNA.merged({"organisation_id": org.id, "nickname": "boss%d" % clubs.size()}, true), repo.manager.next_slot(), errors))
	var buyer := clubs[0]
	var seller := clubs[1]
	var day := repo.current_day()
	check(repo.db.execute("UPDATE contract SET start_day = ?, end_day = ? WHERE organisation_id IN (?, ?) AND status = 'active';", [day - 400, day + 500, buyer, seller])
		and repo.board.set_plan(buyer, 10, 900000, 900000, day) and repo.add_organisation_money(buyer, 5000000, day, "income", "test"), "two friends manage clubs (%s)" % str(errors))
	while repo.roster(buyer).size() > 5:
		ManagerDeals.release(repo, buyer, (repo.roster(buyer)[-1]["player"] as CareerRecords.PlayerRecord).id)
	var target := ""
	for member: Dictionary in repo.roster(seller):
		var id := (member["player"] as CareerRecords.PlayerRecord).id
		if ManagerDeals.interest(repo, id, buyer) >= ManagerDeals.NOT_INTERESTED:
			target = id
	check(not target.is_empty() and str(HumanActions.run(repo, bosses[0], &"bid", [target, 20000])).is_empty(), "one bids for a player of the other")
	var deal := repo.deals.open_for(buyer, target)
	var id := str(deal["id"])
	check(repo.deals.asked_of(seller).size() == 1 and FriendDeals.between_friends(repo, deal), "who sees the bid")
	check(ManagerDeals.daily(repo, day + 5, _dice()) and str(repo.deals.deal(id)["stage"]) == "bid", "and is not answered for")
	check(not bool((HumanActions.run(repo, bosses[0], &"answer_bid", [id, true]) as Dictionary)["ok"]) and str(repo.deals.deal(id)["stage"]) == "bid",
		"the buyer cannot accept their own bid")
	check(bool((HumanActions.run(repo, bosses[1], &"ask_more", [id, 50000]) as Dictionary)["ok"]) and str(repo.deals.deal(id)["stage"]) == "counter", "the seller names a price")
	check(str(HumanActions.run(repo, bosses[0], &"raise_bid", [id, 40000])).is_empty() and int(repo.deals.asked_of(seller)[0]["fee"]) == 40000, "the buyer bids again")
	check(bool((HumanActions.run(repo, bosses[1], &"answer_bid", [id, true]) as Dictionary)["ok"]) and str(repo.deals.deal(id)["stage"]) == "terms", "which is accepted")
	var before := repo.organisation_balance(seller)
	var signed: Dictionary = HumanActions.run(repo, bosses[0], &"offer_terms", [id, ManagerDeals.demand(repo, target, buyer), 2, ""])
	check(bool(signed["signed"]) and repo.active_contract(target).organisation_id == buyer and repo.organisation_balance(seller) == before + 40000,
		"the player moves and the fee is paid (%s)" % signed["message"])
	check(repo.deals.finished(seller, 5).size() == 1, "both have it among their recent talks")

	var kite := career.human_player_id
	check(str(HumanActions.run(repo, bosses[0], &"bid", [kite, 0])).is_empty(), "a friend who plays is approached")
	id = str(repo.deals.open_for(buyer, kite)["id"])
	var made: Dictionary = HumanActions.run(repo, bosses[0], &"offer_terms", [id, 300, 1, ""])
	var offer := FriendDeals.open_offer(repo, buyer, kite)
	check(bool(made["ok"]) and not bool(made["signed"]) and int(offer["monthly_salary"]) == 300 and repo.active_contract(kite) == null, "and gets an offer to answer")
	var asked: Dictionary = HumanActions.run(repo, kite, &"negotiate", [str(offer["id"])])
	check(not bool(asked["ok"]) and int(FriendDeals.open_offer(repo, buyer, kite)["monthly_salary"]) == 300, "asking for more is up to the friend")
	made = HumanActions.run(repo, bosses[0], &"offer_terms", [id, 350, 2, ""])
	check(repo.offers(kite, true).size() == 1 and int(FriendDeals.open_offer(repo, buyer, kite)["monthly_salary"]) == 350, "whose new offer replaces the old")
	check(str(HumanActions.run(repo, kite, &"decline_offer", [str(FriendDeals.open_offer(repo, buyer, kite)["id"])])).is_empty() and str(repo.deals.deal(id)["stage"]) == "terms",
		"a no does not end the talks")
	HumanActions.run(repo, bosses[0], &"offer_terms", [id, 400, 2, ""])
	var problem := str(HumanActions.run(repo, kite, &"accept_offer", [str(FriendDeals.open_offer(repo, buyer, kite)["id"])]))
	var contract := repo.active_contract(kite)
	check(problem.is_empty() and contract != null and contract.organisation_id == buyer and contract.monthly_salary == 400 and contract.is_substitute == (repo.roster(buyer).size() > 5)
		and str(repo.deals.deal(id)["stage"]) == "done", "signing ends them (%s)" % problem)

	check(repo.db.execute("UPDATE contract SET start_day = ? WHERE player_id = ?;", [day - 400, kite]), "time goes by")
	while repo.roster(seller).size() > 5:
		ManagerDeals.release(repo, seller, (repo.roster(seller)[-1]["player"] as CareerRecords.PlayerRecord).id)
	check(repo.board.set_plan(seller, 10, 900000, 900000, day) and str(HumanActions.run(repo, bosses[1], &"bid", [kite, 5000])).is_empty(), "the other friend wants them too")
	id = str(repo.deals.open_for(seller, kite)["id"])
	HumanActions.run(repo, bosses[0], &"answer_bid", [id, true])
	HumanActions.run(repo, bosses[1], &"offer_terms", [id, 500, 1, ""])
	check(str(HumanActions.run(repo, bosses[1], &"break_off", [id])).is_empty() and repo.offers(kite, true).is_empty(), "breaking off takes the offer back")
	check(repo.db.execute("DELETE FROM player_deal WHERE id = ?;", [id]) and str(HumanActions.run(repo, bosses[1], &"bid", [kite, 5000])).is_empty(), "a second try")
	id = str(repo.deals.open_for(seller, kite)["id"])
	HumanActions.run(repo, bosses[0], &"answer_bid", [id, true])
	HumanActions.run(repo, bosses[1], &"offer_terms", [id, 500, 1, ""])
	problem = str(HumanActions.run(repo, kite, &"accept_offer", [str(FriendDeals.open_offer(repo, seller, kite)["id"])]))
	check(problem.is_empty() and repo.active_contract(kite).organisation_id == seller, "the friend changes clubs (%s)" % problem)

	var world: CareerRecords.OrganisationRecord = null
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if world == null and not clubs.has(org.id):
			world = org
	check(repo.add_organisation_money(world.id, 1000000, day, "income", "test"), "a rich club")
	check(ManagerDeals.receive_bid(repo, seller, world, {"player_id": kite, "nickname": "kite"}, 10000, day, _dice()), "a club of the world bids for the friend")
	id = str(repo.deals.open_for(seller, kite)["id"])
	var let: Dictionary = HumanActions.run(repo, bosses[1], &"answer_bid", [id, true])
	check(bool(let["ok"]) and str(FriendDeals.open_offer(repo, world.id, kite).get("kind", "")) == CareerHumanContracts.KIND_TRANSFER
		and repo.active_contract(kite).organisation_id == seller, "accepting lets them talk; the friend decides (%s)" % let["message"])
	check(repo.db.foreign_keys_are_valid(), "the world stays sound")
	career.close()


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
	for attempt: int in 300:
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
		var was := repo.now()
		var run := CalendarRun.continue_run(repo, career.human_player_id, _dice())
		run.friends = [friend]
		run.run_all()
		check(bool(run.outcome["ok"]) and repo.now() > was, "until everyone goes on (%s)" % run.outcome["reason"])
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
