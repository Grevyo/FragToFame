class_name SeasonAwards
extends RefCounted
## The prizes of a year, given on its last evening, and the best player of every event. They go to whoever earned them on
## the server: AI and human professionals are judged by the same maps ([code]club_map_line[/code]). A prize makes
## its holder better known and, for AI professionals, is remembered.

const PLAYER: String = "player"
const NEWCOMER: String = "newcomer"
const TEAM: String = "team"
const MANAGER: String = "manager"
const CLUB: String = "club"
const TIER: String = "tier"
const EVENT: String = "event"
const NAMES: Dictionary[String, String] = {PLAYER: "Player of the year", NEWCOMER: "Newcomer of the year", TEAM: "Team of the year",
	MANAGER: "Manager of the year", CLUB: "Club of the year", TIER: "Best player", EVENT: "Most valuable player"}

## A season's worth of maps, and the few that make an event.
const YEAR_MAPS: int = 25
const EVENT_MAPS: int = 3
const NEWCOMER_AGE: int = 20
## Reputation a prize brings.
const FAME: Dictionary[String, int] = {PLAYER: 6, NEWCOMER: 5, TEAM: 3, MANAGER: 5, TIER: 3, EVENT: 2}
## What the same rating is worth against the opposition of each tier.
const LEVEL: Dictionary[int, float] = {1: 0.0, 2: -0.12, 3: -0.24, 4: -0.36}
## Worth of a title (tier 1) next to rating points, and of playing a lot.
const TITLE_WORTH: float = 0.04
const MAPS_WORTH: float = 0.0004


## What a year looks like from outside: rating against the level it was played at, titles, and being there. Pure.
static func worth(line: Dictionary) -> float:
	return float(line["rating"]) + float(line["level"]) + float(line["titles"]) * TITLE_WORTH + mini(int(line["maps"]), 150) * MAPS_WORTH


## Everybody's year, the best first: {player_id, nickname, is_human, birth_day, role, organisation_id, org_name, maps, rating, level, titles, tier, worth}.
static func lines(repo: CareerRepository, year: int) -> Array[Dictionary]:
	var from := GameDate.make(year, 1, 1)
	return lines_between(repo, from, from + GameDate.DAYS_PER_YEAR - 1, YEAR_MAPS, repo.stories.titles_in(year))


## The same for any stretch of days ([param titles]: what each player's titles in it are worth).
static func lines_between(repo: CareerRepository, from: int, to: int, least_maps: int, titles: Dictionary) -> Array[Dictionary]:
	var found := repo.stories.year_lines(from, to, least_maps)
	for line: Dictionary in found:
		var played_at := clampf(float(line["tier"]), 1.0, 4.0)
		line["level"] = lerpf(LEVEL[floori(played_at)], LEVEL[ceili(played_at)], played_at - floorf(played_at))
		line["titles"] = titles.get(str(line["player_id"]), 0.0)
		line["worth"] = worth(line)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["player_id"]) < str(b["player_id"]) if is_equal_approx(float(a["worth"]), float(b["worth"])) else float(a["worth"]) > float(b["worth"]))
	return found


## The last evening of a year: who had the best of it.
static func yearly(repo: CareerRepository, day: int, _rng: RandomNumberGenerator) -> bool:
	if GameDate.day_of_year(day) != GameDate.DAYS_PER_YEAR - 1:
		return true
	var year := GameDate.year_of(day)
	var all := lines(repo, year)
	if not _club(repo, year, day) or not _manager(repo, year, day):
		return false
	if all.is_empty():
		return true
	if not _give(repo, year, PLAYER, "", all[0], day, WorldSimulation.HEADLINE):
		return false
	var five := best_five(all)
	for line: Dictionary in five:
		if not _give(repo, year, TEAM, str(line["role"]), line, day, 0):
			return false
	if not five.is_empty() and not repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.NOTABLE, "Team of the year: %s." % ", ".join(
			five.map(func(line: Dictionary) -> String: return str(line["nickname"])))):
		return false
	var young := all.filter(func(line: Dictionary) -> bool: return GameDate.age(int(line["birth_day"]), day) <= NEWCOMER_AGE and repo.awards.first_year(str(line["player_id"]), NEWCOMER) < 0)
	if not young.is_empty() and not _give(repo, year, NEWCOMER, "", young[0] as Dictionary, day, WorldSimulation.NOTABLE):
		return false
	for tier: int in [2, 3, 4]:
		var there := all.slice(1).filter(func(line: Dictionary) -> bool: return roundi(float(line["tier"])) == tier)
		if not there.is_empty() and not _give(repo, year, TIER, str(tier), there[0] as Dictionary, day, WorldSimulation.MINOR):
			return false
	return true


## The five best with a sniper and an in-game leader among them, when there are any.
static func best_five(all: Array[Dictionary]) -> Array[Dictionary]:
	var five: Array[Dictionary] = []
	for role: String in ["sniper", "igl"]:
		for line: Dictionary in all:
			if str(line["role"]) == role:
				five.append(line)
				break
	for line: Dictionary in all:
		if five.size() >= CareerFixtures.TEAM_SIZE:
			break
		if not five.has(line) and not (["sniper", "igl"].has(str(line["role"]))):
			five.append(line)
	five.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["worth"]) > float(b["worth"]))
	return five


static func _give(repo: CareerRepository, year: int, kind: String, detail: String, line: Dictionary, day: int, importance: int) -> bool:
	var id := str(line["player_id"])
	var org_id := "" if line["organisation_id"] == null else str(line["organisation_id"])
	if not repo.awards.add(year, kind, detail, {"player_id": id, "organisation_id": org_id, "value": float(line["rating"]), "maps": int(line["maps"])}, day):
		return false
	if not repo.set_reputation(id, repo.reputation(id) + int(FAME[kind]), day):
		return false
	var human := int(line["is_human"]) == 1
	if not human and kind != TEAM and not Memories.remember(repo, id, "prize", org_id, day, title(kind, detail).to_lower()):
		return false
	if human and not repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.HEADLINE, "You are in the %s!" % title(kind, detail).to_lower() if kind == TEAM
			else "You are the %s, with a %.2f rating over %d maps!" % [title(kind, detail).to_lower(), float(line["rating"]), int(line["maps"])], id, org_id, id):
		return false
	return importance == 0 or repo.add_news(day, WorldSimulation.NEWS_SEASON, mini(importance, WorldSimulation.NOTABLE) if human else importance, "%s: %s of %s, with a %.2f rating over %d maps." % [
		title(kind, detail), line["nickname"], line["org_name"] if line["org_name"] != null else "no club", float(line["rating"]), int(line["maps"])], id, org_id)


static func title(kind: String, detail: String) -> String:
	return "%s of tier %s" % [NAMES[TIER], detail] if kind == TIER else NAMES[kind]


## The club at the top of the world ranking.
static func _club(repo: CareerRepository, year: int, day: int) -> bool:
	var ranking := repo.circuit.ranking()
	if ranking.is_empty():
		return true
	var id := str(ranking[0]["organisation_id"])
	return repo.awards.add(year, CLUB, "", {"organisation_id": id, "value": float(ranking[0]["points"])}, day) and repo.add_news(day, WorldSimulation.NEWS_SEASON,
		WorldSimulation.NOTABLE, "Club of the year: %s, the best in the world ranking." % ranking[0]["name"], "", id)


## The manager whose team climbed furthest: places at the top are harder to win than those below.
static func _manager(repo: CareerRepository, year: int, day: int) -> bool:
	var before := repo.circuit.positions_at(GameDate.make(year, 1, 1) + 60)
	var leaders := ManagerDecisions.leaders(repo)
	var best: Dictionary = {}
	var highest := 0.0
	for entry: Dictionary in repo.circuit.ranking():
		var id := str(entry["organisation_id"])
		var leader: Dictionary = leaders.get(id, {})
		if leader.is_empty() or bool(leader["caretaker"]) or not before.has(id):
			continue
		var gain := climb(before[id], int(entry["position"]))
		if gain > highest:
			highest = gain
			best = {"leader": leader, "org": entry, "from": before[id]}
	if best.is_empty():
		return true
	var leader := best["leader"] as Dictionary
	var org := best["org"] as Dictionary
	var human := bool(leader["is_human"])
	return repo.awards.add(year, MANAGER, "", {"staff_id": str(leader["id"]), "organisation_id": str(org["organisation_id"]), "value": highest}, day) \
		and repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.HEADLINE if human else WorldSimulation.NOTABLE, "Manager of the year: %s, who took %s from %s to %s in the world." % [
			leader["name"], org["name"], WorldSeasons.ordinal(int(best["from"])), WorldSeasons.ordinal(int(org["position"]))], "", str(org["organisation_id"]), str(leader["id"]) if human else "")


## How much a climb in the world ranking is worth. Pure.
static func climb(from: int, to: int) -> float:
	return log(float(maxi(from, 1)) + 2.0) - log(float(maxi(to, 1)) + 2.0)


## After an event: its best player, looked for in the two best teams.
static func after_event(repo: CareerRepository, competition_id: String, year: int, name: String, tier: int, table: Array[Dictionary], day: int) -> bool:
	var finalists: Array[String] = []
	for row: Dictionary in table.slice(0, 2):
		finalists.append(str(row["organisation_id"]))
	var best: Dictionary = {}
	for line: Dictionary in repo.stories.event_lines(competition_id, year, EVENT_MAPS):
		if finalists.has(str(line["organisation_id"])):
			best = line
			break
	if best.is_empty():
		return true
	var id := str(best["player_id"])
	var org_id := str(best["organisation_id"])
	var human := int(best["is_human"]) == 1
	if not repo.awards.add(year, EVENT, competition_id, {"player_id": id, "organisation_id": org_id, "value": float(best["rating"]), "maps": int(best["maps"])}, day) \
			or not repo.set_reputation(id, repo.reputation(id) + int(FAME[EVENT]), day):
		return false
	if not human and not Memories.remember(repo, id, "prize", org_id, day, "most valuable player of the %s" % name):
		return false
	return repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.HEADLINE if human else (WorldSimulation.NOTABLE if tier == 1 else WorldSimulation.MINOR),
		("You are the most valuable player of the %s, with a %.2f rating!" % [name, float(best["rating"])]) if human
		else "%s is the most valuable player of the %s, with a %.2f rating." % [best["nickname"], name, float(best["rating"])], id, org_id, id if human else "")
