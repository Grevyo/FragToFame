class_name Rivalries
extends RefCounted
## Rivalries between clubs. Nobody hands them out: they grow from what two clubs have been through
## together and fade when they stop meeting. Close series, big ones and events at a venue count most, a
## one-sided history little, neighbours sooner than strangers, and harsh words in the press stoke them.
## A rivalry weighs on nerves in the match, on loyal players asked to change sides, and on what
## journalists want to know.

## Results are remembered this long, fading all the way.
const MEMORY_DAYS: int = 3 * 365
## Heat (0-100) from which people speak of rivals, and of bitter ones.
const RIVALS: int = 45
const BITTER: int = 70
## Weight of a series by its best-of.
const STAKES: Dictionary[int, float] = {1: 0.4, 3: 1.0, 5: 2.0}
const VENUE_STAKES: float = 1.4
const CLOSE: float = 1.6
const PROVOCATION: float = 0.8
const SAME_CITY: float = 1.8
const SAME_NATION: float = 1.3
## Weight at which a rivalry has reached about two thirds of its heat.
const SCALE: float = 7.0


## Heat of one pairing. [param meetings]: [method PressStore.meetings] rows between the two.
static func heat(meetings: Array[Dictionary], provocations: int, nearness: float, day: int) -> int:
	if meetings.is_empty():
		return 0
	var weight := 0.0
	var won := 0.0
	for meeting: Dictionary in meetings:
		var fresh := clampf(1.0 - float(day - int(meeting["scheduled_day"])) / MEMORY_DAYS, 0.0, 1.0)
		var stakes: float = STAKES.get(int(meeting["length"]), 1.0) * (VENUE_STAKES if int(meeting["at_venue"]) == 1 else 1.0) \
			* (CLOSE if int(meeting["close"]) == 1 and int(meeting["length"]) > 1 else 1.0) * fresh
		weight += stakes
		won += stakes if int(meeting["won"]) == 1 else 0.0
	if weight <= 0.0:
		return 0
	# Even histories burn; a club that always loses is no rival.
	var even := minf(won, weight - won) / weight * 2.0
	return clampi(roundi(100.0 * (1.0 - exp(-(weight * lerpf(0.1, 1.0, even * even) + provocations * PROVOCATION) * nearness / SCALE))), 0, 100)


static func between(repo: CareerRepository, org_id: String, other_id: String, day: int) -> int:
	var homes := repo.press.homes()
	return heat(repo.press.meetings(org_id, day - MEMORY_DAYS, other_id), repo.press.provocations(org_id, day - MEMORY_DAYS).get(other_id, 0),
		nearness(homes.get(org_id, {}), homes.get(other_id, {})), day)


## A club's rivals, fiercest first: organisation_id, name, heat, won, lost, last_day.
static func of(repo: CareerRepository, org_id: String, day: int) -> Array[Dictionary]:
	var by_other: Dictionary[String, Array] = {}
	for meeting: Dictionary in repo.press.meetings(org_id, day - MEMORY_DAYS):
		by_other.get_or_add(str(meeting["other_id"]), [] as Array[Dictionary]).append(meeting)
	var homes := repo.press.homes()
	var words := repo.press.provocations(org_id, day - MEMORY_DAYS)
	var rivals: Array[Dictionary] = []
	for other: String in by_other:
		if not homes.has(other):
			continue
		var series: Array[Dictionary] = by_other[other]
		var found := heat(series, words.get(other, 0), nearness(homes.get(org_id, {}), homes[other]), day)
		if found < RIVALS:
			continue
		var won := series.filter(func(meeting: Dictionary) -> bool: return int(meeting["won"]) == 1).size()
		var last := 0
		for meeting: Dictionary in series:
			last = maxi(last, int(meeting["scheduled_day"]))
		rivals.append({"organisation_id": other, "name": str(homes[other]["name"]), "heat": found, "won": won, "lost": series.size() - won, "last_day": last})
	rivals.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["heat"] > b["heat"])
	return rivals


static func nearness(home: Dictionary, other: Dictionary) -> float:
	if home.get("nation_id") == null or other.get("nation_id") == null:
		return 1.0
	if str(home["city_id"]) == str(other["city_id"]):
		return SAME_CITY
	return SAME_NATION if str(home["nation_id"]) == str(other["nation_id"]) else 1.0


static func describe(value: int) -> String:
	return "Bitter rivals" if value >= BITTER else ("Rivals" if value >= RIVALS else "")


## Chance (0..1) that a player turns a move to the rival down because of it: loyal people feel it most.
static func refusal(person: Dictionary, value: int) -> float:
	return clampf(value - RIVALS, 0.0, 100.0) / (100.0 - RIVALS) * int(person.get("loyalty", 10)) / 20.0
