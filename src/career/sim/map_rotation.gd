class_name MapRotation
extends RefCounted
## Which of a world's maps are in play. Matches are played on [constant IN_PLAY] of them; the rest
## are resting. On New Year's Day and on 1 July the map that has rested longest comes back, and the
## one teams banned most often since the last change takes its place. A map that has just come back
## stays for at least one more change, so teams have time to learn it. A world with no more maps than
## are in play never changes.

const META_KEY: String = "maps_resting"
const IN_PLAY: int = 7
## The second change of the year (the first is New Year's Day).
const SUMMER: Vector2i = Vector2i(6, 1)


## At the start of a career, once its maps are known: who rests first is drawn, but the newest map
## (the last of the pool) is always in play.
static func begin(repo: CareerRepository, seed_value: int) -> bool:
	var pool := repo.career_maps()
	if pool.size() <= IN_PLAY:
		return true
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("maps in play %d" % seed_value)
	var resting: Array[String] = []
	pool.resize(pool.size() - 1)
	while resting.size() < repo.career_maps().size() - IN_PLAY:
		resting.append(pool.pop_at(rng.randi() % pool.size()))
	return _store(repo, resting, "")


static func is_change_day(day: int) -> bool:
	return day > 0 and (GameDate.day_of_year(day) == 0 or GameDate.month_and_day(day) == SUMMER)


static func next_change(day: int) -> int:
	var next := day + 1
	while not is_change_day(next):
		next += 1
	return next


## The maps resting now, the one that has rested longest first.
static func resting(repo: CareerRepository) -> Array[String]:
	return _stored(repo.meta_value(META_KEY)).resting


## On a change day: one map comes back and another goes out, with a headline that says why.
static func change(repo: CareerRepository, day: int, _rng: RandomNumberGenerator) -> bool:
	var now := _stored(repo.meta_value(META_KEY))
	if not is_change_day(day) or now.resting.is_empty():
		return true
	var since := day - 1
	while since > 0 and not is_change_day(since):
		since -= 1
	var bans := ban_shares(repo, since, day)
	var out := ""
	for map_id: String in repo.map_pool():
		if map_id != now.returned and (out.is_empty() or float(bans.get(map_id, 0.0)) > float(bans.get(out, 0.0))):
			out = map_id
	if out.is_empty():
		return true
	var back: String = now.resting.pop_front()
	now.resting.append(out)
	var why := "" if not bans.has(out) else ", after teams banned it in %d%% of their series" % roundi(bans[out] * 100.0)
	return _store(repo, now.resting, back) and repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.HEADLINE,
		"%s comes back into play. %s rests until %s at the earliest%s." % [CareerMaps.name_of(back), CareerMaps.name_of(out),
			GameDate.format(next_change(day)), why])


## How often each map was banned in the vetoes of series from [param since] until [param day] (0-1).
static func ban_shares(repo: CareerRepository, since: int, day: int) -> Dictionary[String, float]:
	var bans: Dictionary[String, float] = {}
	var vetoes := repo.circuit.vetoes_between(since, day)
	for steps: Array in vetoes:
		for step: Dictionary in steps:
			if str(step["action"]) == MapVeto.BAN:
				bans[str(step["map_id"])] = bans.get(str(step["map_id"]), 0.0) + 1.0 / vetoes.size()
	return bans


## What to say about the maps that are not in play ("" when all are).
static func describe(repo: CareerRepository) -> String:
	var names: PackedStringArray = []
	for map_id: String in resting(repo):
		names.append(CareerMaps.name_of(map_id))
	return "" if names.is_empty() else "Resting: %s. The maps in play change on %s." % [", ".join(names), GameDate.format(next_change(repo.current_day()))]


static func _store(repo: CareerRepository, maps: Array[String], returned: String) -> bool:
	return repo.set_meta_value(META_KEY, JSON.stringify({"resting": maps, "returned": returned}))


static func _stored(text: String) -> State:
	var state := State.new()
	var json := JSON.new()
	if not text.is_empty() and json.parse(text) == OK and json.data is Dictionary:
		var found := json.data as Dictionary
		for map_id: Variant in found.get("resting", []) as Array:
			state.resting.append(str(map_id))
		state.returned = str(found.get("returned", ""))
	return state


class State:
	var resting: Array[String] = []
	## The map that came back at the last change.
	var returned: String = ""
