class_name AmateurMatches
extends RefCounted
## The matchmaking queue: whoever the player brings ([MatchLobby]), and others of about their level from the
## amateur scene ([WorldAmateurs]) and the professionals nobody has signed. Those with a club meet other
## professionals too. Two mixes are made as even as they can be.
## A player's level is what their ELO says, so winning brings harder company and losing easier.

## ELO of an average level (0..100): ELO_BASE + ELO_PER_LEVEL × level. The same scale judges the opposition.
const ELO_BASE: float = 600.0
const ELO_PER_LEVEL: float = 8.0
## How far from the player's level the others may be: who is online differs from match to match.
const SPREAD: float = 5.0
## Someone better (or worse) than everybody still meets different people: at least this many are close enough.
const COMPANY: int = 30
const SIDE: int = 5


static func level_of(elo: int) -> float:
	return (elo - ELO_BASE) / ELO_PER_LEVEL


## Fills both sides of [param setup], whose home line-up holds the player and who came along. Returns false
## when the world has too few people for it.
static func fill(repo: CareerRepository, setup: MatchSetup, player_id: String, dice: RandomNumberGenerator) -> bool:
	var target := 0.0
	var there: Array[String] = []
	for member: Dictionary in setup.home_lineup:
		var id := str(member["player_id"])
		there.append(id)
		target += _level(repo, member) / setup.home_lineup.size()
	var needed := SIDE * 2 - setup.home_lineup.size()
	var online := candidates(repo, there, repo.human_club(player_id))
	if online.size() < needed:
		return false
	var levels: Array = online.map(func(person: Dictionary) -> float: return float(person["level"]))
	levels.sort()
	var edge := mini(COMPANY, levels.size()) / 2.0
	var near := clampf(target, float(levels[floori(edge)]), float(levels[floori(levels.size() - 1 - edge)]))
	for person: Dictionary in online:
		person["far"] = absf(float(person["level"]) - near + dice.randfn(0.0, SPREAD))
	online.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["far"]) < float(b["far"]) if a["far"] != b["far"] else str(a["id"]) < str(b["id"]))
	var chosen := online.slice(0, needed)
	# The best goes to the weaker side each time, which keeps the two even.
	chosen.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["level"]) > float(b["level"]) if a["level"] != b["level"] else str(a["id"]) < str(b["id"]))
	var captain := ""
	var home := near * setup.home_lineup.size()
	var away := 0.0
	for person: Dictionary in chosen:
		var to_home := setup.away_lineup.size() >= SIDE or (setup.home_lineup.size() < SIDE and home < away)
		if to_home:
			setup.home_lineup.append(member_of(repo, person))
			home += float(person["level"])
		else:
			setup.away_lineup.append(member_of(repo, person))
			away += float(person["level"])
			if captain.is_empty():
				captain = str(person["nickname"])
				setup.away_team_id = "mix_" + str(person["id"])
	setup.away_team_name = "%s's mix" % captain
	return true


## A human's level is what their ELO says, everybody else's how good they are.
static func _level(repo: CareerRepository, member: Dictionary) -> float:
	var id := str(member["player_id"])
	if not repo.human_profile(id).is_empty():
		return level_of(CareerDevelopment.current_elo(repo, id))
	var sum := 0.0
	var abilities := member["abilities"] as Dictionary
	for value: Variant in abilities.values():
		sum += float(value) / abilities.size()
	return sum


## Everybody who could turn up: {id, nickname, role, level, amateur}. For a player of [param club] also professionals of
## other clubs without a match today.
static func candidates(repo: CareerRepository, without: Array[String], club: String = "") -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for amateur: Dictionary in repo.world.table_rows("amateur"):
		if without.has(str(amateur["id"])):
			continue
		found.append({"id": str(amateur["id"]), "nickname": str(amateur["nickname"]), "role": str(amateur["role"]),
			"level": float(amateur["level"]), "amateur": true})
	var busy: Dictionary[String, bool] = {club: true}
	for free: Dictionary in repo.search_players({"free_agents": club.is_empty(), "ai_only": true, "limit": 1000}):
		var id := str(free["id"])
		var theirs := str(free["organisation_id"]) if free["organisation_id"] != null else ""
		if not theirs.is_empty() and not busy.has(theirs):
			var series := repo.manager.series_on(theirs, repo.current_day())
			busy[theirs] = not series.is_empty() and series["home_maps"] == null
		if not without.has(id) and (theirs.is_empty() or not busy[theirs]):
			found.append({"id": id, "nickname": str(free["nickname"]), "role": str(free["preferred_role"]),
				"level": WorldDevelopment.overall(repo.abilities(id)), "amateur": false})
	return found


## The line-up entry of {id, nickname, role, level, amateur}.
static func member_of(repo: CareerRepository, person: Dictionary) -> Dictionary:
	var id := str(person["id"])
	var role := StringName(str(person["role"]))
	var member := repo.match_player(id, str(person["nickname"]), role, false)
	if bool(person["amateur"]):
		# What they are good at stays the same from one match to the next.
		var own := RandomNumberGenerator.new()
		own.seed = id.hash()
		var truth := WorldRookies.roll_abilities(own, role, float(person["level"]), 1)
		for ability: StringName in truth:
			if ability != CareerCatalog.POTENTIAL:
				(member["abilities"] as Dictionary)[String(ability)] = truth[ability]
	return member
