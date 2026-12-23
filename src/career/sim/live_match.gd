class_name LiveMatch
extends RefCounted
## A match day led by the human manager: their team's series played round by round ([SeriesRun]) with
## talks and changes at half-time, in time-outs and between maps. The other manager answers in kind.
## Everything is saved in one go at the end ([method save]); a manager who walks out leaves the rest of
## the match to their staff ([method finish_alone]).

enum Stage { BEFORE_MAP, PLAYING, BREAK, OVER }

const TIMEOUTS: int = 2
## Rounds lost in a row that make the other manager stop the game.
const RIVAL_STOPS_AT: int = 4

var repo: CareerRepository
var run: SeriesRun
var club: String
var stage: Stage = Stage.BEFORE_MAP
## Why play is stopped ("Half-time", "Time-out").
var break_name: String = ""
## What happened off the server on this map, newest last.
var notes: PackedStringArray = []
## Time-outs left on this map: {org_id: count}.
var timeouts: Dictionary[String, int] = {}
var saved: bool = false
## Whether the manager may talk during the break that is on.
var can_talk: bool = false

var _talks: Dictionary[String, int] = {}
var _people: Dictionary[String, Dictionary] = {}
var _motivation: Dictionary[String, float] = {}


## Today's match of the human's club, or null when there is none left to play.
static func today(career_repo: CareerRepository, dice: RandomNumberGenerator) -> LiveMatch:
	var org_id := career_repo.manager.club_id()
	if org_id.is_empty():
		return null
	var day := career_repo.current_day()
	for fixture: Dictionary in career_repo.unresolved_league_fixtures(day + 1):
		if str(fixture["home_id"]) != org_id and str(fixture["away_id"]) != org_id:
			continue
		var live := LiveMatch.new()
		live.repo = career_repo
		live.club = org_id
		live.run = SeriesRun.begin(career_repo, fixture, int(fixture["scheduled_day"]), dice, true)
		var leaders := ManagerDecisions.leaders(career_repo)
		for team: MatchEngine.SimTeam in [live.run.home, live.run.away]:
			live._motivation[team.id] = float((leaders.get(team.id, {}) as Dictionary).get(&"motivation", 30))
			for player: MatchEngine.SimPlayer in team.players:
				live._people[player.id] = career_repo.person(player.id)
		return live
	return null


func own_team() -> MatchEngine.SimTeam:
	return run.home if run.home.id == club else run.away


func rival() -> MatchEngine.SimTeam:
	return run.away if run.home.id == club else run.home


## Rounds on this map, and maps in the series (ours, theirs).
func rounds() -> Vector2i:
	var now := run.round_score()
	return now if run.home.id == club else Vector2i(now.y, now.x)


func maps_won() -> Vector2i:
	return run.score if run.home.id == club else Vector2i(run.score.y, run.score.x)


# --- Play ------------------------------------------------------------------------------------

func start_map() -> void:
	if stage != Stage.BEFORE_MAP:
		return
	run.start_map()
	notes.clear()
	timeouts = {run.home.id: TIMEOUTS, run.away.id: TIMEOUTS}
	_talks = {run.home.id: 0, run.away.id: 0}
	stage = Stage.PLAYING


## Plays one round. Stops at half-time and at the end of the map.
func play_round() -> void:
	if stage != Stage.PLAYING:
		return
	if not run.step_round():
		run.finish_map()
		stage = Stage.OVER if run.is_over() else Stage.BEFORE_MAP
		return
	var played := run.engine.rounds_log.size()
	if played == run.engine.max_rounds:
		_stop("Half-time")
		_rival_talks()
	elif rival().loss_streak >= RIVAL_STOPS_AT and timeouts[rival().id] > 0:
		timeouts[rival().id] -= 1
		notes.append("Round %d: %s take a time-out." % [played, rival().name])
		_rival_talks()


func _stop(why: String) -> void:
	stage = Stage.BREAK
	break_name = why
	can_talk = true


func call_timeout() -> bool:
	if stage != Stage.PLAYING or timeouts[club] <= 0:
		return false
	timeouts[club] -= 1
	notes.append("Round %d: you take a time-out." % run.engine.rounds_log.size())
	_stop("Time-out")
	return true


func resume() -> void:
	if stage == Stage.BREAK:
		stage = Stage.PLAYING
		can_talk = false


## The rest without the human: no more talks from either side.
func finish_alone() -> void:
	while stage != Stage.OVER:
		if stage == Stage.BEFORE_MAP:
			start_map()
		while run.step_round():
			pass
		run.finish_map()
		stage = Stage.OVER if run.is_over() else Stage.BEFORE_MAP


# --- What the manager does -------------------------------------------------------------------

## Speaks to the team in a break. Returns how each player took it: [{id, name, value}].
func talk(kind: String) -> Array[Dictionary]:
	if stage != Stage.BREAK or not can_talk or not TeamTalk.KINDS.has(kind):
		return []
	can_talk = false
	return _talk(own_team(), kind)


func _talk(team: MatchEngine.SimTeam, kind: String) -> Array[Dictionary]:
	var answers: Array[Dictionary] = []
	for player: MatchEngine.SimPlayer in team.players:
		var value := _reaction(team, player, kind)
		player.day_form += TeamTalk.points(value, _motivation[team.id], _talks[team.id])
		if kind == TeamTalk.CALM and value > 0.0:
			player.bad_rounds = roundi(player.bad_rounds * (1.0 - value))
		answers.append({"id": player.id, "name": player.name, "value": value})
	_talks[team.id] += 1
	return answers


func _reaction(team: MatchEngine.SimTeam, player: MatchEngine.SimPlayer, kind: String) -> float:
	var line := kills_deaths(player.id)
	return TeamTalk.reaction(kind, _people.get(player.id, {}), TeamTalk.playing(line.x, line.y, run.engine.rounds_log.size()), TeamTalk.rattled(player, team))


## The other manager says what suits their players, if they read them well.
func _rival_talks() -> void:
	var team := rival()
	var best := ""
	var most := -INF
	for kind: String in TeamTalk.KINDS:
		var total := 0.0
		for player: MatchEngine.SimPlayer in team.players:
			total += _reaction(team, player, kind)
		if total > most:
			most = total
			best = kind
	if run.rng.randf() * 100.0 >= _motivation[team.id]:
		best = TeamTalk.KINDS[run.rng.randi_range(0, TeamTalk.KINDS.size() - 1)]
	_talk(team, best)


## Plays differently for the rest of this map. Outside their system the players are less sure of
## themselves. "" or why not.
func change_style(style: Dictionary) -> String:
	if stage != Stage.BREAK:
		return "Changes are made at half-time and in time-outs."
	if not repo.manager.runs(club, HumanManager.TACTICS):
		return "Your staff decide how the team plays."
	var team := own_team()
	var wanted := TeamStyle.parse(style)
	CareerSeriesEngine.play_differently(team, wanted, CareerSeriesEngine.nature_of(team), 0.0)
	return ""


## Our substitutes who can come in.
func bench() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var playing := SeriesRun.ids_of(own_team())
	var conditions := repo.team.squad_conditions(club)
	for member: Dictionary in repo.roster(club):
		var player := member["player"] as CareerRecords.PlayerRecord
		if not playing.has(player.id) and not PlayerCondition.is_out(conditions.get(player.id, {}), run.day):
			found.append(member)
	return found


## Changes a player between maps. "" or why not.
func substitute(out_id: String, in_id: String) -> String:
	if stage != Stage.BEFORE_MAP:
		return "Players are changed between maps."
	if not repo.manager.runs(club, HumanManager.LINEUP):
		return "Your staff pick the team."
	var team := own_team()
	for member: Dictionary in bench():
		var player := member["player"] as CareerRecords.PlayerRecord
		if player.id != in_id:
			continue
		for index: int in team.players.size():
			if team.players[index].id != out_id:
				continue
			var entry := repo.match_player(player.id, player.nickname, team.players[index].role, false)
			entry["condition"] = PlayerCondition.points(repo.team.condition(player.id), run.day)
			team.players[index] = CareerSeriesEngine.sim_player(repo, entry)
			team.chemistry = CareerSeriesEngine.chemistry(repo, team.players)
			_people[player.id] = repo.person(player.id)
			return ""
	return "They cannot play."


# --- What can be seen ------------------------------------------------------------------------

func kills_deaths(player_id: String) -> Vector2i:
	var line := Vector2i.ZERO
	for event: Dictionary in run.engine.events:
		if str(event["type"]) == "kill":
			line.x += 1 if str(event.get("killer", "")) == player_id else 0
			line.y += 1 if str(event.get("victim", "")) == player_id else 0
	return line


## The map so far as a [MatchTimeline]; {} before the first round.
func timeline() -> Dictionary:
	if run.map_number == 0 or run.engine.rounds_log.is_empty():
		return {}
	return MatchTimeline.build(run.maps[run.map_number - 1], run.engine.playing_teams(), run.engine.events, run.engine.rounds_log, {})


# --- The end ---------------------------------------------------------------------------------

## Writes the finished series into the world. False when it could not.
func save() -> bool:
	if saved or stage != Stage.OVER:
		return saved
	var fixture := run.fixture
	saved = repo.transaction(func() -> bool:
		return run.conclude() and repo.store_league_score(int(fixture["id"]), run.score.x, run.score.y) \
			and WorldSimulation.apply_series(repo, run.home.id, run.away.id, run.score, int(fixture["best_of"]), int(fixture["tier"]), run.day, run.rng) \
			and repo.manager.set_seen_series(int(fixture["id"])))
	return saved
