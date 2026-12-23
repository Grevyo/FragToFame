class_name WorldStaff
extends RefCounted
## The careers of managers, coaches, analysts, scouts and performance coaches: contracts run out and
## are renewed or not, jobs are filled, people retire, and players who stop playing may stay in the
## game. Judged on what the world believes about them, never on their hidden abilities.
##
## Managers plan the week ([TeamWeeks]) and decide tactics, line-ups and signings
## ([ManagerDecisions]); [JobSecurity] says how long they get to.

const CONTRACT_DAYS: Vector2i = Vector2i(365, 1095)
## How much better someone available must look before a club lets its own person go.
const LOYALTY_MARGIN: float = 5.0
const SAME_REGION_BONUS: float = 3.0
## How far below their own standing staff will work, in reputation points.
const STEP_DOWN: int = 22
const RETIRE_FROM: int = 56
## Staff between jobs the world keeps at least, so that clubs always have a choice.
const MIN_FREE: int = 24
const RUNWAY_MONTHS: int = 6
## Weekly chance that a club's search for a manager ends, and what the search looks at besides ability.
const SEARCH_CHANCE: float = 0.4
const SUITS_BONUS: float = 6.0
const OWN_COACH_BONUS: float = 3.0
## A manager in work only moves to a club this much bigger, after this long, for this many months' pay
## in compensation, which may cost at most this share of the buyer's funds.
const BIGGER: int = 8
const SETTLE_DAYS: int = 240
const COMPENSATION_MONTHS: int = 6
const COMPENSATION_SHARE: float = 0.15
## Days before a club takes someone back.
const FORGET_DAYS: int = 730
## An owner who trusts the manager this little lets the contract run out.
const RENEW_TRUST: float = 45.0
## Monthly chance that the job teaches someone of average professionalism, and from when age tells.
const LEARN_CHANCE: float = 0.12
const AGE_TELLS: int = 58


## People who follow a club, from its standing.
static func fan_base(reputation: int) -> int:
	return roundi(300.0 * pow(1.075, reputation) / 10.0) * 10


## Monthly: renewals, departures, new appointments, standing and supporters.
static func monthly(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	return HumanManager.monthly(repo, day, rng) and _contracts(repo, day, rng) and find_managers(repo, day, rng, true) and _vacancies(repo, day, rng) \
		and _standing(repo, rng) and _learn(repo, day, rng)


static func _contracts(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	var opinions := repo.world.staff_abilities(true)
	var free := _available(repo)
	var humans := repo.manager.humans()
	for person: Dictionary in repo.world.staff_contracts_ending(day):
		var job := StringName(str(person["current_job"]))
		var tier := int(person["tier"])
		if humans.has(str(person["id"])):
			if not repo.world.end_staff_contract(str(person["contract_id"]), "expired", day) or not repo.manager.clear_orders(str(person["organisation_id"])) \
					or not repo.add_news(day, WorldSimulation.NEWS_STAFF, WorldSimulation.HEADLINE, "Your contract with %s has ended." % person["org_name"],
					"", str(person["organisation_id"]), str(person["id"])):
				return false
			continue
		var own := StaffCatalog.fit(job, opinions[str(person["id"])])
		var org_reputation := repo.organisation_reputation(str(person["organisation_id"]))
		# A human who runs the staff keeps whoever wants to stay, and lets go of others themselves.
		var kept := repo.manager.runs(str(person["organisation_id"]), HumanManager.STAFF)
		var better := false
		for other: Dictionary in free:
			better = better or (str(other["job"]) == String(job) and int(other["reputation"]) <= org_reputation + STEP_DOWN
				and StaffCatalog.fit(job, opinions[str(other["id"])]) > own + LOYALTY_MARGIN)
		var outgrown := int(person["reputation"]) > org_reputation + 8 and int(person["ambition"]) > int(person["loyalty"])
		var doubted := job == StaffCatalog.MANAGER and float(repo.management.approach(str(person["organisation_id"])).get("trust", 100.0)) < RENEW_TRUST
		if (kept or ((StaffCatalog.TIER_JOBS[tier] as Array).has(job) and not better)) and not outgrown and not doubted:
			if not repo.world.extend_staff_contract(str(person["contract_id"]), day + rng.randi_range(CONTRACT_DAYS.x, CONTRACT_DAYS.y),
					StaffCatalog.salary(tier, job, own)):
				return false
			continue
		if not repo.world.end_staff_contract(str(person["contract_id"]), "expired", day):
			return false
		if job == StaffCatalog.MANAGER and not repo.add_news(day, WorldSimulation.NEWS_STAFF, _importance(tier),
				"%s %s leaves %s at the end of their contract." % [person["first_name"], person["last_name"], person["org_name"]],
				"", str(person["organisation_id"])):
			return false
	return true


## Clubs without a manager look for one, and may take their time ([param certain]: they decide today).
## They judge by what people say, by how a candidate's idea of the game would suit their players, and
## may promote their own coach or tempt a manager away from a smaller club. A human they want is asked,
## and they wait for the answer.
static func find_managers(repo: CareerRepository, day: int, rng: RandomNumberGenerator, certain: bool = false) -> bool:
	var managed: Dictionary[String, bool] = {}
	for org_id: String in repo.management.managers():
		managed[org_id] = true
	if not repo.manager.expire_offers(day):
		return false
	managed.merge(repo.manager.waiting())
	var humans := repo.manager.humans()
	var applied: Dictionary[String, Dictionary] = {}
	for human: String in humans:
		applied[human] = repo.manager.applications(human)
	var opinions: Dictionary[String, Dictionary] = {}
	var natures: Dictionary[String, Dictionary] = {}
	var standing: Dictionary[String, int] = {}
	for entry: Dictionary in repo.organisations():
		standing[(entry["organisation"] as CareerRecords.OrganisationRecord).id] = int(entry["reputation"])
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if managed.has(org.id) or (not certain and rng.randf() >= SEARCH_CHANCE):
			continue
		if natures.is_empty():
			opinions = repo.world.staff_abilities(true)
			natures = ManagerDecisions.squad_natures(repo)
		var funds := repo.organisation_balance(org.id)
		var best: Dictionary = {}
		var best_score := -INF
		for person: Dictionary in repo.world.active_staff():
			var id := str(person["id"])
			var is_human := humans.has(id)
			var asked := is_human and applied[id].has(org.id)
			if not _would_manage(person, org, int(entry["reputation"]), funds, standing, day, asked) \
					or (is_human and repo.manager.approached_since(id, org.id, "job", day - HumanManager.ASK_AGAIN)):
				continue
			var believed: Dictionary = opinions.get(str(person["id"]), {})
			var level := StaffCatalog.fit(StaffCatalog.MANAGER, believed)
			var salary := StaffCatalog.salary(org.tier, StaffCatalog.MANAGER, level)
			if salary > 0 and funds < salary * RUNWAY_MONTHS:
				continue
			var nature: Dictionary = natures.get(org.id, TeamStyle.neutral())
			var score := level + SUITS_BONUS * TeamStyle.suits(TeamStyle.choose(ManagerDecisions.leader_from(person, believed), nature), nature) \
				+ int(person["reputation"]) * 0.15 + rng.randf_range(-3.0, 3.0) \
				+ (SAME_REGION_BONUS if CareerCatalog.nation_region(str(person["nation_id"])) == org.region_id else 0.0) \
				+ (OWN_COACH_BONUS if str(person["organisation_id"]) == org.id else 0.0) + (HumanManager.APPLIED if asked else 0.0)
			if score > best_score and not repo.management.left_recently(str(person["id"]), org.id, day - FORGET_DAYS):
				best_score = score
				best = person
		if best.is_empty():
			continue
		if humans.has(str(best["id"])):
			if not HumanManager.offer_job(repo, best, org, StaffCatalog.salary(org.tier, StaffCatalog.MANAGER, StaffCatalog.fit(StaffCatalog.MANAGER, opinions[str(best["id"])])),
					day + rng.randi_range(CONTRACT_DAYS.x, CONTRACT_DAYS.y), day, rng):
				return false
			managed[org.id] = true
			continue
		if not _appoint_manager(repo, org, best, StaffCatalog.fit(StaffCatalog.MANAGER, opinions[str(best["id"])]), day, rng):
			return false
		managed[org.id] = true
	return true


## Whether someone can be had as manager: free, the club's own coach, or a manager with ambition at a
## clearly smaller club. Someone who [param asked] for the job would come from anywhere.
static func _would_manage(person: Dictionary, org: CareerRecords.OrganisationRecord, reputation: int, funds: int,
		standing: Dictionary[String, int], day: int, asked: bool = false) -> bool:
	if str(person["job"]) not in ["manager", "coach"] or int(person["reputation"]) > reputation + STEP_DOWN:
		return false
	if person["contract_id"] == null:
		return true
	if str(person["organisation_id"]) == org.id:
		return str(person["current_job"]) == "coach"
	if asked:
		return int(person["monthly_salary"]) * COMPENSATION_MONTHS <= funds * COMPENSATION_SHARE
	return str(person["current_job"]) == "manager" and standing.get(str(person["organisation_id"]), 100) + BIGGER <= reputation \
		and day - int(person["start_day"]) >= SETTLE_DAYS and int(person["ambition"]) + 3 > int(person["loyalty"]) \
		and int(person["monthly_salary"]) * COMPENSATION_MONTHS <= funds * COMPENSATION_SHARE


static func _appoint_manager(repo: CareerRepository, org: CareerRecords.OrganisationRecord, person: Dictionary, level: float,
		day: int, rng: RandomNumberGenerator) -> bool:
	var id := str(person["id"])
	var name := "%s %s" % [person["first_name"], person["last_name"]]
	var importance := WorldSimulation.HEADLINE if repo.organisation_has_human(org.id) else _importance(org.tier)
	var how := "%s appoint %s as manager." % [org.name, name]
	if person["contract_id"] != null:
		var from := str(person["organisation_id"])
		if from == org.id:
			how = "%s give their coach %s the manager's job." % [org.name, name]
		else:
			how = "%s take manager %s from %s." % [org.name, name, person["org_name"]]
			if not compensate(repo, person, org.id, day):
				return false
		if not repo.world.end_staff_contract(str(person["contract_id"]), "terminated", day):
			return false
	return repo.world.insert("staff_contract", {"id": Ids.seeded("scn", rng), "staff_id": id, "organisation_id": org.id,
			"job": String(StaffCatalog.MANAGER), "monthly_salary": StaffCatalog.salary(org.tier, StaffCatalog.MANAGER, level), "start_day": day,
			"end_day": day + rng.randi_range(CONTRACT_DAYS.x, CONTRACT_DAYS.y), "status": "active"}) \
		and repo.world.set_staff_job(id, StaffCatalog.MANAGER) \
		and repo.add_news(day, WorldSimulation.NEWS_STAFF, importance, how, "", org.id)


## [param org_id] pays a manager's club for letting them go.
static func compensate(repo: CareerRepository, person: Dictionary, org_id: String, day: int) -> bool:
	var cost := int(person["monthly_salary"]) * COMPENSATION_MONTHS
	var what := "Compensation for manager %s %s" % [person["first_name"], person["last_name"]]
	return cost <= 0 or (repo.add_organisation_money(org_id, -cost, day, "fee_paid", what)
		and repo.add_organisation_money(str(person["organisation_id"]), cost, day, "fee_received", what))


## Monthly: people get better at what their job asks of them, until age tells; and what is said about
## them slowly follows what they can do.
static func _learn(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	var truth := repo.world.staff_abilities(false)
	var opinions := repo.world.staff_abilities(true)
	for person: Dictionary in repo.world.active_staff():
		if person["contract_id"] == null:
			continue
		var id := str(person["id"])
		var age := GameDate.age(int(person["birth_day"]), day)
		for ability: StringName in StaffCatalog.JOB_FOCUS[StringName(str(person["current_job"]))]:
			var value := int((truth.get(id, {}) as Dictionary).get(ability, 50))
			var believed := int((opinions.get(id, {}) as Dictionary).get(ability, value))
			var next := value
			if age < AGE_TELLS and rng.randf() < LEARN_CHANCE * int(person["professionalism"]) / 10.0 * clampf((95.0 - value) / 40.0, 0.0, 1.0):
				next += 1
			elif age >= AGE_TELLS and rng.randf() < 0.04:
				next -= 1
			var said := believed + (signi(next - believed) if rng.randf() < 0.15 else 0)
			if (next != value or said != believed) and not repo.management.set_staff_ability(id, ability, next, said):
				return false
	return true


static func _vacancies(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	var filled: Dictionary[String, bool] = {}
	for person: Dictionary in repo.world.active_staff():
		if person["contract_id"] != null:
			filled["%s|%s" % [person["organisation_id"], person["current_job"]]] = true
	var opinions := repo.world.staff_abilities(true)
	var free := _available(repo)
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if repo.manager.runs(org.id, HumanManager.STAFF):
			continue
		for job: StringName in StaffCatalog.TIER_JOBS[org.tier]:
			if job == StaffCatalog.MANAGER or filled.has("%s|%s" % [org.id, job]):
				continue
			var pick := best_candidate(free, opinions, job, org.region_id, int(entry["reputation"]), rng)
			if pick < 0:
				continue
			var person := free[pick]
			var salary := StaffCatalog.salary(org.tier, job, StaffCatalog.fit(job, opinions[str(person["id"])]))
			if salary > 0 and repo.organisation_balance(org.id) < salary * RUNWAY_MONTHS:
				continue
			free.remove_at(pick)
			if not repo.world.insert("staff_contract", {"id": Ids.seeded("scn", rng), "staff_id": str(person["id"]),
					"organisation_id": org.id, "job": String(job), "monthly_salary": salary, "start_day": day,
					"end_day": day + rng.randi_range(CONTRACT_DAYS.x, CONTRACT_DAYS.y), "status": "active"}) \
					or not repo.world.set_staff_job(str(person["id"]), job):
				return false
			if org.tier == 1 and not repo.add_news(day, WorldSimulation.NEWS_STAFF, _importance(org.tier),
					"%s appoint %s %s as %s." % [org.name, person["first_name"], person["last_name"], StaffCatalog.job_name(job).to_lower()],
					"", org.id):
				return false
	return _keep_supply(repo, free.size(), day, rng)


## Index of the best available person for [param job] at a club of [param reputation], or -1. Coaches
## can step up to manager and managers go back to coaching; other jobs need someone from the field.
static func best_candidate(free: Array[Dictionary], opinions: Dictionary[String, Dictionary], job: StringName, region: String,
		reputation: int, rng: RandomNumberGenerator) -> int:
	var best := -1
	var best_score := -INF
	for i: int in free.size():
		var person := free[i]
		var trade := StringName(str(person["job"]))
		var related := (trade == &"coach" and job == &"manager") or (trade == &"manager" and job == &"coach")
		if (trade != job and not related) or int(person["reputation"]) > reputation + STEP_DOWN:
			continue
		var score := StaffCatalog.fit(job, opinions[str(person["id"])]) + rng.randf_range(-3.0, 3.0) \
			+ (SAME_REGION_BONUS if CareerCatalog.nation_region(str(person["nation_id"])) == region else 0.0)
		if score > best_score:
			best_score = score
			best = i
	return best


## Staff take on some of their club's standing; those without one are slowly forgotten.
static func _standing(repo: CareerRepository, rng: RandomNumberGenerator) -> bool:
	var reputations: Dictionary[String, int] = {}
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		reputations[org.id] = int(entry["reputation"])
		var club := repo.world.club(org.id)
		if not club.is_empty() and not repo.world.set_fans(org.id, roundi(lerpf(float(club["fans"]), fan_base(int(entry["reputation"])), 0.08))):
			return false
	for person: Dictionary in repo.world.active_staff():
		var value := int(person["reputation"])
		var towards: int = 5 if person["organisation_id"] == null else reputations.get(str(person["organisation_id"]), value)
		if value != towards and rng.randf() < 0.3 and not repo.world.set_staff_reputation(str(person["id"]), value + signi(towards - value)):
			return false
	return true


## New people enter the profession when too few are looking for work.
static func _keep_supply(repo: CareerRepository, free: int, day: int, rng: RandomNumberGenerator) -> bool:
	for i: int in range(free, MIN_FREE):
		var job := StaffCatalog.JOBS[rng.randi() % StaffCatalog.JOBS.size()]
		var level := StaffCatalog.TIER_LEVEL[0] + rng.randfn(0.0, 8.0)
		if WorldFoundation.add_staff(repo.world, WorldFoundation.roll_staff(rng, job, level, PersonDrafts.region(rng), day), rng).is_empty():
			return false
	return true


## New year: old staff stop, and some of the [param retired] players stay in the game.
static func new_year(repo: CareerRepository, retired: Array[Dictionary], day: int, rng: RandomNumberGenerator) -> bool:
	var humans := repo.manager.humans()
	for person: Dictionary in repo.world.active_staff():
		if humans.has(str(person["id"])) or rng.randf() >= (GameDate.age(int(person["birth_day"]), day) - RETIRE_FROM) * 0.08:
			continue
		if person["contract_id"] != null and not repo.world.end_staff_contract(str(person["contract_id"]), "terminated", day):
			return false
		if not repo.world.retire_staff(str(person["id"])):
			return false
	for found: Dictionary in retired:
		if rng.randf() < second_career_chance(repo.abilities(str(found["id"])), repo.person(str(found["id"]))) \
				and not _become_staff(repo, found, day, rng):
			return false
	return true


## How likely a player is to stay in the game: those who read it, lead and take it seriously.
static func second_career_chance(truth: Dictionary, person: Dictionary) -> float:
	var mind := (int(truth.get(&"leadership", 0)) + int(truth.get(&"game_sense", 0)) + int(truth.get(&"communication", 0))) / 3.0
	return clampf((mind - 45.0) / 40.0, 0.0, 1.0) * clampf(int(person.get("professionalism", 10)) / 12.0, 0.3, 1.3)


## What a player's knowledge is worth on the other side of the desk (before anyone has seen it).
static func staff_values(truth: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var of := func(first: StringName, second: StringName) -> int:
		return clampi(roundi((int(truth.get(first, 40)) + int(truth.get(second, 40))) / 2.0 * 0.8 + rng.randfn(0.0, 6.0)), 1, 99)
	return {&"tactics": of.call(&"game_sense", &"leadership"), &"mechanics": of.call(&"aim", &"spray_control"),
		&"development": of.call(&"teamwork", &"communication"), &"motivation": of.call(&"leadership", &"communication"),
		&"analysis": of.call(&"game_sense", &"positioning"), &"judgement": of.call(&"game_sense", &"consistency"),
		&"wellbeing": of.call(&"teamwork", &"composure"), &"negotiation": of.call(&"communication", &"composure")}


static func _become_staff(repo: CareerRepository, found: Dictionary, day: int, rng: RandomNumberGenerator) -> bool:
	var player := repo.get_player(str(found["id"]))
	var person := repo.person(player.id)
	var values := staff_values(repo.abilities(player.id), rng)
	var job := StaffCatalog.best_job(values)
	var record := {"first_name": player.first_name, "last_name": player.last_name, "nation_id": player.nation_id,
		"birth_day": player.birth_day, "job": String(job), "player_id": player.id, "reputation": roundi(int(found["reputation"]) * 0.7),
		"created_day": day, "values": values, "believed": WorldFoundation.opinion(rng, values)}
	for quality: String in ["ambition", "loyalty", "professionalism", "temperament"]:
		if person.has(quality):
			record[quality] = int(person[quality])
	if WorldFoundation.add_staff(repo.world, record, rng).is_empty():
		return false
	return repo.add_news(day, WorldSimulation.NEWS_STAFF, WorldSimulation.NOTABLE if int(found["reputation"]) >= WorldSimulation.NOTABLE_REPUTATION
		else WorldSimulation.MINOR, "%s stays in the game and looks for work as a %s." % [player.nickname, StaffCatalog.job_name(job).to_lower()], player.id)


static func _available(repo: CareerRepository) -> Array[Dictionary]:
	var humans := repo.manager.humans()
	return repo.world.active_staff().filter(func(person: Dictionary) -> bool: return person["contract_id"] == null and not humans.has(str(person["id"])))


static func _importance(tier: int) -> int:
	return WorldSimulation.NOTABLE if tier <= 2 else WorldSimulation.MINOR
