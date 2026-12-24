class_name MatchNight
extends RefCounted
## The human's match of the day as the town shows it: where it is played, when, who comes along, and what is on at the arena today.
## Facts only; the match itself is started like from any page.

## The team is together this long before kick-off (minutes).
const TOGETHER: int = 120
const BOARD_LINES: int = 8
const THING: StringName = &"match"


## The human's own next match if it is today: {id ("" for a manager), place, title, competition, minute, due}, or {}. A game from the
## matchmaking queue is played at the gaming centre, everything else at the arena.
static func own(session: CareerSession) -> Dictionary:
	var repo := session.repo
	var today := repo.current_day()
	if session.is_manager():
		var series := _team_series(repo, session.club_id(), today)
		if series.is_empty() or repo.manager.played_by_hand(int(series["id"])):
			return {}
		return {"id": "", "place": TownMap.ARENA, "title": "%s vs %s" % [series["home_name"], series["away_name"]], "competition": str(series["competition_name"]), "minute": int(series["kick_off"]), "due": true}
	var booked := repo.pending_fixture(session.human_player_id)
	if booked == null or booked.scheduled_day > today:
		return {}
	return {"id": booked.setup.fixture_id, "place": place_for(booked.setup.competition), "title": "%s vs %s" % [booked.setup.home_team_name, booked.setup.away_team_name],
		"competition": booked.setup.competition, "minute": booked.kick_off if booked.scheduled_day == today else repo.clock(), "due": CareerFixtures.can_start(repo, booked)}


static func place_for(competition: String) -> String:
	return TownMap.GAMING if competition == CareerFixtures.COMPETITION else TownMap.ARENA


## What the way into the match says. Pure.
static func label(match_: Dictionary, manager: bool) -> String:
	if not bool(match_["due"]):
		return "Wait for your match (%s)" % GameDate.clock(int(match_["minute"]))
	return "Lead your team" if manager else "Play your match"


## Whether the club's people are together at the arena now, before today's series.
static func gathers(session: CareerSession) -> bool:
	if session.club_id().is_empty():
		return false
	var series := _team_series(session.repo, session.club_id(), session.repo.current_day())
	return not series.is_empty() and is_together(int(series["kick_off"]), session.repo.clock())


## Pure.
static func is_together(kick_off: int, minute: int) -> bool:
	return minute >= kick_off - TOGETHER and minute <= kick_off + CareerFixtures.EARLY


## Today's series in the world as the arena's board tells them: those still to come first, then results.
static func board(repo: CareerRepository) -> Array[String]:
	var today := repo.current_day()
	var ahead: Array[String] = []
	var over: Array[String] = []
	for series: Dictionary in repo.league_fixtures_between(today, today):
		if series["home_maps"] == null:
			ahead.append("%s   %s vs %s   %s" % [GameDate.clock(int(series["kick_off"])), series["home_name"], series["away_name"], series["competition_name"]])
		else:
			over.append("%s %d–%d %s   %s" % [series["home_name"], int(series["home_maps"]), int(series["away_maps"]), series["away_name"], series["competition_name"]])
	over.reverse()
	return (ahead + over).slice(0, BOARD_LINES)


static func _team_series(repo: CareerRepository, club: String, today: int) -> Dictionary:
	if club.is_empty():
		return {}
	var next := repo.manager.next_series(club, today)
	return next if not next.is_empty() and int(next["scheduled_day"]) == today else {}
