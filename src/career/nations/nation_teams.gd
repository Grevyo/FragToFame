class_name NationTeams
extends RefCounted
## National teams: who is good enough for their country, who coaches them, and how strong they are. A coach goes by what the world
## believes of a player, how they have played lately, and whether a five has somebody to lead it and somebody for the big rifle.

const SQUAD: int = 7
const FIVE: int = 5
## A national side in a match setup: this and the nation's id.
const PREFIX: String = "nat_"
## How far back form is looked at, the maps it takes to be sure of it, what a rating point is worth in ability, and its limit.
const FORM_DAYS: int = 120
const FORM_MAPS: float = 12.0
const FORM_WORTH: float = 20.0
const FORM_LIMIT: float = 6.0
## Ability points a well-known name is worth to a coach at most.
const NAME_WORTH: float = 4.0
## Ability points a coach gives up to have the role in the five, and what it costs to have said no within the last year.
const ROLE_WORTH: float = 8.0
const REFUSED: float = 6.0
const LEADING_ROLES: Array[String] = ["igl", "sniper"]
## What a team is thought to be worth before it has played: points at an ability of 60, and per ability point.
const BASE: float = 1000.0
const PER_POINT: float = 18.0
## Points lost since taking over that cost a coach the job.
const PATIENCE: float = 60.0
const ANSWER_DAYS: int = 21
const COLOURS: Dictionary[String, String] = {
	"gb": "#c8102e", "ie": "#169b62", "fr": "#1f4ba5", "de": "#e8e8e8", "nl": "#f36c21", "be": "#d8232a", "es": "#c60b1e", "pt": "#a5122a", "it": "#1b66c9",
	"se": "#fecc02", "no": "#ba0c2f", "dk": "#c60c30", "fi": "#e9eef6", "ee": "#0072ce", "pl": "#e6e6ea", "cz": "#11457e", "ua": "#ffd500", "ro": "#fcd116",
	"rs": "#b8252c", "bg": "#00966e", "hu": "#477050", "us": "#3c4f8f", "ca": "#d52b1e", "mx": "#006847", "br": "#f7df1e", "ar": "#75aadb", "cl": "#d52b1e",
	"tr": "#e30a17", "il": "#e6ecf7", "eg": "#ce1126", "cn": "#de2910", "kr": "#c8102e", "jp": "#1d2f6f", "mn": "#c4272f", "id": "#ce1126", "ph": "#0038a8",
	"au": "#ffcd00", "nz": "#23272e", "za": "#007749",
}


static func side_id(nation_id: String) -> String:
	return PREFIX + nation_id


## The nation behind a side's id, or "" when it is not a national team.
static func nation_of(side: String) -> String:
	return side.trim_prefix(PREFIX) if side.begins_with(PREFIX) else ""


## The name inside a sentence.
static func called(nation_id: String) -> String:
	return ("the " if nation_id in ["gb", "us", "nl", "ph"] else "") + CareerCatalog.nation_name(nation_id)


static func colour(nation_id: String) -> String:
	return COLOURS.get(nation_id, CareerKits.NEUTRAL_KIT)


## How good a coach takes [param player] to be ([method NationStore.professionals]).
static func worth(player: Dictionary, refused: bool = false) -> float:
	var form := clampf((float(player["form"]) - 1.0) * FORM_WORTH, -FORM_LIMIT, FORM_LIMIT) * minf(int(player["form_maps"]) / FORM_MAPS, 1.0)
	return float(player["rating"]) + form + int(player["reputation"]) / 100.0 * NAME_WORTH - (REFUSED if refused else 0.0)


## The players a coach takes, the five who play first: rows of [param players] with "worth" and "starter".
static func choose(players: Array, refused: Dictionary[String, bool] = {}, size: int = SQUAD) -> Array[Dictionary]:
	var ranked: Array[Dictionary] = []
	for player: Dictionary in players:
		var row := player.duplicate()
		row["worth"] = worth(player, refused.has(str(player["player_id"])))
		ranked.append(row)
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["worth"]) > float(b["worth"]) if float(a["worth"]) != float(b["worth"]) else str(a["player_id"]) < str(b["player_id"]))
	var chosen: Array[Dictionary] = []
	if ranked.size() >= FIVE:
		var last := float(ranked[FIVE - 1]["worth"])
		for role: String in LEADING_ROLES:
			for row: Dictionary in ranked:
				if str(row["role"]) == role:
					if float(row["worth"]) >= last - ROLE_WORTH:
						chosen.append(row)
					break
	for row: Dictionary in ranked:
		if chosen.size() >= size:
			break
		if not chosen.has(row):
			chosen.append(row)
	for index: int in chosen.size():
		chosen[index]["starter"] = index < FIVE
	return chosen


## Points of a team that has not played yet.
static func first_points(players: Array) -> float:
	var total := 0.0
	var five := choose(players, {}, FIVE)
	for player: Dictionary in five:
		total += float(player["rating"])
	return BASE + (total / maxf(five.size(), 1.0) - 60.0) * PER_POINT


## Every nation with a full team has one on the list.
static func ensure(repo: CareerRepository, day: int) -> bool:
	var known: Dictionary[String, bool] = {}
	for team: Dictionary in repo.nations.teams():
		known[str(team["nation_id"])] = true
	var pros := repo.nations.professionals(day - FORM_DAYS)
	for nation: String in pros:
		if not known.has(nation) and pros[nation].size() >= FIVE and not repo.nations.add_team(nation, first_points(pros[nation])):
			return false
	return true


## The five on [param day]: the starters, and the others for whoever is out. Members as [method CareerRepository.lineup] gives them.
static func lineup(repo: CareerRepository, year: int, event: String, nation_id: String, day: int) -> Array[Dictionary]:
	var fit: Array[Dictionary] = []
	var out: Array[Dictionary] = []
	for player: Dictionary in repo.nations.squad(year, event, nation_id):
		if str(player["status"]) != "in" or repo.get_player(str(player["player_id"])).status != "active":
			continue
		(out if PlayerCondition.is_out(repo.team.condition(str(player["player_id"])), day) else fit).append(player)
	var members: Array[Dictionary] = []
	for player: Dictionary in fit + out:
		if members.size() == FIVE:
			break
		var id := str(player["player_id"])
		var member := repo.match_player(id, str(player["nickname"]), StringName(str(player["role"])), int(player["is_human"]) == 1)
		member["condition"] = PlayerCondition.points(repo.team.condition(id), day)
		members.append(member)
	return members


# --- Coaches -------------------------------------------------------------------------------------

## Once a year: a coach whose team has gone down since they came is thanked, and empty places are filled by the best-known manager or
## coach of the nation. A human is asked first when it is them.
static func find_coaches(repo: CareerRepository, day: int) -> bool:
	for team: Dictionary in repo.nations.teams():
		var nation := str(team["nation_id"])
		var coach := str(team["coach_id"]) if team["coach_id"] != null else ""
		if not coach.is_empty():
			var retired := str(repo.world.staff_member(coach).get("status", "")) != "active"
			if not retired and float(team["points"]) >= float(team["coach_points"]) - PATIENCE:
				continue
			var human := repo.manager.humans().has(coach)
			if not repo.nations.set_coach(nation, "", day) or not repo.add_news(day, WorldSimulation.NEWS_STAFF, WorldSimulation.HEADLINE if human else WorldSimulation.MINOR,
					"%s and %s part ways." % [CareerCatalog.nation_name(nation), team["coach_name"]], "", "", coach if human else ""):
				return false
		if not _appoint(repo, nation, coach, day):
			return false
	return true


static func _appoint(repo: CareerRepository, nation: String, not_them: String, day: int) -> bool:
	for person: Dictionary in repo.nations.possible_coaches(nation):
		var id := str(person["staff_id"])
		if id == not_them:
			continue
		if int(person["is_human"]) == 1:
			if not repo.nations.asking(id).is_empty():
				continue
			return repo.nations.ask(nation, id, day) and repo.add_news(day, WorldSimulation.NEWS_STAFF, WorldSimulation.HEADLINE,
				"%s want you as their national coach. Answer on Home." % CareerCatalog.nation_name(nation), "", "", id)
		return _take_over(repo, nation, id, str(person["name"]), day)
	return true


static func _take_over(repo: CareerRepository, nation: String, staff_id: String, name: String, day: int, importance: int = WorldSimulation.MINOR) -> bool:
	return repo.nations.set_coach(nation, staff_id, day) and repo.add_news(day, WorldSimulation.NEWS_STAFF, importance,
		"%s is the new coach of %s." % [name, called(nation)])


## Offers to humans that nobody answered go to the next in line.
static func offers_run_out(repo: CareerRepository, day: int) -> bool:
	for team: Dictionary in repo.nations.teams():
		if team["asked_id"] == null or day <= int(team["asked_day"]) + ANSWER_DAYS:
			continue
		var asked := str(team["asked_id"])
		if not repo.nations.ask(str(team["nation_id"]), "", -1) or not _next_in_line(repo, str(team["nation_id"]), asked, day):
			return false
	return true


static func _next_in_line(repo: CareerRepository, nation: String, not_them: String, day: int) -> bool:
	for person: Dictionary in repo.nations.possible_coaches(nation):
		if str(person["staff_id"]) != not_them and int(person["is_human"]) == 0:
			return _take_over(repo, nation, str(person["staff_id"]), str(person["name"]), day)
	return true


## A human answers the offer. Returns "" or why not.
static func answer_job(repo: CareerRepository, staff_id: String, yes: bool) -> String:
	var asked := repo.nations.asking(staff_id)
	if asked.is_empty():
		return "Nobody is asking any more."
	var nation := str(asked["nation_id"])
	var day := repo.current_day()
	var ok := repo.transaction(func() -> bool:
		if yes:
			return _take_over(repo, nation, staff_id, repo.human_name(staff_id), day, WorldSimulation.NOTABLE)
		return repo.nations.ask(nation, "", -1) and _next_in_line(repo, nation, staff_id, day))
	return "" if ok else "That could not be saved."


static func resign(repo: CareerRepository, staff_id: String) -> String:
	var nation := repo.nations.coached_by(staff_id)
	if nation.is_empty():
		return "You do not coach a national team."
	var ok := repo.transaction(func() -> bool:
		return repo.nations.set_coach(nation, "", repo.current_day()) and _next_in_line(repo, nation, staff_id, repo.current_day()))
	return "" if ok else "That could not be saved."
