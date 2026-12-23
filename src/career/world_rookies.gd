class_name WorldRookies
extends RefCounted
## Amateurs turning professional each year as unsigned free agents, so the world keeps its size as
## veterans retire. They are the most promising of the amateur scene ([WorldAmateurs]): raw, with the
## ceiling they always had, and little known outside it (low scouting confidence).

const MIN_AGE: int = 16
const ABILITY_SPREAD: float = 6.0
const FOCUS_BONUS: float = 6.0
const CONFIDENCE: int = 22
const REPUTATION: Vector2i = Vector2i(1, 8)


## Turns the [param count] most promising amateurs professional on [param day]. Appends their ids to [param created].
## Returns false if a write failed.
static func generate(repo: CareerRepository, count: int, day: int, rng: RandomNumberGenerator,
		created: Array[String]) -> bool:
	var kept := repo.board.academy_places()
	var turned := 0
	for amateur: Dictionary in repo.world.best_amateurs(count + kept.size(), day - MIN_AGE * GameDate.DAYS_PER_YEAR, WorldAmateurs.YOUTH_PROMISE):
		if turned >= count:
			break
		# Academies keep theirs until they are ready.
		if kept.has(str(amateur["id"])):
			continue
		turned += 1
		var id := turn_professional(repo, amateur, day, rng)
		if id.is_empty():
			return false
		created.append(id)
	return true


## Abilities for a rookie of [param role] around [param level]: {ability: value} plus potential.
static func roll_abilities(rng: RandomNumberGenerator, role: StringName, level: float, ceiling: int) -> Dictionary:
	var truth: Dictionary = {}
	var focus: Array = CareerCatalog.ROLE_FOCUS.get(role, [])
	# The role's strengths come out of the rest, so the overall stays what it was.
	var share := FOCUS_BONUS * focus.size() / CareerCatalog.ABILITIES.size()
	for ability: StringName in CareerCatalog.ABILITIES:
		var value := level - share + rng.randfn(0.0, ABILITY_SPREAD)
		if focus.has(ability):
			value += FOCUS_BONUS
		truth[ability] = clampi(roundi(value), 1, 99)
	truth[CareerCatalog.POTENTIAL] = maxi(ceiling, WorldDevelopment.overall(truth))
	return truth


## Makes an amateur a professional without a team. Returns the new player's id or "".
static func turn_professional(repo: CareerRepository, amateur: Dictionary, day: int, rng: RandomNumberGenerator) -> String:
	var role := StringName(str(amateur["role"]))
	var player := CareerRecords.PlayerRecord.new()
	player.id = Ids.seeded("ply", rng)
	player.first_name = str(amateur["first_name"])
	player.last_name = str(amateur["last_name"])
	player.nickname = str(amateur["nickname"])
	player.nation_id = str(amateur["nation_id"])
	player.birth_day = int(amateur["birth_day"])
	player.preferred_role = role
	player.created_day = day
	if not repo.world.remove_amateur(str(amateur["id"])) or not repo.insert_player(player) \
			or not repo.lobby.rename(str(amateur["id"]), player.id):
		return ""
	var truth := roll_abilities(rng, role, float(amateur["level"]), int(amateur["ceiling"]))
	var seen: Dictionary = truth.duplicate()
	seen.erase(CareerCatalog.POTENTIAL)
	if not repo.set_abilities(player.id, truth) \
			or not repo.set_perceived(player.id, CareerStart.perceive(rng, seen, CONFIDENCE), CONFIDENCE, day) \
			or not repo.set_reputation(player.id, rng.randi_range(REPUTATION.x, REPUTATION.y), day):
		return ""
	var leaning: Array = WorldGenerator.ROLE_TRAITS.get(role, [])
	var all := TraitLibrary.ids()
	for attempt: int in rng.randi_range(1, 3):
		var candidate: StringName = leaning[rng.randi() % leaning.size()] if rng.randf() < 0.45 and not leaning.is_empty() \
			else all[rng.randi() % all.size()]
		repo.add_trait(player.id, candidate, rng.randi_range(1, 2))
	return player.id
