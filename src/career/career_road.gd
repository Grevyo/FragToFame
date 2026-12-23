class_name CareerRoad
extends RefCounted
## What a career is about, step by step, as far as this human has come. A player goes from matchmaking
## through a trial to a professional team and its trophies; a manager takes or starts a club, builds a five and wins.
## Only reads the world. Each step: {title, hint, done, page}.

const TEAM: int = CareerFixtures.TEAM_SIZE


static func steps(session: CareerSession) -> Array[Dictionary]:
	return _manager(session.repo, session.human_manager_id) if session.is_manager() else _player(session.repo, session.human_player_id)


## The first step not done yet, or -1.
static func current(road: Array[Dictionary]) -> int:
	for index: int in road.size():
		if not bool(road[index]["done"]):
			return index
	return -1


static func _player(repo: CareerRepository, id: String) -> Array[Dictionary]:
	var signed := not repo.contract_history(id).is_empty()
	var played := repo.amateur_matches_since(id, 0)
	var passed := signed or repo.offers(id, false, 1000).any(func(offer: Dictionary) -> bool:
		return str(offer["kind"]) == CareerOffers.KIND_TRIAL and str(offer["status"]) == "passed")
	var contract := repo.active_contract(id)
	return [
		_step("Get noticed", "Play matchmaking: clubs look at players they have seen (%d of %d matches)." % [mini(played, CareerOffers.SEEN_ENOUGH), CareerOffers.SEEN_ENOUGH],
			signed or played >= CareerOffers.SEEN_ENOUGH, &"matchmaking"),
		_step("Pass a trial", "Keep playing until a club invites you, then show them what you can do.", passed, &"matchmaking"),
		_step("Join a professional team", "Answer the contract offer on Home.", signed, &"home"),
		_step("Win an event", "Win a league or a cup with your team.", _won(repo.honours(id)), &"competitions"),
		_step("Best in the world", "Be in the team at the top of the world ranking.",
			contract != null and repo.circuit.position_of(contract.organisation_id) == 1, &"rankings"),
	]


static func _manager(repo: CareerRepository, id: String) -> Array[Dictionary]:
	var club := repo.manager.club_of(id)
	var starters := 0
	if not club.is_empty():
		for member: Dictionary in repo.roster(club):
			starters += 0 if (member["contract"] as CareerRecords.ContractRecord).is_substitute else 1
	var titles := repo.manager.titles(id)
	return [
		_step("Get a club", "Apply for a free job, or start a club of your own.", not club.is_empty(), &"manager_career"),
		_step("Build a team", "Sign players until you have a starting five (%d of %d)." % [mini(starters, TEAM), TEAM], starters >= TEAM, &"transfers"),
		_step("Win a match", "Pick the five, decide how they play and lead them on match day.", titles > 0 or repo.manager.has_won(id), &"squad"),
		_step("Win an event", "Win a league or a cup with your club.", titles > 0, &"competitions"),
		_step("Best in the world", "Take your club to the top of the world ranking.", not club.is_empty() and repo.circuit.position_of(club) == 1, &"rankings"),
	]


static func _won(honours: Array[Dictionary]) -> bool:
	return honours.any(func(honour: Dictionary) -> bool: return int(honour["position"]) == 1)


static func _step(title: String, hint: String, done: bool, page: StringName) -> Dictionary:
	return {"title": title, "hint": hint, "done": done, "page": page}
