class_name PersonDrafts
extends RefCounted
## Names and origins for new people in the career world (staff, owners, amateurs), from the same
## original pools as the professionals.

## Share of people who live outside the region they were born in.
const MOVED_SHARE: float = 0.12

static var _nations_by_region: Dictionary[String, Array] = {}


static func region(rng: RandomNumberGenerator) -> String:
	var roll := rng.randf()
	for id: String in WorldGenerator.REGION_WEIGHTS:
		roll -= WorldGenerator.REGION_WEIGHTS[id]
		if roll <= 0.0:
			return id
	return "eu_west"


static func nations_in(region_id: String) -> Array:
	if _nations_by_region.is_empty():
		for nation_id: String in CareerCatalog.NATIONS:
			(_nations_by_region.get_or_add(CareerCatalog.nation_region(nation_id), []) as Array).append(nation_id)
	return _nations_by_region.get(region_id, ["gb"])


## {first_name, last_name, nation_id} of someone from [param region_id].
static func identity(rng: RandomNumberGenerator, region_id: String) -> Dictionary:
	var nations := CareerCatalog.NATIONS.keys() if rng.randf() < MOVED_SHARE else nations_in(region_id)
	var nation_id := pick(rng, nations)
	var culture: String = NamePools.NATION_CULTURE.get(nation_id, "anglo")
	return {"first_name": pick(rng, NamePools.FIRST_NAMES[culture]), "last_name": pick(rng, NamePools.LAST_NAMES[culture]),
		"nation_id": nation_id}


## A nickname nobody in [param used] has (lower-case keys); it is added to them.
static func nickname(rng: RandomNumberGenerator, used: Dictionary[String, bool]) -> String:
	var name := ""
	for attempt: int in 60:
		name = pick(rng, NamePools.NICKNAMES)
		if attempt >= 8:
			name += pick(rng, NamePools.NICKNAME_SUFFIXES)
		if attempt >= 24:
			name += str(rng.randi_range(2, 99))
		if not used.has(name.to_lower()):
			break
	while used.has(name.to_lower()):
		name += str(rng.randi_range(0, 9))
	used[name.to_lower()] = true
	return name


## A birthday that makes someone [param age] on [param day].
static func birth_day(rng: RandomNumberGenerator, age: int, day: int) -> int:
	return day - age * GameDate.DAYS_PER_YEAR - rng.randi_range(0, GameDate.DAYS_PER_YEAR - 1)


## A personal quality around the middle of the 1-20 scale.
static func quality(rng: RandomNumberGenerator, centre: float = 10.5) -> int:
	return clampi(roundi(rng.randfn(centre, 3.8)), 1, 20)


static func pick(rng: RandomNumberGenerator, list: Array) -> String:
	return str(list[rng.randi() % list.size()])
