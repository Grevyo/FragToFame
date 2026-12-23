class_name CareerCompetitions
extends RefCounted
## Runs the season calendar from the definitions in a career. Leagues publish their fixture list a
## month ahead, cups are drawn two weeks ahead (later when they wait for a qualifier), and once a
## round is played the next one follows ([CompetitionStages]) until [WorldSeasons] closes the season.
##
## Who plays: a league takes its tier and above, then the best of the tiers below, and leaves out
## teams already busy in a higher league. A cup takes those who earned a place in another
## competition, then the best of the world ranking. A ladder takes everyone.
## The calendar and its series belong to the career host and have no dependency on an FPS scene.

const MIN_LEAGUE_TEAMS: int = 4
const MIN_CUP_TEAMS: int = 4
const DAYS_BETWEEN_ROUNDS: int = 7
const LEAGUE_NOTICE: int = 31
const CUP_NOTICE: int = 14
## A cup is drawn this many days ahead even when a competition leading into it is not over.
const LAST_DRAW: int = 3
## Days teams get to travel to a league's playoffs.
const PLAYOFF_NOTICE: int = 4
## Days a series may be put off past its round when a team is busy all through it.
const MOST_DELAY: int = 7
## Leagues that start within this many days of each other are played side by side.
const SIDE_BY_SIDE: int = 45


## Every morning: the ranking on Mondays, rounds and seasons that ended, then what is published.
static func daily(repo: CareerRepository, day: int) -> bool:
	return WorldRankings.ensure(repo, day) and advance(repo, day) and publish_due(repo, day)


static func start_of(competition: CareerRecords.CompetitionRecord, year: int) -> int:
	return GameDate.make(year, competition.start_month, competition.start_day)


## Publishes every season whose notice has come.
static func publish_due(repo: CareerRepository, day: int) -> bool:
	return repo.transaction(func() -> bool:
		if not WorldRankings.ensure(repo, day):
			return false
		# Leagues starting on the same day take turns through the week.
		var order: Dictionary[int, int] = {}
		for competition: CareerRecords.CompetitionRecord in repo.competitions():
			var league := competition.kind == "league"
			for year: int in [GameDate.year_of(day), GameDate.year_of(day) + 1]:
				var start := start_of(competition, year)
				if league:
					order[start] = order.get(start, -1) + 1
				if day < start - (LEAGUE_NOTICE if league else CUP_NOTICE) or day > start or not repo.league_season(competition.id, year).is_empty():
					continue
				if not (_publish_league(repo, competition, year, start, order[start]) if league else _draw_cup(repo, competition, year, start, day)):
					return false
		return true)


static func _publish_league(repo: CareerRepository, competition: CareerRecords.CompetitionRecord, year: int, start: int, order: int) -> bool:
	var entrants := league_field(repo, competition, start)
	if entrants.size() < MIN_LEAGUE_TEAMS:
		return true
	var fixtures := round_robin(entrants, start, order, CompetitionStages.meetings(entrants.size()), competition.round_days)
	return repo.insert_league_season(competition.id, year, start, competition.opening_length, entrants, fixtures) \
		and _tell_humans(repo, competition, entrants, start)


static func _draw_cup(repo: CareerRepository, competition: CareerRecords.CompetitionRecord, year: int, start: int, day: int) -> bool:
	if day < start - LAST_DRAW and not waiting_for(repo, competition, year).is_empty():
		return true
	var seeded := cup_field(repo, competition, year)
	seeded.resize(CompetitionStages.takes(competition.format, seeded.size()))
	if seeded.size() < MIN_CUP_TEAMS:
		return true
	if not repo.insert_league_season(competition.id, year, start, competition.series_length, seeded, [] as Array[Dictionary]) \
			or not repo.insert_cup_seeds(competition.id, year, seeded):
		return false
	var season := repo.circuit.season(competition.id, year)
	var groups := CompetitionStages.groups(seeded) if competition.format == CompetitionStages.GROUPS else ([] as Array[Array])
	var ok := _draw_groups(repo, season, groups) if not groups.is_empty() \
		else _draw_next(repo, season, season_state(repo, season), start)
	return ok and _tell_humans(repo, competition, seeded, start)


## A league's entrants: its tier and above (best first), then the tiers below in order. Teams already
## in a league at that time only come in when the field would otherwise be too small to play.
static func league_field(repo: CareerRepository, competition: CareerRecords.CompetitionRecord, start_day: int) -> Array[String]:
	var busy := repo.circuit.in_a_league(start_day, SIDE_BY_SIDE)
	var entrants: Array[String] = []
	var others: Array[String] = []
	for org_id: String in repo.organisations_for(competition, start_day, 1, 4, true):
		if busy.has(org_id):
			others.append(org_id)
		elif entrants.size() < competition.team_count:
			entrants.append(org_id)
	while entrants.size() < MIN_LEAGUE_TEAMS and not others.is_empty():
		entrants.append(others.pop_back())
	return entrants


## A cup's entrants in seed order: places earned elsewhere, then the best of the ranking. An
## area's qualifier leaves out the teams that will be invited to the event it leads into anyway.
static func cup_field(repo: CareerRepository, competition: CareerRecords.CompetitionRecord, year: int) -> Array[String]:
	var start := start_of(competition, year)
	if competition.format == CompetitionStages.LADDER:
		return repo.organisations_for(competition, start, 1, 4, false)
	var field := earned_places(repo, competition, year)
	var sure := _sure_of_more(repo, competition, year)
	# From one tier above its own downwards; a small area opens up to everyone.
	var ranked := repo.organisations_for(competition, start, maxi(1, competition.tier - 1), 4, false)
	if ranked.size() < MIN_CUP_TEAMS:
		ranked = repo.organisations_for(competition, start, 1, 4, false)
	for org_id: String in ranked:
		if field.size() >= competition.team_count:
			break
		if not field.has(org_id) and not sure.has(org_id):
			field.append(org_id)
	field.resize(mini(field.size(), competition.team_count))
	var world := repo.circuit.ranking().map(func(row: Dictionary) -> String: return str(row["organisation_id"]))
	field.sort_custom(func(a: String, b: String) -> bool: return world.find(a) < world.find(b))
	return field


## Organisations that earned a place through other competitions' final tables. A place passes to
## the next team when its owner already has one.
static func earned_places(repo: CareerRepository, competition: CareerRecords.CompetitionRecord, year: int) -> Array[String]:
	var field: Array[String] = []
	for place: Dictionary in repo.circuit.places_into(competition.id):
		var left := int(place["places"])
		for row: Dictionary in repo.league_record(str(place["from_id"]), _year_before(place, competition, year)):
			if left > 0 and not field.has(str(row["organisation_id"])):
				field.append(str(row["organisation_id"]))
				left -= 1
	return field


## Names of competitions leading into this season that are under way and not decided yet.
static func waiting_for(repo: CareerRepository, competition: CareerRecords.CompetitionRecord, year: int) -> PackedStringArray:
	var names: PackedStringArray = []
	for place: Dictionary in repo.circuit.places_into(competition.id):
		var from_year := _year_before(place, competition, year)
		if not repo.league_season(str(place["from_id"]), from_year).is_empty() and repo.league_record(str(place["from_id"]), from_year).is_empty():
			names.append(str(place["name"]))
	return names


## The year of the last edition of a competition that comes before [param competition]'s own.
static func _year_before(place: Dictionary, competition: CareerRecords.CompetitionRecord, year: int) -> int:
	var same_year := GameDate.make(year, int(place["start_month"]), int(place["start_day"])) < start_of(competition, year)
	return year if same_year else year - 1


static func _sure_of_more(repo: CareerRepository, competition: CareerRecords.CompetitionRecord, year: int) -> Array[String]:
	var sure: Array[String] = []
	if competition.is_international():
		return sure
	for place: Dictionary in repo.circuit.places_from(competition.id):
		var target := repo.get_competition(str(place["to_id"]))
		var invited := target.team_count
		for other: Dictionary in repo.circuit.places_into(target.id):
			invited -= int(other["places"])
		sure.append_array(repo.organisations_for(target, start_of(target, year), 1, 4, false).slice(0, maxi(invited, 0)))
		sure.append_array(earned_places(repo, target, year))
	return sure


## A headline for a human whose organisation will play.
static func _tell_humans(repo: CareerRepository, competition: CareerRecords.CompetitionRecord, field: Array[String], start: int) -> bool:
	for human: CareerRecords.PlayerRecord in repo.human_players():
		var contract := repo.active_contract(human.id)
		if contract != null and field.has(contract.organisation_id) and not repo.add_news(repo.current_day(), WorldSimulation.NEWS_SEASON,
				WorldSimulation.NOTABLE, "Your organisation will play in the %s from %s." % [competition.name, GameDate.format(start)],
				human.id, contract.organisation_id, human.id):
			return false
	var managed := repo.manager.clubs()
	for org_id: String in managed:
		if field.has(org_id) and not repo.add_news(repo.current_day(), WorldSimulation.NEWS_SEASON, WorldSimulation.NOTABLE,
				"Your team will play in the %s from %s." % [competition.name, GameDate.format(start)], "", org_id, managed[org_id]):
			return false
	return true


# --- Rounds ----------------------------------------------------------------------------------

## The next round of every season that has nothing left to play, or its end.
static func advance(repo: CareerRepository, day: int) -> bool:
	for season: Dictionary in repo.circuit.seasons_to_advance():
		var now := season_state(repo, season)
		if bool(now["over"]):
			if not WorldSeasons.close(repo, season, now["placings"], day):
				return false
		elif not (now["next"] as Dictionary).is_empty() and not _draw_next(repo, season, now, day):
			return false
	return true


## [method CompetitionStages.state] of a stored season ([method CompetitionStore.season]).
static func season_state(repo: CareerRepository, season: Dictionary) -> Dictionary:
	return CompetitionStages.state(str(season["kind"]), str(season["format"]), _entrants(repo, season),
		repo.league_fixtures(str(season["competition_id"]), int(season["season_year"])))


## Entrants with names: in seed order for a cup.
static func _entrants(repo: CareerRepository, season: Dictionary) -> Array[Dictionary]:
	var id := str(season["competition_id"])
	var year := int(season["season_year"])
	var entrants := repo.league_entrants(id, year)
	if str(season["kind"]) == "cup":
		var seeds := repo.cup_seeds(id, year)
		entrants.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return seeds.find(str(a["organisation_id"])) < seeds.find(str(b["organisation_id"])))
	return entrants


static func _draw_groups(repo: CareerRepository, season: Dictionary, groups: Array[Array]) -> bool:
	var rounds: Array[Array] = []
	for group: Array[String] in groups:
		var pairs := pairings(group)
		for index: int in pairs.size():
			if rounds.size() <= index:
				rounds.append([] as Array[Dictionary])
			for pair: Array in pairs[index]:
				rounds[index].append({"home": pair[0], "away": pair[1], "length": "opening_length"})
	for index: int in rounds.size():
		var first_day := int(season["start_day"]) + index * int(season["round_days"])
		if not _add_round(repo, season, index + 1, rounds[index], first_day):
			return false
	return true


## Books the round that [method CompetitionStages.state] says comes next.
static func _draw_next(repo: CareerRepository, season: Dictionary, now: Dictionary, day: int) -> bool:
	var next: Dictionary = now["next"]
	var pairs: Array[Dictionary] = next["pairs"]
	var round_number := int(next["round"])
	if str(season["format"]) == CompetitionStages.LADDER and not _tell_ladder(repo, season, now, round_number - 1, day):
		return false
	var planned := int(season["start_day"]) + (round_number - 1) * int(season["round_days"])
	var notice := PLAYOFF_NOTICE if str(season["kind"]) == "league" and round_number == int(now["opening"]) + 1 else 1
	return _add_round(repo, season, round_number, pairs, planned if day <= int(season["start_day"]) else maxi(planned, day + notice))


## A new team at the top of the ladder is news, and so is who goes on to its finals.
static func _tell_ladder(repo: CareerRepository, season: Dictionary, now: Dictionary, played: int, day: int) -> bool:
	var table: Array = (now["tables"] as Array)[0]
	var leader: Dictionary = table[0]
	if played == LadderStage.ROUNDS:
		return repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.NOTABLE, "%s finish top of the %s. The best %d play its finals." % [
			leader["name"], season["name"], (now["field"] as Array).size()], "", str(leader["organisation_id"]))
	if played < 2 or played > LadderStage.ROUNDS or int(leader["moved"]) == 0:
		return true
	return repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.NOTABLE, "%s climb to the top of the %s after round %d." % [
		leader["name"], season["name"], played], "", str(leader["organisation_id"]))


## Books a round's series over its first days, avoiding days either side already plays on. When they are
## busy all round, the series waits for the first day after it that suits both.
static func _add_round(repo: CareerRepository, season: Dictionary, round_number: int, pairs: Array[Dictionary], first_day: int) -> bool:
	var room := maxi(int(season["round_days"]) - 1, 1)
	var busy := repo.circuit.match_days(first_day, first_day + room + MOST_DELAY)
	var slots := MatchTimes.spread(pairs.size(), mini(room, MatchTimes.ROUND_DAYS)) if str(season["format"]) != CompetitionStages.LADDER \
		else MatchTimes.spread(pairs.size(), room, room)
	var at_venue := int(season["at_venue"]) == 1
	var venue: Variant = repo.world.host_venue(str(season["competition_id"])).get("id") if at_venue else null
	var fixtures: Array[Dictionary] = []
	for index: int in pairs.size():
		var home := str(pairs[index]["home"])
		var away := str(pairs[index]["away"])
		var day := first_day + slots[index].x
		for shift: int in room + MOST_DELAY:
			var candidate := first_day + ((slots[index].x + shift) % room if shift < room else shift)
			if not busy.has("%s|%d" % [home, candidate]) and not busy.has("%s|%d" % [away, candidate]):
				day = candidate
				break
		busy["%s|%d" % [home, day]] = true
		busy["%s|%d" % [away, day]] = true
		fixtures.append({"round_number": round_number, "scheduled_day": day, "kick_off": slots[index].y, "home_id": home, "away_id": away,
			"venue_id": venue, "series_length": int(season[str(pairs[index]["length"])])})
	return repo.insert_league_fixtures(str(season["competition_id"]), int(season["season_year"]), fixtures)


## The circle method: every pair meets once and every team plays at most once per round. An odd field
## has a rotating bye. Returns rounds of [home, away].
static func pairings(entrants: Array[String]) -> Array[Array]:
	var rounds: Array[Array] = []
	var rotation: Array[String] = entrants.duplicate()
	if rotation.size() % 2 != 0:
		rotation.append("")
	for round_index: int in rotation.size() - 1:
		var pairs: Array[Array] = []
		@warning_ignore("integer_division")
		for pair: int in rotation.size() / 2:
			var first := rotation[pair]
			var second := rotation[rotation.size() - 1 - pair]
			if not first.is_empty() and not second.is_empty():
				pairs.append([second, first] if (round_index + pair) % 2 != 0 else [first, second])
		rounds.append(pairs)
		rotation.insert(1, rotation.pop_back())
	return rounds


## A league's fixture list: everybody meets [param times] times, at home and away in turn. Long
## calendars fit within one year of their start date. Each round is spread over a few days with
## kick-off times ([MatchTimes]); [param order] (the league's position among those that start with it)
## moves its match days along the week.
static func round_robin(entrants: Array[String], start_day: int, order: int = 0, times: int = 1, round_days: int = DAYS_BETWEEN_ROUNDS) -> Array[Dictionary]:
	var fixtures: Array[Dictionary] = []
	var once := pairings(entrants)
	var rounds := once.size() * times
	var spacing := mini(round_days, floori(float(GameDate.DAYS_PER_YEAR - 1) / maxi(rounds - 1, 1)))
	var span := mini(spacing, MatchTimes.ROUND_DAYS)
	var offset := MatchTimes.league_offset(order, spacing, GameDate.DAYS_PER_YEAR - 1 - (rounds - 1) * spacing - (span - 1))
	for round_index: int in rounds:
		var pairs := once[round_index % once.size()]
		@warning_ignore("integer_division")
		var turned := (round_index / once.size()) % 2 == 1
		var slots := MatchTimes.spread(pairs.size(), span)
		for index: int in pairs.size():
			fixtures.append({
				"round_number": round_index + 1,
				"scheduled_day": start_day + offset + round_index * spacing + slots[index].x,
				"kick_off": slots[index].y,
				"home_id": str(pairs[index][1 if turned else 0]),
				"away_id": str(pairs[index][0 if turned else 1]),
			})
	return fixtures


## Future match or simulation hosts can publish one final series score. A matching retry succeeds.
static func record_league_result(repo: CareerRepository, fixture_id: int, home_maps: int, away_maps: int) -> bool:
	return repo.transaction(func() -> bool:
		var fixture := repo.league_fixture(fixture_id)
		if fixture.is_empty() or int(fixture["scheduled_day"]) > repo.current_day():
			return false
		@warning_ignore("integer_division")
		var target := int(fixture["best_of"]) / 2 + 1
		if (mini(home_maps, away_maps) < 0 or mini(home_maps, away_maps) >= target
				or maxi(home_maps, away_maps) != target):
			return false
		if fixture["home_maps"] != null:
			return int(fixture["home_maps"]) == home_maps and int(fixture["away_maps"]) == away_maps
		return repo.store_league_score(fixture_id, home_maps, away_maps))


## Standings are derived from accepted results so a duplicate submission cannot double-count.
static func standings(entrants: Array[Dictionary], fixtures: Array[Dictionary]) -> Array[Dictionary]:
	var totals: Dictionary[String, Dictionary] = {}
	for entrant: Dictionary in entrants:
		totals[str(entrant["organisation_id"])] = entrant.merged({"won": 0, "lost": 0, "map_diff": 0})
	for fixture: Dictionary in fixtures:
		if fixture["home_maps"] == null:
			continue
		var home := totals[str(fixture["home_id"])]
		var away := totals[str(fixture["away_id"])]
		var difference := int(fixture["home_maps"]) - int(fixture["away_maps"])
		home["map_diff"] += difference
		away["map_diff"] -= difference
		if difference > 0:
			home["won"] += 1
			away["lost"] += 1
		else:
			away["won"] += 1
			home["lost"] += 1
	var table := totals.values()
	table.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["won"] != b["won"]:
			return a["won"] > b["won"]
		if a["map_diff"] != b["map_diff"]:
			return a["map_diff"] > b["map_diff"]
		return a["organisation_id"] < b["organisation_id"])
	return table
