class_name OwnSkill
extends RefCounted
## How good a human professional really is, measured: their drills, scrims and the matches they played themself, over the last months.
## This is what a simulated match goes by. It is not what the world believes about them (the perceived values, which decide who scouts
## and signs them), and it never touches aim, recoil or movement when they play. Computed from what is recorded, never stored.

const DAYS: int = 120
## Evidence half as old as this counts half.
const HALF_LIFE: float = 30.0
## What counts until there is evidence: the world's opinion, as if it were this many fresh sessions.
const BELIEF: float = 4.0
## One fresh drill, one scrim or match. A drill shows one skill on its own; a match shows all of them against people.
const DRILL: float = 1.0
const MATCH: float = 1.5
## However much somebody trains or plays, one kind of evidence never says everything.
const MOST_DRILLS: float = 6.0
const MOST_MATCHES: float = 8.0
## Points a rating of 1 above the average is worth.
const PER_RATING: float = 35.0


## Per ability {level, drills, matches, believed}: the level (1-100) and how much evidence of each kind stands behind it.
static func measured(repo: CareerRepository, player_id: String) -> Dictionary[StringName, Dictionary]:
	var day := repo.current_day()
	var believed := repo.perceived(player_id)
	var drills: Dictionary[StringName, Vector2] = {}  # ability → (weight, weight × score)
	var matches := Vector2.ZERO
	for session: Dictionary in repo.training_since(player_id, day - DAYS):
		var weight := fresh(day - int(session["day"]))
		var drill := StringName(str(session["drill_id"]))
		if drill == TrainingDrills.SCRIM:
			var run := session["metrics"] as Dictionary
			if run.has("level") and float(run.get("rating", 0.0)) > 0.0:
				matches += _match(weight, against(float(run["level"]), float(run["rating"])))
			continue
		var ability := TrainingDrills.ability(drill)
		if ability != &"":
			drills[ability] = drills.get(ability, Vector2.ZERO) + Vector2(DRILL, DRILL * int(session["score"])) * weight
	var peers := _peers(repo, player_id)
	for line: Dictionary in repo.social.map_lines(player_id, maxi(day - DAYS, 0)):
		if int(line["simulated"]) == 0:
			matches += _match(fresh(day - int(line["day"])), against(peers.x if str(line["competition"]) == CareerFixtures.COMPETITION else peers.y, float(line["rating"])))
	matches = _at_most(matches, MOST_MATCHES)
	var found: Dictionary[StringName, Dictionary] = {}
	for ability: StringName in CareerCatalog.ABILITIES:
		var own := _at_most(drills.get(ability, Vector2.ZERO), MOST_DRILLS)
		var opinion := int(believed.get(ability, 50))
		found[ability] = {"level": blend(opinion, own, matches), "drills": own.x, "matches": matches.x, "believed": opinion}
	return found


## Ability → level, as the simulation takes it.
static func levels(repo: CareerRepository, player_id: String) -> Dictionary[StringName, int]:
	var found: Dictionary[StringName, int] = {}
	var all := measured(repo, player_id)
	for ability: StringName in all:
		found[ability] = int(all[ability]["level"])
	return found


static func rating(repo: CareerRepository, player_id: String) -> int:
	var total := 0
	var all := levels(repo, player_id)
	for ability: StringName in all:
		total += all[ability]
	return roundi(float(total) / maxi(all.size(), 1))


## Opinion, drills and matches in one level. Pure.
static func blend(opinion: int, drills: Vector2, matches: Vector2) -> int:
	return clampi(roundi((opinion * BELIEF + drills.y + matches.y) / (BELIEF + drills.x + matches.x)), 1, 100)


## How much something from [param days] ago still says. Pure.
static func fresh(days: int) -> float:
	return pow(0.5, maxf(days, 0.0) / HALF_LIFE)


## The level a rating against people of [param level] speaks of. Pure.
static func against(level: float, map_rating: float) -> float:
	return clampf(level + (map_rating - 1.0) * PER_RATING, 1.0, 99.0)


static func _match(weight: float, level: float) -> Vector2:
	return Vector2(MATCH, MATCH * level) * weight


static func _at_most(evidence: Vector2, most: float) -> Vector2:
	return evidence if evidence.x <= most else evidence * (most / evidence.x)


## How good the people one meets are: in matchmaking (by ELO), and with one's club.
static func _peers(repo: CareerRepository, player_id: String) -> Vector2:
	var contract := repo.active_contract(player_id)
	var tier := repo.get_organisation(contract.organisation_id).tier if contract != null else 4
	return Vector2(AmateurMatches.level_of(CareerDevelopment.current_elo(repo, player_id)), float(WorldGenerator.TIER_PROFILE[tier][0]))
