class_name CareerSeriesEngine
extends RefCounted
## Plays the series nobody plays through the round-by-round [MatchEngine] and writes what
## happened back to the career world:
## - every map's score, MVP and notable moments (`sim_map`) and each player's line (`sim_player_map`);
## - morale: a good map lifts a player, a bad one (or a loss) dents it; personality scales the
##   swing, and morale feeds the next day's form;
## - player reputation from standout or poor series, news for upsets, aces and big clutches;
## - monthly, morale fades and the world's opinion of AI players follows their recent simulated
##   form (perceived values only; the hidden truth never moves from results).
## Organisation form, reputation and prize money still move through [method WorldSimulation.apply_series].

## Coordination per point of average relationship strength in a line-up.
const CHEMISTRY_SCALE: float = 0.08
## Maps are MR8 like the human's league series.
const ROUNDS_PER_HALF: int = 8
## Morale change per map: rating above or below 1.00, and a win or a loss.
const MORALE_PER_RATING: float = 6.0
const MORALE_RESULT: float = 1.5
## Monthly morale kept (the rest fades towards neutral).
const MORALE_KEEP: float = 0.7
## Series that move a player's reputation by a point, and the chance it does.
const STANDOUT_RATING: float = 1.3
const POOR_RATING: float = 0.7
const STANDOUT_CHANCE: float = 0.5
## A win the pre-match odds gave this little chance of is an upset.
const UPSET_CHANCE: float = 0.3
## Monthly opinion from form: maps needed, the ratings that shift opinion, and how far opinion
## may run ahead of (or behind) the truth.
const OPINION_MAPS: int = 4
const HYPE_RATING: float = 1.15
const DOUBT_RATING: float = 0.85
const OPINION_LIMIT: int = 8
const OPINION_SKILLS: Array[StringName] = [&"aim", &"reaction", &"crosshair_placement"]
## History behind map comfort: how far back it looks, the maps a player needs on a map before their
## record there is trusted, and ability points per rating point above (or below) their usual.
const HISTORY_DAYS: int = 120
const COMFORT_MAPS: float = 5.0
const COMFORT_PER_RATING: float = 8.0
const COMFORT_CAP: float = 3.0
## Worth of review sessions on an opponent that leaves nothing more to find.
const FULL_STUDY: float = 3.0
## Maps played (ever) for full big-match experience.
const EXPERIENCED_MAPS: float = 150.0
## Days a world series map's round-by-round timeline is kept (the human's own are kept for good).
const TIMELINE_DAYS: int = 90


## A team for the engine: the organisation's starting five with their skills (true for AI,
## perceived for humans), traits and morale.
static func sim_team(repo: CareerRepository, org_id: String, lineup: Array[Dictionary] = []) -> MatchEngine.SimTeam:
	var team := MatchEngine.SimTeam.new()
	team.id = org_id
	var org := repo.get_organisation(org_id)
	team.name = org.name if org != null else org_id
	team.form = repo.organisation_form(org_id)
	var members := lineup if not lineup.is_empty() else repo.lineup(org_id)
	for member: Dictionary in members:
		team.players.append(sim_player(repo, member))
	team.chemistry = chemistry(repo, team.players)
	var approach := repo.management.approach(org_id)
	if not approach.is_empty():
		team.style = TeamStyle.parse(approach)
		team.suits = float(approach["suits"])
	return team


## Average relationship among the line-up, scaled to -6..+6 coordination.
static func chemistry(repo: CareerRepository, players: Array[MatchEngine.SimPlayer]) -> float:
	var total := 0.0
	var pairs := 0
	for i: int in players.size():
		for j: int in range(i + 1, players.size()):
			total += repo.relationship(players[i].id, players[j].id)
			pairs += 1
	return clampf(total / maxf(pairs, 1.0) * CHEMISTRY_SCALE, -6.0, 6.0)


static func sim_player(repo: CareerRepository, member: Dictionary) -> MatchEngine.SimPlayer:
	var player := MatchEngine.SimPlayer.new()
	player.id = str(member["player_id"])
	player.name = str(member.get("name", player.id))
	player.role = StringName(str(member.get("role", "rifler")))
	player.is_human = bool(member.get("is_human", false))
	if player.is_human:
		var seen := repo.perceived(player.id)
		for key: StringName in seen:
			player.skills[key] = seen[key]
	else:
		var given: Dictionary = member.get("abilities", {})
		for key: Variant in given:
			player.skills[StringName(str(key))] = int(given[key])
	var traits := repo.traits(player.id)
	for key: StringName in traits:
		player.traits[key] = traits[key]
	player.morale = repo.morale(player.id)
	player.condition = float(member.get("condition", 0.0))
	return player


## What [param team] brings to [param map_id] on [param day]: how well its players know the map and
## their own system (practice and matches, [TeamStore]), and for each player their experience and how
## they have done there against their usual (comfort).
static func apply_history(repo: CareerRepository, team: MatchEngine.SimTeam, map_id: String, day: int) -> void:
	var since := day - HISTORY_DAYS
	var ids: Array[String] = []
	for player: MatchEngine.SimPlayer in team.players:
		ids.append(player.id)
	var ready := repo.team.readiness(ids, map_id)
	team.familiarity = ready.x
	team.drilled = ready.y
	var history := repo.player_map_history(ids, map_id, since)
	for player: MatchEngine.SimPlayer in team.players:
		var own: Dictionary = history.get(player.id, {})
		player.experience = clampf(float(own.get("maps", 0)) / EXPERIENCED_MAPS, 0.0, 1.0)
		player.map_comfort = comfort(int(own.get("on_map", 0)), float(own.get("map_rating", 0.0)), float(own.get("rating", 0.0)))


## What each side worked out about the other in the days before [param day].
static func apply_study(repo: CareerRepository, home: MatchEngine.SimTeam, away: MatchEngine.SimTeam, day: int) -> void:
	home.studied = clampf(repo.team.study_of(home.id, away.id, day - TeamWeeks.STUDY_DAYS) / FULL_STUDY, 0.0, 1.0)
	away.studied = clampf(repo.team.study_of(away.id, home.id, day - TeamWeeks.STUDY_DAYS) / FULL_STUDY, 0.0, 1.0)


## Ability points from a player's record on a map: how far their rating there sits from their
## usual, trusted in proportion to how many maps it rests on.
static func comfort(on_map: int, map_rating: float, usual: float) -> float:
	if on_map <= 0 or usual <= 0.0:
		return 0.0
	var trust := minf(on_map / COMFORT_MAPS, 1.0)
	return clampf((map_rating - usual) * COMFORT_PER_RATING, -COMFORT_CAP, COMFORT_CAP) * trust


## Expected map-win chance from the two lineups before a ball is kicked (used for upsets).
static func expected_chance(home: MatchEngine.SimTeam, away: MatchEngine.SimTeam) -> float:
	return SeriesSimulator.map_win_chance(_mean(home), _mean(away))


## Plays a whole series and records it. [param fixture] is a league fixture row with id,
## home_id, away_id, best_of and tier. Returns the series score (home maps, away maps).
static func play_series(repo: CareerRepository, fixture: Dictionary, day: int, rng: RandomNumberGenerator) -> Vector2i:
	var home_id := str(fixture["home_id"])
	var away_id := str(fixture["away_id"])
	var home := sim_team(repo, home_id)
	var away := sim_team(repo, away_id)
	apply_study(repo, home, away, day)
	var chance := expected_chance(home, away)
	@warning_ignore("integer_division")
	var target := int(fixture["best_of"]) / 2 + 1
	var engine := MatchEngine.new(rng, ROUNDS_PER_HALF)
	var maps := MapVeto.maps_for(repo, fixture, day)
	var score := Vector2i.ZERO
	var lines: Dictionary[String, Array] = {}
	var map_number := 0
	var notes: PackedStringArray = []
	while score.x < target and score.y < target:
		map_number += 1
		var map_id := maps[map_number - 1]
		# The away side starts on attack on even maps.
		var flipped := map_number % 2 == 0
		engine.sim_map = SimMap.for_map(map_id)
		engine.series_decider = score.x == target - 1 and score.y == target - 1
		for team: MatchEngine.SimTeam in [home, away]:
			apply_history(repo, team, map_id, day)
		var played := engine.play_map(away, home) if flipped else engine.play_map(home, away)
		var map_score: Vector2i = played["score"]
		if flipped:
			map_score = Vector2i(map_score.y, map_score.x)
		var home_won := map_score.x > map_score.y
		score += Vector2i(1, 0) if home_won else Vector2i(0, 1)
		if not repo.insert_sim_map(int(fixture["id"]), map_number, map_id, map_score, str(played["mvp"]), played["highlights"]):
			return Vector2i(-1, -1)
		if not repo.insert_sim_timeline(CareerRepository.league_timeline_key(int(fixture["id"]), map_number), day, played["timeline"]):
			return Vector2i(-1, -1)
		notes.append_array(played["highlights"])
		for team: MatchEngine.SimTeam in [home, away]:
			var won := home_won == (team == home)
			for player: MatchEngine.SimPlayer in team.players:
				var line: Dictionary = played["players"].get(player.id, {})
				if line.is_empty():
					continue
				if not repo.insert_sim_line(day, int(fixture["id"]), "", map_number, player.id, team.id, line, won, map_id):
					return Vector2i(-1, -1)
				if not lines.has(player.id):
					lines[player.id] = []
				lines[player.id].append(float(line["rating"]))
				player.morale = next_morale(player.morale, float(line["rating"]), won, player.traits)
	if not _after_series(repo, fixture, home, away, score, chance, lines, notes, day, rng):
		return Vector2i(-1, -1)
	return score


## Morale after one map (−20..20).
static func next_morale(morale: float, rating: float, won: bool, traits: Dictionary) -> float:
	var swing := (rating - 1.0) * MORALE_PER_RATING + (MORALE_RESULT if won else -MORALE_RESULT)
	swing *= 1.0 + 0.25 * int(traits.get(&"tr_hot_headed", 0)) - 0.2 * int(traits.get(&"tr_calm", 0))
	return clampf(morale + swing, -20.0, 20.0)


## Monthly: morale fades, the world's opinion follows AI players' recent simulated form, and
## world series timelines older than [constant TIMELINE_DAYS] are dropped.
static func monthly(repo: CareerRepository, day: int) -> bool:
	if not repo.fade_morale(MORALE_KEEP, day) or not repo.prune_sim_timelines(day - TIMELINE_DAYS):
		return false
	for found: Dictionary in repo.sim_ratings_since(day - 31, OPINION_MAPS):
		var rating := float(found["rating"])
		var step := 1 if rating >= HYPE_RATING else (-1 if rating <= DOUBT_RATING else 0)
		if step == 0:
			continue
		var player_id := str(found["player_id"])
		var truth := repo.abilities(player_id)
		var seen := repo.perceived(player_id)
		var changed: Dictionary = {}
		for key: StringName in OPINION_SKILLS:
			var value := int(seen.get(key, truth.get(key, 50))) + step
			var real := int(truth.get(key, 50))
			changed[key] = clampi(value, real - OPINION_LIMIT, real + OPINION_LIMIT)
		if not repo.set_perceived(player_id, changed, repo.perceived_confidence(player_id), day):
			return false
	return true


static func _after_series(repo: CareerRepository, fixture: Dictionary, home: MatchEngine.SimTeam, away: MatchEngine.SimTeam,
		score: Vector2i, chance: float, lines: Dictionary[String, Array], notes: PackedStringArray, day: int,
		rng: RandomNumberGenerator) -> bool:
	var tier := int(fixture["tier"])
	var best_id := ""
	var best := 0.0
	for team: MatchEngine.SimTeam in [home, away]:
		for player: MatchEngine.SimPlayer in team.players:
			if not repo.set_morale(player.id, roundi(player.morale), day):
				return false
			var ratings: Array = lines.get(player.id, [])
			if ratings.is_empty() or player.is_human:
				continue
			var average := 0.0
			for value: float in ratings:
				average += value
			average /= ratings.size()
			if average > best:
				best = average
				best_id = player.id
			var step := 1 if average >= STANDOUT_RATING else (-1 if average <= POOR_RATING else 0)
			if step != 0 and rng.randf() < STANDOUT_CHANCE and not repo.set_reputation(player.id, repo.reputation(player.id) + step, day):
				return false
	var home_won := score.x > score.y
	var winner := home if home_won else away
	var loser := away if home_won else home
	var winner_chance := chance if home_won else 1.0 - chance
	var score_text := "%d–%d" % [maxi(score.x, score.y), mini(score.x, score.y)]
	if winner_chance < UPSET_CHANCE:
		if not repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.NOTABLE if tier <= 2 else WorldSimulation.MINOR,
				"Upset: %s beat %s %s." % [winner.name, loser.name, score_text], "", winner.id):
			return false
		var speaker := _best_of(winner, lines)
		if tier <= 3 and not speaker.is_empty() and not CareerPeople.interview(repo, speaker, winner.id, "upset_win", loser.name,
				WorldSimulation.MINOR, day, rng):
			return false
	if tier <= 2 and best >= 1.6 and not best_id.is_empty():
		var star := repo.get_player(best_id)
		if star != null and not repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.MINOR,
				"%s stars with a %.2f rating as %s beat %s %s." % [star.nickname, best, winner.name, loser.name, score_text], best_id):
			return false
		var star_contract := repo.active_contract(best_id)
		if star != null and star_contract != null and rng.randf() < 0.5 and not CareerPeople.interview(repo, best_id,
				star_contract.organisation_id, "star", loser.name, WorldSimulation.MINOR, day, rng):
			return false
	for note: String in notes:
		if (note.contains("aces") or note.contains("1v4") or note.contains("1v5")) and tier <= 2 \
				and not repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.MINOR,
					"%s (%s vs %s)." % [note, home.name, away.name]):
			return false
	return true


## The AI player with the best average rating on [param team] this series ("" if none).
static func _best_of(team: MatchEngine.SimTeam, lines: Dictionary[String, Array]) -> String:
	var best_id := ""
	var best := -1.0
	for player: MatchEngine.SimPlayer in team.players:
		var ratings: Array = lines.get(player.id, [])
		if player.is_human or ratings.is_empty():
			continue
		var average := 0.0
		for value: float in ratings:
			average += value
		average /= ratings.size()
		if average > best:
			best = average
			best_id = player.id
	return best_id


static func _mean(team: MatchEngine.SimTeam) -> float:
	var total := 0.0
	var count := 0
	for player: MatchEngine.SimPlayer in team.players:
		for value: Variant in player.skills.values():
			total += float(value)
			count += 1
	return total / count + WorldSimulation.FORM_STRENGTH * team.form if count > 0 else 0.0
