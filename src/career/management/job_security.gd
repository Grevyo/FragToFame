class_name JobSecurity
extends RefCounted
## How long a manager keeps the job. Every Monday the owner sets the week's results against what the
## team should have managed: winning the matches it was favoured in earns little, losing them costs a
## lot. Ambitious owners expect more, impatient ones run out of trust sooner. A manager whose trust is
## gone is warned and has some weeks to turn things around; if that fails they are dismissed and paid off; the coach takes over until a new one is found
## ([method WorldStaff.find_managers]).

## Trust moved by one series lost that was sure to be won (or the other way round).
const PER_SERIES: float = 14.0
## Weekly share of the way back to [constant ORDINARY] when nothing speaks for or against.
const FADE: float = 0.02
const ORDINARY: float = 58.0
## Trust at which an owner of no patience and one of endless patience act.
const LIMIT: Vector2 = Vector2(42.0, 18.0)
## A new manager is given this long.
const GRACE_DAYS: int = 70
## Weeks between a warning and its end for an owner of no patience and one of endless patience, the trust that
## has to be won back, and how far below the limit nobody waits any longer.
const WARNING_WEEKS: Vector2 = Vector2(4.0, 10.0)
const WON_BACK: float = 6.0
const HOPELESS: float = 14.0
const SEVERANCE_MONTHS: int = 3
## Trust an owner gains or loses each week for a dressing room fully behind the manager or against them.
const ROOM: float = 5.0
## Below this ([method PlayerTalks.dressing_room]) the players are said to be lost.
const LOST_ROOM: float = -10.0


static func weekly(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	if GameDate.weekday(day) != 0 or day == 0:
		return true
	var earned := _week_against_expectations(repo, day)
	var managers := repo.management.managers()
	var approaches := repo.management.approaches()
	var reputation := _reputations(repo)
	for org_id: String in managers:
		var manager := managers[org_id]
		var approach: Dictionary = approaches.get(org_id, {})
		if approach.is_empty() or str(approach["manager_id"]) != str(manager["id"]):
			continue
		var club := repo.world.club(org_id)
		var week: Array = earned.get(org_id, [])
		var trust := trust_after(float(approach["trust"]), week, int(club.get("ambition", 10)))
		# Owners hear from the players too.
		var room := PlayerTalks.dressing_room(repo, org_id, str(manager["id"]), day)
		trust = clampf(trust + room / Memories.LIMIT * ROOM, 0.0, 100.0)
		if not repo.management.set_trust(org_id, trust):
			return false
		var gained := WorldSimulation.stochastic_round(_sum(week) * 0.8, rng)
		if gained != 0 and not repo.world.set_staff_reputation(str(manager["id"]), int(manager["reputation"]) + gained):
			return false
		if day - int(approach["since_day"]) >= GRACE_DAYS and repo.manager.owner_of(org_id) != str(manager["id"]) \
				and not _act(repo, manager, trust, int(club.get("patience", 10)), int(approach["warned_day"]), reputation.get(org_id, 0), room <= LOST_ROOM, day):
			return false
	return true


## What an owner does about a manager they no longer trust.
static func _act(repo: CareerRepository, manager: Dictionary, trust: float, patience: int, warned: int, reputation: int, lost_room: bool,
		day: int) -> bool:
	var org_id := str(manager["organisation_id"])
	var least := limit(patience)
	if warned == 0:
		if trust >= least:
			return true
		return repo.management.set_warned(org_id, day) and _tell(repo, manager, day, "%s give manager %s until %s to turn things around." % [
			manager["org_name"], _name(manager), GameDate.format(warning_ends(day, patience))])
	if trust >= least + WON_BACK:
		return repo.management.set_warned(org_id, 0) and _tell(repo, manager, day, "%s keeps the job at %s: the owner sees the team going the right way again." % [
			_name(manager), manager["org_name"]])
	if trust < least - HOPELESS or day >= warning_ends(warned, patience):
		return _dismiss(repo, manager, reputation, lost_room, day) if trust < least else repo.management.set_warned(org_id, 0)
	return true


## The day a warning given on [param day] runs out.
static func warning_ends(day: int, patience: int) -> int:
	return day + 7 * roundi(lerpf(WARNING_WEEKS.x, WARNING_WEEKS.y, clampf((patience - 1) / 19.0, 0.0, 1.0)))


static func _name(manager: Dictionary) -> String:
	return "%s %s" % [manager["first_name"], manager["last_name"]]


## Everyone hears about it, and a human at the club at once.
static func _tell(repo: CareerRepository, manager: Dictionary, day: int, text: String) -> bool:
	var org_id := str(manager["organisation_id"])
	var importance := WorldSimulation.HEADLINE if repo.organisation_has_human(org_id) \
		else (WorldSimulation.NOTABLE if int(manager["tier"]) <= 2 else WorldSimulation.MINOR)
	return repo.add_news(day, WorldSimulation.NEWS_STAFF, importance, text, "", org_id)


## Trust after a week in which each series gave [param week] (result minus expectation, -1..1).
static func trust_after(trust: float, week: Array, ambition: int) -> float:
	var next := trust + (ORDINARY - trust) * FADE
	for value: float in week:
		next += (value - (ambition - 10) * 0.008) * PER_SERIES
	return clampf(next, 0.0, 100.0)


## Trust below which an owner of [param patience] (1-20) acts.
static func limit(patience: int) -> float:
	return lerpf(LIMIT.x, LIMIT.y, clampf((patience - 1) / 19.0, 0.0, 1.0))


## A manager's position as shown to people: nobody can dismiss the owner.
static func position(repo: CareerRepository, org_id: String, trust: float) -> String:
	return "Your own club" if not repo.manager.owner_of(org_id).is_empty() else word(trust, int(repo.world.club(org_id).get("patience", 10)))


## What anyone can tell from outside about a manager's position.
static func word(trust: float, patience: int) -> String:
	var spare := trust - limit(patience)
	if spare >= 45.0:
		return "Untouchable"
	if spare >= 25.0:
		return "Secure"
	if spare >= 10.0:
		return "Under scrutiny"
	return "Fighting for the job"


static func severance(monthly_salary: int, days_left: int) -> int:
	return roundi(monthly_salary * minf(maxf(days_left, 0.0) / 30.0, SEVERANCE_MONTHS))


## Last week's series for each organisation: result minus what its standing promised.
static func _week_against_expectations(repo: CareerRepository, day: int) -> Dictionary[String, Array]:
	var reputation := _reputations(repo)
	var found: Dictionary[String, Array] = {}
	for series: Dictionary in repo.management.results_between(day - 7, day - 1):
		var home := str(series["home_id"])
		var away := str(series["away_id"])
		var expected := WorldSimulation.expected_score(reputation.get(home, 0), reputation.get(away, 0))
		var result := 1.0 if int(series["home_maps"]) > int(series["away_maps"]) else 0.0
		(found.get_or_add(home, []) as Array).append(result - expected)
		(found.get_or_add(away, []) as Array).append(expected - result)
	return found


static func _reputations(repo: CareerRepository) -> Dictionary[String, int]:
	var found: Dictionary[String, int] = {}
	for entry: Dictionary in repo.organisations():
		found[(entry["organisation"] as CareerRecords.OrganisationRecord).id] = int(entry["reputation"])
	return found


static func _sum(values: Array) -> float:
	var total := 0.0
	for value: float in values:
		total += value
	return total


static func _dismiss(repo: CareerRepository, manager: Dictionary, org_reputation: int, lost_room: bool, day: int) -> bool:
	var org_id := str(manager["organisation_id"])
	var cost := severance(int(manager["monthly_salary"]), int(manager["end_day"]) - day)
	# A club that cannot pay its manager off has to live with them.
	if cost > 0 and repo.organisation_balance(org_id) < cost:
		return true
	if cost > 0 and not repo.add_organisation_money(org_id, -cost, day, "expense", "Paid off %s %s" % [manager["first_name"], manager["last_name"]]):
		return false
	return repo.world.end_staff_contract(str(manager["contract_id"]), "terminated", day) \
		and repo.world.set_staff_reputation(str(manager["id"]), mini(int(manager["reputation"]), org_reputation) - 3) \
		and _tell(repo, manager, day, "%s dismiss manager %s %s." % [manager["org_name"], _name(manager),
			"after losing the players and too many matches" if lost_room else "after a run of poor results"])
