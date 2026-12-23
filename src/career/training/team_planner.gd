class_name TeamPlanner
extends RefCounted
## How a team fills its week. The plan answers the team's situation (matches ahead, tiredness, how
## well it knows its system and the maps, how confident and how young the squad is) through the eyes
## of the manager who makes it: a demanding one works harder, a careful one notices tired players, a
## tactician drills the system and one who develops players leaves time for individual work. Pure rules.

const NORMAL: StringName = &"normal"
const TRAINING: StringName = &"training"
const LIGHT: StringName = &"light"
const BOOTCAMP: StringName = &"bootcamp"
const KIND_NAMES: Dictionary[StringName, String] = {NORMAL: "Match week", TRAINING: "Training week", LIGHT: "Light week",
	BOOTCAMP: "Bootcamp"}

## Sessions a team of each tier has time for in a full week: below the top, players have school or
## other work.
const TIME: Dictionary[int, int] = {1: 11, 2: 9, 3: 6, 4: 4}
const BOOTCAMP_SESSIONS: int = 12
const BOOTCAMP_GAP: int = 70
## The break after a run of matches, when the next one is not in sight.
const BREAK_DAYS: int = 21
## What a human manager's orders do: need added to the activity they put first, and how much a hard week asks.
const FOCUS_NEED: float = 1.3
const HARD: float = 1.3


## What the planner knows about a team.
class Situation extends RefCounted:
	var tier: int = 4
	## First day of the plan and how many days it covers (to the end of the week).
	var start_day: int = 0
	var days: int = 7
	## Days with a match in the plan, and days until the first match after it (-1: none known).
	var match_days: Array[int] = []
	var next_match_in: int = -1
	## Days since the last match (large when there was none).
	var last_match_ago: int = 1000
	## Squad averages, 0-100.
	var tiredness: float = 25.0
	var confidence: float = 60.0
	var understanding: float = 50.0
	var map_knowledge: float = 50.0
	## Share of the squad still young enough to be mostly learning.
	var young: float = 0.3
	## The manager's (or stand-in's) abilities and qualities, and the best at the club at looking after
	## people and at studying opponents (1-100).
	var manager: Dictionary = {}
	var care: float = 30.0
	var analysis: float = 30.0
	var can_afford_camp: bool = false
	var days_since_camp: int = 1000
	## A human manager's orders ([ManagerStore]: intensity, focus, camp), or {}.
	var orders: Dictionary = {}


## What kind of week it will be and why: [kind, reason].
static func kind_of(now: Situation) -> Array:
	var intensity := str(now.orders.get("intensity", "staff"))
	if int(now.orders.get("camp", 0)) == 1 and now.match_days.is_empty() and now.days == 7 and now.can_afford_camp:
		return [BOOTCAMP, "A free week: away together, as you asked"]
	if intensity == "light":
		return [LIGHT, "An easy week, as you asked"]
	if intensity != "staff":
		return [NORMAL if not now.match_days.is_empty() else TRAINING, "%s, as you asked" % ("A hard week" if intensity == "hard" else "An ordinary week")]
	var drive := (int(now.manager.get("professionalism", 10)) + int(now.manager.get("ambition", 10))) / 2.0
	var worn := now.tiredness > 58.0 - 0.2 * now.care
	if not now.match_days.is_empty():
		return [LIGHT, "The squad is worn out, so work is kept to a minimum around the match"] if worn else [NORMAL, "Preparing for this week's match"]
	if worn:
		return [LIGHT, "No match this week: time to recover"]
	var far := now.next_match_in < 0 or now.next_match_in > BREAK_DAYS
	if far and now.last_match_ago <= BREAK_DAYS:
		return [LIGHT, "The matches are over for now: a break before the work starts again"]
	if far:
		return [TRAINING, "No matches for a while: time to get better"]
	if now.orders.is_empty() and now.days == 7 and now.can_afford_camp and drive >= 11.0 and now.days_since_camp >= BOOTCAMP_GAP:
		return [BOOTCAMP, "A free week before the next match: away together to prepare"]
	return [TRAINING, "No match this week: time to work"]


## How many sessions the manager asks for.
static func volume(now: Situation, kind: StringName) -> int:
	if kind == BOOTCAMP:
		return BOOTCAMP_SESSIONS
	var wanted: float = TIME.get(now.tier, TIME[4]) * (0.7 + 0.03 * int(now.manager.get("professionalism", 10)))
	var intensity := str(now.orders.get("intensity", "staff"))
	if intensity == "hard":
		wanted *= HARD
	elif intensity == "staff":
		wanted *= 1.0 - now.care / 100.0 * clampf((now.tiredness - 35.0) / 45.0, 0.0, 0.8)
	if kind == LIGHT:
		wanted *= 0.45
	return maxi(roundi(wanted * now.days / 7.0), 1)


## How much the team needs each activity, as the manager sees it.
static func needs(now: Situation) -> Dictionary[StringName, float]:
	var lean := func(ability: StringName) -> float: return (int(now.manager.get(ability, 50)) - 55) / 60.0
	var playing := not now.match_days.is_empty()
	var wanted: Dictionary[StringName, float] = {
		TeamSessions.TACTICS: maxf(1.0 + (60.0 - now.understanding) / 35.0 + float(lean.call(&"tactics")), 0.2),
		TeamSessions.MAP: maxf(0.9 + (60.0 - now.map_knowledge) / 35.0, 0.2),
		TeamSessions.INDIVIDUAL: maxf(0.8 + 0.9 * now.young + float(lean.call(&"development")) + (int(now.manager.get("youth_trust", 10)) - 10) * 0.02, 0.2),
		TeamSessions.SCRIM: maxf(1.1 + (60.0 - now.confidence) / 45.0 + (0.0 if playing else 0.3), 0.2),
		TeamSessions.REVIEW: maxf((0.5 + (now.analysis - 50.0) / 80.0) * (1.0 if playing else 0.3), 0.05),
		TeamSessions.RECOVERY: maxf(0.15 + (now.tiredness - 30.0) / 30.0 * now.care / 60.0, 0.05),
	}
	var focus := StringName(str(now.orders.get("focus", "")))
	if wanted.has(focus):
		wanted[focus] += FOCUS_NEED
	return wanted


## The week: [{day, slot, activity}], nothing on match days, one light session on the days around
## them, and at least one day off a week.
static func plan(now: Situation, kind: StringName) -> Array[Dictionary]:
	var free: Array[Vector2i] = []
	var careful: Array[int] = []
	for day: int in range(now.start_day, now.start_day + now.days):
		if now.match_days.has(day):
			continue
		if now.match_days.has(day + 1) or now.match_days.has(day - 1):
			careful.append(day)
	var day_off := _day_off(now, careful)
	for slot: int in 2:
		for day: int in range(now.start_day, now.start_day + now.days):
			if now.match_days.has(day) or day == day_off or (slot == 1 and careful.has(day)):
				continue
			free.append(Vector2i(day, slot))
	var wanted := needs(now)
	if kind == LIGHT:
		wanted[TeamSessions.RECOVERY] += 1.5
		wanted[TeamSessions.SCRIM] *= 0.4
	var given: Dictionary[StringName, int] = {}
	var sessions: Array[Dictionary] = []
	for place: Vector2i in _spread(free, volume(now, kind)):
		var best := TeamSessions.TACTICS
		var best_need := -1.0
		for activity: StringName in TeamSessions.ACTIVITIES:
			var need: float = wanted[activity] / (1.0 + given.get(activity, 0))
			if careful.has(place.x):
				# Nobody is worked hard the day before a match or the day after one.
				if activity in [TeamSessions.SCRIM, TeamSessions.INDIVIDUAL]:
					continue
				if activity == TeamSessions.REVIEW and now.match_days.has(place.x + 1):
					need *= 1.6
				elif activity == TeamSessions.RECOVERY and now.match_days.has(place.x - 1):
					need *= 2.0
			if need > best_need:
				best_need = need
				best = activity
		given[best] = given.get(best, 0) + 1
		sessions.append({"day": place.x, "slot": place.y, "activity": best})
	sessions.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["day"]) * 2 + int(a["slot"]) < int(b["day"]) * 2 + int(b["slot"]))
	return sessions


## The day off: the last ordinary day of the week, or none when a part week is too short.
static func _day_off(now: Situation, careful: Array[int]) -> int:
	if now.days < 5:
		return -1
	for day: int in range(now.start_day + now.days - 1, now.start_day - 1, -1):
		if not now.match_days.has(day) and not careful.has(day):
			return day
	return -1


## [param count] of the [param free] places, first sessions of the day first, evenly over the week.
static func _spread(free: Array[Vector2i], count: int) -> Array[Vector2i]:
	var chosen: Array[Vector2i] = []
	for slot: int in 2:
		var places := free.filter(func(place: Vector2i) -> bool: return place.y == slot)
		var take := mini(count - chosen.size(), places.size())
		for i: int in take:
			@warning_ignore("integer_division")
			chosen.append(places[i * places.size() / take])
	return chosen
