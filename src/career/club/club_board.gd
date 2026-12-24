class_name ClubBoard
extends RefCounted
## What owners decide. Twice a year they set budgets from what the club earns and holds, twice a year
## they consider improving the club itself, and every January they say where they expect the team to
## finish. Ambition spends sooner and expects more; investors and companies can put money in when it
## runs short, and take some out when there is plenty. What came of the year is judged in December.

const PLAN_MONTHS: Array[int] = [0, 6]
const REVIEW_DATE: Vector2i = Vector2i(11, 21)
## Monthly upkeep of a facility: this times its level squared. An improvement costs the second times
## the new level to the power of the third.
const UPKEEP: float = 8.0
const BUILD_COST: float = 1300.0
const BUILD_POWER: float = 2.1
const BUILD_DAYS: Vector2i = Vector2i(60, 150)
const FACILITY_NAMES: Dictionary[String, String] = {"training_level": "training rooms", "analysis_level": "analysis department",
	"wellbeing_level": "player care", "youth_level": "academy"}
## Months of costs an owner keeps in hand before building, buying players or taking money out.
const BUILD_CUSHION: float = 4.0
const TRANSFER_CUSHION: float = 3.0
const DIVIDEND_CUSHION: float = 14.0
## Days before an owner helps out a second time, and the months of costs they bring.
const RESCUE_GAP: int = 365
const RESCUE_MONTHS: float = 4.0
## Months in debt after which a club without help is finished ([ClubLife]).
const DOOMED_MONTHS: int = 3
## Points of the owner's trust in the manager per place better or worse than asked.
const TRUST_PER_PLACE: float = 2.2


# --- Money every month -----------------------------------------------------------------------

## What supporters bring in a month: tickets, shirts and streams.
static func audience(fans: int) -> int:
	return roundi(6.0 * pow(maxf(fans, 0.0), 0.75) / 50.0) * 50


static func upkeep(club: Dictionary) -> int:
	var total := 0.0
	for facility: String in BoardroomStore.FACILITIES:
		total += pow(float(club.get(facility, 1)), 2.0) * UPKEEP
	return roundi(total / 10.0) * 10


## An organisation's regular money: {sponsors, audience, income, players, staff, upkeep, costs} a month.
static func outlook(repo: CareerRepository, org_id: String) -> Dictionary:
	var club := repo.world.club(org_id)
	var paid := 0
	for deal: Dictionary in repo.board.sponsors(org_id):
		paid += int(deal["monthly"])
	var crowd := audience(int(club.get("fans", 0)))
	var players: int = repo.wage_bill(org_id) + repo.market.loan_shares().get(org_id, 0)
	var staff: int = repo.world.staff_wages().get(org_id, 0)
	var running := upkeep(club) + repo.board.academy(org_id).size() * Academies.PLACE_COST
	return {"sponsors": paid, "audience": crowd, "income": paid + crowd, "players": players, "staff": staff, "upkeep": running,
		"costs": players + staff + running}


# --- Plans -----------------------------------------------------------------------------------

## Budgets, building and expectations: on a career's first morning, and in January and July.
static func plan(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	var date := GameDate.month_and_day(day)
	var due := date.y == 2 and PLAN_MONTHS.has(date.x)
	var plans := repo.board.plans()
	var owned := repo.manager.owned_clubs()
	if not due and plans.size() >= int(repo.db.scalar("SELECT COUNT(*) FROM organisation;", [], 0)):
		return true
	var works := repo.board.works()
	var place := 0
	for entry: Dictionary in by_standing(repo):
		place += 1
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if plans.has(org.id) and not due:
			continue
		var club := repo.world.club(org.id)
		if club.is_empty():
			continue
		var money := outlook(repo, org.id)
		var funds := repo.organisation_balance(org.id)
		var ambition := int(club["ambition"])
		var new_year: bool = date.x == 0 or not plans.has(org.id)
		var target := target_for(place, ambition) if new_year else int(plans[org.id]["target"])
		# A human who owns the club sets the budgets and decides what is built ([Boardroom]); they only start with a plan.
		var theirs := owned.has(org.id) and plans.has(org.id)
		var wages := int(plans[org.id]["wage_budget"]) if theirs else wage_budget(money, funds, ambition)
		var fees := int(plans[org.id]["transfer_budget"]) if theirs else transfer_budget(money, funds, ambition)
		if not repo.board.set_plan(org.id, target, wages, fees, day):
			return false
		if theirs:
			continue
		if due and not works.has(org.id) and not _build(repo, org, club, money, funds, day, rng):
			return false
		if due and date.x == 0 and not _dividend(repo, club, money, day):
			return false
	return true


## The place an owner asks for when the team's standing says [param place].
static func target_for(place: int, ambition: int) -> int:
	return maxi(roundi(place * (1.25 - 0.025 * ambition)), 1)


## What the owner allows for player wages a month: a share of income, and part of what is lying around.
static func wage_budget(money: Dictionary, funds: int, ambition: int) -> int:
	var spare := maxf(funds - TRANSFER_CUSHION * 2.0 * int(money["costs"]), 0.0)
	return roundi((int(money["income"]) * (0.5 + 0.012 * ambition) + spare * (0.02 + 0.002 * ambition)) / 50.0) * 50


static func transfer_budget(money: Dictionary, funds: int, ambition: int) -> int:
	return roundi(maxf(funds - TRANSFER_CUSHION * int(money["costs"]), 0.0) * (0.35 + 0.025 * ambition) / 1000.0) * 1000


static func build_cost(new_level: int) -> int:
	return roundi(BUILD_COST * pow(new_level, BUILD_POWER) / 1000.0) * 1000


## Improving the club: what is furthest behind, with the owner's own mind about the academy.
static func _build(repo: CareerRepository, org: CareerRecords.OrganisationRecord, club: Dictionary, money: Dictionary, funds: int, day: int,
		rng: RandomNumberGenerator) -> bool:
	if funds < 0:
		var worst := BoardroomStore.FACILITIES[rng.randi() % BoardroomStore.FACILITIES.size()]
		return repo.board.change_facility(org.id, worst, -1)
	# With more than enough in hand there is no reason to wait.
	var plenty := funds > DIVIDEND_CUSHION * int(money["costs"])
	if not plenty and rng.randf() >= 0.3 + 0.03 * int(club["ambition"]):
		return true
	var pick := ""
	var most := -INF
	for facility: String in BoardroomStore.FACILITIES:
		var level := int(club[facility])
		if level >= 20:
			continue
		var need := rng.randf_range(0.0, 3.0) - level + ((int(club["youth_focus"]) - 10) * 0.6 if facility == "youth_level" else 0.0)
		if need > most:
			most = need
			pick = facility
	if pick.is_empty():
		return true
	var cost := build_cost(int(club[pick]) + 1)
	if funds < cost + int(BUILD_CUSHION * int(money["costs"])):
		return true
	return repo.add_organisation_money(org.id, -cost, day, "expense", "Improving the %s" % FACILITY_NAMES[pick]) \
		and repo.board.start_work(org.id, pick, cost, day, day + rng.randi_range(BUILD_DAYS.x, BUILD_DAYS.y))


## Daily: building work that is done.
static func finish_works(repo: CareerRepository, day: int) -> bool:
	var works := repo.board.works()
	for org_id: String in works:
		if int(works[org_id]["done_day"]) > day:
			continue
		var facility := str(works[org_id]["facility"])
		var org := repo.get_organisation(org_id)
		if not repo.board.finish_work(org_id) or not repo.board.change_facility(org_id, facility, 1):
			return false
		if not repo.add_news(day, WorldSimulation.NEWS_CLUB, WorldSimulation.NOTABLE if repo.organisation_has_human(org_id) else WorldSimulation.MINOR,
				"%s finish work on their %s." % [org.name, FACILITY_NAMES[facility]], "", org_id):
			return false
	return true


## Owners take some out in good times; only a club that belongs to its supporters keeps everything.
static func _dividend(repo: CareerRepository, club: Dictionary, money: Dictionary, day: int) -> bool:
	var org_id := str(club["organisation_id"])
	var spare := repo.organisation_balance(org_id) - roundi(DIVIDEND_CUSHION * int(money["costs"]))
	if spare <= 0 or str(club["owner_kind"]) not in ["investor", "company", "founder"]:
		return true
	var taken := roundi(spare * (0.6 - 0.02 * int(club["ambition"])) / 1000.0) * 1000
	return taken <= 0 or repo.add_organisation_money(org_id, -taken, day, "expense", "Paid out to %s" % club["owner_name"])


# --- Trouble ---------------------------------------------------------------------------------

## Monthly, after the bills: owners help a club in debt when they can, or someone buys it. A club nobody
## helps gets closer to the end.
static func help(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	var plans := repo.board.plans()
	for org_id: String in plans:
		var org := repo.get_organisation(org_id)
		if org == null or not org.active:
			continue
		var funds := repo.organisation_balance(org_id)
		var months := int(plans[org_id]["debt_months"])
		var rescued := int(plans[org_id]["rescued_day"])
		if funds >= 0:
			if months > 0 and not repo.board.set_trouble(org_id, 0, rescued):
				return false
			continue
		months += 1
		var club := repo.world.club(org_id)
		var needed := -funds + roundi(RESCUE_MONTHS * int(outlook(repo, org_id)["costs"]))
		# A human founder has put in what they had: nobody pays for them.
		if day - rescued >= RESCUE_GAP and repo.manager.owner_of(org_id).is_empty() and rng.randf() < rescue_chance(club):
			if not repo.add_organisation_money(org_id, needed, day, "income", "%s put money in" % club["owner_name"]):
				return false
			months = 0
			rescued = day
		elif months >= 2 and rng.randf() < takeover_chance(repo.organisation_reputation(org_id)):
			if not take_over(repo, org, needed, day, rng):
				return false
			months = 0
			rescued = day
		if months > 0 and repo.organisation_has_human(org_id) and not repo.add_news(day, WorldSimulation.NEWS_CLUB, WorldSimulation.HEADLINE,
				"%s are in debt and nobody has stepped in. %s" % [org.name, "Without help the club closes in December." if months >= DOOMED_MONTHS
				else "If it goes on, the club could close."], "", org_id):
			return false
		if not repo.board.set_trouble(org_id, months, rescued):
			return false
	return true


static func rescue_chance(club: Dictionary) -> float:
	var means: float = {"investor": 0.6, "company": 0.5, "founder": 0.3, "community": 0.35}.get(str(club.get("owner_kind", "")), 0.3)
	return clampf(means + (int(club.get("ambition", 10)) - 10) * 0.02, 0.1, 0.9)


## The better known a club, the sooner someone wants it.
static func takeover_chance(reputation: int) -> float:
	return clampf(0.05 + reputation * 0.007, 0.05, 0.7)


static func take_over(repo: CareerRepository, org: CareerRecords.OrganisationRecord, money: int, day: int, rng: RandomNumberGenerator) -> bool:
	var owner := "%s %s" % [PersonDrafts.pick(rng, PlacePools.COMPANY_WORDS), PersonDrafts.pick(rng, PlacePools.COMPANY_KINDS)]
	return repo.board.set_owner(org.id, owner, "investor", PersonDrafts.quality(rng, 14.0), PersonDrafts.quality(rng, 8.0)) \
		and repo.manager.clear_owner(org.id) \
		and (money <= 0 or repo.add_organisation_money(org.id, money, day, "income", "%s take over" % owner)) \
		and repo.add_news(day, WorldSimulation.NEWS_CLUB, WorldSimulation.HEADLINE if repo.organisation_has_human(org.id)
			else (WorldSimulation.NOTABLE if org.tier <= 2 else WorldSimulation.MINOR), ("%s take over %s and pay its debts." if money > 0 else "%s take over %s.") % [owner, org.name], "", org.id)


# --- The year's end --------------------------------------------------------------------------

static func is_review_day(day: int) -> bool:
	return day > 0 and GameDate.month_and_day(day) == REVIEW_DATE


## December: owners compare the world ranking with what they asked for, and managers hear about it.
static func review(repo: CareerRepository, day: int) -> bool:
	if not is_review_day(day):
		return true
	var plans := repo.board.plans()
	var approaches := repo.management.approaches()
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		var place := repo.circuit.position_of(org.id)
		if place <= 0 or not plans.has(org.id):
			continue
		var target := int(plans[org.id]["target"])
		if approaches.has(org.id) and not repo.management.set_trust(org.id,
				float(approaches[org.id]["trust"]) + clampf((target - place) * TRUST_PER_PLACE, -20.0, 15.0)):
			return false
		if repo.organisation_has_human(org.id) and not repo.add_news(day, WorldSimulation.NEWS_CLUB, WorldSimulation.NOTABLE,
				("%s finish the year %s in the world. The owner had asked for %s: %s." if repo.manager.owner_of(org.id).is_empty()
				else "%s finish the year %s in the world. The aim was %s: %s.") % [org.name, WorldSeasons.ordinal(place),
				WorldSeasons.ordinal(target), verdict(place, target)], "", org.id):
			return false
	return true


static func verdict(place: int, target: int) -> String:
	if place <= target - 3:
		return "far better than hoped"
	if place <= target:
		return "a good year"
	if place <= target + 3:
		return "a little short"
	return "a disappointment"


## Active organisations by standing: the world ranking, then reputation.
static func by_standing(repo: CareerRepository) -> Array[Dictionary]:
	var places := {}
	for row: Dictionary in repo.circuit.ranking():
		places[str(row["organisation_id"])] = places.size() + 1
	var list := repo.organisations()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var first: int = places.get((a["organisation"] as CareerRecords.OrganisationRecord).id, 1000 - int(a["reputation"]))
		var second: int = places.get((b["organisation"] as CareerRecords.OrganisationRecord).id, 1000 - int(b["reputation"]))
		return first < second)
	return list
