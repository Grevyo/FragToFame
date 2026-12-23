class_name WorldRankings
extends RefCounted
## The world ranking: where every organisation stands from what it did over the last year, worked out
## again every Monday. It decides invitations, seedings and who goes down when somebody comes up.
##
## Three things count, each fading with time: the best wins (who was beaten, and where), the prize
## money won, and how often a team beats opponents of its level. A team with few recent series is
## judged partly by its name (reputation) until its results speak for themselves.
## The ranking follows recorded results; it is separate from reputation and from hidden abilities.

const WINDOW_DAYS: int = 365
## Results count fully this long, then fade to nothing at the end of the window.
const FRESH_DAYS: int = 60
const BEST_WINS: int = 12
## Weight of a competition by tier.
const TIER_WEIGHT: Dictionary[int, float] = {1: 1.0, 2: 0.8, 3: 0.55, 4: 0.4}
## Even a win over the weakest opponent is worth this share of one over the best.
const LEAST_OPPONENT: float = 0.25
const VENUE_BONUS: float = 1.15
## Prize money in a year that counts as everything there is to win.
const FULL_PRIZES: float = 900000.0
const WINS_SHARE: float = 0.5
const PRIZE_SHARE: float = 0.25
const FORM_SHARE: float = 0.25
## Recent series after which only results count.
const FULL_EVIDENCE: float = 14.0
const TOP_POINTS: int = 1000


## Ranks the world when it never was, and every Monday.
static func ensure(repo: CareerRepository, day: int) -> bool:
	var last := repo.circuit.ranked_on()
	if last == day or (last >= 0 and GameDate.weekday(day) != 0 and day - last < 7):
		return true
	var names: Dictionary[String, String] = {}
	var reputations: Dictionary[String, int] = {}
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		names[org.id] = org.name
		reputations[org.id] = int(entry["reputation"])
	var standing: Dictionary[String, float] = {}
	var before := repo.circuit.ranking()
	var top := maxf(float(before[0]["points"]), 1.0) if not before.is_empty() else 1.0
	for row: Dictionary in before:
		standing[str(row["organisation_id"])] = int(row["points"]) / top
	var rows := rank(reputations, standing, repo.circuit.results_since(day - WINDOW_DAYS), repo.circuit.prizes_since(day - WINDOW_DAYS), day)
	if rows.is_empty() or not repo.circuit.set_ranking(rows, day):
		return rows.is_empty()
	var leader := str(rows[0]["organisation_id"])
	if before.is_empty() or str(before[0]["organisation_id"]) == leader:
		return true
	return repo.add_news(day, WorldSimulation.NEWS_SEASON, WorldSimulation.NOTABLE,
		"%s are the new number one of the world ranking, ahead of %s." % [names[leader], names.get(str(before[0]["organisation_id"]), "the rest")],
		"", leader)


## {organisation_id, points} for everyone in [param reputations], best first. [param standing]: how
## strong each team was ranked before (0..1; reputation stands in for the unranked).
static func rank(reputations: Dictionary[String, int], standing: Dictionary[String, float], results: Array[Dictionary],
		prizes: Array[Dictionary], day: int) -> Array[Dictionary]:
	var wins: Dictionary[String, Array] = {}
	var form: Dictionary[String, Vector2] = {}
	var evidence: Dictionary[String, float] = {}
	for result: Dictionary in results:
		var fresh := freshness(day - int(result["scheduled_day"]))
		var home_won := int(result["home_maps"]) > int(result["away_maps"])
		for side: Array in [[str(result["home_id"]), str(result["away_id"]), home_won], [str(result["away_id"]), str(result["home_id"]), not home_won]]:
			var own := str(side[0])
			var opponent := _strength(str(side[1]), standing, reputations)
			var worth := lerpf(LEAST_OPPONENT, 1.0, opponent)
			evidence[own] = evidence.get(own, 0.0) + fresh
			# Losing to a weak team costs the most, beating a strong one brings the most.
			var tally: Vector2 = form.get(own, Vector2.ZERO)
			form[own] = tally + (Vector2(worth, worth) if bool(side[2]) else Vector2(0.0, 1.0 + LEAST_OPPONENT - worth)) * fresh
			if bool(side[2]):
				(wins.get_or_add(own, []) as Array).append(worth * fresh * float(TIER_WEIGHT.get(int(result["tier"]), 0.4))
					* (VENUE_BONUS if int(result["at_venue"]) == 1 else 1.0))
	var money: Dictionary[String, float] = {}
	for prize: Dictionary in prizes:
		var org_id := str(prize["organisation_id"])
		money[org_id] = money.get(org_id, 0.0) + int(prize["prize"]) * freshness(day - int(prize["completed_day"]))
	var rows: Array[Dictionary] = []
	for org_id: String in reputations:
		var best: Array = wins.get(org_id, [])
		best.sort()
		var total := 0.0
		for index: int in mini(BEST_WINS, best.size()):
			total += float(best[best.size() - 1 - index])
		var tally: Vector2 = form.get(org_id, Vector2.ZERO)
		var earned := WINS_SHARE * minf(total / BEST_WINS, 1.0) + PRIZE_SHARE * sqrt(minf(money.get(org_id, 0.0) / FULL_PRIZES, 1.0)) \
			+ FORM_SHARE * (tally.x / tally.y if tally.y > 0.0 else 0.0)
		var known := minf(evidence.get(org_id, 0.0) / FULL_EVIDENCE, 1.0)
		var by_name := pow(reputations[org_id] / 100.0, 1.5) * 0.75
		rows.append({"organisation_id": org_id, "points": roundi(TOP_POINTS * lerpf(by_name, earned, known))})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["points"] > b["points"] if a["points"] != b["points"] else str(a["organisation_id"]) < str(b["organisation_id"]))
	return rows


## What a result [param days] ago still counts (1..0).
static func freshness(days: int) -> float:
	return clampf(1.0 - float(days - FRESH_DAYS) / (WINDOW_DAYS - FRESH_DAYS), 0.0, 1.0)


static func _strength(org_id: String, standing: Dictionary[String, float], reputations: Dictionary[String, int]) -> float:
	return clampf(standing.get(org_id, reputations.get(org_id, 30) / 100.0), 0.0, 1.0)
