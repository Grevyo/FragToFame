class_name OwnAgent
extends RefCounted
## The agent of a human professional. They are the same people who speak for the AI players ([Agents]): each decides
## whom to take on by how well known the player is. A good one gets more out of a club, one with contacts has more
## clubs look, a greedy one keeps a larger share of the pay. The player can have them look for another club behind the
## manager's back, which may come out. An agent earns nothing from someone nobody knows, and leaves.

const FIRST_TERM: int = 90
## Days before another agent asks, and before a client who has faded is let go.
const APPROACH_DAYS: int = 150
const PATIENCE_DAYS: int = 180
## Points of visibility a client may fall below what the agent asks of a new one.
const FADED: float = 12.0
## Share of the salary: at no greed, and for each point of it.
const SHARE: Vector2 = Vector2(0.03, 0.004)
## Points clubs see of a player for each contact, and the daily chance of a bid a contact adds while looking.
const SEEN_PER_CONTACT: float = 0.4
const BID_PER_CONTACT: float = 0.003
## Weekly chance, for each point of greed, that the manager hears of the calls.
const LEAK_PER_GREED: float = 0.008
const LEAK_COST: float = 8.0


static func full_name(agent: Dictionary) -> String:
	return "%s %s" % [agent["first_name"], agent["last_name"]]


static func share(agent: Dictionary) -> float:
	return 0.0 if agent.is_empty() else SHARE.x + SHARE.y * int(agent["greed"])


## What an agent with many clients and a name asks of a new client: visibility, 0-100.
static func bar(agent: Dictionary) -> float:
	return maxf(int(agent["contacts"]) * 1.4 + int(agent["negotiation"]) * 0.4 + minf(float(agent.get("clients", 0)) * 0.3, 6.0) - 22.0, 0.0)


static func takes(agent: Dictionary, visibility: float) -> bool:
	return visibility >= bar(agent)


## Points clubs see of a player beyond what they show themselves.
static func reach(agent: Dictionary) -> float:
	return int(agent.get("contacts", 0)) * SEEN_PER_CONTACT


static func is_looking(repo: CareerRepository, player_id: String) -> bool:
	return bool(repo.standing.agent_talks(player_id).get("looking", 0)) and not repo.market.agent_of(player_id).is_empty()


## What a club ends up offering a human for [param wanted]: whoever talks better moves it.
static func salary(repo: CareerRepository, player_id: String, org_id: String, wanted: int) -> int:
	var leader: Dictionary = ManagerDecisions.leaders(repo).get(org_id, {})
	return Agents.salary(wanted, repo.market.agent_of(player_id), float(leader.get(&"negotiation", 40)))


## Chance that a club gives way in contract talks.
static func talk_chance(repo: CareerRepository, player_id: String, org_id: String) -> float:
	var leader: Dictionary = ManagerDecisions.leaders(repo).get(org_id, {})
	var skill := float(repo.market.agent_of(player_id).get("negotiation", 35))
	return clampf(0.45 + (skill - float(leader.get(&"negotiation", 40))) / 100.0, 0.1, 0.9)


# --- What the player decides -----------------------------------------------------------------------

## Signs with an agent. "" or why not.
static func hire(repo: CareerRepository, player_id: String, agent_id: String) -> String:
	var agent: Dictionary = repo.market.agents().get(agent_id, {})
	if agent.is_empty() or repo.human_profile(player_id).is_empty():
		return "This agent is not available."
	var bound := bound_until(repo, player_id)
	if bound > repo.current_day():
		return "You are with your agent until %s." % GameDate.format(bound)
	if str(repo.market.agent_of(player_id).get("id", "")) == agent_id:
		return "They are your agent already."
	if not takes(agent, CareerOffers.own_visibility(repo, player_id)):
		return "%s wants to see more of you first." % full_name(agent)
	var day := repo.current_day()
	return "" if repo.transaction(func() -> bool:
		return repo.market.set_agent(player_id, agent_id, day) and repo.standing.set_looking(player_id, false) and repo.add_news(day, WorldSimulation.NEWS_CONTRACT,
			WorldSimulation.MINOR, "%s now speaks for you, for %.1f%% of your salary." % [full_name(agent), share(agent) * 100.0], player_id, "", player_id)) else "That could not be saved."


## The day until which a player has to stay with their agent (0 without one).
static func bound_until(repo: CareerRepository, player_id: String) -> int:
	var since := repo.market.agent_since(player_id)
	return since + FIRST_TERM if since >= 0 else 0


static func dismiss(repo: CareerRepository, player_id: String) -> String:
	if repo.market.agent_of(player_id).is_empty():
		return "You have no agent."
	var bound := bound_until(repo, player_id)
	if bound > repo.current_day():
		return "You are with your agent until %s." % GameDate.format(bound)
	return "" if repo.transaction(func() -> bool:
		return repo.market.drop_agent(player_id) and repo.standing.set_looking(player_id, false)) else "That could not be saved."


static func set_looking(repo: CareerRepository, player_id: String, looking: bool) -> String:
	if repo.market.agent_of(player_id).is_empty():
		return "You have no agent."
	if looking and repo.active_contract(player_id) == null:
		return "They look for a club for you anyway."
	if looking and repo.market.loans().has(player_id):
		return "You are on loan. Wait until you are back."
	return "" if repo.standing.set_looking(player_id, looking) else "That could not be saved."


# --- What the agent does ---------------------------------------------------------------------------

static func daily(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	var monday := GameDate.weekday(day) == 0
	var first := GameDate.month_and_day(day).y == 1
	if not monday and not first:
		return true
	for human: CareerRecords.PlayerRecord in repo.human_players():
		if human.status != "active":
			continue
		var agent := repo.market.agent_of(human.id)
		if first and not (_approach(repo, human.id, day, rng) if agent.is_empty() else _review(repo, human.id, agent, day)):
			return false
		if monday and not agent.is_empty() and is_looking(repo, human.id) and rng.randf() < int(agent["greed"]) * LEAK_PER_GREED \
				and not OwnManager.heard_of_calls(repo, human.id, day):
			return false
	return true


## Someone who makes a name for themselves is asked by the best agent who would have them.
static func _approach(repo: CareerRepository, player_id: String, day: int, rng: RandomNumberGenerator) -> bool:
	var talks := repo.standing.agent_talks(player_id)
	if int(talks.get("approached_day", -1)) >= 0 and day - int(talks["approached_day"]) < APPROACH_DAYS:
		return true
	var seen := CareerOffers.own_visibility(repo, player_id)
	var best: Dictionary = {}
	var highest := 0.0
	for agent: Dictionary in repo.market.agents().values():
		var worth := bar(agent) + rng.randf_range(0.0, 4.0)
		if takes(agent, seen) and worth > highest:
			best = agent
			highest = worth
	return best.is_empty() or (repo.standing.set_approached(player_id, str(best["id"]), day) and repo.add_news(day, WorldSimulation.NEWS_OFFER, WorldSimulation.HEADLINE,
		"%s would like to be your agent, for %.1f%% of your salary. Answer on My Agent." % [full_name(best), share(best) * 100.0], player_id, "", player_id))


static func _review(repo: CareerRepository, player_id: String, agent: Dictionary, day: int) -> bool:
	if day - repo.market.agent_since(player_id) < PATIENCE_DAYS or CareerOffers.own_visibility(repo, player_id) + FADED >= bar(agent):
		return true
	return repo.market.drop_agent(player_id) and repo.standing.set_looking(player_id, false) and repo.add_news(day, WorldSimulation.NEWS_CONTRACT, WorldSimulation.HEADLINE,
		"%s no longer speaks for you: too little is heard of you lately." % full_name(agent), player_id, "", player_id)
