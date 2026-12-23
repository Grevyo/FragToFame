class_name LedMatch
extends RefCounted
## A match day with its managers in the room. The one real [LiveMatch] runs here, in the game that owns the
## world; whoever leads a team asks for things to happen ([method ask]) and hears what did
## ([signal stepped]), in one order for everybody. When two friends' clubs meet, both may lead: play goes
## on when both are ready, and rounds follow each other on their own. A team whose manager is not here, or
## leaves, is led by its staff.

## Something happened in the match; [param number] counts from 1.
signal stepped(step: Array, number: int)
## Someone came, went or is ready.
signal changed()

## Seconds between rounds while two managers lead.
const ROUND_SECONDS: float = 1.2
const NOT_HERE: String = "You are not at this match."

var live: LiveMatch
var dice_seed: int = 0
## Who opened it: every copy starts from their side.
var opened_by: String = ""
## Humans who are here: {human_id: club}.
var here: Dictionary[String, String] = {}
## Clubs whose manager waits for play to go on.
var ready: Dictionary[String, bool] = {}
var count: int = 0
## Why the match could not be saved, "" when all is well.
var problem: String = ""
var closed: bool = false
## Whether the clock moves on with the match. Not while friends are here to do other things.
var time_passes: bool = true

var _wait: float = 0.0


## Opens today's match of the club [param human_id] manages, or null when there is none left to play.
static func open(repo: CareerRepository, human_id: String, first_seed: int) -> LedMatch:
	var live_match := LiveMatch.seeded(repo, human_id, first_seed)
	if live_match == null:
		return null
	var led := LedMatch.new()
	led.live = live_match
	led.dice_seed = first_seed
	led.opened_by = human_id
	led.here[human_id] = live_match.club
	return led


## Whether [param human_id] manages one of the two teams.
func concerns(human_id: String) -> bool:
	return not _team_of(human_id).is_empty()


## The human who manages the other team and is not here, or "".
func missing() -> String:
	for team: String in [live.run.home.id, live.run.away.id]:
		var human := live.repo.manager.manager_of(team)
		if not human.is_empty() and not here.has(human):
			return human
	return ""


func come(human_id: String) -> bool:
	if closed or here.has(human_id):
		return not closed
	var team := _team_of(human_id)
	if team.is_empty():
		return false
	here[human_id] = team
	ready.clear()
	_do(["comes", team, human_id])
	return true


## Their staff take over; when nobody is left the rest is played at once. A match that has not begun
## waits for the calendar as usual.
func go(human_id: String) -> void:
	if closed or not here.has(human_id):
		return
	var team := here[human_id]
	here.erase(human_id)
	ready.erase(team)
	if not here.is_empty():
		_do(["goes", team])
		_go_on()
	elif live.run.map_number == 0:
		closed = true
	else:
		_do(["alone"])


func everyone_goes() -> void:
	for human_id: String in here.keys():
		go(human_id)


## What a manager wants: [name, arguments...] as in [member LiveMatch.steps]. "" or why not.
func ask(human_id: String, what: Array) -> String:
	if closed or not here.has(human_id) or what.is_empty():
		return NOT_HERE
	var team := here[human_id]
	match str(what[0]):
		"start", "resume":
			if live.stage != (LiveMatch.Stage.BEFORE_MAP if str(what[0]) == "start" else LiveMatch.Stage.BREAK):
				return ""
			ready[team] = true
			_go_on()
			return ""
		"rounds":
			return _do(["rounds", HumanActions.whole(what, 1)]) if here.size() == 1 else "The game goes on by itself while both of you lead."
		"timeout":
			return _do(["timeout", team])
		"talk":
			return _do(["talk", HumanActions.text(what, 1), team])
		"style":
			var style := HumanActions.style(what, 1)
			return _do(["style", style, team]) if not style.is_empty() else "Choose how the team plays."
		"substitute":
			return _do(["substitute", HumanActions.text(what, 1), HumanActions.text(what, 2), team])
		"alone":
			if here.size() == 1:
				return _do(["alone"])
			go(human_id)
			return ""
	return NOT_HERE


## Rounds follow each other while two managers lead.
func pass_time(delta: float) -> void:
	if closed or here.size() < 2 or live.stage != LiveMatch.Stage.PLAYING:
		_wait = 0.0
		return
	_wait += delta
	if _wait >= ROUND_SECONDS:
		_wait = 0.0
		_do(["rounds", 1])


## What everyone at the match may know: {here, ready, over, score, problem}; clubs by ID.
func state() -> Dictionary:
	return {"here": here.values(), "ready": ready.keys(), "over": live.stage == LiveMatch.Stage.OVER, "score": live.run.score, "problem": problem}


func _team_of(human_id: String) -> String:
	var team := live.repo.manager.club_of(human_id)
	return team if not team.is_empty() and team in [live.run.home.id, live.run.away.id] else ""


func _go_on() -> void:
	if here.values().all(func(team: String) -> bool: return ready.has(team)) and live.stage in [LiveMatch.Stage.BEFORE_MAP, LiveMatch.Stage.BREAK]:
		ready.clear()
		_do(["start" if live.stage == LiveMatch.Stage.BEFORE_MAP else "resume"])
	else:
		changed.emit()


func _do(step: Array) -> String:
	var refusal := live.take(step)
	if not refusal.is_empty():
		return refusal
	count += 1
	if live.stage == LiveMatch.Stage.OVER:
		closed = true
		if not live.save(time_passes):
			problem = "The match could not be saved. %s" % live.repo.db.last_error
	stepped.emit(step, count)
	return ""
