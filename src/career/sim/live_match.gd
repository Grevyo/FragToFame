class_name LiveMatch
extends RefCounted
## A match day led by a human manager, or by two who meet: a series played round by round ([SeriesRun])
## with talks and changes at half-time, in time-outs and between maps. A manager of the world answers in
## kind. Everything is saved in one go at the end ([method save]); when nobody leads any more, the rest is
## played without them ([method finish_alone]). [LedMatch] says who may do what, and when.

enum Stage { BEFORE_MAP, PLAYING, BREAK, OVER }

const TIMEOUTS: int = 2
## Rounds lost in a row that make the other manager stop the game.
const RIVAL_STOPS_AT: int = 4
## More rounds in a row than any map has.
const MOST_ROUNDS: int = 200

var repo: CareerRepository
var run: SeriesRun
## The team it is watched from; what is done without naming a team is done for this one.
var club: String
## Teams led by a human now.
var led: Dictionary[String, bool] = {}
## Humans who led in it: the result is no news to them.
var leaders: Array[String] = []
var stage: Stage = Stage.BEFORE_MAP
## Why play is stopped ("Half-time", "Time-out").
var break_name: String = ""
## What happened off the server on this map, newest last.
var notes: PackedStringArray = []
## Time-outs left on this map: {org_id: count}.
var timeouts: Dictionary[String, int] = {}
var saved: bool = false
## How each team took what was said in this break: {org_id: [{id, name, value}]}; absent until spoken to.
var said: Dictionary[String, Array] = {}

## What happened, in order: [name, arguments..., team], rounds in a row as ["rounds", count]. With the
## same dice and the same world [method replay] ends the same way.
var steps: Array[Array] = []

var _talks: Dictionary[String, int] = {}
var _people: Dictionary[String, Dictionary] = {}
var _motivation: Dictionary[String, float] = {}


## Today's match of the club [param staff_id] manages, or null when there is none left to play.
static func today(career_repo: CareerRepository, staff_id: String, dice: RandomNumberGenerator) -> LiveMatch:
	var org_id := career_repo.manager.club_of(staff_id)
	if org_id.is_empty():
		return null
	var day := career_repo.current_day()
	for fixture: Dictionary in career_repo.unresolved_league_fixtures(day + 1):
		if (str(fixture["home_id"]) != org_id and str(fixture["away_id"]) != org_id) or career_repo.manager.played_by_hand(int(fixture["id"])):
			continue
		var live := LiveMatch.new()
		live.repo = career_repo
		live.club = org_id
		live.led[org_id] = true
		live.leaders.append(staff_id)
		live.run = SeriesRun.begin(career_repo, fixture, int(fixture["scheduled_day"]), dice, true)
		live.run.engine.keeps_replays = true
		var in_charge := ManagerDecisions.leaders(career_repo)
		for team: MatchEngine.SimTeam in [live.run.home, live.run.away]:
			live._motivation[team.id] = float((in_charge.get(team.id, {}) as Dictionary).get(&"motivation", 30))
			for player: MatchEngine.SimPlayer in team.players:
				live._people[player.id] = career_repo.person(player.id)
		return live
	return null


## The same match for every game that starts from the same number.
static func seeded(career_repo: CareerRepository, staff_id: String, dice_seed: int) -> LiveMatch:
	var dice := RandomNumberGenerator.new()
	dice.seed = dice_seed
	return today(career_repo, staff_id, dice)


## Lets everything in [param taken] happen again. False when something of it cannot.
func replay(taken: Array) -> bool:
	return taken.all(func(step: Variant) -> bool: return step is Array and take(step as Array).is_empty())


## Lets one of [member steps] happen. "" or why not.
func take(step: Array) -> String:
	var no := "That is not possible now."
	if step.is_empty() or stage == Stage.OVER:
		return no
	match str(step[0]):
		"start":
			if stage != Stage.BEFORE_MAP:
				return no
			start_map()
		"rounds":
			if stage != Stage.PLAYING:
				return no
			for round_number: int in clampi(HumanActions.whole(step, 1), 1, MOST_ROUNDS):
				play_round()
		"resume":
			if stage != Stage.BREAK:
				return no
			resume()
		"alone":
			finish_alone()
		"timeout":
			return "" if call_timeout(HumanActions.text(step, 1)) else no
		"talk":
			return "" if not talk(HumanActions.text(step, 1), HumanActions.text(step, 2)).is_empty() else no
		"style":
			return change_style(step[1] as Dictionary, HumanActions.text(step, 2)) if step.size() > 1 and step[1] is Dictionary else no
		"substitute":
			return substitute(HumanActions.text(step, 1), HumanActions.text(step, 2), HumanActions.text(step, 3))
		"comes":
			_note_step(step)
			led[HumanActions.text(step, 1)] = true
			if not leaders.has(HumanActions.text(step, 2)):
				leaders.append(HumanActions.text(step, 2))
		"goes":
			_note_step(step)
			led.erase(HumanActions.text(step, 1))
		_:
			return no
	return ""


func _note_step(step: Array) -> void:
	if str(step[0]) == "rounds" and not steps.is_empty() and str(steps[-1][0]) == "rounds":
		steps[-1][1] = int(steps[-1][1]) + 1
	else:
		steps.append(step)


func own_team() -> MatchEngine.SimTeam:
	return _team(club)


func _team(id: String) -> MatchEngine.SimTeam:
	return run.home if run.home.id == id else run.away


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
	_note_step(["start"])
	_begin_map()


func _begin_map() -> void:
	run.start_map()
	notes.clear()
	timeouts = {run.home.id: TIMEOUTS, run.away.id: TIMEOUTS}
	_talks = {run.home.id: 0, run.away.id: 0}
	stage = Stage.PLAYING


## Plays one round. Stops at half-time and at the end of the map.
func play_round() -> void:
	if stage != Stage.PLAYING:
		return
	_note_step(["rounds", 1])
	if not run.step_round():
		run.finish_map()
		stage = Stage.OVER if run.is_over() else Stage.BEFORE_MAP
		return
	var played := run.engine.rounds_log.size()
	if played == run.engine.max_rounds:
		_stop("Half-time")
	for team: MatchEngine.SimTeam in [run.home, run.away]:
		if led.has(team.id):
			continue
		if stage == Stage.BREAK:
			_staff_talk(team)
		elif team.loss_streak >= RIVAL_STOPS_AT and timeouts[team.id] > 0:
			timeouts[team.id] -= 1
			notes.append("Round %d: %s take a time-out." % [played, team.name])
			_staff_talk(team)


func _stop(why: String) -> void:
	stage = Stage.BREAK
	break_name = why
	said.clear()


func call_timeout(team_id: String = club) -> bool:
	if stage != Stage.PLAYING or timeouts.get(team_id, 0) <= 0:
		return false
	_note_step(["timeout", team_id])
	timeouts[team_id] -= 1
	notes.append("Round %d: %s take a time-out." % [run.engine.rounds_log.size(), _team(team_id).name])
	_stop("Time-out")
	return true


func resume() -> void:
	if stage == Stage.BREAK:
		_note_step(["resume"])
		stage = Stage.PLAYING


## The rest without a human: no more talks from either side.
func finish_alone() -> void:
	if stage == Stage.OVER:
		return
	_note_step(["alone"])
	while stage != Stage.OVER:
		if stage == Stage.BEFORE_MAP:
			_begin_map()
		while run.step_round():
			pass
		run.finish_map()
		stage = Stage.OVER if run.is_over() else Stage.BEFORE_MAP


# --- What the manager does -------------------------------------------------------------------

## Speaks to a team in a break, once. Returns how each player took it: [{id, name, value}].
func talk(kind: String, team_id: String = club) -> Array[Dictionary]:
	if stage != Stage.BREAK or said.has(team_id) or not led.has(team_id) or not TeamTalk.KINDS.has(kind):
		return []
	_note_step(["talk", kind, team_id])
	var answers := _talk(_team(team_id), kind)
	said[team_id] = answers
	return answers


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


## A manager of the world says what suits their players, if they read them well.
func _staff_talk(team: MatchEngine.SimTeam) -> void:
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
func change_style(style: Dictionary, team_id: String = club) -> String:
	if stage != Stage.BREAK:
		return "Changes are made at half-time and in time-outs."
	if not repo.manager.runs(team_id, HumanManager.TACTICS):
		return "Your staff decide how the team plays."
	var team := _team(team_id)
	var wanted := TeamStyle.parse(style)
	_note_step(["style", wanted, team_id])
	CareerSeriesEngine.play_differently(team, wanted, CareerSeriesEngine.nature_of(team), 0.0)
	return ""


## Substitutes who can come in.
func bench(team_id: String = club) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var playing := SeriesRun.ids_of(_team(team_id))
	var conditions := repo.team.squad_conditions(team_id)
	for member: Dictionary in repo.roster(team_id):
		var player := member["player"] as CareerRecords.PlayerRecord
		if not playing.has(player.id) and not PlayerCondition.is_out(conditions.get(player.id, {}), run.day):
			found.append(member)
	return found


## Changes a player between maps. "" or why not.
func substitute(out_id: String, in_id: String, team_id: String = club) -> String:
	if stage != Stage.BEFORE_MAP:
		return "Players are changed between maps."
	if not repo.manager.runs(team_id, HumanManager.LINEUP):
		return "Your staff pick the team."
	var team := _team(team_id)
	for member: Dictionary in bench(team_id):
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
			_note_step(["substitute", out_id, in_id, team_id])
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

## Writes the finished series into the world. False when it could not. [param time_passes]: the clock moves on
## by the length of the match (with friends here they may still have something to do before that).
func save(time_passes: bool = true) -> bool:
	if saved or stage != Stage.OVER:
		return saved
	var fixture := run.fixture
	# Two friends may meet each other: the match counts once.
	if repo.manager.is_played(int(fixture["id"])):
		return false
	saved = repo.transaction(func() -> bool:
		return run.conclude() and repo.store_league_score(int(fixture["id"]), run.score.x, run.score.y) \
			and (not time_passes or CareerCalendar.advance_until(repo, _over_at())) \
			and WorldSimulation.apply_series(repo, run.home.id, run.away.id, run.score, int(fixture["best_of"]), int(fixture["tier"]), run.day, run.rng) \
			and leaders.all(func(human: String) -> bool: return repo.manager.set_seen_series(human, int(fixture["id"]))))
	return saved


func _over_at() -> Vector2i:
	var start := Vector2i(int(run.fixture["scheduled_day"]), int(run.fixture["kick_off"]))
	var now := repo.now()
	var rounds := 0
	for played: Dictionary in run.finished:
		var map_score: Vector2i = played["score"]
		rounds += map_score.x + map_score.y
	return MatchTimes.end_of(now if now > start else start, rounds, run.finished.size() - 1)
