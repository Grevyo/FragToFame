class_name FriendDeals
extends RefCounted
## Dealings between humans in a shared career: bids between clubs that friends manage, and contracts for
## friends who play. The world works out what its own people think ([ManagerDeals]); here everyone answers
## for themselves. A bid is one record, the buyer's; the seller sees the same one
## ([method DealStore.asked_of]). An offer to a friend who plays arrives with their other offers.

const DECIDES: String = "Decides for themself"


# --- Between clubs ---------------------------------------------------------------------------

## The human who answers bids for the players of [param org_id], or "".
static func seller(repo: CareerRepository, org_id: String) -> String:
	return repo.manager.manager_of(org_id) if repo.manager.runs(org_id, HumanManager.TRANSFERS) else ""


## Whether a friend, not the world, sells in [param deal].
static func between_friends(repo: CareerRepository, deal: Dictionary) -> bool:
	return str(deal["kind"]) == "buy" and deal["other_id"] != null and not seller(repo, str(deal["other_id"])).is_empty()


## Tells the seller that a bid is on the table.
static func announce_bid(repo: CareerRepository, buyer_id: String, player_id: String, fee: int) -> bool:
	var contract := repo.active_contract(player_id)
	var human := seller(repo, contract.organisation_id)
	return human.is_empty() or repo.add_news(repo.current_day(), WorldSimulation.NEWS_OFFER, WorldSimulation.HEADLINE, "%s bid %s for %s." % [
		repo.get_organisation(buyer_id).name, CareerCatalog.format_money(fee), repo.get_player(player_id).nickname], player_id, contract.organisation_id, human)


## The seller says yes or no to a friend's bid. Returns {ok, signed, message}.
static func answer(repo: CareerRepository, deal_id: String, accept: bool) -> Dictionary:
	var deal := repo.deals.deal(deal_id)
	if not _on_the_table(repo, deal):
		return ManagerDeals.said(false, false, "This bid is no longer open.")
	var fee := int(deal["fee"])
	var ok := repo.transaction(func() -> bool:
		if accept:
			return repo.deals.move_on(deal_id, "terms", fee, repo.current_day()) \
				and _tell_buyer(repo, deal, "%s accept your bid for %s. Now talk to the player." % [deal["other_name"], deal["nickname"]])
		return repo.deals.move_on(deal_id, "failed", fee, repo.current_day(), "The bid was turned down") and _sour(repo, deal) \
			and _tell_buyer(repo, deal, "%s turn down your bid for %s." % [deal["other_name"], deal["nickname"]]))
	return ManagerDeals.said(ok, false, ("Accepted. %s now talk to %s." % [deal["org_name"], deal["nickname"]] if accept else "Turned down.") if ok else "That could not be saved.")


## The seller names a price. Returns {ok, signed, message}.
static func ask(repo: CareerRepository, deal_id: String, fee: int) -> Dictionary:
	var deal := repo.deals.deal(deal_id)
	if not _on_the_table(repo, deal):
		return ManagerDeals.said(false, false, "This bid is no longer open.")
	if fee <= int(deal["fee"]):
		return ManagerDeals.said(false, false, "That is not more.")
	var ok := repo.transaction(func() -> bool:
		return repo.deals.move_on(deal_id, "counter", fee, repo.current_day()) and _tell_buyer(repo, deal, "%s want %s for %s." % [
			deal["other_name"], CareerCatalog.format_money(fee), deal["nickname"]]))
	return ManagerDeals.said(ok, false, "%s know your price." % deal["org_name"] if ok else "That could not be saved.")


## The buyer answers a friend's price with another bid. "" or why not.
static func raise_bid(repo: CareerRepository, deal_id: String, fee: int) -> String:
	var deal := repo.deals.deal(deal_id)
	if deal.is_empty() or str(deal["stage"]) != "counter" or not between_friends(repo, deal):
		return "This is no longer on the table."
	if fee <= 0:
		return "Name a fee."
	var problem := ManagerDeals.fee_problem(repo, str(deal["organisation_id"]), fee)
	if not problem.is_empty():
		return problem
	return ManagerDeals.saved(repo.transaction(func() -> bool:
		return repo.deals.move_on(deal_id, "bid", fee, repo.current_day()) and announce_bid(repo, str(deal["organisation_id"]), str(deal["player_id"]), fee)))


static func _on_the_table(repo: CareerRepository, deal: Dictionary) -> bool:
	return not deal.is_empty() and str(deal["stage"]) == "bid" and between_friends(repo, deal)


static func _tell_buyer(repo: CareerRepository, deal: Dictionary, headline: String) -> bool:
	var org_id := str(deal["organisation_id"])
	return repo.add_news(repo.current_day(), WorldSimulation.NEWS_OFFER, WorldSimulation.HEADLINE, headline, str(deal["player_id"]), org_id, repo.manager.manager_of(org_id))


## Someone who wanted to go takes a refusal badly, whoever bid.
static func _sour(repo: CareerRepository, deal: Dictionary) -> bool:
	var person := repo.person(str(deal["player_id"]))
	return int(person.get("wants_move", 0)) == 0 or (repo.set_person_mood(str(deal["player_id"]), int(person["happiness"]) - 10, true,
		"the club turned down a bid", repo.current_day())
		and Memories.remember(repo, str(deal["player_id"]), "blocked", str(deal["other_id"]), repo.current_day()))


# --- Friends who play ------------------------------------------------------------------------

## The offer of [param org_id] a friend has not answered yet, or {}.
static func open_offer(repo: CareerRepository, org_id: String, player_id: String) -> Dictionary:
	for offer: Dictionary in repo.offers(player_id, true):
		if str(offer["organisation_id"]) == org_id:
			return offer
	return {}


## Puts a contract to a friend who plays; a new offer takes the place of the last one. The club's side was
## checked by [method ManagerDeals.offer_terms]. Returns {ok, signed, message}.
static func offer_contract(repo: CareerRepository, deal: Dictionary, salary: int, years: int) -> Dictionary:
	var org_id := str(deal["organisation_id"])
	var player := repo.get_player(str(deal["player_id"]))
	var before := open_offer(repo, org_id, player.id)
	if str(before.get("kind", "")) == CareerOffers.KIND_TRIAL:
		return ManagerDeals.said(false, false, "%s has a trial invitation from the club to answer or play first." % player.nickname)
	var kind := CareerHumanContracts.KIND_RENEWAL if str(deal["kind"]) == "renew" else (
		CareerOffers.KIND_CONTRACT if deal["other_id"] == null else CareerHumanContracts.KIND_TRANSFER)
	var ok := repo.transaction(func() -> bool:
		return withdraw(repo, org_id, player.id) and _put(repo, player, org_id, kind, salary, years, int(deal["fee"]), int(deal["expires_day"])))
	return ManagerDeals.said(ok, false, "%s has your offer." % player.nickname if ok else "The offer could not be saved.")


## A friend's club agreed on a fee with a club of the world: the player hears what that club offers.
static func let_talk(repo: CareerRepository, deal: Dictionary, fee: int) -> Dictionary:
	var player := repo.get_player(str(deal["player_id"]))
	var buyer := repo.get_organisation(str(deal["other_id"]))
	var day := repo.current_day()
	var salary := WorldFinance.affordable_salary(repo.organisation_balance(buyer.id), WorldMarket.salary_for(buyer.tier, repo.perceived_rating(player.id)), buyer.tier)
	var ok := buyer.active and WorldFinance.can_afford(repo.organisation_balance(buyer.id), fee, salary) and repo.transaction(func() -> bool:
		return withdraw(repo, buyer.id, player.id) and _put(repo, player, buyer.id, CareerHumanContracts.KIND_TRANSFER, salary, CareerOffers.CONTRACT_YEARS.x, fee, day + CareerOffers.OPEN_DAYS) \
			and repo.deals.move_on(str(deal["id"]), "done", fee, day, "They may talk to the player"))
	return ManagerDeals.said(ok, false, "%s may talk to %s, who decides." % [buyer.name, player.nickname] if ok else "The move can no longer happen.")


static func _put(repo: CareerRepository, player: CareerRecords.PlayerRecord, org_id: String, kind: String, salary: int, years: int, fee: int, last_day: int) -> bool:
	var day := repo.current_day()
	var contract := repo.active_contract(player.id)
	var role := contract.role if kind == CareerHumanContracts.KIND_RENEWAL else player.preferred_role
	var expires := maxi(mini(day + CareerOffers.OPEN_DAYS, last_day), day)
	return repo.insert_offer({"id": Ids.generate("ofr"), "player_id": player.id, "organisation_id": org_id, "kind": kind, "role": String(role),
			"monthly_salary": salary, "years": years, "created_day": day, "expires_day": expires, "fee": fee}) \
		and repo.add_news(day, WorldSimulation.NEWS_OFFER, WorldSimulation.HEADLINE, "%s offer you %s: %d year%s at %s a month. Answer from Home." % [
			repo.get_organisation(org_id).name, "a new contract" if kind == CareerHumanContracts.KIND_RENEWAL else "a contract", years, "" if years == 1 else "s",
			CareerCatalog.format_money(salary)], player.id, org_id, player.id)


## Takes an unanswered contract offer back.
static func withdraw(repo: CareerRepository, org_id: String, player_id: String) -> bool:
	var offer := open_offer(repo, org_id, player_id)
	return offer.is_empty() or str(offer["kind"]) == CareerOffers.KIND_TRIAL or repo.set_offer_status(str(offer["id"]), "withdrawn", repo.current_day())


## The manager a player's offer came from, or "" when it is the world's.
static func behind(repo: CareerRepository, offer: Dictionary) -> String:
	var org_id := str(offer["organisation_id"])
	return "" if repo.deals.open_for(org_id, str(offer["player_id"])).is_empty() else repo.manager.manager_of(org_id)


## The player asks a friend for [param salary]. Returns {ok, message}; the friend decides.
static func ask_salary(repo: CareerRepository, offer: Dictionary, salary: int) -> Dictionary:
	var ok := repo.transaction(func() -> bool:
		return repo.set_offer_salary(str(offer["id"]), int(offer["monthly_salary"])) and tell_manager(repo, offer, "%s asks for %s a month instead of %s." % [
			repo.get_player(str(offer["player_id"])).nickname, CareerCatalog.format_money(salary), CareerCatalog.format_money(int(offer["monthly_salary"]))]))
	return {"ok": false, "message": "You asked for %s a month. Their manager can make you a new offer; this one stays open." % CareerCatalog.format_money(salary) if ok
		else "Could not record the talks."}


static func tell_manager(repo: CareerRepository, offer: Dictionary, headline: String) -> bool:
	var human := behind(repo, offer)
	return human.is_empty() or repo.add_news(repo.current_day(), WorldSimulation.NEWS_OFFER, WorldSimulation.HEADLINE, headline, str(offer["player_id"]),
		str(offer["organisation_id"]), human)


## The player signed: the talks behind the offer are over.
static func close(repo: CareerRepository, offer: Dictionary) -> bool:
	var deal := repo.deals.open_for(str(offer["organisation_id"]), str(offer["player_id"]))
	if deal.is_empty():
		return true
	var years := int(offer["years"])
	return tell_manager(repo, offer, "%s signs." % deal["nickname"]) and repo.deals.unwatch(str(offer["organisation_id"]), str(offer["player_id"])) \
		and repo.deals.move_on(str(deal["id"]), "done", int(deal["fee"]), repo.current_day(), "%s a month for %d year%s" % [
			CareerCatalog.format_money(int(offer["monthly_salary"])), years, "" if years == 1 else "s"])
