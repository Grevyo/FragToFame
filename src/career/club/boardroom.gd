class_name Boardroom
extends RefCounted
## A human manager and the owner of their club at one table. Once a month the manager can ask for one thing: money for transfers, room
## for wages, better facilities, or a goal the team can reach. The owner answers by what the club has, by how far they trust the
## manager and by what sort of person they are ([ClubBoard], [JobSecurity]). Whoever owns the club themselves asks nobody and decides.

const TRANSFERS: String = "transfers"
const WAGES: String = "wages"
const BUILD: String = "build"
const GOAL: String = "goal"
const ASKS: Array[String] = [TRANSFERS, WAGES, BUILD, GOAL]
## Days between two meetings.
const GAP: int = 28
## Trust above the point where the job is lost at which an owner says yes to everything sensible, and the share of it that is too little.
const FULL_TRUST: float = 50.0
const DOUBT: float = 0.2
## Months of costs that stay in the bank, for an owner without and with full trust: money for players, and for building.
const KEPT: Vector2 = Vector2(6.0, 2.0)
const KEPT_BUILDING: Vector2 = Vector2(6.0, 3.0)
## Wages are paid for years: savings are spread over this many months, and most of what is allowed already has to be in use.
const SPREAD: float = 18.0
const USED: float = 0.85
## A year's wages come out of the transfer money when a manager moves some from one to the other, and back.
const MONTHS: int = 12
const LAST_LEVEL: int = 20
const SAID: Dictionary[String, String] = {TRANSFERS: "Money for transfers", WAGES: "Room for wages", BUILD: "Better facilities", GOAL: "Another goal"}
const TOO_SOON: String = "The owner has no time for another meeting before %s."


# --- The owner's mind --------------------------------------------------------------------------

## How far an owner goes along with a manager, 0 to 1. Pure.
static func will(trust: float, patience: int) -> float:
	return clampf((trust - JobSecurity.limit(patience)) / FULL_TRUST, 0.0, 1.0)


## Extra transfer money. [param now]: {will, ambition, funds, costs, transfer_budget}. Pure.
static func more_transfers(now: Dictionary) -> int:
	var spare := float(now["funds"]) - lerpf(KEPT.x, KEPT.y, float(now["will"])) * float(now["costs"]) - float(now["transfer_budget"])
	return maxi(floori(spare * (0.25 + 0.03 * int(now["ambition"])) * float(now["will"]) / 1000.0) * 1000, 0)


## Extra wages a month. [param now] as above, with income. Pure.
static func more_wages(now: Dictionary) -> int:
	var surplus := maxf(float(now["income"]) - float(now["costs"]), 0.0) * 0.5
	var saved := maxf(float(now["funds"]) - lerpf(KEPT.x, KEPT.y, float(now["will"])) * float(now["costs"]), 0.0) / SPREAD
	return maxi(floori((surplus + saved) * (0.25 + 0.03 * int(now["ambition"])) * float(now["will"]) / 50.0) * 50, 0)


## What has to stay in the bank before an owner pays for building. Pure.
static func kept_for_building(now: Dictionary) -> int:
	return roundi((lerpf(KEPT_BUILDING.x, KEPT_BUILDING.y, float(now["will"])) - (int(now["ambition"]) - 10) * 0.1) * float(now["costs"]))


static func situation(repo: CareerRepository, org_id: String) -> Dictionary:
	var club := repo.world.club(org_id)
	var money := ClubBoard.outlook(repo, org_id)
	var plan := repo.board.plan(org_id)
	var approach := repo.management.approach(org_id)
	return {"will": will(float(approach.get("trust", JobSecurity.ORDINARY)), int(club.get("patience", 10))), "ambition": int(club.get("ambition", 10)), "funds": repo.organisation_balance(org_id),
		"income": int(money["income"]), "costs": int(money["costs"]), "bill": repo.wage_bill(org_id), "transfer_budget": int(plan.get("transfer_budget", 0)),
		"wage_budget": int(plan.get("wage_budget", 0)), "target": int(plan.get("target", 1)), "club": club, "planned": not plan.is_empty()}


## The day from which the owner can be asked again.
static func next_meeting(repo: CareerRepository, org_id: String) -> int:
	var last := repo.board.last_meeting(org_id, repo.manager.manager_of(org_id))
	return 0 if last.is_empty() else int(last["day"]) + GAP


# --- Asking ------------------------------------------------------------------------------------

## The one thing a manager asks for this month. [param detail]: the facility for [constant BUILD]. Returns "" when there was a meeting,
## whatever the answer ([method BoardroomStore.last_meeting]), or why there was none.
static func ask(repo: CareerRepository, org_id: String, about: String, detail: String = "") -> String:
	if not ASKS.has(about) or (about == BUILD and not BoardroomStore.FACILITIES.has(detail)):
		return "There is nothing like that to ask for."
	if not repo.manager.owner_of(org_id).is_empty():
		return "The club is yours: there is nobody to ask."
	var day := repo.current_day()
	if day < next_meeting(repo, org_id):
		return TOO_SOON % GameDate.format(next_meeting(repo, org_id))
	var now := situation(repo, org_id)
	if not bool(now["planned"]):
		return "The owner has not made plans yet."
	var ok := repo.transaction(func() -> bool:
		var answer := _answer(repo, org_id, about, detail, now, day)
		return not answer.is_empty() and repo.board.add_meeting(org_id, repo.manager.manager_of(org_id), day, about, bool(answer[0]), str(answer[1])))
	return "" if ok else "That could not be saved."


## [granted, what the owner says]; carries out what is granted. [] when it could not be saved.
static func _answer(repo: CareerRepository, org_id: String, about: String, detail: String, now: Dictionary, day: int) -> Array:
	var doubts := float(now["will"]) < DOUBT
	match about:
		TRANSFERS:
			if doubts:
				return [false, "\"Show me first that you can win with what you have.\""]
			var more := more_transfers(now)
			if more <= 0:
				return [false, "\"The money is not there. I am not putting the club at risk.\""]
			return [true, "\"All right. %s more for transfers. Spend it well.\"" % CareerCatalog.format_money(more)] if repo.board.change_budgets(org_id, more, 0) else []
		WAGES:
			if float(now["bill"]) < float(now["wage_budget"]) * USED:
				return [false, "\"You have not even used what I allow you now.\""]
			if doubts:
				return [false, "\"Pay more, for these results? No.\""]
			var room := more_wages(now)
			if room <= 0:
				return [false, "\"The club does not earn enough for that.\""]
			return [true, "\"You can pay %s a month more. I expect to see it on the table.\"" % CareerCatalog.format_money(room)] if repo.board.change_budgets(org_id, 0, room) else []
		BUILD:
			var why := _cannot_build(repo, org_id, detail, now, kept_for_building(now))
			if doubts:
				return [false, "\"I am not building anything for a manager who may be gone by summer.\""]
			if not why.is_empty():
				return [false, "\"%s\"" % why]
			return [true, "\"Good idea. The work on the %s starts at once.\"" % ClubBoard.FACILITY_NAMES[detail]] if _build(repo, org_id, detail, now, day) else []
		GOAL:
			return _other_goal(repo, org_id, now, day)
	return []


## An owner sees reason when the goal is out of reach, but hears it from the manager.
static func _other_goal(repo: CareerRepository, org_id: String, now: Dictionary, day: int) -> Array:
	var target := int(now["target"])
	var fair := ClubBoard.target_for(place_of(repo, org_id), int(now["ambition"]))
	if fair <= target + 1:
		return [false, "\"%s in the world is what this team should manage. We stay with it.\"" % WorldSeasons.ordinal(target)]
	var next := roundi((target + fair) / 2.0)
	var approach := repo.management.approach(org_id)
	var lost := (next - target) * ClubBoard.TRUST_PER_PLACE * 0.5 * int(now["ambition"]) / 10.0
	if not repo.board.set_plan(org_id, next, int(now["wage_budget"]), int(now["transfer_budget"]), day) \
			or not repo.management.set_trust(org_id, float(approach.get("trust", JobSecurity.ORDINARY)) - minf(lost, 15.0)):
		return []
	return [true, "\"%s, then. I did not think I would hear this from you.\"" % WorldSeasons.ordinal(next)]


## Where a club stands among all of them, from 1.
static func place_of(repo: CareerRepository, org_id: String) -> int:
	var place := 0
	for entry: Dictionary in ClubBoard.by_standing(repo):
		place += 1
		if (entry["organisation"] as CareerRecords.OrganisationRecord).id == org_id:
			return place
	return place


# --- Building ----------------------------------------------------------------------------------

static func _cannot_build(repo: CareerRepository, org_id: String, facility: String, now: Dictionary, kept: int) -> String:
	var level := int((now["club"] as Dictionary).get(facility, 1))
	if level >= LAST_LEVEL:
		return "There is nothing left to improve there."
	if not repo.board.work_at(org_id).is_empty():
		return "The builders are still here. One thing at a time."
	var cost := ClubBoard.build_cost(level + 1)
	if int(now["funds"]) < cost + kept:
		return "That costs %s, and the club has %s." % [CareerCatalog.format_money(cost), CareerCatalog.format_money(int(now["funds"]))] if int(now["funds"]) < cost \
			else "We could pay for it, but then there would be too little left."
	return ""


static func _build(repo: CareerRepository, org_id: String, facility: String, now: Dictionary, day: int) -> bool:
	var level := int((now["club"] as Dictionary).get(facility, 1))
	var cost := ClubBoard.build_cost(level + 1)
	# The better it is already, the longer it takes to make it better.
	var days := roundi(lerpf(ClubBoard.BUILD_DAYS.x, ClubBoard.BUILD_DAYS.y, float(level) / LAST_LEVEL))
	return repo.add_organisation_money(org_id, -cost, day, "expense", "Improving the %s" % ClubBoard.FACILITY_NAMES[facility]) and repo.board.start_work(org_id, facility, cost, day, day + days)


## The owner of a club has something built. They may spend the last of the money, but not more. Returns "" or why not.
static func build_own(repo: CareerRepository, org_id: String, facility: String) -> String:
	if repo.manager.owner_of(org_id).is_empty() or not BoardroomStore.FACILITIES.has(facility):
		return HumanActions.NOT_YOURS
	var now := situation(repo, org_id)
	var why := _cannot_build(repo, org_id, facility, now, 0)
	if not why.is_empty():
		return why
	return "" if repo.transaction(func() -> bool: return _build(repo, org_id, facility, now, repo.current_day())) else "That could not be saved."


# --- Budgets -----------------------------------------------------------------------------------

## Moves money between transfers and wages: [param monthly] more (or less) wages a month against a year of it in transfer money.
static func shift(repo: CareerRepository, org_id: String, monthly: int) -> String:
	var plan := repo.board.plan(org_id)
	if plan.is_empty() or monthly == 0:
		return "There is nothing to move."
	if monthly > 0 and int(plan["transfer_budget"]) < monthly * MONTHS:
		return "There is not enough transfer money left for that."
	if monthly < 0 and int(plan["wage_budget"]) + monthly < repo.wage_bill(org_id):
		return "Your players already earn more than that would leave."
	return "" if repo.board.change_budgets(org_id, -monthly * MONTHS, monthly) else "That could not be saved."


## An owner sets both budgets as they like, as far as the money goes.
static func set_own(repo: CareerRepository, org_id: String, transfers: int, wages: int) -> String:
	if repo.manager.owner_of(org_id).is_empty():
		return HumanActions.NOT_YOURS
	if transfers < 0 or wages < 0:
		return "That is not an amount."
	if transfers > maxi(repo.organisation_balance(org_id), 0):
		return "The club does not have that much."
	var plan := repo.board.plan(org_id)
	if plan.is_empty():
		return "There is no plan for the club yet."
	return "" if repo.board.change_budgets(org_id, transfers - int(plan["transfer_budget"]), wages - int(plan["wage_budget"])) else "That could not be saved."
