class_name OwnEvenings
extends RefCounted
## What a human professional does with an evening, one a day: time with a teammate, or a stream for the fans ([OwnFame]). How a
## teammate takes it depends on who they are, on how the two get on, on what is coming tomorrow, and on
## how often it has been lately. Getting on matters: a five that does is better together when a match is simulated
## ([method CareerSeriesEngine.chemistry]), and teammates who like the player come along to matchmaking ([MatchLobby]).

const OUT: String = "out"
const PRACTISE: String = "practise"
const GYM: String = "gym"
const LISTEN: String = "listen"
const ADVICE: String = "advice"
const MAKE_UP: String = "make_up"
const STREAM: String = "stream"
const WITH_MATE: Array[String] = [OUT, PRACTISE, GYM, LISTEN, ADVICE, MAKE_UP]
const NAMES: Dictionary[String, String] = {OUT: "Go out together", PRACTISE: "Practise together", GYM: "Work out together", LISTEN: "Ask how they are", ADVICE: "Ask for advice", MAKE_UP: "Clear the air",
	STREAM: "Stream tonight"}
## An older hand: this many years more.
const OLDER: int = 2
## Below this there is something to clear up.
const STRAINED: int = -15
## The same company again and again is worth less.
const LATELY: int = 14
const AGAIN: float = 0.6
const MOST: int = 11


## Why [param player_id] cannot do this tonight, or "".
static func problem(repo: CareerRepository, player_id: String, kind: String, mate_id: String = "") -> String:
	var me := repo.get_player(player_id)
	if me == null or not me.is_human or me.status != "active" or not NAMES.has(kind):
		return "That is not possible."
	if not repo.social.evening(player_id, repo.current_day()).is_empty():
		return "You already have plans for tonight."
	if kind == STREAM:
		return ""
	var contract := repo.active_contract(player_id)
	var theirs := repo.active_contract(mate_id)
	var mate := repo.get_player(mate_id)
	if contract == null or theirs == null or mate == null or mate.is_human or mate_id == player_id or theirs.organisation_id != contract.organisation_id:
		return "They are not a teammate of yours."
	if kind == ADVICE and mate.birth_day > me.birth_day - OLDER * GameDate.DAYS_PER_YEAR:
		return "They have not seen more than you have."
	if kind == MAKE_UP and repo.relationship(player_id, mate_id) > STRAINED:
		return "There is nothing between you to clear up."
	return ""


## How someone takes an evening (about -8..11). [param about]: bond, happiness, match_tomorrow, lately (evenings with them
## in the last two weeks). [param luck]: -1..1. Pure.
static func felt(kind: String, person: Dictionary, about: Dictionary, luck: float) -> int:
	var social := float(person.get("sociability", 10)) - 10.0
	var professional := float(person.get("professionalism", 10)) - 10.0
	var ego := float(person.get("ego", 10)) - 10.0
	var calm := float(person.get("temperament", 10)) - 10.0
	var tomorrow := bool(about.get("match_tomorrow", false))
	var bond := float(about.get("bond", 0))
	var value := 0.0
	match kind:
		OUT:
			value = 3.0 + social * 0.45 - (3.0 + professional * 0.4 if tomorrow else 0.0)
		PRACTISE:
			value = 2.5 + professional * 0.4 + (1.0 if tomorrow else 0.0)
		GYM:
			# Good for body and head, for those who look after themselves; hard work the night before a match is not.
			value = 2.0 + professional * 0.25 + social * 0.2 - (2.0 if tomorrow else 0.0)
		LISTEN:
			value = 2.0 + social * 0.15 + maxf(-float(about.get("happiness", 0)), 0.0) * 0.1 - (3.0 if bond <= STRAINED else 0.0)
		ADVICE:
			value = 1.5 + ego * 0.4
		MAKE_UP:
			value = 3.0 + calm * 0.5 + social * 0.3 - maxf(ego, 0.0) * 0.4 - maxf(-60.0 - bond, 0.0) * 0.1
			value *= 1.6 if value > 0.0 else 1.0
	if value > 0.0:
		value *= pow(AGAIN, int(about.get("lately", 0)))
	return clampi(roundi(value + luck * 1.5), -8, MOST)


## Spends the evening. Returns "" or why not; what came of it is the evening's text.
static func spend(repo: CareerRepository, player_id: String, kind: String, mate_id: String = "", rng: RandomNumberGenerator = null) -> String:
	var why := problem(repo, player_id, kind, mate_id)
	if not why.is_empty():
		return why
	var dice := rng
	if dice == null:
		dice = RandomNumberGenerator.new()
		dice.randomize()
	var ok := repo.transaction(func() -> bool:
		return OwnFame.stream(repo, player_id, dice) if kind == STREAM else _with(repo, player_id, kind, mate_id, dice))
	return "" if ok else "The evening could not be saved."


static func _with(repo: CareerRepository, player_id: String, kind: String, mate_id: String, rng: RandomNumberGenerator) -> bool:
	var day := repo.current_day()
	var person := repo.person(mate_id)
	var bond := repo.relationship(player_id, mate_id)
	var mood := int(person.get("happiness", 0))
	var change := felt(kind, person, {"bond": bond, "happiness": mood, "match_tomorrow": match_on(repo, player_id, day + 1),
		"lately": repo.social.times(player_id, day - LATELY, "", mate_id)}, rng.randf_range(-1.0, 1.0))
	if not repo.set_relationship(player_id, mate_id, clampi(bond + change, -100, 100), day):
		return false
	# Someone who is down feels better for being asked.
	if kind == LISTEN and change > 0 and mood < 0 and not person.is_empty() and not repo.set_person_mood(mate_id, mini(mood + ceili(change / 2.0), 0),
			int(person["wants_move"]) == 1, str(person["mood_reason"]), day):
		return false
	return repo.social.add_evening(player_id, day, kind, mate_id, change, told(repo, player_id, kind, repo.get_player(mate_id).nickname, person, change))


## The evening in a sentence or two.
static func told(repo: CareerRepository, player_id: String, kind: String, name: String, person: Dictionary, change: int) -> String:
	var well := change >= 2
	match kind:
		OUT:
			return "You went out with %s. %s" % [name, "You laughed a lot, and hardly talked about the game." if change >= 5 else ("A good evening." if well
				else ("It never quite got going." if change >= 0 else "%s kept looking at the clock. This was not the night for it." % name))]
		PRACTISE:
			return "You and %s stayed on the server together. %s" % [name, "By the end you knew what the other would do before they did it." if change >= 5 else ("Time well spent." if well
				else ("It was all right." if change >= 0 else "%s wanted to be anywhere else." % name))]
		GYM:
			return "You went to the gym with %s. %s" % [name, "Neither of you wanted to be the first to stop." if change >= 5 else ("You both slept well after it." if well
				else ("They did their exercises, you did yours." if change >= 0 else "%s had had enough after ten minutes." % name))]
		LISTEN:
			var reason := str(person.get("mood_reason", ""))
			if change < 0:
				return "You asked %s how things are. \"Fine,\" they said, and put the headset back on." % name
			return "You asked %s how things are. %s%s" % [name, "They are %s." % PersonVoice.mood_word(int(person.get("happiness", 0)), int(person.get("wants_move", 0)) == 1).to_lower(),
				" What is on their mind: %s." % reason if not reason.is_empty() else ""]
		ADVICE:
			if change < 0:
				return "You asked %s for advice. \"Watch the demos,\" was all you got." % name
			return "You asked %s for advice. \"%s\"" % [name, tip(OwnManager.picture(repo, player_id), OwnManager.progress(repo, player_id, repo.standing.of(player_id)))]
		MAKE_UP:
			return "You asked %s for a word in private. %s" % [name, "It took a while, but you shook hands on it." if change >= 5 else ("It is a start." if change > 0
				else "It ended louder than it began.")]
	return ""


## What someone who has seen a few managers notices about where a player stands ([method OwnManager.picture]).
static func tip(now: Dictionary, goal: Dictionary) -> String:
	if now.is_empty():
		return "Keep your head down and play. The rest comes."
	if not goal.is_empty():
		return "You have a goal on the table. Nothing else you do counts for as much until that day."
	if float(now["work"]) <= -0.5:
		return "They notice who is missing at the team's sessions. Turn up, and half of your problems are gone."
	if float(now["shown"]) <= -0.5:
		return "It is your last maps. They read the numbers before they read you."
	if float(now["bond"]) <= -10.0:
		return "There is something between you two. Give it a few quiet weeks before you ask for anything."
	var rival := now["rival"] as Dictionary
	if not rival.is_empty() and float(now["rival_worth"]) > float(now["worth"]):
		return "Between us: they like what they see of %s. Look out for your place." % (rival["player"] as CareerRecords.PlayerRecord).nickname
	if float(now["opinion"]) >= 3.0:
		return "They rate you. If you ever want to ask for something, now is the time."
	return "You are fine. Keep doing what you do."


## Whether the player's club has a match on [param day].
static func match_on(repo: CareerRepository, player_id: String, day: int) -> bool:
	var contract := repo.active_contract(player_id)
	if contract == null:
		return false
	var next := repo.organisation_series(contract.organisation_id, 1, true)
	return not next.is_empty() and int(next[0]["scheduled_day"]) == day
