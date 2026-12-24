class_name Buyouts
extends RefCounted
## Buy-out clauses: a sum in a contract for which any club may take the player, whether their own club likes it or not. The ambitious ask for
## one, a club that is sure of itself does not give it, and a manager can offer one to get a player for less money.
## A new contract is a new agreement: the old clause goes with the old contract.

## A clause is never cheaper than this share of what the player goes for.
const LEAST: float = 0.8
## What a manager can offer, as times of what the player usually goes for.
const CHOICES: Array[float] = [0.0, 1.0, 1.5, 2.0, 3.0]


## What somebody usually goes for at the start of a contract of [param years].
static func value(repo: CareerRepository, player_id: String, day: int, years: int) -> int:
	return WorldFinance.transfer_fee(repo.perceived_rating(player_id), repo.get_player(player_id).age(day), years * GameDate.DAYS_PER_YEAR)


## A sum as it is written into a contract. Pure.
static func written(worth: int, times: float) -> int:
	return maxi(roundi(worth * times / 5000.0) * 5000, 5000)


## Chance that a clause comes into a contract of the world: [param gap] is how much better known the player is than the club, [param agent]
## and [param club] how well the two sides bargain (0-100, no agent 30). Pure.
static func chance(ambition: int, loyalty: int, gap: int, agent: float, club: float) -> float:
	return clampf(0.25 + (ambition - 10) * 0.05 - (loyalty - 10) * 0.02 + gap / 100.0 + (agent - club) / 200.0, 0.0, 0.7)


## How many times their value stands in it: a good bargainer on the club's side makes it dear. Pure.
static func times(agent: float, club: float, ambition: int) -> float:
	return clampf(1.9 + (club - agent) / 60.0 - (ambition - 10) * 0.05, 1.1, 3.0)


## After a club of the world has signed or renewed somebody.
static func agree(repo: CareerRepository, player_id: String, org_id: String, years: int, day: int, rng: RandomNumberGenerator) -> bool:
	var person := repo.person(player_id)
	if person.is_empty():
		return true
	var agent := float(repo.market.agent_of(player_id).get("negotiation", 30))
	var club := float((ManagerDecisions.leaders(repo).get(org_id, {}) as Dictionary).get(&"negotiation", 40))
	var ambition := int(person["ambition"])
	if rng.randf() >= chance(ambition, int(person["loyalty"]), repo.reputation(player_id) - repo.organisation_reputation(org_id), agent, club):
		return true
	return put(repo, player_id, written(value(repo, player_id, day, years), times(agent, club, ambition)))


## Writes [param amount] into the contract somebody has now (0 = no clause).
static func put(repo: CareerRepository, player_id: String, amount: int) -> bool:
	var contract := repo.active_contract(player_id)
	return amount <= 0 or (contract != null and repo.market.set_buyout(contract.id, amount))


## Share of the salary somebody lets go for a clause of [param amount]: worth most to the ambitious, and little when it is out of reach. Pure.
static func worth_to(ambition: int, amount: int, worth: int) -> float:
	if amount <= 0:
		return 0.0
	return clampf(float(worth) / amount, 0.0, 1.0) * clampf((ambition - 4) / 16.0, 0.0, 1.0) * 0.15


## Whether a buyer would rather pay the clause than bargain. Pure.
static func tempting(clause: int, fee: int) -> bool:
	return clause > 0 and clause <= fee * 1.25


## Whether a buyer whose bid was turned down pays the clause of [param clause] after all. Pure.
static func after_a_no(clause: int, fee: int) -> bool:
	return clause > 0 and clause <= fee * 2


## A human professional asks for one instead of more money. Returns {ok, message}.
static func ask(repo: CareerRepository, player_id: String, offer_id: String, rng: RandomNumberGenerator = null) -> Dictionary:
	var found := repo.offer(offer_id)
	if found.is_empty() or str(found["player_id"]) != player_id or str(found["status"]) != "pending" \
			or [CareerOffers.KIND_TRIAL, CareerOffers.KIND_LOAN].has(str(found["kind"])):
		return {"ok": false, "message": "There is no open contract offer to discuss."}
	if int(found["negotiated"]) == 1:
		return {"ok": false, "message": "%s have already given their final offer." % found["org_name"]}
	if not FriendDeals.behind(repo, found).is_empty():
		return {"ok": false, "message": "Talk to their manager yourself."}
	var dice := rng
	if dice == null:
		dice = RandomNumberGenerator.new()
		dice.randomize()
	var org_id := str(found["organisation_id"])
	var agent := float(repo.market.agent_of(player_id).get("negotiation", 35))
	var club := float((ManagerDecisions.leaders(repo).get(org_id, {}) as Dictionary).get(&"negotiation", 40))
	# A club that is bigger than the player does not need to agree.
	var odds := clampf(OwnAgent.talk_chance(repo, player_id, org_id) + (repo.reputation(player_id) - repo.organisation_reputation(org_id)) / 120.0, 0.05, 0.9)
	var agrees := dice.randf() < odds
	var amount := written(value(repo, player_id, repo.current_day(), int(found["years"])), times(agent, club, 10)) if agrees else 0
	if not repo.market.set_offer_buyout(offer_id, amount):
		return {"ok": false, "message": "Could not record the talks."}
	return {"ok": agrees, "message": "%s write a buy-out of %s into the contract." % [found["org_name"], CareerCatalog.format_money(amount)] if agrees
		else "%s will not have a buy-out clause. The offer stands." % found["org_name"]}
