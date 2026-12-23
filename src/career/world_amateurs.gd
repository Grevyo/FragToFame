class_name WorldAmateurs
extends RefCounted
## The amateur scene: a few hundred young players below the professional world. They learn from how
## much they play and how seriously they take it, by the same rules as professionals
## ([PlayerGrowth]) but without a team or a coach. Every rookie comes from here: the most
## promising turn professional, most give up, and new teenagers start.

const SIZE: int = 500
const START_AGES: Vector2i = Vector2i(13, 15)
const LAST_AGE: int = 22
## How good they could ever become, and the share of it they start with.
const CEILING_MEAN: float = 54.0
const CEILING_SPREAD: float = 10.5
const CEILING_RANGE: Vector2i = Vector2i(34, 96)
const START_SHARE: Vector2 = Vector2(0.4, 0.58)
## What a month of amateur play teaches next to a professional's.
const AMATEUR_WORTH: float = 0.28
const OPINION_SPREAD: float = 4.0
## Rating points a year of youth is worth when judging promise.
const YOUTH_PROMISE: float = 2.5


## Brings the scene up to its size: a full range of ages when it is empty, else new teenagers.
static func fill(store: FoundationStore, day: int, rng: RandomNumberGenerator) -> bool:
	var missing := SIZE - store.count("amateur")
	if missing <= 0:
		return true
	var used := store.used_nicknames()
	var fresh := missing == SIZE
	for i: int in missing:
		var person := PersonDrafts.identity(rng, PersonDrafts.region(rng))
		var start_age := rng.randi_range(START_AGES.x, START_AGES.y)
		var age := rng.randi_range(start_age, LAST_AGE - 1) if fresh else start_age
		var ceiling := clampi(roundi(rng.randfn(CEILING_MEAN, CEILING_SPREAD)), CEILING_RANGE.x, CEILING_RANGE.y)
		var level := ceiling * rng.randf_range(START_SHARE.x, START_SHARE.y)
		var dedication := PersonDrafts.quality(rng)
		for month: int in (age - start_age) * 12:
			level += month_of(level, ceiling, start_age + floori(month / 12.0), dedication, rng)
		person.merge({"id": Ids.seeded("ama", rng), "nickname": PersonDrafts.nickname(rng, used),
			"birth_day": PersonDrafts.birth_day(rng, age, day), "role": String(CareerCatalog.ROLES[rng.randi() % CareerCatalog.ROLES.size()]),
			"level": level, "ceiling": ceiling, "believed": believed(level, rng), "dedication": dedication})
		if not store.insert("amateur", person):
			return false
	return true


## What a month added to an amateur's level.
static func month_of(level: float, ceiling: int, age: int, dedication: int, rng: RandomNumberGenerator) -> float:
	var month := PlayerGrowth.Month.new()
	month.age = age
	month.maps = maxi(roundi(rng.randfn(dedication * 0.8, 3.0)), 0)
	month.person = {"professionalism": dedication}
	return PlayerGrowth.PACE * PlayerGrowth.receptiveness(age) * PlayerGrowth.learning(month, roundi(level)) * AMATEUR_WORTH * maxf(ceiling - level, 0.0)


static func believed(level: float, rng: RandomNumberGenerator) -> int:
	return clampi(roundi(level + rng.randfn(0.0, OPINION_SPREAD)), 1, 99)


## Monthly: everyone plays and learns, more in a good academy; opinions follow slowly.
static func monthly(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	var taught := Academies.worths(repo)
	for amateur: Dictionary in repo.world.table_rows("amateur"):
		var level := float(amateur["level"])
		var next := level + month_of(level, int(amateur["ceiling"]), GameDate.age(int(amateur["birth_day"]), day), int(amateur["dedication"]), rng) \
			* float(taught.get(str(amateur["id"]), 1.0))
		var seen := int(amateur["believed"])
		if rng.randf() < 0.3:
			seen += signi(believed(next, rng) - seen)
		if not repo.world.set_amateur_level(str(amateur["id"]), next, seen):
			return false
	return true


## New year: those who never made it give up, and new teenagers start. Call after the rookies left.
static func new_year(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	for amateur: Dictionary in repo.world.table_rows("amateur"):
		if GameDate.age(int(amateur["birth_day"]), day) >= LAST_AGE and not repo.world.remove_amateur(str(amateur["id"])):
			return false
	return fill(repo.world, day, rng)
