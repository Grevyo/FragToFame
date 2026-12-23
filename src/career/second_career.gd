class_name SecondCareer
extends RefCounted
## A human professional stops playing and goes on as a manager in the same world. What people saw in them as
## a player is what they know as a manager, by the same rule as for everyone who stays in the game
## ([method WorldStaff.staff_values]). Their matches, honours and money stay with the player they were.

## Part of a player's name that counts on the other side of the desk.
const STILL_KNOWN: float = 0.7
const BACKGROUND: String = "player"


## Why [param player_id] cannot stop today, or "".
static func problem(repo: CareerRepository, player_id: String) -> String:
	var player := repo.get_player(player_id)
	if player == null or not player.is_human or player.status != "active":
		return "You are not playing any more."
	return "Play your booked match first." if repo.pending_fixture(player_id) != null else ""


## Returns the manager's staff id, or "" (see [param errors]).
static func begin(repo: CareerRepository, player_id: String, errors: Array[String] = []) -> String:
	var why := problem(repo, player_id)
	if not why.is_empty():
		errors.append(why)
		return ""
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var made: Array[String] = [""]
	var ok := repo.transaction(func() -> bool:
		made[0] = _change(repo, repo.get_player(player_id), rng)
		return not made[0].is_empty())
	if not ok:
		errors.append("This could not be saved: %s" % repo.db.last_error)
		return ""
	return made[0]


static func _change(repo: CareerRepository, player: CareerRecords.PlayerRecord, rng: RandomNumberGenerator) -> String:
	var day := repo.current_day()
	for offer: Dictionary in repo.offers(player.id, true):
		if not repo.set_offer_status(str(offer["id"]), "withdrawn", day):
			return ""
	for service: String in repo.services(player.id):
		if not repo.remove_service(player.id, service):
			return ""
	if not repo.retire_human(player.id, day):
		return ""
	var values := WorldStaff.staff_values(repo.perceived(player.id), rng)
	var person := {"first_name": player.first_name, "last_name": player.last_name, "nation_id": player.nation_id, "birth_day": player.birth_day,
		"player_id": player.id, "reputation": roundi(repo.reputation(player.id) * STILL_KNOWN), "values": values}
	var staff_id := HumanManager.insert(repo, person, BACKGROUND, repo.manager.next_slot(), rng)
	if staff_id.is_empty() or not repo.add_news(day, WorldSimulation.NEWS_RETIREMENT, WorldSimulation.NOTABLE,
			"%s stops playing and wants to be a manager." % player.nickname, player.id):
		return ""
	return staff_id
