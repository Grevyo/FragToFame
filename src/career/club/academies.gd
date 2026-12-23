class_name Academies
extends RefCounted
## Clubs that raise their own: young amateurs from the club's part of the world train with it, learn
## faster the better its academy and coaches are, and are offered a first professional contract when
## they are ready. Those who are not go back to the amateur scene.

const PLACE_COST: int = 120
const JOIN_AGES: Vector2i = Vector2i(13, 17)
const LAST_AGE: int = 19
## Monthly chance that a free place is filled.
const FIND_CHANCE: float = 0.4
const NEAR_BONUS: float = 8.0
## How far below the tier's usual level a home-grown player is still taken on.
const PRO_GAP: int = 20


static func places(youth_level: int) -> int:
	return ceili(youth_level / 4.0)


## What a month in an academy teaches next to a month of playing alone (1 = nothing extra).
static func worth(youth_level: int, development: float) -> float:
	return 1.0 + youth_level / 14.0 + clampf(development, 0.0, 100.0) / 160.0


## How much more every academy player learns: {amateur_id: factor}.
static func worths(repo: CareerRepository) -> Dictionary[String, float]:
	var by_club: Dictionary[String, float] = {}
	var abilities := repo.world.staff_abilities(false)
	var teachers: Dictionary[String, float] = {}
	for person: Dictionary in repo.world.active_staff():
		if person["organisation_id"] != null:
			var org_id := str(person["organisation_id"])
			teachers[org_id] = maxf(teachers.get(org_id, 0.0), float((abilities.get(str(person["id"]), {}) as Dictionary).get(&"development", 0)))
	for club: Dictionary in repo.world.table_rows("club"):
		by_club[str(club["organisation_id"])] = worth(int(club["youth_level"]), teachers.get(str(club["organisation_id"]), 20.0))
	var found: Dictionary[String, float] = {}
	var members := repo.board.academy_places()
	for amateur_id: String in members:
		found[amateur_id] = by_club.get(members[amateur_id], 1.0)
	return found


## Monthly: the ready ones sign, the oldest leave, and free places are filled.
static func monthly(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	var taken := repo.board.academy_places()
	var scene := repo.world.table_rows("amateur").filter(func(row: Dictionary) -> bool:
		var age := GameDate.age(int(row["birth_day"]), day)
		return not taken.has(str(row["id"])) and age >= JOIN_AGES.x and age <= JOIN_AGES.y)
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		var club := repo.world.club(org.id)
		if club.is_empty():
			continue
		var members := repo.board.academy(org.id)
		var left := members.size()
		var human := repo.manager.runs(org.id, HumanManager.TRANSFERS)
		var bench := repo.roster(org.id).size() - CareerFixtures.TEAM_SIZE
		for member: Dictionary in members:
			var age := GameDate.age(int(member["birth_day"]), day)
			if age >= WorldRookies.MIN_AGE and not human and bench < WorldMarket.PROSPECT_BENCH and is_ready(int(member["believed"]), org.tier):
				if not _sign(repo, org, member, day, rng):
					return false
				bench += 1
				left -= 1
			elif age > LAST_AGE:
				if not repo.board.leave_academy(str(member["id"])):
					return false
				left -= 1
		if repo.organisation_balance(org.id) <= 0:
			continue
		for place: int in range(left, places(int(club["youth_level"]))):
			if scene.is_empty() or rng.randf() >= FIND_CHANCE:
				continue
			var pick := _best(scene, org.region_id, int(club["youth_level"]), day, rng)
			if not repo.board.join_academy(str(scene[pick]["id"]), org.id, day):
				return false
			scene.remove_at(pick)
	return true


## A human manager signs an academy player as a substitute. "" or why not.
static func promote(repo: CareerRepository, org_id: String, amateur_id: String) -> String:
	if not repo.manager.runs(org_id, HumanManager.TRANSFERS):
		return "You do not decide this."
	if repo.roster(org_id).size() >= WorldMarket.MAX_SQUAD:
		return "The squad is full."
	var day := repo.current_day()
	for member: Dictionary in repo.board.academy(org_id):
		if str(member["id"]) == amateur_id and GameDate.age(int(member["birth_day"]), day) >= WorldRookies.MIN_AGE:
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			return "" if repo.transaction(func() -> bool: return _sign(repo, repo.get_organisation(org_id), member, day, rng)) else "The contract could not be saved."
	return "Choose a player of your academy who is old enough."


static func is_ready(believed: int, tier: int) -> bool:
	return believed >= int(WorldGenerator.TIER_PROFILE[tier][0]) - PRO_GAP


## The most promising youngster an academy finds; better ones see more clearly, and all look near home.
static func _best(scene: Array, region: String, youth_level: int, day: int, rng: RandomNumberGenerator) -> int:
	var best := 0
	var best_score := -INF
	for i: int in scene.size():
		var row: Dictionary = scene[i]
		var score := float(row["believed"]) - GameDate.age(int(row["birth_day"]), day) * WorldAmateurs.YOUTH_PROMISE \
			+ (NEAR_BONUS if CareerCatalog.nation_region(str(row["nation_id"])) == region else 0.0) + rng.randfn(0.0, 9.0 - 0.35 * youth_level)
		if score > best_score:
			best_score = score
			best = i
	return best


static func _sign(repo: CareerRepository, org: CareerRecords.OrganisationRecord, member: Dictionary, day: int, rng: RandomNumberGenerator) -> bool:
	var player_id := WorldRookies.turn_professional(repo, member, day, rng)
	if player_id.is_empty():
		return false
	var contract := CareerRecords.ContractRecord.new()
	contract.id = Ids.seeded("con", rng)
	contract.player_id = player_id
	contract.organisation_id = org.id
	contract.role = StringName(str(member["role"]))
	contract.is_substitute = true
	contract.monthly_salary = int(WorldGenerator.TIER_PROFILE[org.tier][3])
	contract.start_day = day
	contract.end_day = day + rng.randi_range(2, 3) * GameDate.DAYS_PER_YEAR
	return repo.sign_contract(contract) and CareerPeople.ensure(repo, day, rng) and Memories.remember(repo, player_id, "raised", org.id, day) and repo.add_news(day, WorldSimulation.NEWS_SIGNING,
		WorldSimulation.NOTABLE if org.tier <= 2 else WorldSimulation.MINOR, "%s, %d, signs a first professional contract with %s after coming through their academy." % [
			member["nickname"], GameDate.age(int(member["birth_day"]), day), org.name], player_id, org.id)
