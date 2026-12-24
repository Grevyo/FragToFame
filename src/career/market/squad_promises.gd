class_name SquadPromises
extends RefCounted
## What a player was told when they signed or stayed. A manager who really wants someone may promise a
## starting place, or chances for a young player, and is held to it: when the time is up the player looks
## at how much they played. Loyal managers remember their promises when they pick the team.

const STARTING: String = "starting"
const CHANCES: String = "chances"
const NAMES: Dictionary[String, String] = {STARTING: "a starting place", CHANCES: "chances to play"}
## Share of the team's maps that keeps each promise.
const NEEDED: Dictionary[String, float] = {STARTING: 0.6, CHANCES: 0.2}
const DAYS: Dictionary[String, int] = {STARTING: 150, CHANCES: 240}
const KEPT_MOOD: int = 8
const BROKEN_MOOD: int = -18


## Whether a promise by [param manager] wins over someone who had doubts.
static func persuades(person: Dictionary, manager: Dictionary, rng: RandomNumberGenerator) -> bool:
	# Nobody makes promises in the name of a human manager.
	if manager.is_empty() or bool(manager.get("is_human", false)):
		return false
	return rng.randf() < clampf(0.1 + float(manager.get(&"motivation", 40)) / 200.0 + (int(person.get("ambition", 10)) - 10) * 0.02, 0.05, 0.75)


## Young players with ambition ask for chances before they sit on a bench; a manager who believes in
## youth says yes.
static func asks_for_chances(person: Dictionary, manager: Dictionary, rng: RandomNumberGenerator) -> bool:
	return int(person.get("ambition", 10)) >= 12 and not manager.is_empty() and not bool(manager.get("is_human", false)) and rng.randf() < int(manager.get(&"youth_trust", 10)) / 20.0


static func make(repo: CareerRepository, player_id: String, org_id: String, kind: String, day: int) -> bool:
	return repo.market.set_promise(player_id, org_id, kind, day, day + DAYS[kind])


## Points a manager adds to a promised player when choosing the five ([method ManagerDecisions.review_lineups]).
static func weight(promise: Dictionary, org_id: String, manager: Dictionary) -> float:
	if promise.is_empty() or str(promise["organisation_id"]) != org_id:
		return 0.0
	return int(manager.get(&"loyalty", 10)) * (0.3 if str(promise["kind"]) == STARTING else 0.2)


## Daily: promises whose time has come.
static func settle(repo: CareerRepository, day: int, _rng: RandomNumberGenerator) -> bool:
	var open := repo.market.promises()
	for player_id: String in open:
		var promise := open[player_id]
		var org_id := str(promise["organisation_id"])
		if str(promise["current_id"]) != org_id:
			if not repo.market.drop_promise(player_id):
				return false
			continue
		if int(promise["due_day"]) > day:
			continue
		if not repo.market.drop_promise(player_id):
			return false
		var share := repo.market.share_played(player_id, org_id, int(promise["made_day"]))
		var person := repo.person(player_id)
		if share < 0.0:
			continue
		var kept := share >= NEEDED[str(promise["kind"])]
		if person.is_empty():
			if not OwnManager.promise_due(repo, player_id, NAMES[str(promise["kind"])], kept, share, day):
				return false
			continue
		var mood := int(person["happiness"]) + (KEPT_MOOD if kept else BROKEN_MOOD)
		var leaves := int(person["wants_move"]) == 1 if kept else (int(person["wants_move"]) == 1 or int(person["loyalty"]) <= 13)
		if not repo.set_person_mood(player_id, mood, leaves, "the club kept its word" if kept else "a broken promise", day):
			return false
		if not Memories.remember(repo, player_id, "promise_kept" if kept else "promise_broken", org_id, day, NAMES[str(promise["kind"])]):
			return false
		var org := repo.get_organisation(org_id)
		if not kept and not repo.add_news(day, WorldSimulation.NEWS_PEOPLE, WorldSimulation.NOTABLE if org.tier <= 2 else WorldSimulation.MINOR,
				"%s was promised %s at %s and feels let down." % [promise["nickname"], NAMES[str(promise["kind"])], org.name], player_id, org_id):
			return false
	return true
