class_name Memories
extends RefCounted
## What happens to an AI professional stays with them. Each memory is felt according to who they are (an
## ego takes losing a place badly, an ambitious player a lost final) and fades at their own pace: loyal
## people hold on to the good, volatile ones to a grudge. What is left of them colours moods
## ([CareerPeople]), goals ([Ambitions]) and every choice of club ([CareerChoice]), and over the
## years changes the person. Humans keep their own memories: they are the ones playing.

## Kind → [how strongly it is felt, the quality that makes it matter, its story, how it shows in a mood].
## In stories %c is the club, %p the other person, %d the detail and %by "under" whoever was in charge.
const KINDS: Dictionary[String, Array] = {
	"title": [26, "ambition", "Won the %d with %c", "still enjoying a title"],
	"top_title": [38, "ambition", "Won the %d with %c, among the best in the world", "still enjoying a great title"],
	"honoured": [9, "ego", "Named player of the month at %c", "proud of a prize"],
	"prize": [18, "ego", "Named %d while at %c", "proud of a prize"],
	"lost_final": [-12, "ambition", "Lost the final of the %d with %c", "a lost final still hurts"],
	"promoted": [12, "ambition", "Went up a tier with %c", "proud of going up"],
	"relegated": [-11, "ambition", "Went down a tier with %c", "going down still hurts"],
	"chance": [14, "loyalty", "Given a starting place at %c%by", "grateful for a place in the team"],
	"dropped": [-14, "ego", "Lost their place at %c%by", "hurt by losing their place"],
	"released": [-24, "ego", "Released by %c%by", "released by the club"],
	"let_go": [-15, "ego", "Not offered a new deal by %c%by", "not wanted by the club"],
	"closed": [-6, "loyalty", "Lost their club when %c closed", "their club closed"],
	"taken_in": [12, "loyalty", "Signed by %c after %d without a team", "grateful to have a club again"],
	"raised": [24, "loyalty", "Came through the academy of %c", "at the club that raised them"],
	"mentored": [10, "sociability", "Taken under the wing of %p at %c", "looked after by a teammate"],
	"promise_kept": [16, "loyalty", "Was promised %d at %c, and got it%by", "the club kept its word"],
	"promise_broken": [-30, "ambition", "Was promised %d at %c and was let down%by", "a broken promise"],
	"heard": [16, "loyalty", "Talked about %d at %c%by, and was heard", "their manager listened"],
	"brushed_off": [-18, "ego", "Talked about %d at %c%by, and was brushed off", "their manager did not listen"],
	"blocked": [-14, "ambition", "Wanted to leave %c, who turned a bid down%by", "the club turned down a bid"],
}
## Memories that last: twice as long as the rest.
const LASTING: Array[String] = ["title", "top_title", "raised"]
## Days a memory is looked back on when someone decides something.
const REACH: int = 6 * GameDate.DAYS_PER_YEAR
## Feelings about one club never go beyond this.
const LIMIT: float = 60.0
## Without a team this long, whoever signs them is remembered for it.
const LOST_DAYS: int = 60


## How [param kind] of thing is felt by [param person] (-100..100).
static func felt(kind: String, person: Dictionary, weight: float = 1.0) -> int:
	return clampi(roundi(float(KINDS[kind][0]) * weight * (0.5 + float(person.get(str(KINDS[kind][1]), 10)) / 20.0)), -100, 100)


## What is left of a memory after [param days].
static func faded(memory: Dictionary, person: Dictionary, today: int) -> float:
	var feeling := float(memory["feeling"])
	var half_life := 160.0 + 22.0 * int(person.get("loyalty", 10)) if feeling > 0.0 else 120.0 + 30.0 * (20 - int(person.get("temperament", 10)))
	if LASTING.has(str(memory["kind"])):
		half_life *= 2.0
	return feeling * pow(0.5, maxf(today - int(memory["day"]), 0.0) / half_life)


## What a person feels about a club now: {value, memory (the strongest one, {} without any)}.
static func about_club(memories: Array, person: Dictionary, org_id: String, today: int) -> Dictionary:
	return _summed(memories, person, today, func(memory: Dictionary) -> bool: return str(memory["organisation_id"]) == org_id)


## What a person feels about someone they have worked for, from anywhere but [param elsewhere_than].
static func about_leader(memories: Array, person: Dictionary, staff_id: String, elsewhere_than: String, today: int) -> Dictionary:
	return _summed(memories, person, today, func(memory: Dictionary) -> bool:
		return not staff_id.is_empty() and str(memory["other_id"]) == staff_id and str(memory["organisation_id"]) != elsewhere_than)


## Who thinks what of the people they have worked for: {staff_id: {player_id: what is left of it all}}.
static func followers(repo: CareerRepository, today: int) -> Dictionary[String, Dictionary]:
	var people := repo.people()
	var found: Dictionary[String, Dictionary] = {}
	var all := repo.life.memories(today - REACH)
	for player_id: String in all:
		for memory: Dictionary in all[player_id]:
			var leader := str(memory["other_id"])
			if leader.is_empty() or str(memory["kind"]) == "mentored" or not people.has(player_id):
				continue
			var by: Dictionary = found.get_or_add(leader, {})
			by[player_id] = float(by.get(player_id, 0.0)) + faded(memory, people[player_id], today)
	return found


static func _summed(memories: Array, person: Dictionary, today: int, counts: Callable) -> Dictionary:
	var total := 0.0
	var strongest: Dictionary = {}
	var most := 0.0
	for memory: Dictionary in memories:
		if not bool(counts.call(memory)):
			continue
		var left := faded(memory, person, today)
		total += left
		if absf(left) > absf(most):
			most = left
			strongest = memory
	return {"value": clampf(total, -LIMIT, LIMIT), "memory": strongest}


## The memory in words.
static func story(memory: Dictionary) -> String:
	var other := str(memory.get("other_name", ""))
	return str(KINDS[str(memory["kind"])][2]).replace("%by", ", under %s" % other if not other.is_empty() else "") \
		.replace("%c", str(memory["club_name"])).replace("%p", other if not other.is_empty() else "a teammate").replace("%d", str(memory["detail"]))


# --- Making them -------------------------------------------------------------------------------

## [param player_id] will remember this. [param other_id]: the person it is down to; left out, whoever
## leads the club's team. Humans are skipped.
static func remember(repo: CareerRepository, player_id: String, kind: String, org_id: String, day: int, detail: String = "",
		weight: float = 1.0, other_id: String = "") -> bool:
	var person := repo.person(player_id)
	if person.is_empty():
		return true
	var by := other_id
	if by.is_empty() and str(KINDS[kind][2]).contains("%by"):
		by = repo.life.manager_of(org_id)
	return repo.life.add_memory(player_id, day, kind, org_id, by, felt(kind, person, weight), detail)


static func remember_all(repo: CareerRepository, org_id: String, kind: String, day: int, detail: String = "", weight: float = 1.0) -> bool:
	for member: Dictionary in repo.roster(org_id):
		# It means less from the bench.
		var share := 0.5 if (member["contract"] as CareerRecords.ContractRecord).is_substitute else 1.0
		if not remember(repo, (member["player"] as CareerRecords.PlayerRecord).id, kind, org_id, day, detail, weight * share):
			return false
	return true


## Someone signed by [param org_id] after a long time without a team remembers who gave them one.
static func taken_in(repo: CareerRepository, player_id: String, org_id: String, day: int) -> bool:
	var left := repo.life.last_left(player_id)
	if left < 0 or day - left < LOST_DAYS:
		return true
	var months := roundi((day - left) / 30.0)
	return remember(repo, player_id, "taken_in", org_id, day, "%d months" % months, clampf(months / 4.0, 0.5, 1.8))


# --- What they make of a person ------------------------------------------------------------------

## New Year: a year leaves its mark. Which way someone changes, and how likely, comes from what
## happened to them: {quality: chance of a step up (down when negative)}.
static func marks(memories: Array, person: Dictionary, age: int, today: int) -> Dictionary[String, float]:
	var by_kind: Dictionary[String, float] = {}
	for memory: Dictionary in memories:
		if today - int(memory["day"]) <= GameDate.DAYS_PER_YEAR:
			by_kind[str(memory["kind"])] = by_kind.get(str(memory["kind"]), 0.0) + float(memory["feeling"]) / 40.0
	var of := func(kinds: Array) -> float:
		var total := 0.0
		for kind: String in kinds:
			total += by_kind.get(kind, 0.0)
		return total
	var hurt: float = of.call(["released", "let_go", "promise_broken", "blocked"])
	var won: float = of.call(["title", "top_title"])
	return {
		"loyalty": float(of.call(["promise_kept", "raised", "taken_in", "chance"])) * 0.6 + hurt * 0.6,
		"ego": won * 0.5 + float(of.call(["released", "dropped", "relegated"])) * 0.4,
		"ambition": -float(of.call(["lost_final"])) * 0.5 - (won * 0.4 if age >= 29 else 0.0),
		"professionalism": float(of.call(["mentored"])) * 1.4 - float(of.call(["dropped"])) * 0.3 * (1.0 if int(person.get("temperament", 10)) >= 9 else -1.0),
		# People calm down as they grow up, unless they keep being let down.
		"temperament": clampf((age - 20) * 0.03, 0.0, 0.2) + hurt * 0.3,
	}


static func new_year(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	var everyone := repo.people()
	var all := repo.life.memories(day - GameDate.DAYS_PER_YEAR)
	for found: Dictionary in repo.ai_players():
		var id := str(found["id"])
		if not everyone.has(id):
			continue
		var changes := marks(all.get(id, []), everyone[id], GameDate.age(int(found["birth_day"]), day), day)
		for quality: String in changes:
			var chance := changes[quality]
			if rng.randf() < absf(chance) and not repo.life.set_quality(id, quality, int(everyone[id][quality]) + (1 if chance > 0.0 else -1)):
				return false
	return true
