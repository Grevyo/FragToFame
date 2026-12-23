class_name OwnClub
extends RefCounted
## A club a human manager starts and owns. It begins at the bottom with an empty squad and what its founder
## can raise: the better known they are, the more people back them, and a former player puts in what they
## earned. Nobody can dismiss them. Leaving the club, or being bought out of its debts, ends that.

const NAME_LENGTH: Vector2i = Vector2i(3, 28)
## What backers give somebody nobody has heard of, and the most famous manager there is.
const BACKING: Vector2 = Vector2(18000.0, 500000.0)
## A new club is known a little for who runs it.
const FIRST_REPUTATION: int = 6
const KNOWN_FOR: float = 0.25
const FOR_LIFE: int = 40 * GameDate.DAYS_PER_YEAR
const TAKEN: String = "there is already a club with this name"


## Problems with [param club]: {name, region_id, colour}.
static func validate(club: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var length := str(club.get("name", "")).strip_edges().length()
	if length < NAME_LENGTH.x or length > NAME_LENGTH.y:
		problems.append("the club's name must be %d to %d letters" % [NAME_LENGTH.x, NAME_LENGTH.y])
	if not CareerCatalog.REGIONS.has(str(club.get("region_id", ""))):
		problems.append("choose where the club plays")
	if not Color.html_is_valid(str(club.get("colour", ""))):
		problems.append("choose a colour")
	return problems


static func name_taken(repo: CareerRepository, name: String) -> bool:
	return repo.board.organisation_names().keys().any(func(used: String) -> bool: return used.to_lower() == name.strip_edges().to_lower())


static func backing(reputation: int) -> int:
	return roundi(lerpf(BACKING.x, BACKING.y, pow(clampf(reputation / 100.0, 0.0, 1.0), 2.0)) / 1000.0) * 1000


## What a former player has left from playing.
static func savings(repo: CareerRepository, me: Dictionary) -> int:
	return maxi(repo.player_balance(str(me["player_id"])), 0) if me.get("player_id") != null else 0


## Starts the club with [param staff_id] in charge of it; they leave the job they have. "" or why not.
static func start(repo: CareerRepository, staff_id: String, club: Dictionary) -> String:
	var problems := validate(club)
	if problems.is_empty() and name_taken(repo, str(club["name"])):
		problems.append(TAKEN)
	if problems.is_empty() and not repo.manager.owned_by(staff_id).is_empty():
		problems.append("you already have a club of your own")
	if not problems.is_empty():
		return "; ".join(problems)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var ok := repo.transaction(func() -> bool: return _start(repo, staff_id, club, rng))
	return "" if ok else "The club could not be started: %s" % repo.db.last_error


static func _start(repo: CareerRepository, staff_id: String, club: Dictionary, rng: RandomNumberGenerator) -> bool:
	var day := repo.current_day()
	var me := repo.world.staff_member(staff_id)
	var name := "%s %s" % [me["first_name"], me["last_name"]]
	var org := CareerRecords.OrganisationRecord.new()
	org.id = Ids.seeded("org", rng)
	org.name = str(club["name"]).strip_edges()
	org.short_name = WorldGenerator.short_name(org.name)
	org.region_id = str(club["region_id"])
	org.tier = 4
	org.founded_day = day
	org.colour = str(club["colour"])
	org.active = true
	var saved := savings(repo, me)
	if saved > 0 and not repo.add_player_money(str(me["player_id"]), -saved, day, "expense", "Put into %s" % org.name):
		return false
	return ClubLife.open(repo, org, FIRST_REPUTATION + roundi(int(me["reputation"]) * KNOWN_FOR), backing(int(me["reputation"])) + saved, day, rng) \
		and repo.board.set_owner(org.id, name, "founder", 10, 20) \
		and HumanManager.take_charge(repo, staff_id, org.id, 0, day + FOR_LIFE, rng, false) \
		and repo.manager.set_owned(staff_id, org.id) \
		and repo.add_news(day, WorldSimulation.NEWS_CLUB, WorldSimulation.NOTABLE, "%s starts a new club: %s. They are looking for players." % [name, org.name], "", org.id)


## The founder goes: somebody else takes the club on.
static func hand_over(repo: CareerRepository, staff_id: String, day: int, rng: RandomNumberGenerator) -> bool:
	var org := repo.get_organisation(repo.manager.owned_by(staff_id))
	return org == null or ClubBoard.take_over(repo, org, 0, day, rng)
