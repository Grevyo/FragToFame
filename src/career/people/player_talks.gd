class_name PlayerTalks
extends RefCounted
## Unhappy players do not only sulk: they go to whoever leads the team. What they get to hear depends on
## who that is and on what the club can give. How they take it depends on who they are, on what is
## already between the two, and on how often they have been there with the same thing. Both a good talk and a
## bad one are remembered ([Memories]) and go with the manager to the next club. Human managers
## answer their players themselves.

const LISTEN: String = "listen"
const FIRM: String = "firm"
const PLACE: String = "place"
const RAISE: String = "raise"
const REST: String = "rest"
const LET_GO: String = "let_go"
const IGNORED: String = "ignored"

const TOPIC_PLACE: String = "place"
const TOPIC_PAY: String = "pay"
const TOPIC_LEVEL: String = "level"
const TOPIC_TEAM: String = "team"
const TOPIC_TIRED: String = "tired"
const TOPIC_TRUST: String = "trust"

## What made them unhappy ([method CareerPeople.mood_target]) → what they come about.
const ABOUT: Dictionary[String, String] = {
	"wants more playing time": TOPIC_PLACE, "hurt by losing their place": TOPIC_PLACE, "feels underpaid": TOPIC_PAY,
	"believes they belong in a higher tier": TOPIC_LEVEL, "team results": TOPIC_LEVEL, "going down still hurts": TOPIC_LEVEL,
	"tension with teammates": TOPIC_TEAM, "worn out by the schedule": TOPIC_TIRED, "a broken promise": TOPIC_TRUST,
	"the club turned down a bid": TOPIC_TRUST, "their manager did not listen": TOPIC_TRUST,
}
## What the player says, and in the news what it was about.
const WORDS: Dictionary[String, Array] = {
	TOPIC_PLACE: ["I'm not here to watch. What do I have to do to play?", "their place in the team"],
	TOPIC_PAY: ["I know what others here earn, and I know what I bring. That doesn't fit together.", "their pay"],
	TOPIC_LEVEL: ["I want to win things while I can. Tell me why I should believe that happens here.", "where the team is going"],
	TOPIC_TEAM: ["It isn't working in the room. I don't want to come in like this every day.", "the mood in the team"],
	TOPIC_TIRED: ["I'm empty. I wake up and don't want to open the game.", "being worn out"],
	TOPIC_TRUST: ["You told me one thing and did another. Why should I still listen?", "what they had been told"],
}
const NAMES: Dictionary[String, String] = {LISTEN: "Hear them out", FIRM: "Tell them to earn it", PLACE: "Promise a starting place",
	RAISE: "Raise their pay", REST: "Give them days off", LET_GO: "Let them look for a new club"}
## How it reads in the news, for the leader.
const DID: Dictionary[String, String] = {LISTEN: "heard them out", FIRM: "told them to earn it", PLACE: "promised a starting place",
	RAISE: "raised their pay", REST: "gave them days off", LET_GO: "told them they may look for a new club", IGNORED: "never found the time"}

## This unhappy, someone may have something to say.
const SPEAKS_AT: int = -14
## Days between two talks of the same player, and how long a human manager can take to answer.
const QUIET_DAYS: int = 75
const ANSWER_DAYS: int = 7
## Being told the same thing again within this time means less and less.
const PATIENCE_DAYS: int = 270
const LEAVE_DAYS: int = 150
const KEEP_DAYS: int = 3 * GameDate.DAYS_PER_YEAR
## Happiness points of a talk that could not have gone better.
const MOOD: float = 16.0
const GOOD: float = 0.3
## A leader who can give a place looks for a player this close to the weakest starter.
const NEAR: float = 3.0


# --- How it goes -------------------------------------------------------------------------------

## How [param person] takes [param answer] about [param topic], about -1.2 (badly) to 1.2. [param gift]:
## the leader's way with people, 0-1. [param trust]: what is between them, -60..60. [param before]: how often they
## have been there with the same thing.
static func taken(answer: String, topic: String, person: Dictionary, gift: float, trust: float, before: int) -> float:
	var of := func(quality: String) -> float: return (float(person.get(quality, 10)) - 10.0) / 10.0
	var between := clampf(trust / 60.0, -1.0, 1.0)
	var value := 0.0
	match answer:
		LISTEN:
			# Words, and only words: they carry far with a gifted speaker, and not twice.
			value = -0.35 + gift * 0.8 + between * 0.4 + float(of.call("sociability")) * 0.15 + float(of.call("professionalism")) * 0.2 - before * 0.35
			if topic == TOPIC_TEAM:
				value += 0.15
			elif topic == TOPIC_PAY and str(person.get("drive", "")) == "money":
				value -= 0.3
		FIRM:
			value = -0.45 + gift * 0.35 + between * 0.4 + float(of.call("professionalism")) * 0.6 + float(of.call("temperament")) * 0.4 \
				- maxf(float(of.call("ego")), 0.0) * 0.5 - before * 0.15
			if topic == TOPIC_TIRED or topic == TOPIC_TRUST:
				value -= 0.4
		PLACE:
			# A promise is worth what the last one was.
			value = 0.75 + float(of.call("ambition")) * 0.2 + minf(between, 0.0) * 1.2 - (0.4 if topic == TOPIC_TRUST else 0.0)
		RAISE:
			value = 0.7 + (0.3 if str(person.get("drive", "")) == "money" else 0.0) - (0.0 if topic == TOPIC_PAY else 0.5)
		REST:
			value = 0.75 - (0.0 if topic == TOPIC_TIRED else 0.8)
		LET_GO:
			value = 0.5 if int(person.get("wants_move", 0)) == 1 else -0.8 - float(of.call("loyalty")) * 0.3
		IGNORED:
			value = -0.7 - maxf(float(of.call("ego")), 0.0) * 0.4
	return clampf(value, -1.2, 1.2)


## What may be answered to a player at a club. A human manager only has what is theirs to decide.
static func options(repo: CareerRepository, org_id: String, player_id: String, topic: String, person: Dictionary) -> Array[String]:
	var contract := repo.active_contract(player_id)
	var human := not repo.manager.manager_of(org_id).is_empty()
	var may := func(duty: String) -> bool: return not human or repo.manager.runs(org_id, duty)
	var found: Array[String] = [LISTEN, FIRM]
	if contract == null:
		return found
	if contract.is_substitute and [TOPIC_PLACE, TOPIC_LEVEL, TOPIC_TRUST].has(topic) and bool(may.call(HumanManager.LINEUP)):
		found.append(PLACE)
	if topic == TOPIC_PAY and bool(may.call(HumanManager.CONTRACTS)) and raise_for(repo, org_id, contract) > contract.monthly_salary:
		found.append(RAISE)
	if topic == TOPIC_TIRED:
		found.append(REST)
	if int(person.get("wants_move", 0)) == 1 and bool(may.call(HumanManager.TRANSFERS)):
		found.append(LET_GO)
	return found


## What a player would earn if they were paid like their teammates for what they can do, as far as the owner's
## wage budget allows.
static func raise_for(repo: CareerRepository, org_id: String, contract: CareerRecords.ContractRecord) -> int:
	var pay := 0.0
	var level := 0.0
	var own := 0.0
	var squad := repo.roster(org_id)
	for member: Dictionary in squad:
		pay += (member["contract"] as CareerRecords.ContractRecord).monthly_salary
		level += float(member["rating"])
		if (member["player"] as CareerRecords.PlayerRecord).id == contract.player_id:
			own = float(member["rating"])
	var size := maxf(squad.size(), 1.0)
	var fair := pay / size * pow(own / maxf(level / size, 1.0), 1.5)
	var plan := repo.board.plan(org_id)
	var room := int(plan.get("wage_budget", 1 << 30)) - roundi(pay) if not plan.is_empty() else 1 << 30
	if repo.organisation_balance(org_id) <= 0:
		room = 0
	return mini(roundi(fair), contract.monthly_salary + maxi(room, 0))


# --- Talks ---------------------------------------------------------------------------------------

## Mondays: some of the unhappy speak up, one at each club. AI leaders answer at once.
static func weekly(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	for left_waiting: Dictionary in repo.talks.overdue(day):
		if not _conclude(repo, left_waiting, IGNORED, day, rng):
			return false
	if GameDate.weekday(day) != 0:
		return true
	var leaders := ManagerDecisions.leaders(repo)
	var talked: Dictionary[String, bool] = {}
	for player: Dictionary in repo.talks.with_something_to_say(SPEAKS_AT, day - QUIET_DAYS):
		var org_id := str(player["organisation_id"])
		var topic: String = ABOUT.get(str(player["mood_reason"]), "")
		# Quiet people keep it to themselves for longer than those who think highly of themselves.
		var speaks := 0.1 + (int(player["sociability"]) + int(player["ego"])) * 0.01 + (0.1 if int(player["wants_move"]) == 1 else 0.0)
		if topic.is_empty() or talked.has(org_id) or not leaders.has(org_id) or str(leaders[org_id]["id"]) != str(player["leader_id"]) or rng.randf() >= speaks:
			continue
		talked[org_id] = true
		var id := repo.talks.open(str(player["player_id"]), org_id, str(player["leader_id"]), day, day + ANSWER_DAYS, topic)
		if id == 0:
			return false
		if bool(leaders[org_id].get("is_human", false)):
			continue
		var talk := repo.talks.talk(id)
		if not _conclude(repo, talk, decide(repo, talk, leaders[org_id], rng), day, rng):
			return false
	return repo.talks.forget(day - KEEP_DAYS)


## What an AI leader answers: what they think works best, which good leaders of people judge better, and what they
## can stand behind.
static func decide(repo: CareerRepository, talk: Dictionary, leader: Dictionary, rng: RandomNumberGenerator) -> String:
	var player_id := str(talk["player_id"])
	var org_id := str(talk["organisation_id"])
	var topic := str(talk["topic"])
	var person := repo.person(player_id)
	var gift := gift_of(leader)
	var trust := _between(repo, player_id, person, str(leader["id"]), int(talk["day"]))
	var before := repo.talks.times(player_id, str(leader["id"]), topic, int(talk["day"]) - PATIENCE_DAYS)
	var best := LISTEN
	var most := -INF
	for answer: String in options(repo, org_id, player_id, topic, person):
		var value := taken(answer, topic, person, gift, trust, before) + rng.randfn(0.0, 0.55 - gift * 0.4)
		match answer:
			PLACE:
				# Loyal leaders only promise what they mean to keep; others say it to have their peace.
				value -= 0.35 if _deserves(repo, org_id, player_id, leader, int(talk["day"])) else 0.6 + int(leader.get(&"loyalty", 10)) * 0.06
			RAISE:
				value -= 0.1 + float(leader.get(&"negotiation", 50)) * 0.004
			FIRM:
				value += (10 - int(leader.get(&"loyalty", 10))) * 0.02
			LET_GO:
				# Nobody gives a good player away while words may still do.
				value -= 0.7 - minf(before * 0.3, 0.6)
		if value > most:
			most = value
			best = answer
	return best


## Whether a leader could give a substitute a place without lying to themselves.
static func _deserves(repo: CareerRepository, org_id: String, player_id: String, leader: Dictionary, day: int) -> bool:
	var own := 0.0
	var lowest := INF
	for member: Dictionary in repo.roster(org_id):
		var player := member["player"] as CareerRecords.PlayerRecord
		var worth := float(member["rating"]) + ManagerDecisions.taste(player.age(day), leader)
		if player.id == player_id:
			own = worth
		elif not (member["contract"] as CareerRecords.ContractRecord).is_substitute and not player.is_human:
			lowest = minf(lowest, worth)
	return own >= lowest - NEAR


## A leader's way with people, 0-1.
static func gift_of(leader: Dictionary) -> float:
	return clampf(float(leader.get(&"motivation", 40)) / 100.0, 0.0, 1.0)


static func _between(repo: CareerRepository, player_id: String, person: Dictionary, leader_id: String, day: int) -> float:
	return float(Memories.about_leader(repo.life.memories_of(player_id), person, leader_id, "", day)["value"])


## The answer is given: what follows from it, how it is taken, and what is remembered.
static func _conclude(repo: CareerRepository, talk: Dictionary, answer: String, day: int, rng: RandomNumberGenerator) -> bool:
	var player_id := str(talk["player_id"])
	var org_id := str(talk["organisation_id"])
	var leader_id := str(talk["leader_id"])
	var topic := str(talk["topic"])
	var person := repo.person(player_id)
	var contract := repo.active_contract(player_id)
	if person.is_empty() or contract == null or contract.organisation_id != org_id or repo.life.manager_of(org_id) != leader_id:
		# One of them has left in the meantime.
		return repo.talks.settle(int(talk["id"]), IGNORED, 0.0)
	var leader: Dictionary = ManagerDecisions.leaders(repo).get(org_id, {})
	var felt := taken(answer, topic, person, gift_of(leader), _between(repo, player_id, person, leader_id, day),
		repo.talks.times(player_id, leader_id, topic, day - PATIENCE_DAYS)) + rng.randf_range(-0.15, 0.15)
	if not repo.talks.settle(int(talk["id"]), answer, felt) or not _carry_out(repo, answer, contract, day):
		return false
	var happiness := clampi(int(person["happiness"]) + roundi(felt * MOOD), -50, 50)
	# A good talk can end the wish to leave; a leader who opens the door does not.
	var leaves := int(person["wants_move"]) == 1
	if answer != LET_GO:
		leaves = (leaves and felt < GOOD) or (felt <= -GOOD and CareerPeople.wants_out(person, happiness, false))
	var reason := str(person["mood_reason"]) if felt > -GOOD else "their manager did not listen"
	if not repo.set_person_mood(player_id, happiness, leaves, reason, day):
		return false
	if felt >= GOOD and answer != LET_GO and not Memories.remember(repo, player_id, "heard", org_id, day, str(WORDS[topic][1]), felt, leader_id):
		return false
	if felt <= -GOOD and not Memories.remember(repo, player_id, "brushed_off", org_id, day, str(WORDS[topic][1]), -felt, leader_id):
		return false
	return _news(repo, talk, answer, felt, leaves, leader, day)


static func _carry_out(repo: CareerRepository, answer: String, contract: CareerRecords.ContractRecord, day: int) -> bool:
	match answer:
		PLACE:
			return SquadPromises.make(repo, contract.player_id, contract.organisation_id, SquadPromises.STARTING, day)
		RAISE:
			return repo.talks.set_salary(contract.id, maxi(raise_for(repo, contract.organisation_id, contract), contract.monthly_salary))
		REST:
			var now := repo.team.condition(contract.player_id)
			# Days off are days the team practises without them.
			return now.is_empty() or repo.team.set_condition(contract.player_id, float(now["tiredness"]) * 0.55, float(now["confidence"]),
				float(now["understanding"]) - 4.0, contract.organisation_id, str(now["injury"]), int(now["out_until"]))
	return true


static func _news(repo: CareerRepository, talk: Dictionary, answer: String, felt: float, leaves: bool, leader: Dictionary, day: int) -> bool:
	var org := repo.get_organisation(str(talk["organisation_id"]))
	var human := repo.manager.manager_of(org.id)
	var about := str(WORDS[str(talk["topic"])][1])
	var nickname := str(talk["nickname"])
	if not human.is_empty():
		var how := "takes it well" if felt >= GOOD else ("will wait and see" if felt > -GOOD else "is hurt and will remember it")
		var text := "Your talk with %s about %s: they %s%s." % [nickname, about, WorldMarket.they(how).replace("takes", "take"), ", and still want to leave" if leaves else ""] \
			if answer != IGNORED else "%s wanted to talk to you about %s and never got an answer. They %s." % [nickname, about, WorldMarket.they(how).replace("takes", "take")]
		return repo.add_news(day, WorldSimulation.NEWS_PEOPLE, WorldSimulation.NOTABLE, text, str(talk["player_id"]), org.id, human)
	# What is said in private only gets out when something comes of it.
	if org.tier > CareerPeople.NEWS_TIERS or (answer != LET_GO and felt > -GOOD and (answer == LISTEN or felt < GOOD)):
		return true
	var name := str(leader.get("name", "the manager"))
	var line := "%s may leave %s after a talk with %s about %s." % [nickname, org.name, name, about]
	if answer != LET_GO:
		line = "%s and %s have talked about %s. %s %s, and %s." % [nickname, name, about, name.substr(name.find(" ") + 1), DID[answer],
			"the air is clear" if felt > 0.0 else "it made things worse"]
	return repo.add_news(day, WorldSimulation.NEWS_PEOPLE, WorldSimulation.MINOR if felt > 0.0 and answer != LET_GO else WorldSimulation.NOTABLE,
		line, str(talk["player_id"]), org.id)


# --- Human managers --------------------------------------------------------------------------------

## The player waiting to talk to a human manager, or {}: the talk with words and options ({answer: name}).
static func waiting(repo: CareerRepository, staff_id: String) -> Dictionary:
	var club := repo.manager.club_of(staff_id)
	if club.is_empty():
		return {}
	var talk := repo.talks.waiting(club, staff_id, repo.current_day())
	if talk.is_empty():
		return {}
	var player_id := str(talk["player_id"])
	var contract := repo.active_contract(player_id)
	if contract == null or contract.organisation_id != club:
		return {}
	var names: Dictionary[String, String] = {}
	for answer: String in options(repo, club, player_id, str(talk["topic"]), repo.person(player_id)):
		names[answer] = NAMES[answer]
		if answer == RAISE:
			names[answer] += " (%s a month)" % CareerCatalog.format_money(raise_for(repo, club, contract))
	return talk.merged({"words": WORDS[str(talk["topic"])][0], "options": names})


## A human manager answers. Returns "" or why not.
static func answer(repo: CareerRepository, staff_id: String, talk_id: int, given: String) -> String:
	var talk := waiting(repo, staff_id)
	if talk.is_empty() or int(talk["id"]) != talk_id:
		return "They no longer want to talk about it."
	if not (talk["options"] as Dictionary).has(given):
		return "Choose an answer."
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return "" if repo.transaction(func() -> bool: return _conclude(repo, talk, given, repo.current_day(), rng)) else "The talk could not be saved."


# --- The dressing room -------------------------------------------------------------------------------

## What the squad of a club thinks of whoever leads it, -60..60 (0 for a new leader).
static func dressing_room(repo: CareerRepository, org_id: String, leader_id: String, day: int) -> float:
	var total := 0.0
	var count := 0
	for member: Dictionary in repo.roster(org_id):
		var player := member["player"] as CareerRecords.PlayerRecord
		if player.is_human:
			continue
		var person := repo.person(player.id)
		if not person.is_empty():
			total += _between(repo, player.id, person, leader_id, day)
			count += 1
	return total / count if count > 0 else 0.0


static func room_word(value: float) -> String:
	if value >= 12.0:
		return "Would go through fire for you"
	if value >= 4.0:
		return "Behind you"
	if value > -4.0:
		return "Undecided"
	return "Doubting you" if value > -10.0 else "Lost"
