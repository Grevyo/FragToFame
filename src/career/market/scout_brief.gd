class_name ScoutBrief
extends RefCounted
## What a human manager tells their scouts to look for: a role, a part of the world, an age, and whether the player has to be easy to
## get. The staff then spend their weeks on people like that ([ClubKnowledge]), and on Mondays name the best they have found, by what
## they have seen themselves: with poor judges it can be wrong.

## How sure the staff have to be before they name somebody.
const SURE: float = 40.0
## Months left on a contract that count as easy to get.
const RUNS_OUT: int = 270
## The names on the list at a time: after that somebody has to be better than the least of them. Names grow old after so many days.
const NAMES: int = 3
const FRESH_DAYS: int = 90
const AGES: Array[int] = [0, 19, 22, 26]


## Whether somebody fits. [param player]: preferred_role, region_id, birth_day, organisation_id, end_day. Pure.
static func fits(brief: Dictionary, player: Dictionary, day: int) -> bool:
	if brief.is_empty():
		return true
	if not str(brief["role"]).is_empty() and str(player["preferred_role"]) != str(brief["role"]):
		return false
	if not str(brief["region_id"]).is_empty() and not CareerCatalog.regions_in(str(brief["region_id"])).has(str(player["region_id"])):
		return false
	if int(brief["max_age"]) > 0 and GameDate.age(int(player["birth_day"]), day) > int(brief["max_age"]):
		return false
	return int(brief["easy"]) == 0 or str(player["organisation_id"]).is_empty() or int(player["end_day"]) - day <= RUNS_OUT


static func save(repo: CareerRepository, org_id: String, role: String, region_id: String, max_age: int, easy: bool) -> String:
	if (not role.is_empty() and not CareerCatalog.ROLES.has(StringName(role))) or (not region_id.is_empty() and not CareerCatalog.REGIONS.has(region_id)) or max_age < 0:
		return "Nobody can look for that."
	return "" if repo.board.set_brief(org_id, role, region_id, max_age, easy, repo.current_day()) else "That could not be saved."


## The best of what the staff have seen, for the clubs of humans: news for the manager, once for each player.
## [param own]: what the club knows, by player.
static func report(repo: CareerRepository, org: CareerRecords.OrganisationRecord, own: Dictionary, players: Array[Dictionary], squad: Array, day: int) -> bool:
	var brief := repo.board.brief(org.id)
	if brief.is_empty():
		return true
	# Whoever they name has to be better than somebody who plays now.
	var weakest := 99
	for member: Dictionary in squad:
		if int(member["is_substitute"]) == 0 and (str(brief["role"]).is_empty() or str(member["preferred_role"]) == str(brief["role"])):
			weakest = mini(weakest, int(member["rating"]))
	if weakest == 99:
		weakest = 0
	var told := repo.board.tips(org.id)
	var named: Array[float] = []
	for id: String in told:
		if told[id] > day - FRESH_DAYS and own.has(id):
			named.append(float((own[id] as Dictionary)["estimate"]))
	named.sort()
	var best: Dictionary = {}
	var most := float(weakest) if named.size() < NAMES else maxf(float(weakest), named[-NAMES])
	var reputation := repo.organisation_reputation(org.id)
	for player: Dictionary in players:
		var id := str(player["player_id"])
		var seen: Dictionary = own.get(id, {})
		if seen.is_empty() or told.has(id) or str(player["organisation_id"]) == org.id or float(seen["confidence"]) < SURE or not fits(brief, player, day):
			continue
		# Nobody is named who would never come.
		if not str(player["organisation_id"]).is_empty() and not WorldMarket.wants_move(int(player["tier"]), int(player["org_reputation"]), org.tier, reputation):
			continue
		if float(seen["estimate"]) > most:
			most = float(seen["estimate"])
			best = player
	if best.is_empty():
		return true
	var id := str(best["player_id"])
	var who := repo.get_player(id)
	var from := "a free agent" if str(best["organisation_id"]).is_empty() else "at %s" % repo.get_organisation(str(best["organisation_id"])).name
	return repo.board.add_tip(org.id, id, day) and repo.add_news(day, WorldSimulation.NEWS_CLUB, WorldSimulation.HEADLINE, "Your staff recommend %s, %s, %d, %s: about %d by what they have seen. The world says %d." % [
		who.nickname, CareerCatalog.role_name(who.preferred_role), who.age(day), from, roundi(most), int(best["rating"])], id, org.id, repo.manager.manager_of(org.id))
