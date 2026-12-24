class_name Following
extends RefCounted
## The players and clubs a human keeps an eye on, with a note of their own: a rival, an old teammate, somebody to sign one day.
## Nobody in the world knows about it. The club's own scouting list is something else ([ClubKnowledge]).

const PLAYER: String = "player"
const CLUB: String = "club"
const MOST: int = 40
const NOTE_LENGTH: int = 120
## A contract with fewer days left than this is pointed out.
const ENDS_SOON: int = 120


static func follow(repo: CareerRepository, human_id: String, kind: String, id: String) -> String:
	var known := repo.get_player(id) != null if kind == PLAYER else (kind == CLUB and repo.get_organisation(id) != null and NationTeams.nation_of(id).is_empty())
	if not known or id == human_id:
		return "There is nobody to follow."
	if repo.social.follows(human_id).size() >= MOST:
		return "You cannot keep an eye on more than %d. Let somebody go first." % MOST
	var level := repo.perceived_rating(id) if kind == PLAYER else repo.circuit.position_of(id)
	return "" if repo.social.follow(human_id, kind, id, repo.current_day(), level) else "That could not be saved."


static func unfollow(repo: CareerRepository, human_id: String, id: String) -> String:
	return "" if repo.social.unfollow(human_id, id) else "That could not be saved."


static func note(repo: CareerRepository, human_id: String, id: String, text: String) -> String:
	if repo.social.followed(human_id, id).is_empty():
		return "You do not follow them."
	return "" if repo.social.note(human_id, id, text.strip_edges().replace("\n", " ").left(NOTE_LENGTH)) else "That could not be saved."


## What to know about a player today, the most pressing first.
static func situation(repo: CareerRepository, player: CareerRecords.PlayerRecord, day: int) -> String:
	if player.status != "active":
		return player.status.capitalize()
	var said: PackedStringArray = []
	var condition := repo.team.condition(player.id)
	if PlayerCondition.is_out(condition, day):
		said.append("out with %s until %s" % [condition["injury"], GameDate.format(int(condition["out_until"]))])
	var loan: Dictionary = repo.market.loans().get(player.id, {})
	if not loan.is_empty():
		said.append("on loan from %s until %s" % [loan["parent_name"], GameDate.format(int(loan["until_day"]))])
	var contract := repo.active_contract(player.id)
	if contract == null:
		said.append("free agent")
	else:
		if contract.is_substitute:
			said.append("on the bench")
		if contract.end_day - day <= ENDS_SOON:
			said.append("contract ends on %s" % GameDate.format(contract.end_day))
	var text := ", ".join(said)
	return text.left(1).to_upper() + text.substr(1)


## How somebody has moved since one started to follow them: "+4", "-2" or "". For a place in the ranking fewer is better. Pure.
static func change(before: int, now: int, is_place: bool) -> String:
	if before <= 0 or now <= 0 or before == now:
		return ""
	return "%+d" % (before - now if is_place else now - before)
