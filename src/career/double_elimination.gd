class_name DoubleElimination
extends RefCounted
## Double elimination: who loses drops to the lower bracket and is out after a second defeat. The two
## brackets move on together, a step at a time; the winner of each meets in one grand final. Groups of
## four are played the same way without a final: the winners of both brackets go on. Pure rules, worked
## out from the seeds and the stored series, whose round numbers are the steps.

const UPPER: String = "upper"
const LOWER: String = "lower"
const FINAL: String = "final"
## Steps of a group of four.
const GROUP_STEPS: int = 3


static func step_count(teams: int) -> int:
	return CareerCups.round_count(teams) * 2


## {matches: [{step, part, home, away}] drawn so far without byes, next: {step, pairs: [[home, away]]} still to be
## booked, champion: "" until known, eliminated: {org_id: step they went out in}}. [param group]: a group of four.
static func play(seeded: Array[String], fixtures: Array[Dictionary], group: bool = false) -> Dictionary:
	var by_pair := CareerCups.by_pair(fixtures)
	var last := GROUP_STEPS if group else step_count(seeded.size())
	var upper := CareerCups.slots(seeded)
	var lower: Array[String] = []
	var dropped: Array[String] = []
	var matches: Array[Dictionary] = []
	var to_book: Array[Array] = []
	var eliminated: Dictionary[String, int] = {}
	var champion := ""
	for step: int in range(1, last + 1):
		var drawn := _draw(step, last, group, upper, lower, dropped)
		var waiting := false
		var winners: Dictionary[String, Array] = {UPPER: [] as Array[String], LOWER: [] as Array[String], FINAL: [] as Array[String]}
		var losers: Array[String] = []
		for pair: Dictionary in drawn:
			var home := str(pair["home"])
			var away := str(pair["away"])
			var part := str(pair["part"])
			if home.is_empty() or away.is_empty():
				winners[part].append(away if home.is_empty() else home)
				if part == UPPER:
					losers.append("")
				continue
			matches.append(pair)
			var fixture: Dictionary = by_pair.get(CareerCups.pair_key(step, home, away), {})
			if fixture.is_empty():
				to_book.append([home, away])
			if fixture.is_empty() or fixture["home_maps"] == null:
				waiting = true
				continue
			var home_won := int(fixture["home_maps"]) > int(fixture["away_maps"])
			if str(fixture["home_id"]) != home:
				home_won = not home_won
			winners[part].append(home if home_won else away)
			var loser := away if home_won else home
			if part == UPPER:
				losers.append(loser)
			else:
				eliminated[loser] = step
		if waiting:
			return {"matches": matches, "next": {"step": step, "pairs": to_book}, "champion": "", "eliminated": eliminated}
		if not winners[UPPER].is_empty():
			upper.assign(winners[UPPER])
			dropped = losers
		if not winners[LOWER].is_empty():
			lower.assign(winners[LOWER])
		if not winners[FINAL].is_empty():
			champion = str(winners[FINAL][0])
	return {"matches": matches, "next": {}, "champion": champion, "eliminated": eliminated}


## The series of a step, byes ("") included. The upper bracket plays in the first step and the even
## ones. The lower bracket plays from the second on: among itself in even steps, against the losers who
## just dropped down in odd ones (the first time crossed over, so nobody meets the same team at once).
static func _draw(step: int, last: int, group: bool, upper: Array[String], lower: Array[String], dropped: Array[String]) -> Array[Dictionary]:
	var drawn: Array[Dictionary] = []
	if step == last and not group:
		drawn.append({"step": step, "part": FINAL, "home": upper[0], "away": lower[0]})
		return drawn
	if step == 1 or step % 2 == 0:
		_pair_neighbours(drawn, step, UPPER, upper)
	if step % 2 == 0:
		_pair_neighbours(drawn, step, LOWER, dropped if step == 2 else lower)
	elif step > 1:
		var crossed := step % 4 == 3
		for index: int in lower.size():
			drawn.append({"step": step, "part": LOWER, "home": dropped[dropped.size() - 1 - index if crossed else index], "away": lower[index]})
	return drawn


static func _pair_neighbours(drawn: Array[Dictionary], step: int, part: String, teams: Array[String]) -> void:
	for index: int in range(0, teams.size() - 1, 2):
		drawn.append({"step": step, "part": part, "home": teams[index], "away": teams[index + 1]})


## "Upper bracket, semi-finals", "Lower bracket, round 2", "Lower bracket final", "Grand final".
static func part_name(step: int, part: String, teams: int) -> String:
	var last := step_count(teams)
	if part == FINAL:
		return "Grand final"
	if part == LOWER:
		return "Lower bracket final" if step == last - 1 else "Lower bracket, round %d" % (step - 1)
	@warning_ignore("integer_division")
	var upper_round := step / 2 + 1
	return "Upper bracket final" if step == last - 2 else "Upper bracket, %s" % CareerCups.round_name(upper_round, teams).to_lower()
