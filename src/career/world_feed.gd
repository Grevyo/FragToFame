class_name WorldFeed
extends RefCounted
## What the scene is talking about: fans, players and the press on the results, moves and prizes of the last days, and on how the human
## has been playing. Written from what happened and from who is speaking; nothing is stored, and the same event always gets the same
## words. Only the human's own posts ([OwnVoice]) are kept.

const FAN: String = "fan"
const PLAYER: String = "player"
const PRESS: String = "press"
const YOU: String = "you"
const DAYS: int = 7
const SHOWN: int = 40
const SERIES: int = 45
const MOVES: int = 14
## Maps of the human that get talked about, and the fans it takes.
const OWN_MAPS: int = 6
const KNOWN: int = 150

const HANDLES: Array[String] = ["smokecriminal", "one_more_map", "couch_igl", "lurkerlife", "ecofrag", "midlanemo", "peekaboo", "savethegun", "utilitydump", "headshothana",
	"overtimeolli", "flashedagain", "bombdown", "clutchkebab", "stackedB", "quietplease", "ragequentin", "tapdat", "row14seat3", "warmuphero"]
const PAPERS: Array[Array] = [["Frag Report", "fragreport"], ["The Default", "thedefault"], ["Site & Sound", "siteandsound"]]

const WINNERS: Array[String] = ["{score}! {winner} are for real this year.", "That's my team. {winner} {score} {loser}, and it never felt close.", "Watching {winner} right now is a joy.",
	"I need a minute. {winner} {score} {loser}.", "Tell everybody you know: {winner}.",
	"{winner} did their homework on {loser}.", "Every one of them turned up today. {winner}!", "Put this one on repeat. {winner} {score} {loser}.", "Calm, clean, done. {winner}."]
const CLOSE_WINNERS: Array[String] = ["My heart. {winner} {score} {loser}, all the way to the last map.", "Ugly, long, wonderful. {winner} get it done.", "Never doubted it. (I doubted it.) {winner} {score}."]
const LOSERS: Array[String] = ["{loser} again. I have no words left.", "Can somebody at {loser} look at the second half of that? Anybody?", "Lost to {winner}. Fine. FINE.",
	"I stayed up for this, {loser}.", "Chin up, {loser}. There is always a next one.",
	"What was the plan, {loser}?", "{score} against {winner}. I am going for a walk.", "We are better than this, {loser}.", "Still my team. Barely. {loser}."]
const UPSETS: Array[String] = ["{winner} beat {loser}?! Did anybody have that?", "Nobody gave {winner} a chance against {loser}. {score}.", "This is why you play the matches. {winner} {score} {loser}."]
const HUMBLE: Array[String] = ["Good win against {loser}. Proud of this team.", "{score}. We prepared well for {loser} and it showed.", "Big thanks to the whole team. On to the next.", "Work pays off. {score} today.", "Respect to {loser}, they made us sweat.", "One step at a time."]
const LOUD: Array[String] = ["{loser} were in my way.", "A {rating} rating. I was only warming up.", "Next, please.", "They can try again next season.", "Was that all, {loser}?", "I told you so."]
const SOUR: Array[String] = ["That was embarrassing. {loser} deserve better than that from us.", "I am not going to pretend that was fine.", "Don't talk to me today.", "{winner} wanted it more. That hurts to write."]
const PRESSED: Array[String] = ["{event}: {winner} beat {loser} {score}. {player} was the best on the server with a {rating} rating.", "{winner} {score} {loser} in the {event}. Report on our site.",
	"{player} ({rating}) leads {winner} past {loser}."]
const ARRIVED: Array[String] = ["New shirt. Same job.", "Happy to say that I play for {club} from today.", "{club}. Let's go."]
const ARRIVED_LOUD: Array[String] = ["{club} just got a lot better.", "{club} wanted to win something, so they called me."]
const WELCOME: Array[String] = ["{player} to {club}? I'll believe it when I see the first map.", "{player} at {club}. Yes. YES.", "Welcome, {player}. No pressure. (Pressure.)"]
const YOU_GREAT: Array[String] = ["{you} on {map}. {kills} kills. Somebody check that computer.", "Put {you} in every match, please.", "A {rating} from {you}. I was there.", "{you} is carrying and it isn't even subtle."]
const YOU_FINE: Array[String] = ["Solid from {you} today.", "{you} did the job on {map}.", "Not the loudest map, but I like how {you} plays."]
const YOU_POOR: Array[String] = ["{you} had a day to forget on {map}.", "Is {you} all right? That was not the player I know.", "{kills} kills, {you}? On {map}?"]


## The posts of the last days up to now, newest first: {day, minute, kind, name, handle, line, text, likes, player_id, organisation_id, change (your own)}.
static func posts(repo: CareerRepository, player_id: String = "", club: String = "") -> Array[Dictionary]:
	var now := repo.now()
	var from := maxi(now.x - DAYS + 1, 0)
	var found: Array[Dictionary] = []
	for series: Dictionary in repo.stories.talked_about(from, now.x, club, SERIES):
		_series(repo, series, club, found)
	for move: Dictionary in repo.stories.moves(from, MOVES):
		_move(repo, move, found)
	if not player_id.is_empty():
		_own(repo, player_id, from, found)
	found = found.filter(func(post: Dictionary) -> bool: return Vector2i(int(post["day"]), int(post["minute"])) <= now)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var first := Vector2i(int(a["day"]), int(a["minute"]))
		var second := Vector2i(int(b["day"]), int(b["minute"]))
		return first > second if first != second else str(a["text"]) < str(b["text"]))
	# Everybody has their own words: a line already said is not said again.
	var said: Dictionary[String, bool] = {}
	return found.filter(func(post: Dictionary) -> bool:
		var line := str(post["line"])
		var again := said.has(line)
		said[line] = true
		return not again or line.is_empty()).slice(0, SHOWN)


static func _dice(about: String) -> RandomNumberGenerator:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(about)
	return dice


static func _pick(from: Array[String], dice: RandomNumberGenerator) -> String:
	return from[dice.randi_range(0, from.size() - 1)]


static func _post(kind: String, name: String, handle: String, line: String, words: Dictionary, day: int, minute: int, likes: int, player_id: String = "", org_id: String = "") -> Dictionary:
	return {"day": day, "minute": mini(minute, GameDate.MINUTES_PER_DAY - 1), "kind": kind, "name": name, "handle": handle, "line": line, "text": line.format(words), "likes": maxi(likes, 0), "player_id": player_id, "organisation_id": org_id, "change": 0}


static func _fan(line: String, words: Dictionary, day: int, minute: int, likes: int, org_id: String, dice: RandomNumberGenerator) -> Dictionary:
	var handle := HANDLES[dice.randi_range(0, HANDLES.size() - 1)]
	if dice.randf() < 0.4:
		handle += str(dice.randi_range(2, 99))
	return _post(FAN, handle, handle, line, words, day, minute, likes, "", org_id)


## People who follow somebody of this name, and how many of them press the button.
static func _likes(reputation: int, dice: RandomNumberGenerator) -> int:
	return roundi(WorldStaff.fan_base(reputation) * dice.randf_range(0.01, 0.05))


static func handle_of(nickname: String) -> String:
	return nickname.to_lower().replace(" ", "")


static func _series(repo: CareerRepository, series: Dictionary, club: String, found: Array[Dictionary]) -> void:
	var dice := _dice("series%s" % series["id"])
	var home_won := int(series["home_maps"]) > int(series["away_maps"])
	var sides: Array[String] = ["home", "away"]
	if not home_won:
		sides.reverse()
	var winner := str(series[sides[0] + "_name"])
	var loser := str(series[sides[1] + "_name"])
	var maps := Vector2i(int(series[sides[0] + "_maps"]), int(series[sides[1] + "_maps"]))
	var words := {"winner": winner, "loser": loser, "score": "%d–%d" % [maps.x, maps.y], "event": series["competition_name"], "player": series["best_name"] if series["best_name"] != null else "",
		"rating": "%.2f" % float(series["best_rating"]) if series["best_rating"] != null else ""}
	var day := int(series["scheduled_day"])
	var over := int(series["kick_off"]) + 45 * (maps.x + maps.y)
	var name := {"home": int(series["home_reputation"]), "away": int(series["away_reputation"])}
	var upset: bool = int(name[sides[1]]) >= int(name[sides[0]]) + 12
	var own := club in [str(series["home_id"]), str(series["away_id"])] and not club.is_empty()
	var winner_id := str(series[sides[0] + "_id"])
	var loser_id := str(series[sides[1] + "_id"])
	var kind := dice.randf()
	if upset:
		found.append(_fan(_pick(UPSETS, dice), words, day, over + dice.randi_range(1, 30), _likes(int(name[sides[1]]), dice), winner_id, dice))
	elif kind < 0.4 or own:
		found.append(_fan(_pick(CLOSE_WINNERS if maps.y > 0 and maps.y == maps.x - 1 else WINNERS, dice), words, day, over + dice.randi_range(1, 30), _likes(int(name[sides[0]]), dice), winner_id, dice))
	if (kind >= 0.4 and kind < 0.65) or own:
		found.append(_fan(_pick(LOSERS, dice), words, day, over + dice.randi_range(1, 50), _likes(int(name[sides[1]]), dice), loser_id, dice))
	if series["best_id"] == null:
		return
	if kind >= 0.8 or (int(series["tier"]) == 1 and kind < 0.2):
		var paper := PAPERS[dice.randi_range(0, PAPERS.size() - 1)]
		if str(series["best_org"]) == winner_id:
			found.append(_post(PRESS, str(paper[0]), str(paper[1]), _pick(PRESSED, dice), words, day, over + dice.randi_range(5, 60), _likes(60, dice), str(series["best_id"]), winner_id))
	elif kind >= 0.55 and int(series["best_human"]) == 0:
		var person := repo.person(str(series["best_id"]))
		var won := str(series["best_org"]) == winner_id
		if not won and int(person.get("temperament", 10)) > 8:
			return
		found.append(_post(PLAYER, str(series["best_name"]), handle_of(str(series["best_name"])), _pick(SOUR if not won else (LOUD if int(person.get("ego", 10)) >= 14 else HUMBLE), dice), words, day,
			over + dice.randi_range(20, 90), _likes(int(series["best_reputation"]), dice), str(series["best_id"]), str(series["best_org"])))


## Somebody signed for a new club: they say so, or the fans do.
static func _move(repo: CareerRepository, move: Dictionary, found: Array[Dictionary]) -> void:
	var dice := _dice("move%s" % move["id"])
	var words := {"player": move["nickname"], "club": move["org_name"]}
	var id := str(move["player_id"])
	if int(move["is_human"]) == 0 and dice.randf() < 0.6:
		found.append(_post(PLAYER, str(move["nickname"]), handle_of(str(move["nickname"])), _pick(ARRIVED_LOUD if int(repo.person(id).get("ego", 10)) >= 14 else ARRIVED, dice), words, int(move["day"]),
			int(move["minute"]) + dice.randi_range(20, 200), _likes(int(move["reputation"]), dice), id, str(move["organisation_id"])))
	else:
		found.append(_fan(_pick(WELCOME, dice), words, int(move["day"]), int(move["minute"]) + dice.randi_range(5, 120), _likes(int(move["reputation"]), dice), str(move["organisation_id"]), dice))


## What people say about the human's maps, and what the human said.
static func _own(repo: CareerRepository, player_id: String, from: int, found: Array[Dictionary]) -> void:
	var nickname := repo.get_player(player_id).nickname
	var fans := OwnFame.count(repo, player_id)
	for post: Dictionary in repo.social.posts(player_id, from):
		var own := _post(YOU, nickname, handle_of(nickname), str(post["text"]), {}, int(post["day"]), int(post["minute"]), roundi(fans * 0.03) + maxi(int(post["fans"]), 0), player_id)
		own["change"] = int(post["fans"])
		own["line"] = ""  # Their own words are always shown.
		found.append(own)
	if fans < KNOWN:
		return
	var told := 0
	for line: Dictionary in OwnStatistics.matches(repo, player_id, OwnStatistics.ALL, OwnStatistics.MONTH):
		if int(line["day"]) < from or told >= OWN_MAPS:
			break
		var dice := _dice("own%s%s%s" % [line["fixture_id"], line["map_id"], line["day"]])
		var rating := float(line["rating"])
		# Something ordinary is mentioned less often than something great or awful.
		if absf(rating - 1.0) < 0.2 and dice.randf() < 0.5:
			continue
		told += 1
		var words := {"you": nickname, "map": CareerMaps.name_of(str(line["map_id"])), "kills": int((line["counts"] as Dictionary)["kills"]), "rating": "%.2f" % rating}
		found.append(_fan(_pick(YOU_GREAT if rating >= 1.2 else (YOU_POOR if rating < 0.8 else YOU_FINE), dice), words, int(line["day"]), dice.randi_range(20 * 60, 23 * 60 + 50) if int(line["day"]) < repo.current_day() else repo.clock(),
			roundi(fans * dice.randf_range(0.005, 0.03)), "", dice))
