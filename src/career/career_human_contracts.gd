class_name CareerHumanContracts
extends RefCounted
## Life under contract for a human. Organisations judge them by what the world can see
## (perceived values, reputation, visibility and the F2F ratings of matches they played):
## - Transfer offers: a higher-tier organisation that would consider the human may offer a
##   contract and pay their organisation a transfer fee. Accepting moves the human at once.
## - Renewal: [constant RENEWAL_NOTICE] days before the contract ends, the organisation offers a
##   new deal or says it will let the human go (released when the contract expires).
## - A player whose manager lets them go ([OwnManager]) also hears from clubs of the same tier, for a lower fee.
## Places in the team are up to the manager ([OwnManager]). Benched humans' organisations play (simulated) without them.
## Every decision is a headline, so Continue stops for it.

const KIND_TRANSFER: String = "transfer"
const KIND_RENEWAL: String = "renewal"
## Daily chance that a suitable higher-tier organisation makes a transfer offer.
const TRANSFER_INTEREST: float = 0.02
## A human signed this recently is left alone by other organisations.
const SETTLE_DAYS: int = 90
const RENEWAL_NOTICE: int = 60
const RENEWAL_OPEN_DAYS: int = 30
## Recent ratings (at least [constant FORM_MATCHES]) averaging below this put a renewal at risk.
const BENCH_RATING: float = 0.85
const FORM_MATCHES: int = 3
## Clubs ask more often about someone who may leave, the better known they are, and pay this share of the fee.
const LISTED_INTEREST: Vector2 = Vector2(0.03, 0.12)
const LISTED_FEE: float = 0.6


## Daily, for a contracted human: renewal decisions and transfer interest.
static func daily(repo: CareerRepository, human: CareerRecords.PlayerRecord, contract: CareerRecords.ContractRecord,
		day: int, rng: RandomNumberGenerator) -> bool:
	# Whoever is on loan goes home first.
	if repo.market.loans().has(human.id):
		return true
	if contract.end_day - day == RENEWAL_NOTICE and contract.end_day - contract.start_day > RENEWAL_NOTICE \
			and not repo.manager.runs(contract.organisation_id, HumanManager.CONTRACTS):
		if not _renewal(repo, human, contract, day, rng):
			return false
	var listed := OwnManager.is_listed(repo.standing.of(human.id), day, contract.organisation_id)
	var interest := lerpf(LISTED_INTEREST.x, LISTED_INTEREST.y, repo.reputation(human.id) / 100.0) if listed else TRANSFER_INTEREST
	var clause := repo.market.buyout_of(human.id)
	if clause > 0:
		# A clause below what they would cost brings more clubs to the table.
		interest *= clampf(float(WorldFinance.transfer_fee(repo.perceived_rating(human.id), GameDate.age(human.birth_day, day), contract.end_day - day)) / clause, 1.0, 2.0)
	var looking := OwnAgent.is_looking(repo, human.id)
	if looking:
		interest += int(repo.market.agent_of(human.id)["contacts"]) * OwnAgent.BID_PER_CONTACT
	if (not listed and not looking and day - contract.start_day < SETTLE_DAYS) or rng.randf() >= interest:
		return true
	if repo.offers(human.id, true).any(func(o: Dictionary) -> bool: return str(o["kind"]) == KIND_TRANSFER):
		return true
	return _transfer_offer(repo, human, contract, day, rng, listed, looking)


static func average(ratings: Array[float]) -> float:
	if ratings.is_empty():
		return 1.0
	var total := 0.0
	for rating: float in ratings:
		total += rating
	return total / ratings.size()


## Whether the organisation wants to keep the human: level near its tier's norm, no slump, and
## a starter (a benched human is kept half the time).
static func wants_to_keep(tier: int, perceived: int, ratings: Array[float], benched: bool, roll: float) -> bool:
	var typical: int = WorldGenerator.TIER_PROFILE.get(tier, WorldGenerator.TIER_PROFILE[4])[0]
	if perceived < typical - CareerOffers.LEVEL_MARGIN:
		return false
	if ratings.size() >= FORM_MATCHES and average(ratings) < BENCH_RATING:
		return false
	return not benched or roll < 0.5


## Accepts a transfer or renewal offer. Returns "" or why not.
static func accept(repo: CareerRepository, player_id: String, found: Dictionary) -> String:
	var current := repo.active_contract(player_id)
	if current == null:
		return "You are no longer under contract."
	if repo.pending_fixture(player_id) != null:
		return "Play your scheduled match first."
	var day := repo.current_day()
	var buyer_id := str(found["organisation_id"])
	if str(found["kind"]) == KIND_RENEWAL:
		if buyer_id != current.organisation_id:
			return "This renewal is no longer valid."
		var renewed := repo.transaction(func() -> bool:
			var contract := _contract(player_id, buyer_id, current.role, current.is_substitute, int(found["monthly_salary"]),
				day, current.end_day + int(found["years"]) * GameDate.DAYS_PER_YEAR)
			return repo.end_contract(current.id, "expired", day) and repo.sign_contract(contract) and CareerOffers.keep_promise(repo, player_id, found, day) and Buyouts.put(repo, player_id, int(found["buyout"])) \
				and repo.set_offer_status(str(found["id"]), "accepted", day) and FriendDeals.close(repo, found) \
				and repo.add_news(day, WorldSimulation.NEWS_CONTRACT, WorldSimulation.HEADLINE, "You extend with %s until %s." % [
					found["org_name"], GameDate.format(contract.end_day)], player_id, buyer_id, player_id))
		return "" if renewed else "Could not renew the contract: %s" % repo.db.last_error
	var fee := int(found["fee"])
	if not WorldFinance.can_afford(repo.organisation_balance(buyer_id), fee, int(found["monthly_salary"])):
		return "%s can no longer afford the fee." % found["org_name"]
	var seller := repo.get_organisation(current.organisation_id)
	var human := repo.get_player(player_id)
	var moved := repo.transaction(func() -> bool:
		if not WorldFinance.pay_fee(repo, buyer_id, current.organisation_id, fee, human.nickname, day):
			return false
		if not repo.end_contract(current.id, "terminated", day):
			return false
		return CareerOffers.sign_human(repo, player_id, found).is_empty() and repo.add_news(day, WorldSimulation.NEWS_TRANSFER,
			WorldSimulation.HEADLINE, "%s pay %s %s for you." % [found["org_name"], seller.name if seller != null else "your club",
				CareerCatalog.format_money(fee)], player_id, buyer_id, player_id))
	return "" if moved else "Could not complete the transfer: %s" % repo.db.last_error


static func _renewal(repo: CareerRepository, human: CareerRecords.PlayerRecord, contract: CareerRecords.ContractRecord,
		day: int, rng: RandomNumberGenerator) -> bool:
	var org := repo.get_organisation(contract.organisation_id)
	if org == null:
		return true
	if not wants_to_keep(org.tier, repo.perceived_rating(human.id), repo.recent_ratings(human.id), contract.is_substitute, rng.randf()):
		return repo.add_news(day, WorldSimulation.NEWS_CONTRACT, WorldSimulation.HEADLINE,
			"%s will not renew your contract. It ends on %s and you will be a free agent." % [org.name,
				GameDate.format(contract.end_day)], human.id, org.id, human.id)
	# What the player is worth next to their teammates, never less than now.
	var wanted := maxi(contract.monthly_salary, roundi(OwnAgent.salary(repo, human.id, org.id, PlayerTalks.raise_for(repo, org.id, contract)) / 50.0) * 50)
	var salary := maxi(contract.monthly_salary, WorldFinance.affordable_salary(repo.organisation_balance(org.id), wanted, org.tier))
	var years := rng.randi_range(CareerOffers.CONTRACT_YEARS.x, CareerOffers.CONTRACT_YEARS.y)
	var offer := {"id": Ids.seeded("ofr", rng), "player_id": human.id, "organisation_id": org.id, "kind": KIND_RENEWAL,
		"role": String(contract.role), "monthly_salary": salary, "years": years, "created_day": day,
		"expires_day": mini(contract.end_day - 1, day + RENEWAL_OPEN_DAYS)}
	return repo.insert_offer(offer) and repo.add_news(day, WorldSimulation.NEWS_OFFER, WorldSimulation.HEADLINE,
		"%s offer to extend your contract by %d year%s at %s a month. Answer from Home." % [org.name, years,
			"" if years == 1 else "s", CareerCatalog.format_money(salary)], human.id, org.id, human.id)


static func _transfer_offer(repo: CareerRepository, human: CareerRecords.PlayerRecord, contract: CareerRecords.ContractRecord,
		day: int, rng: RandomNumberGenerator, listed: bool = false, looking: bool = false) -> bool:
	var current := repo.get_organisation(contract.organisation_id)
	if current == null or (current.tier <= 1 and not listed and not looking):
		return true
	var seen := CareerOffers.seen_by_clubs(repo, human.id)
	var perceived := repo.perceived_rating(human.id)
	var suitors := repo.recent_suitors(human.id, day - CareerOffers.COOLDOWN_DAYS)
	var fee := WorldFinance.transfer_fee(perceived, GameDate.age(human.birth_day, day), contract.end_day - day)
	if listed:
		fee = maxi(roundi(fee * LISTED_FEE / 1000.0) * 1000, 1000)
	var clause := repo.market.buyout_of(human.id)
	var bought_out := Buyouts.tempting(clause, fee)
	if bought_out:
		fee = clause
	var candidates: Array[Dictionary] = []
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if org.id == current.id or org.tier > current.tier or (org.tier == current.tier and not listed and not looking) or suitors.has(org.id) or not repo.manager.manager_of(org.id).is_empty():
			continue
		if not CareerOffers.would_consider(org.tier, seen, perceived):
			continue
		var salary := WorldFinance.affordable_salary(repo.organisation_balance(org.id), WorldMarket.salary_for(org.tier, perceived), org.tier)
		if WorldFinance.can_afford(repo.organisation_balance(org.id), fee, salary):
			candidates.append({"org": org, "salary": salary})
	if candidates.is_empty():
		return true
	var pick: Dictionary = candidates[rng.randi() % candidates.size()]
	var buyer := pick["org"] as CareerRecords.OrganisationRecord
	# Where a human sells, the club is asked before the player is.
	if not bought_out and repo.manager.runs(current.id, HumanManager.TRANSFERS):
		return ManagerDeals.receive_bid(repo, current.id, buyer, {"player_id": human.id, "nickname": human.nickname}, fee, day, rng)
	var salary := WorldFinance.affordable_salary(repo.organisation_balance(buyer.id), OwnAgent.salary(repo, human.id, buyer.id, int(pick["salary"])), buyer.tier)
	var years := rng.randi_range(CareerOffers.CONTRACT_YEARS.x, CareerOffers.CONTRACT_YEARS.y)
	var offer := {"id": Ids.seeded("ofr", rng), "player_id": human.id, "organisation_id": buyer.id, "kind": KIND_TRANSFER,
		"role": String(human.preferred_role), "monthly_salary": salary, "years": years, "created_day": day,
		"expires_day": day + CareerOffers.OPEN_DAYS, "fee": fee}
	return repo.insert_offer(offer) and repo.add_news(day, WorldSimulation.NEWS_OFFER, WorldSimulation.HEADLINE,
		"%s (%s) want to sign you from %s for %s: %d-year contract at %s a month. Answer from Home." % [buyer.name,
			CareerCatalog.tier_name(buyer.tier), current.name, CareerCatalog.format_money(fee), years,
			CareerCatalog.format_money(salary)], human.id, buyer.id, human.id)


static func _contract(player_id: String, org_id: String, role: StringName, substitute: bool, salary: int, start_day: int,
		end_day: int) -> CareerRecords.ContractRecord:
	var contract := CareerRecords.ContractRecord.new()
	contract.id = Ids.generate("con")
	contract.player_id = player_id
	contract.organisation_id = org_id
	contract.role = role
	contract.is_substitute = substitute
	contract.monthly_salary = salary
	contract.start_day = start_day
	contract.end_day = end_day
	return contract
