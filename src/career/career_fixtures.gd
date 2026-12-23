class_name CareerFixtures
extends RefCounted
## Schedules amateur fixtures and resolves every career fixture (amateur matches, trials from
## [CareerOffers] and league series maps from [CareerLeagueMatches]). The FPS runtime receives
## only a MatchSetup and returns a MatchResult. Result publication and calendar advancement are
## atomic; a map that does not decide its series keeps the day for the next map.

const COMPETITION: String = "Amateur Matchmaking"
const MAX_ROUNDS: int = 5
const TEAM_SIZE: int = 5


## Keep the pending fixture and its original roster until the player completes it.
## [param party]: who queues with the player ([MatchLobby]). [param company]: the humans who are here.
static func schedule(repo: CareerRepository, player_id: String, map_id: String, party: Array[String] = [], company: Array[String] = []) -> String:
	if repo.pending_fixture(player_id) != null:
		return ""
	var human := repo.get_player(player_id)
	if human == null or not human.is_human or human.status != "active":
		return "An active career player is required to schedule a fixture."
	var problem := MatchLobby.problem(repo, player_id, party, company)
	if not problem.is_empty():
		return problem
	var setup := _amateur_setup(repo, human, map_id, party)
	if setup == null:
		return "The world database needs an opposing organisation with five AI starters."
	var fixture := CareerFixture.new()
	fixture.player_id = player_id
	fixture.scheduled_day = repo.current_day()
	fixture.setup = setup
	if repo.insert_fixture(fixture) or repo.pending_fixture(player_id) != null:
		return ""
	return "Could not schedule the fixture."


## [param allow_simulated]: accept a [constant MatchResult.SOURCE_SIMULATION] result (the
## development "simulate match" option, [CareerMatchSimulator]). [param day_ends]: a finished match moves
## the world to the next day; not while friends are here, who may have a match of their own to play.
## [param simulated_rating]: how the player did in a simulated match (it has no statistics), for a trial's verdict.
static func record_result(repo: CareerRepository, player_id: String, result: MatchResult,
		allow_simulated: bool = false, day_ends: bool = true, simulated_rating: float = -1.0) -> String:
	if result == null:
		return "Missing match result."
	var problem := result.validate()
	if not problem.is_empty():
		return problem
	var simulated := allow_simulated and result.source == MatchResult.SOURCE_SIMULATION
	if result.source != MatchResult.SOURCE_FPS_RUNTIME and not simulated:
		return "A played FPS match is required for this fixture."

	var rejected: Array[String] = []
	var stored := repo.transaction(func() -> bool:
		var fixture := repo.fixture_by_id(result.fixture_id)
		if fixture == null or fixture.player_id != player_id:
			rejected.append("This result does not belong to your career fixture.")
			return false
		if result.map_id != fixture.setup.map_id:
			rejected.append("The result map does not match the fixture.")
			return false
		var rules := MatchRules.competitive(fixture.setup.max_rounds)
		rules.overtime_max_rounds = fixture.setup.overtime_rounds
		var target := rules.winning_score(mini(result.home_score, result.away_score))
		if maxi(result.home_score, result.away_score) != target:
			rejected.append("The score does not complete this fixture's match format.")
			return false
		if fixture.result != null:
			if fixture.result.same_outcome_as(result):
				return true
			rejected.append("This fixture already has a different final score.")
			return false
		var totals: Dictionary[String, Dictionary] = {}
		if not result.events.is_empty():
			totals = MatchStatistics.calculate(result)
			if totals.is_empty() or not _covers_lineups(fixture.setup, totals):
				rejected.append("The match statistics do not match the scheduled fixture.")
				return false
		if not repo.store_fixture_result(result):
			return false
		if not totals.is_empty() and not repo.store_fixture_statistics(fixture, result, totals):
			return false
		# Simulated (dev) matches count for ELO and reputation too (owner, 2026-11-17); with no
		# telemetry they move no opinions.
		if fixture.setup.competition == COMPETITION and (not totals.is_empty() or simulated):
			for member: Dictionary in fixture.setup.home_lineup:
				var id := str(member["player_id"])
				if repo.human_profile(id).is_empty():
					continue
				if not CareerDevelopment.apply_amateur_result(repo, fixture, result, totals.get(id, {}) as Dictionary, id):
					return false
			if not MatchLobby.remember(repo, fixture, result, totals):
				return false
		var series_map := repo.series_map_for_fixture(fixture.setup.fixture_id)
		if not series_map.is_empty():
			var finished: Array[bool] = []
			if not CareerLeagueMatches.record_map(repo, fixture, series_map, finished):
				return false
			if not finished[0]:
				return true  # The next map of the series is played the same day.
		var trial := repo.offer_for_fixture(fixture.setup.fixture_id)
		if not trial.is_empty() and not CareerOffers.apply_trial_result(repo, trial, result,
				totals.get(player_id, {}) as Dictionary, simulated_rating):
			return false
		# Days passed while playing resolve their other series and new seasons too.
		return not day_ends or CareerCalendar.advance_to(repo, maxi(repo.current_day(), fixture.scheduled_day + 1)))
	if stored:
		return ""
	return rejected[0] if not rejected.is_empty() else "Could not save the result. Try again from the Career Hub."


static func _covers_lineups(setup: MatchSetup, totals: Dictionary[String, Dictionary]) -> bool:
	for lineup: Array[Dictionary] in [setup.home_lineup, setup.away_lineup]:
		for player: Dictionary in lineup:
			if not totals.has(str(player["player_id"])):
				return false
	return true


## The player, whoever they bring, and people of their level.
static func _amateur_setup(repo: CareerRepository, human: CareerRecords.PlayerRecord, map_id: String, party: Array[String]) -> MatchSetup:
	var setup := MatchSetup.new()
	setup.fixture_id = Ids.generate("fix")
	setup.competition = COMPETITION
	setup.home_team_id = "mix_" + human.id
	setup.home_team_name = "Amateur Mix" if party.is_empty() else "%s's lobby" % human.nickname
	setup.max_rounds = MAX_ROUNDS
	setup.map_id = map_id
	setup.home_lineup.append(repo.match_player(human.id, human.nickname, human.preferred_role, true))
	for id: String in party:
		setup.home_lineup.append(_party_member(repo, id))
	var dice := RandomNumberGenerator.new()
	dice.randomize()
	if not AmateurMatches.fill(repo, setup, human.id, dice) and not _against_club(repo, setup, repo.human_club(human.id)):
		return null
	CareerMatches.dress(repo, setup)
	return setup


static func _party_member(repo: CareerRepository, id: String) -> Dictionary:
	var amateur := repo.world.amateur(id)
	if not amateur.is_empty():
		return AmateurMatches.member_of(repo, amateur.merged({"amateur": true}))
	var player := repo.get_player(id)
	var member := repo.match_player(id, player.nickname, player.preferred_role, false)
	if player.is_human:
		CareerMatches.play_for(repo, member)
	return member


## A world with too few people for the queue: one of the lowest clubs is the opponent.
static func _against_club(repo: CareerRepository, setup: MatchSetup, own_id: String) -> bool:
	var organisations := repo.organisations()
	organisations.reverse()
	var candidates: Array[CareerRecords.OrganisationRecord] = []
	var lineups: Array[Array] = []
	var party: Array = setup.home_lineup.map(func(member: Dictionary) -> String: return str(member["player_id"]))
	for entry: Dictionary in organisations:
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if not candidates.is_empty() and org.tier < candidates[0].tier:
			break
		if org.id == own_id or int(entry["roster_size"]) < TEAM_SIZE:
			continue
		var lineup := repo.lineup(org.id, TEAM_SIZE)
		if lineup.size() == TEAM_SIZE and lineup.all(func(p: Dictionary) -> bool: return not bool(p["is_human"]) and not party.has(str(p["player_id"]))):
			candidates.append(org)
			lineups.append(lineup)
	if candidates.is_empty():
		return false
	var index := repo.fixture_count(str(party[0])) % candidates.size()
	setup.away_team_id = candidates[index].id
	setup.away_team_name = candidates[index].name
	setup.away_lineup.assign(lineups[index])
	for found: Dictionary in repo.search_players({"free_agents": true, "ai_only": true, "limit": TEAM_SIZE * 2}):
		if setup.home_lineup.size() < TEAM_SIZE and not party.has(str(found["id"])):
			setup.home_lineup.append(repo.match_player(str(found["id"]), str(found["nickname"]), StringName(str(found["preferred_role"])), false))
	return setup.home_lineup.size() == TEAM_SIZE
