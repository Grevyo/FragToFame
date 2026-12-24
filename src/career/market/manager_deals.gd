class_name ManagerDeals
extends RefCounted
## Transfers and contracts in a human manager's hands (dealings between humans: [FriendDeals]). Clubs and players weigh the same things as in the
## world's own market ([WorldMarket]): how much a club needs a player, how long the contract runs, how the
## player feels, who negotiates; but here they say what they want and can be talked to. The owner's budgets
## ([ClubBoard]) bind the human as they bind everyone.

## Days a club thinks about a bid, talks stay open, and a bid for one of ours stands.
const THINKING: Vector2i = Vector2i(1, 3)
const TALKS_DAYS: int = 21
const BID_STANDS: int = 7
## A bid below this share of what they want ends the talk.
const INSULT: float = 0.6
## Offers a player listens to before leaving the table, and days until they will talk again.
const PATIENCE: int = 3
const COOL_OFF: int = 45
## Interest below which a player does not want to talk at all.
const NOT_INTERESTED: float = -45.0
## What a promise is worth to a player, as a share of the salary.
const PROMISE_WORTH: Dictionary[String, float] = {"": 0.0, SquadPromises.STARTING: 0.08, SquadPromises.CHANCES: 0.04}
## The owner always pays for a squad of this many, up to this much over what such a player usually gets
## here, as long as the bank holds it. Beyond that the wage budget rules.
const NEEDED_SQUAD: int = 6
const NEEDED_PAY: float = 1.4
## Renewals can be talked about this long before the end.
const RENEW_FROM: int = 400
const WARN_DAYS: int = 75


# --- What they want --------------------------------------------------------------------------

## What the club of a contracted player would take from [param org_id].
static func asking_price(repo: CareerRepository, player_id: String, org_id: String) -> int:
	var contract := repo.active_contract(player_id)
	if contract == null or contract.organisation_id == org_id:
		return 0
	var day := repo.current_day()
	var player := repo.get_player(player_id)
	var left := contract.end_day - day
	var leaders := ManagerDecisions.leaders(repo)
	var fee := ManagerDecisions.bargain(WorldFinance.transfer_fee(repo.perceived_rating(player_id), player.age(day), left),
		float((leaders.get(org_id, {}) as Dictionary).get(&"negotiation", 40)), float((leaders.get(contract.organisation_id, {}) as Dictionary).get(&"negotiation", 50)))
	var squad := repo.roster(contract.organisation_id)
	var best := true
	for member: Dictionary in squad:
		best = best and int(member["rating"]) <= repo.perceived_rating(player_id)
	var willing := WorldMarket.sell_chance(left, best) + CareerPeople.sell_modifier(repo.person(player_id)) \
		+ (WorldMarket.DEBT_SELL_BONUS if repo.organisation_balance(contract.organisation_id) < 0 else 0.0) + (0.2 if contract.is_substitute else 0.0)
	var price := maxi(roundi(fee * clampf(1.9 - willing, 0.85, 1.8) / 1000.0) * 1000, 1000)
	var clause := repo.market.buyout_of(player_id)
	return mini(price, clause) if clause > 0 else price


## How much a player would like to join (or stay at) [param org_id]: about -100 to 100.
static func interest(repo: CareerRepository, player_id: String, org_id: String) -> float:
	var org := repo.get_organisation(org_id)
	var person := repo.person(player_id)
	var contract := repo.active_contract(player_id)
	var unhappy := int(person.get("wants_move", 0)) == 1
	var loyalty := int(person.get("loyalty", 10))
	var personal := CareerChoice.points(CareerChoice.personal(repo, player_id, person, org_id, repo.current_day())) if not person.is_empty() else 0.0
	if contract != null and contract.organisation_id == org_id:
		return 25.0 + personal + (loyalty - 10) * 2.0 + int(person.get("happiness", 0)) * 0.8 - (45.0 if unhappy else 0.0)
	var standing := repo.organisation_reputation(org_id)
	if contract == null:
		return 30.0 + personal + (standing - repo.reputation(player_id)) * 0.6
	var now := repo.get_organisation(contract.organisation_id)
	return personal + (now.tier - org.tier) * 25.0 + (standing - repo.organisation_reputation(now.id)) * 0.5 + (25.0 if unhappy else 0.0) \
		- (loyalty - 10) * 1.5 - maxf(int(person.get("happiness", 0)), 0.0) * 0.4


static func interest_word(value: float) -> String:
	if value >= 25.0:
		return "Keen"
	if value >= 0.0:
		return "Open to it"
	return "Would take convincing" if value >= NOT_INTERESTED else "Not interested"


## The monthly salary a player's side asks for at [param org_id], with [param promise] and a buy-out clause of [param buyout] on the table.
static func demand(repo: CareerRepository, player_id: String, org_id: String, promise: String = "", buyout: int = 0) -> int:
	var org := repo.get_organisation(org_id)
	var contract := repo.active_contract(player_id)
	var wanted := WorldMarket.usual_offer(repo, org_id, WorldMarket.salary_for(org.tier, repo.perceived_rating(player_id)))
	# Nobody likes earning less than now, but they know what they are worth.
	if contract != null and contract.monthly_salary > wanted:
		wanted = roundi((wanted + contract.monthly_salary) / 2.0)
	var leader: Dictionary = ManagerDecisions.leaders(repo).get(org_id, {})
	var asked := Agents.salary(wanted, repo.market.agent_of(player_id), float(leader.get(&"negotiation", 40)))
	var keen := interest(repo, player_id, org_id)
	var clause := Buyouts.worth_to(int(repo.person(player_id).get("ambition", 10)), buyout, Buyouts.value(repo, player_id, repo.current_day(), 2)) if buyout > 0 else 0.0
	return maxi(roundi(asked * clampf(1.1 - keen / 250.0, 0.9, 1.5) * (1.0 - PROMISE_WORTH.get(promise, 0.0) - clause) / 50.0) * 50, 50)


# --- Buying ----------------------------------------------------------------------------------

## Opens talks: with their club when they have one ([param fee]), else with the player. "" or why not.
static func bid(repo: CareerRepository, org_id: String, player_id: String, fee: int) -> String:
	if not repo.manager.runs(org_id, HumanManager.TRANSFERS):
		return "You do not decide this."
	var player := repo.get_player(player_id)
	var contract := repo.active_contract(player_id)
	var day := repo.current_day()
	if player == null or player.status != "active" or (contract != null and contract.organisation_id == org_id):
		return "This player cannot be signed."
	if not repo.deals.open_for(org_id, player_id).is_empty():
		return "You are already in talks."
	if repo.market.loans().has(player_id):
		return "The player is on loan."
	if repo.roster(org_id).size() >= WorldMarket.MAX_SQUAD:
		return "The squad is full (%d). Someone has to leave first." % WorldMarket.MAX_SQUAD
	if repo.deals.failed_since(org_id, player_id, "buy", day - COOL_OFF):
		return "The last talks broke down. Give it some time."
	if not player.is_human and interest(repo, player_id, org_id) < NOT_INTERESTED:
		return "%s is not interested in joining." % player.nickname
	var rng := _dice()
	if contract == null:
		return saved(repo.deals.insert(Ids.seeded("dea", rng), org_id, player_id, "buy", "", "terms", 0, day, day, day + TALKS_DAYS))
	if day - contract.start_day < WorldMarket.SETTLE_DAYS:
		return "%s joined %s only recently and is not for sale." % [player.nickname, repo.get_organisation(contract.organisation_id).name]
	var problem := fee_problem(repo, org_id, fee)
	if fee <= 0 or not problem.is_empty():
		return problem if fee > 0 else "Name a fee."
	var clause := repo.market.buyout_of(player_id)
	if clause > 0 and fee >= clause:
		var seller := contract.organisation_id
		return saved(repo.transaction(func() -> bool:
			return repo.deals.insert(Ids.seeded("dea", rng), org_id, player_id, "buy", seller, "terms", clause, day, day, day + TALKS_DAYS) \
				and (not repo.manager.runs(seller, HumanManager.TRANSFERS) or repo.add_news(day, WorldSimulation.NEWS_OFFER, WorldSimulation.HEADLINE,
					"%s will pay the buy-out of %s for %s and are talking to them." % [repo.get_organisation(org_id).name, CareerCatalog.format_money(clause), player.nickname], player_id, seller))))
	return saved(repo.transaction(func() -> bool:
		return repo.deals.insert(Ids.seeded("dea", rng), org_id, player_id, "buy", contract.organisation_id, "bid", fee, day,
			day + rng.randi_range(THINKING.x, THINKING.y), day + TALKS_DAYS) and FriendDeals.announce_bid(repo, org_id, player_id, fee)))


## Pays what their club asked for. "" or why not.
static func meet_price(repo: CareerRepository, deal_id: String) -> String:
	var deal := repo.deals.deal(deal_id)
	if deal.is_empty() or str(deal["stage"]) != "counter":
		return "This is no longer on the table."
	var problem := fee_problem(repo, str(deal["organisation_id"]), int(deal["fee"]))
	return problem if not problem.is_empty() else saved(repo.deals.move_on(deal_id, "terms", int(deal["fee"]), repo.current_day()))


static func break_off(repo: CareerRepository, deal_id: String) -> String:
	var deal := repo.deals.deal(deal_id)
	if deal.is_empty() or str(deal["stage"]) in ["done", "failed"]:
		return "This is already over."
	return saved(repo.transaction(func() -> bool: return _fail(repo, deal, repo.current_day(), "You broke off the talks")))


## Ends talks without a result; an offer a friend has not answered goes with them.
static func _fail(repo: CareerRepository, deal: Dictionary, day: int, note: String) -> bool:
	return (str(deal["kind"]) == "sell" or FriendDeals.withdraw(repo, str(deal["organisation_id"]), str(deal["player_id"]))) \
		and repo.deals.move_on(str(deal["id"]), "failed", int(deal["fee"]), day, note)


static func fee_problem(repo: CareerRepository, org_id: String, fee: int) -> String:
	var plan := repo.board.plan(org_id)
	if not plan.is_empty() and fee > int(plan["transfer_budget"]):
		return "The budget allows %s for transfers." % CareerCatalog.format_money(int(plan["transfer_budget"]))
	return "" if repo.organisation_balance(org_id) >= fee else "The club does not have the money."


## Puts an offer to the player (new signing or renewal). Returns {ok, signed, message}.
static func offer_terms(repo: CareerRepository, deal_id: String, salary: int, years: int, promise: String, buyout: int = 0) -> Dictionary:
	var deal := repo.deals.deal(deal_id)
	if deal.is_empty() or str(deal["stage"]) != "terms":
		return said(false, false, "These talks are over.")
	if years < WorldMarket.MIN_YEARS or years > WorldMarket.MAX_YEARS or not PROMISE_WORTH.has(promise) or salary <= 0:
		return said(false, false, "Choose a salary and 1 to 3 years.")
	var org_id := str(deal["organisation_id"])
	var player_id := str(deal["player_id"])
	var renewal := str(deal["kind"]) == "renew"
	var problem := _wage_problem(repo, org_id, player_id, salary, renewal)
	if problem.is_empty() and not renewal:
		problem = fee_problem(repo, org_id, int(deal["fee"]))
		if repo.roster(org_id).size() >= WorldMarket.MAX_SQUAD:
			problem = "The squad is full. Someone has to leave first."
	if not problem.is_empty():
		return said(false, false, problem)
	if repo.get_player(player_id).is_human:
		return FriendDeals.offer_contract(repo, deal, salary, years)
	if buyout > 0 and buyout < Buyouts.value(repo, player_id, repo.current_day(), years) * Buyouts.LEAST:
		return said(false, false, "The owner will not let anybody go for that little.")
	var wanted := demand(repo, player_id, org_id, promise, buyout)
	if salary >= wanted:
		var done := repo.transaction(func() -> bool: return _agree(repo, deal, salary, years, promise) and Buyouts.put(repo, player_id, buyout))
		return said(done, done, "%s signs." % deal["nickname"] if done else "The contract could not be saved: %s" % repo.db.last_error)
	var last := int(deal["tries"]) + 1 >= PATIENCE
	var kept := repo.deals.count_try(deal_id) and (not last or repo.deals.move_on(deal_id, "failed", int(deal["fee"]), repo.current_day(), "No agreement on terms"))
	if last:
		return said(kept, false, "%s walks away from the table." % deal["nickname"])
	return said(kept, false, "%s wants %s a month%s." % [deal["nickname"], CareerCatalog.format_money(wanted),
		"" if not promise.is_empty() else ", or a promise and a little less"])


static func _wage_problem(repo: CareerRepository, org_id: String, player_id: String, salary: int, renewal: bool) -> String:
	var plan := repo.board.plan(org_id)
	var contract := repo.active_contract(player_id)
	var now := contract.monthly_salary if renewal and contract != null else 0
	# Keeping someone on the same money is always allowed.
	if salary <= now or plan.is_empty():
		return ""
	var room := int(plan["wage_budget"]) - repo.wage_bill(org_id) + now
	if repo.roster(org_id).size() - (1 if renewal else 0) < NEEDED_SQUAD:
		var tier := repo.get_organisation(org_id).tier
		room = maxi(room, WorldFinance.affordable_salary(repo.organisation_balance(org_id), roundi(WorldMarket.salary_for(tier, repo.perceived_rating(player_id)) * NEEDED_PAY), tier))
	return "" if salary <= room else "The wage budget leaves %s a month for this." % CareerCatalog.format_money(maxi(room, 0))


static func _agree(repo: CareerRepository, deal: Dictionary, salary: int, years: int, promise: String) -> bool:
	var rng := _dice()
	var day := repo.current_day()
	var org := repo.get_organisation(str(deal["organisation_id"]))
	var player := repo.get_player(str(deal["player_id"]))
	var old := repo.active_contract(player.id)
	var renewal := str(deal["kind"]) == "renew"
	var starters := repo.roster(org.id).filter(func(member: Dictionary) -> bool: return not (member["contract"] as CareerRecords.ContractRecord).is_substitute).size()
	var role := old.role if renewal else player.preferred_role
	var bench := old.is_substitute if renewal else starters >= CareerFixtures.TEAM_SIZE
	if old != null and not repo.end_contract(old.id, "expired" if renewal else "terminated", day):
		return false
	if not renewal and int(deal["fee"]) > 0 and not WorldFinance.pay_fee(repo, org.id, str(deal["other_id"]), int(deal["fee"]), player.nickname, day):
		return false
	if not WorldMarket.put_on_contract(repo, rng, player.id, org.id, role, bench, salary, day, years):
		return false
	if not promise.is_empty() and not SquadPromises.make(repo, player.id, org.id, promise, day):
		return false
	var person := repo.person(player.id)
	if not person.is_empty() and not repo.set_person_mood(player.id, maxi(int(person["happiness"]), 10), false, "a new contract" if renewal else "excited by the move", day):
		return false
	var story := "%s extends with %s until %s." % [player.nickname, org.name, GameDate.format(day + years * GameDate.DAYS_PER_YEAR)] if renewal else (
		"%s sign free agent %s." % [org.name, player.nickname] if deal["other_id"] == null else "%s joins %s from %s for %s." % [player.nickname, org.name,
		deal["other_name"], CareerCatalog.format_money(int(deal["fee"]))])
	return repo.deals.move_on(str(deal["id"]), "done", int(deal["fee"]), day, "%s a month for %d year%s" % [CareerCatalog.format_money(salary), years, "" if years == 1 else "s"]) \
		and repo.deals.unwatch(org.id, player.id) \
		and repo.add_news(day, WorldSimulation.NEWS_CONTRACT if renewal else WorldSimulation.NEWS_TRANSFER, WorldSimulation.NOTABLE, story, player.id, org.id)


# --- Our own players -------------------------------------------------------------------------

## Opens talks about a new contract. "" or why not.
static func open_renewal(repo: CareerRepository, org_id: String, player_id: String) -> String:
	var contract := repo.active_contract(player_id)
	var day := repo.current_day()
	if not repo.manager.runs(org_id, HumanManager.CONTRACTS) or contract == null or contract.organisation_id != org_id:
		return "You do not decide this."
	if contract.end_day - day > RENEW_FROM:
		return "There is still plenty of time on this contract."
	if not repo.deals.open_for(org_id, player_id).is_empty():
		return "You are already in talks about this player."
	if repo.market.loans().has(player_id):
		return "The player is on loan."
	if repo.deals.failed_since(org_id, player_id, "renew", day - COOL_OFF):
		return "The last talks broke down. Give it some time."
	if not repo.get_player(player_id).is_human and interest(repo, player_id, org_id) < -25.0:
		return "They want to leave and will not talk about staying."
	return saved(repo.deals.insert(Ids.seeded("dea", _dice()), org_id, player_id, "renew", "", "terms", 0, day, day, day + TALKS_DAYS))


## What letting a player go today costs.
static func release_cost(contract: CareerRecords.ContractRecord, day: int) -> int:
	return JobSecurity.severance(contract.monthly_salary, contract.end_day - day)


static func release(repo: CareerRepository, org_id: String, player_id: String) -> String:
	var contract := repo.active_contract(player_id)
	if not repo.manager.runs(org_id, HumanManager.CONTRACTS) or contract == null or contract.organisation_id != org_id:
		return "You do not decide this."
	var loan: Dictionary = repo.market.loans().get(player_id, {})
	if not loan.is_empty():
		return "The player is on loan."
	if repo.pending_fixture(player_id) != null:
		return "They have a match to play first."
	var day := repo.current_day()
	var cost := release_cost(contract, day)
	if repo.organisation_balance(org_id) < cost:
		return "The club cannot pay the contract off (%s)." % CareerCatalog.format_money(cost)
	var nickname := repo.get_player(player_id).nickname
	return saved(repo.transaction(func() -> bool:
		return Memories.remember(repo, player_id, "released", org_id, day) and repo.end_contract(contract.id, "terminated", day) and drop_talks(repo, org_id, player_id, day) \
			and (cost <= 0 or repo.add_organisation_money(org_id, -cost, day, "expense", "Paid off %s" % nickname)) \
			and repo.add_news(day, WorldSimulation.NEWS_RELEASE, WorldSimulation.NOTABLE, "%s release %s." % [repo.get_organisation(org_id).name, nickname], player_id, org_id)))


## Looks for a smaller club that would start a young substitute, and lends them. "" or why not.
static func lend(repo: CareerRepository, org_id: String, player_id: String) -> String:
	if not repo.manager.runs(org_id, HumanManager.TRANSFERS):
		return "You do not decide this."
	var day := repo.current_day()
	if not WorldMarket.WINDOW_MONTHS.has(GameDate.month_and_day(day).x):
		return "Loans are arranged in January and July."
	for member: Dictionary in repo.roster(org_id):
		if (member["player"] as CareerRecords.PlayerRecord).id != player_id:
			continue
		if (member["player"] as CareerRecords.PlayerRecord).is_human:
			return "A friend is not lent to another club."
		var contract := member["contract"] as CareerRecords.ContractRecord
		if not contract.is_substitute or (member["player"] as CareerRecords.PlayerRecord).age(day) > Loans.OLDEST or repo.market.loans().has(player_id):
			return "Only substitutes of up to %d go on loan." % Loans.OLDEST
		if contract.end_day - day < Loans.LENGTH.y + Loans.LEFT_AFTER:
			return "The contract ends too soon."
		var rng := _dice()
		var org := repo.get_organisation(org_id)
		var host := Loans.host_for(repo, repo.organisations(), repo.market.reports(), ManagerDecisions.leaders(repo), member, org, day, rng)
		if host.is_empty():
			return "No club would start them at the moment."
		return saved(repo.transaction(func() -> bool: return drop_talks(repo, org_id, player_id, day) and Loans.lend(repo, member, org, host, day, rng)))
	return "Choose a player of your team."


static func drop_talks(repo: CareerRepository, org_id: String, player_id: String, day: int) -> bool:
	var deal := repo.deals.open_for(org_id, player_id)
	return deal.is_empty() or _fail(repo, deal, day, "The player left")


# --- Bids for our players --------------------------------------------------------------------

## A club of the world's market ([WorldMarket]) wants one of the human's players.
static func receive_bid(repo: CareerRepository, seller_id: String, buyer: CareerRecords.OrganisationRecord, target: Dictionary, fee: int, day: int,
		rng: RandomNumberGenerator) -> bool:
	var player_id := str(target["player_id"])
	if not repo.deals.open_for(seller_id, player_id).is_empty() or repo.deals.failed_since(seller_id, player_id, "sell", day - COOL_OFF, buyer.id):
		return true
	return repo.deals.insert(Ids.seeded("dea", rng), seller_id, player_id, "sell", buyer.id, "offered", fee, day, day, day + BID_STANDS) \
		and repo.add_news(day, WorldSimulation.NEWS_OFFER, WorldSimulation.HEADLINE, "%s bid %s for %s." % [buyer.name, CareerCatalog.format_money(fee), target["nickname"]],
			player_id, seller_id)


## The most [param buyer_id] would pay in [param deal]: ambitious managers go further.
static func _ceiling(repo: CareerRepository, deal: Dictionary) -> int:
	var buyer_id := str(deal["other_id"])
	var manager: Dictionary = ManagerDecisions.leaders(repo).get(buyer_id, {})
	var most := roundi(int(deal["fee"]) * (1.05 + 0.015 * int(manager.get(&"ambition", 10))) / 1000.0) * 1000
	var plan := repo.board.plan(buyer_id)
	return mini(most, mini(repo.organisation_balance(buyer_id), int(plan.get("transfer_budget", most))))


## Answers a bid for one of ours. Returns {ok, signed, message}.
static func answer_bid(repo: CareerRepository, deal_id: String, accept: bool) -> Dictionary:
	var deal := repo.deals.deal(deal_id)
	if deal.is_empty() or str(deal["stage"]) != "offered":
		return said(false, false, "This bid is no longer open.")
	if accept:
		return _sell(repo, deal, int(deal["fee"]))
	var day := repo.current_day()
	var player_id := str(deal["player_id"])
	var person := repo.person(player_id)
	var sour := int(person.get("wants_move", 0)) == 1
	var ok := repo.transaction(func() -> bool:
		return repo.deals.move_on(deal_id, "failed", int(deal["fee"]), day, "You turned it down") \
			and (not sour or (repo.set_person_mood(player_id, int(person["happiness"]) - 10, true, "the club turned down a bid", day) \
				and Memories.remember(repo, player_id, "blocked", str(deal["organisation_id"]), day))))
	return said(ok, false, "Turned down.%s" % (" %s wanted to go and is unhappy about it." % deal["nickname"] if sour else ""))


## Asks the bidder for [param fee]. They pay, stay at their bid, or lose interest.
static func ask_more(repo: CareerRepository, deal_id: String, fee: int) -> Dictionary:
	var deal := repo.deals.deal(deal_id)
	if deal.is_empty() or str(deal["stage"]) != "offered":
		return said(false, false, "This bid is no longer open.")
	if fee <= int(deal["fee"]):
		return said(false, false, "That is not more.")
	if int(deal["tries"]) > 0:
		return said(false, false, "They have said what they will pay.")
	var most := _ceiling(repo, deal)
	if fee <= most:
		return _sell(repo, deal, fee)
	if fee > most * 1.5:
		var gone := repo.deals.move_on(deal_id, "failed", int(deal["fee"]), repo.current_day(), "They lost interest at your price")
		return said(gone, false, "%s lose interest." % deal["other_name"])
	return said(repo.deals.count_try(deal_id), false, "%s stay at %s." % [deal["other_name"], CareerCatalog.format_money(int(deal["fee"]))])


static func _sell(repo: CareerRepository, deal: Dictionary, fee: int) -> Dictionary:
	var day := repo.current_day()
	var player_id := str(deal["player_id"])
	var seller_id := str(deal["organisation_id"])
	if repo.get_player(player_id).is_human:
		return FriendDeals.let_talk(repo, deal, fee)
	var buyer := repo.get_organisation(str(deal["other_id"]))
	var target: Dictionary = {}
	for found: Dictionary in repo.transfer_pool(day + 1):
		if str(found["player_id"]) == player_id and str(found["organisation_id"]) == seller_id:
			target = found
	var squad := repo.roster(buyer.id) if buyer != null else []
	var weakest: Dictionary = {}
	for member: Dictionary in squad:
		if not (member["contract"] as CareerRecords.ContractRecord).is_substitute and not (member["player"] as CareerRecords.PlayerRecord).is_human \
				and (weakest.is_empty() or int(member["rating"]) < int(weakest["rating"])):
			weakest = member
	if target.is_empty() or weakest.is_empty() or not buyer.active or repo.organisation_balance(buyer.id) < fee:
		repo.deals.move_on(str(deal["id"]), "failed", fee, day, "They can no longer do it")
		return said(false, false, "The move can no longer happen.")
	var rng := _dice()
	var person := repo.person(player_id)
	var now := repo.active_contract(player_id)
	var pay := WorldMarket.usual_offer(repo, buyer.id, WorldMarket.salary_for(buyer.tier, repo.perceived_rating(player_id))) / maxf(now.monthly_salary if now != null else 0, 1.0)
	var view := CareerChoice.weigh(repo, player_id, person, repo.get_organisation(seller_id), buyer, day, true, pay)
	if rng.randf() >= CareerChoice.chance(float(view["value"])) \
			or rng.randf() < Rivalries.refusal(person, Rivalries.between(repo, str(target["organisation_id"]), buyer.id, day)):
		repo.deals.move_on(str(deal["id"]), "failed", fee, day, "The player chose to stay")
		return said(true, false, "%s does not want to join %s and stays%s." % [deal["nickname"], buyer.name,
			": they %s" % WorldMarket.they(str(view["no"])) if not str(view["no"]).is_empty() else ""])
	var ok := repo.transaction(func() -> bool:
		return WorldMarket.transfer(repo, rng, target, buyer, weakest, squad.size(), fee, day, str(view["yes"])) and repo.deals.move_on(str(deal["id"]), "done", fee, day, "Sold"))
	return said(ok, ok, "%s joins %s for %s." % [deal["nickname"], buyer.name, CareerCatalog.format_money(fee)] if ok else "The sale could not be saved.")


# --- Every day -------------------------------------------------------------------------------

## Clubs answer bids; talks nobody follows up come to an end.
static func daily(repo: CareerRepository, day: int, _rng: RandomNumberGenerator) -> bool:
	var humans := repo.manager.clubs()
	for deal: Dictionary in repo.deals.all_open():
		var id := str(deal["id"])
		var fee := int(deal["fee"])
		var org_id := str(deal["organisation_id"])
		var contract := repo.active_contract(str(deal["player_id"]))
		var current := contract.organisation_id if contract != null else ""
		var expected: String = org_id if str(deal["kind"]) != "buy" else ("" if deal["other_id"] == null else str(deal["other_id"]))
		if current != expected or not humans.has(org_id):
			if not _fail(repo, deal, day, "The player's situation changed"):
				return false
			continue
		if int(deal["expires_day"]) < day:
			if not _fail(repo, deal, day, "Nobody followed it up"):
				return false
			continue
		if str(deal["stage"]) != "bid" or int(deal["answer_day"]) > day or FriendDeals.between_friends(repo, deal):
			continue
		var price := asking_price(repo, str(deal["player_id"]), org_id)
		var stage := "terms" if fee >= price else ("counter" if fee >= price * INSULT else "failed")
		var answer: String = {"terms": "%s accept your bid for %s. Now talk to the player." % [deal["other_name"], deal["nickname"]],
			"counter": "%s want %s for %s." % [deal["other_name"], CareerCatalog.format_money(price), deal["nickname"]],
			"failed": "%s turn down your bid for %s out of hand." % [deal["other_name"], deal["nickname"]]}[stage]
		if not repo.deals.move_on(id, stage, price if stage == "counter" else fee, day, "They turned the bid down" if stage == "failed" else "") \
				or not repo.add_news(day, WorldSimulation.NEWS_OFFER, WorldSimulation.HEADLINE, answer, str(deal["player_id"]), org_id, humans[org_id]):
			return false
	return true


## Monthly: a reminder of contracts about to run out.
static func monthly(repo: CareerRepository, day: int) -> bool:
	var humans := repo.manager.clubs()
	for org_id: String in humans:
		if not repo.manager.runs(org_id, HumanManager.CONTRACTS):
			continue
		var names: PackedStringArray = []
		for member: Dictionary in repo.roster(org_id):
			if (member["contract"] as CareerRecords.ContractRecord).end_day - day <= WARN_DAYS:
				names.append((member["player"] as CareerRecords.PlayerRecord).nickname)
		if not names.is_empty() and not repo.add_news(day, WorldSimulation.NEWS_CONTRACT, WorldSimulation.HEADLINE,
				"Contracts running out soon: %s." % ", ".join(names), "", org_id, humans[org_id]):
			return false
	return true


## An answer in talks ([constant HumanActions.TALKS]).
static func said(ok: bool, signed: bool, message: String) -> Dictionary:
	return {"ok": ok, "signed": signed, "message": message}


## "" when [param ok], else that it was not saved.
static func saved(ok: bool) -> String:
	return "" if ok else "That could not be saved."


static func _dice() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return rng
