class_name Sponsors
extends RefCounted
## Companies that pay to be seen with a team: one main sponsor and two partners each. What a deal is
## worth follows the team's name and following on the day it is signed, so money trails results by a
## season or more. A sponsor whose hopes came true pays a bonus and often stays; one who is let down
## leaves, and the next deal is worth what the team is worth by then.

const MAIN: String = "main"
const PARTNER: String = "partner"
const PARTNERS: int = 2
## Monthly worth of all deals together: this times reputation to the power of the next.
const WORTH: float = 2.0
const WORTH_POWER: float = 2.44
const SHARE: Dictionary[String, float] = {MAIN: 0.6, PARTNER: 0.2}
const MAIN_DAYS: Vector2i = Vector2i(360, 730)
const PARTNER_DAYS: Vector2i = Vector2i(180, 420)
## A bonus is worth this many months.
const BONUS_MONTHS: int = 3
## Monthly chance of filling an empty place, and of a happy or disappointed sponsor staying on.
const FIND_CHANCE: float = 0.55
const STAY_HAPPY: float = 0.75
const STAY_LET_DOWN: float = 0.2


## What all of a team's deals would be worth a month if signed today.
static func worth(reputation: int, fans: int) -> int:
	var following := pow(maxf(fans, 1.0) / maxf(WorldStaff.fan_base(reputation), 1.0), 0.25)
	return roundi(WORTH * pow(maxf(reputation, 1.0), WORTH_POWER) * clampf(following, 0.75, 1.25) / 50.0) * 50


## Fills every place on a career's first day, with deals already some way along.
static func ensure(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	var running := repo.board.all_sponsors()
	if not running.is_empty():
		return true
	return _fill(repo, running, day, rng, true)


## Monthly: deals that ran out are settled, and empty places may find someone.
static func monthly(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	var running := repo.board.all_sponsors()
	for org_id: String in running:
		for deal: Dictionary in running[org_id].duplicate():
			if int(deal["end_day"]) > day:
				continue
			(running[org_id] as Array).erase(deal)
			if not _settle(repo, deal, day, rng, running):
				return false
	return _fill(repo, running, day, rng, false)


static func _settle(repo: CareerRepository, deal: Dictionary, day: int, rng: RandomNumberGenerator, running: Dictionary[String, Array]) -> bool:
	var org_id := str(deal["organisation_id"])
	var place := repo.circuit.position_of(org_id)
	var happy := place > 0 and place <= int(deal["target"])
	if not repo.board.end_sponsor(str(deal["id"])):
		return false
	if happy and int(deal["bonus"]) > 0 and not repo.add_organisation_money(org_id, int(deal["bonus"]), day, "income", "Bonus from %s" % deal["name"]):
		return false
	var org := repo.get_organisation(org_id)
	if org == null or not org.active:
		return true
	if rng.randf() < (STAY_HAPPY if happy else STAY_LET_DOWN):
		var next := _deal(repo, org_id, str(deal["kind"]), str(deal["name"]), day, rng)
		(running[org_id] as Array).append(next)
		return repo.board.insert_sponsor(next)
	if str(deal["kind"]) != MAIN or org.tier > 2:
		return true
	return repo.add_news(day, WorldSimulation.NEWS_CLUB, WorldSimulation.MINOR, "%s and main sponsor %s part ways." % [org.name, deal["name"]], "", org_id)


static func _fill(repo: CareerRepository, running: Dictionary[String, Array], day: int, rng: RandomNumberGenerator, first: bool) -> bool:
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		var held: Array = running.get(org.id, [])
		var names: Array = held.map(func(deal: Dictionary) -> String: return str(deal["name"]))
		for kind: String in [MAIN, PARTNER, PARTNER]:
			var wanted := 1 if kind == MAIN else PARTNERS
			if held.filter(func(deal: Dictionary) -> bool: return str(deal["kind"]) == kind).size() >= wanted:
				continue
			if not first and rng.randf() >= FIND_CHANCE:
				continue
			var deal := _deal(repo, org.id, kind, _company(rng, names), day, rng)
			if first:
				var gone := rng.randi_range(0, int(deal["end_day"]) - day - 40)
				deal["start_day"] = day - gone
				deal["end_day"] = int(deal["end_day"]) - gone
			names.append(str(deal["name"]))
			held.append(deal)
			if not repo.board.insert_sponsor(deal):
				return false
			if not first and kind == MAIN and org.tier <= 2 and not repo.add_news(day, WorldSimulation.NEWS_CLUB, WorldSimulation.MINOR,
					"%s sign %s as main sponsor until %s." % [org.name, deal["name"], GameDate.format(int(deal["end_day"]))], "", org.id):
				return false
	return true


static func _deal(repo: CareerRepository, org_id: String, kind: String, name: String, day: int, rng: RandomNumberGenerator) -> Dictionary:
	var club := repo.world.club(org_id)
	var monthly := roundi(worth(repo.organisation_reputation(org_id), int(club.get("fans", 0))) * SHARE[kind] * rng.randf_range(0.85, 1.15) / 50.0) * 50
	var place := repo.circuit.position_of(org_id)
	var days := MAIN_DAYS if kind == MAIN else PARTNER_DAYS
	return {"id": Ids.seeded("spo", rng), "organisation_id": org_id, "name": name, "kind": kind, "monthly": monthly, "start_day": day,
		"end_day": day + rng.randi_range(days.x, days.y), "target": place + rng.randi_range(-1, 3) if place > 1 else 2,
		"bonus": monthly * BONUS_MONTHS if kind == MAIN else 0}


static func _company(rng: RandomNumberGenerator, taken: Array) -> String:
	var name := ""
	for attempt: int in 12:
		name = "%s %s" % [PersonDrafts.pick(rng, PlacePools.COMPANY_WORDS), PersonDrafts.pick(rng, PlacePools.SPONSOR_KINDS)]
		if not taken.has(name):
			break
	return name
