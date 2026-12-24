class_name DevelopmentPlans
extends RefCounted
## What a human manager has a player of theirs work on by themselves, and whom they have them learn from. A plan makes nobody learn
## more: it moves their attention, so what it gains in one place it loses in others ([PlayerGrowth]). Learning another role takes months
## of playing it. A mentor passes on how to be a professional, for better or worse, if the two get on ([Memories]).

const ROLE: String = "role"
## What a plan can be about → [name, abilities].
const FOCUSES: Dictionary[String, Array] = {
	"": ["Nothing in particular", []],
	"shooting": ["Shooting", [&"aim", &"reaction", &"spray_control", &"crosshair_placement"]],
	"moving": ["Movement and positions", [&"movement", &"positioning"]],
	"team": ["Playing for the team", [&"utility", &"teamwork", &"communication"]],
	"reading": ["Reading and leading the game", [&"game_sense", &"leadership"]],
	"nerve": ["A cool head", [&"composure", &"consistency"]],
	ROLE: ["The role they play here", []],
}
## Share of attention an ordinary worker gives to what they were told to work on.
const ATTENTION: float = 0.6
## A mentor is at least this many years older, and passes something on at most once in so many days.
const YEARS_OLDER: int = 3
const LESSON_DAYS: int = 80
const GOOD_EXAMPLE: int = 12
const BAD_EXAMPLE: int = 7
## Points of a hundred towards a new role in a month of nothing but playing it, and of nothing but practice.
const ROLE_PLAYING: float = 26.0
const ROLE_PRACTICE: float = 14.0


## Turns attention to [param focus] in [param weights] (ability → share) without making them add up to more. Pure.
static func turned(weights: Dictionary[StringName, float], focus: Array, effort: float) -> Dictionary[StringName, float]:
	if focus.is_empty():
		return weights
	var before := 0.0
	var after := 0.0
	var found: Dictionary[StringName, float] = {}
	for ability: StringName in weights:
		before += weights[ability]
		found[ability] = weights[ability] * (1.0 + ATTENTION * effort if focus.has(ability) else 1.0)
		after += found[ability]
	for ability: StringName in found:
		found[ability] *= before / maxf(after, 0.001)
	return found


## Points towards a new role after a month. [param fits]: how their abilities suit it next to their level, in points. Pure.
static func role_step(month: PlayerGrowth.Month, fits: float) -> float:
	var played := month.maps / (month.maps + PlayerGrowth.HALF_VOLUME) * ROLE_PLAYING
	var trained := PlayerGrowth.practice_worth(month) / PlayerGrowth.TEAM_PRACTICE * ROLE_PRACTICE
	return (played + trained) * PlayerGrowth.effort(month) * lerpf(0.5, 1.0, PlayerGrowth.receptiveness(month.age)) * clampf(1.0 + fits / 20.0, 0.6, 1.4)


## Chance that a mentor passes something on in a month. Pure.
static func gets_through(mentor: Dictionary, pupil: Dictionary, bond: int) -> float:
	return clampf(0.3 + bond / 150.0 + CareerPeople.compatibility(mentor, pupil) * 0.05 + (int(mentor.get("sociability", 10)) - 10) * 0.02, 0.02, 0.9)


## Teammates somebody could learn from: [{id, nickname}], AI and older by some years.
static func mentors(repo: CareerRepository, org_id: String, player_id: String) -> Array[Dictionary]:
	var pupil := repo.get_player(player_id)
	var found: Array[Dictionary] = []
	for member: Dictionary in repo.roster(org_id):
		var player := member["player"] as CareerRecords.PlayerRecord
		if player.id != player_id and not player.is_human and pupil.birth_day - player.birth_day >= YEARS_OLDER * GameDate.DAYS_PER_YEAR:
			found.append({"id": player.id, "nickname": player.nickname})
	return found


## Sets a plan. Returns "" or why not.
static func plan(repo: CareerRepository, org_id: String, player_id: String, focus: String, mentor_id: String) -> String:
	if not repo.manager.runs(org_id, HumanManager.TRAINING):
		return "You do not decide this."
	var contract := repo.active_contract(player_id)
	if contract == null or contract.organisation_id != org_id or not FOCUSES.has(focus):
		return "Choose a player of your team and what to work on."
	var player := repo.get_player(player_id)
	if player.is_human:
		return "%s decides that alone." % player.nickname
	if focus == ROLE and contract.role == player.preferred_role:
		return "%s is at home in that role. Give them another one first." % player.nickname
	if not mentor_id.is_empty() and not mentors(repo, org_id, player_id).any(func(other: Dictionary) -> bool: return str(other["id"]) == mentor_id):
		return "A mentor has to be a teammate who is at least %d years older." % YEARS_OLDER
	if focus.is_empty() and mentor_id.is_empty():
		return "" if repo.team.clear_plan(player_id) else "That could not be saved."
	return "" if repo.team.set_plan(player_id, org_id, focus, mentor_id, repo.current_day()) else "That could not be saved."


## Before the monthly review: what each player's attention was on.
static func gather(repo: CareerRepository, months: Dictionary[String, PlayerGrowth.Month]) -> void:
	var plans := repo.team.plans()
	for id: String in plans:
		if months.has(id):
			months[id].focus = FOCUSES[str(plans[id]["focus"])][1]


## The first of a month, after the review: new roles, what mentors passed on, and plans of players who have left.
static func monthly(repo: CareerRepository, day: int, months: Dictionary[String, PlayerGrowth.Month], truths: Dictionary[String, Dictionary], rng: RandomNumberGenerator) -> bool:
	var plans := repo.team.plans()
	for id: String in plans:
		var set_plan := plans[id]
		var org_id := str(set_plan["organisation_id"])
		var contract := repo.active_contract(id)
		if contract == null or contract.organisation_id != org_id:
			if not repo.team.clear_plan(id):
				return false
			continue
		if str(set_plan["focus"]) == ROLE and months.has(id) and not _learn_role(repo, contract, set_plan, months[id], truths.get(id, {}), day):
			return false
		if set_plan["mentor_id"] != null and not _lesson(repo, org_id, id, set_plan, day, rng):
			return false
	return true


static func _learn_role(repo: CareerRepository, contract: CareerRecords.ContractRecord, set_plan: Dictionary, month: PlayerGrowth.Month, truth: Dictionary, day: int) -> bool:
	var player := repo.get_player(contract.player_id)
	if contract.role == player.preferred_role:
		return true
	var suited := 0.0
	for ability: StringName in CareerCatalog.ROLE_FOCUS[contract.role]:
		suited += float(truth.get(ability, 50)) / (CareerCatalog.ROLE_FOCUS[contract.role] as Array).size()
	var progress := float(set_plan["progress"]) + role_step(month, suited - WorldDevelopment.overall(truth))
	if progress < 100.0:
		return repo.team.set_plan_progress(player.id, progress)
	return repo.set_preferred_role(player.id, contract.role) and repo.team.set_plan_progress(player.id, 0.0) and repo.team.set_plan_focus(player.id, "") \
		and repo.add_news(day, WorldSimulation.NEWS_CLUB, WorldSimulation.NOTABLE, "%s has learnt a new role and is now a %s." % [player.nickname, CareerCatalog.role_name(contract.role).to_lower()], player.id, contract.organisation_id)


static func _lesson(repo: CareerRepository, org_id: String, pupil_id: String, set_plan: Dictionary, day: int, rng: RandomNumberGenerator) -> bool:
	var mentor_id := str(set_plan["mentor_id"])
	var theirs := repo.active_contract(mentor_id)
	if theirs == null or theirs.organisation_id != org_id:
		return repo.team.drop_mentor(pupil_id)
	if day - int(set_plan["lesson_day"]) < LESSON_DAYS:
		return true
	var mentor := repo.person(mentor_id)
	var pupil := repo.person(pupil_id)
	if mentor.is_empty() or pupil.is_empty():
		return true
	var bond := repo.relationship(mentor_id, pupil_id)
	if rng.randf() >= gets_through(mentor, pupil, bond):
		# Being sent to somebody one does not get on with makes it worse.
		return CareerPeople.compatibility(mentor, pupil) >= 0.0 or repo.set_relationship(mentor_id, pupil_id, bond - 4, day)
	if not repo.team.set_lesson(pupil_id, day) or not repo.set_relationship(mentor_id, pupil_id, bond + 10, day):
		return false
	var example := int(mentor["professionalism"])
	if example >= GOOD_EXAMPLE:
		return Memories.remember(repo, pupil_id, "mentored", org_id, day, "", 1.0, mentor_id)
	if example <= BAD_EXAMPLE and int(pupil["professionalism"]) > example:
		return repo.life.set_quality(pupil_id, "professionalism", int(pupil["professionalism"]) - 1)
	return true


## How a plan is going, for the manager.
static func going(repo: CareerRepository, set_plan: Dictionary, pupil_id: String) -> String:
	var said: PackedStringArray = []
	if str(set_plan["focus"]) == ROLE:
		var progress := float(set_plan["progress"])
		said.append("Nearly there in the new role" if progress >= 70.0 else ("Getting used to the role" if progress >= 30.0 else "The role is still strange to them"))
	if set_plan["mentor_id"] != null:
		var mentor_id := str(set_plan["mentor_id"])
		var chance := gets_through(repo.person(mentor_id), repo.person(pupil_id), repo.relationship(mentor_id, pupil_id))
		said.append("The two get on" if chance >= 0.4 else ("They are polite to each other" if chance >= 0.2 else "They have little to say to each other"))
	return ". ".join(said)
