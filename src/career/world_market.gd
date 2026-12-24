class_name WorldMarket
extends RefCounted
## The AI side of the player market, run every day: contracts that reach their end are renewed
## or let go, and organisations short of five starters promote a substitute or sign the best
## fitting free agent. Once a week all year round organisations may also upgrade their weakest
## starter, buying a better player from another organisation or signing a better free agent and
## benching (or releasing) the starter. Most moves happen in the January and July windows; an
## organisation in poor form acts more readily at any time. Organisations judge players by perceived values (what the world believes),
## and by what they have found out about players ([ClubKnowledge]). Who they go for is the
## manager's choice ([method ManagerDecisions.view]). The human's own contract simply expires; offers to humans are the
## human path to pro, built separately. A human manager buys, sells and renews for themselves
## ([ManagerDeals]); bids for their players are put to them.

## Daily chance that an organisation short of starters completes a signing (signings take days).
const SIGNING_CHANCE: float = 0.35
## Whether a club wants to keep someone ([method worth_keeping]): points for a starter and a substitute, for each
## point above what is usual at that level, for each year past the age when it counts, and how points turn into
## certainty.
const KEEP_STARTER: float = 5.0
const KEEP_SUBSTITUTE: float = -1.0
const KEEP_PER_POINT: float = 0.5
const KEEP_AGE: int = 29
const KEEP_PER_YEAR: float = 1.3
const KEEP_SPREAD: float = 2.5
## Candidate scoring: perceived rating plus these bonuses.
const ROLE_FIT_BONUS: float = 4.0
const SAME_REGION_BONUS: float = 3.0
## Contract lengths (years) for new signings and renewals.
const MIN_YEARS: int = 1
const MAX_YEARS: int = 3
## The market runs every 7th day of the year. The windows (months, 0 = January) are its busiest
## time, but it never closes.
const WINDOW_MONTHS: Array[int] = [0, 6]
const WINDOW_DAY_STEP: int = 7
## Weekly chance an organisation tries to upgrade: in a window, outside one, and the extra for an
## organisation whose form is this poor (struggling teams shake things up mid-season).
const BUY_CHANCE: float = 0.3
const OFF_WINDOW_CHANCE: float = 0.015
const STRUGGLING_FORM: int = -30
const STRUGGLING_BONUS: float = 0.1
const STRUGGLING_OFF_WINDOW_BONUS: float = 0.06
## How much better (perceived) a signing must be than the starter it replaces.
const UPGRADE_MARGIN: int = 4
## Players are not moved again this soon after signing, nor past this age.
const SETTLE_DAYS: int = 120
const MAX_TRANSFER_AGE: int = 31
## Selling: base willingness, raised when the contract is nearly over, lowered for a key player.
const SELL_BASE: float = 0.55
const SELL_EXPIRING: float = 0.3
const EXPIRING_DAYS: int = 180
const SELL_BEST_PLAYER: float = 0.3
## A buyer with more than this many players releases the displaced starter instead of benching.
const MAX_SQUAD: int = 7
## A club that told a player they may leave does not stand in the way, and everyone has heard.
const LET_GO_BONUS: float = 0.35
const AVAILABLE_POINTS: int = 2
## Rating points a manager adds at most for a player they have worked with and who thinks well of them.
const KNOWN_POINTS: float = 3.0
## Days before a match when a club signs a stand-in for a human manager who is short of players.
const EMERGENCY_DAYS: int = 2
## How far a club's wage budget moves an offer.
const OFFER_SWING: Vector2 = Vector2(0.75, 1.6)
## What each rating point above what a tier's usual pay reaches to adds: the very best cost more than any table says.
const STAR_PAY: float = 1.055
## At the same level a player also listens to a club that is no bigger, if it pays this much more than they get.
const TEMPTING_RAISE: float = 1.25
## Money trouble: organisations in debt renew less and sell more readily.
const DEBT_RENEWAL_PENALTY: float = 0.2
const DEBT_SELL_BONUS: float = 0.3


## Prospects: organisations with room bring young free agents onto the bench to train and wait for
## a place. Weekly chance in a window and outside it, the oldest that still counts as one, the most
## substitutes a squad carries for it, how far below the tier's typical level is still worth a try,
## and what each year of youth is worth in rating points when choosing.
const PROSPECT_CHANCE: float = 0.2
const PROSPECT_CHANCE_OFF_WINDOW: float = 0.06
const PROSPECT_AGE: int = 21
const PROSPECT_BENCH: int = 2
const PROSPECT_GAP: int = 14
const PROSPECT_YOUTH: float = 1.5
## How much better (perceived) a substitute must be to take a starter's place; nothing for a prospect.
const TAKEOVER_MARGIN: int = 2


## How much a club wants to keep a player it rates [param worth]: {chance, why (not)}. [param loyalty]: its manager's.
static func worth_keeping(age: int, worth: float, tier: int, is_substitute: bool, loyalty: int = 10) -> Dictionary:
	var typical := float((WorldGenerator.TIER_PROFILE.get(tier, WorldGenerator.TIER_PROFILE[4]) as Array)[0])
	var level := (worth - typical) * KEEP_PER_POINT
	var years := -maxf(age - KEEP_AGE, 0.0) * KEEP_PER_YEAR
	# Someone young on the bench is there for later.
	var place := KEEP_SUBSTITUTE + maxf(PROSPECT_AGE + 1 - age, 0.0) if is_substitute else KEEP_STARTER
	var why := "there was no place for them" if is_substitute else "they want to try someone else"
	if years < minf(level, -1.0):
		why = "they are looking for someone younger"
	elif level < -2.0:
		why = "they want someone better"
	return {"chance": 1.0 / (1.0 + exp(-(level + years + place + (loyalty - 10) * 0.25) / KEEP_SPREAD)), "why": why}


## Rating points a newcomer must be better by, on top of the usual, before a manager breaks up a five: nobody
## changes a winning team, and loyal managers stand by their players.
static func stands_by(manager: Dictionary, form: int) -> float:
	return maxf(int(manager.get(&"loyalty", 10)) - 10, 0.0) * 0.25 + maxf(form, 0.0) / 15.0


## Monthly salary an organisation of [param tier] offers a player rated [param rating].
static func salary_for(tier: int, rating: int) -> int:
	var profile: Array = WorldGenerator.TIER_PROFILE.get(tier, WorldGenerator.TIER_PROFILE[4])
	var t := clampf((rating - (int(profile[0]) - 10)) / 20.0, 0.0, 1.0)
	var above := maxi(rating - (int(profile[0]) + 10), 0)
	return roundi(lerpf(float(profile[3]), float(profile[4]), t) * pow(STAR_PAY, above) / 50.0) * 50


## The role an organisation needs most: the first standard roster role nobody covers.
static func needed_role(covered: Array[StringName]) -> StringName:
	for role: StringName in WorldGenerator.ROSTER_ROLES:
		if not covered.has(role):
			return role
	return &"rifler"


## Index of the best free agent for an organisation, or -1 when the pool is empty.
static func best_candidate(pool: Array[Dictionary], role: StringName, region: String) -> int:
	var best := -1
	var best_score := -INF
	for i: int in pool.size():
		var candidate := pool[i]
		var score := float(candidate["rating"])
		if StringName(str(candidate["preferred_role"])) == role:
			score += ROLE_FIT_BONUS
		if str(candidate["region_id"]) == region:
			score += SAME_REGION_BONUS
		if score > best_score:
			best_score = score
			best = i
	return best


## Renews or releases every contract ending on [param day].
static func process_contracts(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	var ending := repo.contracts_ending(day)
	if ending.is_empty():
		return true
	var in_charge := ManagerDecisions.leaders(repo)
	var clubs := _Judges.read(repo, day)
	for found: Dictionary in ending:
		var contract_id := str(found["id"])
		var player_id := str(found["player_id"])
		var org_id := str(found["organisation_id"])
		var org_name := str(found["org_name"])
		var nickname := str(found["nickname"])
		var tier := int(found["tier"])
		if int(found["is_human"]) == 1:
			if not repo.end_contract(contract_id, "expired", day) or not repo.add_news(day, WorldSimulation.NEWS_CONTRACT,
					WorldSimulation.HEADLINE, "Your contract with %s has expired. You are a free agent." % org_name,
					player_id, org_id):
				return false
			continue
		if repo.manager.runs(org_id, HumanManager.CONTRACTS):
			if not repo.end_contract(contract_id, "expired", day) or not repo.add_news(day, WorldSimulation.NEWS_RELEASE, WorldSimulation.HEADLINE,
					"%s's contract with %s has run out. They are a free agent." % [nickname, org_name], player_id, org_id):
				return false
			continue
		var rating := repo.perceived_rating(player_id)
		var age := GameDate.age(int(found["birth_day"]), day)
		var substitute := int(found["is_substitute"]) == 1
		if not repo.end_contract(contract_id, "expired", day):
			return false
		var person := repo.person(player_id)
		var leader: Dictionary = in_charge.get(org_id, {})
		var wanted := worth_keeping(age, clubs.own_view(player_id, rating, age, leader), tier, substitute, int(leader.get(&"loyalty", 10)))
		var chance := float(wanted["chance"]) + CareerChoice.staying(repo, player_id, person, org_id, day)
		if repo.organisation_balance(org_id) < 0:
			chance -= DEBT_RENEWAL_PENALTY
		# A manager may win back someone unhappy with a promise.
		var persuaded: bool = int(person.get("wants_move", 0)) == 1 and SquadPromises.persuades(person, leader, rng)
		if persuaded:
			chance -= CareerPeople.renewal_modifier(person)
		if rng.randf() < chance:
			var years := rng.randi_range(MIN_YEARS, MAX_YEARS)
			if not _sign(repo, rng, player_id, org_id, StringName(str(found["role"])), substitute, tier, rating, day, years):
				return false
			if persuaded and not SquadPromises.make(repo, player_id, org_id, SquadPromises.STARTING, day):
				return false
			if tier <= 2 and not repo.add_news(day, WorldSimulation.NEWS_CONTRACT, WorldSimulation.MINOR,
					"%s extends with %s until %s." % [nickname, org_name, GameDate.format_year(day + years * GameDate.DAYS_PER_YEAR)],
					player_id, org_id):
				return false
		elif not repo.add_news(day, WorldSimulation.NEWS_RELEASE, WorldSimulation.NOTABLE if tier <= 2 else WorldSimulation.MINOR,
				_parting(nickname, org_name, person, str(wanted["why"]) if repo.organisation_balance(org_id) >= 0 else "they have to save money"),
				player_id, org_id):
			return false
		elif not person.is_empty() and (not repo.set_person_mood(player_id, int(person["happiness"]), false, "a fresh start", day)
				or (int(person["wants_move"]) == 0 and not Memories.remember(repo, player_id, "let_go", org_id, day))):
			return false
	return true


## Why someone is a free agent now: they wanted to go, or the club did not want to go on.
static func _parting(nickname: String, club: String, person: Dictionary, why_not: String) -> String:
	if int(person.get("wants_move", 0)) == 1:
		var looking := str(CareerChoice.LOOKING_FOR.get(str(person["mood_reason"]), "for a fresh start"))
		return "%s turns down a new deal and leaves %s as a free agent, %s." % [nickname, club, looking]
	return "%s do not offer %s a new deal: %s. They become a free agent." % [club, nickname, why_not]


## Organisations short of starters promote a substitute or sign a free agent.
static func fill_rosters(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	var pool := repo.free_agent_pool()
	for org: Dictionary in repo.organisations_short_of_starters():
		var org_id := str(org["id"])
		var human := repo.manager.runs(org_id, HumanManager.TRANSFERS)
		var urgent: bool = human and int(repo.manager.next_series(org_id, day).get("scheduled_day", day + 99)) <= day + EMERGENCY_DAYS
		if not urgent and rng.randf() >= SIGNING_CHANCE:
			continue
		var tier := int(org["tier"])
		var covered: Array[StringName] = []
		var substitute: Dictionary = {}
		for entry: Dictionary in repo.roster(org_id):
			var contract := entry["contract"] as CareerRecords.ContractRecord
			if contract.is_substitute:
				if substitute.is_empty():
					substitute = entry
			else:
				covered.append(contract.role)
		if not substitute.is_empty():
			var promoted := substitute["contract"] as CareerRecords.ContractRecord
			var promoted_player := substitute["player"] as CareerRecords.PlayerRecord
			if not repo.set_contract_substitute(promoted.id, false) or not Memories.remember(repo, promoted_player.id, "chance", org_id, day) \
					or not repo.add_news(day, WorldSimulation.NEWS_SIGNING,
					WorldSimulation.MINOR, "%s promotes %s into the starting five." % [org["name"], promoted_player.nickname],
					promoted_player.id, org_id):
				return false
			continue
		# Someone must play: for a human manager the club only steps in when there are not even five to pick from.
		if human and not urgent:
			continue
		var pick := best_candidate(pool, needed_role(covered), str(org["region_id"]))
		if pick < 0:
			continue
		var candidate := pool[pick]
		# Someone who says no is asked no more today; the club tries the next one tomorrow.
		if not urgent and not CareerChoice.takes(repo, str(candidate["id"]), repo.get_organisation(org_id), day, rng):
			continue
		pool.remove_at(pick)
		var role := needed_role(covered)
		var rating := int(candidate["rating"])
		if not _sign(repo, rng, str(candidate["id"]), org_id, role, false, tier, rating, day,
				rng.randi_range(MIN_YEARS, MAX_YEARS - 1)):
			return false
		if not repo.add_news(day, WorldSimulation.NEWS_SIGNING, WorldSimulation.NOTABLE if tier <= 2 else WorldSimulation.MINOR,
				"%s signs %s as their %s." % [org["name"], candidate["nickname"], CareerCatalog.ROLE_NAMES.get(role, String(role)).to_lower()],
				str(candidate["id"]), org_id):
			return false
	return true


## The day the latest of the AI starters in [param roster] joined.
static func _newest(roster: Array[Dictionary], joined: Dictionary[String, int]) -> int:
	var newest := -100000
	for member: Dictionary in roster:
		var player := member["player"] as CareerRecords.PlayerRecord
		if not player.is_human and not (member["contract"] as CareerRecords.ContractRecord).is_substitute:
			newest = maxi(newest, joined.get(player.id, newest))
	return newest


## "wants…" and "is…" said of "they".
static func they(reason: String) -> String:
	for pair: Array in [["wants ", "want "], ["does ", "do "], ["is ", "are "], ["has ", "have "], ["feels ", "feel "], ["sees ", "see "]]:
		if reason.begins_with(str(pair[0])):
			return str(pair[1]) + reason.substr(str(pair[0]).length())
	return reason


## True on the weekly market days (all year).
static func is_market_day(day: int) -> bool:
	return day > 0 and GameDate.day_of_year(day) % WINDOW_DAY_STEP == 0


## True on market days inside the January and July windows.
static func in_window(day: int) -> bool:
	return is_market_day(day) and WINDOW_MONTHS.has(GameDate.month_and_day(day).x)


## Weekly chance an organisation tries to strengthen its five.
static func buy_chance(window: bool, form: int) -> float:
	var chance := BUY_CHANCE if window else OFF_WINDOW_CHANCE
	if form <= STRUGGLING_FORM:
		chance += STRUGGLING_BONUS if window else STRUGGLING_OFF_WINDOW_BONUS
	return clampf(chance, 0.0, 0.9)


## A player wants the move when it is a step up: a better tier, or the same tier with more
## reputation.
static func wants_move(from_tier: int, from_reputation: int, to_tier: int, to_reputation: int) -> bool:
	return to_tier < from_tier or (to_tier == from_tier and to_reputation > from_reputation)


## Chance the current organisation lets the player go.
static func sell_chance(days_left: int, is_best: bool) -> float:
	var chance := SELL_BASE
	if days_left <= EXPIRING_DAYS:
		chance += SELL_EXPIRING
	if is_best:
		chance -= SELL_BEST_PLAYER
	return clampf(chance, 0.05, 0.95)


## Index of the best upgrade in [param pool] for a buyer replacing a starter rated
## [param weakest] in [param role], or -1. Candidates must clear [constant UPGRADE_MARGIN] and
## want the move. With [param affordable] the club goes down its list until somebody passes.
static func upgrade_target(pool: Array[Dictionary], buyer_id: String, buyer_tier: int, buyer_reputation: int,
		weakest: int, role: StringName, region: String, affordable: Callable = Callable()) -> int:
	var list: Array[Vector2] = []
	for i: int in pool.size():
		var candidate := pool[i]
		var rating := int(candidate["rating"])
		if str(candidate["organisation_id"]) == buyer_id or rating < weakest + UPGRADE_MARGIN:
			continue
		# Someone who has been told they may go also listens to clubs that are no step up.
		var step_up := wants_move(int(candidate["tier"]), int(candidate["org_reputation"]), buyer_tier, buyer_reputation)
		var better_paid := buyer_tier == int(candidate["tier"]) and float(candidate.get("raise", 0.0)) >= TEMPTING_RAISE
		if not step_up and not better_paid and not (bool(candidate.get("available", false)) and buyer_tier <= int(candidate["tier"]) + 1):
			continue
		var score := float(rating)
		if StringName(str(candidate["preferred_role"])) == role:
			score += ROLE_FIT_BONUS
		if str(candidate["region_id"]) == region:
			score += SAME_REGION_BONUS
		list.append(Vector2(score, -i))
	list.sort()
	list.reverse()
	for wanted: Vector2 in list:
		var index := roundi(-wanted.y)
		if not affordable.is_valid() or bool(affordable.call(pool[index])):
			return index
	return -1


## Weekly market (all year, busiest in the windows): organisations, best tier first, try to
## replace their weakest AI starter. First choice is a better player from another organisation
## for a fee they can afford ([WorldFinance]); otherwise a better free agent.
static func transfers(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	if not is_market_day(day):
		return true
	var plans := repo.board.plans()
	var bills := repo.wage_bills()
	var window := in_window(day)
	var pool: Array[Dictionary] = []
	for found: Dictionary in repo.transfer_pool(day - SETTLE_DAYS):
		if GameDate.age(int(found["birth_day"]), day) <= MAX_TRANSFER_AGE:
			pool.append(found)
	var best_by_org: Dictionary[String, String] = {}
	for found: Dictionary in pool:
		var org_id := str(found["organisation_id"])
		if not best_by_org.has(org_id):
			best_by_org[org_id] = str(found["player_id"])  # pool is sorted best first
	var free_agents := repo.free_agent_pool()
	var in_charge := ManagerDecisions.leaders(repo)
	var clubs := _Judges.read(repo, day)
	var joined := repo.life.joined_days()
	var clauses := repo.market.buyouts()
	for entry: Dictionary in repo.organisations():
		var buyer := entry["organisation"] as CareerRecords.OrganisationRecord
		if repo.manager.runs(buyer.id, HumanManager.TRANSFERS):
			continue
		var manager: Dictionary = in_charge.get(buyer.id, {})
		if rng.randf() >= buy_chance(window, repo.organisation_form(buyer.id)) * ManagerDecisions.eagerness(manager, clubs.clubs.get(buyer.id, {})):
			continue
		var roster := repo.roster(buyer.id)
		# A human manager picks the team: signings join the bench, if there is room.
		var picks := repo.manager.runs(buyer.id, HumanManager.LINEUP)
		if (picks and roster.size() >= MAX_SQUAD) or ManagerDecisions.gives_time(manager, _newest(roster, joined), repo.organisation_form(buyer.id), day):
			continue
		var weakest: Dictionary = {}
		var lowest := INF
		for member: Dictionary in roster:
			var player := member["player"] as CareerRecords.PlayerRecord
			if (member["contract"] as CareerRecords.ContractRecord).is_substitute or player.is_human:
				continue
			var worth := clubs.own_view(player.id, int(member["rating"]), player.age(day), manager)
			if worth < lowest:
				lowest = worth
				weakest = member
		if weakest.is_empty():
			continue
		lowest += stands_by(manager, repo.organisation_form(buyer.id))
		var weak_contract := weakest["contract"] as CareerRecords.ContractRecord
		var funds := repo.organisation_balance(buyer.id)
		var plan: Dictionary = plans.get(buyer.id, {})
		var pays: int = bills.get(buyer.id, 0) - weak_contract.monthly_salary
		var affordable := func(who: Dictionary) -> bool:
			var pay := offer_within(plan, pays, salary_for(buyer.tier, int(who["rating"])))
			var price := _price(who, clauses.get(str(who["player_id"]), 0), manager, in_charge, day)
			return WorldFinance.can_afford(funds, price, pay) and _allowed(plan, price, pays + pay)
		var seen := clubs.seen_by(buyer.id, pool, "player_id", manager)
		for who: Dictionary in seen:
			who["raise"] = offer_within(plan, pays, salary_for(buyer.tier, int(who["rating"]))) / maxf(int(who["salary"]), 1.0)
		var pick := upgrade_target(seen, buyer.id, buyer.tier, int(entry["reputation"]), roundi(lowest),
			weak_contract.role, buyer.region_id, affordable) if funds > 0 else -1
		if pick >= 0:
			var target := pool[pick]
			var seller_id := str(target["organisation_id"])
			var days_left := int(target["end_day"]) - day
			# Whoever pays the clause need not ask the club.
			var clause: int = clauses.get(str(target["player_id"]), 0)
			var fee := _price(target, clause, manager, in_charge, day)
			var bought_out := clause > 0 and fee == clause
			var is_best: bool = str(best_by_org.get(seller_id, "")) == str(target["player_id"])
			var person := repo.person(str(target["player_id"]))
			var willing := sell_chance(days_left, is_best) + (DEBT_SELL_BONUS if repo.organisation_balance(seller_id) < 0 else 0.0) \
				+ CareerPeople.sell_modifier(person) + (LET_GO_BONUS if clubs.available.has(str(target["player_id"])) else 0.0)
			if bought_out:
				willing = 1.0
			var salary := offer_within(plan, pays, salary_for(buyer.tier, int(target["rating"])))
			var possible: bool = WorldFinance.can_afford(funds, fee, salary) and _allowed(plan, fee, pays + salary)
			if possible and not bought_out and repo.manager.runs(seller_id, HumanManager.TRANSFERS):
				if not ManagerDeals.receive_bid(repo, seller_id, buyer, target, fee, day, rng):
					return false
				continue
			var sells := rng.randf() < willing
			if possible and not sells and Buyouts.after_a_no(clause, fee) and WorldFinance.can_afford(funds, clause, salary) and _allowed(plan, clause, pays + salary):
				sells = true
				bought_out = true
				fee = clause
			if possible and sells:
				var view := CareerChoice.weigh(repo, str(target["player_id"]), person, repo.get_organisation(seller_id), buyer, day, true, salary / maxf(int(target["salary"]), 1.0)) \
					if not person.is_empty() else {"value": 100.0, "yes": "", "no": ""}
				var why := str(view["yes"])
				var keen := rng.randf() < CareerChoice.chance(float(view["value"])) \
					and rng.randf() >= Rivalries.refusal(person, Rivalries.between(repo, seller_id, buyer.id, day))
				if not keen and SquadPromises.persuades(person, manager, rng):
					if not SquadPromises.make(repo, str(target["player_id"]), buyer.id, SquadPromises.STARTING, day):
						return false
				elif not keen:
					pool.remove_at(pick)
					if int(target["tier"]) <= 2 and not repo.add_news(day, WorldSimulation.NEWS_PEOPLE, WorldSimulation.MINOR,
							"%s turns down a move to %s to stay at %s%s." % [target["nickname"], buyer.name, target["org_name"],
							": they %s" % they(str(view["no"])) if not str(view["no"]).is_empty() else ""],
							str(target["player_id"]), seller_id):
						return false
					continue
				pool.remove_at(pick)
				if bought_out and not _pay_clause(repo, target, buyer, fee, day):
					return false
				if not transfer(repo, rng, target, buyer, weakest, roster.size(), fee, day, why):
					return false
				continue
		var free_pick := free_agent_upgrade(clubs.seen_by(buyer.id, free_agents, "id", manager), roundi(lowest), weak_contract.role, buyer.region_id)
		if free_pick < 0:
			continue
		var signing := free_agents[free_pick]
		if not CareerChoice.takes(repo, str(signing["id"]), buyer, day, rng):
			continue
		free_agents.remove_at(free_pick)
		if (not picks and not _make_room(repo, buyer, weakest, roster.size(), day)) or not _sign(repo, rng, str(signing["id"]), buyer.id,
				weak_contract.role, picks, buyer.tier, int(signing["rating"]), day, rng.randi_range(MIN_YEARS, MAX_YEARS - 1)):
			return false
		if not repo.add_news(day, WorldSimulation.NEWS_SIGNING, WorldSimulation.NOTABLE if buyer.tier <= 2 else WorldSimulation.MINOR,
				"%s sign free agent %s%s." % [buyer.name, signing["nickname"],
				"" if picks else ", and %s loses their place" % (weakest["player"] as CareerRecords.PlayerRecord).nickname], str(signing["id"]), buyer.id):
			return false
	return true


## Index of the most promising free agent for the bench of a [param tier] organisation, or -1: young,
## and judged only by what the world can see.
static func best_prospect(pool: Array[Dictionary], tier: int, region: String, day: int) -> int:
	var typical: int = WorldGenerator.TIER_PROFILE.get(tier, WorldGenerator.TIER_PROFILE[4])[0]
	var best := -1
	var best_score := -INF
	for i: int in pool.size():
		var age := GameDate.age(int(pool[i]["birth_day"]), day)
		if age > PROSPECT_AGE or int(pool[i]["rating"]) < typical - PROSPECT_GAP:
			continue
		var score := float(pool[i]["rating"]) + (PROSPECT_AGE - age) * PROSPECT_YOUTH \
			+ (SAME_REGION_BONUS if str(pool[i]["region_id"]) == region else 0.0)
		if score > best_score:
			best_score = score
			best = i
	return best


## Weekly: organisations with a full five and room on the bench may take on a prospect.
static func sign_prospects(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	if not is_market_day(day):
		return true
	var pool := repo.free_agent_pool()
	var in_charge := ManagerDecisions.leaders(repo)
	var clubs := _Judges.read(repo, day)
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if repo.manager.runs(org.id, HumanManager.TRANSFERS):
			continue
		var manager: Dictionary = in_charge.get(org.id, {})
		# Owners and managers who believe in young players look for them more often.
		var interest := (int(manager.get(&"youth_trust", 10)) + int((clubs.clubs.get(org.id, {}) as Dictionary).get("youth_focus", 10))) / 20.0
		if rng.randf() >= (PROSPECT_CHANCE if in_window(day) else PROSPECT_CHANCE_OFF_WINDOW) * interest or repo.organisation_balance(org.id) <= 0:
			continue
		var bench := repo.roster(org.id).filter(func(member: Dictionary) -> bool:
			return (member["contract"] as CareerRecords.ContractRecord).is_substitute).size()
		if bench >= PROSPECT_BENCH:
			continue
		var pick := best_prospect(clubs.seen_by(org.id, pool, "id", manager), org.tier, org.region_id, day)
		if pick < 0:
			continue
		var prospect := pool[pick]
		if not CareerChoice.takes(repo, str(prospect["id"]), org, day, rng):
			continue
		pool.remove_at(pick)
		if not _sign(repo, rng, str(prospect["id"]), org.id, StringName(str(prospect["preferred_role"])), true, org.tier,
				int(prospect["rating"]), day, rng.randi_range(MIN_YEARS, MAX_YEARS)):
			return false
		if SquadPromises.asks_for_chances(repo.person(str(prospect["id"])), manager, rng) \
				and not SquadPromises.make(repo, str(prospect["id"]), org.id, SquadPromises.CHANCES, day):
			return false
		if not repo.add_news(day, WorldSimulation.NEWS_SIGNING, WorldSimulation.MINOR, "%s take on %d-year-old prospect %s." % [
				org.name, GameDate.age(int(prospect["birth_day"]), day), prospect["nickname"]], str(prospect["id"]), org.id):
			return false
	return true


## Whether the owner's budgets ([ClubBoard]) cover a fee and the wage bill it would lead to.
static func _allowed(plan: Dictionary, fee: int, wages: int) -> bool:
	return plan.is_empty() or (fee <= int(plan["transfer_budget"]) and wages <= int(plan["wage_budget"]))


## Index of the best free agent clearly better than a starter rated [param weakest], or -1.
static func free_agent_upgrade(pool: Array[Dictionary], weakest: int, role: StringName, region: String) -> int:
	var eligible: Array[Dictionary] = pool.filter(func(c: Dictionary) -> bool: return int(c["rating"]) >= weakest + UPGRADE_MARGIN)
	var pick := best_candidate(eligible, role, region)
	return pool.find(eligible[pick]) if pick >= 0 else -1


## The displaced starter goes to the bench, or is released when the squad is already full.
static func _make_room(repo: CareerRepository, buyer: CareerRecords.OrganisationRecord, weakest: Dictionary,
		squad_size: int, day: int) -> bool:
	var weak_contract := weakest["contract"] as CareerRecords.ContractRecord
	var weak_player := weakest["player"] as CareerRecords.PlayerRecord
	if squad_size < MAX_SQUAD:
		return repo.set_contract_substitute(weak_contract.id, true) and Memories.remember(repo, weak_player.id, "dropped", buyer.id, day)
	return repo.end_contract(weak_contract.id, "terminated", day) and Memories.remember(repo, weak_player.id, "released", buyer.id, day) and repo.add_news(day, WorldSimulation.NEWS_RELEASE,
		WorldSimulation.MINOR, "%s release %s to make room." % [buyer.name, weak_player.nickname], weak_player.id, buyer.id)


## What a club would pay for somebody: the bargain between the two managers, or the clause when that is about as cheap.
static func _price(target: Dictionary, clause: int, buyer: Dictionary, in_charge: Dictionary, day: int) -> int:
	var fee := ManagerDecisions.bargain(WorldFinance.transfer_fee(int(target["rating"]), GameDate.age(int(target["birth_day"]), day), int(target["end_day"]) - day),
		float(buyer.get(&"negotiation", 50)), float((in_charge.get(str(target["organisation_id"]), {}) as Dictionary).get(&"negotiation", 50)))
	return clause if Buyouts.tempting(clause, fee) else fee


## A clause is paid: talks the club had about the player are over, and the club is told.
static func _pay_clause(repo: CareerRepository, target: Dictionary, buyer: CareerRecords.OrganisationRecord, fee: int, day: int) -> bool:
	var seller_id := str(target["organisation_id"])
	var human := repo.manager.runs(seller_id, HumanManager.TRANSFERS)
	return (not human or ManagerDeals.drop_talks(repo, seller_id, str(target["player_id"]), day)) and repo.add_news(day, WorldSimulation.NEWS_OFFER,
		WorldSimulation.HEADLINE if human else WorldSimulation.MINOR, "%s pay the buy-out of %s for %s. %s cannot refuse." % [buyer.name, CareerCatalog.format_money(fee), target["nickname"], target["org_name"]],
		str(target["player_id"]), seller_id)


static func transfer(repo: CareerRepository, rng: RandomNumberGenerator, target: Dictionary,
		buyer: CareerRecords.OrganisationRecord, weakest: Dictionary, squad_size: int, fee: int, day: int,
		why: String = "") -> bool:
	var weak_contract := weakest["contract"] as CareerRecords.ContractRecord
	var player_id := str(target["player_id"])
	var picks := repo.manager.runs(buyer.id, HumanManager.LINEUP)
	if not repo.end_contract(str(target["contract_id"]), "terminated", day) \
			or not WorldFinance.pay_fee(repo, buyer.id, str(target["organisation_id"]), fee, str(target["nickname"]), day) \
			or (not picks and not _make_room(repo, buyer, weakest, squad_size, day)):
		return false
	if not _sign(repo, rng, player_id, buyer.id, weak_contract.role, picks, buyer.tier, int(target["rating"]), day,
			rng.randi_range(MIN_YEARS + 1, MAX_YEARS)):
		return false
	if not repo.add_news(day, WorldSimulation.NEWS_TRANSFER, WorldSimulation.NOTABLE if buyer.tier <= 2 else WorldSimulation.MINOR,
			"%s joins %s from %s for %s%s." % [target["nickname"], buyer.name, target["org_name"], CareerCatalog.format_money(fee),
			", " + why if not why.is_empty() else ""],
			player_id, buyer.id):
		return false
	var person := repo.person(player_id)
	if not person.is_empty() and not repo.set_person_mood(player_id, maxi(int(person["happiness"]), 10), false, "excited by the move", day):
		return false
	if buyer.tier > CareerPeople.NEWS_TIERS:
		return true
	return CareerPeople.interview(repo, player_id, str(target["organisation_id"]), "new_club", buyer.name, WorldSimulation.MINOR, day, rng)


## What a club offers someone usually worth [param wanted]: more with room in the owner's wage budget,
## less when it is already overspent.
static func usual_offer(repo: CareerRepository, org_id: String, wanted: int) -> int:
	return offer_within(repo.board.plan(org_id), repo.wage_bill(org_id), wanted)


## [method usual_offer] of a club with this [param plan] that pays [param bill] a month without them. Pure.
static func offer_within(plan: Dictionary, bill: int, wanted: int) -> int:
	return wanted if plan.is_empty() else roundi(wanted * clampf(float(plan["wage_budget"]) / maxf(bill + wanted, 1.0), OFFER_SWING.x, OFFER_SWING.y))


static func _sign(repo: CareerRepository, rng: RandomNumberGenerator, player_id: String, org_id: String,
		role: StringName, substitute: bool, tier: int, rating: int, day: int, years: int) -> bool:
	var manager: Dictionary = ManagerDecisions.leaders(repo).get(org_id, {})
	var salary := WorldFinance.affordable_salary(repo.organisation_balance(org_id), Agents.salary(usual_offer(repo, org_id, salary_for(tier, rating)),
		repo.market.agent_of(player_id), float(manager.get(&"negotiation", 40))), tier)
	return put_on_contract(repo, rng, player_id, org_id, role, substitute, salary, day, years) and Buyouts.agree(repo, player_id, org_id, years, day, rng)


## Signs a player at an agreed salary; the club pays the agent.
static func put_on_contract(repo: CareerRepository, rng: RandomNumberGenerator, player_id: String, org_id: String, role: StringName,
		substitute: bool, salary: int, day: int, years: int) -> bool:
	var contract := CareerRecords.ContractRecord.new()
	contract.id = Ids.seeded("con", rng)
	contract.player_id = player_id
	contract.organisation_id = org_id
	contract.role = role
	contract.is_substitute = substitute
	contract.monthly_salary = salary
	contract.start_day = day
	contract.end_day = day + years * GameDate.DAYS_PER_YEAR
	var agent := repo.market.agent_of(player_id)
	var cut := mini(Agents.cut(salary, agent), maxi(repo.organisation_balance(org_id), 0))
	return Memories.taken_in(repo, player_id, org_id, day) and repo.sign_contract(contract) and (cut <= 0 or repo.add_organisation_money(org_id, -cut, day, "expense",
		"Agent %s %s, for %s" % [agent["first_name"], agent["last_name"], repo.get_player(player_id).nickname]))


## What clubs make of players on a market day: everyone's reputation of a player, corrected by the
## club's own reports ([ClubKnowledge]) and coloured by its manager's taste.
class _Judges extends RefCounted:
	## A club watches its own players every day.
	const OWN_EYE: float = 0.5
	var clubs: Dictionary[String, Dictionary] = {}
	var reports: Dictionary[String, Dictionary] = {}
	var levels: Dictionary[String, int] = {}
	var ratings: Dictionary[String, Dictionary] = {}
	## Players whose club lets them go, and what players feel about people they have worked for: {staff_id: {player_id: points}}.
	var available: Dictionary[String, bool] = {}
	var followers: Dictionary[String, Dictionary] = {}
	var today: int = 0

	static func read(repo: CareerRepository, day: int) -> _Judges:
		var all := _Judges.new()
		all.today = day
		for row: Dictionary in repo.world.table_rows("club"):
			all.clubs[str(row["organisation_id"])] = row
		all.reports = repo.market.reports()
		var truth := repo.all_abilities()
		for id: String in truth:
			all.levels[id] = WorldDevelopment.overall(truth[id])
		all.ratings = repo.management.ratings_since(day - ManagerDecisions.FORM_DAYS)
		all.available = repo.talks.may_leave(day - PlayerTalks.LEAVE_DAYS)
		all.followers = Memories.followers(repo, day)
		return all

	func own_view(id: String, rating: int, age: int, manager: Dictionary) -> float:
		return ManagerDecisions.view(lerpf(rating, levels.get(id, rating), OWN_EYE), age, ratings.get(id, {}), manager)

	## [param pool] with every rating as this club sees it, in the same order.
	func seen_by(org_id: String, pool: Array[Dictionary], id_key: String, manager: Dictionary) -> Array[Dictionary]:
		var known: Dictionary = reports.get(org_id, {})
		var trusted: Dictionary = followers.get(str(manager.get("id", "")), {})
		var seen: Array[Dictionary] = []
		for found: Dictionary in pool:
			var copy := found.duplicate()
			var id := str(found[id_key])
			copy["rating"] = roundi(ManagerDecisions.view(ClubKnowledge.view(float(found["rating"]), known.get(id, {})),
				GameDate.age(int(found["birth_day"]), today), ratings.get(id, {}), manager)
				+ clampf(float(trusted.get(id, 0.0)) * 0.12, -KNOWN_POINTS, KNOWN_POINTS)) + (AVAILABLE_POINTS if available.has(id) else 0)
			copy["available"] = available.has(id)
			seen.append(copy)
		return seen
