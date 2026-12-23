class_name ManagerDecisions
extends RefCounted
## What managers decide apart from the training week ([TeamPlanner]): how the team plays, who starts,
## and which players they would like. Their character shows in all of it. A club without a manager is
## led by its coach until someone is found.

## Days between a manager's looks at whether the style still suits the squad.
const REVIEW_DAYS: int = 42
## A style this close to what the manager would now choose stays as it is.
const SETTLED: float = 8.0
## Part of the system a squad forgets when the style changes completely.
const RELEARN: float = 0.9
## How much recent maps count when judging a player: rating points per 1.00 of rating, and the maps
## that take full weight.
const FORM_WEIGHT: float = 14.0
const FORM_MAPS: float = 15.0
const FORM_DAYS: int = 60
const YOUNG_AGE: int = 23
## Someone given a place keeps it at least this long unless a substitute is better by this many points more.
const SETTLING_DAYS: int = 100
const SETTLING_POINTS: float = 5.0
const FRESH_TRUST: float = 60.0


## The people in charge: {org_id: {abilities and qualities, "id", "name", "caretaker"}}. Clubs with neither
## a manager nor a coach are left out.
static func leaders(repo: CareerRepository) -> Dictionary[String, Dictionary]:
	var abilities := repo.world.staff_abilities(false)
	var humans := repo.manager.humans()
	var found: Dictionary[String, Dictionary] = {}
	for person: Dictionary in repo.world.active_staff():
		if person["organisation_id"] == null:
			continue
		var org_id := str(person["organisation_id"])
		var manager := str(person["current_job"]) == String(StaffCatalog.MANAGER)
		if not manager and (str(person["current_job"]) != "coach" or found.has(org_id)):
			continue
		found[org_id] = leader_from(person, abilities.get(str(person["id"]), {}))
		found[org_id]["caretaker"] = not manager
		found[org_id]["is_human"] = humans.has(str(person["id"]))
	return found


static func leader_from(person: Dictionary, abilities: Dictionary) -> Dictionary:
	var leader := abilities.duplicate()
	for quality: StringName in StaffCatalog.QUALITIES + TeamStyle.PARTS:
		leader[quality] = int(person.get(String(quality), 10))
	leader["id"] = str(person["id"])
	leader["name"] = "%s %s" % [person["first_name"], person["last_name"]]
	leader["is_human"] = false
	return leader


# --- Style -----------------------------------------------------------------------------------

## Mondays (and on a career's first morning): whoever is in charge decides how the team plays. A new
## manager brings their own idea; one who stays only changes course when the squad has changed. A human
## manager's team plays as they set it ([method HumanManager.set_style]).
static func set_styles(repo: CareerRepository, day: int) -> bool:
	var approaches := repo.management.approaches()
	var monday := GameDate.weekday(day) == 0
	if not monday and approaches.size() >= repo.organisation_count():
		return true
	var in_charge := leaders(repo)
	var natures := squad_natures(repo)
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		var leader: Dictionary = in_charge.get(org.id, {})
		var squad: Dictionary = natures.get(org.id, TeamStyle.neutral())
		var now: Dictionary = approaches.get(org.id, {})
		if now.is_empty():
			var first := TeamStyle.choose(leader, squad)
			if not repo.management.set_approach(org.id, str(leader.get("id", "")), day, first, TeamStyle.suits(first, squad), FRESH_TRUST, day):
				return false
			continue
		if not monday:
			continue
		if repo.manager.runs(org.id, HumanManager.TACTICS):
			if not repo.management.set_approach(org.id, str(now["manager_id"]), int(now["since_day"]), TeamStyle.parse(now),
					TeamStyle.suits(TeamStyle.parse(now), squad), float(now["trust"]), day):
				return false
			continue
		var arrived: bool = not leader.is_empty() and str(now["manager_id"]) != str(leader["id"])
		if not arrived and day - int(now["reviewed_day"]) < REVIEW_DAYS:
			continue
		var style := TeamStyle.choose(leader, squad) if not leader.is_empty() else now
		var change := TeamStyle.distance(now, style)
		# A caretaker keeps things as they are.
		if change < SETTLED or bool(leader.get("caretaker", false)):
			style = now
			change = 0.0
		var since := day if arrived else int(now["since_day"])
		if not repo.management.set_approach(org.id, str(leader.get("id", now["manager_id"])), since, style, TeamStyle.suits(style, squad),
				FRESH_TRUST if arrived else float(now["trust"]), day):
			return false
		if change > 0.0 and not repo.management.unsettle(org.id, kept_after(change)):
			return false
		if change > 0.0 and org.tier <= 2 and not repo.add_news(day, WorldSimulation.NEWS_STAFF, WorldSimulation.MINOR,
				"%s changes how %s play: %s." % [leader["name"], org.name, TeamStyle.describe(style).to_lower()], "", org.id):
			return false
	return true


## Share of its system a squad still knows after a [param change] of style (0-100).
static func kept_after(change: float) -> float:
	return 1.0 - RELEARN * clampf(change / 100.0, 0.0, 1.0)


## What comes naturally to each organisation's starters, from what can be seen of them.
static func squad_natures(repo: CareerRepository) -> Dictionary[String, Dictionary]:
	var seen := repo.all_perceived()
	var traits := repo.all_traits()
	var squads: Dictionary[String, Array] = {}
	for member: Dictionary in repo.contracted_players():
		if int(member["is_substitute"]) == 0:
			var id := str(member["player_id"])
			(squads.get_or_add(str(member["organisation_id"]), []) as Array).append({"skills": seen.get(id, {}), "traits": traits.get(id, {})})
	var natures: Dictionary[String, Dictionary] = {}
	for org_id: String in squads:
		var players: Array[Dictionary] = []
		players.assign(squads[org_id])
		natures[org_id] = TeamStyle.nature(players)
	return natures


# --- Line-ups --------------------------------------------------------------------------------

## How good a manager thinks a player is for them: the rating everyone sees, what the player has shown
## lately, and a soft spot for young players (or experience).
static func view(rating: float, age: int, form: Dictionary, manager: Dictionary) -> float:
	var shown := (float(form.get("rating", 1.0)) - 1.0) * FORM_WEIGHT * minf(float(form.get("maps", 0)) / FORM_MAPS, 1.0)
	return rating + clampf(shown, -6.0, 6.0) + taste(age, manager)


## Points a manager adds for a player's age: those who trust young players look past what they lack.
static func taste(age: int, manager: Dictionary) -> float:
	return clampf((int(manager.get(&"youth_trust", 10)) - 10) * 0.08 * (YOUNG_AGE + 1 - age), -4.0, 4.0)


## Monthly: every manager looks at the five. A substitute they now rate above the weakest starter
## takes the place; loyal managers wait longer. Humans' places are decided by [CareerHumanContracts].
static func review_lineups(repo: CareerRepository, day: int) -> bool:
	var in_charge := leaders(repo)
	var ratings := repo.management.ratings_since(day - FORM_DAYS)
	var promises := repo.market.promises()
	var given := repo.life.given_a_place(day - SETTLING_DAYS)
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if repo.manager.runs(org.id, HumanManager.LINEUP):
			continue
		var manager: Dictionary = in_charge.get(org.id, {})
		var weakest: Dictionary = {}
		var challenger: Dictionary = {}
		var lowest := INF
		var highest := -INF
		for member: Dictionary in repo.roster(org.id):
			var player := member["player"] as CareerRecords.PlayerRecord
			if player.is_human:
				continue
			var worth := view(float(member["rating"]), player.age(day), ratings.get(player.id, {}), manager) \
				+ SquadPromises.weight(promises.get(player.id, {}), org.id, manager)
			if not (member["contract"] as CareerRecords.ContractRecord).is_substitute:
				if given.has(player.id):
					worth += SETTLING_POINTS
				if worth < lowest:
					lowest = worth
					weakest = member
			elif worth > highest:
				highest = worth
				challenger = member
		if weakest.is_empty() or challenger.is_empty():
			continue
		var newcomer := challenger["player"] as CareerRecords.PlayerRecord
		var starter := weakest["player"] as CareerRecords.PlayerRecord
		if highest < lowest + takeover_margin(newcomer.age(day), starter.age(day), manager) + maxf(repo.organisation_form(org.id), 0.0) / 15.0:
			continue
		if not repo.set_contract_substitute((weakest["contract"] as CareerRecords.ContractRecord).id, true) \
				or not repo.set_contract_substitute((challenger["contract"] as CareerRecords.ContractRecord).id, false) \
				or not Memories.remember(repo, starter.id, "dropped", org.id, day) or not Memories.remember(repo, newcomer.id, "chance", org.id, day) \
				or not repo.add_news(day, WorldSimulation.NEWS_SIGNING, WorldSimulation.NOTABLE if org.tier == 1 else WorldSimulation.MINOR,
				"%s takes %s's place in %s's starting five." % [newcomer.nickname, starter.nickname, org.name], newcomer.id, org.id):
			return false
	return true


## How much better a substitute must look: nothing for a prospect against an older player, otherwise
## more for a manager who stands by their players.
static func takeover_margin(newcomer_age: int, starter_age: int, manager: Dictionary) -> float:
	if newcomer_age <= WorldMarket.PROSPECT_AGE and starter_age > WorldMarket.PROSPECT_AGE:
		return 0.0
	return maxf(WorldMarket.TAKEOVER_MARGIN + (int(manager.get(&"loyalty", 10)) - 10) * 0.15, 0.5)


# --- Signings --------------------------------------------------------------------------------

## How eager a club is to change its team, around 1: ambitious owners and managers do not wait.
static func eagerness(manager: Dictionary, club: Dictionary) -> float:
	return 0.5 + 0.025 * (int(manager.get(&"ambition", 10)) + int(club.get("ambition", 10)))


## Whether a manager lets the five settle after the last newcomer ([param newest]: the day they joined) instead of
## changing it again: loyal and organised ones wait for months, and all of them less in a bad run.
static func gives_time(manager: Dictionary, newest: int, form: int, day: int) -> bool:
	var days := 40.0 + int(manager.get(&"loyalty", 10)) * 6.0 + float(manager.get(&"structure", 50)) * 0.6
	return day - newest < days * clampf(1.0 + form / 80.0, 0.25, 1.4)


## What the buyer's and the seller's negotiators make of an asking price.
static func bargain(fee: int, buyer: float, seller: float) -> int:
	return maxi(1000, roundi(fee * clampf(1.0 - (buyer - seller) / 250.0, 0.75, 1.25) / 1000.0) * 1000)
