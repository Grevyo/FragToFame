class_name OwnStatistics
extends RefCounted
## A human professional's record, sliced: by kind of match, by period, by map, by month. Every map counts, played or simulated; what
## only the FPS can measure (shots, situations, utility) comes from the played ones. No scenes, no writes.

const ALL: String = "all"
const CLUB: String = "club"
const MATCHMAKING: String = "matchmaking"
const COUNTRY: String = "country"
const KINDS: Dictionary[String, String] = {ALL: "All matches", CLUB: "With a club", COUNTRY: "For your country", MATCHMAKING: "Matchmaking"}
const EVER: String = "ever"
const YEAR: String = "year"
const MONTH: String = "month"
const PERIODS: Dictionary[String, String] = {EVER: "Whole career", YEAR: "This year", MONTH: "Last 30 days"}
const MONTH_DAYS: int = 30


## Maps newest first: {day, map_id, competition, amateur, opponent, score, won, simulated, rating, counts, fixture_id, series_id}.
static func matches(repo: CareerRepository, player_id: String, kind: String = ALL, period: String = EVER) -> Array[Dictionary]:
	var day := repo.current_day()
	var since := 0
	if period == YEAR:
		since = day - GameDate.day_of_year(day)
	elif period == MONTH:
		since = day - MONTH_DAYS + 1
	var found: Array[Dictionary] = []
	for row: Dictionary in repo.social.map_lines(player_id, since):
		var line := _line(row, player_id)
		if kind == ALL or kind == kind_of(line):
			found.append(line)
	return found


static func kind_of(line: Dictionary) -> String:
	if bool(line["amateur"]):
		return MATCHMAKING
	return COUNTRY if str(line["competition"]).begins_with(NationsCup.NAME) else CLUB


static func _line(row: Dictionary, player_id: String) -> Dictionary:
	var simulated := int(row["simulated"]) == 1
	var counts := MatchStatistics.empty_counts()
	var home := str(row["organisation_id"]) == str(row["home_id"])
	var names: Array[String] = [str(row["home_name"]), str(row["away_name"])]
	var score := ""
	var won := int(row["won"]) == 1
	if row["setup_json"] != null:
		var setup := MatchSetup.from_dict(JSON.parse_string(str(row["setup_json"])) as Dictionary)
		if setup != null:
			home = setup.home_lineup.any(func(member: Dictionary) -> bool: return str(member["player_id"]) == player_id)
			names = [setup.home_team_name, setup.away_team_name]
	if row["result_json"] != null:
		var result := JSON.parse_string(str(row["result_json"])) as Dictionary
		var scores: Array[int] = [int(result.get("home_score", 0)), int(result.get("away_score", 0))]
		score = "%d – %d" % ([scores[0], scores[1]] if home else [scores[1], scores[0]])
		won = scores[0] > scores[1] if home else scores[1] > scores[0]
	if simulated:
		for counter: String in ["rounds", "kills", "deaths", "assists", "damage", "kast_rounds", "opening_kills", "clutch_wins"]:
			counts[counter] = int(row[counter])
	else:
		counts.merge(JSON.parse_string(str(row["counts_json"])) as Dictionary, true)
	return {"day": int(row["day"]), "map_id": str(row["map_id"]), "competition": str(row["competition"]), "amateur": str(row["competition"]) == CareerFixtures.COMPETITION,
		"opponent": names[1] if home else names[0], "score": score, "won": won, "simulated": simulated, "rating": float(row["rating"]), "counts": counts,
		"fixture_id": str(row["fixture_id"]), "series_id": -1 if row["series_id"] == null else int(row["series_id"])}


## The counters of many maps added up, with weapons, clutches and situations.
static func total(maps: Array[Dictionary]) -> Dictionary:
	var sum := MatchStatistics.empty_counts()
	for nested: String in ["weapons", "clutches", "situations"]:
		sum[nested] = {}
	for line: Dictionary in maps:
		var counts := line["counts"] as Dictionary
		for counter: String in MatchStatistics.COUNTERS:
			sum[counter] = int(sum[counter]) + int(counts.get(counter, 0))
		for nested: String in ["weapons", "clutches", "situations"]:
			var into := sum[nested] as Dictionary
			var from: Dictionary = counts.get(nested, {})
			for id: String in from:
				if not into.has(id):
					into[id] = {}
				for counter: String in from[id]:
					into[id][counter] = int((into[id] as Dictionary).get(counter, 0)) + int(from[id][counter])
	return sum


static func played(maps: Array[Dictionary]) -> Array[Dictionary]:
	return maps.filter(func(line: Dictionary) -> bool: return not bool(line["simulated"]))


## Average rating, weighed by rounds.
static func rating(maps: Array[Dictionary]) -> float:
	var sum := 0.0
	var rounds := 0
	for line: Dictionary in maps:
		var count := int((line["counts"] as Dictionary)["rounds"])
		sum += float(line["rating"]) * count
		rounds += count
	return MatchStatistics.ratio(sum, rounds)


static func wins(maps: Array[Dictionary]) -> int:
	return maps.filter(func(line: Dictionary) -> bool: return bool(line["won"])).size()


## The maps in groups, in the order they first appear: [param key] gives a map's group.
static func groups(maps: Array[Dictionary], key: Callable) -> Dictionary[String, Array]:
	var found: Dictionary[String, Array] = {}
	for line: Dictionary in maps:
		var id := str(key.call(line))
		if not found.has(id):
			var empty: Array[Dictionary] = []
			found[id] = empty
		found[id].append(line)
	return found


## {best (map line), kills (map line), streak (wins in a row)} or {} without maps.
static func bests(maps: Array[Dictionary]) -> Dictionary:
	if maps.is_empty():
		return {}
	var best := maps[0]
	var kills := maps[0]
	var streak := 0
	var longest := 0
	for line: Dictionary in maps:
		if float(line["rating"]) > float(best["rating"]):
			best = line
		if int((line["counts"] as Dictionary)["kills"]) > int((kills["counts"] as Dictionary)["kills"]):
			kills = line
		streak = streak + 1 if bool(line["won"]) else 0
		longest = maxi(longest, streak)
	return {"best": best, "kills": kills, "streak": longest}
