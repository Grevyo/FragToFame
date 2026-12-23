class_name CompetitionStages
extends RefCounted
## How a competition's season unfolds, worked out from its field and its results alone. Pure rules.
##
## - A league plays a round robin: small fields meet several times, so every league lasts about as
##   long. With the `playoffs` format its best teams then play a knockout for the title.
## - A cup is a knockout. With the `groups` format the field first plays in groups, whose best two go
##   on; winners of groups meet runners-up of others.
##
## Rounds are numbered through the whole season, so the knockout starts after [method opening_rounds].

const STANDARD: String = "standard"
const PLAYOFFS: String = "playoffs"
const GROUPS: String = "groups"
## Meetings are added until a league has about this many rounds, up to [constant MAX_MEETINGS].
const LEAGUE_ROUNDS: int = 15
const MAX_MEETINGS: int = 4
const GROUP_SIZE: int = 4
const GROUP_ADVANCE: int = 2
## Leagues this big send four teams to the playoffs, smaller ones two.
const FOUR_TEAM_PLAYOFFS: int = 8


## How often two teams meet in a league of [param teams].
static func meetings(teams: int) -> int:
	@warning_ignore("integer_division")
	return clampi(LEAGUE_ROUNDS / maxi(_single_rounds(teams), 1), 1, MAX_MEETINGS)


static func group_count(teams: int) -> int:
	if teams < GROUP_SIZE * 2:
		return 0
	var count := 2
	while count * 2 * GROUP_SIZE <= teams:
		count *= 2
	return count


## Deals the seeds into groups back and forth, so every group is about as strong.
static func groups(seeded: Array[String]) -> Array[Array]:
	var dealt: Array[Array] = []
	var count := group_count(seeded.size())
	for index: int in count:
		var group: Array[String] = []
		dealt.append(group)
	for index: int in (seeded.size() if count > 0 else 0):
		@warning_ignore("integer_division")
		var turn := index / count
		var place := index % count
		dealt[place if turn % 2 == 0 else count - 1 - place].append(seeded[index])
	return dealt


## Rounds played before the knockout (0 for a plain cup).
static func opening_rounds(kind: String, format: String, teams: int) -> int:
	if kind == "league":
		return _single_rounds(teams) * meetings(teams)
	var count := group_count(teams) if format == GROUPS else 0
	return _single_rounds(ceili(float(teams) / count)) if count > 0 else 0


## Teams in the knockout (0 for a plain league).
static func knockout_size(kind: String, format: String, teams: int) -> int:
	if kind == "league":
		return (4 if teams >= FOUR_TEAM_PLAYOFFS else 2) if format == PLAYOFFS else 0
	var count := group_count(teams) if format == GROUPS else 0
	return count * GROUP_ADVANCE if count > 0 else teams


## "Round 3", "Group stage", "Semi-finals", "Final" ...
static func round_name(kind: String, format: String, teams: int, round_number: int) -> String:
	var opening := opening_rounds(kind, format, teams)
	if round_number > opening:
		return CareerCups.round_name(round_number - opening, knockout_size(kind, format, teams))
	return "Group stage, round %d" % round_number if kind == "cup" else "Round %d" % round_number


## Where a season stands. [param entrants]: {organisation_id, name} rows, for a cup in seed order.
## Returns {opening: rounds before the knockout, tables: standings of the league or of each group,
## opening_done: bool, field: Array[String] the knockout's seeds ([] until known), bracket:
## [method CareerCups.bracket] of the knockout ({} before it), over: bool, placings: final order
## with won, lost, map_diff and finish in words ([] until over)}.
static func state(kind: String, format: String, entrants: Array[Dictionary], fixtures: Array[Dictionary]) -> Dictionary:
	var seeded: Array[String] = []
	for entrant: Dictionary in entrants:
		seeded.append(str(entrant["organisation_id"]))
	var opening := opening_rounds(kind, format, seeded.size())
	var opening_fixtures: Array[Dictionary] = []
	var knockout: Array[Dictionary] = []
	for fixture: Dictionary in fixtures:
		var round_number := int(fixture["round_number"])
		if round_number <= opening:
			opening_fixtures.append(fixture)
		else:
			knockout.append(fixture.merged({"round_number": round_number - opening}, true))
	var tables := _tables(kind, entrants, seeded, opening_fixtures) if opening > 0 else ([] as Array[Array])
	var done := opening == 0 or (not opening_fixtures.is_empty() and opening_fixtures.all(func(fixture: Dictionary) -> bool:
		return fixture["home_maps"] != null))
	var found := {"opening": opening, "tables": tables, "opening_done": done, "field": [] as Array[String], "bracket": {},
		"over": false, "placings": [] as Array[Dictionary]}
	if not done:
		return found
	if knockout_size(kind, format, seeded.size()) == 0:
		found["over"] = true
		found["placings"] = tables[0]
		return found
	var field := _knockout_field(kind, format, seeded, tables)
	var bracket := CareerCups.bracket(field, knockout)
	found["field"] = field
	found["bracket"] = bracket
	if not str(bracket["champion"]).is_empty():
		found["over"] = true
		found["placings"] = _placings(entrants, seeded, fixtures, tables, field, bracket)
	return found


static func _single_rounds(teams: int) -> int:
	return maxi(teams - 1 + teams % 2, 0)


static func _tables(kind: String, entrants: Array[Dictionary], seeded: Array[String], fixtures: Array[Dictionary]) -> Array[Array]:
	if kind == "league":
		return [CareerCompetitions.standings(entrants, fixtures)]
	var tables: Array[Array] = []
	for group: Array[String] in groups(seeded):
		var members: Array[Dictionary] = []
		for org_id: String in group:
			members.append(entrants[seeded.find(org_id)])
		var own: Array[Dictionary] = []
		for fixture: Dictionary in fixtures:
			if group.has(str(fixture["home_id"])):
				own.append(fixture)
		tables.append(CareerCompetitions.standings(members, own))
	return tables


## The knockout's seeds. Group winners come first; each then meets the runner-up of another group.
static func _knockout_field(kind: String, format: String, seeded: Array[String], tables: Array[Array]) -> Array[String]:
	if tables.is_empty():
		return seeded
	var field: Array[String] = []
	if kind == "league":
		for index: int in knockout_size(kind, format, seeded.size()):
			field.append(str(tables[0][index]["organisation_id"]))
		return field
	for table: Array in tables:
		field.append(str(table[0]["organisation_id"]))
	# Seed i meets seed 2n+1-i, so runners-up are listed backwards, one group along.
	for index: int in range(tables.size() - 1, -1, -1):
		field.append(str(tables[(index + 1) % tables.size()][1]["organisation_id"]))
	return field


static func _placings(entrants: Array[Dictionary], seeded: Array[String], fixtures: Array[Dictionary], tables: Array[Array],
		field: Array[String], bracket: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = CareerCompetitions.standings(entrants, fixtures)
	var champion := str(bracket["champion"])
	var eliminated: Dictionary = bracket["eliminated"]
	var last_round := CareerCups.round_count(field.size())
	for row: Dictionary in rows:
		var org_id := str(row["organisation_id"])
		row["_seed"] = seeded.find(org_id)
		row["_out"] = 99 if org_id == champion else int(eliminated.get(org_id, 0))
		row["_place"] = 0
		for table: Array in tables:
			for place: int in table.size():
				if str(table[place]["organisation_id"]) == org_id:
					row["_place"] = place
		if org_id == champion:
			row["finish"] = "won"
		elif int(row["_out"]) == last_round:
			row["finish"] = "reached the final"
		elif int(row["_out"]) > 0:
			row["finish"] = "went out in the %s" % CareerCups.round_name(int(row["_out"]), field.size()).to_lower()
		elif tables.size() > 1:
			row["finish"] = "went out in the group stage"
	var one_table := tables.size() == 1
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["_out"] != b["_out"]:
			return a["_out"] > b["_out"]
		if a["_place"] != b["_place"] and (one_table or int(a["_out"]) == 0):
			return a["_place"] < b["_place"]
		if a["won"] != b["won"]:
			return a["won"] > b["won"]
		if a["map_diff"] != b["map_diff"]:
			return a["map_diff"] > b["map_diff"]
		return a["_seed"] < b["_seed"])
	return rows
