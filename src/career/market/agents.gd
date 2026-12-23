class_name Agents
extends RefCounted
## The people who speak for players. A good negotiator gets a client more than the club meant to pay,
## a greedy one takes a larger cut from the club for it, and one with many contacts lets other clubs
## know when a client wants to leave, usually making them sound better than they are.

const COUNT: int = 26
## A salary moves by this share for each point the better negotiator is ahead.
const PER_POINT: float = 0.004
const SWING: Vector2 = Vector2(0.8, 1.3)
## An agent's cut in months of the salary, for each point of greed.
const CUT_PER_GREED: float = 0.12
## Points a greedy agent (20) adds when describing a client.
const PRAISE: float = 7.0
## What a club believes after a call, and how many clubs an agent with every contact reaches a week.
const CALL_CONFIDENCE: float = 22.0
const CALLS: float = 4.0


## A career's first day: the agents, and who represents whom.
static func ensure(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	if not repo.market.agents().is_empty():
		return true
	for i: int in COUNT:
		var agent := PersonDrafts.identity(rng, PersonDrafts.region(rng))
		agent.merge({"id": Ids.seeded("agt", rng), "negotiation": clampi(roundi(rng.randfn(55.0, 14.0)), 15, 95),
			"greed": PersonDrafts.quality(rng), "contacts": PersonDrafts.quality(rng)})
		if not repo.market.insert_agent(agent):
			return false
	return _sign_clients(repo, day, rng, true)


## Monthly: players who have made a name find an agent.
static func monthly(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	return _sign_clients(repo, day, rng, false)


static func _sign_clients(repo: CareerRepository, day: int, rng: RandomNumberGenerator, first: bool) -> bool:
	var agents: Array = repo.market.agents().values()
	if agents.is_empty():
		return true
	for player: Dictionary in repo.market.players_without_agent():
		var known := clampf(int(player["reputation"]) / 60.0, 0.05, 0.95)
		if rng.randf() >= (known if first else known * 0.25):
			continue
		var best: Dictionary = {}
		var best_score := -INF
		for agent: Dictionary in agents:
			var score := int(agent["contacts"]) + int(agent["negotiation"]) * 0.1 - int(agent["clients"]) * 0.6 + rng.randf_range(0.0, 10.0) \
				+ (6.0 if CareerCatalog.nation_region(str(agent["nation_id"])) == CareerCatalog.nation_region(str(player["nation_id"])) else 0.0)
			if score > best_score:
				best_score = score
				best = agent
		best["clients"] = int(best["clients"]) + 1
		if not repo.market.set_agent(str(player["id"]), str(best["id"]), day):
			return false
	return true


## The salary agreed when [param agent] ({} = nobody) talks to a club whose negotiator has [param club_skill].
static func salary(wanted: int, agent: Dictionary, club_skill: float) -> int:
	var skill := float(agent.get("negotiation", 35))
	return roundi(wanted * clampf(1.0 + (skill - club_skill) * PER_POINT, SWING.x, SWING.y) / 50.0) * 50


## What the club pays the agent once for a contract at [param monthly].
static func cut(monthly: int, agent: Dictionary) -> int:
	return 0 if agent.is_empty() else roundi(monthly * int(agent["greed"]) * CUT_PER_GREED / 50.0) * 50


## Mondays: agents call clubs about clients who want to leave.
static func weekly(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	if GameDate.weekday(day) != 0:
		return true
	var clubs := repo.organisations()
	for client: Dictionary in repo.market.restless_clients():
		var player_id := str(client["player_id"])
		var said := clampf(repo.perceived_rating(player_id) + int(client["greed"]) / 20.0 * PRAISE, 1.0, 99.0)
		for call_number: int in WorldSimulation.stochastic_round(CALLS * int(client["contacts"]) / 20.0, rng):
			var org := clubs[rng.randi() % clubs.size()]["organisation"] as CareerRecords.OrganisationRecord
			if org.id == str(client["organisation_id"]):
				continue
			var before := repo.db.row("SELECT * FROM club_report WHERE organisation_id = ? AND player_id = ?;", [org.id, player_id])
			# Those who have seen for themselves do not need to be told.
			if float(before.get("confidence", 0.0)) < CALL_CONFIDENCE and not repo.market.set_report(org.id, player_id, said, CALL_CONFIDENCE, day):
				return false
	return true
