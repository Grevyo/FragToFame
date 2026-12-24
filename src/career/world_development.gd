class_name WorldDevelopment
extends RefCounted
## How AI professionals change over time. Every month each player's matches, team, mood and
## character are gathered into a [PlayerGrowth.Month], which decides what they learnt or lost; the
## world's opinion (perceived values) slowly catches up with the truth; and at the turn of the year
## some retire.
##
## The decisions are pure functions over plain dictionaries so they can be tested without a
## database; [method monthly] and [method retirements] apply them to a career.
## Humans are never touched: their real skill is the person playing.

## Mechanical abilities fade with age; the rest is experience and keeps longer.
const MECHANICAL: Array[StringName] = [&"aim", &"reaction", &"spray_control", &"crosshair_placement", &"movement"]
## Monthly chance per mechanical ability to drop a point, per year of age past this.
const DECLINE_START_AGE: int = 29
const DECLINE_PER_YEAR: float = 0.06
## Experience abilities only start to fade this late, at a fraction of the mechanical rate.
const LATE_DECLINE_AGE: int = 33
const LATE_DECLINE_SHARE: float = 0.3
## Perceived values move one point towards the truth with this chance plus a confidence share.
const DRIFT_BASE: float = 0.2
const DRIFT_CONFIDENCE: float = 0.5
## Maps in a month at which opinions drift and confidence grows at full pace.
const FULL_EXPOSURE_MAPS: float = 8.0
## A young player this much better than this long ago is a story.
const BREAKTHROUGH_DAYS: int = 182
const BREAKTHROUGH_POINTS: int = 5
## Days without a team after which a professional may give up.
const UNWANTED_DAYS: int = 300
## Share of the distance to the team's level that a player nobody knows is misjudged by, and the most.
const COMPANY_SHARE: float = 0.7
const MOST_BIAS: float = 9.0
## Retirement: chance per year of age past this, certainty-ish at the hard age, extra for
## unsigned players who are not good enough to keep going.
const RETIREMENT_START_AGE: int = 28
const RETIREMENT_PER_YEAR: float = 0.05
const RETIREMENT_HARD_AGE: int = 37
const STRUGGLING_RATING: int = 50
const STRUGGLING_CHANCE: float = 0.25


## Mean of the real abilities (potential excluded). 0 when there are none.
static func overall(values: Dictionary) -> int:
	var total := 0
	var count := 0
	for ability: StringName in CareerCatalog.ABILITIES:
		if values.has(ability):
			total += int(values[ability])
			count += 1
	return roundi(float(total) / count) if count > 0 else 0


## Monthly chance that a mechanical ability drops a point.
static func decline_chance(age: int) -> float:
	return maxf(0.0, DECLINE_PER_YEAR * (age - DECLINE_START_AGE))


## Points by which the world misjudges a player in the long run: people judge by the company a player
## keeps. Too good for their team, they are taken for another decent player there; carried by a great
## one, they look better than they are. The better known, the smaller the mistake. Clubs that watch
## for themselves ([ClubKnowledge]) see through it.
static func company_bias(level: int, tier: int, confidence: int) -> float:
	var typical: int = WorldGenerator.TIER_PROFILE.get(tier, WorldGenerator.TIER_PROFILE[4])[0]
	return clampf((typical - level) * COMPANY_SHARE * (1.2 - clampf(confidence / 100.0, 0.0, 1.0)), -MOST_BIAS, MOST_BIAS)


## Opinion catching up with reality, or with what passes for it ([param bias], [method company_bias]):
## each perceived ability may move a point. Returns only the abilities that changed.
static func drift(seen: Dictionary, truth: Dictionary, confidence: int, rng: RandomNumberGenerator,
		exposure: float = 1.0, bias: float = 0.0) -> Dictionary:
	var changes: Dictionary = {}
	var chance := (DRIFT_BASE + DRIFT_CONFIDENCE * clampf(confidence / 100.0, 0.0, 1.0)) * clampf(exposure, 0.0, 1.0)
	for ability: StringName in CareerCatalog.ABILITIES:
		if not seen.has(ability) or not truth.has(ability):
			continue
		var difference := clampi(roundi(int(truth[ability]) + bias), 1, 99) - int(seen[ability])
		if difference != 0 and rng.randf() < chance:
			changes[ability] = int(seen[ability]) + signi(difference)
	return changes


## How much the world saw of a player in a month (0.4..1): mostly the maps they played. Even an
## unseen month leaves something (online play, streams, word of mouth).
static func exposure(maps: int) -> float:
	return 0.4 + 0.6 * minf(maps / FULL_EXPOSURE_MAPS, 1.0)


## The world's confidence in a player after a month. Every map watched closes part of the
## room to the tier's visibility ceiling [param cap]; a month unseen lets the view go stale.
static func confidence_after(confidence: int, maps: int, cap: int, rng: RandomNumberGenerator) -> int:
	if maps == 0:
		return confidence - (1 if confidence > cap / 2 and rng.randf() < 0.3 else 0)
	var room := maxf(cap - confidence, 0.0)
	return confidence + roundi(room * minf(maps / FULL_EXPOSURE_MAPS, 1.5) * 0.2)


## Chance an AI player retires at the turn of the year.
static func retirement_chance(age: int, rating: int, has_contract: bool) -> float:
	var chance := 0.0
	if age > RETIREMENT_START_AGE:
		chance = RETIREMENT_PER_YEAR * (age - RETIREMENT_START_AGE)
	if age >= RETIREMENT_HARD_AGE:
		chance = 0.9
	if not has_contract and age >= 26 and rating < STRUGGLING_RATING:
		chance += STRUGGLING_CHANCE
	return clampf(chance, 0.0, 0.95)


## Applies one month of development and opinion drift to every AI player on [param day].
static func monthly(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	var truths := repo.all_abilities()
	var opinions := repo.all_perceived()
	var watched := repo.maps_since(day - 30)
	var months := gather_months(repo, day, truths, opinions)
	DevelopmentPlans.gather(repo, months)
	for found: Dictionary in repo.ai_players():
		var id := str(found["id"])
		var truth: Dictionary = truths.get(id, {})
		if truth.is_empty():
			continue
		var month := months[id]
		var own := overall(truth)
		var changes := PlayerGrowth.develop(truth, StringName(str(found["preferred_role"])), month, rng)
		if not changes.is_empty():
			if not repo.set_abilities(id, changes):
				return false
			truth.merge(changes, true)
			if not repo.record_ability_history(id, day, overall(truth)):
				return false
		if not repo.record_growth_month(id, day, month.maps, month.rating, PlayerGrowth.summary(month, own)):
			return false
		var seen: Dictionary = opinions.get(id, {})
		if seen.is_empty():
			continue
		var confidence := repo.perceived_confidence(id)
		var tier := int(found["tier"]) if found["tier"] != null else 0
		var cap: int = CareerStart.TIER_CONFIDENCE.get(tier, CareerStart.TIER_CONFIDENCE[0])
		var maps := int(watched.get(id, 0))
		var new_confidence := confidence_after(confidence, maps, cap, rng)
		var revised := drift(seen, truth, confidence, rng, exposure(maps), company_bias(overall(truth), tier, confidence))
		if revised.is_empty() and new_confidence == confidence:
			continue
		seen.merge(revised, true)
		if not repo.set_perceived(id, seen, new_confidence, day):
			return false
	return DevelopmentPlans.monthly(repo, day, months, truths, rng) and repo.team.clear_practice() and _breakthroughs(repo, day)


## What every AI player went through in the month before [param day], by player id: simulated maps
## and the human's played ones alike. Humans count as teammates and opponents (as the world sees them).
static func gather_months(repo: CareerRepository, day: int, truths: Dictionary[String, Dictionary],
		opinions: Dictionary[String, Dictionary]) -> Dictionary[String, PlayerGrowth.Month]:
	var levels: Dictionary[String, int] = {}
	for id: String in opinions:
		levels[id] = overall(truths[id] if truths.has(id) else opinions[id])
	var months: Dictionary[String, PlayerGrowth.Month] = {}
	var people := repo.people()
	var traits := repo.all_traits()
	var morales := repo.all_morale()
	for found: Dictionary in repo.ai_players():
		var id := str(found["id"])
		var month := PlayerGrowth.Month.new()
		month.age = GameDate.age(int(found["birth_day"]), day)
		month.person = people.get(id, {})
		month.traits.assign(traits.get(id, {}) as Dictionary)
		month.morale = morales.get(id, 0)
		months[id] = month
	_add_matches(months, repo.lines_since(day - 30), levels)
	_add_squads(months, repo, truths, opinions)
	return months


static func _add_matches(months: Dictionary[String, PlayerGrowth.Month], lines: Array[Dictionary], levels: Dictionary[String, int]) -> void:
	# The level of each side on each map: {map: {side: [total, players]}}.
	var sides: Dictionary[String, Dictionary] = {}
	for line: Dictionary in lines:
		var on_map: Dictionary = sides.get_or_add(str(line["map_key"]), {})
		var side: Array = on_map.get_or_add(str(line["side"]), [0, 0])
		side[0] += levels.get(str(line["player_id"]), 50)
		side[1] += 1
	var rounds: Dictionary[String, int] = {}
	for line: Dictionary in lines:
		var id := str(line["player_id"])
		if not months.has(id):
			continue
		var month := months[id]
		month.rating = float(line["rating"]) if month.maps == 0 else month.rating + float(line["rating"])
		month.maps += 1
		month.openings += int(line["opening_kills"])
		month.clutches += int(line["clutch_wins"])
		month.assists += int(line["assists"])
		month.kast += int(line["kast_rounds"])
		rounds[id] = rounds.get(id, 0) + int(line["rounds"])
		var faced := 0.0
		var on_map := sides[str(line["map_key"])]
		for side: String in on_map:
			if side != str(line["side"]):
				faced = float(on_map[side][0]) / int(on_map[side][1])
		month.opposition += faced if faced > 0.0 else float(levels.get(id, 50))
	for id: String in rounds:
		var month := months[id]
		month.rating /= month.maps
		month.opposition /= month.maps
		month.openings /= month.maps
		month.clutches /= month.maps
		month.assists /= month.maps
		month.kast /= maxi(rounds[id], 1)


static func _add_squads(months: Dictionary[String, PlayerGrowth.Month], repo: CareerRepository,
		truths: Dictionary[String, Dictionary], opinions: Dictionary[String, Dictionary]) -> void:
	var practice := repo.team.practice()
	var squads: Dictionary[String, Array] = {}
	for contract: Dictionary in repo.contracted_players():
		(squads.get_or_add(str(contract["organisation_id"]), []) as Array).append(str(contract["player_id"]))
	for org_id: String in squads:
		for id: String in squads[org_id]:
			if not months.has(id):
				continue
			var month := months[id]
			month.has_team = true
			month.practice = practice.get(id, {})
			month.days_out = int(month.practice.get(TeamSessions.OUT, 0))
			for other: String in squads[org_id]:
				if other == id:
					continue
				var skills: Dictionary = truths[other] if truths.has(other) else opinions.get(other, {})
				for ability: StringName in CareerCatalog.ABILITIES:
					month.teachers[ability] = maxi(month.teachers.get(ability, 0), int(skills.get(ability, 0)))


## Reports young players whose last half-year was exceptional, at most once a year each.
static func _breakthroughs(repo: CareerRepository, day: int) -> bool:
	for found: Dictionary in repo.fast_risers(day, BREAKTHROUGH_DAYS, BREAKTHROUGH_POINTS):
		if GameDate.age(int(found["birth_day"]), day) > PlayerGrowth.BREAKOUT_AGE:
			continue
		if not repo.add_news(day, WorldSimulation.NEWS_BREAKTHROUGH, WorldSimulation.NOTABLE if int(found["tier"]) <= 2 else WorldSimulation.MINOR,
				"%s is one of the most improved young players around at %s." % [found["nickname"], found["org_name"]],
				str(found["id"]), str(found["organisation_id"])):
			return false
	return true


## Turn-of-the-year retirements, appended to [param retired] as {id, nickname, reputation, age,
## org_name}. Returns false if a write failed.
static func retirements(repo: CareerRepository, day: int, rng: RandomNumberGenerator,
		retired: Array[Dictionary]) -> bool:
	var truths := repo.all_abilities()
	for found: Dictionary in repo.ai_players():
		var id := str(found["id"])
		var age := GameDate.age(int(found["birth_day"]), day)
		var rating := overall(truths.get(id, {}))
		if rng.randf() >= retirement_chance(age, rating, found["organisation_id"] != null):
			continue
		var org_name := ""
		if found["organisation_id"] != null:
			var org := repo.get_organisation(str(found["organisation_id"]))
			org_name = org.name if org != null else ""
		if not repo.retire_player(id, day):
			return false
		retired.append({"id": id, "nickname": str(found["nickname"]), "reputation": int(found["reputation"]),
			"age": age, "org_name": org_name})
	return true


## While the world has more professionals than it needs ([param surplus]), those no team has wanted for
## a long time stop, the least thought of first. Appended to [param retired] like [method retirements].
static func give_up(repo: CareerRepository, surplus: int, day: int, retired: Array[Dictionary]) -> bool:
	if surplus <= 0:
		return true
	for found: Dictionary in repo.unwanted_players(day - UNWANTED_DAYS, surplus):
		if not repo.retire_player(str(found["id"]), day):
			return false
		retired.append({"id": str(found["id"]), "nickname": str(found["nickname"]), "reputation": int(found["reputation"]),
			"age": GameDate.age(int(found["birth_day"]), day), "org_name": ""})
	return true
