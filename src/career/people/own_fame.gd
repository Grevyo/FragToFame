class_name OwnFame
extends RefCounted
## A human professional's own name: the people who follow them, and the companies that pay to be seen with them. Fans come with
## reputation, the club's following, good maps, prizes, loud interviews and streams, and drift away when nothing happens. A
## personal sponsor pays every month for something the player has to do; whoever lets one down twice loses it.

const PLACES: int = 2
const OPEN_DAYS: int = 14
## Followers a company starts to look at.
const NOTICED: int = 1000
## What a month is worth: this times fans to the power of the next.
const WORTH: float = 0.9
const WORTH_POWER: float = 0.7
const MONTHS: Vector2i = Vector2i(4, 12)
const STRIKES: int = 2
const STREAMS: String = "streams"
const FORM: String = "form"
const FANS: String = "fans"
## Maps a month for its rating to say something.
const FORM_MAPS: int = 4
## Share of the fans who come to watch a stream, viewers who stay as fans, and what a viewer leaves.
const VIEWERS: float = 0.045
const STAY: float = 0.1
const TIPS: float = 0.12
const TIRED_OF: float = 0.75


# --- Fans --------------------------------------------------------------------------------------

## How many people would follow someone of this name at a club with this many supporters. Pure.
static func following(reputation: int, club_fans: int) -> int:
	return roundi(WorldStaff.fan_base(reputation) * 0.35 + club_fans * 0.05)


static func count(repo: CareerRepository, player_id: String) -> int:
	var known := repo.social.fans(player_id)
	return _natural(repo, player_id) if known.is_empty() else int(known["fans"])


static func _natural(repo: CareerRepository, player_id: String) -> int:
	var contract := repo.active_contract(player_id)
	var club_fans := 0 if contract == null else int(repo.world.club(contract.organisation_id).get("fans", 0))
	return following(repo.reputation(player_id), club_fans)


## Mondays: how the week changed the crowd. The first of a month: sponsors pay, leave or turn up.
static func daily(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	var monday := GameDate.weekday(day) == 0
	var first := GameDate.month_and_day(day).y == 1
	if not monday and not first:
		return true
	for human: CareerRecords.PlayerRecord in repo.human_players():
		if human.status != "active":
			continue
		if monday and not _week(repo, human.id, day):
			return false
		if first and not (_settle(repo, human.id, day, rng) and _offer(repo, human.id, day, rng)):
			return false
	return true


## What a week brings or takes: {reason: fans}. [param form]: maps and their average rating. Pure.
static func changes(fans: int, natural: int, form: Dictionary, prizes: int, loud: int) -> Dictionary[String, int]:
	var gap := natural - fans
	var played := mini(int(form.get("maps", 0)), 10)
	var shown := clampf(float(form.get("rating", 1.0)) - 1.0, -0.3, 0.8) * played * 0.02
	return {"your name in the scene": roundi(gap * 0.1) if gap > 0 else 0, "too little to see of you": roundi(gap * 0.03) if gap < 0 else 0,
		"how you played": roundi((fans + 100) * shown), "a prize": prizes * roundi(200 + fans * 0.05), "what you said to the press": loud * roundi(20 + fans * 0.02)}


static func _week(repo: CareerRepository, player_id: String, day: int) -> bool:
	var fans := count(repo, player_id)
	var since := day - 7
	var prizes := repo.awards.of_player(player_id).filter(func(award: Dictionary) -> bool: return int(award["day"]) > since).size()
	var found := changes(fans, _natural(repo, player_id), repo.social.maps_since(player_id, since + 1), prizes, repo.press.loud(player_id, since + 1))
	var total := 0
	var why := ""
	var most := 0
	for reason: String in found:
		total += found[reason]
		if absi(found[reason]) > most:
			most = absi(found[reason])
			why = reason
	return repo.social.set_fans(player_id, day, fans + total, why)


# --- Streaming ---------------------------------------------------------------------------------

## {viewers, fans, money} of an evening's stream. [param rating]: how the last maps went (0 = none played). [param lately]: streams in
## the last week. [param luck]: 0..1. Pure.
static func audience(fans: int, rating: float, lately: int, luck: float) -> Dictionary:
	var interest := clampf(1.0 + (rating - 1.0) * 0.8, 0.7, 1.6) if rating > 0.0 else 0.8
	var viewers := maxi(roundi((fans + 60) * VIEWERS * interest * pow(TIRED_OF, lately) * lerpf(0.6, 1.5, luck)), 1)
	return {"viewers": viewers, "fans": ceili(viewers * STAY), "money": roundi(viewers * TIPS)}


## Inside a transaction: an evening on stream ([method OwnEvenings.spend]).
static func stream(repo: CareerRepository, player_id: String, rng: RandomNumberGenerator) -> bool:
	var day := repo.current_day()
	var fans := count(repo, player_id)
	var got := audience(fans, float(repo.social.maps_since(player_id, day - 14)["rating"]), repo.social.times(player_id, day - 6, OwnEvenings.STREAM), rng.randf())
	if int(got["money"]) > 0 and not repo.add_player_money(player_id, int(got["money"]), day, "bonus", "Stream"):
		return false
	return repo.social.set_fans(player_id, day, fans + int(got["fans"]), "your stream") and repo.social.add_evening(player_id, day, OwnEvenings.STREAM, "", int(got["fans"]),
		"You streamed for %s viewer%s. %s of them will be back%s." % [grouped(int(got["viewers"])), "" if int(got["viewers"]) == 1 else "s", grouped(int(got["fans"])),
			", and they left %s" % CareerCatalog.format_money(int(got["money"])) if int(got["money"]) > 0 else ""])


## 12345 → "12,345".
static func grouped(number: int) -> String:
	var text := str(absi(number))
	var out := ""
	while text.length() > 3:
		out = "," + text.right(3) + out
		text = text.left(text.length() - 3)
	return ("-" if number < 0 else "") + text + out


# --- Sponsors ----------------------------------------------------------------------------------

## What a company pays a month for being seen with someone this many people follow. Pure.
static func worth(fans: int) -> int:
	return maxi(roundi(WORTH * pow(maxf(fans, 1.0), WORTH_POWER) / 10.0) * 10, 50)


## What a sponsor wants, in words.
static func wants(deal: Dictionary) -> String:
	match str(deal["demand"]):
		STREAMS:
			return "%d streams a month" % int(deal["target"])
		FORM:
			return "an average rating of %.2f a month, over %d maps or more" % [float(deal["target"]), FORM_MAPS]
	return "at least %s fans" % grouped(int(deal["target"]))


## How the month so far looks for a sponsor: {met, text}.
static func going(repo: CareerRepository, deal: Dictionary) -> Dictionary:
	var player_id := str(deal["player_id"])
	var day := repo.current_day()
	var since := maxi(day - GameDate.month_and_day(day).y + 1, int(deal["start_day"]))
	if GameDate.month_and_day(day).y == 1:
		# Judged on the first, for the month that just ended.
		since = maxi(day - GameDate.month_and_day(day - 1).y, int(deal["start_day"]))
	match str(deal["demand"]):
		STREAMS:
			var held := repo.social.times(player_id, since, OwnEvenings.STREAM)
			return {"met": held >= int(deal["target"]), "text": "%d of %d streams" % [held, int(deal["target"])]}
		FORM:
			var form := repo.social.maps_since(player_id, since)
			return {"met": int(form["maps"]) >= FORM_MAPS and float(form["rating"]) >= float(deal["target"]), "text": "%.2f over %d map%s" % [
				float(form["rating"]), int(form["maps"]), "" if int(form["maps"]) == 1 else "s"]}
	var fans := count(repo, player_id)
	return {"met": fans >= int(deal["target"]), "text": "%s fans" % grouped(fans)}


static func sign_deal(repo: CareerRepository, player_id: String, deal_id: String) -> String:
	var deal := repo.social.deal(deal_id)
	var day := repo.current_day()
	if deal.is_empty() or str(deal["player_id"]) != player_id or str(deal["status"]) != "offered" or day > int(deal["made_day"]) + OPEN_DAYS:
		return "This offer is gone."
	if repo.social.deals(player_id, "active").size() >= PLACES:
		return "You already have %d sponsors." % PLACES
	var ok := repo.transaction(func() -> bool:
		return repo.social.set_deal(deal_id, "active", 0, day, int(deal["end_day"])) and repo.add_news(day, WorldSimulation.NEWS_OFFER, WorldSimulation.NOTABLE,
			"%s is now the face of %s." % [repo.human_name(player_id), deal["name"]], player_id))
	return "" if ok else "The deal could not be saved."


static func refuse_deal(repo: CareerRepository, player_id: String, deal_id: String) -> String:
	var deal := repo.social.deal(deal_id)
	if deal.is_empty() or str(deal["player_id"]) != player_id or str(deal["status"]) != "offered":
		return "This offer is gone."
	return "" if repo.social.set_deal(deal_id, "refused", 0, -1, int(deal["end_day"])) else "That could not be saved."


## The first of a month: every sponsor pays for the month that ended, in full if they got what they wanted.
static func _settle(repo: CareerRepository, player_id: String, day: int, rng: RandomNumberGenerator) -> bool:
	for deal: Dictionary in repo.social.deals(player_id, "active"):
		if day - int(deal["start_day"]) < 14:
			continue  # Signed late in the month: the first one that counts is the next.
		var met := bool(going(repo, deal)["met"])
		var strikes := int(deal["strikes"]) + (0 if met else 1)
		var pay := int(deal["monthly"]) if met else roundi(int(deal["monthly"]) / 2.0)
		var over := strikes >= STRIKES or day >= int(deal["end_day"])
		if not repo.add_player_money(player_id, pay, day, "bonus", "Sponsor %s" % deal["name"]) \
				or not repo.social.set_deal(str(deal["id"]), "ended" if over else "active", strikes, int(deal["start_day"]), int(deal["end_day"])):
			return false
		var story := ""
		if strikes >= STRIKES:
			story = "%s drops you: twice they did not get what they paid for (%s)." % [deal["name"], wants(deal)]
		elif over:
			story = "Your deal with %s has run out%s." % [deal["name"], ", and they would like to go on" if strikes == 0 else ""]
			if strikes == 0 and not repo.social.add_deal(_deal(repo, player_id, str(deal["name"]), day, rng)):
				return false
		elif not met:
			story = "%s paid only half: they wanted %s. Once more and they are gone." % [deal["name"], wants(deal)]
		if not story.is_empty() and not repo.add_news(day, WorldSimulation.NEWS_OFFER, WorldSimulation.HEADLINE, story, player_id, "", player_id):
			return false
	return true


## Someone may have noticed the player: the more follow them, the likelier.
static func _offer(repo: CareerRepository, player_id: String, day: int, rng: RandomNumberGenerator) -> bool:
	var fans := count(repo, player_id)
	var running := repo.social.deals(player_id, "active")
	var open := repo.social.deals(player_id, "offered").filter(func(deal: Dictionary) -> bool: return int(deal["made_day"]) + OPEN_DAYS >= day)
	if fans < NOTICED or running.size() + open.size() >= PLACES or rng.randf() >= clampf(log(float(fans) / NOTICED) / 6.0 + 0.3, 0.0, 0.9):
		return true
	var deal := _deal(repo, player_id, Sponsors.company(rng, running.map(func(held: Dictionary) -> String: return str(held["name"]))), day, rng)
	return repo.social.add_deal(deal) and repo.add_news(day, WorldSimulation.NEWS_OFFER, WorldSimulation.HEADLINE, "%s want to sponsor you: %s a month for %s. Answer on Fans & Sponsors." % [
		deal["name"], CareerCatalog.format_money(int(deal["monthly"])), wants(deal)], player_id, "", player_id)


## The terms follow from the fans, from what the player already does, and from who talks for them.
static func _deal(repo: CareerRepository, player_id: String, company: String, day: int, rng: RandomNumberGenerator) -> Dictionary:
	var fans := count(repo, player_id)
	var form := repo.social.maps_since(player_id, day - 60)
	var demands: Array[String] = [STREAMS, FANS]
	if int(form["maps"]) >= FORM_MAPS * 2:
		demands.append(FORM)
	var demand := demands[rng.randi_range(0, demands.size() - 1)]
	var target := 0.0
	var extra := 1.0
	match demand:
		STREAMS:
			target = rng.randi_range(2, 5)
			extra = 0.8 + target * 0.1
		FORM:
			target = snappedf(clampf(float(form["rating"]) + rng.randf_range(-0.1, 0.05), 0.8, 1.4), 0.05)
			extra = 1.25
		FANS:
			target = roundf(fans * rng.randf_range(0.9, 1.05) / 100.0) * 100.0
	var agent := repo.market.agent_of(player_id)
	if not agent.is_empty():
		extra *= clampf(1.0 + (int(agent["negotiation"]) - 40) / 200.0, 0.9, 1.3)
	return {"id": Ids.seeded("dea", rng), "player_id": player_id, "name": company, "monthly": maxi(roundi(worth(fans) * extra * rng.randf_range(0.85, 1.15) / 10.0) * 10, 50),
		"demand": demand, "target": target, "made_day": day, "end_day": day + rng.randi_range(MONTHS.x, MONTHS.y) * 30}
