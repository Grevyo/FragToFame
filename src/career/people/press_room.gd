class_name PressRoom
extends RefCounted
## Interviews the humans of a career give themselves. Journalists come when there is something to ask:
## two days before a rival or an event at a venue, and after an upset, a win or defeat against a rival, a title. The answer is one of four ways of speaking. What it
## does depends on who hears it: teammates and players take it by their own character, words against a
## club stoke the rivalry, and a boast is judged by the next result. It never touches abilities or
## confidence on the server.

const ANSWER_DAYS: int = 5
## Journalists give a human this many days of peace, unless it is about a title.
const PEACE_DAYS: int = 6
const BOAST_DAYS: int = 45
## They come this long before a match, and leave the day before it.
const DAYS_BEFORE: int = 2
## Below this expected score a win is an upset (and above its mirror a defeat).
const UPSET: float = 0.36
## Most a person's feelings move over one interview.
const MOST: int = 9
const DECLINED: String = "declined"
const TONES: Array[String] = ["humble", "measured", "brash", "fiery"]

## Topic → what is asked, and an answer for each tone. %1 = own club, %2 = the other one.
const QUESTIONS: Dictionary[String, Dictionary] = {
	"before_rival": {"ask": "%2 are next for %1, and everybody knows what that means. What do you expect?",
		"humble": "A hard match against a strong team. We need everyone at their best.",
		"measured": "We've prepared for them like for anyone else. The plan decides it, not the badge.",
		"brash": "We expect to win. They know it too.",
		"fiery": "We don't like them and they don't like us. Tune in."},
	"before_event": {"ask": "The big stage for %1, with %2 up first. Is the team ready?",
		"humble": "We're grateful to be here, and we'll leave everything on the server.",
		"measured": "We've done the work. Now it's one round at a time.",
		"brash": "Ready? We came here to win it.",
		"fiery": "%2 should be asking themselves that question."},
	"upset_win": {"ask": "Hardly anyone gave %1 a chance against %2. What happened out there?",
		"humble": "Everyone did their job for each other. I'm proud of this team.",
		"measured": "We knew what they like to do and had an answer ready. Now we prepare for the next one.",
		"brash": "It's only a surprise if you haven't been paying attention. We're better than people think, and we'll show it again.",
		"fiery": "%2 thought they could just turn up. Maybe they'll respect us now."},
	"upset_loss": {"ask": "%1 were the favourites against %2. How do you explain that defeat?",
		"humble": "Nobody should point at a teammate. I have to do better as well.",
		"measured": "Credit to %2. We'll go through the rounds and fix what went wrong.",
		"brash": "It was an accident. Play it again and we win, and we'll win the next one.",
		"fiery": "That wasn't good enough. Some of us need to ask whether we want this."},
	"rival_win": {"ask": "Another meeting with %2, and this time it goes to %1. How does it feel?",
		"humble": "They push us to our best every time. The whole team earned this.",
		"measured": "It counts as much as any other win. Good preparation, good execution.",
		"brash": "There's one big club in this rivalry and you're looking at it.",
		"fiery": "They talk a lot over there. It's quiet now."},
	"rival_loss": {"ask": "Losing to %2 of all teams. How hard is that to take?",
		"humble": "It hurts, for our supporters most of all. We stick together.",
		"measured": "They were better today. We'll meet again and we'll be ready.",
		"brash": "Enjoy it while it lasts. We'll take the next one.",
		"fiery": "I hate losing to them, and everyone in our room should too."},
	"title": {"ask": "%1 have won the title, ahead of %2. What made the difference?",
		"humble": "The people around me. Everyone here has a share in this trophy.",
		"measured": "Months of work, one week at a time. We'll enjoy it, then start again.",
		"brash": "We were the best team here. This is the first of many.",
		"fiery": "Everybody who doubted us can look at the trophy."},
}
const TONE_NAMES: Dictionary[String, String] = {"humble": "Credit the team", "measured": "Stay calm", "brash": "Talk big", "fiery": "Don't hold back"}


## After every series, once its score is stored: words are judged, a new rivalry is noticed, and humans
## with something to tell are asked. [param expected]: the home side's chance by reputation before it.
static func after_series(repo: CareerRepository, home_id: String, away_id: String, score: Vector2i, expected: float, tier: int, day: int) -> bool:
	var home_won := score.x > score.y
	if not _judge_boasts(repo, home_id, home_won, expected, day) or not _judge_boasts(repo, away_id, not home_won, 1.0 - expected, day):
		return false
	var heat := Rivalries.between(repo, home_id, away_id, day)
	if heat >= Rivalries.RIVALS and not _rivalry_news(repo, home_id, away_id, home_won, heat, tier, day):
		return false
	var chance := expected if home_won else 1.0 - expected
	for human_id: String in _humans_in(repo, home_id):
		if not _consider(repo, human_id, home_id, away_id, home_won, chance, heat, day):
			return false
	for human_id: String in _humans_in(repo, away_id):
		if not _consider(repo, human_id, away_id, home_id, not home_won, chance, heat, day):
			return false
	return true


## Every morning: humans with a rival or an event at a venue two days ahead are asked about it.
static func before_matches(repo: CareerRepository, day: int) -> bool:
	var speakers: Array[String] = []
	speakers.assign(repo.manager.clubs().values())
	for human: CareerRecords.PlayerRecord in repo.human_players():
		speakers.append(human.id)
	for human_id: String in speakers:
		var org_id := repo.manager.club_of(human_id)
		if org_id.is_empty():
			var contract := repo.active_contract(human_id)
			org_id = contract.organisation_id if contract != null and not contract.is_substitute else ""
		if org_id.is_empty() or day - repo.press.last_asked(human_id) < PEACE_DAYS:
			continue
		var next := repo.organisation_series(org_id, 1, true)
		if next.is_empty() or int(next[0]["scheduled_day"]) != day + DAYS_BEFORE:
			continue
		var other := str(next[0]["away_id"]) if str(next[0]["home_id"]) == org_id else str(next[0]["home_id"])
		var topic := "before_event" if next[0]["venue_id"] != null else ""
		if Rivalries.between(repo, org_id, other, day) >= Rivalries.RIVALS:
			topic = "before_rival"
		if not topic.is_empty() and not repo.press.ask(human_id, day, day + DAYS_BEFORE - 1, topic, org_id, other):
			return false
	return true


## A title is always worth a question.
static func after_title(repo: CareerRepository, org_id: String, runner_up: String, day: int) -> bool:
	for human_id: String in _humans_in(repo, org_id):
		if not repo.press.ask(human_id, day, day + ANSWER_DAYS, "title", org_id, runner_up):
			return false
	return true


## The question waiting for a human: {id, topic, question, answers: {tone: text}, expires_day, ...} or {}.
static func waiting(repo: CareerRepository, human_id: String) -> Dictionary:
	var row := repo.press.open_question(human_id, repo.current_day())
	if row.is_empty() or not QUESTIONS.has(str(row["topic"])):
		return {}
	var texts := QUESTIONS[str(row["topic"])]
	var answers: Dictionary[String, String] = {}
	for tone: String in TONES:
		answers[tone] = _filled(str(texts[tone]), row)
	return row.merged({"question": _filled(str(texts["ask"]), row), "answers": answers})


## A human answers (or declines). Returns "" or why not.
static func answer(repo: CareerRepository, human_id: String, question_id: int, tone: String) -> String:
	var row := waiting(repo, human_id)
	if row.is_empty() or int(row["id"]) != question_id:
		return "The journalists have moved on."
	if tone != DECLINED and not TONES.has(tone):
		return "Choose an answer."
	var day := repo.current_day()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var ok := repo.transaction(func() -> bool:
		if not repo.press.set_answer(question_id, tone, day):
			return false
		if tone == DECLINED:
			return true
		var is_player := repo.human_profile(human_id).size() > 0
		return repo.add_news(day, WorldSimulation.NEWS_INTERVIEW, WorldSimulation.NOTABLE, "%s: \"%s\"" % [repo.human_name(human_id),
				(row["answers"] as Dictionary)[tone]], human_id if is_player else "", str(row["organisation_id"])) \
			and _heard(repo, human_id, is_player, row, tone, day, rng))
	return "" if ok else "The interview could not be saved."


## How a teammate takes the words of the human they play with or for (about -9..9).
static func reaction(person: Dictionary, tone: String, good_news: bool, rng: RandomNumberGenerator) -> int:
	var ego := float(person.get("ego", 10)) - 10.0
	var temper := 10.0 - float(person.get("temperament", 10))
	var professional := float(person.get("professionalism", 10)) - 10.0
	var social := float(person.get("sociability", 10)) - 10.0
	var felt := 0.0
	match tone:
		"humble":
			felt = 2.0 + social * 0.35 - maxf(ego - 3.0, 0.0) * 0.5
		"measured":
			felt = 0.5 + professional * 0.35 - maxf(temper, 0.0) * 0.15
		"brash":
			felt = ego * 0.6 - professional * 0.2 + (0.5 if good_news else -1.5)
		"fiery":
			# After a win it is aimed at the opponent, after a defeat at the own room.
			felt = temper * 0.5 + social * 0.1 if good_news else -3.0 + professional * 0.45 + temper * -0.3
	return clampi(roundi(felt + rng.randf_range(-1.0, 1.0)), -MOST, MOST)


static func _heard(repo: CareerRepository, human_id: String, is_player: bool, row: Dictionary, tone: String, day: int, rng: RandomNumberGenerator) -> bool:
	# Before a match nothing has gone wrong yet: harsh words are aimed at the opponent.
	var good_news := not str(row["topic"]).ends_with("loss")
	var liked: PackedStringArray = []
	var disliked: PackedStringArray = []
	for member: Dictionary in repo.roster(str(row["organisation_id"])):
		var player := member["player"] as CareerRecords.PlayerRecord
		var person := repo.person(player.id)
		if player.is_human or person.is_empty():
			continue
		var felt := reaction(person, tone, good_news, rng)
		if felt >= 3:
			liked.append(player.nickname)
		elif felt <= -3:
			disliked.append(player.nickname)
		var ok := repo.set_relationship(human_id, player.id, repo.relationship(human_id, player.id) + felt, day) if is_player \
			else repo.set_person_mood(player.id, int(person["happiness"]) + felt, int(person["wants_move"]) == 1, str(person["mood_reason"]), day)
		if not ok:
			return false
	if is_player and tone == "fiery" and good_news:
		for member: Dictionary in repo.lineup(str(row["other_id"])):
			var id := str(member["player_id"])
			var person := repo.person(id)
			if not person.is_empty() and int(person["temperament"]) <= 10 \
					and not repo.set_relationship(human_id, id, repo.relationship(human_id, id) - (16 - int(person["temperament"])), day):
				return false
	var parts: PackedStringArray = []
	if not liked.is_empty():
		parts.append("%s liked what you said" % _names(liked))
	if not disliked.is_empty():
		parts.append("%s did not like it" % _names(disliked) if liked.is_empty() else "%s did not" % _names(disliked))
	return repo.add_news(day, WorldSimulation.NEWS_PEOPLE, WorldSimulation.NOTABLE, "Your interview: %s." % (", ".join(parts) if not parts.is_empty()
		else "the dressing room shrugged"), "", str(row["organisation_id"]), human_id)


static func _names(names: PackedStringArray) -> String:
	return names[0] if names.size() == 1 else "%s and %s" % [", ".join(names.slice(0, names.size() - 1)), names[names.size() - 1]]


## The next result decides what a boast was worth: more when it was unlikely.
static func _judge_boasts(repo: CareerRepository, org_id: String, won: bool, expected: float, day: int) -> bool:
	for boast: Dictionary in repo.press.open_boasts(org_id, day - BOAST_DAYS):
		var human_id := str(boast["human_id"])
		if not repo.press.settle(int(boast["id"])):
			return false
		if not _humans_in(repo, org_id).has(human_id):
			continue
		var change := ceili((1.0 - expected) * 3.0) if won else -ceili(expected * 3.0)
		var is_player := repo.human_profile(human_id).size() > 0
		var ok := repo.set_reputation(human_id, repo.reputation(human_id) + change, day) if is_player \
			else repo.world.set_staff_reputation(human_id, int(repo.world.staff_member(human_id).get("reputation", 0)) + change)
		if not ok or not repo.add_news(day, WorldSimulation.NEWS_PEOPLE, WorldSimulation.NOTABLE,
				"You talked big, and the result backs you up. People take note." if won else "You talked big, and then lost. Your words are quoted everywhere.",
				"", org_id, human_id):
			return false
	return true


static func _rivalry_news(repo: CareerRepository, home_id: String, away_id: String, home_won: bool, heat: int, tier: int, day: int) -> bool:
	var winner := repo.get_organisation(home_id if home_won else away_id)
	var loser := repo.get_organisation(away_id if home_won else home_id)
	var meetings := repo.press.meetings(home_id, day - Rivalries.MEMORY_DAYS, away_id)
	var last := 0
	for index: int in meetings.size():
		if int(meetings[index]["scheduled_day"]) > int(meetings[last]["scheduled_day"]):
			last = index
	meetings.remove_at(last)
	var homes := repo.press.homes()
	var before := Rivalries.heat(meetings, repo.press.provocations(home_id, day - Rivalries.MEMORY_DAYS).get(away_id, 0),
		Rivalries.nearness(homes.get(home_id, {}), homes.get(away_id, {})), day)
	if before < Rivalries.RIVALS:
		return repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.NOTABLE if tier <= 2 else WorldSimulation.MINOR,
			"%s against %s has become a real rivalry." % [winner.name, loser.name], "", winner.id)
	return tier > 2 or repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.MINOR, "%s beat their %s %s." % [
		winner.name, Rivalries.describe(heat).to_lower(), loser.name], "", winner.id)


static func _consider(repo: CareerRepository, human_id: String, org_id: String, other_id: String, won: bool, winners_chance: float, heat: int, day: int) -> bool:
	var topic := ""
	if heat >= Rivalries.RIVALS:
		topic = "rival_win" if won else "rival_loss"
	elif winners_chance < UPSET:
		topic = "upset_win" if won else "upset_loss"
	if topic.is_empty() or day - repo.press.last_asked(human_id, true) < PEACE_DAYS:
		return true
	return repo.press.ask(human_id, day, day + ANSWER_DAYS, topic, org_id, other_id)


## The humans who speak for a club: who manages it, and professionals in its starting five.
static func _humans_in(repo: CareerRepository, org_id: String) -> Array[String]:
	var found: Array[String] = []
	var manager := repo.manager.manager_of(org_id)
	if not manager.is_empty():
		found.append(manager)
	for human: CareerRecords.PlayerRecord in repo.human_players():
		var contract := repo.active_contract(human.id)
		if contract != null and contract.organisation_id == org_id and not contract.is_substitute:
			found.append(human.id)
	return found


static func _filled(text: String, row: Dictionary) -> String:
	return text.replace("%1", str(row["club_name"])).replace("%2", str(row["other_name"]))
