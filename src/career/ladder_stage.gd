class_name LadderStage
extends RefCounted
## The F2F Universal Ladder: a season-long climb open to every organisation in the world. Everyone
## starts level. A win takes rating from the loser, more the higher the loser stood, and every round
## teams meet others close to them on the ladder. After the last round the best play a knockout for the
## title. Pure rules, worked out from the seeds and the stored series.

const ROUNDS: int = 18
const START_RATING: float = 1000.0
## Most rating one series can move.
const STAKES: float = 48.0
## Rating difference at which the better team is expected to win ten times as often.
const SCALE: float = 400.0
## Rounds before two teams may meet again, while others are near.
const APART: int = 5
const FINALISTS: int = 8


## Teams in the knockout at the end.
static func finalists(teams: int) -> int:
	return FINALISTS if teams >= FINALISTS * 2 else 4


## Standings: [method CareerCompetitions.standings] rows, best first, with `rating` and `moved`, the
## places gained (or lost) in the last round.
static func table(entrants: Array[Dictionary], fixtures: Array[Dictionary]) -> Array[Dictionary]:
	var last_round := 0
	for fixture: Dictionary in fixtures:
		if fixture["home_maps"] != null:
			last_round = maxi(last_round, int(fixture["round_number"]))
	var before := _ranked(entrants, fixtures.filter(func(f: Dictionary) -> bool: return int(f["round_number"]) < last_round))
	var rows := _ranked(entrants, fixtures)
	var places: Dictionary[String, int] = {}
	for index: int in before.size():
		places[str(before[index]["organisation_id"])] = index
	for index: int in rows.size():
		rows[index]["moved"] = places[str(rows[index]["organisation_id"])] - index if last_round > 1 else 0
	return rows


static func _ranked(entrants: Array[Dictionary], fixtures: Array[Dictionary]) -> Array[Dictionary]:
	var rows := CareerCompetitions.standings(entrants, fixtures)
	var ratings := ratings_after(entrants, fixtures)
	var seeds: Dictionary[String, int] = {}
	for index: int in entrants.size():
		seeds[str(entrants[index]["organisation_id"])] = index
	for row: Dictionary in rows:
		row["rating"] = ratings[str(row["organisation_id"])]
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if not is_equal_approx(a["rating"], b["rating"]):
			return a["rating"] > b["rating"]
		return seeds[str(a["organisation_id"])] < seeds[str(b["organisation_id"])])
	return rows


## Everybody's rating once the played series in [param fixtures] (in round order) are counted.
static func ratings_after(entrants: Array[Dictionary], fixtures: Array[Dictionary]) -> Dictionary[String, float]:
	var ratings: Dictionary[String, float] = {}
	for entrant: Dictionary in entrants:
		ratings[str(entrant["organisation_id"])] = START_RATING
	for fixture: Dictionary in fixtures:
		if fixture["home_maps"] == null:
			continue
		var home := str(fixture["home_id"])
		var away := str(fixture["away_id"])
		var expected := 1.0 / (1.0 + pow(10.0, (ratings[away] - ratings[home]) / SCALE))
		var change := STAKES * ((1.0 if int(fixture["home_maps"]) > int(fixture["away_maps"]) else 0.0) - expected)
		ratings[home] += change
		ratings[away] -= change
	return ratings


## The next round's series, {home, away, length}: each team, from the top, meets the nearest below it
## that it has not met lately. With an odd field the lowest team that has not sat out yet sits out.
static func next_pairs(entrants: Array[Dictionary], fixtures: Array[Dictionary], round_number: int) -> Array[Dictionary]:
	var waiting: Array[String] = []
	var played: Dictionary[String, int] = {}
	for row: Dictionary in _ranked(entrants, fixtures):
		waiting.append(str(row["organisation_id"]))
		played[str(row["organisation_id"])] = int(row["won"]) + int(row["lost"])
	if waiting.size() % 2 != 0:
		var out := waiting.size() - 1
		for index: int in range(waiting.size() - 1, -1, -1):
			if played[waiting[index]] > played[waiting[out]]:
				out = index
		waiting.remove_at(out)
	var lately: Dictionary[String, bool] = {}
	for fixture: Dictionary in fixtures:
		if round_number - int(fixture["round_number"]) <= APART:
			lately[CareerCups.pair_key(0, str(fixture["home_id"]), str(fixture["away_id"]))] = true
	var pairs: Array[Dictionary] = []
	while waiting.size() > 1:
		var first: String = waiting.pop_front()
		var choice := 0
		for index: int in waiting.size():
			if not lately.has(CareerCups.pair_key(0, first, waiting[index])):
				choice = index
				break
		var second := waiting[choice]
		waiting.remove_at(choice)
		pairs.append({"home": first if (round_number + pairs.size()) % 2 == 0 else second,
			"away": second if (round_number + pairs.size()) % 2 == 0 else first, "length": "opening_length"})
	return pairs
