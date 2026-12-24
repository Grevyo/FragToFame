class_name CareerFixtures
extends RefCounted
## Schedules amateur fixtures and resolves every career fixture (amateur matches, trials from
## [CareerOffers] and league series maps from [CareerLeagueMatches]). The FPS runtime receives
## only a MatchSetup and returns a MatchResult. Result publication and calendar advancement are
## atomic; a map that does not decide its series keeps the day for the next map.

const COMPETITION: String = "Amateur Matchmaking"
const MAX_ROUNDS: int = 5
const TEAM_SIZE: int = 5
## People queue between these times of day. Finding a match takes a few minutes, and nobody starts one with less
## than this left before the next match they have to play.
const QUEUE_HOURS: Vector2i = Vector2i(9 * 60, 23 * 60)
const QUEUE_MINUTES: int = 5
const TIME_NEEDED: int = 45
## A match can be started this long before its time.
const EARLY: int = 15


## Keep the pending fixture and its original roster until the player completes it.
## [param party]: who queues with the player ([MatchLobby]). [param company]: the humans who are here.
static func schedule(repo: CareerRepository, player_id: String, map_id: String, party: Array[String] = [], company: Array[String] = []) -> String:
	if repo.pending_fixtures(player_id).any(func(booked: CareerFixture) -> bool: return booked.setup.competition == COMPETITION):
		return ""
	var human := repo.get_player(player_id)
	if human == null or not human.is_human or human.status != "active":
		return "An active career player is required to schedule a fixture."
	var problem := queue_problem(repo, player_id)
	if problem.is_empty():
		problem = MatchLobby.problem(repo, player_id, party, company)
	if not problem.is_empty():
		return problem
	var setup := _amateur_setup(repo, human, map_id, party)
	if setup == null:
		return "The world database needs an opposing organisation with five AI starters."
	var fixture := CareerFixture.new()
	fixture.player_id = player_id
	fixture.scheduled_day = repo.current_day()
	fixture.kick_off = free_from(repo, player_id) + QUEUE_MINUTES
	fixture.setup = setup
	return "" if repo.insert_fixture(fixture) else "Could not schedule the fixture."


## The minute from which [param player_id] has time today. With friends in the career the clock waits for everyone, so
## somebody's last match may end after it.
static func free_from(repo: CareerRepository, player_id: String) -> int:
	var now := repo.now()
	var free := now
	for fixture: CareerFixture in repo.fixtures(player_id):
		if fixture.result != null and fixture.scheduled_day == now.x:
			var over := MatchTimes.end_of(Vector2i(now.x, fixture.kick_off), fixture.result.home_score + fixture.result.away_score)
			free = over if over > free else free
	return free.y if free.x == now.x else GameDate.MINUTES_PER_DAY


## Why [param player_id] cannot queue now, or "": it is night, or their next match is too near.
static func queue_problem(repo: CareerRepository, player_id: String) -> String:
	var clock := free_from(repo, player_id)
	if clock < QUEUE_HOURS.x or clock >= QUEUE_HOURS.y:
		return "Hardly anybody is online now. The queue is busy from %s to %s." % [GameDate.clock(QUEUE_HOURS.x), GameDate.clock(QUEUE_HOURS.y)]
	var today := repo.current_day()
	var next := -1
	for booked: CareerFixture in repo.pending_fixtures(player_id):
		if booked.scheduled_day <= today:
			next = booked.kick_off if next < 0 else mini(next, booked.kick_off)
	var series := team_match_today(repo, player_id)
	if not series.is_empty() and next < 0:
		next = int(series["kick_off"])
	return "" if next < 0 or next - clock >= TIME_NEEDED else "Your match starts at %s. There is no time for another one before it." % GameDate.clock(next)


## The series [param player_id] plays with their club later today, or {}.
static func team_match_today(repo: CareerRepository, player_id: String) -> Dictionary:
	var club := repo.human_club(player_id)
	if club.is_empty() or not repo.organisation_has_human_starter(club):
		return {}
	var series := repo.manager.series_on(club, repo.current_day())
	return series if not series.is_empty() and series["home_maps"] == null else {}


## Whether it is time for [param fixture].
static func can_start(repo: CareerRepository, fixture: CareerFixture) -> bool:
	var now := repo.now()
	return Vector2i(fixture.scheduled_day, fixture.kick_off) <= Vector2i(now.x, now.y + EARLY)


## [param allow_simulated]: accept a [constant MatchResult.SOURCE_SIMULATION] result (the
## development "simulate match" option, [CareerMatchSimulator]). [param time_passes]: the clock moves
## on by the length of the match; not while friends are here, who may have a match of their own to play.
## [param simulated_rating]: how the player did in a simulated match (it has no statistics), for a trial's verdict.
static func record_result(repo: CareerRepository, player_id: String, result: MatchResult,
		allow_simulated: bool = false, time_passes: bool = true, simulated_rating: float = -1.0) -> String:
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
		var start := Vector2i(fixture.scheduled_day, fixture.kick_off)
		var now := repo.now()
		var over := MatchTimes.end_of(now if now > start else start, result.home_score + result.away_score)
		var series_map := repo.series_map_for_fixture(fixture.setup.fixture_id)
		var last := Vector2i(fixture.scheduled_day, GameDate.MINUTES_PER_DAY - 1)
		var cup_map := repo.nations.map_of(fixture.setup.fixture_id)
		if not (series_map.is_empty() and cup_map.is_empty()) and over > last:
			over = last  # The whole series belongs to its day.
		# What happens elsewhere in the meantime happens first, so what follows is told when the match is over.
		if time_passes and not CareerCalendar.advance_until(repo, over):
			return false
		var break_ends := mini(over.y + MatchTimes.MAP_BREAK, last.y)
		if not cup_map.is_empty() and not NationsCup.record_map(repo, fixture, cup_map, result, break_ends if time_passes else fixture.kick_off):
			return false
		if not series_map.is_empty():
			var finished: Array[bool] = []
			if not CareerLeagueMatches.record_map(repo, fixture, series_map, finished, true, break_ends if time_passes else fixture.kick_off):
				return false
		var trial := repo.offer_for_fixture(fixture.setup.fixture_id)
		return trial.is_empty() or CareerOffers.apply_trial_result(repo, trial, result,
			totals.get(player_id, {}) as Dictionary, simulated_rating))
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
