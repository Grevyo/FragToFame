class_name CareerChoice
extends RefCounted
## How an AI professional decides about a club: the step up or down, how happy they are, what they want
## from their career ([Ambitions]), what they remember of the club and of whoever leads it ([Memories]),
## and who is in the dressing room there and here. The strongest reason is the one people hear about.

## Points for a full tier up, before the person's ambition.
const TIER: float = 14.0
## How quickly points turn into certainty.
const SPREAD: float = 11.0
const TEXT_LIMIT: float = 5.0
## Points for doubled pay, more for those who play for money, and the most it can count either way.
const PAY: float = 14.0
const MOST_FOR_PAY: float = 14.0
## What someone who wants to leave is looking for, by what made them unhappy ([method CareerPeople.mood_target]).
const LOOKING_FOR: Dictionary[String, String] = {
	"wants more playing time": "to play more", "team results": "to get away from a losing team", "feels underpaid": "for better pay",
	"believes they belong in a higher tier": "to play at their level", "tension with teammates": "to leave a divided team",
	"worn out by the schedule": "to get their joy in the game back", "recent form": "to find their form again",
	"hurt by losing their place": "after losing their place", "a broken promise": "after a broken promise",
	"going down still hurts": "after going down", "the club turned down a bid": "after being held back once",
	"their manager did not listen": "after falling out with the manager",
}


## The chance someone says yes at [param value] points.
static func chance(value: float) -> float:
	return 1.0 / (1.0 + exp(-value / SPREAD))


## Everything personal about a club: reasons ([points, why yes or why no]) that have nothing to do with its size.
static func personal(repo: CareerRepository, player_id: String, person: Dictionary, org_id: String, day: int) -> Array[Array]:
	var reasons: Array[Array] = []
	var memories := repo.life.memories_of(player_id)
	var club := Memories.about_club(memories, person, org_id, day)
	if not (club["memory"] as Dictionary).is_empty():
		var value := float(club["value"])
		reasons.append([value, "to a club they have good memories of" if value > 0.0 else _grievance(club["memory"] as Dictionary)])
	var leader := Memories.about_leader(memories, person, repo.life.manager_of(org_id), org_id, day)
	if not (leader["memory"] as Dictionary).is_empty():
		var value := float(leader["value"])
		var name := str((leader["memory"] as Dictionary)["other_name"])
		reasons.append([value * 0.9, "to work with %s again" % name if value > 0.0 else "does not want to work with %s again" % name])
	var warmth := 0.5 + int(person.get("sociability", 10)) / 20.0
	for bond: Dictionary in repo.life.bonds_at(player_id, org_id):
		var strength := int(bond["strength"])
		if strength >= CareerPeople.FRIEND_LEVEL:
			reasons.append([strength * 0.13 * warmth, "to play alongside %s" % bond["nickname"]])
		elif strength <= CareerPeople.RIVAL_LEVEL:
			reasons.append([strength * 0.2, "does not get on with %s" % bond["nickname"]])
	return reasons


static func _grievance(memory: Dictionary) -> String:
	match str(memory["kind"]):
		"promise_broken":
			return "has not forgotten a broken promise there"
		"released", "let_go":
			return "has not forgotten being let go there"
	return "did not enjoy their time there"


static func points(reasons: Array[Array]) -> float:
	var total := 0.0
	for reason: Array in reasons:
		total += float(reason[0])
	return total


## A contracted player's view of joining [param to] from [param from]: {value, yes, no}, the last two the
## strongest reason each way in words ("" when nothing stands out). [param starts]: they would be in the five.
## [param pay]: what they would earn against what they earn now (1.0 when that is not known).
static func weigh(repo: CareerRepository, player_id: String, person: Dictionary, from: CareerRecords.OrganisationRecord,
		to: CareerRecords.OrganisationRecord, day: int, starts: bool = true, pay: float = 1.0) -> Dictionary:
	var reasons := personal(repo, player_id, person, to.id, day)
	reasons.append([for_pay(person, pay), "for a better contract" if pay > 1.0 else "would earn less"])
	var here := _club(repo, from, true)
	var there := _club(repo, to, starts)
	var steps := from.tier - to.tier
	reasons.append([steps * TIER * (0.5 + int(person["ambition"]) / 20.0), "for a step up" if steps > 0 else "does not want to step down"])
	reasons.append([clampf((int(there["reputation"]) - int(here["reputation"])) * 0.3, -9.0, 9.0), ""])
	var target_club := ""
	var target := str(person["goal_target"])
	if not target.is_empty():
		person["target_name"] = repo.life.name_of(target)
		var their := repo.active_contract(target) if str(person["goal"]) == "reunite" else null
		target_club = their.organisation_id if their != null else target
	var player := repo.get_player(player_id)
	reasons.append(Ambitions.pull(person, here, there, CareerCatalog.nation_region(player.nation_id), target_club, day - repo.life.joined_day(player_id, from.id)))
	if int(person["wants_move"]) == 1:
		reasons.append([30.0, str(LOOKING_FOR.get(str(person.get("mood_reason", "")), "for a fresh start"))])
	var happiness := int(person["happiness"])
	reasons.append([-happiness * 0.7, "is happy where they are" if happiness > 0 else str(LOOKING_FOR.get(str(person.get("mood_reason", "")), "for a fresh start"))])
	reasons.append([-(int(person["loyalty"]) - 8) * 1.4, "is loyal to %s" % from.name if int(person["loyalty"]) > 8 else ""])
	# What ties them to the people they would leave counts too.
	for reason: Array in personal(repo, player_id, person, from.id, day):
		var tie := float(reason[0])
		var why := "does not want to leave their friends at %s" % from.name if str(reason[1]).begins_with("to play alongside") \
			else ("feels at home at %s" % from.name if tie > 0.0 else "for a fresh start")
		reasons.append([-tie * 0.7, why])
	return _verdict(reasons)


## Pure.
static func for_pay(person: Dictionary, pay: float) -> float:
	return clampf(log(maxf(pay, 0.1)) / log(2.0) * PAY * (1.6 if str(person.get("drive", "")) == "money" else 1.0), -MOST_FOR_PAY, MOST_FOR_PAY)


static func _verdict(reasons: Array[Array]) -> Dictionary:
	var best: Array = [TEXT_LIMIT, ""]
	var worst: Array = [-TEXT_LIMIT, ""]
	for reason: Array in reasons:
		if str(reason[1]).is_empty():
			continue
		if float(reason[0]) > float(best[0]):
			best = reason
		elif float(reason[0]) < float(worst[0]):
			worst = reason
	return {"value": points(reasons), "yes": str(best[1]), "no": str(worst[1])}


static func _club(repo: CareerRepository, org: CareerRecords.OrganisationRecord, starts: bool) -> Dictionary:
	return {"id": org.id, "tier": org.tier, "reputation": repo.organisation_reputation(org.id), "region_id": org.region_id, "starts": starts}


## Whether a free agent signs for [param org]: most do, and more so the longer they have waited, but nobody
## goes back to a club that hurt them, or into a dressing room full of enemies, for the first offer.
static func takes(repo: CareerRepository, player_id: String, org: CareerRecords.OrganisationRecord, day: int, rng: RandomNumberGenerator) -> bool:
	var person := repo.person(player_id)
	if person.is_empty():
		return true
	var left := repo.life.last_left(player_id)
	var waited := day - left if left >= 0 else 180
	var standing := clampf((repo.organisation_reputation(org.id) - repo.reputation(player_id)) * 0.4, -14.0, 14.0)
	return rng.randf() < chance(16.0 + minf(waited, 360.0) * 0.08 + standing + points(personal(repo, player_id, person, org.id, day)))


## How a player who could stay feels about a new deal with their club, as a change of the club's renewal chance.
static func staying(repo: CareerRepository, player_id: String, person: Dictionary, org_id: String, day: int) -> float:
	if person.is_empty():
		return 0.0
	var pull := points(personal(repo, player_id, person, org_id, day)) * 0.004
	match str(person["goal"]):
		"one_club":
			pull += 0.15
		"go_back":
			pull += 0.15 if str(person["goal_target"]) == org_id else -0.05
	return CareerPeople.renewal_modifier(person) + clampf(pull, -0.25, 0.25)
