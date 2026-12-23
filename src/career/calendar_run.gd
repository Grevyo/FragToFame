class_name CalendarRun
extends RefCounted
## A Continue or a holiday played one event at a time, so the hub can show the hours passing
## ([CareerCalendarOverlay]) instead of freezing until it is over. [method step] runs one event of a
## [CalendarDay] (or, on a holiday that simulates the player's matches, one match); [method run_all]
## runs to the end in one go, which is what [method CareerCalendar.continue_until_event] and
## [method CareerCalendar.holiday] do. The rules for when a run stops live here. It stops at the minute
## something happens, and the next run goes on from there.

enum Kind { CONTINUE, HOLIDAY }

const STOPPED: String = "You stopped the calendar."
const TALK: String = "%s wants to talk to you. Answer from Home."
const NEEDED: String = "Something needs %s."
const PRESS: String = "The press want a word with you. Answer from Home."

var kind: Kind = Kind.CONTINUE
var repo: CareerRepository
var player_id: String = ""
var dice: RandomNumberGenerator
## Day the run started on, and (holiday) the last day it may reach.
var start_day: int = 0
var target_day: int = 0
## Holiday: 0 stops at the next inbox message.
var requested_days: int = 0
var simulate_matches: bool = false
## Maps of the player's own matches simulated on a holiday.
var simulated: int = 0
## Midnights passed so far.
var days: int:
	get:
		return repo.current_day() - start_day if repo != null else 0
## Series simulated so far.
var series_played: int = 0
## Friends who are in the world now, by manager id: the calendar stops for them too.
var friends: Array[String] = []
## Set by the player to end the run before the next event.
var stop_requested: bool = false
## The finished run's outcome ({days, reason, ok}, plus "simulated" on a holiday); empty while running.
var outcome: Dictionary = {}
## The time being played, or null in between.
var _day: CalendarDay = null
## When the run began, and what had been said by then (news, talks and questions by key).
var _began: Vector2i = Vector2i.ZERO
var _known: Dictionary[String, bool] = {}
## A result of a human's team that is told when the match is over: {at, reason}.
var _result: Dictionary = {}
## What happened last: {day, minute, label, detail, kind} ({} before anything has).
var _now: Dictionary = {}


static func continue_run(career_repo: CareerRepository, human_id: String, rng: RandomNumberGenerator = null) -> CalendarRun:
	var run := CalendarRun.new()
	run.kind = Kind.CONTINUE
	run._setup(career_repo, human_id, rng)
	return run


## [param length] > 0 runs that many days; 0 runs until the next inbox message (a headline); -1
## runs to the end of the year. [param simulate_own] (development) simulates the player's matches
## instead of stopping for them.
static func holiday_run(career_repo: CareerRepository, human_id: String, length: int, simulate_own: bool,
		rng: RandomNumberGenerator = null) -> CalendarRun:
	var run := CalendarRun.new()
	run.kind = Kind.HOLIDAY
	run._setup(career_repo, human_id, rng)
	run.requested_days = length
	run.simulate_matches = simulate_own
	run.target_day = run.start_day + length
	if length == 0:
		run.target_day = run.start_day + CareerCalendar.HOLIDAY_INBOX_LIMIT
	elif length < 0:
		run.target_day = GameDate.make(GameDate.year_of(run.start_day) + 1, 1, 1) - 1
	return run


## A run that cannot start ([param reason]); already finished.
static func refused(reason: String, holiday: bool) -> CalendarRun:
	var run := CalendarRun.new()
	run.kind = Kind.HOLIDAY if holiday else Kind.CONTINUE
	run.outcome = {"days": 0, "reason": reason, "ok": false}
	if holiday:
		run.outcome["simulated"] = 0
	return run


func _setup(career_repo: CareerRepository, human_id: String, rng: RandomNumberGenerator) -> void:
	repo = career_repo
	player_id = human_id
	dice = rng
	if dice == null:
		dice = RandomNumberGenerator.new()
		dice.randomize()
	start_day = repo.current_day()
	_began = repo.now()


## "2 days" or "3 hours": how much time has passed.
func passed() -> String:
	var now := repo.now()
	var minutes := (now.x - _began.x) * GameDate.MINUTES_PER_DAY + now.y - _began.y
	if minutes < 60:
		return "%d minute%s" % [minutes, "" if minutes == 1 else "s"]
	var hours := roundi(minutes / 60.0)
	if hours < 24:
		return "%d hour%s" % [hours, "" if hours == 1 else "s"]
	var whole := roundi(minutes / float(GameDate.MINUTES_PER_DAY))
	return "%d day%s" % [whole, "" if whole == 1 else "s"]


func is_finished() -> bool:
	return not outcome.is_empty()


## Days the run is allowed to go (for a progress bar); 0 when open-ended.
func planned_days() -> int:
	if kind == Kind.CONTINUE:
		return 1 if _is_player() else CareerCalendar.CONTINUE_LIMIT
	return target_day - start_day if requested_days != 0 else 0


## What happened last: {day, minute, label, detail, kind ("series", "world", "match")}; {}
## before the first event.
func now() -> Dictionary:
	return _now


## Runs one event. Returns true while the run goes on.
func step() -> bool:
	if is_finished():
		return false
	if _known.is_empty():
		_known["began"] = true
		_whats_new()
	if stop_requested:
		_stop_at(repo.now(), STOPPED)
		return false
	if _day == null:
		_day = CalendarDay.start(repo, dice)
		if _day == null:
			_fail()
			return false
	var next := _day.next_at()
	var appointment := _appointment(next)
	# The world's work of that very minute comes first: whoever goes on from here would miss it.
	var work_first := str(_day.upcoming().get("kind", "")) == "world"
	if not appointment.is_empty() and ((appointment["at"] as Vector2i) < next or not work_first):
		_keep(appointment)
	else:
		_run_event()
	return not is_finished()


## Runs to the end and returns the outcome.
func run_all() -> Dictionary:
	while step():
		pass
	return outcome


func _run_event() -> void:
	var before := _day.series_played
	var waiting := not _day.upcoming().is_empty()
	var going := _day.step()
	series_played += _day.series_played - before
	var event := _day.last() if waiting else {}
	if not going:
		var stands := _day.succeeded()
		_day = null
		if not stands:
			_fail()
			return
	if event.is_empty():
		return
	_now = {"day": int(event["day"]), "minute": int(event["minute"]), "label": str(event["label"]),
		"detail": str(event["detail"]), "kind": str(event["kind"])}
	if event.has("score"):
		var score: Vector2i = event["score"]
		_now["score"] = [score.x, score.y]
	if kind == Kind.HOLIDAY and requested_days != 0:
		return
	var reason := _whats_new()
	if kind == Kind.CONTINUE and event.has("score"):
		var own := _own_result(event)
		if not own.is_empty():
			var score: Vector2i = event["score"]
			_result = {"at": MatchTimes.series_end(CalendarDay.next_time(event), int((event["fixture"] as Dictionary)["best_of"]), score), "reason": own}
	if not reason.is_empty():
		_stop_at(repo.now(), reason)


## What the run has to stop for at or before [param next], when the next event is: the next match of a human who is
## here, a match their team is about to play, or the end of the run. {at, kind, who}, or {}.
func _appointment(next: Vector2i) -> Dictionary:
	var now := repo.now()
	var found: Dictionary = {}
	for human: String in _humans():
		var booked := repo.pending_fixture(human)
		if booked == null:
			continue
		var at := Vector2i(booked.scheduled_day, booked.kick_off)
		at = now if at < now else at
		if at <= next and (found.is_empty() or at < (found["at"] as Vector2i)):
			found = {"at": at, "kind": "match", "who": human}
	if found.is_empty() and kind == Kind.CONTINUE and _is_team_match(_day.upcoming()) and next > _began:
		found = {"at": next, "kind": "team", "who": ""}
	if not _result.is_empty() and (_result["at"] as Vector2i) <= next and (found.is_empty() or (_result["at"] as Vector2i) < (found["at"] as Vector2i)):
		found = {"at": _result["at"], "kind": "result", "who": ""}
	var end := _end()
	if end <= next and (found.is_empty() or end < (found["at"] as Vector2i)):
		found = {"at": end, "kind": "end", "who": ""}
	return found


## When the run is over if nothing happens.
func _end() -> Vector2i:
	if kind == Kind.HOLIDAY:
		return Vector2i(target_day, CalendarDay.MIDDAY)
	if _is_player():
		return Vector2i(_began.x + (0 if _began.y < CareerCalendar.NEW_DAY_AT else 1), CareerCalendar.NEW_DAY_AT)
	return Vector2i(_began.x + CareerCalendar.CONTINUE_LIMIT, CalendarDay.MIDDAY)


func _keep(appointment: Dictionary) -> void:
	var at: Vector2i = appointment["at"]
	var who := str(appointment["who"])
	match str(appointment["kind"]):
		"end":
			_stop_at(at, "Back from holiday." if kind == Kind.HOLIDAY else _nothing_happened())
		"result":
			_stop_at(at, str(_result["reason"]))
		"team":
			var fixture := _day.upcoming()["fixture"] as Dictionary
			_stop_at(at, "Match day: %s vs %s. Lead it from Home, or Continue and leave it to your staff." % [fixture["home_name"], fixture["away_name"]])
		_:
			if who != player_id:
				_stop_at(at, "%s still has a match to play." % repo.human_name(who))
			elif kind == Kind.HOLIDAY and simulate_matches:
				_simulate_own(at)
			else:
				_stop_at(at, CareerCalendar.MATCH_DAY if at > _began or kind == Kind.HOLIDAY else CareerCalendar.BLOCKED_BY_FIXTURE)


## Ends the run at [param at], keeping what has happened.
func _stop_at(at: Vector2i, reason: String) -> void:
	if _day != null:
		var stands := _day.pause(at)
		_day = null
		if not stands:
			_fail()
			return
	_finish(reason)


func _finish(reason: String) -> void:
	if kind == Kind.HOLIDAY:
		_holiday_end(reason)
	else:
		outcome = {"days": days, "reason": reason, "ok": repo.now() > _began}


func _fail() -> void:
	_finish("Could not advance the calendar: %s" % repo.db.last_error)


func _simulate_own(at: Vector2i) -> void:
	var stands := _day.pause(at)
	_day = null
	if not stands:
		_fail()
		return
	var pending := repo.pending_fixture(player_id)
	var played := CareerMatchSimulator.simulate_pending(repo, player_id, dice)
	if not bool(played["ok"]):
		_holiday_end(str(played["message"]))
		return
	simulated += int(played["maps"])
	_now = {"day": pending.scheduled_day, "minute": pending.kick_off, "label": "%s vs %s" % [pending.setup.home_team_name,
		pending.setup.away_team_name], "detail": "Your match (simulated)", "kind": "match"}


func _is_player() -> bool:
	return not player_id.is_empty() and not repo.human_profile(player_id).is_empty()


func _nothing_happened() -> String:
	if not _is_player():
		return CareerCalendar.QUIET_MONTH
	return CareerCalendar.NEW_DAY_UNSIGNED if repo.active_contract(player_id) == null else CareerCalendar.NEW_DAY


## The human whose game this is, and the friends who are here.
func _humans() -> Array[String]:
	var found: Array[String] = []
	for id: String in [player_id if not player_id.is_empty() else repo.reader] + friends:
		if not id.is_empty() and not found.has(id):
			found.append(id)
	return found


func _is_team_match(event: Dictionary) -> bool:
	return event.has("fixture") and not _leader_of(event["fixture"] as Dictionary).is_empty()


## The human who is here and manages a team of [param fixture], or "".
func _leader_of(fixture: Dictionary) -> String:
	for human: String in _humans():
		var club := repo.manager.club_of(human)
		if not club.is_empty() and club in [str(fixture["home_id"]), str(fixture["away_id"])]:
			return human
	return ""


func _own_result(event: Dictionary) -> String:
	var leader := _leader_of(event["fixture"] as Dictionary)
	if leader.is_empty():
		return ""
	return _team_match(repo, leader, repo.current_day()) if leader == _humans()[0] else NEEDED % repo.human_name(leader)


## The first thing said since the last look that a human who is here has to hear, or "".
func _whats_new() -> String:
	var reason := ""
	var today := repo.current_day()
	var humans := _humans()
	for story: Dictionary in repo.news_on(today, WorldSimulation.HEADLINE, true):
		var whose := "" if story["human_id"] == null else str(story["human_id"])
		if _is_news("news|%d" % int(story["id"])) and reason.is_empty() and (whose.is_empty() or humans.is_empty() or humans.has(whose)):
			reason = str(story["headline"]) if whose.is_empty() or humans.is_empty() or whose == humans[0] else NEEDED % repo.human_name(whose)
	if kind == Kind.HOLIDAY:
		return reason
	for human: String in humans:
		var own := human == humans[0]
		var talk := PlayerTalks.waiting(repo, human)
		if not talk.is_empty() and _is_news("talk|%d" % int(talk["id"])) and reason.is_empty():
			reason = TALK % talk["nickname"] if own else NEEDED % repo.human_name(human)
		var question := PressRoom.waiting(repo, human)
		if not question.is_empty() and _is_news("press|%d" % int(question["id"])) and reason.is_empty():
			reason = PRESS if own else NEEDED % repo.human_name(human)
	return reason


func _is_news(key: String) -> bool:
	if _known.has(key):
		return false
	_known[key] = true
	return true


## Why [param human_id] is needed now, or "": their match, their team's, else what has just been said
## (a headline, a talk or a question). For a friend's game, which did not run the calendar itself.
static func news_for(career_repo: CareerRepository, human_id: String, today: int) -> String:
	if _has_to_play(career_repo, human_id, today):
		return CareerCalendar.MATCH_DAY
	var team_news := _team_match(career_repo, human_id, today)
	if not team_news.is_empty():
		return team_news
	for story: Dictionary in career_repo.news_on(today, WorldSimulation.HEADLINE, true):
		if int(story["minute"]) >= career_repo.clock() and (story["human_id"] == null or human_id.is_empty() or str(story["human_id"]) == human_id):
			return str(story["headline"])
	var talk := PlayerTalks.waiting(career_repo, human_id)
	if not talk.is_empty() and int(talk["day"]) == today:
		return TALK % talk["nickname"]
	var question := PressRoom.waiting(career_repo, human_id)
	return PRESS if not question.is_empty() and int(question["day"]) == today else ""


## Whether a match of [param human_id] is due.
static func _has_to_play(career_repo: CareerRepository, human_id: String, today: int) -> bool:
	var booked := career_repo.pending_fixture(human_id)
	return booked != null and Vector2i(booked.scheduled_day, booked.kick_off) <= Vector2i(today, career_repo.clock())


## Manager Career: today's result of the human's team, or the match it still plays, or "".
static func _team_match(career_repo: CareerRepository, human_id: String, today: int) -> String:
	var club := career_repo.manager.club_of(human_id)
	if club.is_empty():
		return ""
	var parts: PackedStringArray = []
	var played := career_repo.manager.series_on(club, today)
	if not played.is_empty() and played["home_maps"] != null and not career_repo.manager.has_seen(human_id, int(played["id"])):
		var home := str(played["home_id"]) == club
		var score := Vector2i(int(played["home_maps"]), int(played["away_maps"])) if home else Vector2i(int(played["away_maps"]), int(played["home_maps"]))
		parts.append("%s %d-%d against %s." % ["Won" if score.x > score.y else "Lost", score.x, score.y, played["away_name"] if home else played["home_name"]])
	var next := career_repo.manager.series_on(club, today)
	if not next.is_empty() and next["home_maps"] == null:
		parts.append("Match day: %s vs %s. %s" % [next["home_name"], next["away_name"], "A friend plays in it themself."
			if career_repo.manager.played_by_hand(int(next["id"])) else "Lead it from Home, or Continue and leave it to your staff."])
	return " ".join(parts)


func _holiday_end(reason: String) -> void:
	var passed := days
	var text := "%d day%s · %s" % [passed, "" if passed == 1 else "s", reason]
	if simulated > 0:
		text += " (%d of your maps simulated)" % simulated
	outcome = {"days": passed, "reason": text, "ok": passed > 0 or simulated > 0, "simulated": simulated}
