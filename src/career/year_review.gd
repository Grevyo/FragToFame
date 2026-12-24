class_name YearReview
extends RefCounted
## A year looked back on: what the human did in it next to the year before, and what happened in the world. Read from what the
## database keeps anyway. No scenes; the only thing written is the note on 1 January that the year is over.

const CLIMBERS: int = 5
const FEES: int = 8
const STORIES: int = 20


static func first_day(year: int) -> int:
	return GameDate.make(year, 1, 1)


## Every morning; on 1 January each human is told that they can look back.
static func daily(repo: CareerRepository, day: int, _rng: RandomNumberGenerator) -> bool:
	if day == 0 or GameDate.day_of_year(day) != 0:
		return true
	var humans: Array[String] = []
	humans.assign(repo.manager.humans().keys())
	for player: Dictionary in repo.search_players({"humans": true}):
		if not humans.has(str(player["id"])):
			humans.append(str(player["id"]))
	for human: String in humans:
		if not repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.HEADLINE, "Year %d is over. Look back on it under Year in Review." % (GameDate.year_of(day) - 1), "", "", human):
			return false
	return true


## One year of a human professional: {maps, wins, rating, kills, deaths, best (map line or {}), earned, titles}.
static func player_year(repo: CareerRepository, player_id: String, year: int, all: Array[Dictionary]) -> Dictionary:
	var from := first_day(year)
	var maps := all.filter(func(line: Dictionary) -> bool: return int(line["day"]) >= from and int(line["day"]) < from + GameDate.DAYS_PER_YEAR)
	var counts := OwnStatistics.total(maps)
	return {"maps": maps.size(), "wins": OwnStatistics.wins(maps), "rating": OwnStatistics.rating(maps), "kills": int(counts["kills"]), "deaths": int(counts["deaths"]),
		"best": OwnStatistics.bests(maps).get("best", {}), "earned": int(repo.awards.earnings_of(player_id).get(year - 1, 0)),
		"titles": repo.awards.titles_of(player_id, year)}


## One year of a club: {won, lost, position (at the end, 0 unranked), before (at the start), titles}.
static func club_year(repo: CareerRepository, org_id: String, year: int) -> Dictionary:
	var from := first_day(year)
	var record := repo.awards.club_record(org_id, from, from + GameDate.DAYS_PER_YEAR - 1)
	record["before"] = int(repo.circuit.positions_at(from).get(org_id, 0))
	record["position"] = int(_at_the_end(repo, year).get(org_id, 0))
	record["titles"] = repo.awards.club_titles_of(org_id, year)
	return record


static func _at_the_end(repo: CareerRepository, year: int) -> Dictionary:
	var last := first_day(year + 1) - 1
	if repo.current_day() > last:
		return repo.circuit.positions_at(last)
	var now: Dictionary[String, int] = {}
	for row: Dictionary in repo.circuit.ranking():
		now[str(row["organisation_id"])] = int(row["position"])
	return now


## The clubs that rose most, by what each place is worth: {organisation_id, from, to}.
static func climbers(repo: CareerRepository, year: int) -> Array[Dictionary]:
	var before := repo.circuit.positions_at(first_day(year))
	var after := _at_the_end(repo, year)
	var found: Array[Dictionary] = []
	for org_id: String in after:
		if before.has(org_id) and int(after[org_id]) < int(before[org_id]):
			found.append({"organisation_id": org_id, "from": int(before[org_id]), "to": int(after[org_id])})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return SeasonAwards.climb(int(a["from"]), int(a["to"])) > SeasonAwards.climb(int(b["from"]), int(b["to"])))
	return found.slice(0, CLIMBERS)
