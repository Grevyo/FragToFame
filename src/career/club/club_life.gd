class_name ClubLife
extends RefCounted
## Organisations come and go. Every December, when the season is over, a club that has been in debt with
## nobody to help closes its doors, and now and then a small one's owner has simply had enough. Its
## players and staff are free to go, its place in the tiers is taken from below, and new
## organisations start at the bottom: friends with a dream, or an investor with a plan.

const CLOSING_DATE: Vector2i = Vector2i(11, 22)
## Yearly chance that the owner of a small club stops, by tier.
const TIRED_OWNER: Dictionary[int, float] = {3: 0.02, 4: 0.06}
const MOST_A_YEAR: int = 3
## Share of new organisations with real money behind them, and what they start with.
const BACKED_CHANCE: float = 0.25
const BACKED_FUNDS: Vector2i = Vector2i(200000, 600000)
const SMALL_FUNDS: Vector2i = Vector2i(9000, 30000)


static func yearly(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	if day <= 0 or GameDate.month_and_day(day) != CLOSING_DATE:
		return true
	var plans := repo.board.plans()
	var closing: Array[CareerRecords.OrganisationRecord] = []
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		var doomed := int((plans.get(org.id, {}) as Dictionary).get("debt_months", 0)) >= ClubBoard.DOOMED_MONTHS
		if closing.size() < MOST_A_YEAR and (doomed or rng.randf() < TIRED_OWNER.get(org.tier, 0.0)) and repo.board.open_series(org.id) == 0 \
				and not _waits_for_a_match(repo, org.id):
			closing.append(org)
	for leaving: CareerRecords.OrganisationRecord in closing:
		# An earlier closing today may have moved it up.
		var org := repo.get_organisation(leaving.id)
		if not close(repo, org, day) or not fill_gap(repo, org.tier, org.name, day) or found(repo, day, rng).is_empty():
			return false
	return true


## A human's booked match is played before their club goes anywhere.
static func _waits_for_a_match(repo: CareerRepository, org_id: String) -> bool:
	for human: CareerRecords.PlayerRecord in repo.human_players():
		var contract := repo.active_contract(human.id)
		if contract != null and contract.organisation_id == org_id and repo.pending_fixture(human.id) != null:
			return true
	return false


static func close(repo: CareerRepository, org: CareerRecords.OrganisationRecord, day: int) -> bool:
	for member: Dictionary in repo.roster(org.id):
		var player := member["player"] as CareerRecords.PlayerRecord
		if not repo.end_contract((member["contract"] as CareerRecords.ContractRecord).id, "terminated", day):
			return false
		if player.is_human and not repo.add_news(day, WorldSimulation.NEWS_CONTRACT, WorldSimulation.HEADLINE,
				"%s close their doors. You are a free agent." % org.name, player.id, org.id):
			return false
	if repo.manager.club_id() == org.id and not repo.add_news(day, WorldSimulation.NEWS_STAFF, WorldSimulation.HEADLINE,
			"%s close their doors. You are looking for a new job." % org.name, "", org.id):
		return false
	return repo.board.close_club(org.id, day) and repo.add_news(day, WorldSimulation.NEWS_CLUB, WorldSimulation.NOTABLE,
		"%s close their doors after %d years. Their players and staff are free to go." % [org.name, maxi(roundi((day - org.founded_day) / 365.0), 1)], "", org.id)


## The best of each lower tier moves up into the gap.
static func fill_gap(repo: CareerRepository, gap: int, name: String, day: int) -> bool:
	for tier: int in range(gap + 1, 5):
		var org: CareerRecords.OrganisationRecord = null
		for entry: Dictionary in ClubBoard.by_standing(repo):
			if (entry["organisation"] as CareerRecords.OrganisationRecord).tier == tier:
				org = entry["organisation"]
				break
		if org == null:
			return true
		var best := org.id
		if not repo.set_organisation_tier(best, tier - 1, day, "Moved up when %s closed" % name) or not repo.add_news(day, WorldSimulation.NEWS_SEASON,
				WorldSimulation.HEADLINE if repo.organisation_has_human(best) else WorldSimulation.MINOR,
				"%s move up to %s to take the place left by %s." % [org.name, CareerCatalog.tier_name(tier - 1), name], "", best):
			return false
	return true


## A new organisation at the bottom. Returns its id or "".
static func found(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> String:
	var backed := rng.randf() < BACKED_CHANCE
	var used := repo.board.organisation_names()
	var org := CareerRecords.OrganisationRecord.new()
	org.id = Ids.seeded("org", rng)
	for attempt: int in 60:
		org.name = PersonDrafts.pick(rng, NamePools.ORG_STYLES) % ("%s %s" % [PersonDrafts.pick(rng, NamePools.ORG_PLACES), PersonDrafts.pick(rng, NamePools.ORG_NOUNS)])
		if not used.has(org.name):
			break
	org.short_name = WorldGenerator.short_name(org.name)
	org.region_id = PersonDrafts.region(rng)
	org.tier = 4
	org.founded_day = day
	org.colour = Color.from_hsv(rng.randf(), rng.randf_range(0.45, 0.8), rng.randf_range(0.55, 0.9)).to_html(false)
	org.active = true
	var reputation := rng.randi_range(18, 28) if backed else rng.randi_range(6, 14)
	var funds := rng.randi_range(BACKED_FUNDS.x, BACKED_FUNDS.y) if backed else rng.randi_range(SMALL_FUNDS.x, SMALL_FUNDS.y)
	if not repo.insert_organisation(org) or not repo.set_organisation_reputation(org.id, reputation, day) or not repo.set_organisation_form(org.id, 0, day) \
			or not repo.add_organisation_money(org.id, roundi(funds / 1000.0) * 1000, day, "opening", "Opening balance") \
			or not WorldFoundation.ensure(repo, day, rng):
		return ""
	var owner := str(repo.world.club(org.id)["owner_name"])
	if backed:
		owner = "%s %s" % [PersonDrafts.pick(rng, PlacePools.COMPANY_WORDS), PersonDrafts.pick(rng, PlacePools.COMPANY_KINDS)]
		if not repo.board.set_owner(org.id, owner, "investor", rng.randi_range(15, 20), PersonDrafts.quality(rng, 8.0)):
			return ""
	if not _first_five(repo, org, funds, day, rng):
		return ""
	var story := "%s found %s and mean to reach the top." % [owner, org.name] if backed else "A new organisation: %s start at the bottom." % org.name
	return org.id if repo.add_news(day, WorldSimulation.NEWS_CLUB, WorldSimulation.NOTABLE if backed else WorldSimulation.MINOR, story, "", org.id) else ""


static func _first_five(repo: CareerRepository, org: CareerRecords.OrganisationRecord, funds: int, day: int, rng: RandomNumberGenerator) -> bool:
	var pool := repo.free_agent_pool()
	for role: StringName in WorldGenerator.ROSTER_ROLES:
		var pick := WorldMarket.best_candidate(pool, role, org.region_id)
		if pick < 0:
			return true
		var contract := CareerRecords.ContractRecord.new()
		contract.id = Ids.seeded("con", rng)
		contract.player_id = str(pool[pick]["id"])
		contract.organisation_id = org.id
		contract.role = role
		contract.monthly_salary = WorldFinance.affordable_salary(funds, WorldMarket.salary_for(4, int(pool[pick]["rating"])), 4)
		contract.start_day = day
		contract.end_day = day + rng.randi_range(1, 2) * GameDate.DAYS_PER_YEAR
		pool.remove_at(pick)
		if not repo.sign_contract(contract):
			return false
	return true
