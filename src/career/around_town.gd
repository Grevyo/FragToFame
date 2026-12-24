class_name AroundTown
extends RefCounted
## Who is where in the world outside matches, and what they have to say: the club house with the squad and staff who are there at this
## hour, and the people a player knows who are out in the street. Facts only, from what the career knows; the places are built from them
## ([ClubHouse], [TownStreet]). Reading them changes nothing.

const OPEN: int = 9 * 60
const SECOND: int = 13 * 60
const CLOSED: int = 19 * 60
## People change where they are this often (minutes).
const SITTING: int = 120
const MOST_FRIENDS: int = 4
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


static func _at_the_club(session: CareerSession, org_id: String, practice: bool) -> Array[Dictionary]:
	var repo := session.repo
	var me := session.human_id()
	var day := repo.current_day()
	var minute := repo.clock()
	var found: Array[Dictionary] = []
	var word := DressingRoom.waiting(repo, me) if not session.is_manager() else {}
	var mind := _on_their_mind(repo, org_id, day)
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


# --- The street ----------------------------------------------------------------------------------

## {club, colour, minute, manager, people}: a player's friends and people they met in matchmaking who are out at this hour.
static func street(session: CareerSession) -> Dictionary:
	var repo := session.repo
	var org := repo.get_organisation(session.club_id()) if not session.club_id().is_empty() else null
	var facts := {"club": org.name if org != null else "", "colour": Color.from_string(org.colour, Color.GRAY) if org != null else Color.GRAY, "minute": repo.clock(), "manager": session.is_manager(), "people": []}
	if session.is_manager():
		return facts
	var out: Array[Dictionary] = []
	for known: Dictionary in repo.lobby.friends(session.human_player_id) + repo.lobby.met(session.human_player_id, 12):
		if out.size() >= MOST_FRIENDS:
			break
		if repo.clock() < OPEN or repo.clock() >= 23 * 60 or _share(str(known["person_id"]), repo.current_day(), repo.clock()) > int(known["sociability"]) / 40.0:
			continue
		var liking := float(known["liking"])
		out.append({"id": str(known["person_id"]), "kind": "amateur" if int(known["amateur"]) == 1 else "player", "name": str(known["nickname"]), "role": str(known["club"]) if not str(known["club"]).is_empty() else "Plays matchmaking",
			"line": line("met_liked" if int(known["friend"]) == 1 or liking >= 15.0 else ("met_disliked" if liking <= MatchLobby.DISLIKE else "met"), "", "")})
	facts["people"] = out
	return facts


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
