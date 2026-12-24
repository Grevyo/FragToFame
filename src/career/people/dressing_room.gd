class_name DressingRoom
extends RefCounted
## What teammates bring to a human professional: two who fell out, someone who wants to leave, a night out before a match, a newcomer, a
## starter who lost their place, a youngster with questions. It comes from what is really going on in the team, and what an answer does
## depends on who hears it. Not answering is an answer too.

const ROW: String = "row"
const LEAVING: String = "leaving"
const NIGHT: String = "night"
const NEWCOMER: String = "newcomer"
const DOWN: String = "down"
const HELP: String = "help"

## Days between two of them, the daily chance after that, and days to answer (a night out is tonight).
const PEACE_DAYS: int = 9
const CHANCE: float = 0.3
const ANSWER_DAYS: int = 4
## The same person does not come with the same thing again for this long.
const SAME_DAYS: int = 120
const NEW_DAYS: int = 12
const DOWN_DAYS: int = 14
const YOUNG: int = 19
const IGNORED: String = "ignored"

## Kind → what is said (%1 the teammate, %2 the other one) and the answers.
const MOMENTS: Dictionary[String, Dictionary] = {
	ROW: {"ask": "%1 and %2 have fallen out, and the whole room feels it. %1 wants to know whose side you are on.",
		"answers": {"side_mate": "You are right, %1", "side_other": "I think %2 has a point", "together": "Sit both of them down", "out": "Leave me out of it"}},
	LEAVING: {"ask": "%1 tells you something nobody else is supposed to know: they want to leave the club.",
		"answers": {"stay": "Talk them out of it", "luck": "Wish them luck", "tell": "Tell the manager"}},
	NIGHT: {"ask": "There is a match tomorrow, and %1 is putting their jacket on. \"One drink. Nobody will know.\"",
		"answers": {"go": "Go along", "home": "Stay at home", "talk": "Talk them out of it"}},
	NEWCOMER: {"ask": "%1 is new here and eats alone. Nobody has shown them around yet.",
		"answers": {"show": "Take them along", "leave": "They will find their way"}},
	DOWN: {"ask": "%1 has lost their place in the team and has not said a word since.",
		"answers": {"cheer": "Tell them it will come back", "work": "Tell them to earn it back", "nothing": "Give them space"}},
	HELP: {"ask": "%1 is young, plays in your team and wants to know how you do it. They ask for an hour of your time.",
		"answers": {"teach": "Show them", "brush": "Not now"}},
}


# --- What comes up -----------------------------------------------------------------------------

## Every evening: one that waited too long ends, and something new may come up.
static func daily(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	for human: CareerRecords.PlayerRecord in repo.human_players():
		if human.status != "active":
			continue
		var open := repo.social.open_moment(human.id)
		if not open.is_empty():
			if (day > int(open["expires_day"]) or not _still_true(repo, human.id, open)) and not _ignored(repo, open, day, rng):
				return false
			continue
		if day - repo.social.last_moment_day(human.id) < PEACE_DAYS or rng.randf() >= CHANCE:
			continue
		var possible := candidates(repo, human.id, day)
		if possible.is_empty():
			continue
		var found := possible[rng.randi_range(0, possible.size() - 1)]
		var club := repo.active_contract(human.id).organisation_id
		var kind := str(found["kind"])
		if not repo.social.add_moment(human.id, day, day if kind == NIGHT else day + ANSWER_DAYS, kind, str(found["mate"]), str(found["other"]), club) \
				or not repo.add_news(day, WorldSimulation.NEWS_PEOPLE, WorldSimulation.HEADLINE, "%s wants a word with you. Answer on Teammates." % repo.human_name(str(found["mate"])),
					str(found["mate"]), club, human.id):
			return false
	return true


## What teammates could come with today: {kind, mate, other}.
static func candidates(repo: CareerRepository, player_id: String, day: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var contract := repo.active_contract(player_id)
	if contract == null:
		return found
	var me := repo.get_player(player_id)
	var squad := repo.roster(contract.organisation_id)
	var mates: Array[Dictionary] = squad.filter(func(entry: Dictionary) -> bool: return not (entry["player"] as CareerRecords.PlayerRecord).is_human)
	var tomorrow := OwnEvenings.match_on(repo, player_id, day + 1)
	var here_since := repo.life.joined_day(player_id, contract.organisation_id)
	var my_rating := repo.perceived_rating(player_id)
	for index: int in mates.size():
		var mate := mates[index]["player"] as CareerRecords.PlayerRecord
		var person := repo.person(mate.id)
		if person.is_empty():
			continue
		var kinds: Array[String] = []
		var other := ""
		for second: int in range(index + 1, mates.size()):
			var rival := (mates[second]["player"] as CareerRecords.PlayerRecord).id
			if repo.relationship(mate.id, rival) <= CareerPeople.RIVAL_LEVEL:
				kinds.append(ROW)
				other = rival
				break
		if int(person["wants_move"]) == 1:
			kinds.append(LEAVING)
		if tomorrow and int(person["sociability"]) >= 13 and int(person["professionalism"]) <= 9:
			kinds.append(NIGHT)
		var joined := repo.life.joined_day(mate.id, contract.organisation_id)
		if joined > here_since and day - joined <= NEW_DAYS:
			kinds.append(NEWCOMER)
		if (mates[index]["contract"] as CareerRecords.ContractRecord).is_substitute and repo.life.memories_of(mate.id, 5).any(func(memory: Dictionary) -> bool:
				return str(memory["kind"]) == "dropped" and day - int(memory["day"]) <= DOWN_DAYS):
			kinds.append(DOWN)
		if GameDate.age(mate.birth_day, day) <= YOUNG and mate.birth_day > me.birth_day + OwnEvenings.OLDER * GameDate.DAYS_PER_YEAR and int(mates[index]["rating"]) < my_rating:
			kinds.append(HELP)
		for kind: String in kinds:
			if not repo.social.had_moment(player_id, kind, mate.id, day - SAME_DAYS):
				found.append({"kind": kind, "mate": mate.id, "other": other if kind == ROW else ""})
	return found


## Whether everybody concerned is still at the club.
static func _still_true(repo: CareerRepository, player_id: String, moment: Dictionary) -> bool:
	var ids: Array[String] = [player_id, str(moment["mate_id"])]
	if moment["other_id"] != null:
		ids.append(str(moment["other_id"]))
	return ids.all(func(id: String) -> bool:
		var contract := repo.active_contract(id)
		return contract != null and contract.organisation_id == str(moment["organisation_id"]))


static func _ignored(repo: CareerRepository, moment: Dictionary, day: int, rng: RandomNumberGenerator) -> bool:
	if not _still_true(repo, str(moment["player_id"]), moment) or str(moment["kind"]) in [NIGHT, NEWCOMER]:
		return repo.social.close_moment(int(moment["id"]), IGNORED, "")
	return _closer(repo, str(moment["player_id"]), str(moment["mate_id"]), -rng.randi_range(1, 4), day) \
		and repo.social.close_moment(int(moment["id"]), IGNORED, "You never got back to %s. They noticed." % moment["mate_name"])


# --- What the player says ------------------------------------------------------------------------

## The moment waiting for a player: its row with question and answers ({id: text}), or {}.
static func waiting(repo: CareerRepository, player_id: String) -> Dictionary:
	var row := repo.social.open_moment(player_id)
	if row.is_empty() or not MOMENTS.has(str(row["kind"])) or repo.current_day() > int(row["expires_day"]) or not _still_true(repo, player_id, row):
		return {}
	var answers: Dictionary[String, String] = {}
	var texts := MOMENTS[str(row["kind"])]["answers"] as Dictionary
	for choice: String in texts:
		answers[choice] = _filled(str(texts[choice]), row)
	return row.merged({"question": _filled(str(MOMENTS[str(row["kind"])]["ask"]), row), "answers": answers})


## Returns "" or why not.
static func answer(repo: CareerRepository, player_id: String, moment_id: int, choice: String, rng: RandomNumberGenerator = null) -> String:
	var moment := waiting(repo, player_id)
	if moment.is_empty() or int(moment["id"]) != moment_id:
		return "That has sorted itself out."
	if not (moment["answers"] as Dictionary).has(choice):
		return "Choose an answer."
	var dice := rng
	if dice == null:
		dice = RandomNumberGenerator.new()
		dice.randomize()
	var ok := repo.transaction(func() -> bool:
		var text := _answered(repo, player_id, moment, choice, repo.current_day(), dice)
		return not text.is_empty() and repo.social.close_moment(moment_id, choice, text))
	return "" if ok else "That could not be saved."


## Chance (0..1) that a teammate is talked out of leaving. Pure.
static func stay_chance(person: Dictionary, bond: int) -> float:
	return clampf(0.15 + bond / 150.0 + (int(person.get("loyalty", 10)) - 10) * 0.03, 0.02, 0.85)


## Chance that two who fell out make up when someone sits them down. Pure.
static func peace_chance(first: Dictionary, second: Dictionary, bonds: float) -> float:
	return clampf(0.35 + bonds / 200.0 + (int(first.get("temperament", 10)) + int(second.get("temperament", 10)) - 20) * 0.02, 0.05, 0.9)


## Carries out an answer. Returns what came of it, or "" when it could not be saved.
static func _answered(repo: CareerRepository, me: String, moment: Dictionary, choice: String, day: int, rng: RandomNumberGenerator) -> String:
	var mate := str(moment["mate_id"])
	var name := str(moment["mate_name"])
	var person := repo.person(mate)
	var bond := repo.relationship(me, mate)
	var calm := int(person.get("temperament", 10))
	var professional := int(person.get("professionalism", 10))
	var social := int(person.get("sociability", 10))
	var loyal := int(person.get("loyalty", 10))
	var ok := true
	var text := ""
	match choice:
		"side_mate", "side_other", "together", "out":
			return _row(repo, me, moment, choice, person, day, rng)
		"stay":
			if rng.randf() < stay_chance(person, bond):
				ok = repo.set_person_mood(mate, maxi(int(person["happiness"]) + 12, 0), false, "talked into staying by a teammate", day) and _closer(repo, me, mate, 5, day)
				text = "You talked half the night. In the morning %s said they would give it another try." % name
			else:
				ok = _closer(repo, me, mate, 1, day)
				text = "%s heard you out. Their mind is made up, but they were glad you tried." % name
		"luck":
			ok = _closer(repo, me, mate, 4, day)
			text = "%s will not forget that you took it so well." % name
		"tell":
			ok = _manager(repo, me, 6.0, day)
			text = "Your manager was grateful to hear it from you."
			if rng.randf() < 0.3 + social * 0.02:
				ok = ok and _closer(repo, me, mate, -(10 + (20 - calm) / 2), day)
				text += " %s found out who told them." % name
		"go":
			var tired := repo.team.condition(mate)
			ok = _closer(repo, me, mate, 4 + maxi(social - 12, 0) / 2, day)
			if ok and not tired.is_empty():
				ok = repo.team.set_condition(mate, float(tired["tiredness"]) + 10.0, float(tired["confidence"]), float(tired["understanding"]), str(tired["organisation_id"]), str(tired["injury"]), int(tired["out_until"]))
			text = "One drink became four. %s is a good friend to have, and will be tired tomorrow." % name
			var strict := int((OwnManager.picture(repo, me).get("leader", {}) as Dictionary).get(&"professionalism", 10))
			if rng.randf() < 0.2 + strict * 0.02:
				ok = ok and _manager(repo, me, -(4.0 + strict * 0.4), day)
				text += " Your manager heard about it."
		"home":
			text = "You stayed at home. %s went anyway." % name
		"talk":
			if rng.randf() < clampf(0.3 + bond / 120.0 + (professional - 5) * 0.03, 0.05, 0.9):
				ok = _closer(repo, me, mate, 1, day)
				text = "%s took the jacket off again. You watched their next opponent instead." % name
			else:
				ok = _closer(repo, me, mate, -3, day)
				text = "%s called you boring and went alone." % name
		"show":
			ok = _closer(repo, me, mate, 4 + maxi(social - 8, 0) / 2, day)
			text = "You showed %s the city and who sits where. They have one friend here now." % name
		"leave":
			ok = _closer(repo, me, mate, -1, day)
			text = "%s found their way, without your help." % name
		"cheer":
			ok = _closer(repo, me, mate, 3 + maxi(social - 10, 0) / 3, day) and repo.set_person_mood(mate, int(person["happiness"]) + 4, int(person["wants_move"]) == 1, str(person["mood_reason"]), day)
			text = "%s did not believe a word of it, but it helped." % name
		"work":
			ok = _closer(repo, me, mate, 3 if professional >= 11 else -4, day)
			text = ("%s nodded. The next morning they were first on the server." if professional >= 11 else "%s had hoped for something else from a teammate.") % name
		"nothing":
			text = "You gave %s space." % name
		"teach":
			ok = _closer(repo, me, mate, 5 + maxi(loyal - 10, 0) / 3, day) and Memories.remember(repo, mate, "mentored", str(moment["organisation_id"]), day, "", 1.0, me)
			text = "You went through your last matches together. %s wrote everything down." % name
		"brush":
			ok = _closer(repo, me, mate, -4, day)
			text = "%s will not ask you again." % name
	return text if ok else ""


static func _row(repo: CareerRepository, me: String, moment: Dictionary, choice: String, person: Dictionary, day: int, rng: RandomNumberGenerator) -> String:
	var ids: Array[String] = [str(moment["mate_id"]), str(moment["other_id"])]
	var names: Array[String] = [str(moment["mate_name"]), str(moment["other_name"])]
	var people: Array[Dictionary] = [person, repo.person(ids[1])]
	if choice.begins_with("side"):
		var chosen := 0 if choice == "side_mate" else 1
		var ok := _closer(repo, me, ids[chosen], 7, day) and _closer(repo, me, ids[1 - chosen], -(5 + (20 - int(people[1 - chosen].get("temperament", 10))) / 3), day)
		return "%s knows who their friends are. So does %s." % [names[chosen], names[1 - chosen]] if ok else ""
	if choice == "out":
		return "You stayed out of it. They are still not talking." if _closer(repo, me, ids[0], -1, day) else ""
	var bonds := (repo.relationship(me, ids[0]) + repo.relationship(me, ids[1])) / 2.0
	if rng.randf() < peace_chance(people[0], people[1], bonds):
		var ok := _closer(repo, ids[0], ids[1], 28, day) and _closer(repo, me, ids[0], 4, day) and _closer(repo, me, ids[1], 4, day) and _manager(repo, me, 4.0, day)
		return "It got loud, then quiet, then %s laughed. %s and %s are talking again, and everyone knows who did it." % [names[0], names[0], names[1]] if ok else ""
	var failed := _closer(repo, ids[0], ids[1], -6, day) and _closer(repo, me, ids[0], -2, day) and _closer(repo, me, ids[1], -2, day)
	return "You sat %s and %s down together. It made things worse." % [names[0], names[1]] if failed else ""


static func _closer(repo: CareerRepository, first: String, second: String, change: int, day: int) -> bool:
	return repo.set_relationship(first, second, clampi(repo.relationship(first, second) + change, -100, 100), day)


## What it does between the player and whoever leads the team (nothing for a club led by a human).
static func _manager(repo: CareerRepository, player_id: String, change: float, day: int) -> bool:
	var standing := repo.standing.of(player_id)
	return standing.is_empty() or repo.standing.set_bond(player_id, OwnManager.bond_now(standing, day) + change, day)


static func _filled(text: String, row: Dictionary) -> String:
	return text.replace("%1", str(row["mate_name"])).replace("%2", str(row["other_name"]))
