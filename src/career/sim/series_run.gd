class_name SeriesRun
extends RefCounted
## One series of the career world played through the [MatchEngine], a round at a time. The world's own
## series run straight through, side by side ([SeriesBatch]); a human manager's match can be
## watched and led ([LiveMatch]), in which case what happened is kept back and saved at the end.

var repo: CareerRepository
var fixture: Dictionary
var day: int = 0
var rng: RandomNumberGenerator
var home: MatchEngine.SimTeam
var away: MatchEngine.SimTeam
var engine: MatchEngine
var maps: Array[String] = []
var score: Vector2i = Vector2i.ZERO
## The map being played or played last, from 1; 0 before the first.
var map_number: int = 0
## True between [method start_map] and [method finish_map].
var map_open: bool = false
## Finished maps: {number, map_id, score (home, away), played}.
var finished: Array[Dictionary] = []

## Which copy of the maps' graphs it plays on ([SeriesBatch]).
var lane: int = 0

## What the teams bring to each map, once read ahead ([method prepare]): {map_id: {org_id: history}}.
var _histories: Dictionary[String, Dictionary] = {}
var _target: int = 1
var _chance: float = 0.5
var _keep_back: bool = false
## The clubs whose manager is human: their plans per map apply.
var _human_clubs: Dictionary[String, String] = {}
var _lines: Dictionary[String, Array] = {}
var _notes: PackedStringArray = []


## [param keep_back]: nothing is written until [method save].
static func begin(career_repo: CareerRepository, league_fixture: Dictionary, on_day: int, dice: RandomNumberGenerator, keep_back: bool = false) -> SeriesRun:
	var run := SeriesRun.new()
	run.repo = career_repo
	run.fixture = league_fixture
	run.day = on_day
	run.rng = dice
	run._keep_back = keep_back
	run.home = CareerSeriesEngine.sim_team(career_repo, str(league_fixture["home_id"]))
	run.away = CareerSeriesEngine.sim_team(career_repo, str(league_fixture["away_id"]))
	CareerSeriesEngine.apply_study(career_repo, run.home, run.away, on_day)
	run._chance = CareerSeriesEngine.expected_chance(run.home, run.away)
	@warning_ignore("integer_division")
	run._target = int(league_fixture["best_of"]) / 2 + 1
	var rules := career_repo.circuit.map_rules(int(league_fixture["id"]))
	run.engine = MatchEngine.new(dice, rules.x, rules.y)
	run.engine.rivalry = Rivalries.between(career_repo, run.home.id, run.away.id, on_day) / 100.0
	run.maps = MapVeto.maps_for(career_repo, league_fixture, on_day)
	run._human_clubs = career_repo.manager.clubs()
	return run


## A human manager's plans per map are read as the maps come.
func is_managed_by_human() -> bool:
	return _human_clubs.has(home.id) or _human_clubs.has(away.id)


## Reads all it takes to play the series to its end, so that it can be played without the database.
## Only for clubs without a human manager's plans, and with [param keep_back].
func prepare() -> void:
	for map_id: String in maps:
		_histories[map_id] = {}
		for team: MatchEngine.SimTeam in [home, away]:
			_histories[map_id][team.id] = CareerSeriesEngine.history_of(repo, team, map_id, day)


func play_out() -> void:
	while not is_over():
		start_map()
		while step_round():
			pass
		finish_map()


func is_over() -> bool:
	return score.x >= _target or score.y >= _target


## The map the teams play next, or play now.
func current_map() -> String:
	return maps[clampi(map_number - (1 if map_open else 0), 0, maps.size() - 1)]


## The away side starts on attack on even maps, and is then the engine's first team.
func flipped() -> bool:
	return map_number % 2 == 0


func start_map() -> void:
	map_number += 1
	map_open = true
	var map_id := maps[map_number - 1]
	engine.sim_map = SimMap.for_map(map_id, lane)
	engine.series_decider = score.x == _target - 1 and score.y == _target - 1
	for team: MatchEngine.SimTeam in [home, away]:
		if _histories.has(map_id):
			CareerSeriesEngine.use_history(team, _histories[map_id][team.id] as Dictionary)
		else:
			CareerSeriesEngine.apply_history(repo, team, map_id, day)
		if _human_clubs.has(team.id):
			CareerSeriesEngine.apply_map_plan(repo, team, map_id)
	if flipped():
		engine.begin_map(away, home)
	else:
		engine.begin_map(home, away)


## Plays a round. Returns true while the map goes on.
func step_round() -> bool:
	return engine.step_round()


## Rounds won on the map so far (home, away).
func round_score() -> Vector2i:
	var now := engine.round_score()
	return Vector2i(now.y, now.x) if flipped() else now


## Books the finished map: the score, everyone's line and what it does to them.
func finish_map() -> bool:
	map_open = false
	var played := engine.finish_map()
	var map_score: Vector2i = played["score"]
	if flipped():
		map_score = Vector2i(map_score.y, map_score.x)
	var home_won := map_score.x > map_score.y
	score += Vector2i(1, 0) if home_won else Vector2i(0, 1)
	var entry := {"number": map_number, "map_id": maps[map_number - 1], "score": map_score, "played": played,
		"sides": {home.id: ids_of(home), away.id: ids_of(away)}}
	finished.append(entry)
	_notes.append_array(played["highlights"])
	if not _keep_back and not _write_map(entry):
		return false
	for team: MatchEngine.SimTeam in [home, away]:
		var won := home_won == (team == home)
		for player: MatchEngine.SimPlayer in team.players:
			var line: Dictionary = played["players"].get(player.id, {})
			if line.is_empty():
				continue
			(_lines.get_or_add(player.id, []) as Array).append(float(line["rating"]))
			player.morale = CareerSeriesEngine.next_morale(player.morale, float(line["rating"]), won, player.traits)
	return true


static func ids_of(team: MatchEngine.SimTeam) -> Array[String]:
	var ids: Array[String] = []
	for player: MatchEngine.SimPlayer in team.players:
		ids.append(player.id)
	return ids


func _write_map(entry: Dictionary) -> bool:
	var played := entry["played"] as Dictionary
	var number := int(entry["number"])
	var map_id := str(entry["map_id"])
	var map_score: Vector2i = entry["score"]
	var id := int(fixture["id"])
	if not repo.insert_sim_map(id, number, map_id, map_score, str(played["mvp"]), played["highlights"]) \
			or not repo.insert_sim_timeline(CareerRepository.league_timeline_key(id, number), day, played["timeline"]):
		return false
	var sides := entry["sides"] as Dictionary
	for org_id: String in [home.id, away.id]:
		var won := (map_score.x > map_score.y) == (org_id == home.id)
		for player_id: String in sides[org_id]:
			var line: Dictionary = played["players"].get(player_id, {})
			if not line.is_empty() and not repo.insert_sim_line(day, id, "", number, player_id, org_id, line, won, map_id):
				return false
	return true


## After the last map: maps kept back, morale, reputations and the stories.
func conclude() -> bool:
	if _keep_back:
		for entry: Dictionary in finished:
			if not _write_map(entry):
				return false
	return CareerSeriesEngine.after_series(repo, fixture, home, away, score, _chance, _lines, _notes, day, rng)
