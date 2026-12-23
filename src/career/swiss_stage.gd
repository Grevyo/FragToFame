class_name SwissStage
extends RefCounted
## A Swiss stage: every round teams meet others with the same record, until they have won or lost
## enough. Half the field goes through. Fields of 16, 32, 48 or 64 play to three wins or three defeats;
## other multiples of four play to two. Pure rules, worked out from the seeds and the stored series.

const MIN_TEAMS: int = 8


## How many of [param teams] a Swiss stage can take so that every round has an opponent for everyone.
static func takes(teams: int) -> int:
	return teams - teams % 4 if teams >= MIN_TEAMS else 0


## Wins that take a team through; as many defeats send it out.
static func target(teams: int) -> int:
	return 3 if teams % 16 == 0 else 2


static func round_count(teams: int) -> int:
	return target(teams) * 2 - 1


## Standings: [method CareerCompetitions.standings] rows, best first, with `rivals` (how the opponents
## did: their wins less their defeats) and `status` ("through", "out" or "").
static func table(entrants: Array[Dictionary], fixtures: Array[Dictionary]) -> Array[Dictionary]:
	var rows := CareerCompetitions.standings(entrants, fixtures)
	var needed := target(entrants.size())
	var seeds: Dictionary[String, int] = {}
	var balance: Dictionary[String, int] = {}
	for index: int in entrants.size():
		seeds[str(entrants[index]["organisation_id"])] = index
	for row: Dictionary in rows:
		balance[str(row["organisation_id"])] = int(row["won"]) - int(row["lost"])
	var met := _opponents(fixtures)
	for row: Dictionary in rows:
		var rivals := 0
		for rival: String in met.get(str(row["organisation_id"]), []):
			rivals += balance[rival]
		row["rivals"] = rivals
		row["status"] = "through" if int(row["won"]) >= needed else ("out" if int(row["lost"]) >= needed else "")
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["won"] != b["won"]:
			return a["won"] > b["won"]
		if a["lost"] != b["lost"]:
			return a["lost"] < b["lost"]
		if a["rivals"] != b["rivals"]:
			return a["rivals"] > b["rivals"]
		return seeds[str(a["organisation_id"])] < seeds[str(b["organisation_id"])])
	return rows


## The next round's series: {home, away, length} with the season column that says how long it is. The
## first round sets the top half of the seeds against the bottom half. Later the best of each record
## meets the worst of it, and nobody meets the same team twice while that can be avoided. A series
## that can send a team through or out is as long as one in the knockout.
static func next_pairs(entrants: Array[Dictionary], fixtures: Array[Dictionary]) -> Array[Dictionary]:
	var pairs: Array[Dictionary] = []
	if fixtures.is_empty():
		@warning_ignore("integer_division")
		var half := entrants.size() / 2
		for index: int in half:
			pairs.append({"home": str(entrants[index]["organisation_id"]), "away": str(entrants[index + half]["organisation_id"]),
				"length": "opening_length"})
		return pairs
	var last_step := target(entrants.size()) - 1
	var met := _opponents(fixtures)
	var by_wins: Dictionary[int, Array] = {}
	for row: Dictionary in table(entrants, fixtures):
		if str(row["status"]).is_empty():
			by_wins.get_or_add(int(row["won"]), []).append(row)
	for wins: int in by_wins:
		var level: Array = by_wins[wins]
		var decides := wins == last_step or int((level[0] as Dictionary)["lost"]) == last_step
		var ids: Array[String] = []
		for row: Dictionary in level:
			ids.append(str(row["organisation_id"]))
		var drawn := _pair_up(ids, met)
		if drawn.is_empty():
			drawn = _pair_up(ids, {} as Dictionary[String, Array])
		for pair: Array in drawn:
			pairs.append({"home": str(pair[0]), "away": str(pair[1]), "length": "series_length" if decides else "opening_length"})
	return pairs


## [] when somebody would have to meet a team again.
static func _pair_up(ids: Array[String], met: Dictionary[String, Array]) -> Array[Array]:
	if ids.size() < 2:
		return []
	var first := ids[0]
	for index: int in range(ids.size() - 1, 0, -1):
		if (met.get(first, []) as Array).has(ids[index]):
			continue
		var pair: Array[Array] = [[first, ids[index]]]
		if ids.size() == 2:
			return pair
		var others := ids.duplicate()
		others.remove_at(index)
		others.remove_at(0)
		var rest := _pair_up(others, met)
		if not rest.is_empty():
			return pair + rest
	return []


static func _opponents(fixtures: Array[Dictionary]) -> Dictionary[String, Array]:
	var met: Dictionary[String, Array] = {}
	for fixture: Dictionary in fixtures:
		met.get_or_add(str(fixture["home_id"]), []).append(str(fixture["away_id"]))
		met.get_or_add(str(fixture["away_id"]), []).append(str(fixture["home_id"]))
	return met
