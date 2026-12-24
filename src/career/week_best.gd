class_name WeekBest
extends RefCounted
## The five of the week, from Monday to Sunday: who played best for their clubs, whatever the level, with an in-game leader and a
## sniper among them. Told every Monday. Nothing is stored: the week can be worked out from its maps at any time.

const DAYS: int = 7
const LEAST_MAPS: int = 3
## Fewer clubs than this and there is no week to speak of.
const LEAST_PLAYERS: int = 20


## The Monday of the last week that is over on [param day].
static func last_monday(day: int) -> int:
	return day - GameDate.weekday(day) - DAYS


## The Monday of the latest week that was worth a team, or -1 when there was none in the last [param weeks].
static func latest(repo: CareerRepository, weeks: int = 8) -> int:
	var monday := last_monday(repo.current_day())
	for back: int in weeks:
		var start := monday - back * DAYS
		if start >= 0 and lines(repo, start).size() >= LEAST_PLAYERS:
			return start
	return -1


## Everybody who played enough in the week from [param monday], the best first ([method SeasonAwards.lines_between]).
static func lines(repo: CareerRepository, monday: int) -> Array[Dictionary]:
	return SeasonAwards.lines_between(repo, monday, monday + DAYS - 1, LEAST_MAPS, {})


## Every morning; something happens on Mondays.
static func daily(repo: CareerRepository, day: int, _rng: RandomNumberGenerator) -> bool:
	if GameDate.weekday(day) != 0 or day < DAYS:
		return true
	var all := lines(repo, last_monday(day))
	if all.size() < LEAST_PLAYERS:
		return true
	var five := SeasonAwards.best_five(all)
	for line: Dictionary in five:
		var id := str(line["player_id"])
		if int(line["is_human"]) == 1 and not repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.HEADLINE,
				"You are in the team of the week, with a %.2f rating over %d maps!" % [float(line["rating"]), int(line["maps"])], id, "", id):
			return false
	return repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.MINOR, "Team of the week: %s. Best of all: %s, with a %.2f rating." % [
		", ".join(five.map(func(line: Dictionary) -> String: return str(line["nickname"]))), five[0]["nickname"], float(five[0]["rating"])],
		str(five[0]["player_id"]), "" if five[0]["organisation_id"] == null else str(five[0]["organisation_id"]))
