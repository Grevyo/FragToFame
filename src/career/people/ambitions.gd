class_name Ambitions
extends RefCounted
## What AI professionals want from their careers. A goal comes from who they are and what has
## happened to them: it is reached, given up when it takes too long, or pushed aside by something that
## hurt more, and then there is a next one. The goal pulls on every choice of club ([CareerChoice]).

const REACHED: String = "reached"
const GIVEN_UP: String = "given_up"
const CHANGED: String = "changed"
const OUTCOMES: Dictionary[String, String] = {REACHED: "Reached", GIVEN_UP: "Gave it up", CHANGED: "Other things came first"}
const ONE_CLUB_DAYS: int = 5 * GameDate.DAYS_PER_YEAR
const STAR_REPUTATION: int = 70
## A first goal met this soon was met from the start.
const FIRST_LOOK: int = 45
## A friend this close is missed.
const CLOSE: int = 55
## What is left of a grudge, or of good memories of an old club, before it becomes a goal.
const GRUDGE: float = -14.0
const FOND: float = 16.0
const GRUDGE_KINDS: Array[String] = ["released", "let_go", "promise_broken"]


## Whether a goal is met. [param facts]: day, set_day, tier, joined_day, reputation, top_reputation (the best
## of anybody else), is_substitute, abroad, titles and top_titles (since the goal was set), with_target, beat_target.
static func reached(goal: String, facts: Dictionary) -> bool:
	match goal:
		"win_title":
			return int(facts.get("titles", 0)) > 0
		"win_top_title":
			return int(facts.get("top_titles", 0)) > 0
		"reach_tier_1":
			return int(facts["tier"]) == 1
		"one_club":
			return int(facts["day"]) - int(facts["joined_day"]) >= ONE_CLUB_DAYS
		"become_star":
			return int(facts["reputation"]) >= STAR_REPUTATION
		"number_one":
			return int(facts["reputation"]) > int(facts["top_reputation"])
		"play_abroad":
			return bool(facts["abroad"])
		"earn_place":
			return not bool(facts["is_substitute"])
		"reunite", "go_back":
			return bool(facts.get("with_target", false))
		"prove_wrong":
			return bool(facts.get("beat_target", false))
	return false


## What someone could want next: {goal: weight}. Nothing they already have. [param openings]: grudge, fond
## (club ids) and friend (player id) with the strength of the feeling: {kind: {id, strength}}.
static func options(person: Dictionary, facts: Dictionary, openings: Dictionary, age: int) -> Dictionary[String, float]:
	var found: Dictionary[String, float] = {}
	for goal: String in PersonVoice.GOALS:
		if ["reunite", "go_back", "prove_wrong", "earn_place"].has(goal) or reached(goal, facts):
			continue
		found[goal] = 3.0 if (PersonVoice.GOALS[goal][1] as Array).has(person["drive"]) else 0.5
	if int(facts["tier"]) > 2:
		found.erase("win_top_title")
	if int(facts["reputation"]) < STAR_REPUTATION - 10:
		found.erase("number_one")
	# Late in a career there is less time: a last title matters more than new places.
	if age >= 29:
		found["win_title"] = found.get("win_title", 0.0) + (age - 28) * 0.6
		found.erase("play_abroad")
	if bool(facts["is_substitute"]):
		found["earn_place"] = 1.0 + int(person["ambition"]) * 0.3
	if openings.has("grudge"):
		found["prove_wrong"] = -float(openings["grudge"]["strength"]) / 8.0 * int(person["ego"]) / 10.0
	if openings.has("friend"):
		found["reunite"] = float(openings["friend"]["strength"]) / 40.0 * int(person["sociability"]) / 10.0
	if openings.has("fond"):
		found["go_back"] = float(openings["fond"]["strength"]) / 12.0 * int(person["loyalty"]) / 10.0
	return found


## The target a goal is about.
static func target_of(goal: String, openings: Dictionary) -> String:
	var kind: String = {"prove_wrong": "grudge", "reunite": "friend", "go_back": "fond"}.get(goal, "")
	return str((openings[kind] as Dictionary)["id"]) if openings.has(kind) else ""


## Days before someone stops chasing a goal: ambitious people hold on for years.
static func patience(person: Dictionary) -> int:
	return 300 + int(person["ambition"]) * 55


## How much joining [param to] instead of staying at [param from] serves their goal, and why: [points, reason].
## Both clubs: {id, tier, reputation, region_id, starts}. [param home_region]: where they come from.
static func pull(person: Dictionary, from: Dictionary, to: Dictionary, home_region: String, target_club: String, days_here: int) -> Array:
	var keen := 0.6 + int(person["ambition"]) / 25.0
	var standing := float(int(to["reputation"]) - int(from.get("reputation", 0)))
	match str(person["goal"]):
		"win_title", "win_top_title":
			return [clampf(standing * 0.6, -16.0, 16.0) * keen, "to win titles" if standing > 0.0 else "sees better chances of a title elsewhere"]
		"reach_tier_1":
			if int(to["tier"]) == 1 and int(from.get("tier", 5)) > 1:
				return [20.0 * keen, "to play in the top tier at last"]
		"become_star", "number_one":
			return [clampf(standing * 0.4, -10.0, 12.0) * keen, "for a bigger stage" if standing > 0.0 else "wants a bigger stage"]
		"one_club":
			if not from.is_empty():
				return [-6.0 - 18.0 * clampf(float(days_here) / ONE_CLUB_DAYS, 0.0, 1.0), "wants to be a one-club player"]
		"play_abroad":
			if str(to["region_id"]) != home_region and str(from.get("region_id", home_region)) == home_region:
				return [18.0, "to play abroad"]
		"earn_place":
			return [14.0 * keen, "for a place in the team"] if bool(to.get("starts", true)) else [-12.0, "wants to play, not to sit on another bench"]
		"reunite":
			if target_club == str(to["id"]):
				return [26.0, "to play alongside %s again" % person.get("target_name", "a friend")]
		"go_back":
			if target_club == str(to["id"]):
				return [28.0, "to come back to the club they missed"]
		"prove_wrong":
			if target_club == str(to["id"]):
				return [-30.0, "wants to beat them, not to join them"]
	return [0.0, ""]


# --- In the world --------------------------------------------------------------------------------

## Where the people in a goal or a grudge lead: grudge and fond clubs and a missed friend.
static func openings(repo: CareerRepository, player_id: String, person: Dictionary, memories: Array, org_id: String, day: int) -> Dictionary:
	var found: Dictionary = {}
	var clubs: Dictionary[String, bool] = {}
	for memory: Dictionary in memories:
		clubs[str(memory["organisation_id"])] = true
	for club_id: String in clubs:
		if club_id == org_id:
			continue
		var feeling := Memories.about_club(memories, person, club_id, day)
		var value := float(feeling["value"])
		if value <= GRUDGE and GRUDGE_KINDS.has(str((feeling["memory"] as Dictionary)["kind"])) \
				and (not found.has("grudge") or value < float(found["grudge"]["strength"])):
			found["grudge"] = {"id": club_id, "strength": value}
		elif value >= FOND and (not found.has("fond") or value > float(found["fond"]["strength"])):
			found["fond"] = {"id": club_id, "strength": value}
	var friend := repo.life.friend_elsewhere(player_id, org_id, CLOSE)
	if not friend.is_empty():
		found["friend"] = {"id": str(friend["other_id"]), "strength": float(friend["strength"])}
	return found


## Once a month: has the goal been reached, has it taken too long, or does something else matter more
## now? Returns what happened: "" or one of [constant OUTCOMES]; [param person] carries the new goal.
static func review(repo: CareerRepository, player_id: String, person: Dictionary, facts: Dictionary, memories: Array, org_id: String,
		age: int, day: int, rng: RandomNumberGenerator) -> String:
	var outcome := ""
	if reached(str(person["goal"]), facts):
		# Someone who already had what they first wished for wants something else: nothing to celebrate.
		if day - int(person["goal_set_day"]) <= FIRST_LOOK and repo.life.past_goals(player_id).is_empty():
			choose(repo, player_id, person, facts, memories, org_id, age, day, rng)
			return ""
		outcome = REACHED
	elif _impossible(repo, person):
		outcome = CHANGED
	elif day - int(person["goal_set_day"]) > patience(person) and rng.randf() < 0.2:
		outcome = GIVEN_UP
	elif str(person["goal"]) != "prove_wrong" and _fresh_wound(person, memories, org_id, day) and rng.randf() < int(person["ego"]) / 40.0:
		outcome = CHANGED
	if outcome.is_empty():
		return ""
	if not repo.life.end_goal(player_id, person, outcome, day):
		return ""
	choose(repo, player_id, person, facts, memories, org_id, age, day, rng, outcome == CHANGED)
	return outcome


## Gives someone their next goal. [param wounded]: what hurt them comes first.
static func choose(repo: CareerRepository, player_id: String, person: Dictionary, facts: Dictionary, memories: Array, org_id: String,
		age: int, day: int, rng: RandomNumberGenerator, wounded: bool = false) -> bool:
	# Titles won for the last goal do not count for the next.
	var from_now := facts.merged({"titles": 0, "top_titles": 0}, true)
	var ways := openings(repo, player_id, person, memories, org_id, day)
	var weights := options(person, from_now, ways, age)
	if wounded and weights.has("prove_wrong"):
		weights = {"prove_wrong": 1.0}
	elif weights.size() > 1:
		weights.erase(str(person["goal"]))
	if weights.is_empty():
		weights["win_title"] = 1.0
	person["goal"] = CareerPeople.weighted(rng, weights)
	person["goal_target"] = target_of(str(person["goal"]), ways)
	person["goal_set_day"] = day
	return repo.life.set_goal(player_id, str(person["goal"]), str(person["goal_target"]), day)


## A friend who stopped playing or a club that closed cannot be the point any more.
static func _impossible(repo: CareerRepository, person: Dictionary) -> bool:
	var target := str(person["goal_target"])
	match str(person["goal"]):
		"reunite":
			return repo.active_contract(target) == null
		"go_back", "prove_wrong":
			var org := repo.get_organisation(target)
			return org == null or not org.active
	return false


static func _fresh_wound(person: Dictionary, memories: Array, org_id: String, day: int) -> bool:
	return memories.any(func(memory: Dictionary) -> bool:
		return GRUDGE_KINDS.has(str(memory["kind"])) and str(memory["organisation_id"]) != org_id and day - int(memory["day"]) <= 120 \
			and Memories.faded(memory, person, day) <= GRUDGE)
