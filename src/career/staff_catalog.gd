class_name StaffCatalog
extends RefCounted
## Fixed vocabulary for the people around the players: jobs, what they are good at, which jobs an
## organisation of each tier fills, and what it pays. IDs are stable strings stored in saves.

const MANAGER: StringName = &"manager"

const JOBS: Array[StringName] = [&"manager", &"coach", &"analyst", &"scout", &"performance"]
const JOB_NAMES: Dictionary[StringName, String] = {
	&"manager": "Manager", &"coach": "Coach", &"analyst": "Analyst", &"scout": "Scout",
	&"performance": "Performance coach",
}
## 1-100, like player abilities: a true value and what the world believes.
const ABILITIES: Array[StringName] = [&"tactics", &"mechanics", &"development", &"motivation", &"analysis",
	&"judgement", &"wellbeing", &"negotiation"]
const ABILITY_NAMES: Dictionary[StringName, String] = {
	&"tactics": "Tactics", &"mechanics": "Mechanical coaching", &"development": "Developing players",
	&"motivation": "Motivation", &"analysis": "Studying opponents", &"judgement": "Judging players",
	&"wellbeing": "Looking after people", &"negotiation": "Negotiation",
}
## What each job leans on.
const JOB_FOCUS: Dictionary[StringName, Array] = {
	&"manager": [&"motivation", &"tactics", &"negotiation"],
	&"coach": [&"tactics", &"mechanics", &"development"],
	&"analyst": [&"analysis", &"tactics"],
	&"scout": [&"judgement", &"development"],
	&"performance": [&"wellbeing", &"motivation"],
}
## Jobs an organisation fills, by tier: smaller ones leave more to the manager.
const TIER_JOBS: Dictionary[int, Array] = {
	1: [&"manager", &"coach", &"analyst", &"scout", &"performance"],
	2: [&"manager", &"coach", &"analyst", &"scout"],
	3: [&"manager", &"coach"],
	4: [&"manager"],
}
## Typical ability of staff at each tier (0 = between jobs), and the monthly salary range.
const TIER_LEVEL: Dictionary[int, int] = {1: 74, 2: 65, 3: 56, 4: 46, 0: 48}
const TIER_SALARY: Dictionary[int, Vector2i] = {1: Vector2i(4000, 11000), 2: Vector2i(1200, 3200),
	3: Vector2i(250, 900), 4: Vector2i(0, 250)}
const JOB_PAY: Dictionary[StringName, float] = {&"manager": 1.0, &"coach": 0.8, &"analyst": 0.5, &"scout": 0.5,
	&"performance": 0.55}
## Personal qualities, 1-20.
const QUALITIES: Array[StringName] = [&"ambition", &"loyalty", &"professionalism", &"temperament", &"youth_trust"]


static func job_name(job: StringName) -> String:
	return JOB_NAMES.get(job, String(job).capitalize())


static func ability_name(ability: StringName) -> String:
	return ABILITY_NAMES.get(ability, String(ability).capitalize())


## How well someone with these [param values] suits [param job] (1-100).
static func fit(job: StringName, values: Dictionary) -> float:
	var focus: Array = JOB_FOCUS.get(job, [])
	var total := 0.0
	for ability: StringName in ABILITIES:
		total += int(values.get(ability, 0))
	var main := 0.0
	for ability: StringName in focus:
		main += int(values.get(ability, 0))
	return 0.75 * main / maxi(focus.size(), 1) + 0.25 * total / ABILITIES.size()


## The job someone with these [param values] suits best.
static func best_job(values: Dictionary) -> StringName:
	var best := JOBS[0]
	for job: StringName in JOBS:
		if fit(job, values) > fit(best, values):
			best = job
	return best


## Monthly salary for [param job] at a [param tier] organisation for someone of [param level].
static func salary(tier: int, job: StringName, level: float) -> int:
	var span: Vector2i = TIER_SALARY.get(tier, TIER_SALARY[4])
	var typical: int = TIER_LEVEL.get(tier, TIER_LEVEL[4])
	var share := clampf(0.5 + (level - typical) / 24.0, 0.0, 1.0)
	return roundi(lerpf(span.x, span.y, share) * JOB_PAY.get(job, 0.5) / 50.0) * 50


## The two things people say they are best at, from what the world believes.
static func known_for(believed: Dictionary) -> String:
	var order: Array[StringName] = ABILITIES.duplicate()
	order.sort_custom(func(a: StringName, b: StringName) -> bool: return int(believed.get(a, 0)) > int(believed.get(b, 0)))
	return "%s, %s" % [ability_name(order[0]), ability_name(order[1]).to_lower()]


## Public words for what someone is like, from their qualities.
static func descriptors(person: Dictionary) -> PackedStringArray:
	var words: PackedStringArray = []
	for entry: Array in [[&"ambition", "Ambitious", "Content where they are"], [&"loyalty", "Loyal", "Quick to move on"],
			[&"professionalism", "Demanding", "Relaxed about standards"], [&"temperament", "Calm", "Short-tempered"],
			[&"youth_trust", "Trusts young players", "Prefers experience"]]:
		var value := int(person.get(entry[0], 10))
		if value >= 14:
			words.append(str(entry[1]))
		elif value <= 7:
			words.append(str(entry[2]))
	if words.is_empty():
		words.append("Even-tempered")
	return words


## "Excellent", "Good"… for a facility or quality on the 1-20 scale.
static func level_word(value: int) -> String:
	if value >= 17:
		return "World-class"
	if value >= 14:
		return "Excellent"
	if value >= 11:
		return "Good"
	if value >= 8:
		return "Decent"
	if value >= 5:
		return "Basic"
	return "Minimal"
