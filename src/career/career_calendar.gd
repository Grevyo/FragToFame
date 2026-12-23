class_name CareerCalendar
extends RefCounted
## Moves a career's date and clock forward. Time passes in [CalendarDay]s: the series due at their kick-offs,
## round by round ([CareerSeriesEngine]), messages at their time of day, and the living world's morning
## ([WorldSimulation]: market, development, retirements, rookies, new seasons and news).

const BLOCKED_BY_FIXTURE: String = "You have a match scheduled. Play it before you go on."
## Continue never runs further than this without stopping.
const CONTINUE_LIMIT: int = 31
const MATCH_DAY: String = "Time for your match."
## A player decides every day what to do with it: Continue stops at this time of the next morning.
const NEW_DAY_AT: int = 9 * 60
const NEW_DAY: String = "A new day."
const NEW_DAY_UNSIGNED: String = "A new day. Queue for a match so that clubs can see you."
const QUIET_MONTH: String = "A month passed with nothing that needs you."
## A holiday "until the next inbox message" ends after this many days at the latest.
const HOLIDAY_INBOX_LIMIT: int = 365


## Sets the date to midday of [param day] (never backwards), resolving everything due before it.
static func advance_to(repo: CareerRepository, day: int, rng: RandomNumberGenerator = null) -> bool:
	return day <= repo.current_day() or advance_until(repo, Vector2i(day, CalendarDay.MIDDAY), rng)


## Lets time pass until [param at] (day, minute), with everything that happens on the way. Joins an
## enclosing transaction (match results call it while saving the score).
static func advance_until(repo: CareerRepository, at: Vector2i, rng: RandomNumberGenerator = null) -> bool:
	if at <= repo.now():
		return true
	var dice := rng
	if dice == null:
		dice = RandomNumberGenerator.new()
		dice.randomize()
	return repo.transaction(func() -> bool:
		while repo.now() < at:
			var calendar_day := CalendarDay.start(repo, dice)
			if calendar_day == null or not calendar_day.run_until(at):
				return false
		return true)


## FM-style Continue: time runs until something needs the human (their match begins, a message or a
## headline comes in, their team has played), a player's next day begins, or a manager's
## [constant CONTINUE_LIMIT] days pass. Returns {days: int, reason: String, ok: bool}; ok is
## false when no time could pass (reason says why).
## The hub runs the same [CalendarRun] an event at a time to show the time passing.
static func continue_until_event(repo: CareerRepository, player_id: String, rng: RandomNumberGenerator = null) -> Dictionary:
	return CalendarRun.continue_run(repo, player_id, rng).run_all()


## Holiday: runs days on its own. [param days] > 0 runs that many days; 0 runs until the next
## inbox message (a headline); -1 runs to the end of the year. The player's own match stops it,
## unless [param simulate_matches] (development) simulates the match instead. Returns
## {days, reason, ok, simulated}.
static func holiday(repo: CareerRepository, player_id: String, days: int, simulate_matches: bool,
		rng: RandomNumberGenerator = null) -> Dictionary:
	return CalendarRun.holiday_run(repo, player_id, days, simulate_matches, rng).run_all()
