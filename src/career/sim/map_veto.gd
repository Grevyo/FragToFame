class_name MapVeto
extends RefCounted
## Which maps a series is played on. The teams take turns: two bans, then each picks a map they like
## better than their opponent does, and the rest is banned away until one map is left to decide it.
## Works with any pool: when there is nothing to choose (fewer maps than the series can last), maps
## come round again and nothing is recorded.

const BAN: String = "ban"
const PICK: String = "pick"
const DECIDER: String = "decider"
const EARLY_BANS: int = 2
## The best-of most series are.
const USUAL_LENGTH: int = 3
## Knowledge points (0-100) that one ability point of comfort on a map is worth.
const COMFORT_WORTH: float = 6.0


## The maps of a series in playing order. The veto is held once and kept, so both the calendar and
## the human's next map read the same answer.
static func maps_for(repo: CareerRepository, fixture: Dictionary, day: int) -> Array[String]:
	var pool := CareerLeagueMatches.MAP_POOL
	var best_of := int(fixture["best_of"])
	if pool.size() < maxi(best_of, 2):
		return played_maps(run(pool, best_of, {}, {}), best_of)
	var id := int(fixture["id"])
	var steps := repo.circuit.veto(id)
	if steps.is_empty():
		steps = run(pool, best_of, liking(repo, str(fixture["home_id"]), pool, day), liking(repo, str(fixture["away_id"]), pool, day))
		if not repo.circuit.store_veto(id, steps):
			push_error("The map veto of series %d could not be kept." % id)
	return played_maps(steps, best_of)


## How ready a team is for each map: what its players know of it and how they have done there.
static func liking(repo: CareerRepository, org_id: String, pool: Array[String], day: int) -> Dictionary[String, float]:
	var ids: Array[String] = []
	for member: Dictionary in repo.lineup(org_id):
		ids.append(str(member["player_id"]))
	var liked: Dictionary[String, float] = {}
	for map_id: String in pool:
		var history := repo.player_map_history(ids, map_id, day - CareerSeriesEngine.HISTORY_DAYS)
		var comfort := 0.0
		for id: String in ids:
			var own: Dictionary = history.get(id, {})
			comfort += CareerSeriesEngine.comfort(int(own.get("on_map", 0)), float(own.get("map_rating", 0.0)), float(own.get("rating", 0.0)))
		liked[map_id] = repo.team.readiness(ids, map_id).x + comfort / maxi(ids.size(), 1) * COMFORT_WORTH
	return liked


## The veto step by step: {side: 0 home, 1 away, -1 neither; action; map_id}.
static func run(pool: Array[String], best_of: int, home: Dictionary[String, float], away: Dictionary[String, float]) -> Array[Dictionary]:
	var left := pool.duplicate()
	var steps: Array[Dictionary] = []
	var side := 0
	var bans := mini(EARLY_BANS if best_of > 1 else left.size() - 1, left.size() - best_of)
	for index: int in maxi(bans, 0):
		steps.append(_take(left, side, BAN, home, away))
		side = 1 - side
	for index: int in mini(best_of - 1, left.size() - 1):
		steps.append(_take(left, side, PICK, home, away))
		side = 1 - side
	while left.size() > 1:
		steps.append(_take(left, side, BAN, home, away))
		side = 1 - side
	steps.append({"side": -1, "action": DECIDER, "map_id": left[0]})
	return steps


## The maps left to play after a veto, in order, coming round again when there are too few.
static func played_maps(steps: Array[Dictionary], best_of: int) -> Array[String]:
	var chosen: Array[String] = []
	for step: Dictionary in steps:
		if str(step["action"]) != BAN:
			chosen.append(str(step["map_id"]))
	var maps: Array[String] = []
	for index: int in best_of:
		maps.append(chosen[index % chosen.size()])
	return maps


## Picks the map with the biggest edge over the other side, or bans the one with the smallest.
static func _take(left: Array[String], side: int, action: String, home: Dictionary[String, float], away: Dictionary[String, float]) -> Dictionary:
	var own := home if side == 0 else away
	var other := away if side == 0 else home
	var choice := left[0]
	var best := -INF
	for map_id: String in left:
		var edge: float = own.get(map_id, 0.0) - other.get(map_id, 0.0)
		var wish: float = edge if action == PICK else -edge
		if wish > best:
			best = wish
			choice = map_id
	left.erase(choice)
	return {"side": side, "action": action, "map_id": choice}
