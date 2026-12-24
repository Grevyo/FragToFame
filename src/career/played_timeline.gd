class_name PlayedTimeline
extends RefCounted
## A match played in the FPS as a round-by-round story, in the form simulated maps have ([MatchTimeline]), made from its recorded events.


## The story of a career fixture, or {} when it was not played in the FPS.
static func of(repo: CareerRepository, fixture_id: String) -> Dictionary:
	var fixture := repo.fixture_by_id(fixture_id)
	if fixture == null or fixture.result == null:
		return {}
	var events := repo.fixture_events(fixture_id)
	if events.is_empty():
		return {}
	return build(fixture.setup, fixture.result, events)


static func build(setup: MatchSetup, result: MatchResult, events: Array[Dictionary]) -> Dictionary:
	var counted := MatchResult.create(setup.fixture_id, result.home_score, result.away_score, MatchResult.SOURCE_FPS_RUNTIME)
	counted.events = events
	var stats := MatchStatistics.calculate(counted)
	if stats.is_empty():
		return {}
	for id: String in stats:
		stats[id]["rating"] = MatchStatistics.rating(stats[id])
	var teams: Array[MatchEngine.SimTeam] = []
	for side: Array in [[setup.home_team_id, setup.home_team_name, setup.home_lineup], [setup.away_team_id, setup.away_team_name, setup.away_lineup]]:
		var team := MatchEngine.SimTeam.new()
		team.id = str(side[0])
		team.name = str(side[1])
		for member: Dictionary in side[2]:
			var player := MatchEngine.SimPlayer.new()
			player.id = str(member["player_id"])
			player.name = str(member.get("name", player.id))
			team.players.append(player)
		teams.append(team)
	# The FPS names the attacking team by id and counts the buying time; a story starts when the round does.
	var freeze := float(((events[0] as Dictionary).get("rules", {}) as Dictionary).get("freeze_time", 0.0))
	var told: Array[Dictionary] = []
	for event: Dictionary in events:
		if str(event.get("type", "")) == "round_started":
			var start := event.duplicate()
			start["attack_team"] = 0 if str(event.get("attack", "")) == setup.home_team_id else 1
			start["t"] = float(event.get("t", 0.0)) + freeze
			told.append(start)
		else:
			told.append(event)
	return MatchTimeline.build(setup.map_id, teams, told, [] as Array[Dictionary], stats)
