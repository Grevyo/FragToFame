class_name MatchLobby
extends RefCounted
## Who a player can take into the matchmaking queue: friends they made in earlier matches, teammates from their
## club, and the real people who are in the career. The queue fills the places that stay free ([AmateurMatches]).
##
## People remember their matches with the player. Winning together and playing well makes them like the player
## more, and that decides who becomes a friend and who still wants to come. People come and go every few hours,
## most in the evening: matches, injuries and tiredness keep them away, and the dedicated are there more often.

const PLACES: int = CareerFixtures.TEAM_SIZE - 1
## Somebody met is remembered this long.
const REMEMBERED_DAYS: int = 60
## Below this somebody does not want to play with the player.
const DISLIKE: float = -15.0
const TOO_TIRED: float = 75.0
## Somebody stays online or offline this many minutes, and gets ready for a match this long before it.
const SITTING: int = 180
const BEFORE_MATCH: int = 120

## Kinds of people to invite.
const HERE: String = "here"
const FRIEND: String = "friend"
const TEAMMATE: String = "teammate"


# --- Rules (pure) -----------------------------------------------------------------------------

## What a match does to how much somebody likes the player, who played to [param rating] (1.0 is ordinary).
static func felt(together: bool, won: bool, rating: float) -> float:
	if together:
		return (6.0 if won else -3.0) + (rating - 1.0) * 12.0
	return 1.0 + (rating - 1.0) * 6.0


## Whether somebody accepts the player as a friend: [param gap] is how much better they are than the player.
static func accepts(liking: float, gap: float, sociability: int) -> bool:
	return liking + 1.0 + (sociability - 10) * 0.6 >= maxf(gap, 0.0) * 0.8


static func online_chance(dedication: int, tiredness: float, liking: float) -> float:
	return clampf(0.35 + dedication * 0.025 - tiredness * 0.004 + liking * 0.0025, 0.05, 0.95)


## How many of those who play that day are there at [param minute]: school and work first.
static func busy_hours(minute: int) -> float:
	if minute < 12 * 60:
		return 0.6
	return 0.8 if minute < 16 * 60 else (1.0 if minute < 19 * 60 else 1.15)


# --- Who can come -----------------------------------------------------------------------------

## Everybody the player could invite: {id, nickname, role, rating, club, kind, amateur, why}; [code]why[/code] is "" for who can
## come now. [param company]: the humans who are in the career at this moment.
static func people(repo: CareerRepository, player_id: String, company: Array[String]) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var known: Dictionary[String, bool] = {player_id: true}
	for id: String in company:
		var human := repo.get_player(id)
		if human == null or known.has(id) or not human.is_human or human.status != "active":
			continue
		known[id] = true
		var club := repo.human_club(id)
		found.append({"id": id, "nickname": human.nickname, "role": String(human.preferred_role), "rating": repo.perceived_rating(id), "kind": HERE, "amateur": false,
			"club": repo.get_organisation(club).name if not club.is_empty() else "", "why": "" if repo.pending_fixture(id) == null else "Has a match of their own"})
	var day := repo.current_day()
	for friend: Dictionary in repo.lobby.friends(player_id):
		known[str(friend["person_id"])] = true
		found.append(_entry(repo, friend, FRIEND, float(friend["liking"]), day))
	var contract := repo.active_contract(player_id)
	if contract == null:
		return found
	var club_name := repo.get_organisation(contract.organisation_id).name
	for member: Dictionary in repo.roster(contract.organisation_id):
		var mate := member["player"] as CareerRecords.PlayerRecord
		if known.has(mate.id) or mate.is_human:
			continue
		found.append(_entry(repo, {"person_id": mate.id, "nickname": mate.nickname, "role": String(mate.preferred_role), "rating": repo.perceived_rating(mate.id),
			"dedication": int(repo.person(mate.id).get("professionalism", 10)), "organisation_id": contract.organisation_id, "club": club_name, "amateur": 0},
			TEAMMATE, float(repo.relationship(player_id, mate.id)), day))
	return found


static func _entry(repo: CareerRepository, person: Dictionary, kind: String, liking: float, day: int) -> Dictionary:
	return {"id": str(person["person_id"]), "nickname": str(person["nickname"]), "role": str(person["role"]), "rating": int(person["rating"]), "club": str(person["club"]),
		"kind": kind, "amateur": bool(person["amateur"]), "why": _away(repo, person, liking, day)}


## Why somebody cannot come today, or "".
static func _away(repo: CareerRepository, person: Dictionary, liking: float, day: int) -> String:
	var id := str(person["person_id"])
	var club := str(person["organisation_id"])
	var clock := repo.clock()
	var series: Dictionary = repo.manager.series_on(club, day) if not club.is_empty() else {}
	if not series.is_empty() and series["home_maps"] == null and int(series["kick_off"]) - clock <= BEFORE_MATCH:
		return "Has a match at %s" % GameDate.clock(int(series["kick_off"]))
	var condition: Dictionary = {} if bool(person["amateur"]) else repo.team.condition(id)
	if PlayerCondition.is_out(condition, day):
		return "Injured"
	var tiredness := float(condition.get("tiredness", 0.0))
	if tiredness >= TOO_TIRED:
		return "Resting"
	var dice := RandomNumberGenerator.new()
	@warning_ignore("integer_division")
	dice.seed = hash("%s|online|%d|%d" % [id, day, clock / SITTING])
	if dice.randf() >= online_chance(int(person["dedication"]), tiredness, liking) * busy_hours(clock):
		return "Offline"
	return "" if liking > DISLIKE else "Does not want to play with you"


## Why [param party] cannot queue with the player, or "".
static func problem(repo: CareerRepository, player_id: String, party: Array[String], company: Array[String]) -> String:
	if party.is_empty():
		return ""
	if party.size() > PLACES:
		return "A lobby holds %d people besides you." % PLACES
	var who: Dictionary[String, Dictionary] = {}
	for person: Dictionary in people(repo, player_id, company):
		who[str(person["id"])] = person
	var seen: Dictionary[String, bool] = {}
	for id: String in party:
		if not who.has(id) or seen.has(id):
			return "Somebody in the lobby cannot be invited."
		seen[id] = true
		if not str(who[id]["why"]).is_empty():
			return "%s cannot come: %s." % [who[id]["nickname"], str(who[id]["why"]).to_lower()]
	return ""


# --- After a match ----------------------------------------------------------------------------

## Every human on the player's side remembers who they played with and against, and is remembered.
static func remember(repo: CareerRepository, fixture: CareerFixture, result: MatchResult, totals: Dictionary[String, Dictionary]) -> bool:
	var day := fixture.scheduled_day
	var won := result.home_score > result.away_score
	for human: Dictionary in fixture.setup.home_lineup:
		var human_id := str(human["player_id"])
		if repo.human_profile(human_id).is_empty():
			continue
		var rating := MatchStatistics.rating(totals[human_id]) if totals.has(human_id) else 1.0
		for team: int in 2:
			var together := team == 0
			var worth := felt(together, won, rating)
			for other: Dictionary in fixture.setup.lineup(team):
				var id := str(other["player_id"])
				if id == human_id or not repo.human_profile(id).is_empty():
					continue
				if not repo.lobby.played(human_id, id, together, won, worth, day):
					return false
				# Professionals carry it into their club too.
				if together and repo.get_player(id) != null and not repo.set_relationship(human_id, id,
						clampi(repo.relationship(human_id, id) + roundi(worth / 3.0), -100, 100), day):
					return false
		if not repo.lobby.forget(human_id, day - REMEMBERED_DAYS):
			return false
	return true


## Asks somebody the player met to be friends. "" or why not.
static func befriend(repo: CareerRepository, player_id: String, person_id: String) -> String:
	var contact := repo.lobby.contact(player_id, person_id)
	if contact.is_empty():
		return "You have not met them in a match."
	if bool(contact["friend"]):
		return ""
	var gap := float(contact["rating"]) - AmateurMatches.level_of(CareerDevelopment.current_elo(repo, player_id))
	if not accepts(float(contact["liking"]), gap, int(contact["sociability"])):
		return "%s does not accept yet. Win together and play well when you meet again." % contact["nickname"]
	return "" if repo.lobby.set_friend(player_id, person_id, true) else "That could not be saved."


static func unfriend(repo: CareerRepository, player_id: String, person_id: String) -> String:
	return "" if repo.lobby.set_friend(player_id, person_id, false) else "That could not be saved."
