class_name AroundTown
extends RefCounted
## Who is where in the world outside matches, and what they have to say: the club house with the squad and staff who are there at this
## hour, and those who are elsewhere in town ([TownMap]). Everybody is in one place at a time. Facts only, from what the career knows; the places are built from them
## ([WorldPlace]). Reading them changes nothing.

const OPEN: int = 9 * 60
const SECOND: int = 13 * 60
const CLOSED: int = 19 * 60
## People change where they are this often (minutes).
const SITTING: int = 120
const MOST_KNOWN: int = 12
## How likely somebody who is not at the club is out in town, and where they go: the professional ones to the gym more often.
const OUT: float = 0.55
const HAUNTS: Array[String] = ["gaming", "mall", "gaming", "street", "arena", "gym"]
const SOON_DAYS: int = 2
const RECENT_DAYS: int = 4

## What people say, by what is on their mind and how they talk ([method PersonVoice.tone]). %s = the opponent.
const LINES: Dictionary[String, Dictionary] = {
	"word": {"": "Have you got a minute? There is something I want to ask you."},
	"match": {"brash": "%s next. They should be worried, not us.", "humble": "%s next. I hope I can help the team there.", "fiery": "%s. I can't wait to shut them up.", "measured": "%s is up next. I have been looking at how they defend."},
	"won": {"brash": "We made %s look easy, didn't we?", "humble": "Good win against %s. Everybody did their part.", "fiery": "Did you see their faces after the last round? %s won't forget us.", "measured": "%s was a good result. There are still rounds we gave away."},
	"lost": {"brash": "%s got lucky. It won't happen twice.", "humble": "I keep thinking about %s. I should have done more.", "fiery": "Don't talk to me about %s.", "measured": "We lost to %s for clear reasons. We can fix them."},
	"leave": {"": "Between us, I don't see my future here."},
	"happy": {"brash": "Best place for me right now. And the best me for this place.", "humble": "I like it here. Good people.", "fiery": "I feel like I could play all night.", "measured": "Things are going the right way. I sleep well."},
	"down": {"brash": "I should be getting more out of this place.", "humble": "It has not been easy lately. It will pass.", "fiery": "I am fed up, if you want to know.", "measured": "I have had better months. I am working on it."},
	"friend": {"": "Good to see you! We should do something one of these evenings."},
	"rival": {"": "What do you want?"},
	"plain": {"brash": "Watch and learn.", "humble": "Hey. All good?", "fiery": "Let's get to work.", "measured": "Morning or evening, there is always something to improve."},
	"boss": {"": "Everything is ready, boss. Tell me when you want to change something."},
	"staff": {"": "Keep at it. We see who puts the work in."},
	"met_liked": {"": "Hey, it's you! Queue up with me some time."},
	"met": {"": "We played a match the other day, didn't we?"},
	"met_disliked": {"": "Oh. You again."},
}


# --- The club house ------------------------------------------------------------------------------

## {club, colour, level (1-20), cups, plan (lines), practice (what is going on now, or ""), people}. {} without a club.
static func club_house(session: CareerSession) -> Dictionary:
	var repo := session.repo
	var org := repo.get_organisation(session.club_id()) if not session.club_id().is_empty() else null
	if org == null:
		return {}
	var day := repo.current_day()
	var minute := repo.clock()
	var club := repo.world.club(org.id)
	var plan: Array[String] = []
	var now := ""
	for planned: Dictionary in repo.team.sessions(org.id, day, day):
		var activity := StringName(str(planned["activity"]))
		plan.append("%s  %s" % [GameDate.clock(OPEN if int(planned["slot"]) == 0 else SECOND), TeamSessions.activity_name(activity)])
		if minute >= (OPEN if int(planned["slot"]) == 0 else SECOND) and minute < (SECOND if int(planned["slot"]) == 0 else CLOSED) and activity != TeamSessions.RECOVERY:
			now = TeamSessions.activity_name(activity)
	return {"club": org.name, "colour": Color.from_string(org.colour, Color.GRAY), "level": int(club.get("training_level", 1)), "cups": repo.awards.club_titles(org.id), "plan": plan, "practice": now,
		"minute": minute, "manager": session.is_manager(), "people": _at_the_club(session, org.id, not now.is_empty())}


## The club's people who are together now: at the club house, or [param at_arena] when there is a match soon ([MatchNight]).
static func _at_the_club(session: CareerSession, org_id: String, practice: bool, at_arena: bool = false) -> Array[Dictionary]:
	var repo := session.repo
	var me := session.human_id()
	var day := repo.current_day()
	var minute := repo.clock()
	var found: Array[Dictionary] = []
	var word := DressingRoom.waiting(repo, me) if not session.is_manager() else {}
	var mind := _on_their_mind(repo, org_id, day)
	var away := MatchNight.gathers(session)
	if away != at_arena:
		return found
	for entry: Dictionary in repo.roster(org_id):
		var player := entry["player"] as CareerRecords.PlayerRecord
		if player.is_human:
			continue
		var person := repo.person(player.id)
		var wants_word := str(word.get("mate_id", "")) == player.id
		if not wants_word and not is_there(player.id, int(person.get("professionalism", 10)), day, minute, practice):
			continue
		var topic := "word" if wants_word else topic_of(person, repo.relationship(me, player.id) if not session.is_manager() else 0, mind)
		found.append({"id": player.id, "kind": "word" if wants_word else "player", "name": player.nickname, "role": CareerCatalog.role_name(StringName(player.preferred_role)), "line": line(topic, PersonVoice.tone(person), str(mind.get("other", "")))})
	for member: Dictionary in repo.world.staff_at(org_id):
		if str(member["id"]) == me or not is_there(str(member["id"]), 14, day, minute, practice):
			continue
		found.append({"id": str(member["id"]), "kind": "staff", "name": "%s %s" % [member["first_name"], member["last_name"]], "role": StaffCatalog.job_name(StringName(str(member["current_job"]))), "job": str(member["current_job"]),
			"line": line("boss" if session.is_manager() else "staff", "", "")})
	return found


## Whether somebody is at the club: everybody during practice; before and after it the more professional ones stay longer, and nobody
## at night. The same all through a [constant SITTING]. Pure.
static func is_there(id: String, professionalism: int, day: int, minute: int, practice: bool) -> bool:
	if minute < OPEN or minute >= 23 * 60:
		return false
	return practice or _share(id, day, minute) < professionalism / (25.0 if minute < CLOSED else 50.0)


## What the club's people think about: {topic, other} of the next or the last series, or {}.
static func _on_their_mind(repo: CareerRepository, org_id: String, day: int) -> Dictionary:
	var next := repo.manager.next_series(org_id, day)
	if not next.is_empty() and int(next["scheduled_day"]) - day <= SOON_DAYS:
		return {"topic": "match", "other": _other_name(repo, next, org_id)}
	for last: Dictionary in repo.organisation_series(org_id, 1):
		if day - int(last["scheduled_day"]) <= RECENT_DAYS:
			var home := str(last["home_id"]) == org_id
			var won := (int(last["home_maps"]) > int(last["away_maps"])) == home
			return {"topic": "won" if won else "lost", "other": _other_name(repo, last, org_id)}
	return {}


static func _other_name(repo: CareerRepository, series: Dictionary, org_id: String) -> String:
	var other := repo.get_organisation(str(series["away_id"]) if str(series["home_id"]) == org_id else str(series["home_id"]))
	return other.name if other != null else "them"


## What somebody talks about: what troubles them first, then how they get on with you, then the club's matches. Pure.
static func topic_of(person: Dictionary, bond: int, mind: Dictionary) -> String:
	if bond <= -40:
		return "rival"
	if int(person.get("wants_move", 0)) == 1 and bond >= 15:
		return "leave"
	if mind.has("topic") and int(person.get("happiness", 0)) > -20:
		return str(mind["topic"])
	if int(person.get("happiness", 0)) <= -10:
		return "down"
	if bond >= 40:
		return "friend"
	return "happy" if int(person.get("happiness", 0)) >= 12 else "plain"


## Pure.
static func line(topic: String, tone: String, other: String) -> String:
	var said := LINES[topic]
	var text := str(said.get(tone, said.values()[0]))
	return text % other if text.contains("%s") else text


# --- The town ------------------------------------------------------------------------------------

## What a room shows: {name, size, club, colour, minute, manager, doors, things, room_for, people} and, at home and at the club, what
## [method HomeLife.of] and [method club_house] say.
static func room(session: CareerSession, id: String) -> Dictionary:
	var repo := session.repo
	var place := TownMap.place_of(id)
	var has_club := not session.club_id().is_empty()
	var org := repo.get_organisation(session.club_id()) if has_club else null
	var facts := {"club": org.name if org != null else "", "colour": Color.from_string(org.colour, Color.GRAY) if org != null else Color("57d9df"), "minute": repo.clock(), "manager": session.is_manager()}
	if id == TownMap.HOME:
		facts.merge(HomeLife.of(session), true)
	elif place == TownMap.CLUB:
		facts.merge(club_house(session), true)
	facts.merge({"name": TownMap.ROOMS[id]["name"], "size": TownMap.ROOMS[id].get("plain", Vector2.ZERO), "room_for": TownMap.ROOMS[id]["people"], "doors": TownMap.doors(id, session.is_manager(), has_club),
		"things": TownMap.things(id, session.is_manager(), has_club), "people": _in_room(people(session, place), id, not str(facts.get("practice", "")).is_empty())}, true)
	_add_match(session, place, facts)
	return facts


## The day's matches at the arena, and the way into the human's own where it is played.
static func _add_match(session: CareerSession, place: String, facts: Dictionary) -> void:
	facts["board"] = MatchNight.board(session.repo) if place == TownMap.ARENA else ([] as Array[String])
	facts["match"] = MatchNight.own(session)
	var match_ := facts["match"] as Dictionary
	var here := not match_.is_empty() and str(match_["place"]) == place
	facts["things"] = (facts["things"] as Array).filter(func(thing: Dictionary) -> bool: return here or thing["id"] != MatchNight.THING)
	for thing: Dictionary in facts["things"]:
		if thing["id"] == MatchNight.THING:
			thing["label"] = MatchNight.label(match_, session.is_manager())


## Everybody the human knows who is at a place now: {id, kind, name, role, line, job}.
static func people(session: CareerSession, place: String) -> Array[Dictionary]:
	if place == TownMap.CLUB:
		var house := club_house(session)
		return house["people"] if not house.is_empty() else ([] as Array[Dictionary])
	return _about(session).filter(func(known: Dictionary) -> bool: return str(known["place"]) == place)


## Where one can travel from [param here]: {id, name, about, at, here, why (closed), who (is there), match (what the human plays there today)}.
static func destinations(session: CareerSession, here: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var has_club := not session.club_id().is_empty()
	var out := _about(session)
	var match_ := MatchNight.own(session)
	for place: String in TownMap.PLACES:
		if session.is_manager() and str(TownMap.PLACES[place]["for"]) == TownMap.PLAYER:
			continue
		var there := people(session, place) if place == TownMap.CLUB else out.filter(func(known: Dictionary) -> bool: return str(known["place"]) == place)
		found.append({"id": place, "name": TownMap.PLACES[place]["name"], "about": TownMap.PLACES[place]["about"], "at": TownMap.PLACES[place]["at"], "here": place == here,
			"why": TownMap.closed(place, session.is_manager(), has_club, session.repo.clock()), "who": who_text(there),
			"match": "" if match_.is_empty() or str(match_["place"]) != place else "Your match · %s" % GameDate.clock(int(match_["minute"]))})
	return found


## "Waltz", "Waltz and Zebu", "Waltz and 3 others"; "" for nobody. Pure.
static func who_text(there: Array[Dictionary]) -> String:
	match there.size():
		0:
			return ""
		1:
			return str(there[0]["name"])
		2:
			return "%s and %s" % [there[0]["name"], there[1]["name"]]
	return "%s and %d others" % [there[0]["name"], there.size() - 1]


## Where in town somebody is who is not at the club, or "" (at home). Pure.
static func haunt(id: String, professionalism: int, day: int, minute: int) -> String:
	if minute < OPEN or minute >= 23 * 60 or _share(id + "/out", day, minute) > OUT:
		return ""
	var pick := _share(id + "/where", day, minute)
	var place := "gym" if pick < (professionalism - 6) / 40.0 else HAUNTS[mini(floori(_share(id + "/else", day, minute) * HAUNTS.size()), HAUNTS.size() - 1)]
	return place if TownMap.closed(place, false, true, minute).is_empty() else ""


## The club's players who are not there now, and a player's friends and people from matchmaking, with where they are.
static func _about(session: CareerSession) -> Array[Dictionary]:
	var repo := session.repo
	var day := repo.current_day()
	var minute := repo.clock()
	var found: Array[Dictionary] = []
	var seen: Dictionary[String, bool] = {session.human_id(): true}
	var together := MatchNight.gathers(session)
	if together:
		for mate: Dictionary in _at_the_club(session, session.club_id(), true, true):
			seen[str(mate["id"])] = true
			found.append(mate.merged({"place": TownMap.ARENA, "team": true}))
	elif not session.club_id().is_empty():
		for here: Dictionary in _at_the_club(session, session.club_id(), not str(club_house(session)["practice"]).is_empty()):
			seen[str(here["id"])] = true
		var mind := _on_their_mind(repo, session.club_id(), day)
		for entry: Dictionary in repo.roster(session.club_id()):
			var player := entry["player"] as CareerRecords.PlayerRecord
			if player.is_human or seen.has(player.id):
				continue
			seen[player.id] = true
			var person := repo.person(player.id)
			var where := haunt(player.id, int(person.get("professionalism", 10)), day, minute)
			if not where.is_empty():
				found.append({"id": player.id, "kind": "player", "place": where, "name": player.nickname, "role": CareerCatalog.role_name(StringName(player.preferred_role)),
					"line": line(topic_of(person, repo.relationship(session.human_id(), player.id) if not session.is_manager() else 0, mind), PersonVoice.tone(person), str(mind.get("other", "")))})
	if session.is_manager():
		return found
	for known: Dictionary in repo.lobby.friends(session.human_player_id) + repo.lobby.met(session.human_player_id, MOST_KNOWN):
		var id := str(known["person_id"])
		var where := haunt(id, int(known["dedication"]), day, minute)
		if seen.has(id) or where.is_empty():
			continue
		seen[id] = true
		var liking := float(known["liking"])
		found.append({"id": id, "kind": "amateur" if int(known["amateur"]) == 1 else "player", "place": where, "name": str(known["nickname"]), "role": str(known["club"]) if not str(known["club"]).is_empty() else "Plays matchmaking",
			"line": line("met_liked" if int(known["friend"]) == 1 or liking >= 15.0 else ("met_disliked" if liking <= MatchLobby.DISLIKE else "met"), "", "")})
	return found


## Shares the people of a place out over its rooms. During practice the whole club is in the practice room.
static func _in_room(there: Array[Dictionary], id: String, practice: bool) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var rooms: Array[String] = []
	rooms.assign((TownMap.PLACES[TownMap.place_of(id)]["rooms"] as Array).filter(func(room_id: String) -> bool: return int(TownMap.ROOMS[room_id]["people"]) > 0 and room_id != TownMap.TEAM_ROOM))
	for person: Dictionary in there:
		if bool(person.get("team", false)):
			if id == TownMap.TEAM_ROOM:
				found.append(person)
			continue
		var room_id := rooms[absi(hash(str(person["id"]) + "/room")) % rooms.size()]
		if practice:
			room_id = rooms[0]
		elif rooms.has("club_office"):
			room_id = "club_office" if str(person.get("job", "")) == "manager" else (room_id if room_id != "club_office" else "club_lounge")
		if room_id == id:
			found.append(person)
	return found


## A number from 0 to 1 that belongs to somebody for the hours around a moment.
static func _share(id: String, day: int, minute: int) -> float:
	return float(absi(hash("%s/%d/%d" % [id, day, floori(float(minute) / SITTING)])) % 1000) / 1000.0


## The everyday look of somebody else, always the same for them.
static func look(id: String) -> CharacterAppearance:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var bodies := CareerCloset.bodies(CareerCloset.LIFE)
	var body := bodies[rng.randi() % bodies.size()]
	return CharacterWardrobe.randomise(CharacterCatalog.shared(), rng, body, func(item: String) -> bool: return CareerCloset.available(body, item))
