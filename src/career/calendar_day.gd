class_name CalendarDay
extends RefCounted
## A stretch of time from now to the next midday, as timed events played one at a time: the training, series and
## messages of the afternoon and evening, then the new day's morning in the world ([method WorldSimulation.day_phases]).
## It can stop at any time ([method pause]) and the next one goes on from there: the career's date and clock
## say what has happened. Everything up to where it stops is one transaction, so failing never leaves half an event.
##
## Series involving an organisation with a human in its starting five are never simulated: those
## are the player's own matches. A benched human's organisation is simulated without them.

## The morning's work is done by now and nothing of the afternoon has begun.
const MIDDAY: int = 12 * 60 + 40
const TRAINING: int = 12 * 60 + 45
## Friends who did not come to play today have it done for them.
const MISSED: int = 23 * 60 + 30

var repo: CareerRepository
## The day whose midday this ends at.
var day: int = 0
var dice: RandomNumberGenerator
## {kind: "series"|"world", day, minute, label, ...}: "series" carries the fixture row, "world"
## the phase's work.
var events: Array[Dictionary] = []
var _next: int = 0
var _open: bool = false
## Series already played but not yet told, by fixture id: a day's series play side by side ([SeriesBatch]).
var _played: Dictionary[int, SeriesRun] = {}
var _failed: bool = false
## Series played so far this day.
var series_played: int = 0


## Opens the transaction and lists what happens. Returns null when the transaction cannot open.
static func start(career_repo: CareerRepository, rng: RandomNumberGenerator) -> CalendarDay:
	if not career_repo.begin_transaction():
		return null
	var calendar_day := CalendarDay.new()
	calendar_day.repo = career_repo
	calendar_day.dice = rng
	calendar_day._open = true
	calendar_day._list_events()
	return calendar_day


func _list_events() -> void:
	var now := repo.now()
	day = now.x + (1 if now.y >= MIDDAY else 0)
	if now.y >= MIDDAY:
		_list_afternoon(now)
	for phase: Dictionary in WorldSimulation.day_phases(day):
		if day > now.x or int(phase["minute"]) > now.y:
			_add_work(day, phase)


func _list_afternoon(now: Vector2i) -> void:
	if now.y < TRAINING:
		_add_work(now.x, {"minute": TRAINING, "label": "Team training", "work": TeamWeeks.run_day})
	for phase: Dictionary in WorldSimulation.later_phases(now.x):
		if int(phase["minute"]) > now.y:
			_add_work(now.x, phase)
	for phase: Dictionary in NationsCup.phases(repo, now.x):
		phase["minute"] = maxi(int(phase["minute"]), now.y)
		_add_work(now.x, phase)
	# Friends who were not here to play: what the world thinks of them plays for them.
	for friend: String in repo.manager.friends():
		var missed := repo.pending_fixture(friend)
		if missed != null and missed.scheduled_day <= now.x:
			_add_work(now.x, {"minute": maxi(MISSED, now.y), "label": "%s's match" % repo.human_name(friend), "work": _play_missed.bind(friend)})
	var human_org: Dictionary[String, bool] = {}
	for fixture: Dictionary in repo.unresolved_league_fixtures(day):
		var home := str(fixture["home_id"])
		var away := str(fixture["away_id"])
		for org_id: String in [home, away]:
			if not human_org.has(org_id):
				human_org[org_id] = repo.organisation_has_human_starter(org_id)
		if human_org[home] or human_org[away]:
			continue
		events.append({"kind": "series", "day": int(fixture["scheduled_day"]), "minute": int(fixture["kick_off"]),
			"label": "%s vs %s" % [fixture["home_name"], fixture["away_name"]], "detail": str(fixture["competition_name"]),
			"fixture": fixture, "order": events.size()})
	events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var first := Vector2i(int(a["day"]), int(a["minute"]))
		var second := Vector2i(int(b["day"]), int(b["minute"]))
		return first < second if first != second else int(a["order"]) < int(b["order"]))


func _add_work(on: int, phase: Dictionary) -> void:
	events.append({"kind": "world", "day": on, "minute": int(phase["minute"]), "label": str(phase["label"]), "detail": "", "work": phase["work"],
		"order": events.size()})


static func _play_missed(career_repo: CareerRepository, today: int, rng: RandomNumberGenerator, friend: String) -> bool:
	for attempt: int in CareerFixtures.TEAM_SIZE:
		var missed := career_repo.pending_fixture(friend)
		if missed == null or missed.scheduled_day > today:
			return true
		if not bool(CareerMatchSimulator.simulate_pending(career_repo, friend, rng, false)["ok"]):
			return false
	return true


func is_finished() -> bool:
	return not _open


## False once an event (or the commit) failed; the day was rolled back.
func succeeded() -> bool:
	return not _open and not _failed


## The next event to run ({} when none is left).
func upcoming() -> Dictionary:
	return events[_next] if _next < events.size() else {}


## The event that ran last ({} before the first).
func last() -> Dictionary:
	return events[_next - 1] if _next > 0 and _next <= events.size() else {}


## When the next event happens, or when this ends if there is none.
func next_at() -> Vector2i:
	var event := upcoming()
	return Vector2i(day, MIDDAY) if event.is_empty() else Vector2i(int(event["day"]), int(event["minute"]))


## Runs the next event; after the last one it is midday, and everything is committed. Returns true while
## it goes on.
func step() -> bool:
	if not _open:
		return false
	if _next < events.size():
		var event := events[_next]
		_next += 1
		if not _reach(next_time(event)) or not _run(event):
			_close(false)
			return false
		if _next < events.size():
			return true
	_close(_reach(Vector2i(day, MIDDAY)))
	return false


static func next_time(event: Dictionary) -> Vector2i:
	return Vector2i(int(event["day"]), int(event["minute"]))


## Time never goes back: what is overdue happens now.
func _reach(at: Vector2i) -> bool:
	return at <= repo.now() or repo.set_now(at)


## Stops here with what has happened so far, at [param at] (or now, if that is later).
func pause(at: Vector2i) -> bool:
	_close(_reach(at))
	return succeeded()


## Runs everything up to and including [param at]. Returns whether it stands.
func run_until(at: Vector2i) -> bool:
	while _open:
		if next_at() > at:
			return pause(at)
		step()
	return succeeded()


## Runs to midday. Returns whether it stands.
func run_all() -> bool:
	while step():
		pass
	return succeeded()


func _run(event: Dictionary) -> bool:
	if str(event["kind"]) == "world":
		return (event["work"] as Callable).call(repo, int(event["day"]), dice)
	var fixture := event["fixture"] as Dictionary
	var home := str(fixture["home_id"])
	var away := str(fixture["away_id"])
	var id := int(fixture["id"])
	if not _played.has(id):
		_play_ahead()
	var run := _played[id]
	_played.erase(id)
	var score := run.score
	if not run.conclude() or not repo.store_league_score(int(fixture["id"]), score.x, score.y):
		return false
	series_played += 1
	event["score"] = score
	return WorldSimulation.apply_series(repo, home, away, score, int(fixture["best_of"]), int(fixture["tier"]), repo.current_day(), dice)


## Plays the series being due now together with those after it, up to one whose team is already playing:
## that one starts from what the first left behind.
func _play_ahead() -> void:
	var busy: Dictionary[String, bool] = {}
	var together: Array[SeriesRun] = []
	for index: int in range(_next - 1, events.size()):
		var event := events[index]
		if str(event["kind"]) != "series":
			continue
		var fixture := event["fixture"] as Dictionary
		if busy.has(str(fixture["home_id"])) or busy.has(str(fixture["away_id"])):
			break
		busy[str(fixture["home_id"])] = true
		busy[str(fixture["away_id"])] = true
		var own_dice := RandomNumberGenerator.new()
		own_dice.seed = dice.randi()
		var run := SeriesRun.begin(repo, fixture, int(fixture["scheduled_day"]), own_dice, true)
		_played[int(fixture["id"])] = run
		if run.is_managed_by_human():
			run.play_out()
		else:
			run.prepare()
			together.append(run)
	SeriesBatch.play(together)


func _close(ok: bool) -> void:
	_open = false
	_failed = not repo.end_transaction(ok)
