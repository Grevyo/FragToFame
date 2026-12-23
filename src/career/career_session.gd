class_name CareerSession
extends RefCounted
## One open career: the save it belongs to, its repository and the local human: a professional
## (Player Career) or a manager (Manager Career).

var save_id: String = ""
var repo: CareerRepository = null
var human_player_id: String = ""
var human_manager_id: String = ""
## Non-empty when opening/creating failed.
var error: String = ""
var warning: String = ""
## True when the save failed its integrity check (offer a backup restore).
var damaged: bool = false


## Set in a friend's career: carries decisions to the career host, (action, args) -> Variant, and may
## have to be awaited.
var far_away: Callable


## A decision of the human manager ([HumanActions]). Always await it: in a friend's career the answer
## comes from the career host.
func act(action: StringName, act_args: Array = []) -> Variant:
	if far_away.is_valid():
		return await far_away.call(action, act_args)
	return HumanActions.run(repo, human_id(), action, act_args)


## True while playing in a friend's career.
func is_guest() -> bool:
	return far_away.is_valid()


func is_ok() -> bool:
	return error.is_empty() and repo != null and repo.is_open()


func human() -> CareerRecords.PlayerRecord:
	return repo.get_player(human_player_id) if repo != null and not human_player_id.is_empty() else null


## The human of this game: their player's or their manager's id.
func human_id() -> String:
	return human_manager_id if is_manager() else human_player_id


func is_manager() -> bool:
	return not human_manager_id.is_empty()


## The human manager's staff row with their current contract, or {}.
func manager() -> Dictionary:
	return repo.world.staff_member(human_manager_id) if repo != null and is_manager() else {}


## The organisation the human plays for or manages, or "".
func club_id() -> String:
	if repo == null:
		return ""
	if is_manager():
		return repo.manager.club_of(human_manager_id)
	var contract := repo.active_contract(human_player_id)
	return contract.organisation_id if contract != null else ""


func close() -> void:
	if repo != null:
		repo.close()
	repo = null
