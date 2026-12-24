class_name Legends
extends RefCounted
## The Hall of Fame proper: retired players whose careers are among the best there have been. What counts is what they won and how they
## were honoured, and a little for being there; the measure rises by itself as the world gets older and better careers are finished.

## A career has to be one of this many best ever, and worth at least this much, with something won.
const BEST_EVER: int = 20
const LEAST: float = 25.0
## Maps for clubs that make a career: a reserve who watched others win is not a legend.
const LEAST_MAPS: int = 300
const WAITING_SHOWN: int = 10


## Whether a career belongs there. [param line]: {score, titles, maps}; [param place] among all careers, from 1. Pure.
static func belongs(line: Dictionary, place: int) -> bool:
	return place <= BEST_EVER and float(line["score"]) >= LEAST and int(line["titles"]) > 0 and int(line["maps"]) >= LEAST_MAPS


## The last evening of the year, after the prizes: who has retired and belongs is taken in.
static func yearly(repo: CareerRepository, day: int, _rng: RandomNumberGenerator) -> bool:
	if GameDate.day_of_year(day) != GameDate.DAYS_PER_YEAR - 1:
		return true
	var there: Dictionary[String, bool] = {}
	for legend: Dictionary in repo.awards.legends():
		there[str(legend["player_id"])] = true
	var careers := repo.awards.best_careers(BEST_EVER)
	for index: int in careers.size():
		var line := careers[index]
		var id := str(line["player_id"])
		if str(line["status"]) != "retired" or there.has(id) or not belongs(line, index + 1):
			continue
		var human := int(line["is_human"]) == 1
		var text := "%s, %s" % [title(line), words(line)]
		if not repo.awards.add_legend(id, GameDate.year_of(day), float(line["score"]), words(line), day) \
				or not repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.NOTABLE, "%s is taken into the Hall of Fame: %s." % [line["nickname"], words(line)], id):
			return false
		if human and not repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.HEADLINE, "You are taken into the Hall of Fame. %s." % text, id, "", _reader(repo, id)):
			return false
	return true


## A retired human may be a manager by now: the news is for whoever they are.
static func _reader(repo: CareerRepository, player_id: String) -> String:
	var staff := repo.world.staff_of_player(player_id)
	return player_id if staff.is_empty() else str(staff["id"])


static func title(line: Dictionary) -> String:
	return "One of the greatest" if float(line["score"]) >= LEAST * 4.0 else "One of the best there have been"


## "7 titles, player of the year twice, 640 maps". Pure.
static func words(line: Dictionary) -> String:
	var parts: PackedStringArray = []
	var titles := int(line["titles"])
	parts.append("%d title%s" % [titles, "" if titles == 1 else "s"])
	for honour: Array in [["best_player", "player of the year"], ["mvps", "most valuable player of an event"]]:
		var times := int(line[honour[0]])
		if times > 0:
			parts.append("%s%s" % [honour[1], "" if times == 1 else (" twice" if times == 2 else " %d times" % times)])
	parts.append("%d maps for clubs" % int(line["maps"]))
	return ", ".join(parts)
