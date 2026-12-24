class_name Storylines
extends RefCounted
## News that goes on: what is happening in the world right now that has a beginning and no end yet. Everything here
## is read from what is really going on (a manager with a deadline, a player waiting for a move, a meeting with the
## club that let someone go), so a story ends when the thing itself does. Two of them end in the news: the
## first meeting with a club that let a player down, and the month's best.

const WARNED: String = "warned"
const LEAVING: String = "leaving"
const GRUDGE: String = "grudge"
const RIVALS: String = "rivals"
const RUN: String = "run"
const TALENT: String = "talent"
const LAST_CHANCE: String = "last_chance"

## At most this many stories of one kind, and in all.
const PER_KIND: int = 2
const SHOWN: int = 8
const DAYS_AHEAD: int = 12
const RUN_DAYS: int = 120
## Series in a row that make a story.
const LONG_RUN: int = 6
const YOUNG: int = 19
const OLD: int = 31
const FORM_DAYS: int = 60
const FEWEST_MAPS: int = 8
const GOOD_RATING: float = 1.08
## What is left of a bad memory of a club for a meeting with it to mean something.
const HURTS: float = -9.0
## Kinds of memory that make a meeting personal, and how the news puts them.
const PERSONAL: Dictionary[String, String] = {"released": "released them", "let_go": "did not offer them a new deal",
	"promise_broken": "broke a promise to them", "dropped": "took their place away", "blocked": "would not let them go",
	"brushed_off": "would not listen to them"}
const PRIZE_REPUTATION: int = 2


## The stories to follow on [param day], the biggest first: {kind, title, text, player_id, organisation_id, weight}.
static func current(repo: CareerRepository, day: int) -> Array[Dictionary]:
	var stories: Array[Dictionary] = []
	var names: Dictionary[String, CareerRecords.OrganisationRecord] = {}
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		names[org.id] = org
	var results := repo.stories.results(day - RUN_DAYS, day)
	_warned(repo, names, stories)
	_leaving(repo, day, stories)
	_runs(names, results, stories)
	_meetings(repo, day, stories)
	_talents(repo, day, stories)
	_last_chances(repo, day, stories)
	stories.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["weight"]) > float(b["weight"]) if a["weight"] != b["weight"] else str(a["title"]) < str(b["title"]))
	var shown: Array[Dictionary] = []
	var counted: Dictionary[String, int] = {}
	for story: Dictionary in stories:
		var kind := str(story["kind"])
		if counted.get(kind, 0) < PER_KIND and shown.size() < SHOWN:
			counted[kind] = counted.get(kind, 0) + 1
			shown.append(story)
	return shown


static func _story(kind: String, title: String, text: String, player_id: String, org_id: String, weight: float) -> Dictionary:
	return {"kind": kind, "title": title, "text": text, "player_id": player_id, "organisation_id": org_id, "weight": weight}


## Managers whose owner has set a date.
static func _warned(repo: CareerRepository, names: Dictionary[String, CareerRecords.OrganisationRecord], stories: Array[Dictionary]) -> void:
	var approaches := repo.management.approaches()
	var managers := repo.management.managers()
	for org_id: String in approaches:
		var warned := int(approaches[org_id]["warned_day"])
		if warned <= 0 or not managers.has(org_id) or not names.has(org_id):
			continue
		var since: Array = repo.stories.results(warned, repo.current_day()).get(org_id, [])
		var won := since.count(true)
		stories.append(_story(WARNED, "The clock is ticking at %s" % names[org_id].name, "%s %s has until %s to turn things around. Since the warning: %s." % [
			managers[org_id]["first_name"], managers[org_id]["last_name"],
			GameDate.format(JobSecurity.warning_ends(warned, int(repo.world.club(org_id).get("patience", 10)))),
			"%d won, %d lost" % [won, since.size() - won] if not since.is_empty() else "no match yet"], "", org_id, 9.0 - names[org_id].tier * 1.5))


static func _leaving(repo: CareerRepository, day: int, stories: Array[Dictionary]) -> void:
	for player: Dictionary in repo.stories.on_the_way_out(day - PlayerTalks.LEAVE_DAYS):
		var weeks := (day - int(player["day"])) / 7.0
		stories.append(_story(LEAVING, "Where does %s go?" % player["nickname"], "%s wants to leave %s and has been told they may. %s" % [
			player["nickname"], player["org_name"], "%d weeks later nobody has come for them." % floori(weeks) if weeks >= 2.0 else "Clubs are only just hearing about it."],
			str(player["player_id"]), str(player["organisation_id"]), 7.5 - int(player["tier"]) * 1.5 + minf(weeks * 0.05, 0.5)))


## Clubs that cannot stop winning, or losing.
static func _runs(names: Dictionary[String, CareerRecords.OrganisationRecord], results: Dictionary[String, Array], stories: Array[Dictionary]) -> void:
	for org_id: String in results:
		if not names.has(org_id):
			continue
		var length := run_length(results[org_id])
		if length < LONG_RUN:
			continue
		var winning := bool(results[org_id][0])
		stories.append(_story(RUN, "%d in a row" % length, ("%s have won their last %d series. Who stops them?" if winning
			else "%s have lost their last %d series and look for a way out.") % [names[org_id].name, length], "", org_id,
			6.5 - names[org_id].tier * 1.5 + minf((length - LONG_RUN) * 0.3, 2.5)))


## How many of the newest results are the same.
static func run_length(newest_first: Array) -> int:
	var length := 0
	for won: bool in newest_first:
		if won != bool(newest_first[0]):
			break
		length += 1
	return length


## Meetings ahead that mean more than the points: rivals, and players facing a club that let them down.
static func _meetings(repo: CareerRepository, day: int, stories: Array[Dictionary]) -> void:
	var line_ups: Dictionary[String, Array] = {}
	for starter: Dictionary in repo.stories.starters():
		(line_ups.get_or_add(str(starter["organisation_id"]), []) as Array).append(starter)
	var memories := repo.life.memories(day - Memories.REACH)
	var told: Dictionary[String, bool] = {}
	for series: Dictionary in repo.stories.ahead(day, day + DAYS_AHEAD):
		var tier := int(series["tier"])
		var on := "today" if int(series["scheduled_day"]) == day else "on %s" % GameDate.format(int(series["scheduled_day"]))
		for side: Array in [["home", "away"], ["away", "home"]]:
			for starter: Dictionary in line_ups.get(str(series["%s_id" % side[0]]), []):
				var id := str(starter["id"])
				var other := str(series["%s_id" % side[1]])
				var why := grudge(memories.get(id, []), starter, other, day)
				if why.is_empty() or told.has(id):
					continue
				told[id] = true
				stories.append(_story(GRUDGE, "Personal for %s" % starter["nickname"], "%s and %s meet %s %s, who %s on %s." % [starter["nickname"],
					series["%s_name" % side[0]], series["%s_name" % side[1]], on, PERSONAL[str(why["kind"])], GameDate.format(int(why["day"]))],
					id, str(series["%s_id" % side[0]]), 7.0 - tier * 1.2 + (1.5 if str(starter["goal_target"]) == other else 0.0)))
		if tier <= 2 and Rivalries.between(repo, str(series["home_id"]), str(series["away_id"]), day) >= Rivalries.RIVALS:
			stories.append(_story(RIVALS, "%s against %s" % [series["home_name"], series["away_name"]], "The rivals meet %s in the %s." % [on,
				series["competition_name"]], "", str(series["home_id"]), 8.0 - tier * 1.2))


## The memory that makes a meeting with [param org_id] personal, or {}.
static func grudge(memories: Array, person: Dictionary, org_id: String, day: int) -> Dictionary:
	var worst: Dictionary = {}
	var least := HURTS
	for memory: Dictionary in memories:
		if str(memory["organisation_id"]) == org_id and PERSONAL.has(str(memory["kind"])):
			var left := Memories.faded(memory, person, day)
			if left < least:
				least = left
				worst = memory
	return worst


static func _talents(repo: CareerRepository, day: int, stories: Array[Dictionary]) -> void:
	for player: Dictionary in repo.stories.best_players(day - FORM_DAYS, day, FEWEST_MAPS, 4, 60):
		var age := GameDate.age(int(player["birth_day"]), day)
		if int(player["is_human"]) == 0 and age <= YOUNG and float(player["rating"]) >= GOOD_RATING:
			stories.append(_story(TALENT, "%s is %d" % [player["nickname"], age], "And %s: a %.2f rating over %d maps for %s in two months." % [
				"one of the best players in the world" if int(player["tier"]) == 1 else "far too good for this level", float(player["rating"]), int(player["maps"]), player["org_name"]], str(player["player_id"]), str(player["organisation_id"]),
				5.5 - int(player["tier"]) + (float(player["rating"]) - GOOD_RATING) * 6.0))


## Known veterans who have won nothing yet and still want to.
static func _last_chances(repo: CareerRepository, day: int, stories: Array[Dictionary]) -> void:
	for starter: Dictionary in repo.stories.starters():
		var age := GameDate.age(int(starter["birth_day"]), day)
		if age < OLD or int(starter["tier"]) > 2 or not ["win_title", "win_top_title"].has(str(starter["goal"])) or repo.stories.titles(str(starter["id"])) > 0:
			continue
		stories.append(_story(LAST_CHANCE, "Is this %s's year?" % starter["nickname"], "%s is %d, plays for %s and still wants that title. There may not be many more chances." % [
			starter["nickname"], age, starter["org_name"]], str(starter["id"]), str(starter["organisation_id"]),
			2.5 + int(starter["reputation"]) * 0.03 + (age - OLD) * 0.2))


# --- How they end ------------------------------------------------------------------------------

## After a series, once its score is stored: players who won their first meeting with a club that let them down.
static func after_series(repo: CareerRepository, winner_id: String, loser_id: String, tier: int, day: int) -> bool:
	for member: Dictionary in repo.lineup(winner_id):
		var id := str(member["player_id"])
		var person := repo.person(id)
		if person.is_empty():
			continue
		var why := grudge(repo.life.memories_of(id), person, loser_id, day)
		if why.is_empty() or repo.stories.meetings_after(winner_id, loser_id, int(why["day"])) > 1:
			continue
		# It lifts the proud most.
		var joy := roundi(2.0 + int(person["ego"]) * 0.4)
		if not repo.set_person_mood(id, int(person["happiness"]) + joy, int(person["wants_move"]) == 1, str(person["mood_reason"]), day) \
				or not repo.set_morale(id, repo.morale(id) + 3, day):
			return false
		var club := repo.get_organisation(loser_id)
		if tier <= 3 and not repo.add_news(day, WorldSimulation.NEWS_PEOPLE, WorldSimulation.NOTABLE if tier <= 2 else WorldSimulation.MINOR,
				"%s beats %s at the first attempt, the club that %s on %s." % [repo.get_player(id).nickname, club.name, PERSONAL[str(why["kind"])],
				GameDate.format(int(why["day"]))], id, winner_id):
			return false
	return true


## The first of a month: the best player and the best team of the month before.
static func monthly(repo: CareerRepository, day: int) -> bool:
	var from := day - 28
	var best := repo.stories.best_players(from, day - 1, FEWEST_MAPS, 2, 1)
	if not best.is_empty():
		var id := str(best[0]["player_id"])
		var org_id := str(best[0]["organisation_id"])
		if not repo.set_reputation(id, repo.reputation(id) + PRIZE_REPUTATION, day) or not Memories.remember(repo, id, "honoured", org_id, day) \
				or not repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.NOTABLE, "Player of the month: %s of %s, with a %.2f rating over %d maps." % [
				best[0]["nickname"], best[0]["org_name"], float(best[0]["rating"]), int(best[0]["maps"])], id, org_id):
			return false
	var results := repo.stories.results(from, day - 1)
	var team: CareerRecords.OrganisationRecord = null
	var most := 0.0
	var line := ""
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		var played: Array = results.get(org.id, [])
		if org.tier > 2 or played.size() < 3:
			continue
		var won := played.count(true)
		# A long perfect month beats a short one.
		var worth := float(won) / played.size() + won * 0.02
		if worth > most:
			most = worth
			team = org
			line = "%d of %d series won" % [won, played.size()]
	return team == null or repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.MINOR, "Team of the month: %s, with %s." % [team.name, line], "", team.id)
