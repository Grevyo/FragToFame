class_name CareerOffers
extends RefCounted
## The human path to pro. Organisations notice an unsigned human through their visibility
## (reputation, amateur ELO and recent F2F ratings from matches they actually played) and invite
## them to a trial. A trial is a playable match alongside the organisation's own starters; a good
## performance earns a contract offer, and accepting it signs the human into the starting five.
## Every invitation, verdict and offer is a headline, so Continue stops for it.
##
## Organisations judge humans by what the world can see (perceived values, reputation and
## recorded results), never by anything hidden.

## Visibility needed before organisations of each tier take notice (0–100 scale).
const TIER_VISIBILITY: Dictionary[int, float] = {4: 10.0, 3: 25.0, 2: 45.0, 1: 65.0}
## An organisation only considers a human whose perceived level is within this of its tier's norm.
const LEVEL_MARGIN: int = 12
## Nobody invites a stranger: clubs have to see a player this often within this many days first.
const SEEN_ENOUGH: int = 3
const WATCHED_DAYS: int = 30
## Matches after which most of those who look have seen them.
const WELL_WATCHED: float = 6.0
## Daily chance of an invitation from a club that could just about notice the player, and from one that cannot miss them.
const INTEREST: Vector2 = Vector2(0.1, 0.35)
## Visibility above a tier's bar at which nobody there can miss a player.
const UNMISSABLE: float = 20.0
## What is left of the interest after each trial that led to nothing: word gets around.
const TURNED_DOWN: float = 0.6
const MAX_OPEN: int = 2
## Days an invitation or offer stays open, and before the same organisation asks again.
const OPEN_DAYS: int = 7
const COOLDOWN_DAYS: int = 60
## Trial verdict: a F2F rating this high passes; a win needs a little less.
const TRIAL_PASS_RATING: float = 1.0
const TRIAL_PASS_WITH_WIN: float = 0.85
const TRIAL_MAX_ROUNDS: int = 5
const TRIAL_COMPETITION: String = "Trial"
## Clubs hold trials between these times of day, with this much notice.
const TRIAL_HOURS: Vector2i = Vector2i(14 * 60, 21 * 60)
const TRIAL_NOTICE: int = 60
const CONTRACT_YEARS: Vector2i = Vector2i(1, 2)

## Contract talks: one request per offer for this much more, granted when the
## organisation can afford it and whoever talks for the player is good enough ([method OwnAgent.talk_chance]).
const RAISE_SHARE: float = 0.2

const KIND_TRIAL: String = "trial"
const KIND_CONTRACT: String = "contract"
## A season at a smaller club that the player's manager arranged ([OwnManager]).
const KIND_LOAN: String = "loan"


## How visible a human is to organisations: half their reputation, their amateur ELO above 800
## (1 point per 20) and recent form (F2F rating 1.0 = neutral). Clamped to 0–100.
static func visibility(reputation: int, elo: int, recent_ratings: Array[float]) -> float:
	var form := 0.0
	if not recent_ratings.is_empty():
		var total := 0.0
		for rating: float in recent_ratings:
			total += rating
		form = clampf((total / recent_ratings.size() - 1.0) * 20.0, -10.0, 10.0)
	return clampf(reputation * 0.5 + clampf((elo - 800) / 20.0, 0.0, 40.0) + form, 0.0, 100.0)


## The visibility of a human as they are now, without and with an agent who talks about them.
static func own_visibility(repo: CareerRepository, player_id: String) -> float:
	return visibility(repo.reputation(player_id), CareerDevelopment.current_elo(repo, player_id), repo.recent_ratings(player_id))


static func seen_by_clubs(repo: CareerRepository, player_id: String) -> float:
	return minf(own_visibility(repo, player_id) + OwnAgent.reach(repo.market.agent_of(player_id)), 100.0)


## True when an organisation of [param tier] would invite a human with this visibility and
## perceived rating.
static func would_consider(tier: int, visibility_score: float, perceived: int) -> bool:
	var typical: int = WorldGenerator.TIER_PROFILE.get(tier, WorldGenerator.TIER_PROFILE[4])[0]
	return visibility_score >= TIER_VISIBILITY.get(tier, 100.0) and perceived >= typical - LEVEL_MARGIN


## Chance (0..1) that a club of [param tier] invites a player today: how often they were seen, how far they stand out
## for that level, and how many trials led to nothing lately. Pure.
static func invitation_chance(tier: int, visibility_score: float, matches: int, turned_down: int) -> float:
	if matches < SEEN_ENOUGH:
		return 0.0
	var stands_out := clampf((visibility_score - TIER_VISIBILITY.get(tier, 100.0)) / UNMISSABLE, 0.0, 1.0)
	return (1.0 - exp(-matches / WELL_WATCHED)) * lerpf(INTEREST.x, INTEREST.y, stands_out) * pow(TURNED_DOWN, turned_down)


## True when a trial performance earns a contract offer.
static func trial_passed(rating: float, won: bool) -> bool:
	return rating >= TRIAL_PASS_RATING or (won and rating >= TRIAL_PASS_WITH_WIN)


## Daily: lapsed offers expire, interested organisations may invite unsigned humans, and
## contracted humans get renewal decisions and transfer offers ([CareerHumanContracts]).
static func daily(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	for lapsed: Dictionary in repo.lapsed_offers(day):
		if not repo.set_offer_status(str(lapsed["id"]), "expired", day) or not repo.add_news(day, WorldSimulation.NEWS_OFFER,
				WorldSimulation.MINOR, "%s's %s lapsed." % [lapsed["org_name"], _offer_noun(str(lapsed["kind"]))],
				str(lapsed["player_id"]), str(lapsed["organisation_id"]), str(lapsed["player_id"])):
			return false
	for human: CareerRecords.PlayerRecord in repo.human_players():
		if human.status != "active":
			continue
		var contract := repo.active_contract(human.id)
		if contract != null:
			if not CareerHumanContracts.daily(repo, human, contract, day, rng):
				return false
			continue
		var matches := repo.amateur_matches_since(human.id, day - WATCHED_DAYS)
		if matches < SEEN_ENOUGH or repo.offers(human.id, true).size() >= MAX_OPEN:
			continue
		var org := _interested_organisation(repo, human.id, day, rng)
		if org.is_empty():
			continue
		var turned_down := repo.offers(human.id).filter(func(o: Dictionary) -> bool:
			return str(o["status"]) == "failed" and int(o["created_day"]) >= day - COOLDOWN_DAYS).size()
		if rng.randf() >= invitation_chance(int(org["tier"]), seen_by_clubs(repo, human.id), matches, turned_down):
			continue
		var invitation := {"id": Ids.seeded("ofr", rng), "player_id": human.id, "organisation_id": org["id"],
			"kind": KIND_TRIAL, "role": String(human.preferred_role), "monthly_salary": 0, "years": 1,
			"created_day": day, "expires_day": day + OPEN_DAYS}
		if not repo.insert_offer(invitation) or not repo.add_news(day, WorldSimulation.NEWS_OFFER, WorldSimulation.HEADLINE,
				"%s have watched your last matches and invite you to a trial. Accept it from Home within %d days." % [org["name"], OPEN_DAYS],
				human.id, str(org["id"]), human.id):
			return false
	return true


## Accepts an offer. A trial books the trial match (played from Home); a contract signs the human.
## Returns "" or why not.
static func accept(repo: CareerRepository, player_id: String, offer_id: String) -> String:
	var found := repo.offer(offer_id)
	if found.is_empty() or str(found["player_id"]) != player_id or str(found["status"]) != "pending":
		return "This offer is no longer open."
	var kind := str(found["kind"])
	if kind != CareerHumanContracts.KIND_RENEWAL and not FriendDeals.behind(repo, found).is_empty() \
			and repo.roster(str(found["organisation_id"])).size() >= WorldMarket.MAX_SQUAD:
		return "%s have no room in the squad at the moment." % found["org_name"]
	if kind == KIND_LOAN:
		return Loans.accept(repo, player_id, found)
	if kind == CareerHumanContracts.KIND_TRANSFER or kind == CareerHumanContracts.KIND_RENEWAL:
		return CareerHumanContracts.accept(repo, player_id, found)
	if repo.active_contract(player_id) != null:
		return "You are already under contract."
	if kind == KIND_TRIAL:
		return _book_trial(repo, player_id, found)
	return sign_human(repo, player_id, found)


## Contract talks: asks once for [constant RAISE_SHARE] more. Returns {ok, message}; ok is true
## when the organisation improved its offer. The offer stays open either way.
static func negotiate(repo: CareerRepository, player_id: String, offer_id: String,
		rng: RandomNumberGenerator = null) -> Dictionary:
	var found := repo.offer(offer_id)
	if found.is_empty() or str(found["player_id"]) != player_id or str(found["status"]) != "pending" \
			or [KIND_TRIAL, KIND_LOAN].has(str(found["kind"])):
		return {"ok": false, "message": "There is no open contract offer to discuss."}
	if int(found["negotiated"]) == 1:
		return {"ok": false, "message": "%s have already given their final offer." % found["org_name"]}
	var dice := rng
	if dice == null:
		dice = RandomNumberGenerator.new()
		dice.randomize()
	var current := int(found["monthly_salary"])
	var asked := maxi(current + 50, roundi(current * (1.0 + RAISE_SHARE) / 50.0) * 50)
	if not FriendDeals.behind(repo, found).is_empty():
		return FriendDeals.ask_salary(repo, found, asked)
	var org_id := str(found["organisation_id"])
	var granted := dice.randf() < OwnAgent.talk_chance(repo, player_id, org_id) and WorldFinance.can_afford(repo.organisation_balance(org_id), 0, asked)
	var salary := asked if granted else current
	if not repo.set_offer_salary(offer_id, salary):
		return {"ok": false, "message": "Could not record the talks."}
	if granted:
		return {"ok": true, "message": "%s agree to %s a month. This is their final offer." % [found["org_name"],
			CareerCatalog.format_money(salary)]}
	return {"ok": false, "message": "%s will not go higher than %s a month." % [found["org_name"], CareerCatalog.format_money(current)]}


## Asks for a starting place instead of more money, once per offer. A manager promises it to someone they would play
## anyway; the persuasive also promise it to those they only hope for. Returns {ok, message}.
static func ask_promise(repo: CareerRepository, player_id: String, offer_id: String, rng: RandomNumberGenerator = null) -> Dictionary:
	var found := repo.offer(offer_id)
	if found.is_empty() or str(found["player_id"]) != player_id or str(found["status"]) != "pending" or [KIND_TRIAL, KIND_LOAN].has(str(found["kind"])):
		return {"ok": false, "message": "There is no open contract offer to discuss."}
	if int(found["negotiated"]) == 1:
		return {"ok": false, "message": "%s have already given their final offer." % found["org_name"]}
	var org_id := str(found["organisation_id"])
	var leader: Dictionary = ManagerDecisions.leaders(repo).get(org_id, {})
	if leader.is_empty() or bool(leader["is_human"]):
		return {"ok": false, "message": "Nobody there can promise you that now." if leader.is_empty() else "Talk to their manager yourself."}
	var dice := rng
	if dice == null:
		dice = RandomNumberGenerator.new()
		dice.randomize()
	var day := repo.current_day()
	var form := repo.form_since(player_id, day - ManagerDecisions.FORM_DAYS)
	var worth := ManagerDecisions.view(float(repo.perceived_rating(player_id)), repo.get_player(player_id).age(day), form, leader)
	var lowest := INF
	for member: Dictionary in repo.roster(org_id):
		var player := member["player"] as CareerRecords.PlayerRecord
		if player.id != player_id and not (member["contract"] as CareerRecords.ContractRecord).is_substitute:
			lowest = minf(lowest, float(member["rating"]) + ManagerDecisions.taste(player.age(day), leader))
	var agrees := worth >= lowest or dice.randf() < int(leader.get(&"motivation", 40)) / 250.0
	if not repo.set_offer_promise(offer_id, SquadPromises.STARTING if agrees else ""):
		return {"ok": false, "message": "Could not record the talks."}
	return {"ok": agrees, "message": "%s promises you a starting place." % leader["name"] if agrees else "%s will not promise you a place. The offer stands." % leader["name"]}


static func decline(repo: CareerRepository, player_id: String, offer_id: String) -> String:
	var found := repo.offer(offer_id)
	if found.is_empty() or str(found["player_id"]) != player_id or str(found["status"]) != "pending":
		return "This offer is no longer open."
	var day := repo.current_day()
	var ok := repo.transaction(func() -> bool:
		return repo.set_offer_status(offer_id, "declined", day) and FriendDeals.tell_manager(repo, found,
			"%s turns down your offer. You can make another." % repo.get_player(player_id).nickname) and repo.add_news(day, WorldSimulation.NEWS_OFFER,
			WorldSimulation.MINOR, "You turned down %s's %s." % [found["org_name"], _offer_noun(str(found["kind"]))],
			player_id, str(found["organisation_id"]), player_id))
	return "" if ok else "Could not decline the offer."


## Called once when the trial match result is saved (inside its transaction). Passing earns a
## contract offer; failing closes the door for a while.
static func apply_trial_result(repo: CareerRepository, trial: Dictionary, result: MatchResult, counts: Dictionary,
		simulated_rating: float = -1.0) -> bool:
	var player_id := str(trial["player_id"])
	var day := repo.current_day()
	var won := result.home_score > result.away_score
	var rating := MatchStatistics.rating(counts) if not counts.is_empty() else (simulated_rating if simulated_rating >= 0.0 else (1.0 if won else 0.7))
	var org_id := str(trial["organisation_id"])
	if not trial_passed(rating, won):
		return repo.set_offer_status(str(trial["id"]), "failed", day) and repo.add_news(day, WorldSimulation.NEWS_OFFER,
			WorldSimulation.HEADLINE, "%s decided not to offer you a contract after your trial (rating %.2f)." % [
				trial["org_name"], rating], player_id, org_id, player_id)
	var tier := int(trial["tier"])
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var years := rng.randi_range(CONTRACT_YEARS.x, CONTRACT_YEARS.y)
	var contract := {"id": Ids.generate("ofr"), "player_id": player_id, "organisation_id": org_id,
		"kind": KIND_CONTRACT, "role": str(trial["role"]),
		"monthly_salary": WorldFinance.affordable_salary(repo.organisation_balance(org_id),
			OwnAgent.salary(repo, player_id, org_id, WorldMarket.salary_for(tier, repo.perceived_rating(player_id))), tier), "years": years,
		"created_day": day, "expires_day": day + OPEN_DAYS}
	return repo.set_offer_status(str(trial["id"]), "passed", day) and repo.insert_offer(contract) \
		and repo.add_news(day, WorldSimulation.NEWS_OFFER, WorldSimulation.HEADLINE,
			"%s offer you a %d-year contract after your trial (rating %.2f)." % [trial["org_name"], years, rating],
			player_id, org_id, player_id)


static func _interested_organisation(repo: CareerRepository, player_id: String, day: int,
		rng: RandomNumberGenerator) -> Dictionary:
	var seen := seen_by_clubs(repo, player_id)
	var perceived := repo.perceived_rating(player_id)
	var suitors := repo.recent_suitors(player_id, day - COOLDOWN_DAYS)
	var best_tier := 99
	var candidates: Array[Dictionary] = []
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if suitors.has(org.id) or org.tier > best_tier or not would_consider(org.tier, seen, perceived):
			continue
		if not repo.manager.manager_of(org.id).is_empty() or repo.lineup(org.id).size() < CareerFixtures.TEAM_SIZE - 1:
			continue
		if org.tier < best_tier:
			best_tier = org.tier
			candidates.clear()
		candidates.append({"id": org.id, "name": org.name, "tier": org.tier})
	return candidates[rng.randi() % candidates.size()] if not candidates.is_empty() else {}


## When a club can have somebody for a trial who says yes at [param now]: later that day, or the next afternoon.
static func trial_time(now: Vector2i) -> Vector2i:
	var minute := maxi(ceili((now.y + TRIAL_NOTICE) / 30.0) * 30, TRIAL_HOURS.x)
	return Vector2i(now.x, minute) if minute <= TRIAL_HOURS.y else Vector2i(now.x + 1, TRIAL_HOURS.x)


static func _book_trial(repo: CareerRepository, player_id: String, found: Dictionary) -> String:
	if repo.pending_fixture(player_id) != null:
		return "Play your scheduled match before booking a trial."
	var setup := _trial_setup(repo, player_id, found)
	if setup == null:
		return "%s cannot field a trial match right now." % found["org_name"]
	var fixture := CareerFixture.new()
	fixture.player_id = player_id
	var at := trial_time(repo.now())
	fixture.scheduled_day = at.x
	fixture.kick_off = at.y
	fixture.setup = setup
	var ok := repo.transaction(func() -> bool:
		return repo.insert_fixture(fixture) and repo.set_offer_status(str(found["id"]), "accepted",
			repo.current_day(), setup.fixture_id))
	return "" if ok else "Could not book the trial."


## The trial: the human plus the organisation's four best AI starters against a side of the
## same tier (or the nearest one) that fields five AI starters.
static func _trial_setup(repo: CareerRepository, player_id: String, found: Dictionary) -> MatchSetup:
	var human := repo.get_player(player_id)
	var org_id := str(found["organisation_id"])
	var tier := int(found["tier"])
	var teammates: Array[Dictionary] = []
	for member: Dictionary in repo.lineup(org_id):
		if not bool(member["is_human"]) and teammates.size() < CareerFixtures.TEAM_SIZE - 1:
			teammates.append(member)
	var opponents: Array[Dictionary] = []
	var best_gap := 99
	var dice := RandomNumberGenerator.new()
	dice.randomize()
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if org.id == org_id or absi(org.tier - tier) > best_gap:
			continue
		var lineup := repo.lineup(org.id)
		if lineup.size() == CareerFixtures.TEAM_SIZE and lineup.all(func(p: Dictionary) -> bool: return not bool(p["is_human"])):
			if absi(org.tier - tier) < best_gap:
				best_gap = absi(org.tier - tier)
				opponents.clear()
			opponents.append({"org": org, "lineup": lineup})
	if human == null or opponents.is_empty() or teammates.is_empty():
		return null
	var found_opponent := opponents[dice.randi() % opponents.size()]
	var opponent := found_opponent["org"] as CareerRecords.OrganisationRecord
	var maps := repo.map_pool()
	var setup := MatchSetup.new()
	setup.fixture_id = Ids.generate("fix")
	setup.competition = "%s · %s" % [TRIAL_COMPETITION, found["org_name"]]
	setup.home_team_id = org_id
	setup.home_team_name = str(found["org_name"])
	setup.away_team_id = opponent.id
	setup.away_team_name = opponent.name
	setup.max_rounds = TRIAL_MAX_ROUNDS
	setup.map_id = maps[dice.randi() % maps.size()]
	setup.home_lineup.append(repo.match_player(human.id, human.nickname, human.preferred_role, true))
	setup.home_lineup.append_array(teammates)
	setup.away_lineup.assign(found_opponent["lineup"] as Array)
	CareerMatches.dress(repo, setup)
	return setup


## Signs the human as a starter. The organisation's weakest starter becomes a substitute when the five is
## full; where another human picks the team, the newcomer starts on the bench instead. Every other open offer is withdrawn.
static func sign_human(repo: CareerRepository, player_id: String, found: Dictionary) -> String:
	var day := repo.current_day()
	var org_id := str(found["organisation_id"])
	var ok := repo.transaction(func() -> bool:
		var starters: Array[Dictionary] = []
		for entry: Dictionary in repo.roster(org_id):
			if not (entry["contract"] as CareerRecords.ContractRecord).is_substitute:
				starters.append(entry)
		var full := starters.size() >= CareerFixtures.TEAM_SIZE
		var picked := repo.manager.runs(org_id, HumanManager.LINEUP)
		if full and not picked:
			var weakest := starters[starters.size() - 1]["contract"] as CareerRecords.ContractRecord
			if not repo.set_contract_substitute(weakest.id, true):
				return false
		var contract := CareerRecords.ContractRecord.new()
		contract.id = Ids.generate("con")
		contract.player_id = player_id
		contract.organisation_id = org_id
		contract.role = StringName(str(found["role"]))
		contract.monthly_salary = int(found["monthly_salary"])
		contract.is_substitute = full and picked
		contract.start_day = day
		contract.end_day = day + int(found["years"]) * GameDate.DAYS_PER_YEAR
		if not repo.sign_contract(contract) or not repo.set_offer_status(str(found["id"]), "accepted", day):
			return false
		if not keep_promise(repo, player_id, found, day) or not Buyouts.put(repo, player_id, int(found["buyout"])):
			return false
		for other: Dictionary in repo.offers(player_id, true):
			if str(other["id"]) != str(found["id"]) and str(other["status"]) == "pending" \
					and not repo.set_offer_status(str(other["id"]), "withdrawn", day):
				return false
		return repo.add_news(day, WorldSimulation.NEWS_SIGNING, WorldSimulation.HEADLINE,
			"You sign for %s until %s. %s" % [found["org_name"], GameDate.format(contract.end_day),
				"Your manager picks the team." if picked else "Their league series are now yours to play."], player_id, org_id, player_id) and FriendDeals.close(repo, found) and tell_friends(repo, player_id, "%s sign %s." % [
					found["org_name"], repo.human_name(player_id)], org_id))
	return "" if ok else "Could not sign the contract: %s" % repo.db.last_error


## What was promised in the talks counts from the signature.
static func keep_promise(repo: CareerRepository, player_id: String, found: Dictionary, day: int) -> bool:
	return str(found["promise"]).is_empty() or SquadPromises.make(repo, player_id, str(found["organisation_id"]), str(found["promise"]), day)


## What the others in a shared career hear of a human's move.
static func tell_friends(repo: CareerRepository, player_id: String, headline: String, org_id: String) -> bool:
	return repo.manager.friends().is_empty() or repo.add_news(repo.current_day(), WorldSimulation.NEWS_SIGNING,
		WorldSimulation.NOTABLE, headline, player_id, org_id)


static func _offer_noun(kind: String) -> String:
	return {KIND_TRIAL: "trial invitation", KIND_LOAN: "loan", CareerHumanContracts.KIND_TRANSFER: "transfer offer",
		CareerHumanContracts.KIND_RENEWAL: "renewal offer"}.get(kind, "contract offer")
