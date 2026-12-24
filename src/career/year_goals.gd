class_name YearGoals
extends RefCounted
## What a human wants from a year: up to three goals of their own, a step beyond what they did the year before or where they stand now.
## Nobody else judges them and nothing depends on them; reaching one is told, and Year in Review keeps them all.

const MOST: int = 3
## Maps for a rating to say something about a year.
const RATED_MAPS: int = 30
const YOUNG: int = 19
## Goals that are only decided on the last evening of the year.
const AT_THE_END: Array[String] = ["rating", "rank", "win_rate"]


## What can be aimed for now: [{id, text, target, value}].
static func offers(repo: CareerRepository, human_id: String, manager: bool) -> Array[Dictionary]:
	var found := _manager_offers(repo, human_id) if manager else _player_offers(repo, human_id)
	var chosen: Dictionary[String, bool] = {}
	for goal: Dictionary in repo.social.goals(human_id, GameDate.year_of(repo.current_day())):
		chosen[str(goal["id"])] = true
	return found.filter(func(goal: Dictionary) -> bool: return not chosen.has(str(goal["id"])))


static func _goal(id: String, text: String, target: float) -> Dictionary:
	return {"id": id, "text": text, "target": target}


## 1234 → 1200, 987654 → 990000: two figures are enough for a goal. Pure.
static func rounded(value: float) -> int:
	var size := pow(10.0, maxf(floorf(log(maxf(value, 1.0)) / log(10.0)) - 1.0, 0.0))
	return roundi(value / size) * roundi(size)


static func _player_offers(repo: CareerRepository, id: String) -> Array[Dictionary]:
	var year := GameDate.year_of(repo.current_day())
	var all := OwnStatistics.matches(repo, id)
	var before := YearReview.player_year(repo, id, year - 1, all) if year > 1 else {}
	var contract := repo.active_contract(id)
	var fans := maxi(rounded(OwnFame.count(repo, id) * 1.5), 100)
	var won := maxi(rounded(int(before.get("wins", 0)) * 1.2), 20)
	var rating := snappedf(clampf(float(before["rating"]) + 0.05, 1.0, 1.4) if int(before.get("maps", 0)) >= RATED_MAPS else 1.05, 0.01)
	var found: Array[Dictionary] = [_goal("wins", "Win %d maps" % won, won), _goal("rating", "Average a %.2f rating over %d maps or more" % [rating, RATED_MAPS], rating),
		_goal("fans", "Have %s fans" % OwnFame.grouped(fans), fans)]
	if contract == null:
		var elo := CareerDevelopment.current_elo(repo, id) + 150
		found.append(_goal("elo", "Reach %d ELO" % elo, elo))
		found.append(_goal("club", "Play for a professional team", 1))
		return found
	var titles := (before.get("titles", []) as Array).size() + 1
	var money := maxi(rounded(int(before.get("earned", 0)) * 1.5), 20000)
	found.append(_goal("titles", "Win %s" % ("a title" if titles == 1 else "%d titles" % titles), titles))
	found.append(_goal("earned", "Earn %s" % CareerCatalog.format_money(money), money))
	var tier := repo.get_organisation(contract.organisation_id).tier
	if tier > 1:
		found.append(_goal("tier", "Play in tier %d or higher" % (tier - 1), 5 - (tier - 1)))
	if int(repo.nations.record_of(id).get("caps", 0)) == 0:
		found.append(_goal("cap", "Play for your country", 1))
	return found


static func _manager_offers(repo: CareerRepository, id: String) -> Array[Dictionary]:
	var club := repo.manager.club_of(id)
	if club.is_empty():
		return [_goal("club", "Take charge of a club", 1)]
	var year := GameDate.year_of(repo.current_day())
	var place := repo.circuit.position_of(club)
	var titles := repo.awards.club_titles_of(club, year - 1).size() + 1 if year > 1 else 1
	var found: Array[Dictionary] = [_goal("titles", "Win %s" % ("a title" if titles == 1 else "%d titles" % titles), titles), _goal("win_rate", "Win 60% of your series", 60),
		_goal("young", "Give a player of %d or younger 40 maps" % YOUNG, 40)]
	if place > 1:
		var aim := maxi(roundi(place * 0.7), 1)
		found.append(_goal("rank", "Finish the year %s in the world or better" % WorldSeasons.ordinal(aim), aim))
	var money := maxi(rounded(maxi(repo.organisation_balance(club), 0) * 1.3), 50000)
	found.append(_goal("money", "Have %s in the bank" % CareerCatalog.format_money(money), money))
	return found


# --- How far ----------------------------------------------------------------------------------

## Where a goal stands today.
static func value(repo: CareerRepository, human_id: String, manager: bool, goal: Dictionary) -> float:
	var year := int(goal["year"])
	if manager:
		return _manager_value(repo, human_id, str(goal["id"]), year)
	var own := YearReview.player_year(repo, human_id, year, OwnStatistics.matches(repo, human_id))
	var contract := repo.active_contract(human_id)
	match str(goal["id"]):
		"wins":
			return int(own["wins"])
		"rating":
			return float(own["rating"]) if int(own["maps"]) >= RATED_MAPS else 0.0
		"fans":
			return OwnFame.count(repo, human_id)
		"elo":
			return CareerDevelopment.current_elo(repo, human_id)
		"club":
			return 0.0 if contract == null else 1.0
		"titles":
			return (own["titles"] as Array).size()
		"earned":
			return int(own["earned"])
		"tier":
			return 0.0 if contract == null else 5.0 - repo.get_organisation(contract.organisation_id).tier
		"cap":
			return mini(int(repo.nations.record_of(human_id).get("caps", 0)), 1)
	return 0.0


static func _manager_value(repo: CareerRepository, id: String, goal: String, year: int) -> float:
	var club := repo.manager.club_of(id)
	if goal == "club":
		return 0.0 if club.is_empty() else 1.0
	if club.is_empty():
		return 0.0
	match goal:
		"titles":
			return repo.awards.club_titles_of(club, year).size()
		"win_rate":
			var record := repo.awards.club_record(club, YearReview.first_day(year), YearReview.first_day(year + 1) - 1)
			var played := int(record["won"]) + int(record["lost"])
			return 100.0 * int(record["won"]) / played if played > 0 else 0.0
		"young":
			return repo.stories.young_maps(club, YearReview.first_day(year), YOUNG)
		"rank":
			return repo.circuit.position_of(club)
		"money":
			return repo.organisation_balance(club)
	return 0.0


## A place in the ranking is better the lower it is. Pure.
static func is_met(goal: Dictionary, now: float) -> bool:
	return now > 0.0 and now <= float(goal["target"]) if str(goal["id"]) == "rank" else now >= float(goal["target"])


## Share of the way, for a bar. Pure.
static func share(goal: Dictionary, now: float) -> float:
	if now <= 0.0:
		return 0.0
	return clampf(float(goal["target"]) / now if str(goal["id"]) == "rank" else now / maxf(float(goal["target"]), 0.01), 0.0, 1.0)


# --- Choosing and judging ---------------------------------------------------------------------

static func choose(repo: CareerRepository, human_id: String, manager: bool, id: String) -> String:
	var year := GameDate.year_of(repo.current_day())
	if repo.social.goals(human_id, year).size() >= MOST:
		return "%d goals are enough for a year." % MOST
	for offer: Dictionary in offers(repo, human_id, manager):
		if str(offer["id"]) == id:
			return "" if repo.social.add_goal(human_id, year, id, str(offer["text"]), float(offer["target"])) else "That could not be saved."
	return "That is not a goal for you now."


static func drop(repo: CareerRepository, human_id: String, id: String) -> String:
	var year := GameDate.year_of(repo.current_day())
	for goal: Dictionary in repo.social.goals(human_id, year):
		if str(goal["id"]) == id:
			if int(goal["reached_day"]) >= 0:
				return "You have already reached it."
			return "" if repo.social.drop_goal(human_id, year, id) else "That could not be saved."
	return "You have no such goal."


## Mondays, and on the last evening of the year for all of them.
static func daily(repo: CareerRepository, day: int, _rng: RandomNumberGenerator) -> bool:
	var last := GameDate.day_of_year(day) == GameDate.DAYS_PER_YEAR - 1
	if not last and GameDate.weekday(day) != 0:
		return true
	var managers := repo.manager.humans()
	for goal: Dictionary in repo.social.open_goals(GameDate.year_of(day)):
		if not last and AT_THE_END.has(str(goal["id"])):
			continue
		var human := str(goal["human_id"])
		var manager := managers.has(human)
		if not is_met(goal, value(repo, human, manager, goal)):
			continue
		if not repo.social.reach_goal(human, int(goal["year"]), str(goal["id"]), day) or not repo.add_news(day, WorldSimulation.NEWS_PEOPLE, WorldSimulation.HEADLINE,
				"You have done what you set out to do this year: %s." % str(goal["text"]).to_lower().replace(" elo", " ELO"), "" if manager else human, "", human):
			return false
	return true
