class_name LifeStorySuite
extends TestSuite
## People remember, want something, and choose by it: memories and how they fade, goals and what
## comes after them, and career choices.

const TEST_ROOT: String = "user://tests/life_story"
const PROFILE: Dictionary = {"first_name": "Ilse", "last_name": "Marsh", "nickname": "Wren",
	"nation_id": "nl", "preferred_role": &"rifler", "difficulty": &"standard", "age": 20}
const PERSON: Dictionary = {"ambition": 12, "loyalty": 10, "professionalism": 10, "temperament": 10, "ego": 10, "sociability": 10,
	"drive": "winning", "goal": "win_title", "goal_target": "", "goal_set_day": 0, "happiness": 0, "wants_move": 0}


func suite_name() -> String:
	return "Life stories (living world)"


func run() -> void:
	_test_memories()
	_test_ambitions()
	_test_voice()
	_test_talks()
	_remove(ProjectSettings.globalize_path(TEST_ROOT))
	var saves := CareerSaves.new(TEST_ROOT)
	var session := saves.create_career("Life stories", PROFILE)
	check(session != null, "creates a career")
	if session != null:
		_test_world(session.repo)
		_test_talks_in_a_career(session.repo)
		_test_storylines(session.repo)
		session.close()
	_remove(ProjectSettings.globalize_path(TEST_ROOT))


func _person(changes: Dictionary) -> Dictionary:
	return PERSON.merged(changes, true)


func _memory(kind: String, feeling: int, day: int, org: String = "a", other: String = "") -> Dictionary:
	return {"kind": kind, "feeling": feeling, "day": day, "organisation_id": org, "other_id": other, "other_name": "Sam Reed",
		"club_name": "Alpha", "detail": "a starting place"}


func _test_memories() -> void:
	section("Memories")
	check(Memories.felt("dropped", _person({"ego": 18})) < Memories.felt("dropped", _person({"ego": 4})), "losing a place hurts an ego more")
	check(Memories.felt("raised", _person({"loyalty": 18})) > Memories.felt("raised", _person({"loyalty": 4})), "a loyal player values the club that raised them more")
	var grudge := _memory("released", -24, 0)
	check(Memories.faded(grudge, _person({"temperament": 3}), 400) < Memories.faded(grudge, _person({"temperament": 17}), 400),
		"a volatile person holds a grudge for longer")
	check(absf(Memories.faded(grudge, PERSON, 4000)) < 1.0, "everything fades in the end")
	var past := [_memory("released", -24, 0), _memory("title", 30, 0), _memory("dropped", -10, 0, "b", "s1")]
	var club := Memories.about_club(past, PERSON, "a", 1)
	check(float(club["value"]) > 0.0 and str((club["memory"] as Dictionary)["kind"]) == "title", "good and bad memories of a club add up")
	check(float(Memories.about_leader(past, PERSON, "s1", "c", 1)["value"]) < 0.0 and float(Memories.about_leader(past, PERSON, "s1", "b", 1)["value"]) == 0.0,
		"someone remembers who dropped them, wherever that person works now")
	for kind: String in Memories.KINDS:
		var story := Memories.story(_memory(kind, 5, 0))
		check(not story.contains("%") and story.contains("Alpha"), "%s reads as a sentence (%s)" % [kind, story])
	var let_down := Memories.marks([_memory("promise_broken", -45, 0)], PERSON, 22, 10)
	var backed := Memories.marks([_memory("promise_kept", 25, 0)], PERSON, 22, 10)
	check(let_down["loyalty"] < 0.0 and backed["loyalty"] > 0.0, "a year of broken or kept promises changes how loyal someone is")


func _test_ambitions() -> void:
	section("Ambitions")
	var facts := {"day": 400, "set_day": 0, "tier": 1, "joined_day": 0, "reputation": 40, "top_reputation": 90, "is_substitute": false, "abroad": false}
	check(Ambitions.reached("reach_tier_1", facts) and not Ambitions.reached("one_club", facts) and not Ambitions.reached("win_title", facts),
		"goals are met by what someone has done")
	var ways := {"grudge": {"id": "a", "strength": -30.0}, "friend": {"id": "p", "strength": 70.0}}
	var options := Ambitions.options(_person({"ego": 18}), facts, ways, 22)
	check(not options.has("reach_tier_1") and not options.has("earn_place"), "nobody wants what they already have")
	check(options["prove_wrong"] > Ambitions.options(_person({"ego": 3}), facts, ways, 22)["prove_wrong"], "a proud player is likelier to want to prove a club wrong")
	check(Ambitions.target_of("prove_wrong", ways) == "a" and Ambitions.target_of("reunite", ways) == "p", "and the goal knows who it is about")
	var small := {"id": "s", "tier": 3, "reputation": 35, "region_id": "eu"}
	var big := {"id": "b", "tier": 1, "reputation": 80, "region_id": "eu"}
	check(float(Ambitions.pull(_person({"goal": "reach_tier_1"}), small, big, "eu", "", 30)[0]) > 10.0, "a dream of the top tier pulls towards it")
	check(float(Ambitions.pull(_person({"goal": "one_club"}), small, big, "eu", "", 1500)[0]) < float(Ambitions.pull(_person({"goal": "one_club"}),
		small, big, "eu", "", 100)[0]), "someone near five years at a club is harder to move")
	check(float(Ambitions.pull(_person({"goal": "prove_wrong"}), small, big, "eu", "b", 30)[0]) < 0.0, "nobody joins the club they want to beat")
	check(CareerChoice.chance(30.0) > 0.9 and CareerChoice.chance(-30.0) < 0.1 and is_equal_approx(CareerChoice.chance(0.0), 0.5), "points turn into a yes or a no")


func _test_voice() -> void:
	section("Voice")
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var said: PackedStringArray = []
	var measured := {"ego": 10, "temperament": 10}
	for i: int in 5:
		var line := PersonVoice.answer(measured, "star", "Alpha", "Beta", rng, said)
		check(not said.has(line), "a new answer: %s" % line)
		said.append(line)
	check(not PersonVoice.answer(measured, "star", "Alpha", "Beta", rng, said).is_empty(), "with everything said, they still answer")
	check(PersonVoice.goal_text("prove_wrong", "Alpha").contains("Alpha") and PersonVoice.within("Go back to Alpha") == "go back to Alpha", "goals name their target")


## An AI starter of [param org_id].
func _starter(repo: CareerRepository, org_id: String, index: int = 0) -> CareerRecords.PlayerRecord:
	return repo.roster(org_id)[index]["player"] as CareerRecords.PlayerRecord


func _test_world(repo: CareerRepository) -> void:
	section("In a career")
	var day := repo.current_day()
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var clubs: Array[CareerRecords.OrganisationRecord] = []
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if org.tier == 2 and repo.roster(org.id).size() >= 5:
			clubs.append(org)
	check(clubs.size() >= 2, "two clubs of the same level")
	var here := clubs[0]
	var there := clubs[1]
	var player := _starter(repo, here.id)
	check(repo.life.memories_of(player.id).is_empty() and Memories.remember(repo, player.id, "released", there.id, day - 60)
		and repo.life.memories_of(player.id).size() == 1, "something is remembered")
	var person := repo.person(player.id).merged({"loyalty": 8, "happiness": 0, "wants_move": 0, "goal": "win_title", "goal_target": ""}, true)
	var hurt := CareerChoice.weigh(repo, player.id, person.duplicate(), here, there, day)
	repo.db.execute("DELETE FROM memory;")
	var neutral := CareerChoice.weigh(repo, player.id, person.duplicate(), here, there, day)
	check(float(hurt["value"]) < float(neutral["value"]) - 5.0 and str(hurt["no"]).contains("let go"),
		"a player who was released there is harder to win back, and says so (%.1f against %.1f)" % [hurt["value"], neutral["value"]])
	var friend := _starter(repo, there.id)
	repo.set_relationship(player.id, friend.id, 90, day)
	var pulled := CareerChoice.weigh(repo, player.id, person.merged({"goal": "reunite", "goal_target": friend.id}, true), here, there, day)
	check(float(pulled["value"]) > float(neutral["value"]) + 15.0 and str(pulled["yes"]).contains(friend.nickname),
		"a close friend there makes the move attractive (%s)" % pulled["yes"])
	check(str(CareerChoice.weigh(repo, player.id, person.merged({"wants_move": 1, "mood_reason": "feels underpaid"}, true), here, there, day)["yes"])
		.contains("pay"), "someone unhappy says what they are looking for")
	repo.set_relationship(player.id, friend.id, -90, day)
	check(float(CareerChoice.weigh(repo, player.id, person.duplicate(), here, there, day)["value"]) < float(neutral["value"]) - 10.0, "an enemy there does the opposite")
	check(repo.life.joined_day(player.id, here.id) == repo.life.joined_days()[player.id], "the day someone joined reads the same both ways")
	# A goal is met, remembered, and followed by another.
	repo.life.set_goal(player.id, "win_title", "", day - 100)
	check(Memories.remember_all(repo, here.id, "title", day, "Test Cup"), "the squad remembers a title")
	check(CareerPeople.monthly(repo, day, rng), "a month passes")
	var goals := repo.life.past_goals(player.id)
	check(goals.size() == 1 and str(goals[0]["outcome"]) == Ambitions.REACHED and str(repo.person(player.id)["goal"]) != "win_title",
		"a title was the goal; now there is a new one (%s)" % PersonVoice.goal_text(str(repo.person(player.id)["goal"])))
	# Being let go can become the reason to go on.
	repo.db.execute("UPDATE person SET ego = 20, temperament = 3, goal = 'one_club', goal_target = '', goal_set_day = ? WHERE player_id = ?;", [day - 60, player.id])
	Memories.remember(repo, player.id, "released", there.id, day - 20)
	var proving := false
	for month: int in 12:
		CareerPeople.monthly(repo, day + month, rng)
		proving = proving or str(repo.person(player.id)["goal"]) == "prove_wrong"
	check(proving and repo.life.past_goals(player.id).any(func(goal: Dictionary) -> bool: return str(goal["outcome"]) == Ambitions.CHANGED),
		"a proud player who was let go wants to prove that club wrong")
	check(Memories.new_year(repo, day + 30, rng), "a year leaves its marks")
	check(ManagerDecisions.gives_time({&"loyalty": 18}, day - 60, 0, day) and not ManagerDecisions.gives_time({&"loyalty": 18}, day - 60, -80, day)
		and not ManagerDecisions.gives_time({&"loyalty": 18}, day - 400, 0, day), "managers give a new five time, unless results are bad")


func _test_talks() -> void:
	section("Talks with the manager")
	var taken := func(answer: String, topic: String, changes: Dictionary, gift: float = 0.5, trust: float = 0.0, before: int = 0) -> float:
		return PlayerTalks.taken(answer, topic, _person(changes), gift, trust, before)
	check(taken.call("listen", "level", {}, 0.9) > taken.call("listen", "level", {}, 0.2), "a gifted leader gets more across")
	check(taken.call("listen", "level", {}, 0.7, 0.0, 2) < taken.call("listen", "level", {}, 0.7), "the same words mean less the second time")
	check(taken.call("firm", "place", {"professionalism": 18, "temperament": 16}) > 0.0 and taken.call("firm", "place", {"professionalism": 5, "ego": 17}) < -0.3,
		"straight words wake up a professional and hurt an ego")
	check(taken.call("place", "place", {}, 0.5, -50.0) < taken.call("place", "place", {}) - 0.5, "nobody trusts the promises of someone who let them down")
	check(taken.call("let_go", "level", {"wants_move": 1}) > 0.0 and taken.call("let_go", "level", {}) < 0.0, "an open door is only welcome to those who want to leave")
	check(taken.call("ignored", "pay", {}) < -0.5, "no answer is an answer")
	for topic: String in PlayerTalks.WORDS:
		check(PlayerTalks.ABOUT.values().has(topic), "someone comes about %s" % topic)


func _test_talks_in_a_career(repo: CareerRepository) -> void:
	section("Talks in a career")
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var monday := repo.current_day() + 70
	monday -= GameDate.weekday(monday)
	check(ManagerDecisions.set_styles(repo, monday), "every team has someone in charge")
	repo.db.execute("DELETE FROM memory;")
	repo.db.execute("UPDATE person SET happiness = 0, wants_move = 0;")
	var leaders := ManagerDecisions.leaders(repo)
	var club := ""
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if org.tier == 1 and leaders.has(org.id):
			club = org.id
	var player := _starter(repo, club)
	repo.db.execute("UPDATE person SET happiness = -30, wants_move = 1, mood_reason = 'feels underpaid', sociability = 20, ego = 15 WHERE player_id = ?;", [player.id])
	var talk: Dictionary = {}
	for week: int in 12:
		if talk.is_empty():
			check(PlayerTalks.weekly(repo, monday + week * 7, rng), "a week of talks")
			talk = repo.db.row("SELECT * FROM player_talk WHERE player_id = ?;", [player.id])
	check(not talk.is_empty() and str(talk["topic"]) == "pay" and str(talk["answer"]) != "", "an unhappy player speaks up and gets an answer (%s)" % talk.get("answer", ""))
	check(int(repo.db.scalar("SELECT COUNT(*) FROM player_talk;", [], 0)) == 1, "the others have nothing to say")
	var id := repo.talks.open(player.id, club, str(leaders[club]["id"]), monday, monday + 7, "pay")
	repo.db.execute("DELETE FROM memory;")
	repo.db.execute("UPDATE person SET happiness = -30, wants_move = 1 WHERE player_id = ?;", [player.id])
	check(PlayerTalks._conclude(repo, repo.talks.talk(id), PlayerTalks.IGNORED, monday, rng) and int(repo.person(player.id)["happiness"]) < -30
		and str(repo.life.memories_of(player.id)[0]["kind"]) == "brushed_off", "being ignored makes it worse and is remembered")
	check(PlayerTalks.dressing_room(repo, club, str(leaders[club]["id"]), monday) < 0.0, "and the dressing room thinks less of the manager")
	check(float(Memories.followers(repo, monday)[str(leaders[club]["id"])][player.id]) < 0.0, "which goes with the manager to the next club")
	id = repo.talks.open(player.id, club, str(leaders[club]["id"]), monday, monday + 7, "pay")
	check(PlayerTalks._conclude(repo, repo.talks.talk(id), PlayerTalks.LET_GO, monday, rng) and repo.talks.may_leave(monday - 10).has(player.id), "a player may be told they can go")
	var contract := repo.active_contract(player.id)
	repo.talks.set_salary(contract.id, 100)
	repo.db.execute("UPDATE club_plan SET wage_budget = 10000000;")
	repo.add_organisation_money(club, 500000, monday, "income", "Test")
	contract = repo.active_contract(player.id)
	var better := PlayerTalks.raise_for(repo, club, contract)
	id = repo.talks.open(player.id, club, str(leaders[club]["id"]), monday, monday + 7, "pay")
	check(PlayerTalks._conclude(repo, repo.talks.talk(id), PlayerTalks.RAISE, monday, rng) and better > 100 and repo.active_contract(player.id).monthly_salary == better,
		"a rise changes the contract (%d)" % better)


func _test_storylines(repo: CareerRepository) -> void:
	section("Stories that go on")
	var dice := RandomNumberGenerator.new()
	dice.seed = 4
	check(CareerCalendar.advance_to(repo, repo.current_day() + 1, dice), "the season opens")
	var day := repo.current_day() + 200
	check(Storylines.run_length([true, true, false, true]) == 2 and Storylines.run_length([]) == 0, "a run counts from the latest result")
	var fixture := repo.db.row("SELECT * FROM league_fixture ORDER BY id LIMIT 1;")
	var here := repo.get_organisation(str(fixture["home_id"]))
	var there := repo.get_organisation(str(fixture["away_id"]))
	repo.db.execute("DELETE FROM memory;")
	repo.management.set_warned(here.id, day)
	var player := _starter(repo, here.id)
	for member: Dictionary in repo.roster(here.id):
		if not (member["contract"] as CareerRecords.ContractRecord).is_substitute:
			player = member["player"] as CareerRecords.PlayerRecord
	repo.db.execute("UPDATE person SET ego = 20, temperament = 3 WHERE player_id = ?;", [player.id])
	check(Memories.remember(repo, player.id, "released", there.id, day - 20), "someone was let go")
	repo.insert_league_fixtures(str(fixture["competition_id"]), int(fixture["season_year"]), [{"round_number": 140, "scheduled_day": day + 3,
		"home_id": here.id, "away_id": there.id}] as Array[Dictionary])
	var stories := Storylines.current(repo, day)
	var kinds: Array = stories.map(func(story: Dictionary) -> String: return str(story["kind"]))
	var told_of := stories.filter(func(story: Dictionary) -> bool: return str(story["player_id"]) == player.id and str(story["text"]).contains("released them"))
	check(kinds.has(Storylines.GRUDGE) and told_of.size() == 1, "a meeting with the club that let someone go is a story (%s)" % ", ".join(PackedStringArray(kinds)))
	check(repo.management.managers().has(here.id) == kinds.has(Storylines.WARNED), "so is a manager with a deadline")
	var told := func() -> int: return repo.news_about(player.id, "", 50).filter(func(story: Dictionary) -> bool: return str(story["headline"]).contains("first attempt")).size()
	repo.db.execute("UPDATE league_fixture SET home_maps = 2, away_maps = 0 WHERE round_number = 140;")
	check(Storylines.after_series(repo, here.id, there.id, 1, day + 4) and int(told.call()) == 1, "winning it makes the news")
	repo.insert_league_fixtures(str(fixture["competition_id"]), int(fixture["season_year"]), [{"round_number": 141, "scheduled_day": day + 29,
		"home_id": here.id, "away_id": there.id}] as Array[Dictionary])
	repo.db.execute("UPDATE league_fixture SET home_maps = 2, away_maps = 0 WHERE round_number = 141;")
	check(Storylines.after_series(repo, here.id, there.id, 1, day + 30) and int(told.call()) == 1, "but only the first time")
	check(Storylines.monthly(repo, day), "a month without matches has no winners")


func _remove(folder: String) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for sub: String in dir.get_directories():
		_remove(folder.path_join(sub))
	DirAccess.remove_absolute(folder)
