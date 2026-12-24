class_name HumanManager
extends RefCounted
## The human in charge of a club (Manager Career). They are a member of staff like any other manager:
## the owner judges them by the same rules ([JobSecurity]), their sessions are as good as what they know,
## and other clubs want them, or not, for the same reasons. What they decide themselves ([constant DUTIES])
## the world leaves alone; the rest is done by the club's staff.

const TACTICS: String = "tactics"
const LINEUP: String = "lineup"
const TRAINING: String = "training"
const TRANSFERS: String = "transfers"
const CONTRACTS: String = "contracts"
const STAFF: String = "staff"
const DUTIES: Array[String] = [TACTICS, LINEUP, TRAINING, TRANSFERS, CONTRACTS, STAFF]
const DUTY_NAMES: Dictionary[String, String] = {TACTICS: "How the team plays", LINEUP: "The starting five and roles",
	TRAINING: "The training week", TRANSFERS: "Signing, selling and lending players", CONTRACTS: "Players' contracts",
	STAFF: "Hiring and dismissing staff"}

## Where a new manager comes from: name, what it means, reputation, and points above or below
## [constant BASE_LEVEL] in what they know.
const BACKGROUNDS: Dictionary[String, Array] = {
	"player": ["Former professional", "Players listen to you, and you know the mechanics. The office is new.", 32,
		{&"mechanics": 14, &"motivation": 12, &"tactics": 2, &"negotiation": -8, &"analysis": -6}],
	"coach": ["Academy coach", "You have brought young players through and drilled a system before.", 22,
		{&"development": 16, &"tactics": 8, &"judgement": 4, &"negotiation": -4}],
	"analyst": ["Analyst", "You know every opponent inside out. Talking to people is another matter.", 20,
		{&"analysis": 18, &"tactics": 12, &"judgement": 6, &"motivation": -10}],
	"business": ["Agent", "You know what players are worth and how deals are made.", 24,
		{&"negotiation": 18, &"judgement": 10, &"tactics": -6, &"mechanics": -8}],
	"newcomer": ["Newcomer", "Nobody knows you. Everything is to be learned on the job.", 8, {}],
}
const BASE_LEVEL: int = 50
const NEWCOMER_LEVEL: int = 42

const INTENSITIES: Dictionary[String, String] = {"staff": "Let the staff judge", "light": "Light", "normal": "Normal", "hard": "Hard"}
const FOCUSES: Dictionary[String, String] = {"balanced": "What the team needs most", "tactics": "Tactics", "map": "Maps",
	"individual": "Individual work", "scrim": "Scrims", "recovery": "Recovery"}

const FIRST_CONTRACT: int = 730
const OFFER_DAYS: int = 14
const RENEWAL_NOTICE: int = 60
## A club that was turned down does not ask again for this long.
const ASK_AGAIN: int = 180
## Points a club adds for someone who asked for the job.
const APPLIED: float = 10.0
## How much better known a club may be that still takes a chance on somebody, and the days before a free job is mentioned again.
const REACH: int = 20
const TELL_AGAIN: int = 30
## Clubs between managers when a career starts with looking for a job.
const FIRST_JOBS: int = 3


## Problems with [param profile]: first_name, last_name, nation_id, age (int), background.
static func validate(profile: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	for key: String in ["first_name", "last_name"]:
		var text := str(profile.get(key, "")).strip_edges()
		if text.is_empty() or text.length() > 24:
			problems.append("%s must be 1 to 24 letters" % key.replace("_", " ").capitalize())
	if not CareerCatalog.NATIONS.has(str(profile.get("nation_id", ""))):
		problems.append("choose a nationality")
	if not BACKGROUNDS.has(str(profile.get("background", ""))):
		problems.append("choose a background")
	var age := int(profile.get("age", 35))
	if age < 21 or age > 60:
		problems.append("age must be between 21 and 60")
	if profile.has("new_club"):
		problems.append_array(OwnClub.validate(profile["new_club"] as Dictionary))
	return problems


## Creates the human's manager; [param profile] may name a club to start at ("organisation_id") or
## a new one of their own ("new_club", see [OwnClub]). Returns
## the staff id or "" (see [param errors]).
static func create(repo: CareerRepository, profile: Dictionary, slot: int, errors: Array[String] = []) -> String:
	errors.append_array(validate(profile))
	var org_id := str(profile.get("organisation_id", ""))
	var org := repo.get_organisation(org_id) if not org_id.is_empty() else null
	if not org_id.is_empty() and (org == null or not org.active):
		errors.append("choose a club from this world")
	elif org != null and not repo.manager.manager_of(org_id).is_empty():
		errors.append("a friend manages this club")
	if not errors.is_empty():
		return ""
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var today := repo.current_day()
	var background := str(profile["background"])
	var values := abilities_of(background)
	var person := {"first_name": str(profile["first_name"]).strip_edges(), "last_name": str(profile["last_name"]).strip_edges(),
		"nation_id": str(profile["nation_id"]), "birth_day": PersonDrafts.birth_day(rng, int(profile.get("age", 35)), today),
		"player_id": null, "reputation": int(BACKGROUNDS[background][2]), "values": values}
	var made: Array[String] = [""]
	var ok := repo.transaction(func() -> bool:
		made[0] = insert(repo, person, background, slot, rng)
		if made[0].is_empty():
			return false
		if profile.has("new_club"):
			var why := OwnClub.start(repo, made[0], profile["new_club"] as Dictionary)
			if not why.is_empty():
				errors.append(why)
			return why.is_empty()
		if org == null:
			return _open_jobs(repo, int(person["reputation"]), today) and weekly(repo, today)
		return take_charge(repo, made[0], org_id, _salary(repo, made[0], org.tier), today + FIRST_CONTRACT, rng))
	if not ok:
		if errors.is_empty():
			errors.append("could not create the manager: %s" % repo.db.last_error)
		return ""
	return made[0]


## Who looks for a first job arrives while a few clubs within reach are between managers: those whose manager's
## contract had the least time left. They choose the next one like any other club.
static func _open_jobs(repo: CareerRepository, reputation: int, today: int) -> bool:
	var ending: Array[Dictionary] = []
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		var gap := reputation - int(entry["reputation"])
		if gap < -REACH or gap > WorldStaff.STEP_DOWN or not repo.manager.manager_of(org.id).is_empty():
			continue
		for person: Dictionary in repo.world.staff_at(org.id):
			if str(person["current_job"]) == String(StaffCatalog.MANAGER):
				ending.append(person)
	ending.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["end_day"]) < int(b["end_day"]))
	for person: Dictionary in ending.slice(0, FIRST_JOBS):
		if not repo.world.end_staff_contract(str(person["contract_id"]), "expired", today):
			return false
	return true


## Writes a human manager: {first_name, last_name, nation_id, birth_day, player_id, reputation, values}. Returns
## the staff id or "".
static func insert(repo: CareerRepository, person: Dictionary, background: String, slot: int, rng: RandomNumberGenerator) -> String:
	var today := repo.current_day()
	var record := person.merged({"job": String(StaffCatalog.MANAGER), "created_day": today, "believed": (person["values"] as Dictionary).duplicate()})
	# What the human is like shows in what they do; nothing is made up for them.
	for quality: StringName in StaffCatalog.QUALITIES + TeamStyle.PARTS:
		record[String(quality)] = 10
	var id := WorldFoundation.add_staff(repo.world, record, rng)
	if id.is_empty() or not repo.db.execute("INSERT INTO human_manager (staff_id, slot, background, created_day) VALUES (?, ?, ?, ?);", [id, slot, background, today]):
		return ""
	for duty: String in DUTIES:
		if not repo.manager.set_duty(id, duty, true):
			return ""
	return id


static func abilities_of(background: String) -> Dictionary:
	var points: Dictionary = BACKGROUNDS[background][3]
	var values: Dictionary = {}
	for ability: StringName in StaffCatalog.ABILITIES:
		values[ability] = (NEWCOMER_LEVEL if points.is_empty() else BASE_LEVEL) + int(points.get(ability, 0))
	return values


static func _salary(repo: CareerRepository, staff_id: String, tier: int) -> int:
	return StaffCatalog.salary(tier, StaffCatalog.MANAGER, StaffCatalog.fit(StaffCatalog.MANAGER, repo.world.believed_abilities(staff_id)))


# --- Taking and leaving jobs -----------------------------------------------------------------

## The human becomes the manager of [param org_id]: whoever had the job leaves, and so does the human
## their old one, a club of their own included. The team goes on playing as it did until the human changes it.
## [param tell]: whether it is news.
static func take_charge(repo: CareerRepository, staff_id: String, org_id: String, salary: int, end_day: int, rng: RandomNumberGenerator,
		tell: bool = true) -> bool:
	var day := repo.current_day()
	var org := repo.get_organisation(org_id)
	var me := repo.world.staff_member(staff_id)
	var nature: Dictionary = ManagerDecisions.squad_natures(repo).get(org_id, TeamStyle.neutral())
	var approach := repo.management.approach(org_id)
	var style := TeamStyle.parse(approach) if not approach.is_empty() \
		else TeamStyle.choose(ManagerDecisions.leaders(repo).get(org_id, {}), nature)
	for person: Dictionary in repo.world.staff_at(org_id):
		if str(person["current_job"]) == String(StaffCatalog.MANAGER) and not repo.world.end_staff_contract(str(person["contract_id"]), "terminated", day):
			return false
	if me["contract_id"] != null and (not repo.world.end_staff_contract(str(me["contract_id"]), "terminated", day)
			or not repo.manager.clear_orders(str(me["organisation_id"])) or not OwnClub.hand_over(repo, staff_id, day, rng)):
		return false
	return repo.world.insert("staff_contract", {"id": Ids.seeded("scn", rng), "staff_id": staff_id, "organisation_id": org_id,
			"job": String(StaffCatalog.MANAGER), "monthly_salary": salary, "start_day": day, "end_day": end_day, "status": "active"}) \
		and repo.management.set_approach(org_id, staff_id, day, style, TeamStyle.suits(style, nature), ManagerDecisions.FRESH_TRUST, day) \
		and repo.manager.set_orders(org_id, "staff", "balanced", false) \
		and repo.manager.close_search(staff_id) \
		and (not tell or repo.add_news(day, WorldSimulation.NEWS_STAFF, WorldSimulation.NOTABLE, "%s appoint %s %s as manager." % [
			org.name, me["first_name"], me["last_name"]], "", org_id))


## A club that wants the human puts it to them. Returns false on a database error.
static func offer_job(repo: CareerRepository, person: Dictionary, org: CareerRecords.OrganisationRecord, salary: int, end_day: int,
		day: int, rng: RandomNumberGenerator) -> bool:
	return repo.manager.insert_offer({"id": Ids.seeded("mof", rng), "staff_id": str(person["id"]), "organisation_id": org.id, "kind": "job",
			"monthly_salary": salary, "end_day": end_day, "made_day": day, "expires_day": day + OFFER_DAYS}) \
		and repo.add_news(day, WorldSimulation.NEWS_OFFER, WorldSimulation.HEADLINE, "%s want you as their manager." % org.name, "", org.id, str(person["id"]))


## Answers an offer. Returns "" or why not.
static func answer(repo: CareerRepository, offer_id: String, accept: bool) -> String:
	var found := repo.manager.offer(offer_id)
	if found.is_empty() or str(found["status"]) != "open" or int(found["expires_day"]) < repo.current_day() or int(found["active"]) == 0:
		return "This offer is no longer open."
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var staff_id := str(found["staff_id"])
	var org_id := str(found["organisation_id"])
	var day := repo.current_day()
	var ok := repo.transaction(func() -> bool:
		if not repo.manager.set_offer_status(offer_id, "accepted" if accept else "declined"):
			return false
		if not accept:
			return true
		var me := repo.world.staff_member(staff_id)
		if str(found["kind"]) == "renewal":
			return me["organisation_id"] == org_id and repo.world.extend_staff_contract(str(me["contract_id"]), int(found["end_day"]), int(found["monthly_salary"]))
		if me["contract_id"] != null and not WorldStaff.compensate(repo, me, org_id, day):
			return false
		return take_charge(repo, staff_id, org_id, int(found["monthly_salary"]), int(found["end_day"]), rng))
	return "" if ok else "The answer could not be saved: %s" % repo.db.last_error


static func resign(repo: CareerRepository, staff_id: String) -> String:
	var me := repo.world.staff_member(staff_id)
	if me.is_empty() or me["contract_id"] == null:
		return "You are not in a job."
	var day := repo.current_day()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var ok := repo.transaction(func() -> bool:
		return repo.world.end_staff_contract(str(me["contract_id"]), "terminated", day) and repo.manager.clear_orders(str(me["organisation_id"])) \
			and repo.manager.close_search(staff_id) and OwnClub.hand_over(repo, staff_id, day, rng) \
			and repo.add_news(day, WorldSimulation.NEWS_STAFF, WorldSimulation.NOTABLE, "Manager %s %s resigns from %s." % [
				me["first_name"], me["last_name"], me["org_name"]], "", str(me["organisation_id"])))
	return "" if ok else "Could not resign: %s" % repo.db.last_error


## Asks a club without a manager for the job. They decide in their own time ([method WorldStaff.find_managers]).
static func apply(repo: CareerRepository, staff_id: String, org_id: String) -> String:
	if not repo.manager.vacancies().any(func(club: Dictionary) -> bool: return str(club["id"]) == org_id):
		return "This club has a manager."
	return "" if repo.manager.apply(staff_id, org_id, repo.current_day()) else "The application could not be sent."


## What [param club] ({reputation}) is likely to make of the manager.
static func chances_word(me: Dictionary, club: Dictionary) -> String:
	var gap := int(me["reputation"]) - int(club["reputation"])
	if gap > WorldStaff.STEP_DOWN:
		return "They think you would not come"
	if gap >= 0:
		return "They know your name"
	return "They would take a chance on you" if gap >= -REACH else "They look higher"


## Mondays, after clubs have looked for managers themselves: somebody without a club hears which clubs that might take them are still looking,
## and somebody whose club has no five hears that it needs one.
static func weekly(repo: CareerRepository, day: int) -> bool:
	for staff_id: String in repo.manager.humans():
		var me := repo.world.staff_member(staff_id)
		if me.is_empty():
			continue
		var club := repo.manager.club_of(staff_id)
		if not club.is_empty():
			var players := repo.roster(club).size()
			if players < CareerFixtures.TEAM_SIZE and not repo.add_news(day, WorldSimulation.NEWS_STAFF, WorldSimulation.HEADLINE, "You have %s and need five for a team. Sign some on Transfers & Contracts." % \
					("no players" if players == 0 else ("1 player" if players == 1 else "%d players" % players)), "", club, staff_id):
				return false
			continue
		var asked := repo.manager.applications(staff_id)
		for free: Dictionary in repo.manager.vacancies():
			var id := str(free["id"])
			var gap := int(me["reputation"]) - int(free["reputation"])
			if asked.has(id) or gap < -REACH or gap > WorldStaff.STEP_DOWN or repo.manager.has_heard(staff_id, id, day - TELL_AGAIN):
				continue
			if not repo.add_news(day, WorldSimulation.NEWS_STAFF, WorldSimulation.HEADLINE, "%s are looking for a manager. Ask for the job on My Career." % free["name"], "", id, staff_id):
				return false
	return true


## Monthly: the owner talks about a new contract in good time, or lets it be known that there will be none.
static func monthly(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	for staff_id: String in repo.manager.humans():
		if not _renewal(repo, staff_id, day, rng):
			return false
	return true


static func _renewal(repo: CareerRepository, staff_id: String, day: int, rng: RandomNumberGenerator) -> bool:
	var me := repo.world.staff_member(staff_id)
	if me.is_empty() or me["contract_id"] == null:
		return true
	var left := int(me["end_day"]) - day
	var org_id := str(me["organisation_id"])
	if left <= 0 or left > RENEWAL_NOTICE or repo.manager.approached_since(staff_id, org_id, "renewal", day - RENEWAL_NOTICE - 10):
		return true
	if float(repo.management.approach(org_id).get("trust", 0.0)) < WorldStaff.RENEW_TRUST:
		return repo.add_news(day, WorldSimulation.NEWS_OFFER, WorldSimulation.HEADLINE,
			"%s are not offering you a new contract for now. Yours ends on %s." % [me["org_name"], GameDate.format(int(me["end_day"]))], "", org_id, staff_id)
	return repo.manager.insert_offer({"id": Ids.seeded("mof", rng), "staff_id": staff_id, "organisation_id": org_id, "kind": "renewal",
			"monthly_salary": _salary(repo, staff_id, int(me["tier"])), "end_day": day + rng.randi_range(WorldStaff.CONTRACT_DAYS.x, WorldStaff.CONTRACT_DAYS.y),
			"made_day": day, "expires_day": int(me["end_day"]) - 1}) \
		and repo.add_news(day, WorldSimulation.NEWS_OFFER, WorldSimulation.HEADLINE, "%s offer you a new contract." % me["org_name"], "", org_id, staff_id)


# --- Staff -----------------------------------------------------------------------------------

## What [param person] asks for to do [param job] at the club.
static func staff_salary(repo: CareerRepository, org_id: String, person: Dictionary, job: StringName) -> int:
	return StaffCatalog.salary(repo.get_organisation(org_id).tier, job, StaffCatalog.fit(job, repo.world.believed_abilities(str(person["id"]))))


## Hires someone between jobs. "" or why not.
static func hire(repo: CareerRepository, org_id: String, staff_id: String, job: StringName) -> String:
	if not repo.manager.runs(org_id, STAFF):
		return "You do not decide this."
	var person := repo.world.staff_member(staff_id)
	if person.is_empty() or person["contract_id"] != null or str(person["status"]) != "active" or job == StaffCatalog.MANAGER or not StaffCatalog.JOBS.has(job):
		return "They cannot be hired."
	if repo.world.staff_at(org_id).any(func(other: Dictionary) -> bool: return str(other["current_job"]) == String(job)):
		return "The club already has someone for that job."
	if int(person["reputation"]) > repo.organisation_reputation(org_id) + WorldStaff.STEP_DOWN:
		return "They would not come to a club this small."
	var salary := staff_salary(repo, org_id, person, job)
	if repo.organisation_balance(org_id) < salary * WorldStaff.RUNWAY_MONTHS:
		return "The club cannot afford them."
	var day := repo.current_day()
	var ok := repo.transaction(func() -> bool:
		return repo.world.insert("staff_contract", {"id": Ids.generate("scn"), "staff_id": staff_id, "organisation_id": org_id, "job": String(job),
				"monthly_salary": salary, "start_day": day, "end_day": day + FIRST_CONTRACT, "status": "active"}) \
			and repo.world.set_staff_job(staff_id, job) and repo.add_news(day, WorldSimulation.NEWS_STAFF, WorldSimulation.MINOR, "%s appoint %s %s as %s." % [
				repo.get_organisation(org_id).name, person["first_name"], person["last_name"], StaffCatalog.job_name(job).to_lower()], "", org_id))
	return "" if ok else "The appointment could not be saved."


## Lets a member of staff go and pays them off. "" or why not.
static func dismiss(repo: CareerRepository, org_id: String, staff_id: String) -> String:
	var person := repo.world.staff_member(staff_id)
	if not repo.manager.runs(org_id, STAFF) or person.is_empty() or str(person["organisation_id"]) != org_id or str(person["current_job"]) == String(StaffCatalog.MANAGER):
		return "You do not decide this."
	var day := repo.current_day()
	var cost := JobSecurity.severance(int(person["monthly_salary"]), int(person["end_day"]) - day)
	if repo.organisation_balance(org_id) < cost:
		return "The club cannot pay them off (%s)." % CareerCatalog.format_money(cost)
	var ok := repo.transaction(func() -> bool:
		return repo.world.end_staff_contract(str(person["contract_id"]), "terminated", day) \
			and (cost <= 0 or repo.add_organisation_money(org_id, -cost, day, "expense", "Paid off %s %s" % [person["first_name"], person["last_name"]])))
	return "" if ok else "That could not be saved."


# --- Decisions -------------------------------------------------------------------------------

## Changes how the team plays. The further from what they know, the more the players have to relearn.
static func set_style(repo: CareerRepository, org_id: String, style: Dictionary) -> String:
	var now := repo.management.approach(org_id)
	if now.is_empty() or not repo.manager.runs(org_id, TACTICS):
		return "You do not decide this."
	var wanted := TeamStyle.parse(style)
	var nature: Dictionary = ManagerDecisions.squad_natures(repo).get(org_id, TeamStyle.neutral())
	var ok := repo.transaction(func() -> bool:
		return repo.management.set_approach(org_id, str(now["manager_id"]), int(now["since_day"]), wanted, TeamStyle.suits(wanted, nature),
				float(now["trust"]), repo.current_day()) \
			and repo.management.unsettle(org_id, ManagerDecisions.kept_after(TeamStyle.distance(now, wanted))))
	return "" if ok else "The change could not be saved."


## Plays [param map_id] in a way of its own; an empty [param style] goes back to the usual one.
static func set_map_plan(repo: CareerRepository, org_id: String, map_id: String, style: Dictionary) -> String:
	if not repo.manager.runs(org_id, TACTICS):
		return "You do not decide this."
	if not repo.map_pool().has(map_id):
		return "Choose a map that is played."
	var ok := repo.manager.drop_map_plan(org_id, map_id) if style.is_empty() else repo.manager.set_map_plan(org_id, map_id, TeamStyle.parse(style))
	return "" if ok else "The plan could not be saved."


## A substitute and a starter change places and roles.
static func swap(repo: CareerRepository, org_id: String, starter_id: String, substitute_id: String) -> String:
	if not repo.manager.runs(org_id, LINEUP):
		return "You do not decide this."
	var out := repo.active_contract(starter_id)
	var into := repo.active_contract(substitute_id)
	if out == null or into == null or out.organisation_id != org_id or into.organisation_id != org_id or out.is_substitute or not into.is_substitute:
		return "Choose a starter and a substitute of your team."
	var ok := repo.transaction(func() -> bool:
		return repo.set_contract_substitute(out.id, true) and repo.set_contract_substitute(into.id, false) \
			and repo.set_contract_role(into.id, out.role) and repo.set_contract_role(out.id, into.role) \
			and Memories.remember(repo, starter_id, "dropped", org_id, repo.current_day()) and Memories.remember(repo, substitute_id, "chance", org_id, repo.current_day()))
	return "" if ok else "The change could not be saved."


## A substitute takes a place in the five that nobody holds.
static func promote(repo: CareerRepository, org_id: String, player_id: String) -> String:
	var contract := repo.active_contract(player_id)
	if not repo.manager.runs(org_id, LINEUP) or contract == null or contract.organisation_id != org_id or not contract.is_substitute:
		return "Choose a substitute of your team."
	var covered: Array[StringName] = []
	for member: Dictionary in repo.roster(org_id):
		var other := member["contract"] as CareerRecords.ContractRecord
		if not other.is_substitute:
			covered.append(other.role)
	if covered.size() >= CareerFixtures.TEAM_SIZE:
		return "The five is complete."
	var role := contract.role if not covered.has(contract.role) else WorldMarket.needed_role(covered)
	var ok := repo.transaction(func() -> bool:
		return repo.set_contract_substitute(contract.id, false) and repo.set_contract_role(contract.id, role) \
			and Memories.remember(repo, player_id, "chance", org_id, repo.current_day()))
	return "" if ok else "The change could not be saved."


## Gives a starter a role; whoever had it takes theirs.
static func set_role(repo: CareerRepository, org_id: String, player_id: String, role: StringName) -> String:
	if not repo.manager.runs(org_id, LINEUP):
		return "You do not decide this."
	var contract := repo.active_contract(player_id)
	if contract == null or contract.organisation_id != org_id or not CareerCatalog.ROLES.has(role):
		return "Choose a player of your team and a role."
	var ok := repo.transaction(func() -> bool:
		if not contract.is_substitute:
			for member: Dictionary in repo.roster(org_id):
				var other := member["contract"] as CareerRecords.ContractRecord
				if other.id != contract.id and not other.is_substitute and other.role == role:
					if not repo.set_contract_role(other.id, contract.role):
						return false
					break
		return repo.set_contract_role(contract.id, role))
	return "" if ok else "The change could not be saved."


## Orders for the weeks to come ([TeamPlanner] follows them from the next Monday).
static func set_orders(repo: CareerRepository, org_id: String, intensity: String, focus: String, camp: bool) -> String:
	if not repo.manager.runs(org_id, TRAINING):
		return "You do not decide this."
	if not INTENSITIES.has(intensity) or not FOCUSES.has(focus):
		return "Choose how hard to work and on what."
	return "" if repo.manager.set_orders(org_id, intensity, focus, camp) else "The orders could not be saved."


## Changes one session still to come this week; an empty [param activity] gives the team the time off.
## Scrims need another team, so they are only arranged with the week.
static func set_session(repo: CareerRepository, org_id: String, day: int, slot: int, activity: StringName, map_id: String = "") -> String:
	if not repo.manager.runs(org_id, TRAINING):
		return "You do not decide this."
	var today := repo.current_day()
	if day < today or day >= TeamWeeks.monday(today) + 7 or slot not in [0, 1]:
		return "Only what is left of this week can be changed."
	if not repo.manager.series_on(org_id, day).is_empty():
		return "The team plays that day."
	if activity == TeamSessions.SCRIM or (not activity.is_empty() and not TeamSessions.ACTIVITIES.has(activity)):
		return "Scrims are arranged with the other teams on Mondays."
	if repo.team.week(org_id, TeamWeeks.monday(today)).is_empty():
		return "The week has not been planned yet."
	var now := repo.team.session(org_id, day, slot)
	if not now.is_empty() and (now["quality"] != null or now["score_for"] != null):
		return "That session is over."
	var ok := repo.transaction(func() -> bool:
		if not now.is_empty():
			# The other team is told, and works on the map instead.
			if str(now["activity"]) == String(TeamSessions.SCRIM) and now["partner_id"] != null \
					and not repo.team.scrim_falls_through(str(now["partner_id"]), org_id, day, slot):
				return false
			if not repo.team.delete_session(org_id, day, slot):
				return false
		if activity.is_empty():
			return true
		var next := repo.manager.next_series(org_id, day)
		var opponent := "" if activity != TeamSessions.REVIEW or next.is_empty() \
			else str(next["away_id"] if str(next["home_id"]) == org_id else next["home_id"])
		return repo.team.insert_session(org_id, day, slot, activity, map_id if activity == TeamSessions.MAP else "", opponent))
	return "" if ok else "The change could not be saved."
