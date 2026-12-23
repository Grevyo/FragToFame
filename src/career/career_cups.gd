class_name CareerCups
extends RefCounted
## Single-elimination brackets, for cups, playoffs and the knockout after a group stage. The field is
## seeded and sized to the next power of two: the top seeds get byes when it is short. Pure rules:
## who still plays whom is always worked out from the seeds and the stored series.

## Smallest power of two that holds [param teams].
static func bracket_size(teams: int) -> int:
	var size := 2
	while size < teams:
		size *= 2
	return size


## Seed numbers in bracket order: seed 1 meets the last seed, and seeds 1 and 2 can only meet in
## the final.
static func bracket_order(size: int) -> Array[int]:
	var order: Array[int] = [1]
	while order.size() < size:
		var next: Array[int] = []
		var total := order.size() * 2 + 1
		for seed: int in order:
			next.append(seed)
			next.append(total - seed)
		order = next
	return order


## Bracket slots for [param seeded] organisations ("" is a bye).
static func slots(seeded: Array[String]) -> Array[String]:
	var list: Array[String] = []
	for seed: int in bracket_order(bracket_size(seeded.size())):
		list.append(seeded[seed - 1] if seed <= seeded.size() else "")
	return list


static func round_count(teams: int) -> int:
	var rounds := 0
	var size := bracket_size(teams)
	while size > 1:
		size >>= 1
		rounds += 1
	return rounds


## "Final", "Semi-finals", "Quarter-finals", "Round of 16" ...
static func round_name(round_number: int, teams: int) -> String:
	var remaining := bracket_size(teams) >> (round_number - 1)
	match remaining:
		2:
			return "Final"
		4:
			return "Semi-finals"
		8:
			return "Quarter-finals"
	return "Round of %d" % remaining


## Works out the bracket from the stored series: {rounds: Array of Array[String] (the sides alive
## at the start of each round), champion: String, eliminated: {org_id: round lost in}}.
static func bracket(seeded: Array[String], fixtures: Array[Dictionary]) -> Dictionary:
	var found := by_pair(fixtures)
	var alive := slots(seeded)
	var rounds: Array = [alive]
	var eliminated: Dictionary[String, int] = {}
	var round_number := 1
	while alive.size() > 1:
		var next: Array[String] = []
		for pair: int in range(0, alive.size(), 2):
			next.append(_winner(alive[pair], alive[pair + 1], found.get(pair_key(round_number, alive[pair], alive[pair + 1]), {}),
				round_number, eliminated))
		if next.has("?"):
			break
		alive = next
		rounds.append(alive)
		round_number += 1
	return {"rounds": rounds, "champion": alive[0] if alive.size() == 1 else "", "eliminated": eliminated}


## The side that goes through: the other side of a bye, a decided series' winner, or "?" while
## the series is unplayed.
static func _winner(home: String, away: String, fixture: Dictionary, round_number: int, eliminated: Dictionary[String, int]) -> String:
	if home.is_empty() or away.is_empty():
		return away if home.is_empty() else home
	if fixture.is_empty() or fixture["home_maps"] == null:
		return "?"
	var home_won := int(fixture["home_maps"]) > int(fixture["away_maps"])
	if str(fixture["home_id"]) != home:
		home_won = not home_won
	eliminated[away if home_won else home] = round_number
	return home if home_won else away


## Stored series by round and teams ([method pair_key]).
static func by_pair(fixtures: Array[Dictionary]) -> Dictionary[String, Dictionary]:
	var found: Dictionary[String, Dictionary] = {}
	for fixture: Dictionary in fixtures:
		found[pair_key(int(fixture["round_number"]), str(fixture["home_id"]), str(fixture["away_id"]))] = fixture
	return found


static func pair_key(round_number: int, first: String, second: String) -> String:
	return "%d|%s|%s" % [round_number, mini_string(first, second), second if first < second else first]


static func mini_string(first: String, second: String) -> String:
	return first if first < second else second
