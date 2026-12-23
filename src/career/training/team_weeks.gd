class_name TeamWeeks
extends RefCounted
## Runs every team's work: each Monday the week is planned ([TeamPlanner]) and scrims are arranged
## between teams that want one; each day the sessions take place ([TeamSessions]) and leave their mark
## on the people in them ([PlayerCondition]): what they learn before the monthly review, how well
## they know their system and the maps, how confident and how tired they are, and sometimes an injury.
##
## A human is part of their team's week. The scrim or individual practice they play themselves
## ([method join_session]) stands as the team's result; whatever they do not play happens without
## their hands on the mouse.

const YOUNG_AGE: int = 21
## Lodging and travel per person and day of a bootcamp, by tier.
const CAMP_COST: Dictionary[int, int] = {1: 260, 2: 140, 3: 60, 4: 25}
const CAMP_DAYS: int = 6
## A camp is only for clubs whose funds cover it this many times.
const CAMP_CUSHION: int = 12
const KEEP_DAYS: int = 60
## Daily share kept of what a squad knows: maps change hands and systems go stale without work.
const MAP_FADE: float = 0.996
const SYSTEM_FADE: float = 0.993
## Share of the way to full a map played for real takes a player's knowledge of it.
const MAP_PLAYED: float = 0.035
## Days a study of an opponent stays useful.
const STUDY_DAYS: int = 10
const AHEAD_DAYS: int = 35


static func monday(day: int) -> int:
	return day - GameDate.weekday(day)


# --- Planning --------------------------------------------------------------------------------

## Gives every organisation without one a plan from [param day] to the end of the week.
static func ensure(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	if not _ensure_conditions(repo, day):
		return false
	var start := monday(day)
	var planned := repo.team.weeks(start)
	var missing: Array[Dictionary] = []
	for entry: Dictionary in repo.organisations():
		if not planned.has((entry["organisation"] as CareerRecords.OrganisationRecord).id):
			missing.append(entry)
	if missing.is_empty():
		return true
	if not repo.team.prune(day - KEEP_DAYS):
		return false
	var club := _Clubs.read(repo)
	var knowledge := repo.team.map_knowledge()
	var conditions := repo.team.conditions()
	var camps := repo.team.last_bootcamps()
	var last_matches := repo.team.last_match_days(day)
	var bonds := repo.relationships()
	var matches := _match_days(repo, day)
	var last_week := repo.team.weeks(start - 7)
	var scrims: Dictionary[Vector2i, Array] = {}
	for entry: Dictionary in missing:
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		var squad: Array = club.squads.get(org.id, [])
		if squad.is_empty():
			continue
		if str((last_week.get(org.id, {}) as Dictionary).get("kind", "")) == String(TeamPlanner.BOOTCAMP) \
				and not _after_camp(repo, squad, club, bonds, day):
			return false
		var now := _situation(repo, org, squad, club, conditions, knowledge, matches.get(org.id, []), day)
		now.days_since_camp = day - camps.get(org.id, -1000)
		now.last_match_ago = day - last_matches.get(org.id, -1000)
		if repo.manager.runs(org.id, HumanManager.TRAINING):
			now.orders = repo.manager.orders(org.id)
		var decision := TeamPlanner.kind_of(now)
		var kind: StringName = decision[0]
		if not repo.team.insert_week(org.id, start, kind, str(decision[1]), _average_bond(squad, bonds)):
			return false
		if kind == TeamPlanner.BOOTCAMP and (not _start_camp(repo, org, squad.size(), day) or (not now.orders.is_empty()
				and not repo.manager.set_orders(org.id, str(now.orders["intensity"]), str(now.orders["focus"]), false))):
			return false
		var next_opponent := _next_opponent(matches.get(org.id, []))
		for session: Dictionary in TeamPlanner.plan(now, kind):
			var activity: StringName = session["activity"]
			var place := Vector2i(int(session["day"]), int(session["slot"]))
			if activity == TeamSessions.SCRIM:
				(scrims.get_or_add(place, []) as Array).append([org.id, org.tier * 1000 - int(entry["reputation"])])
				continue
			if not repo.team.insert_session(org.id, place.x, place.y, activity,
					_map_to_practise(squad, knowledge) if activity == TeamSessions.MAP else "", next_opponent if activity == TeamSessions.REVIEW else ""):
				return false
	return _arrange_scrims(repo, scrims, rng)


## Pairs the teams that want a scrim at the same time, by level. The one left over works on a map.
static func _arrange_scrims(repo: CareerRepository, scrims: Dictionary[Vector2i, Array], rng: RandomNumberGenerator) -> bool:
	for place: Vector2i in scrims:
		var teams := scrims[place]
		teams.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) < int(b[1]))
		var index := rng.randi_range(0, 1) if teams.size() % 2 == 1 else 0
		if index == 1 and not repo.team.insert_session(str(teams[0][0]), place.x, place.y, TeamSessions.MAP, _any_map(rng), ""):
			return false
		while index < teams.size():
			var map_id := _any_map(rng)
			if index + 1 == teams.size():
				if not repo.team.insert_session(str(teams[index][0]), place.x, place.y, TeamSessions.MAP, map_id, ""):
					return false
			elif not repo.team.insert_session(str(teams[index][0]), place.x, place.y, TeamSessions.SCRIM, map_id, str(teams[index + 1][0])) \
					or not repo.team.insert_session(str(teams[index + 1][0]), place.x, place.y, TeamSessions.SCRIM, map_id, str(teams[index][0])):
				return false
			index += 2
	return true


static func _any_map(rng: RandomNumberGenerator) -> String:
	return CareerLeagueMatches.MAP_POOL[rng.randi() % CareerLeagueMatches.MAP_POOL.size()]


## The map to work on: the one the squad knows least, except the one it would always ban when the
## pool leaves room for that.
static func _map_to_practise(squad: Array, knowledge: Dictionary[String, Dictionary]) -> String:
	var known: Dictionary[String, float] = {}
	for map_id: String in CareerLeagueMatches.MAP_POOL:
		known[map_id] = _squad_knowledge(squad, knowledge, map_id)
	var order := CareerLeagueMatches.MAP_POOL.duplicate()
	order.sort_custom(func(a: String, b: String) -> bool: return known[a] < known[b] if known[a] != known[b] else a < b)
	return order[1 if order.size() > MapVeto.EARLY_BANS + CareerCompetitions.LEAGUE_BEST_OF else 0]


static func _squad_knowledge(squad: Array, knowledge: Dictionary[String, Dictionary], map_id: String) -> float:
	var total := 0.0
	for member: Dictionary in squad:
		total += float((knowledge.get(str(member["player_id"]), {}) as Dictionary).get(map_id, TeamStore.UNKNOWN))
	return total / maxi(squad.size(), 1)


static func _situation(repo: CareerRepository, org: CareerRecords.OrganisationRecord, squad: Array, club: _Clubs,
		conditions: Dictionary[String, Dictionary], knowledge: Dictionary[String, Dictionary], fixtures: Array, day: int) -> TeamPlanner.Situation:
	var now := TeamPlanner.Situation.new()
	now.tier = org.tier
	now.start_day = day
	now.days = 7 - GameDate.weekday(day)
	for fixture: Array in fixtures:
		if int(fixture[0]) < day + now.days:
			now.match_days.append(int(fixture[0]))
		else:
			now.next_match_in = int(fixture[0]) - day
			break
	var tired := 0.0
	var confident := 0.0
	var system := 0.0
	var young := 0.0
	var workers := 0
	for member: Dictionary in squad:
		var condition: Dictionary = conditions.get(str(member["player_id"]), {})
		confident += float(condition.get("confidence", PlayerCondition.START_BENCH))
		system += float(condition.get("understanding", TeamStore.UNKNOWN)) if str(condition.get("organisation_id", "")) == org.id else TeamStore.UNKNOWN
		young += 1.0 if GameDate.age(int(member["birth_day"]), day) <= YOUNG_AGE else 0.0
		if int(member["is_human"]) == 0:
			tired += float(condition.get("tiredness", PlayerCondition.START_TIRED))
			workers += 1
	now.tiredness = tired / maxi(workers, 1)
	now.confidence = confident / squad.size()
	now.understanding = system / squad.size()
	now.young = young / squad.size()
	var known := 0.0
	for map_id: String in CareerLeagueMatches.MAP_POOL:
		known += _squad_knowledge(squad, knowledge, map_id)
	now.map_knowledge = known / CareerLeagueMatches.MAP_POOL.size()
	now.manager = club.managers.get(org.id, {})
	var staff: Array = club.staff.get(org.id, [])
	now.care = TeamSessions.leader(TeamSessions.RECOVERY, staff)
	now.analysis = TeamSessions.leader(TeamSessions.REVIEW, staff)
	now.can_afford_camp = repo.organisation_balance(org.id) > camp_cost(org.tier, squad.size()) * CAMP_CUSHION
	return now


static func camp_cost(tier: int, people: int) -> int:
	return CAMP_COST.get(tier, CAMP_COST[4]) * people * CAMP_DAYS


static func _start_camp(repo: CareerRepository, org: CareerRecords.OrganisationRecord, people: int, day: int) -> bool:
	return repo.add_organisation_money(org.id, -camp_cost(org.tier, people), day, "expense", "Team bootcamp") \
		and repo.add_news(day, WorldSimulation.NEWS_TEAM, WorldSimulation.NOTABLE if org.tier == 1 else WorldSimulation.MINOR,
			"%s go away for a week-long bootcamp before their next match." % org.name, "", org.id)


## A week under one roof: people who suit each other come back closer, others have had enough.
static func _after_camp(repo: CareerRepository, squad: Array, club: _Clubs, bonds: Dictionary[String, int], day: int) -> bool:
	for i: int in squad.size():
		for j: int in range(i + 1, squad.size()):
			var a := str(squad[i]["player_id"])
			var b := str(squad[j]["player_id"])
			var step := roundi(CareerPeople.compatibility(club.people.get(a, {}), club.people.get(b, {})) * 3.0)
			if step != 0 and not repo.set_relationship(a, b, bonds.get(_pair(a, b), 0) + step, day):
				return false
	return true


static func _average_bond(squad: Array, bonds: Dictionary[String, int]) -> float:
	var total := 0.0
	var pairs := 0
	for i: int in squad.size():
		for j: int in range(i + 1, squad.size()):
			total += bonds.get(_pair(str(squad[i]["player_id"]), str(squad[j]["player_id"])), 0)
			pairs += 1
	return total / maxi(pairs, 1)


static func _pair(a: String, b: String) -> String:
	return "%s|%s" % [a, b] if a < b else "%s|%s" % [b, a]


## Each organisation's matches ahead: {org_id: [[day, opponent_id]]}, soonest first.
static func _match_days(repo: CareerRepository, day: int) -> Dictionary[String, Array]:
	var found: Dictionary[String, Array] = {}
	for fixture: Dictionary in repo.team.matches_between(day, day + AHEAD_DAYS):
		for side: Array in [[fixture["home_id"], fixture["away_id"]], [fixture["away_id"], fixture["home_id"]]]:
			(found.get_or_add(str(side[0]), []) as Array).append([int(fixture["scheduled_day"]), str(side[1])])
	return found


static func _next_opponent(fixtures: Array) -> String:
	return str(fixtures[0][1]) if not fixtures.is_empty() else ""


# --- The day ---------------------------------------------------------------------------------

## Everything that happened to people on [param day] outside a match: sessions, rest and what the
## day's play before it left. Run once, after the day.
static func run_day(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	if not _ensure_conditions(repo, day):
		return false
	var club := _Clubs.read(repo)
	var conditions := repo.team.conditions()
	var knowledge := repo.team.map_knowledge()
	# A day's series are played after its training, so their maps count from the next morning.
	var played := repo.team.maps_on(day - 1)
	var weeks := repo.team.weeks(monday(day))
	var busy: Dictionary[String, bool] = {}
	for fixture: Dictionary in repo.team.matches_between(day, day):
		busy[str(fixture["home_id"])] = true
		busy[str(fixture["away_id"])] = true
	var journeys: Dictionary[String, float] = {}
	if not TeamTravel.set_off(repo, club.squads, day, journeys):
		return false
	var sessions: Dictionary[String, Array] = {}
	var levels: Dictionary[String, float] = {}
	for session: Dictionary in repo.team.open_sessions(day):
		var org_id := str(session["organisation_id"])
		if busy.has(org_id):
			if not repo.team.finish_session(session, 0.0, "Called off: match day"):
				return false
			continue
		if str(session["activity"]) == String(TeamSessions.SCRIM) and session["score_for"] == null:
			if levels.is_empty():
				levels = repo.team.levels()
			if not _play_scrim(repo, session, club, conditions, levels, rng):
				return false
		(sessions.get_or_add(org_id, []) as Array).append(session)
	if not repo.team.fade_maps(MAP_FADE):
		return false
	for org_id: String in club.squads:
		if not _squad_day(repo, org_id, club, sessions.get(org_id, []), float((weeks.get(org_id, {}) as Dictionary).get("bond", 0.0)),
				conditions, knowledge, played, journeys.get(org_id, 0.0), day, rng):
			return false
	return _rest_of_the_world(repo, club, conditions, day)


static func _squad_day(repo: CareerRepository, org_id: String, club: _Clubs, sessions: Array, bond: float,
		conditions: Dictionary[String, Dictionary], knowledge: Dictionary[String, Dictionary],
		played: Dictionary[String, Dictionary], journey: float, day: int, rng: RandomNumberGenerator) -> bool:
	var squad: Array = club.squads[org_id]
	var home: Dictionary = club.clubs.get(org_id, {})
	var staff: Array = club.staff.get(org_id, [])
	var care := (TeamSessions.leader(TeamSessions.RECOVERY, staff) / 100.0 + int(home.get("wellbeing_level", 5)) / 20.0) / 2.0
	var work := 0.0
	for member: Dictionary in squad:
		work += int((club.people.get(str(member["player_id"]), {}) as Dictionary).get("professionalism", 10))
	work /= squad.size()
	var worths: Array[float] = []
	for session: Dictionary in sessions:
		var activity := StringName(str(session["activity"]))
		var worth := TeamSessions.quality(TeamSessions.leader(activity, staff), int(home.get(TeamSessions.FACILITY[activity], 5)), work, bond)
		worths.append(worth)
		if not repo.team.finish_session(session, worth, _note(session)):
			return false
	for member: Dictionary in squad:
		if not _member_day(repo, member, org_id, club, sessions, worths, care, conditions, knowledge, played, journey, day, rng):
			return false
	return true


static func _member_day(repo: CareerRepository, member: Dictionary, org_id: String, club: _Clubs, sessions: Array, worths: Array[float],
		care: float, conditions: Dictionary[String, Dictionary], knowledge: Dictionary[String, Dictionary],
		played: Dictionary[String, Dictionary], journey: float, day: int, rng: RandomNumberGenerator) -> bool:
	var id := str(member["player_id"])
	var human := int(member["is_human"]) == 1
	var age := GameDate.age(int(member["birth_day"]), day)
	var person: Dictionary = club.people.get(id, {})
	var condition := conditions[id]
	var tiredness := float(condition["tiredness"])
	var system := float(condition["understanding"]) * SYSTEM_FADE if str(condition["organisation_id"]) == org_id else TeamStore.UNKNOWN
	var maps: Dictionary = played.get(id, {})
	var known: Dictionary = knowledge.get(id, {})
	var learned: Dictionary[String, float] = {}
	var maps_played := 0
	for map_id: String in maps:
		maps_played += int(maps[map_id])
		if not map_id.is_empty():
			learned[map_id] = 1.0 - pow(1.0 - MAP_PLAYED, int(maps[map_id]))
	var load_points := maps_played * PlayerCondition.MAP_LOAD + journey
	var boost := 0.0
	var out := PlayerCondition.is_out(condition, day)
	if out and not repo.team.add_practice(id, TeamSessions.OUT, 1.0):
		return false
	for index: int in sessions.size():
		if out:
			break
		var activity := StringName(str(sessions[index]["activity"]))
		var worth := worths[index] * TeamSessions.freshness(tiredness)
		if activity == TeamSessions.SCRIM and int(member["is_substitute"]) == 1:
			worth *= TeamSessions.BENCH_SHARE
		load_points += TeamSessions.LOAD[activity]
		boost += float(PlayerCondition.CONFIDENCE_SESSION.get(activity, 0.0)) * worth
		system += (100.0 - system) * float(TeamSessions.LEARN_SYSTEM.get(activity, 0.0)) * worth
		var map_id := str(sessions[index]["map_id"])
		if TeamSessions.LEARN_MAP.has(activity) and not map_id.is_empty():
			learned[map_id] = learned.get(map_id, 0.0) + TeamSessions.LEARN_MAP[activity] * worth
		if not human and TeamSessions.TEACHES.has(activity) and not repo.team.add_practice(id, activity, worth):
			return false
	for map_id: String in learned:
		var before := float(known.get(map_id, TeamStore.UNKNOWN)) * MAP_FADE
		if not repo.team.set_map_knowledge(id, map_id, before + (100.0 - before) * minf(learned[map_id], 1.0)):
			return false
	var injury := str(condition["injury"]) if out else ""
	var out_until := int(condition["out_until"]) if out else 0
	if human:
		tiredness = 0.0
	else:
		tiredness = PlayerCondition.after_day(tiredness, PlayerCondition.felt_load(load_points, person), age, care)
		if not out and rng.randf() < PlayerCondition.injury_chance(tiredness, age, care):
			var hurt := PlayerCondition.roll_injury(tiredness, care, rng)
			injury = str(hurt["name"])
			out_until = day + 1 + int(hurt["days"])
			if not _report_injury(repo, member, org_id, injury, int(hurt["days"]), club, day + 1):
				return false
	return repo.team.set_condition(id, tiredness, PlayerCondition.confidence_after(float(condition["confidence"]), maps_played, boost),
		system, org_id, injury, out_until)


## News when it matters: a starter at the top two tiers, or anyone in the human's own team.
static func _report_injury(repo: CareerRepository, member: Dictionary, org_id: String, injury: String, days: int, club: _Clubs, day: int) -> bool:
	var own := club.human_orgs.has(org_id)
	if not own and (int(member["tier"]) > 2 or int(member["is_substitute"]) == 1):
		return true
	return repo.add_news(day, WorldSimulation.NEWS_TEAM, WorldSimulation.NOTABLE if own or days >= 14 else WorldSimulation.MINOR,
		"%s is out for about %d days with %s." % [member["nickname"], days, injury], str(member["player_id"]), org_id)


## Players without a team rest, and lose the confidence and the system they had.
static func _rest_of_the_world(repo: CareerRepository, club: _Clubs, conditions: Dictionary[String, Dictionary], day: int) -> bool:
	for id: String in conditions:
		if club.signed.has(id):
			continue
		var condition := conditions[id]
		var out := PlayerCondition.is_out(condition, day)
		if not repo.team.set_condition(id, PlayerCondition.after_day(float(condition["tiredness"]), 0.0, 23, 0.0),
				PlayerCondition.confidence_after(float(condition["confidence"]), 0, 0.0), TeamStore.UNKNOWN, "",
				str(condition["injury"]) if out else "", int(condition["out_until"]) if out else 0):
			return false
	return true


## A practice match nobody plays: its score follows both teams' level and condition on the day.
static func _play_scrim(repo: CareerRepository, session: Dictionary, club: _Clubs, conditions: Dictionary[String, Dictionary],
		levels: Dictionary[String, float], rng: RandomNumberGenerator) -> bool:
	var own := str(session["organisation_id"])
	var other := str(session["partner_id"])
	var day := int(session["day"])
	var theirs: Dictionary = {}
	for candidate: Dictionary in repo.team.sessions(other, day, day):
		if int(candidate["slot"]) == int(session["slot"]):
			theirs = candidate
	if not theirs.is_empty() and theirs["score_for"] != null:
		session["score_for"] = theirs["score_against"]
		session["score_against"] = theirs["score_for"]
	else:
		var score := CareerMatchSimulator.map_score(rng, _strength(own, club, conditions, levels, day), _strength(other, club, conditions, levels, day),
			CareerLeagueMatches.MAX_ROUNDS)
		session["score_for"] = score.x
		session["score_against"] = score.y
	return repo.team.set_session_result(session, int(session["score_for"]), int(session["score_against"]), false)


static func _strength(org_id: String, club: _Clubs, conditions: Dictionary[String, Dictionary], levels: Dictionary[String, float], day: int) -> float:
	var total := 0.0
	var count := 0
	for member: Dictionary in club.squads.get(org_id, []):
		var id := str(member["player_id"])
		if int(member["is_substitute"]) == 1 or not levels.has(id):
			continue
		var condition: Dictionary = conditions.get(id, {})
		total += levels[id] + PlayerCondition.points(condition, day) + (float(condition.get("understanding", 50.0)) - 50.0) * 0.04
		count += 1
	return total / count if count > 0 else 50.0


static func _note(session: Dictionary) -> String:
	if session["score_for"] == null:
		return ""
	var own := int(session["score_for"])
	var other := int(session["score_against"])
	return "%s %d–%d" % ["Won" if own > other else "Lost", own, other]


## Gives everyone new a condition to start from.
static func _ensure_conditions(repo: CareerRepository, _day: int) -> bool:
	for found: Dictionary in repo.team.players_without_condition():
		var org_id := "" if found["organisation_id"] == null else str(found["organisation_id"])
		var confidence := PlayerCondition.START_FREE if org_id.is_empty() \
			else (PlayerCondition.START_BENCH if int(found["is_substitute"]) == 1 else PlayerCondition.START_STARTER)
		if not repo.team.set_condition(str(found["id"]), PlayerCondition.START_TIRED, confidence,
				TeamStore.UNKNOWN if org_id.is_empty() else 50.0, org_id, "", 0):
			return false
	return true


# --- The human's part ------------------------------------------------------------------------

## Today's session of [param activity] in the human's team that they have not played yet, or {}.
static func session_to_play(repo: CareerRepository, player_id: String, activity: StringName) -> Dictionary:
	var contract := repo.active_contract(player_id)
	if contract == null:
		return {}
	var today := repo.current_day()
	for session: Dictionary in repo.team.sessions(contract.organisation_id, today, today):
		if str(session["activity"]) == String(activity) and int(session["played"]) == 0 and session["quality"] == null:
			return session
	return {}


## Makes a session the human played the team's own: a scrim against the arranged partner, or a drill
## on a day of individual practice. Returns {ok, text} (text "" when it was not part of the week).
static func join_session(repo: CareerRepository, player_id: String, result: TrainingResult) -> Dictionary:
	var scrim := result.drill_id == TrainingDrills.SCRIM
	var session := session_to_play(repo, player_id, TeamSessions.SCRIM if scrim else TeamSessions.INDIVIDUAL)
	if session.is_empty() or (scrim and str(result.metrics.get("opponent", "")) != str(session["partner_name"])):
		return {"ok": true, "text": ""}
	if not scrim:
		return {"ok": repo.team.set_session_result(session, -1, -1, true), "text": "counts as your team's individual practice"}
	var own := int(result.metrics.get("score_for", 0))
	var other := int(result.metrics.get("score_against", 0))
	var ok := repo.team.set_session_result(session, own, other, true)
	for theirs: Dictionary in repo.team.sessions(str(session["partner_id"]), int(session["day"]), int(session["day"])):
		if int(theirs["slot"]) == int(session["slot"]):
			ok = ok and repo.team.set_session_result(theirs, other, own, false)
	return {"ok": ok, "text": "stands as your team's scrim against %s" % session["partner_name"]}


## Everything about the clubs a planning round or a day needs, read once.
class _Clubs extends RefCounted:
	var clubs: Dictionary[String, Dictionary] = {}
	var squads: Dictionary[String, Array] = {}
	var signed: Dictionary[String, bool] = {}
	var human_orgs: Dictionary[String, bool] = {}
	## True staff abilities per club, and the manager's abilities and qualities.
	var staff: Dictionary[String, Array] = {}
	var managers: Dictionary[String, Dictionary] = {}
	var people: Dictionary[String, Dictionary] = {}

	static func read(repo: CareerRepository) -> _Clubs:
		var all := _Clubs.new()
		for row: Dictionary in repo.world.table_rows("club"):
			all.clubs[str(row["organisation_id"])] = row
		for member: Dictionary in repo.contracted_players():
			var org_id := str(member["organisation_id"])
			(all.squads.get_or_add(org_id, []) as Array).append(member)
			all.signed[str(member["player_id"])] = true
			if int(member["is_human"]) == 1:
				all.human_orgs[org_id] = true
		all.people = repo.people()
		var abilities := repo.world.staff_abilities(false)
		for person: Dictionary in repo.world.active_staff():
			if person["organisation_id"] == null:
				continue
			var org_id := str(person["organisation_id"])
			var values: Dictionary = abilities.get(str(person["id"]), {})
			(all.staff.get_or_add(org_id, []) as Array).append(values)
			# Without a manager the coach runs the week.
			if str(person["current_job"]) == String(StaffCatalog.MANAGER) or (str(person["current_job"]) == "coach" and not all.managers.has(org_id)):
				all.managers[org_id] = ManagerDecisions.leader_from(person, values)
		return all
