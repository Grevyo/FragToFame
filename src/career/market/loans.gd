class_name Loans
extends RefCounted
## Young players who do not play go where they will: on market days in a window a club may lend one
## from its bench to a smaller club that would start them. The host pays what it can of the wage and
## the owner the rest. The player comes home when the loan is over, or as soon as the host lets
## them go. Only AI players are lent for now, and never to or from a human manager's club.

const OLDEST: int = 22
## A player with a larger share of the team's maps than this is needed at home.
const PLAYS_ENOUGH: float = 0.3
const SHARE_DAYS: int = 60
const LENGTH: Vector2i = Vector2i(130, 180)
## Contract left after the loan, at least.
const LEFT_AFTER: int = 60
## Chance on a market day that a club with a willing player asks around.
const ASK_CHANCE: float = 0.35
## How much better than its weakest starter the host must think them.
const HOST_MARGIN: float = 1.0


## Daily, before contracts: loans that are over, or that the host cut short.
static func settle(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	var open := repo.market.loans()
	for player_id: String in open:
		var loan := open[player_id]
		var current := repo.active_contract(player_id)
		var there := current != null and current.id == str(loan["contract_id"])
		if there and int(loan["until_day"]) > day:
			continue
		if not repo.market.end_loan(str(loan["id"])) or (there and not repo.end_contract(current.id, "expired", day)):
			return false
		var player := repo.get_player(player_id)
		var parent := repo.get_organisation(str(loan["parent_id"]))
		if (current != null and not there) or player == null or player.status != "active" or parent == null or not parent.active \
				or int(loan["parent_end_day"]) <= day + 1:
			continue
		var back := _contract(player_id, parent.id, StringName(str(loan["parent_role"])), true, int(loan["parent_salary"]), day, int(loan["parent_end_day"]), rng)
		if not repo.sign_contract(back) or not repo.add_news(day, WorldSimulation.NEWS_LOAN, WorldSimulation.MINOR,
				"%s returns to %s from a loan at %s." % [player.nickname, parent.name, loan["host_name"]], player_id, parent.id):
			return false
	return true


## Market days in a window: who could use a season somewhere else.
static func arrange(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	if not WorldMarket.is_market_day(day) or not WorldMarket.in_window(day):
		return true
	var known := repo.market.reports()
	var in_charge := ManagerDecisions.leaders(repo)
	var clubs := repo.organisations()
	var human := repo.manager.clubs()
	var lent := repo.market.loans()
	var promised := repo.market.promises()
	for entry: Dictionary in clubs:
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if org.tier == 4 or human.has(org.id):
			continue
		var squad := repo.roster(org.id)
		if squad.size() <= CareerFixtures.TEAM_SIZE:
			continue
		for member: Dictionary in squad:
			var player := member["player"] as CareerRecords.PlayerRecord
			var contract := member["contract"] as CareerRecords.ContractRecord
			if player.is_human or not contract.is_substitute or lent.has(player.id) or promised.has(player.id) or player.age(day) > OLDEST \
					or contract.end_day - day < LENGTH.y + LEFT_AFTER or rng.randf() >= ASK_CHANCE \
					or repo.market.share_played(player.id, org.id, day - SHARE_DAYS) > PLAYS_ENOUGH:
				continue
			var host := host_for(repo, clubs, known, in_charge, member, org, day, rng)
			if not host.is_empty() and not lend(repo, member, org, host, day, rng):
				return false
			break
	return true


## The best club below the owner's that would start the player: {org, weakest}, or {}.
static func host_for(repo: CareerRepository, clubs: Array[Dictionary], known: Dictionary[String, Dictionary], in_charge: Dictionary[String, Dictionary],
		member: Dictionary, parent: CareerRecords.OrganisationRecord, day: int, rng: RandomNumberGenerator) -> Dictionary:
	var player := member["player"] as CareerRecords.PlayerRecord
	var human := repo.manager.clubs()
	var best: Dictionary = {}
	var best_score := -INF
	for entry: Dictionary in clubs:
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if org.tier <= parent.tier or human.has(org.id) or repo.organisation_balance(org.id) <= 0:
			continue
		var squad := repo.roster(org.id)
		if squad.size() >= WorldMarket.MAX_SQUAD:
			continue
		var manager: Dictionary = in_charge.get(org.id, {})
		var reports: Dictionary = known.get(org.id, {})
		var seen := ClubKnowledge.view(float(member["rating"]), reports.get(player.id, {})) + ManagerDecisions.taste(player.age(day), manager)
		var weakest: Dictionary = {}
		var lowest := INF
		for other: Dictionary in squad:
			if not (other["contract"] as CareerRecords.ContractRecord).is_substitute and not (other["player"] as CareerRecords.PlayerRecord).is_human \
					and float(other["rating"]) < lowest:
				lowest = float(other["rating"])
				weakest = other
		if weakest.is_empty() or seen < lowest + HOST_MARGIN:
			continue
		# The player's club prefers the best level at which they would still play.
		var score := float(entry["reputation"]) + (4.0 if org.region_id == parent.region_id else 0.0) + rng.randf_range(0.0, 8.0)
		if score > best_score:
			best_score = score
			best = {"org": org, "weakest": weakest}
	return best


static func lend(repo: CareerRepository, member: Dictionary, parent: CareerRecords.OrganisationRecord, host: Dictionary, day: int,
		rng: RandomNumberGenerator) -> bool:
	var player := member["player"] as CareerRecords.PlayerRecord
	var old := member["contract"] as CareerRecords.ContractRecord
	var org := host["org"] as CareerRecords.OrganisationRecord
	var place := (host["weakest"] as Dictionary)["contract"] as CareerRecords.ContractRecord
	var until := day + rng.randi_range(LENGTH.x, LENGTH.y)
	var pays := mini(old.monthly_salary, WorldFinance.affordable_salary(repo.organisation_balance(org.id), WorldMarket.salary_for(org.tier, int(member["rating"])), org.tier))
	var contract := _contract(player.id, org.id, place.role, false, pays, day, until, rng)
	if not repo.end_contract(old.id, "terminated", day) or not repo.set_contract_substitute(place.id, true) \
			or not Memories.remember(repo, place.player_id, "dropped", org.id, day) or not repo.sign_contract(contract):
		return false
	return repo.market.insert_loan({"id": Ids.seeded("lon", rng), "player_id": player.id, "parent_id": parent.id, "host_id": org.id, "contract_id": contract.id,
			"start_day": day, "until_day": until, "parent_role": String(old.role), "parent_salary": old.monthly_salary,
			"parent_share": old.monthly_salary - pays, "parent_end_day": old.end_day}) \
		and repo.add_news(day, WorldSimulation.NEWS_LOAN, WorldSimulation.NOTABLE if parent.tier == 1 else WorldSimulation.MINOR,
			"%s, %d, joins %s on loan from %s until %s." % [player.nickname, player.age(day), org.name, parent.name, GameDate.format(until)], player.id, org.id)


static func _contract(player_id: String, org_id: String, role: StringName, substitute: bool, salary: int, day: int, end_day: int,
		rng: RandomNumberGenerator) -> CareerRecords.ContractRecord:
	var contract := CareerRecords.ContractRecord.new()
	contract.id = Ids.seeded("con", rng)
	contract.player_id = player_id
	contract.organisation_id = org_id
	contract.role = role
	contract.is_substitute = substitute
	contract.monthly_salary = salary
	contract.start_day = day
	contract.end_day = end_day
	return contract
