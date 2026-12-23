class_name WorldFoundation
extends RefCounted
## Drafts the world around the players into a [FoundationStore]: cities and venues, the club behind
## every organisation, its staff, earlier careers and an amateur scene. Used three ways: by
## [WorldGenerator] for a world database, by [CareerStart] for whatever a database lacks, and for
## saves made before these records existed. Each part is drafted only when it is missing.

## Staff between jobs in a new world, by job.
const FREE_STAFF: Dictionary[StringName, int] = {&"manager": 14, &"coach": 9, &"analyst": 6, &"scout": 6, &"performance": 4}
const STAFF_ABILITY_SPREAD: float = 6.0
const STAFF_FOCUS_BONUS: float = 6.0
## How far off the world's opinion of staff can be (standard deviation).
const STAFF_OPINION_SPREAD: float = 5.0
## Club standards by tier (1-20).
const CLUB_LEVEL: Dictionary[int, float] = {1: 14.5, 2: 10.5, 3: 6.5, 4: 3.0}
const VENUE_CAPACITY: Vector2i = Vector2i(1200, 18000)
## Earlier careers: age they can start at, and how long a stay lasts (days).
const FIRST_CLUB_AGE: int = 17
const STAY_DAYS: Vector2i = Vector2i(240, 900)


## [param orgs]: {id, region_id, tier, founded_day, reputation}. [param players]: {id, birth_day,
## role, tier, since} (since = first day of their known career). Returns false if a write failed.
static func draft(store: FoundationStore, orgs: Array[Dictionary], players: Array[Dictionary], day: int,
		rng: RandomNumberGenerator) -> bool:
	return _places(store, rng) and _clubs(store, orgs, day, rng) and _host_venues(store, rng) \
		and _staff(store, orgs, day, rng) and _past_clubs(store, orgs, players, day, rng) \
		and WorldAmateurs.fill(store, day, rng)


## Completes a save that lacks any of it (new careers from older databases, and older saves).
static func ensure(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	var store := repo.world
	if store.count("amateur") > 0 and store.organisations_without_club().is_empty():
		return true
	return repo.transaction(func() -> bool:
		var orgs: Array[Dictionary] = []
		for entry: Dictionary in repo.organisations():
			var org := entry["organisation"] as CareerRecords.OrganisationRecord
			orgs.append({"id": org.id, "region_id": org.region_id, "tier": org.tier, "founded_day": org.founded_day,
				"reputation": int(entry["reputation"])})
		return draft(store, orgs, repo.starting_players(), day, rng))


static func _places(store: FoundationStore, rng: RandomNumberGenerator) -> bool:
	if store.count("city") > 0:
		return true
	var words := PlacePools.VENUE_WORDS.duplicate()
	for nation_id: String in PlacePools.CITIES:
		var host := ""
		for city: String in PlacePools.CITIES[nation_id]:
			var id := "cty_%s_%d" % [nation_id, (PlacePools.CITIES[nation_id] as Array).find(city) + 1]
			if host.is_empty():
				host = id
			if not store.insert("city", {"id": id, "name": city, "nation_id": nation_id}):
				return false
		var word: String = words.pop_at(rng.randi() % words.size())
		var size := pow(rng.randf(), 1.6)
		if not store.insert("venue", {"id": "ven_%s" % nation_id, "name": "%s %s" % [word, PersonDrafts.pick(rng, PlacePools.VENUE_KINDS)],
				"city_id": host, "capacity": roundi(lerpf(VENUE_CAPACITY.x, VENUE_CAPACITY.y, size) / 100.0) * 100}):
			return false
	return true


static func _clubs(store: FoundationStore, orgs: Array[Dictionary], _day: int, rng: RandomNumberGenerator) -> bool:
	var cities: Dictionary[String, Array] = {}
	for city: Dictionary in store.table_rows("city"):
		(cities.get_or_add(CareerCatalog.nation_region(str(city["nation_id"])), []) as Array).append(str(city["id"]))
	var known: Dictionary[String, bool] = {}
	for club: Dictionary in store.table_rows("club"):
		known[str(club["organisation_id"])] = true
	for org: Dictionary in orgs:
		if known.has(str(org["id"])):
			continue
		if not store.insert("club", _club(org, cities, rng)):
			return false
	return true


static func _club(org: Dictionary, cities: Dictionary[String, Array], rng: RandomNumberGenerator) -> Dictionary:
	var region := str(org["region_id"])
	var tier := int(org["tier"])
	var kind := "founder"
	var roll := rng.randf()
	if tier <= 2:
		kind = "investor" if roll < 0.4 else ("company" if roll < 0.75 else "founder")
	elif roll < 0.35:
		kind = "community"
	var owner := "Its members"
	if kind == "company" or kind == "investor":
		owner = "%s %s" % [PersonDrafts.pick(rng, PlacePools.COMPANY_WORDS), PersonDrafts.pick(rng, PlacePools.COMPANY_KINDS)]
	elif kind == "founder":
		var person := PersonDrafts.identity(rng, region)
		owner = "%s %s" % [person["first_name"], person["last_name"]]
	var level: float = CLUB_LEVEL.get(tier, CLUB_LEVEL[4])
	var youth := PersonDrafts.quality(rng)
	var standard := func(centre: float) -> int: return clampi(roundi(rng.randfn(centre, 2.0)), 1, 20)
	return {"organisation_id": str(org["id"]), "city_id": PersonDrafts.pick(rng, cities.get(region, ["cty_gb_1"])), "owner_name": owner,
		"owner_kind": kind, "ambition": PersonDrafts.quality(rng, 13.0 if kind == "investor" else 10.5),
		"patience": PersonDrafts.quality(rng, 8.5 if kind == "investor" else 11.5), "youth_focus": youth,
		"training_level": standard.call(level), "analysis_level": standard.call(level - 0.5),
		"wellbeing_level": standard.call(level - 1.0), "youth_level": standard.call(level - 1.5 + (youth - 10.5) * 0.35),
		"fans": WorldStaff.fan_base(int(org["reputation"]))}


## International events go to the largest venues, regional ones stay in their region or area.
static func _host_venues(store: FoundationStore, rng: RandomNumberGenerator) -> bool:
	if store.count("competition_venue") > 0:
		return true
	var nation_of: Dictionary[String, String] = {}
	for city: Dictionary in store.table_rows("city"):
		nation_of[str(city["id"])] = str(city["nation_id"])
	var venues := store.table_rows("venue")
	venues.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["capacity"]) > int(b["capacity"]))
	var taken := 0
	for cup: Dictionary in store.db.rows("SELECT id, region_id FROM competition WHERE at_venue = 1 ORDER BY tier, id;"):
		var choice := venues[taken % venues.size()]
		if cup["region_id"] == null:
			taken += 1
		else:
			var near := venues.filter(func(venue: Dictionary) -> bool:
				return CareerCatalog.regions_in(str(cup["region_id"])).has(CareerCatalog.nation_region(nation_of[str(venue["city_id"])])))
			if not near.is_empty():
				choice = near[rng.randi() % near.size()]
		if not store.insert("competition_venue", {"competition_id": str(cup["id"]), "venue_id": str(choice["id"])}):
			return false
	return true


static func _staff(store: FoundationStore, orgs: Array[Dictionary], day: int, rng: RandomNumberGenerator) -> bool:
	var drafted := store.count("staff") > 0
	var staffed: Dictionary[String, bool] = {}
	for found: Dictionary in store.db.rows("SELECT DISTINCT organisation_id FROM staff_contract;"):
		staffed[str(found["organisation_id"])] = true
	for org: Dictionary in orgs:
		if staffed.has(str(org["id"])):
			continue
		var tier := int(org["tier"])
		for job: StringName in StaffCatalog.TIER_JOBS.get(tier, []):
			var person := roll_staff(rng, job, float(StaffCatalog.TIER_LEVEL[tier]), str(org["region_id"]), day)
			person["reputation"] = clampi(int(org["reputation"]) + rng.randi_range(-10, 6), 1, 100)
			var id := add_staff(store, person, rng)
			if id.is_empty():
				return false
			# Not before the club existed (a career's clubs are all at least half a year old).
			var start := maxi(day - rng.randi_range(30, 900), int(org["founded_day"]))
			if not store.insert("staff_contract", {"id": Ids.seeded("scn", rng), "staff_id": id, "organisation_id": str(org["id"]),
					"job": String(job), "monthly_salary": StaffCatalog.salary(tier, job, StaffCatalog.fit(job, person["believed"])),
					"start_day": start, "end_day": day + rng.randi_range(120, 1000), "status": "active"}):
				return false
	if drafted:
		return true
	for job: StringName in FREE_STAFF:
		for i: int in FREE_STAFF[job]:
			if add_staff(store, roll_staff(rng, job, float(StaffCatalog.TIER_LEVEL[0]) + rng.randfn(0.0, 8.0), PersonDrafts.region(rng), day), rng).is_empty():
				return false
	return true


## A new staff member of about [param level]: the staff columns plus {values, believed}.
static func roll_staff(rng: RandomNumberGenerator, job: StringName, level: float, region: String, day: int) -> Dictionary:
	var person := PersonDrafts.identity(rng, region)
	var values: Dictionary = {}
	var talent := rng.randfn(0.0, 4.0)
	for ability: StringName in StaffCatalog.ABILITIES:
		var focus: bool = (StaffCatalog.JOB_FOCUS[job] as Array).has(ability)
		values[ability] = clampi(roundi(level + talent + rng.randfn(0.0, STAFF_ABILITY_SPREAD) + (STAFF_FOCUS_BONUS if focus else -4.0)), 1, 99)
	person.merge({"job": String(job), "player_id": null, "birth_day": PersonDrafts.birth_day(rng, rng.randi_range(26, 54), day),
		"reputation": clampi(roundi(level - 40.0 + rng.randfn(0.0, 6.0)), 1, 100), "created_day": day, "values": values,
		"believed": opinion(rng, values)})
	return person


## What the world makes of staff with these true [param values].
static func opinion(rng: RandomNumberGenerator, values: Dictionary) -> Dictionary:
	var seen: Dictionary = {}
	for ability: StringName in values:
		seen[ability] = clampi(roundi(int(values[ability]) + rng.randfn(0.0, STAFF_OPINION_SPREAD)), 1, 99)
	return seen


## Stores what [method roll_staff] made (qualities not given are rolled). Returns the id or "".
static func add_staff(store: FoundationStore, person: Dictionary, rng: RandomNumberGenerator) -> String:
	var record := person.duplicate()
	var values: Dictionary = record["values"]
	var believed: Dictionary = record["believed"]
	record.erase("values")
	record.erase("believed")
	record["id"] = Ids.seeded("stf", rng)
	for quality: StringName in StaffCatalog.QUALITIES + TeamStyle.PARTS:
		if not record.has(String(quality)):
			record[String(quality)] = PersonDrafts.quality(rng)
	if not store.insert("staff", record):
		return ""
	for ability: StringName in values:
		if not store.insert("staff_ability", {"staff_id": record["id"], "ability": String(ability), "value": values[ability],
				"believed": believed[ability]}):
			return ""
	return str(record["id"])


## Where everyone was before: players and staff old enough to have had a career.
static func _past_clubs(store: FoundationStore, orgs: Array[Dictionary], players: Array[Dictionary], day: int,
		rng: RandomNumberGenerator) -> bool:
	if store.count("past_club") > 0:
		return true
	for player: Dictionary in players:
		if not _past_of(store, orgs, str(player["id"]), str(player["role"]), int(player["tier"]), int(player["since"]),
				int(player["birth_day"]) + FIRST_CLUB_AGE * GameDate.DAYS_PER_YEAR, rng):
			return false
	var hired: Dictionary[String, Dictionary] = {}
	for contract: Dictionary in store.table_rows("staff_contract"):
		hired[str(contract["staff_id"])] = contract
	var tiers: Dictionary[String, int] = {}
	for org: Dictionary in orgs:
		tiers[str(org["id"])] = int(org["tier"])
	for person: Dictionary in store.table_rows("staff"):
		var contract: Dictionary = hired.get(str(person["id"]), {})
		if person["player_id"] != null:
			continue
		if not _past_of(store, orgs, str(person["id"]), str(person["job"]), tiers.get(str(contract.get("organisation_id", "")), 4),
				int(contract.get("start_day", day - 60)), int(person["birth_day"]) + 24 * GameDate.DAYS_PER_YEAR, rng):
			return false
	return true


## Works backwards from [param since] to [param earliest], at clubs around [param tier] that existed.
static func _past_of(store: FoundationStore, orgs: Array[Dictionary], id: String, job: String, tier: int, since: int, earliest: int,
		rng: RandomNumberGenerator) -> bool:
	var end := since
	var around := tier if tier > 0 else 4
	var last := ""
	while end - earliest > STAY_DAYS.x:
		var start := maxi(end - rng.randi_range(STAY_DAYS.x, STAY_DAYS.y), earliest)
		var options := orgs.filter(func(org: Dictionary) -> bool:
			return int(org["founded_day"]) <= start and absi(int(org["tier"]) - around) <= 1 and str(org["id"]) != last)
		if options.is_empty():
			return true
		var org: Dictionary = options[rng.randi() % options.size()]
		if not store.insert("past_club", {"person_id": id, "start_day": start, "end_day": end, "organisation_id": str(org["id"]), "job": job}):
			return false
		last = str(org["id"])
		# People mostly worked their way up, so earlier clubs are at or below this one.
		around = mini(maxi(around, int(org["tier"])), 4)
		end = start - (rng.randi_range(20, 200) if rng.randf() < 0.3 else 0)
	return true
