class_name OwnManager
extends RefCounted
## A human professional and whoever leads their team. The manager judges them the way they judge everyone
## ([method ManagerDecisions.view]: level, what they have shown lately, age), and by what a human adds: whether they
## turn up to the team's sessions, and what is between the two. Nobody loses a place without being told
## first: the manager names a goal and a day. The player can ask for a place, better pay, another role, a loan or to
## leave, and what they hear depends on who is asked, on how they stand and on how often they have asked.
## Clubs led by a human are left alone: friends talk to each other themselves.
## Nothing here changes how the human plays in the FPS.

const PLACE: String = "ask_place"
const PAY: String = "ask_pay"
const ROLE: String = "ask_role"
const LEAVE: String = "ask_leave"
const LOAN: String = "ask_loan"
const TOPICS: Array[String] = [PLACE, PAY, ROLE, LOAN, LEAVE]
const AGREED: String = "agreed"
const REFUSED: String = "refused"
const GOAL: String = "goal"

## Goals: an average rating over the next maps, or training sessions finished.
const FORM: String = "form"
const WORK: String = "work"
## What depends on a goal.
const KEEP: String = "keep"
const EARN: String = "earn"
const RAISE: String = "raise"
const STAKES: Dictionary[String, String] = {KEEP: "your starting place", EARN: "a starting place", RAISE: "better pay"}

const FORM_MAPS: int = 4
const WORK_SESSIONS: int = 6
const LOOK_BACK: int = 28
## No goal asks for a higher average rating than this, and nobody hears another warning so soon after the last.
const HARDEST: float = 1.1
const WARNING_DAYS: int = 70
## Share of the team's scrims and practice a manager expects the player to play themselves.
const EXPECTED_SHARE: float = 0.25
const BOND_HALF_LIFE: float = 150.0
## Points of a manager's view per point of what is between them.
const BOND_WEIGHT: float = 0.1
const QUIET_DAYS: int = 21
const LISTED_DAYS: int = 120
const JUST_SIGNED: int = 60
const PATIENCE_DAYS: int = 200
## Points an important player can win by insisting.
const PRESSURE: float = 2.0


# --- What they think ---------------------------------------------------------------------------

static func bond_now(standing: Dictionary, day: int) -> float:
	return float(standing.get("bond", 0.0)) * pow(0.5, maxf(day - int(standing.get("bond_day", day)), 0.0) / BOND_HALF_LIFE)


## Points for turning up: [param joined] of [param held] sessions. It matters more to professionals.
static func work_points(joined: int, held: int, leader: Dictionary) -> float:
	if held < 4:
		return 0.0
	return clampf((float(joined) / held - EXPECTED_SHARE) * 0.8 * int(leader.get(&"professionalism", 10)), -3.0, 3.0)


## The rating that would make up [param gap] points in the manager's eyes.
static func target_rating(gap: float) -> float:
	return snappedf(clampf(1.0 + gap / ManagerDecisions.FORM_WEIGHT, 0.9, HARDEST), 0.05)


static func word(value: float) -> String:
	if value >= 5.0:
		return "You are one of the first names on the sheet"
	if value >= 1.5:
		return "Happy with you"
	if value > -1.5:
		return "Has not made up their mind about you"
	return "Has doubts about you" if value > -5.0 else "Is running out of patience with you"


## Everything between a human professional and their manager, or {} without a club or anybody in charge:
## {contract, leader, standing, form {maps, rating}, joined, held, shown, work, bond, opinion, worth, rival, rival_worth, place}.
## [code]lowest[/code] is the least a manager thinks of an AI starter: whoever is below all of them is at risk.
## The rival is the best substitute for a starter, the weakest starter for a substitute ({} when there is none).
static func picture(repo: CareerRepository, player_id: String) -> Dictionary:
	var contract := repo.active_contract(player_id)
	if contract == null:
		return {}
	var day := repo.current_day()
	var org_id := contract.organisation_id
	var leader: Dictionary = ManagerDecisions.leaders(repo).get(org_id, {})
	if leader.is_empty():
		return {}
	var standing := repo.standing.of(player_id)
	if str(standing.get("organisation_id", "")) != org_id or str(standing.get("leader_id", "")) != str(leader["id"]):
		standing = {}
	var form := repo.form_since(player_id, day - ManagerDecisions.FORM_DAYS)
	var level := float(repo.perceived_rating(player_id))
	var age := repo.get_player(player_id).age(day)
	var joined := 0
	var held := 0
	for session: Dictionary in repo.team.sessions(org_id, maxi(day - LOOK_BACK, contract.start_day), day):
		if [String(TeamSessions.SCRIM), String(TeamSessions.INDIVIDUAL)].has(str(session["activity"])):
			joined += 1 if int(session["played"]) == 1 else 0
			held += 1 if int(session["played"]) == 1 or int(session["day"]) < day else 0
	var seen := ManagerDecisions.view(level, age, form, leader)
	var shown := seen - level - ManagerDecisions.taste(age, leader)
	var work := work_points(joined, held, leader)
	var bond := bond_now(standing, day)
	var opinion := shown + work + bond * BOND_WEIGHT
	var found := {"contract": contract, "leader": leader, "standing": standing, "form": form, "joined": joined, "held": held, "shown": shown,
		"work": work, "bond": bond, "opinion": opinion, "worth": seen + work + bond * BOND_WEIGHT
			+ SquadPromises.weight(repo.market.promises().get(player_id, {}), org_id, leader)}
	found.merge(_rival(repo, contract, leader, level, day))
	return found


static func _rival(repo: CareerRepository, contract: CareerRecords.ContractRecord, leader: Dictionary, level: float, day: int) -> Dictionary:
	var ratings := repo.management.ratings_since(day - ManagerDecisions.FORM_DAYS)
	var promises := repo.market.promises()
	var rival: Dictionary = {}
	var worth := 0.0
	var lowest := INF
	var starters := 0
	var place := 1
	for member: Dictionary in repo.roster(contract.organisation_id):
		var theirs := member["contract"] as CareerRecords.ContractRecord
		var player := member["player"] as CareerRecords.PlayerRecord
		starters += 0 if theirs.is_substitute else 1
		if player.id == contract.player_id:
			continue
		place += 1 if float(member["rating"]) > level else 0
		if player.is_human:
			continue
		var value := ManagerDecisions.view(float(member["rating"]), player.age(day), ratings.get(player.id, {}), leader) \
			+ SquadPromises.weight(promises.get(player.id, {}), contract.organisation_id, leader)
		if not theirs.is_substitute:
			lowest = minf(lowest, value)
		if theirs.is_substitute == contract.is_substitute:
			continue
		if rival.is_empty() or (value < worth if contract.is_substitute else value > worth):
			rival = member
			worth = value
	return {"rival": rival, "rival_worth": worth, "starters": starters, "place": place, "lowest": lowest}


# --- The manager comes to the player ---------------------------------------------------------------

## Every evening: a new manager introduces themselves, goals are settled, and on Mondays the place is looked at.
static func daily(repo: CareerRepository, day: int, _rng: RandomNumberGenerator) -> bool:
	for human: CareerRecords.PlayerRecord in repo.human_players():
		if not _look_at(repo, human.id, day):
			return false
	return true


static func _look_at(repo: CareerRepository, player_id: String, day: int) -> bool:
	var now := picture(repo, player_id)
	if now.is_empty() or bool((now["leader"] as Dictionary)["is_human"]):
		return repo.standing.of(player_id).is_empty() or repo.standing.forget(player_id)
	if (now["standing"] as Dictionary).is_empty():
		return _introduce(repo, player_id, now, day)
	if _match_booked(repo, player_id):
		return true
	var contract := now["contract"] as CareerRecords.ContractRecord
	if contract.is_substitute and int(now["starters"]) < CareerFixtures.TEAM_SIZE:
		return _into_the_five(repo, player_id, now, day, "We are short of people. You play.")
	if not str((now["standing"] as Dictionary)["goal"]).is_empty():
		return _settle_goal(repo, player_id, now, day)
	if GameDate.weekday(day) != 0 or (now["rival"] as Dictionary).is_empty():
		return true
	var gap := float(now["rival_worth"]) - float(now["worth"])
	var margin := _margin(repo, player_id, now, day)
	if contract.is_substitute and gap <= -margin:
		return _into_the_five(repo, player_id, now, day, "You have earned it. You start from now on.")
	var warned := int((now["standing"] as Dictionary)["due_day"]) > 0 and day - int((now["standing"] as Dictionary)["made_day"]) < WARNING_DAYS
	if not contract.is_substitute and not warned and float(now["worth"]) <= float(now["lowest"]) and gap > margin and day - contract.start_day >= LOOK_BACK:
		return _warn(repo, player_id, now, gap - margin, day)
	return true


static func _margin(repo: CareerRepository, player_id: String, now: Dictionary, day: int) -> float:
	var own := repo.get_player(player_id).age(day)
	var other := ((now["rival"] as Dictionary)["player"] as CareerRecords.PlayerRecord).age(day)
	var bench := (now["contract"] as CareerRecords.ContractRecord).is_substitute
	return ManagerDecisions.takeover_margin(own if bench else other, other if bench else own, now["leader"])


## A series map or a trial that is booked is played by whoever it was booked for.
static func _match_booked(repo: CareerRepository, player_id: String) -> bool:
	return repo.pending_fixtures(player_id).any(func(booked: CareerFixture) -> bool: return booked.setup.competition != CareerFixtures.COMPETITION)


static func _introduce(repo: CareerRepository, player_id: String, now: Dictionary, day: int) -> bool:
	var before := repo.standing.of(player_id)
	var contract := now["contract"] as CareerRecords.ContractRecord
	var leader := now["leader"] as Dictionary
	if not repo.standing.begin(player_id, contract.organisation_id, str(leader["id"]), day):
		return false
	var line := "Turn up, work and show me what you can do. The rest follows."
	if int(leader.get(&"professionalism", 10)) >= 14:
		line = "I look at who trains and who doesn't. Be there for the sessions and we will get on."
	elif int(leader.get(&"youth_trust", 10)) >= 14:
		line = "I don't care how old anyone is. Whoever plays well for me plays."
	elif int(leader.get(&"loyalty", 10)) >= 14:
		line = "I stand by my players, also when it goes badly. I expect the same from you."
	# Someone new in charge is news; the one who signed the player is known already.
	if not before.is_empty() and str(before["organisation_id"]) == contract.organisation_id:
		return _say(repo, player_id, now, line, day, "%s now leads your team. What you were to the last one no longer counts." % leader["name"], WorldSimulation.HEADLINE)
	return repo.standing.set_said(player_id, line, day)


## Someone else is closer to the place: the player hears what is asked of them, and until when.
static func _warn(repo: CareerRepository, player_id: String, now: Dictionary, missing: float, day: int) -> bool:
	var leader := now["leader"] as Dictionary
	var rival := ((now["rival"] as Dictionary)["player"] as CareerRecords.PlayerRecord).nickname
	var days := 14 + int(leader.get(&"loyalty", 10))
	# Who never trains is told to train; the others to play better.
	var goal := WORK if float(now["work"]) <= -1.0 else FORM
	var target := float(WORK_SESSIONS) if goal == WORK else target_rating(float(now["shown"]) + missing)
	return _set_goal(repo, player_id, goal, KEEP, target, day, day + days) and _say(repo, player_id, now,
		"%s is ahead of you for the place at the moment. %s by %s, or they play." % [rival, _demand(goal, target), GameDate.format(day + days)], day,
		"%s warns you: %s may take your place. %s by %s." % [leader["name"], rival, _demand(goal, target), GameDate.format(day + days)], WorldSimulation.HEADLINE)


static func _demand(goal: String, target: float) -> String:
	return "Finish %d training sessions" % roundi(target) if goal == WORK else "Average a rating of %.2f over %d maps or more" % [target, FORM_MAPS]


static func _set_goal(repo: CareerRepository, player_id: String, goal: String, stake: String, target: float, day: int, due_day: int) -> bool:
	return repo.standing.set_goal(player_id, goal, stake, target, day, due_day, _counted(repo, player_id, goal, day))


static func _counted(repo: CareerRepository, player_id: String, goal: String, since_day: int) -> Vector2:
	if goal == WORK:
		return Vector2(repo.standing.sessions_since(player_id, since_day), 0.0)
	var form := repo.form_since(player_id, since_day)
	return Vector2(float(form["maps"]), float(form["rating"]) * float(form["maps"]))


## How a goal is going: {goal, stake, target, due_day, text, count, value, met}, or {} without one.
static func progress(repo: CareerRepository, player_id: String, standing: Dictionary) -> Dictionary:
	var goal := str(standing.get("goal", ""))
	if goal.is_empty():
		return {}
	var counted := _counted(repo, player_id, goal, int(standing["made_day"])) - Vector2(int(standing["before_count"]), float(standing["before_total"]))
	var count := maxi(roundi(counted.x), 0)
	var target := float(standing["target"])
	var value := counted.y / count if goal == FORM and count > 0 else 0.0
	var done := "%d of %d sessions" % [count, roundi(target)] if goal == WORK else ("no maps yet" if count == 0 else "%.2f over %d map%s" % [value, count, "" if count == 1 else "s"])
	return {"goal": goal, "stake": str(standing["stake"]), "target": target, "due_day": int(standing["due_day"]), "count": count, "value": value,
		"text": _demand(goal, target), "done": done, "met": count >= roundi(target) if goal == WORK else count >= FORM_MAPS and value >= target - 0.005}


static func _settle_goal(repo: CareerRepository, player_id: String, now: Dictionary, day: int) -> bool:
	var standing := now["standing"] as Dictionary
	var going := progress(repo, player_id, standing)
	var met := bool(going["met"])
	if not met and day < int(standing["due_day"]):
		return true
	var contract := now["contract"] as CareerRecords.ContractRecord
	var stake := str(standing["stake"])
	if not repo.standing.clear_goal(player_id) or not repo.standing.set_bond(player_id, float(now["bond"]) + (12.0 if met else -8.0), day):
		return false
	if met:
		if stake == EARN and contract.is_substitute:
			return _into_the_five(repo, player_id, now, day, "You did what I asked (%s). You start." % going["done"])
		if stake == RAISE:
			var pay := PlayerTalks.raise_for(repo, contract.organisation_id, contract)
			if pay > contract.monthly_salary:
				return _pay(repo, player_id, now, pay, day)
			return _say(repo, player_id, now, "You did your part, but the owner has no money left for it. I will not forget it.", day,
				"You met your goal, but your club cannot pay you more at the moment.", WorldSimulation.HEADLINE)
		return _say(repo, player_id, now, "That is what I wanted to see (%s). The place is yours." % going["done"], day,
			"You did what your manager asked. You keep your place.", WorldSimulation.HEADLINE)
	if stake == KEEP and not contract.is_substitute and not (now["rival"] as Dictionary).is_empty():
		if float(now["rival_worth"]) > float(now["worth"]) and float(now["worth"]) <= float(now["lowest"]):
			return _out_of_the_five(repo, player_id, now, str(going["done"]), day)
		return _say(repo, player_id, now, "Not what I asked for (%s), but nobody else did better. You stay in, for now." % going["done"], day,
			"You missed your manager's goal (%s), but keep your place." % going["done"], WorldSimulation.HEADLINE)
	return _say(repo, player_id, now, "We had a deal, and it did not happen (%s)." % going["done"], day,
		"You missed your manager's goal (%s)." % going["done"], WorldSimulation.HEADLINE)


static func _into_the_five(repo: CareerRepository, player_id: String, now: Dictionary, day: int, line: String) -> bool:
	var contract := now["contract"] as CareerRecords.ContractRecord
	var out: Dictionary = now["rival"]
	if int(now["starters"]) >= CareerFixtures.TEAM_SIZE:
		if out.is_empty():
			return true
		if not repo.set_contract_substitute((out["contract"] as CareerRecords.ContractRecord).id, true) \
				or not Memories.remember(repo, (out["player"] as CareerRecords.PlayerRecord).id, "dropped", contract.organisation_id, day):
			return false
	return repo.set_contract_substitute(contract.id, false) and repo.standing.clear_goal(player_id) and _say(repo, player_id, now, line, day,
		"%s brings you into the starting five." % (now["leader"] as Dictionary)["name"], WorldSimulation.HEADLINE)


static func _out_of_the_five(repo: CareerRepository, player_id: String, now: Dictionary, done: String, day: int) -> bool:
	var contract := now["contract"] as CareerRecords.ContractRecord
	var rival := now["rival"] as Dictionary
	var newcomer := rival["player"] as CareerRecords.PlayerRecord
	return repo.set_contract_substitute((rival["contract"] as CareerRecords.ContractRecord).id, false) and repo.set_contract_substitute(contract.id, true) \
		and Memories.remember(repo, newcomer.id, "chance", contract.organisation_id, day) \
		and _say(repo, player_id, now, "I told you what I needed, and it did not come (%s). %s plays now. Come and see me when you want to fight for it." % [done, newcomer.nickname], day,
			"You lose your starting place to %s. Your manager had asked for more (%s)." % [newcomer.nickname, done], WorldSimulation.HEADLINE)


static func _pay(repo: CareerRepository, player_id: String, now: Dictionary, salary: int, day: int) -> bool:
	return repo.talks.set_salary((now["contract"] as CareerRecords.ContractRecord).id, salary) and _say(repo, player_id, now,
		"You are worth it. You get %s a month from now on." % CareerCatalog.format_money(salary), day,
		"Your club raises your pay to %s a month." % CareerCatalog.format_money(salary), WorldSimulation.HEADLINE)


## What the manager says is kept for the page; [param headline] (if any) goes to the player's news.
static func _say(repo: CareerRepository, player_id: String, now: Dictionary, line: String, day: int, headline: String = "", importance: int = WorldSimulation.NOTABLE) -> bool:
	return repo.standing.set_said(player_id, line, day) and (headline.is_empty() or repo.add_news(day, WorldSimulation.NEWS_PEOPLE, importance, headline,
		player_id, (now["contract"] as CareerRecords.ContractRecord).organisation_id, player_id))


## A promise made when the player signed or stayed has come due. Someone who broke their word stands in nobody's way.
static func promise_due(repo: CareerRepository, player_id: String, what: String, kept: bool, share: float, day: int) -> bool:
	var now := picture(repo, player_id)
	if now.is_empty() or (now["standing"] as Dictionary).is_empty() or bool((now["leader"] as Dictionary)["is_human"]):
		return true
	var played := roundi(share * 100.0)
	if kept:
		return repo.standing.set_bond(player_id, float(now["bond"]) + 6.0, day) and _say(repo, player_id, now, "I promised you %s, and I kept it." % what, day,
			"Your manager kept their word: you played %d%% of the team's maps." % played)
	return repo.standing.set_listed(player_id, day) and _say(repo, player_id, now, "I promised you %s and could not keep it. If you want to go, I won't stand in your way." % what, day,
		"You were promised %s, but played %d%% of the team's maps. Your club lets others know that you may leave." % [what, played], WorldSimulation.HEADLINE)


## The manager learns that the player's agent has been calling other clubs.
static func heard_of_calls(repo: CareerRepository, player_id: String, day: int) -> bool:
	var now := picture(repo, player_id)
	if now.is_empty() or (now["standing"] as Dictionary).is_empty() or bool((now["leader"] as Dictionary)["is_human"]):
		return true
	var cost := OwnAgent.LEAK_COST + int((now["leader"] as Dictionary).get(&"loyalty", 10)) * 0.4
	return repo.standing.set_bond(player_id, float(now["bond"]) - cost, day) and _say(repo, player_id, now,
		"I hear your agent is calling other clubs. I would rather have heard it from you.", day, "Your manager has found out that your agent is looking for another club for you.", WorldSimulation.HEADLINE)


# --- The player goes to the manager -----------------------------------------------------------------

## Why [param topic] cannot be brought up now, or "".
static func not_now(repo: CareerRepository, player_id: String, topic: String, now: Dictionary) -> String:
	if now.is_empty():
		return "Nobody leads your team at the moment."
	var leader := now["leader"] as Dictionary
	if bool(leader["is_human"]):
		return "A friend leads your team. Talk to them yourself."
	if (now["standing"] as Dictionary).is_empty():
		return "You have only just met. They will find time for you today."
	if not TOPICS.has(topic):
		return "Choose what to talk about."
	var contract := now["contract"] as CareerRecords.ContractRecord
	var day := repo.current_day()
	if [PAY, LOAN, LEAVE].has(topic) and repo.market.loans().has(player_id):
		return "You are here on loan. That is a matter for your own club."
	if topic == PLACE and not contract.is_substitute:
		return "You are in the starting five."
	if topic == PAY and day - contract.start_day < JUST_SIGNED:
		return "You have only just signed. Ask from %s." % GameDate.format(contract.start_day + JUST_SIGNED)
	if topic == LEAVE and is_listed(now["standing"], day):
		return "Other clubs know that you may leave."
	if topic == LEAVE and day - contract.start_day < JUST_SIGNED:
		return "You have only just signed. Give it time until %s." % GameDate.format(contract.start_day + JUST_SIGNED)
	if [PLACE, PAY].has(topic) and not str((now["standing"] as Dictionary)["goal"]).is_empty():
		return "You have a goal to reach first."
	if topic == LOAN and not contract.is_substitute:
		return "You play here. Loans are for those who don't."
	if topic == LOAN and contract.end_day < Loans.over_on(day) + Loans.LEFT_AFTER:
		return "Your contract ends too soon for a loan."
	var last := repo.standing.last_asked(player_id, str(leader["id"]), topic)
	return "" if last < 0 or day - last >= QUIET_DAYS else "You talked about this on %s. Ask again from %s." % [GameDate.format(last), GameDate.format(last + QUIET_DAYS)]


## Whether the club a player is at ([param org_id], "" for the one in the standing) has let others know they may go.
static func is_listed(standing: Dictionary, day: int, org_id: String = "") -> bool:
	if not org_id.is_empty() and str(standing.get("organisation_id", "")) != org_id:
		return false
	return int(standing.get("listed_day", -1)) >= 0 and day - int(standing["listed_day"]) < LISTED_DAYS


## The player asks for something; [param detail]: the role wanted. Insisting helps those the team cannot do without,
## and leaves its mark on anyone. Returns "" or why it was not possible; the answer is in the standing.
static func ask(repo: CareerRepository, player_id: String, topic: String, detail: String = "", insist: bool = false) -> String:
	var now := picture(repo, player_id)
	var problem := not_now(repo, player_id, topic, now)
	if not problem.is_empty():
		return problem
	if topic == ROLE and (not CareerCatalog.ROLES.has(StringName(detail)) or StringName(detail) == (now["contract"] as CareerRecords.ContractRecord).role):
		return "Choose another role."
	if [PLACE, ROLE].has(topic) and _match_booked(repo, player_id):
		return "Play your match first."
	var leader := now["leader"] as Dictionary
	var day := repo.current_day()
	var before := repo.talks.times(player_id, str(leader["id"]), topic, day - PATIENCE_DAYS)
	var push := PRESSURE if insist and float(now["opinion"]) > 0.0 else 0.0
	var ok := repo.transaction(func() -> bool:
		var id := repo.talks.open(player_id, (now["contract"] as CareerRecords.ContractRecord).organisation_id, str(leader["id"]), day, day, topic)
		if id == 0:
			return false
		# Asking again and again wears people down, insisting hurts, and hot heads take it worst.
		var cost := before * 1.5 + ((5.0 + maxf(10.0 - int(leader.get(&"temperament", 10)), 0.0) * 0.6) if insist else 0.0)
		if cost > 0.0 and not repo.standing.set_bond(player_id, float(now["bond"]) - cost, day):
			return false
		var answer := ""
		match topic:
			PLACE:
				answer = _asked_place(repo, player_id, now, push, day)
			PAY:
				answer = _asked_pay(repo, player_id, now, push, day)
			ROLE:
				answer = _asked_role(repo, player_id, now, StringName(detail), push, day)
			LOAN:
				answer = _asked_loan(repo, player_id, now, day)
			LEAVE:
				answer = _asked_leave(repo, player_id, now, before, insist, day)
		return not answer.is_empty() and repo.talks.settle(id, answer, 0.0))
	return "" if ok else "The talk could not be saved."


static func _answered(ok: bool, answer: String) -> String:
	return answer if ok else ""


static func _asked_place(repo: CareerRepository, player_id: String, now: Dictionary, push: float, day: int) -> String:
	if (now["rival"] as Dictionary).is_empty():
		return _answered(_say(repo, player_id, now, "There is nobody I could take out for you at the moment.", day), REFUSED)
	var gap := float(now["rival_worth"]) - float(now["worth"])
	var rival := ((now["rival"] as Dictionary)["player"] as CareerRecords.PlayerRecord).nickname
	if gap <= push:
		return _answered(_into_the_five(repo, player_id, now, day, "You are right. You play for %s from now on. Make it count." % rival), AGREED)
	var goal := WORK if float(now["work"]) <= -1.0 else FORM
	var target := float(WORK_SESSIONS) if goal == WORK else target_rating(float(now["shown"]) + gap - push)
	var due := day + 28
	return _answered(_set_goal(repo, player_id, goal, EARN, target, day, due) and _say(repo, player_id, now,
		"%s is ahead of you, but not for good. %s by %s and you start." % [rival, _demand(goal, target), GameDate.format(due)], day), GOAL)


static func _asked_pay(repo: CareerRepository, player_id: String, now: Dictionary, push: float, day: int) -> String:
	var contract := now["contract"] as CareerRecords.ContractRecord
	var fair := PlayerTalks.raise_for(repo, contract.organisation_id, contract)
	if fair < contract.monthly_salary * 1.05:
		var short := repo.organisation_balance(contract.organisation_id) <= 0
		return _answered(_say(repo, player_id, now, "The club has no money for it." if short else
			"You earn what your teammates earn for the same level. Become better than them and we talk again.", day), REFUSED)
	if float(now["opinion"]) + push >= 0.0:
		return _answered(_pay(repo, player_id, now, fair, day), AGREED)
	var target := target_rating(1.0 - float(now["opinion"]))
	var due := day + 28
	return _answered(_set_goal(repo, player_id, FORM, RAISE, target, day, due) and _say(repo, player_id, now,
		"Show me first. %s by %s, and I go to the owner for you." % [_demand(FORM, target), GameDate.format(due)], day), GOAL)


## How well someone looks for a role, from what can be seen of them.
static func role_look(seen: Dictionary, role: StringName) -> float:
	var total := 0.0
	var focus: Array = CareerCatalog.ROLE_FOCUS[role]
	for ability: StringName in focus:
		total += float(seen.get(ability, 50))
	return total / focus.size()


static func _asked_role(repo: CareerRepository, player_id: String, now: Dictionary, role: StringName, push: float, day: int) -> String:
	var contract := now["contract"] as CareerRecords.ContractRecord
	var holder: Dictionary = {}
	for member: Dictionary in repo.roster(contract.organisation_id):
		var theirs := member["contract"] as CareerRecords.ContractRecord
		if theirs.role == role and theirs.player_id != player_id and theirs.is_substitute == contract.is_substitute:
			holder = member
			break
	var name := CareerCatalog.role_name(role)
	if not holder.is_empty():
		var other := holder["player"] as CareerRecords.PlayerRecord
		if other.is_human:
			return _answered(_say(repo, player_id, now, "%s plays that role. Settle it between you." % other.nickname, day), REFUSED)
		var own := role_look(repo.perceived(player_id), role) + float(now["bond"]) * BOND_WEIGHT + push
		var theirs := role_look(repo.perceived(other.id), role)
		if own < theirs:
			return _answered(_say(repo, player_id, now, "%s is better in that role: I see them at %d, and you at %d." % [other.nickname, roundi(theirs),
				roundi(role_look(repo.perceived(player_id), role))], day), REFUSED)
		# Whoever makes way does not thank the player for it.
		if not repo.set_contract_role((holder["contract"] as CareerRecords.ContractRecord).id, contract.role) \
				or not repo.set_relationship(player_id, other.id, repo.relationship(player_id, other.id) - 6, day):
			return ""
	return _answered(repo.set_contract_role(contract.id, role) and _say(repo, player_id, now, "Good, we try it. You are our %s now." % name, day,
		"You change roles: %s." % name), AGREED)


static func _asked_loan(repo: CareerRepository, player_id: String, now: Dictionary, day: int) -> String:
	var contract := now["contract"] as CareerRecords.ContractRecord
	var parent := repo.get_organisation(contract.organisation_id)
	if repo.roster(parent.id).size() <= CareerFixtures.TEAM_SIZE or repo.market.share_played(player_id, parent.id, day - Loans.SHARE_DAYS) > Loans.PLAYS_ENOUGH:
		return _answered(_say(repo, player_id, now, "I need you here. We are not enough people without you.", day), REFUSED)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s|loan|%d" % [player_id, day])
	var member := {"player": repo.get_player(player_id), "contract": contract, "rating": repo.perceived_rating(player_id)}
	var host := Loans.host_for(repo, repo.organisations(), repo.market.reports(), ManagerDecisions.leaders(repo), member, parent, day, rng)
	if host.is_empty():
		return _answered(_say(repo, player_id, now, "There is no level below ours to send you to." if parent.tier >= 4 else
			"I asked around. Nobody below us would start you at the moment.", day), REFUSED)
	var org := host["org"] as CareerRecords.OrganisationRecord
	var place := (host["weakest"] as Dictionary)["contract"] as CareerRecords.ContractRecord
	return _answered(repo.insert_offer({"id": Ids.seeded("ofr", rng), "player_id": player_id, "organisation_id": org.id, "kind": CareerOffers.KIND_LOAN, "role": String(place.role),
		"monthly_salary": contract.monthly_salary, "years": 1, "created_day": day, "expires_day": day + CareerOffers.OPEN_DAYS}) and _say(repo, player_id, now,
		"Go and play. %s would start you until %s. Show it there and we talk again. You can answer from Home." % [org.name, GameDate.format(Loans.over_on(day))], day), AGREED)


static func _asked_leave(repo: CareerRepository, player_id: String, now: Dictionary, before: int, insist: bool, day: int) -> String:
	var contract := now["contract"] as CareerRecords.ContractRecord
	var gap := 0.0 if (now["rival"] as Dictionary).is_empty() else float(now["worth"]) - float(now["rival_worth"])
	# Easy to let go: on the bench, out of favour, or asking for the third time.
	var willing := before * 0.4 + (0.6 if contract.is_substitute else -clampf(gap / 10.0, 0.0, 1.0)) - float(now["opinion"]) * 0.08 + (0.25 if insist else 0.0)
	if willing <= 0.0:
		return _answered(repo.standing.set_bond(player_id, float(now["bond"]) - 4.0, day) and _say(repo, player_id, now,
			"No. I build this team around people like you. Talk to me again when you have thought about it.", day), REFUSED)
	return _answered(repo.standing.set_listed(player_id, day) and repo.standing.set_bond(player_id, float(now["bond"]) - 6.0, day) and _say(repo, player_id, now,
		"I won't hold anyone who wants to go. If somebody comes with a fair offer, you can leave.", day,
		"Your club lets others know that you may leave."), AGREED)
