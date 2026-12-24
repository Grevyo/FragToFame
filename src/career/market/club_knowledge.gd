class_name ClubKnowledge
extends RefCounted
## What each club has found out about players for itself. Everybody knows a player's reputation; a club
## that has watched someone knows better, as far as the person watching can judge players. Every
## Monday scouts, analysts and managers look at those who could help their team, most of all those
## they know too little about, and a team remembers the opponents it has just played.

## Players watched in a week by someone in each job.
const LOOKS: Dictionary[String, int] = {"scout": 3, "analyst": 1, "manager": 1}
## How far off a look can be (standard deviation), from the worst judge to the best.
const BLUR: Vector2 = Vector2(9.0, 2.0)
## Share of what is still unknown that one look reveals, from the worst judge to the best.
const REVEALED: Vector2 = Vector2(0.15, 0.5)
const HOME_BONUS: float = 0.1
## What facing a player tells a team, next to a proper look.
const FACED: float = 0.3
const FADE: float = 0.93
const FORGOTTEN: float = 6.0
const MOST: float = 96.0
## What a club knew when a career starts.
const FIRST_WEEKS: int = 8


## A report after one more look: {estimate, confidence}. [param before] is {} for a player never watched.
static func after_look(before: Dictionary, truth: float, judgement: float, share: float, rng: RandomNumberGenerator) -> Dictionary:
	var judged := clampf(judgement / 100.0, 0.0, 1.0)
	var seen := truth + rng.randfn(0.0, lerpf(BLUR.x, BLUR.y, judged))
	var known := float(before.get("confidence", 0.0))
	var gain := (MOST - known) * lerpf(REVEALED.x, REVEALED.y, judged) * share
	var weight := maxf(gain / maxf(known + gain, 0.01), 0.12 * share)
	return {"estimate": clampf(lerpf(float(before.get("estimate", seen)), seen, weight), 1.0, 99.0), "confidence": clampf(known + maxf(gain, 0.0), 0.0, MOST)}


## A player's level as a club sees it: reputation, corrected by its own report as far as it trusts it.
static func view(rating: float, report: Dictionary) -> float:
	return rating if report.is_empty() else lerpf(rating, float(report["estimate"]), float(report["confidence"]) / 100.0)


## Mondays, and several weeks at once when nobody knows anything yet.
static func weekly(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	var known := repo.market.reports()
	if GameDate.weekday(day) != 0 and not known.is_empty():
		return true
	var levels: Dictionary[String, int] = {}
	var truths := repo.all_abilities()
	for id: String in truths:
		levels[id] = WorldDevelopment.overall(truths[id])
	var players := repo.transfer_pool(day + 1)
	for free: Dictionary in repo.free_agent_pool():
		players.append({"player_id": free["id"], "preferred_role": free["preferred_role"], "birth_day": free["birth_day"], "rating": free["rating"],
			"region_id": free["region_id"], "organisation_id": "", "tier": 5, "org_reputation": 0, "end_day": day})
	var watchers := _watchers(repo)
	var human := repo.manager.clubs()
	var squads: Dictionary[String, Array] = {}
	for player: Dictionary in players:
		(squads.get_or_add(str(player["organisation_id"]), []) as Array).append(player)
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		var own: Dictionary = known.get_or_add(org.id, {})
		for week: int in (FIRST_WEEKS if own.is_empty() else 1):
			var looks: Array[float] = []
			for watcher: Dictionary in watchers.get(org.id, []):
				for look: int in int(watcher["looks"]):
					looks.append(float(watcher["judgement"]))
			var chosen := _worth_watching(players, squads.get(org.id, []), own, org, int(entry["reputation"]), looks.size(), day, rng)
			if human.has(org.id):
				var brief := repo.board.brief(org.id)
				if not brief.is_empty():
					var fitting: Array[Dictionary] = players.filter(func(player: Dictionary) -> bool: return ScoutBrief.fits(brief, player, day))
					var own_choice := chosen
					chosen = _worth_watching(fitting, squads.get(org.id, []), own, org, int(entry["reputation"]), looks.size(), day, rng)
					chosen.append_array(own_choice.filter(func(player: Dictionary) -> bool: return not fitting.has(player)))
				chosen = _asked_for(repo, org.id, players, chosen, looks.size())
			for i: int in chosen.size():
				var id := str(chosen[i]["player_id"])
				var near := HOME_BONUS if str(chosen[i]["region_id"]) == org.region_id else 0.0
				own[id] = after_look(own.get(id, {}), levels.get(id, 40), looks[i], 1.0 + near, rng)
				if not repo.market.set_report(org.id, id, float(own[id]["estimate"]), float(own[id]["confidence"]), day):
					return false
		if human.has(org.id) and not ScoutBrief.report(repo, org, own, players, squads.get(org.id, []), day):
			return false
	return _faced(repo, known, levels, squads, watchers, day, rng)


## The players a human manager asked about come first; what time is left goes to the staff's own choice.
static func _asked_for(repo: CareerRepository, org_id: String, players: Array[Dictionary], chosen: Array[Dictionary], count: int) -> Array[Dictionary]:
	var wanted := repo.deals.watched(org_id)
	var first: Array[Dictionary] = players.filter(func(player: Dictionary) -> bool: return wanted.has(str(player["player_id"])))
	first.append_array(chosen.filter(func(player: Dictionary) -> bool: return not wanted.has(str(player["player_id"]))))
	return first.slice(0, count)


## The opponents of the past week.
static func _faced(repo: CareerRepository, known: Dictionary[String, Dictionary], levels: Dictionary[String, int], squads: Dictionary[String, Array],
		watchers: Dictionary[String, Array], day: int, rng: RandomNumberGenerator) -> bool:
	for series: Dictionary in repo.management.results_between(day - 7, day - 1):
		var sides: Array[String] = [str(series["home_id"]), str(series["away_id"])]
		for i: int in 2:
			var best := 20.0
			for watcher: Dictionary in watchers.get(sides[i], []):
				best = maxf(best, float(watcher["judgement"]))
			var own: Dictionary = known.get_or_add(sides[i], {})
			for player: Dictionary in squads.get(sides[1 - i], []):
				if int(player["is_substitute"]) == 1:
					continue
				var id := str(player["player_id"])
				own[id] = after_look(own.get(id, {}), levels.get(id, 40), best, FACED, rng)
				if not repo.market.set_report(sides[i], id, float(own[id]["estimate"]), float(own[id]["confidence"]), day):
					return false
	return true


## {org_id: [{judgement, looks}]} for everyone whose job includes watching players.
static func _watchers(repo: CareerRepository) -> Dictionary[String, Array]:
	var abilities := repo.world.staff_abilities(false)
	var found: Dictionary[String, Array] = {}
	for person: Dictionary in repo.world.active_staff():
		if person["organisation_id"] == null or not LOOKS.has(str(person["current_job"])):
			continue
		(found.get_or_add(str(person["organisation_id"]), []) as Array).append({"looks": LOOKS[str(person["current_job"])],
			"judgement": int((abilities.get(str(person["id"]), {}) as Dictionary).get(&"judgement", 30))})
	return found


## Who to look at next: players about as good as the team or better who might come, above all in the
## weakest position, whose contracts run out, and about whom little is known.
static func _worth_watching(players: Array[Dictionary], squad: Array, own: Dictionary, org: CareerRecords.OrganisationRecord, reputation: int,
		count: int, day: int, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var weakest := 99
	var role := ""
	for member: Dictionary in squad:
		if int(member["is_substitute"]) == 0 and int(member["rating"]) < weakest:
			weakest = int(member["rating"])
			role = str(member["preferred_role"])
	var scored: Array[Array] = []
	for player: Dictionary in players:
		if str(player["organisation_id"]) == org.id:
			continue
		var free := str(player["organisation_id"]).is_empty()
		if not free and not WorldMarket.wants_move(int(player["tier"]), int(player["org_reputation"]), org.tier, reputation):
			continue
		var age := GameDate.age(int(player["birth_day"]), day)
		var promise := maxf(22.0 - age, 0.0) * 3.0
		var score := minf(float(player["rating"]) + promise - weakest, 14.0) + (4.0 if str(player["preferred_role"]) == role else 0.0) \
			+ (3.0 if int(player["end_day"]) - day < WorldMarket.EXPIRING_DAYS else 0.0) - maxf(age - 28.0, 0.0) * 1.5 \
			- float((own.get(str(player["player_id"]), {}) as Dictionary).get("confidence", 0.0)) * 0.12 + rng.randfn(0.0, 3.0)
		scored.append([score, player])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var chosen: Array[Dictionary] = []
	for i: int in mini(count, scored.size()):
		chosen.append(scored[i][1])
	return chosen


static func monthly(repo: CareerRepository) -> bool:
	return repo.market.fade_reports(FADE, FORGOTTEN)


## How sure a club is, in words.
static func sure_word(confidence: float) -> String:
	if confidence >= 75.0:
		return "Know them well"
	if confidence >= 45.0:
		return "Good idea"
	return "First impression" if confidence >= 20.0 else "Barely seen"
