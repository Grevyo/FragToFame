class_name NationsCup
extends RefCounted
## The Nations Cup, every year in the two fortnights without club matches: qualifying in late June, the finals before New Year. The
## better half of the field is at the finals already; the others play groups for the remaining places. The finals are groups of four,
## then knockout to a best of five. AI nations play through the same [MatchEngine] as everybody; a human in the five plays their
## country's maps themself ([CareerFixtures]). Nations earn points for whom they beat, players a name, and those who win together get closer.

const NAME: String = "Nations Cup"
const QUALIFYING: String = "qualifying"
const FINALS: String = "finals"
const GROUP: String = "group"
const QUARTER: String = "quarter"
const SEMI: String = "semi"
const FINAL: String = "final"
const STAGE_NAMES: Dictionary[String, String] = {QUALIFYING: "Qualifying", GROUP: "Group", QUARTER: "Quarter-final", SEMI: "Semi-final", FINAL: "Final"}
const RESULTS: Dictionary[String, String] = {"": "Taking part", QUALIFYING: "Out in qualifying", GROUP: "Out in the groups", QUARTER: "Quarter-final", SEMI: "Semi-final",
	"runner_up": "Runner-up", "winner": "Champions"}
## Days of the year (0 = 1 January): coaches are found, squads are named, matches are played.
const COACHES: int = 100
const QUALIFYING_SQUADS: int = 160
const QUALIFYING_DAYS: Array[int] = [171, 174, 177]
const FINALS_SQUADS: int = 337
const GROUP_DAYS: Array[int] = [350, 351, 353]
const KNOCKOUT_DAYS: Dictionary[String, int] = {QUARTER: 355, SEMI: 357, FINAL: 360}
## Humans have this many days to say whether they come.
const ANSWER_DAYS: int = 6
const FIELD: int = 16
const GROUP_SIZE: int = 4
const ROUNDS: Vector2i = Vector2i(8, 3)
const KICK_OFFS: Array[int] = [13 * 60, 15 * 60 + 30, 18 * 60, 20 * 60 + 30]
## Who meets whom on each match day, by the number of teams in the group.
const ROUND_ROBIN: Dictionary[int, Array] = {
	2: [[[0, 1]]],
	3: [[[0, 1]], [[1, 2]], [[2, 0]]],
	4: [[[0, 1], [2, 3]], [[0, 2], [3, 1]], [[3, 0], [1, 2]]],
}
## Points at stake in a series, more when it is the finals, and the gap in points that makes one side ten times as likely to win.
const STAKES: Dictionary[String, float] = {QUALIFYING: 28.0, FINALS: 40.0}
const POINTS_SCALE: float = 400.0
## Reputation at stake for each player of a series, before how likely the result was.
const NAME_AT_STAKE: float = 3.0
## Maps to be the most valuable player of the finals.
const MVP_MAPS: int = 4
## A rating counts more the longer somebody kept it up: half of what is above average at this many maps.
const MVP_HALF: float = 6.0


# --- The year ------------------------------------------------------------------------------------

## Every morning.
static func daily(repo: CareerRepository, day: int, _rng: RandomNumberGenerator) -> bool:
	var year := GameDate.year_of(day)
	var today := GameDate.day_of_year(day)
	if not NationTeams.offers_run_out(repo, day) or not _answers_run_out(repo, day):
		return false
	match today:
		COACHES:
			return NationTeams.ensure(repo, day) and NationTeams.find_coaches(repo, day)
		QUALIFYING_SQUADS:
			return open_year(repo, year, day)
		FINALS_SQUADS:
			return open_finals(repo, year, day)
	return today <= QUALIFYING_DAYS[0] or _move_on(repo, year, day)


static func _on(year: int, day_of_year: int) -> int:
	return (year - 1) * GameDate.DAYS_PER_YEAR + day_of_year


## The field of the year: who is at the finals already, who has to qualify, and the squads for it.
static func open_year(repo: CareerRepository, year: int, day: int) -> bool:
	if not repo.nations.entries(year).is_empty():
		return true
	if not NationTeams.ensure(repo, day):
		return false
	var pros := repo.nations.professionals(day - NationTeams.FORM_DAYS)
	var able: Array[String] = []
	for team: Dictionary in repo.nations.teams():
		if pros.get(str(team["nation_id"]), []).size() >= NationTeams.FIVE:
			able.append(str(team["nation_id"]))
	var field := field_size(able.size())
	if field == 0:
		return true
	@warning_ignore("integer_division")
	var places := field / 2 if able.size() > field else 0
	var direct := field - places
	var groups: Array[Array] = []
	groups.resize(places)
	for index: int in able.size():
		var group := ""
		if index >= direct:
			var at := snake(index - direct, places)
			groups[at].append(able[index])
			group = _letter(at)
		if index >= direct + places * GROUP_SIZE:
			continue  # More nations than qualifying has room for: the last ones stay at home.
		if not repo.nations.enter(year, able[index], index + 1, group):
			return false
	for at: int in groups.size():
		var members: Array[String] = []
		members.assign(groups[at].slice(0, GROUP_SIZE))
		for nation: String in members:
			if members.size() > 1 and not name_squad(repo, year, QUALIFYING, nation, pros[nation], day):
				return false
		if not _draw_group(repo, year, QUALIFYING, QUALIFYING, _letter(at), at, members, QUALIFYING_DAYS):
			return false
	return places == 0 or repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.NOTABLE,
		"%d nations play for %d places at the %s from %s. The squads are out." % [mini(able.size() - direct, places * GROUP_SIZE), places, NAME, GameDate.format(_on(year, QUALIFYING_DAYS[0]))])


## The finals: groups by strength, and the squads.
static func open_finals(repo: CareerRepository, year: int, day: int) -> bool:
	if not repo.nations.series_of(year, GROUP).is_empty():
		return true
	var there: Array[String] = []
	for entry: Dictionary in repo.nations.entries(year):
		if str(entry["result"]).is_empty():
			there.append(str(entry["nation_id"]))
	if there.size() < GROUP_SIZE:
		return true
	var points: Dictionary[String, float] = {}
	for team: Dictionary in repo.nations.teams():
		points[str(team["nation_id"])] = float(team["points"])
	there.sort_custom(func(a: String, b: String) -> bool: return points[a] > points[b] if points[a] != points[b] else a < b)
	var pros := repo.nations.professionals(day - NationTeams.FORM_DAYS)
	@warning_ignore("integer_division")
	var count := there.size() / GROUP_SIZE
	var groups: Array[Array] = []
	groups.resize(count)
	for index: int in there.size():
		var at := snake(index, count)
		groups[at].append(there[index])
		if not repo.nations.set_group(year, there[index], _letter(at)) or not name_squad(repo, year, FINALS, there[index], pros.get(there[index], []), day):
			return false
	for at: int in count:
		var members: Array[String] = []
		members.assign(groups[at])
		if not _draw_group(repo, year, FINALS, GROUP, _letter(at), at, members, GROUP_DAYS):
			return false
	return repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.NOTABLE, "The %s is drawn: %d nations, from %s. The squads are out." % [
		NAME, there.size(), GameDate.format(_on(year, GROUP_DAYS[0]))])


## How many nations play the finals when [param nations] have a full team.
static func field_size(nations: int) -> int:
	var field := FIELD
	while field > nations:
		@warning_ignore("integer_division")
		field = field / 2
	return field if field >= GROUP_SIZE else 0


## The group of the [param index]th strongest: 0 1 2 3, then 3 2 1 0, and so on.
static func snake(index: int, groups: int) -> int:
	@warning_ignore("integer_division")
	var row := index / groups
	return index % groups if row % 2 == 0 else groups - 1 - index % groups


static func _letter(at: int) -> String:
	return String.chr("A".unicode_at(0) + at)


static func _draw_group(repo: CareerRepository, year: int, event: String, stage: String, group: String, slot: int, members: Array[String], days: Array[int]) -> bool:
	if members.size() < 2:
		return true
	var rounds: Array = ROUND_ROBIN[members.size()]
	for round_index: int in rounds.size():
		for pair: int in (rounds[round_index] as Array).size():
			var two: Array = rounds[round_index][pair]
			if not repo.nations.add_series({"year": year, "event": event, "stage": stage, "grp": group, "slot": slot * 10 + round_index * 2 + pair,
					"day": _on(year, days[round_index]), "kick_off": KICK_OFFS[(slot + pair * 2) % KICK_OFFS.size()],
					"best_of": 1 if members.size() == GROUP_SIZE else 3, "home_id": members[int(two[0])], "away_id": members[int(two[1])]}):
				return false
	return true


# --- Squads --------------------------------------------------------------------------------------

## The coach names a squad. A human in it is asked first; whoever was left out after playing last time feels it.
static func name_squad(repo: CareerRepository, year: int, event: String, nation: String, players: Array, day: int) -> bool:
	var before := repo.nations.latest_squad(nation)
	var last_time: Array[Dictionary] = []
	if not before.is_empty():
		last_time = repo.nations.squad(int(before["year"]), str(before["event"]), nation)
	var known: Dictionary[String, bool] = {}
	for member: Dictionary in last_time:
		known[str(member["player_id"])] = true
	var chosen: Dictionary[String, bool] = {}
	for player: Dictionary in NationTeams.choose(players, repo.nations.refused_since(year - 1)):
		var id := str(player["player_id"])
		chosen[id] = true
		var human := int(player["is_human"]) == 1
		if not repo.nations.call_up(year, event, nation, id, bool(player["starter"]), "called" if human else "in"):
			return false
		if human:
			if not repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.HEADLINE, "%s call you up for the %s. Answer on Home." % [
					CareerCatalog.nation_name(nation), title(event)], id, "", id):
				return false
		elif not known.has(id) and repo.nations.record_of(id).is_empty():
			# The first time means most to those who want most.
			if not _lift(repo, id, float(repo.person(id).get("ambition", 10)) * 0.4, day):
				return false
	for member: Dictionary in last_time:
		var id := str(member["player_id"])
		if int(member["starter"]) == 1 and int(member["is_human"]) == 0 and not chosen.has(id) and not _lift(repo, id, -float(repo.person(id).get("ego", 10)) * 0.3, day):
			return false
	return true


static func _lift(repo: CareerRepository, player_id: String, by: float, day: int) -> bool:
	return repo.set_morale(player_id, clampi(roundi(repo.morale(player_id) + by), -20, 20), day)


static func title(event: String) -> String:
	return "%s qualifying" % NAME if event == QUALIFYING else NAME


## The call-up waiting for [param player_id]: {year, event, nation_id, player_id, until}, or {}.
static func waiting(repo: CareerRepository, player_id: String) -> Dictionary:
	for call: Dictionary in repo.nations.unanswered(player_id):
		call["until"] = _on(int(call["year"]), (QUALIFYING_SQUADS if str(call["event"]) == QUALIFYING else FINALS_SQUADS) + ANSWER_DAYS)
		return call
	return {}


## A human says whether they play for their country. Returns "" or why not.
static func answer_call(repo: CareerRepository, player_id: String, yes: bool) -> String:
	var call := waiting(repo, player_id)
	if call.is_empty():
		return "There is no call-up to answer."
	var ok := repo.transaction(func() -> bool:
		return repo.nations.answer(call, "in") if yes else _stays_home(repo, call, repo.current_day()))
	return "" if ok else "That could not be saved."


static func _answers_run_out(repo: CareerRepository, day: int) -> bool:
	for call: Dictionary in repo.nations.unanswered():
		if day > int(waiting(repo, str(call["player_id"]))["until"]) and not _stays_home(repo, call, day):
			return false
	return true


## Somebody else goes, and plays if they are better than those on the bench.
static func _stays_home(repo: CareerRepository, call: Dictionary, day: int) -> bool:
	var year := int(call["year"])
	var event := str(call["event"])
	var nation := str(call["nation_id"])
	if not repo.nations.answer(call, "refused"):
		return false
	var there: Dictionary[String, bool] = {}
	for member: Dictionary in repo.nations.squad(year, event, nation, true):
		there[str(member["player_id"])] = true
	var others: Array = repo.nations.professionals(day - NationTeams.FORM_DAYS).get(nation, []).filter(func(player: Dictionary) -> bool:
		return not there.has(str(player["player_id"])) and int(player["is_human"]) == 0)
	var next := NationTeams.choose(others, repo.nations.refused_since(year - 1), 1)
	if not next.is_empty() and not repo.nations.call_up(year, event, nation, str(next[0]["player_id"]), false, "in"):
		return false
	return _fill_five(repo, year, event, nation)


## Five start, whoever is missing.
static func _fill_five(repo: CareerRepository, year: int, event: String, nation: String) -> bool:
	var squad := repo.nations.squad(year, event, nation)
	var starting := squad.filter(func(member: Dictionary) -> bool: return int(member["starter"]) == 1).size()
	for member: Dictionary in squad:
		if starting >= NationTeams.FIVE:
			break
		if int(member["starter"]) == 0:
			starting += 1
			if not repo.nations.set_starter(year, event, nation, str(member["player_id"]), true):
				return false
	return true


## The squad a human coach can still change: {year, event}, or {}. It is fixed once its first match is played.
static func open_squad(repo: CareerRepository, nation: String) -> Dictionary:
	var latest := repo.nations.latest_squad(nation)
	if latest.is_empty():
		return {}
	var first := _on(int(latest["year"]), QUALIFYING_DAYS[0] if str(latest["event"]) == QUALIFYING else GROUP_DAYS[0])
	return latest if Vector2i(first, KICK_OFFS[0]) > repo.now() else {}


## A human coach takes [param into] along instead of [param out_of]. Returns "" or why not.
static func swap(repo: CareerRepository, staff_id: String, out_of: String, into: String) -> String:
	var nation := repo.nations.coached_by(staff_id)
	var open := open_squad(repo, nation) if not nation.is_empty() else {}
	if open.is_empty():
		return "The squad cannot be changed now."
	var year := int(open["year"])
	var event := str(open["event"])
	var squad := repo.nations.squad(year, event, nation, true)
	var leaving := squad.filter(func(member: Dictionary) -> bool: return str(member["player_id"]) == out_of and str(member["status"]) != "refused")
	var pros: Array = repo.nations.professionals(repo.current_day()).get(nation, [])
	var coming: Array = pros.filter(func(player: Dictionary) -> bool: return str(player["player_id"]) == into)
	if leaving.is_empty() or coming.is_empty():
		return "That player is not available."
	if squad.any(func(member: Dictionary) -> bool: return str(member["player_id"]) == into):
		return "They are in the squad already, or have said no."
	var human := int(coming[0]["is_human"]) == 1
	if human and repo.current_day() >= _on(year, (QUALIFYING_SQUADS if event == QUALIFYING else FINALS_SQUADS) + ANSWER_DAYS):
		return "It is too late to ask them."
	var ok := repo.transaction(func() -> bool:
		return repo.nations.leave_out(year, event, nation, out_of) \
			and repo.nations.call_up(year, event, nation, into, int(leaving[0]["starter"]) == 1, "called" if human else "in") \
			and (not human or repo.add_news(repo.current_day(), WorldSimulation.NEWS_SEASON, WorldSimulation.HEADLINE,
				"%s call you up for the %s. Answer on Home." % [CareerCatalog.nation_name(nation), title(event)], into, "", into)))
	return "" if ok else "That could not be saved."


## A human coach has [param into] start instead of [param out_of], any time between matches. Returns "" or why not.
static func start_instead(repo: CareerRepository, staff_id: String, out_of: String, into: String) -> String:
	var nation := repo.nations.coached_by(staff_id)
	var latest := repo.nations.latest_squad(nation) if not nation.is_empty() else {}
	if latest.is_empty():
		return "There is no squad."
	var starters: Dictionary[String, int] = {}
	for member: Dictionary in repo.nations.squad(int(latest["year"]), str(latest["event"]), nation):
		starters[str(member["player_id"])] = int(member["starter"])
	if starters.get(out_of, 0) != 1 or starters.get(into, 1) != 0:
		return "Choose somebody who starts and somebody who does not."
	var ok := repo.transaction(func() -> bool:
		return repo.nations.set_starter(int(latest["year"]), str(latest["event"]), nation, out_of, false) \
			and repo.nations.set_starter(int(latest["year"]), str(latest["event"]), nation, into, true))
	return "" if ok else "That could not be saved."


# --- From stage to stage -------------------------------------------------------------------------

## The table of one group: nation_id, played, won, lost, maps (difference), rounds (difference), the best first.
static func table(series: Array[Dictionary], group: String) -> Array[Dictionary]:
	var rows: Dictionary[String, Dictionary] = {}
	for one: Dictionary in series:
		if str(one["grp"]) != group:
			continue
		for side: String in ["home", "away"]:
			var nation := str(one[side + "_id"])
			var row: Dictionary = rows.get_or_add(nation, {"nation_id": nation, "played": 0, "won": 0, "lost": 0, "maps": 0, "rounds": 0})
			if one["home_maps"] == null:
				continue
			var other := "away" if side == "home" else "home"
			var difference := int(one[side + "_maps"]) - int(one[other + "_maps"])
			row["played"] += 1
			row["won" if difference > 0 else "lost"] += 1
			row["maps"] += difference
			row["rounds"] += int(one[side + "_rounds"]) - int(one[other + "_rounds"])
	var sorted: Array[Dictionary] = []
	sorted.assign(rows.values())
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		for key: String in ["won", "maps", "rounds"]:
			if int(a[key]) != int(b[key]):
				return int(a[key]) > int(b[key])
		return str(a["nation_id"]) < str(b["nation_id"]))
	return sorted


## The letters of the groups [param series] are played in.
static func groups_of(series: Array[Dictionary]) -> Array[String]:
	var found: Array[String] = []
	for one: Dictionary in series:
		if not found.has(str(one["grp"])):
			found.append(str(one["grp"]))
	found.sort()
	return found


static func _move_on(repo: CareerRepository, year: int, day: int) -> bool:
	var entries := repo.nations.entries(year)
	if entries.is_empty():
		return true
	var qualifying := repo.nations.series_of(year, QUALIFYING)
	if _is_over(qualifying) and repo.nations.series_of(year, GROUP).is_empty():
		return _close_qualifying(repo, year, day, entries, qualifying)
	for stage: String in [GROUP, QUARTER, SEMI, FINAL]:
		var series := repo.nations.series_of(year, stage)
		if series.is_empty():
			continue
		if not _is_over(series):
			return true
		var next := _next_stage(stage, series)
		if next.is_empty():
			return _close(repo, year, series[0], day)
		if repo.nations.series_of(year, next).is_empty():
			return _draw_knockout(repo, year, stage, next, series, day)
	return true


static func _is_over(series: Array[Dictionary]) -> bool:
	return not series.is_empty() and series.all(func(one: Dictionary) -> bool: return one["home_maps"] != null)


static func _next_stage(stage: String, series: Array[Dictionary]) -> String:
	match stage:
		GROUP:
			return {4: QUARTER, 2: SEMI, 1: FINAL}[groups_of(series).size()]
		QUARTER:
			return SEMI
		SEMI:
			return FINAL
	return ""


static func _close_qualifying(repo: CareerRepository, year: int, day: int, entries: Array[Dictionary], series: Array[Dictionary]) -> bool:
	var through: Array[String] = []
	for entry: Dictionary in entries:
		var group := str(entry["qualifying"])
		var nation := str(entry["nation_id"])
		if group.is_empty() or str(entry["result"]) == QUALIFYING:
			continue
		var standings := table(series, group)
		if standings.is_empty() or str(standings[0]["nation_id"]) == nation:
			through.append(nation)
		elif not repo.nations.set_result(year, nation, QUALIFYING):
			return false
	# Told once: the morning after the last match.
	if day != int(series[-1]["day"]) + 1:
		return true
	return repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.NOTABLE, "Through to the %s: %s." % [NAME,
		", ".join(through.map(func(nation: String) -> String: return CareerCatalog.nation_name(nation)))])


static func winner_of(series: Dictionary) -> String:
	return str(series["home_id"] if int(series["home_maps"]) > int(series["away_maps"]) else series["away_id"])


static func loser_of(series: Dictionary) -> String:
	return str(series["away_id"] if int(series["home_maps"]) > int(series["away_maps"]) else series["home_id"])


static func _draw_knockout(repo: CareerRepository, year: int, from: String, stage: String, series: Array[Dictionary], day: int) -> bool:
	var pairs: Array[Array] = []
	if from == GROUP:
		var first: Array[String] = []
		var second: Array[String] = []
		for group: String in groups_of(series):
			var standings := table(series, group)
			first.append(str(standings[0]["nation_id"]))
			second.append(str(standings[1]["nation_id"]))
			for row: Dictionary in standings.slice(2):
				if not repo.nations.set_result(year, str(row["nation_id"]), GROUP):
					return false
		match first.size():
			1:
				pairs = [[first[0], second[0]]]
			2:
				pairs = [[first[0], second[1]], [first[1], second[0]]]
			_:
				# Two from one group can only meet again in the final.
				pairs = [[first[0], second[1]], [first[2], second[3]], [first[1], second[0]], [first[3], second[2]]]
	else:
		var ordered := series.duplicate()
		ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["slot"]) < int(b["slot"]))
		for index: int in range(0, ordered.size(), 2):
			pairs.append([winner_of(ordered[index]), winner_of(ordered[index + 1])])
		for one: Dictionary in ordered:
			if not repo.nations.set_result(year, loser_of(one), from):
				return false
	for index: int in pairs.size():
		if not repo.nations.add_series({"year": year, "event": FINALS, "stage": stage, "grp": "", "slot": index, "day": maxi(_on(year, KNOCKOUT_DAYS[stage]), day),
				"kick_off": KICK_OFFS[index] if pairs.size() > 1 else KICK_OFFS[2], "best_of": 5 if stage == FINAL else 3,
				"home_id": str(pairs[index][0]), "away_id": str(pairs[index][1])}):
			return false
	var told: PackedStringArray = []
	for pair: Array in pairs:
		told.append("%s vs %s" % [CareerCatalog.nation_name(str(pair[0])), CareerCatalog.nation_name(str(pair[1]))])
	return repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.NOTABLE, "%s, %s: %s." % [NAME, "the final" if stage == FINAL else STAGE_NAMES[stage].to_lower() + "s", "; ".join(told)])


static func _close(repo: CareerRepository, year: int, final: Dictionary, day: int) -> bool:
	if repo.nations.cups().any(func(cup: Dictionary) -> bool: return int(cup["year"]) == year):
		return true
	var winner := winner_of(final)
	var other := loser_of(final)
	var best := repo.nations.leaders(year, FINALS, MVP_MAPS, FIELD * NationTeams.SQUAD)
	best.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _value(a) > _value(b))
	var coach: Variant = repo.nations.team(winner)["coach_id"]
	if not repo.nations.set_result(year, winner, "winner") or not repo.nations.set_result(year, other, "runner_up") \
			or not repo.nations.close_cup(year, winner, other, "" if coach == null else str(coach), best[0] if not best.is_empty() else {}, day):
		return false
	for member: Dictionary in repo.nations.squad(year, FINALS, winner):
		if int(member["is_human"]) == 0 and not _lift(repo, str(member["player_id"]), float(repo.person(str(member["player_id"])).get("ambition", 10)) * 0.6, day):
			return false
	return repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.HEADLINE, "%s win the %s, %d–%d against %s in the final.%s" % [
		CareerCatalog.nation_name(winner), NAME, maxi(int(final["home_maps"]), int(final["away_maps"])), mini(int(final["home_maps"]), int(final["away_maps"])),
		CareerCatalog.nation_name(other), " %s is the most valuable player." % best[0]["nickname"] if not best.is_empty() else ""])


static func _value(line: Dictionary) -> float:
	return (float(line["rating"]) - 1.0) * int(line["maps"]) / (int(line["maps"]) + MVP_HALF)


# --- Matches -------------------------------------------------------------------------------------

## The afternoon's matches nobody plays by hand, as work for [CalendarDay]: {minute, label, work}.
static func phases(repo: CareerRepository, day: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for series: Dictionary in repo.nations.to_play(day):
		found.append({"minute": int(series["kick_off"]) if int(series["day"]) == day else KICK_OFFS[0], "label": "%s vs %s" % [
			CareerCatalog.nation_name(str(series["home_id"])), CareerCatalog.nation_name(str(series["away_id"]))], "work": play.bind(int(series["id"]))})
	return found


## Plays a whole series between nations without a human at the keyboard.
static func play(repo: CareerRepository, day: int, rng: RandomNumberGenerator, id: int) -> bool:
	var series := repo.nations.series(id)
	if series.is_empty() or series["home_maps"] != null:
		return true
	var maps := maps_for(repo, series, day)
	var legs: Dictionary = {}
	var score := Vector2i.ZERO
	@warning_ignore("integer_division")
	var target := int(series["best_of"]) / 2 + 1
	while maxi(score.x, score.y) < target:
		var number := score.x + score.y + 1
		var setup := _setup(repo, series, number, maps[number - 1], day)
		var played := CareerMatchSimulator.engine_map(repo, setup, rng, legs, day)
		var rounds: Vector2i = played["score"]
		var key := "N%d:%d" % [id, number]
		if not repo.nations.add_map(id, number, setup.map_id, key) or not repo.nations.set_rounds(id, number, rounds.x, rounds.y) \
				or not repo.insert_sim_timeline(key, day, played["timeline"]):
			return false
		for side: Array in [[setup.home_lineup, setup.home_team_id, rounds.x > rounds.y], [setup.away_lineup, setup.away_team_id, rounds.y > rounds.x]]:
			for member: Dictionary in side[0]:
				var player := str(member["player_id"])
				var line: Dictionary = (played["players"] as Dictionary).get(player, {})
				if line.is_empty():
					continue
				var morale := CareerSeriesEngine.next_morale(repo.morale(player), float(line["rating"]), bool(side[2]), repo.traits(player))
				if not repo.insert_sim_line(day, -1, key, number, player, str(side[1]), line, bool(side[2]), setup.map_id) \
						or not repo.set_morale(player, roundi(morale), day):
					return false
		score += Vector2i(1, 0) if rounds.x > rounds.y else Vector2i(0, 1)
	return conclude(repo, series, score, day, rng)


## What a decided series changes: the score, both nations' points, the players' names and what is between teammates.
static func conclude(repo: CareerRepository, series: Dictionary, score: Vector2i, day: int, rng: RandomNumberGenerator, played_by: String = "") -> bool:
	var home := str(series["home_id"])
	var away := str(series["away_id"])
	var home_points := float(repo.nations.team(home)["points"])
	var away_points := float(repo.nations.team(away)["points"])
	var surprise := (1.0 if score.x > score.y else 0.0) - 1.0 / (1.0 + pow(10.0, (away_points - home_points) / POINTS_SCALE))
	var moved := STAKES[str(series["event"])] * surprise
	if not repo.nations.set_score(int(series["id"]), score.x, score.y) or not repo.nations.set_points(home, home_points + moved) or not repo.nations.set_points(away, away_points - moved):
		return false
	var concerned: Array[String] = []
	for side: Array in [[home, surprise, score.x > score.y], [away, -surprise, score.y > score.x]]:
		var nation := str(side[0])
		var five := NationTeams.lineup(repo, int(series["year"]), str(series["event"]), nation, day)
		for index: int in five.size():
			var id := str(five[index]["player_id"])
			var step := WorldSimulation.stochastic_round(NAME_AT_STAKE * float(side[1]), rng)
			if not repo.nations.add_cap(int(series["id"]), id, nation) or (step != 0 and not repo.set_reputation(id, clampi(repo.reputation(id) + step, 0, 100), day)):
				return false
			if bool(five[index]["is_human"]):
				concerned.append(id)
			for other: int in range(index + 1, five.size()):
				var closer := rng.randi_range(0, 2) if bool(side[2]) else rng.randi_range(-1, 1)
				var mate := str(five[other]["player_id"])
				if closer != 0 and not repo.set_relationship(id, mate, repo.relationship(id, mate) + closer, day):
					return false
		var coach: Variant = repo.nations.team(nation)["coach_id"]
		if coach != null and repo.manager.humans().has(str(coach)):
			concerned.append(str(coach))
	var text := "%s: %s %d–%d %s." % [_stage_text(series), CareerCatalog.nation_name(home), score.x, score.y, CareerCatalog.nation_name(away)]
	for human: String in concerned:
		if human != played_by and not repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.HEADLINE, text, "", "", human):
			return false
	return not concerned.is_empty() or str(series["stage"]) in [QUALIFYING, GROUP, FINAL] or repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.MINOR, text)


static func _stage_text(series: Dictionary) -> String:
	return title(QUALIFYING) if str(series["stage"]) == QUALIFYING else "%s, %s" % [NAME, STAGE_NAMES[str(series["stage"])].to_lower()]


## The maps of a series: both sides ban and pick by how well their five know them.
static func maps_for(repo: CareerRepository, series: Dictionary, day: int) -> Array[String]:
	var known := repo.nations.maps_of(int(series["id"]))
	var pool := repo.map_pool().duplicate()
	var likes: Array[Dictionary] = []
	for side: String in ["home_id", "away_id"]:
		var ids: Array[String] = []
		for member: Dictionary in NationTeams.lineup(repo, int(series["year"]), str(series["event"]), str(series[side]), int(series["day"])):
			ids.append(str(member["player_id"]))
		var liking: Dictionary[String, float] = {}
		for map_id: String in pool:
			liking[map_id] = repo.team.readiness(ids, map_id).x
		likes.append(liking)
	var maps := MapVeto.played_maps(MapVeto.run(pool, int(series["best_of"]), likes[0], likes[1]), int(series["best_of"]))
	# What has been played or booked stands, whatever has been learnt since.
	for map: Dictionary in known:
		maps[int(map["map_number"]) - 1] = str(map["map_id"])
	return maps


static func _setup(repo: CareerRepository, series: Dictionary, number: int, map_id: String, day: int, human_id: String = "", human_home: bool = true) -> MatchSetup:
	var setup := MatchSetup.new()
	setup.fixture_id = Ids.generate("fix")
	setup.competition = "%s · %s%s" % [NAME, STAGE_NAMES[str(series["stage"])], " · Map %d of BO%d" % [number, int(series["best_of"])] if int(series["best_of"]) > 1 else ""]
	var own := str(series["home_id"] if human_home else series["away_id"])
	var other := str(series["away_id"] if human_home else series["home_id"])
	setup.home_team_id = NationTeams.side_id(own)
	setup.home_team_name = CareerCatalog.nation_name(own)
	setup.away_team_id = NationTeams.side_id(other)
	setup.away_team_name = CareerCatalog.nation_name(other)
	setup.max_rounds = ROUNDS.x
	setup.overtime_rounds = ROUNDS.y
	setup.map_id = map_id
	setup.home_lineup = NationTeams.lineup(repo, int(series["year"]), str(series["event"]), own, day)
	setup.away_lineup = NationTeams.lineup(repo, int(series["year"]), str(series["event"]), other, day)
	for lineup: Array[Dictionary] in [setup.home_lineup, setup.away_lineup]:
		for member: Dictionary in lineup:
			if not human_id.is_empty() and bool(member["is_human"]) and str(member["player_id"]) != human_id:
				CareerMatches.play_for(repo, member)
	CareerMatches.dress(repo, setup)
	return setup


## Before the matches of the day: a human in the five plays the series themself.
static func book(repo: CareerRepository, day: int) -> bool:
	for series: Dictionary in repo.nations.to_play(day):
		for home: bool in [true, false]:
			var five := NationTeams.lineup(repo, int(series["year"]), str(series["event"]), str(series["home_id"] if home else series["away_id"]), day)
			var humans := five.filter(func(member: Dictionary) -> bool: return bool(member["is_human"]))
			if humans.is_empty():
				continue
			if not _book_map(repo, series, 1, day, str(humans[0]["player_id"]), home, int(series["kick_off"])):
				return false
			break
	return true


static func _book_map(repo: CareerRepository, series: Dictionary, number: int, day: int, human_id: String, home: bool, kick_off: int) -> bool:
	var fixture := CareerFixture.new()
	fixture.player_id = human_id
	fixture.scheduled_day = day
	fixture.kick_off = kick_off
	fixture.setup = _setup(repo, series, number, maps_for(repo, series, day)[number - 1], day, human_id, home)
	return repo.insert_fixture(fixture) and repo.nations.add_map(int(series["id"]), number, fixture.setup.map_id, fixture.setup.fixture_id, human_id, home)


## A map a human played (or had simulated): the next one is booked, or the series is decided. Part of the result's transaction.
static func record_map(repo: CareerRepository, fixture: CareerFixture, map: Dictionary, result: MatchResult, next_kick_off: int) -> bool:
	var home := int(map["human_home"]) == 1
	var id := int(map["series_id"])
	if not repo.nations.set_rounds(id, int(map["map_number"]), result.home_score if home else result.away_score, result.away_score if home else result.home_score):
		return false
	var score := Vector2i.ZERO
	for played: Dictionary in repo.nations.maps_of(id):
		if played["home_rounds"] != null:
			score += Vector2i(1, 0) if int(played["home_rounds"]) > int(played["away_rounds"]) else Vector2i(0, 1)
	var series := repo.nations.series(id)
	@warning_ignore("integer_division")
	if maxi(score.x, score.y) <= int(series["best_of"]) / 2:
		return _book_map(repo, series, score.x + score.y + 1, fixture.scheduled_day, fixture.player_id, home, next_kick_off)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return conclude(repo, series, score, repo.current_day(), rng, fixture.player_id)
