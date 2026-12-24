class_name CareerTeamPage
extends CareerPage
## One organisation's pages: Overview, Squad, Club & staff, Matches, Finances and History. Opened from any
## team name ({org_id}), or as "My Team" (the human's organisation). Every player, opponent and
## series links onwards.

const TABS: Array[Array] = [["overview", "Overview"], ["squad", "Squad"], ["club", "Club & staff"], ["matches", "Matches"],
	["finances", "Finances"], ["history", "History"]]

## Only for people at the club.
const INSIDE_TABS: Array[Array] = [["scouting", "Scouting"]]
const SHOWN_REPORTS: int = 25

var org: CareerRecords.OrganisationRecord


func get_page_title() -> String:
	return org.name if org != null else ("My Team" if str(args.get("_page", "")) == "my_team" else "Team")


func build_page() -> void:
	if add_no_career_notice():
		return
	var repo := career().repo
	var org_id := str(args.get("org_id", ""))
	if org_id.is_empty() and str(args.get("_page", "")) == "my_team":
		org_id = career().club_id()
		if org_id.is_empty():
			var card := UIFactory.card(self, "No team yet")
			card.add_child(UIFactory.label("You are between jobs. Clubs without a manager are listed under My Career." if career().is_manager()
				else "You are a free agent. Trials and offers arrive in your Inbox; Teams lists every organisation.",
				&"MutedLabel", true))
			card.add_child(link("Browse teams", &"teams", {}))
			return
		args["org_id"] = org_id
	org = repo.get_organisation(org_id)
	if org == null:
		var missing := UIFactory.card(self, "Pick a team")
		missing.add_child(UIFactory.label("Open a team from Teams, a table or a match.", &"MutedLabel", true))
		missing.add_child(link("Browse teams", &"teams", {}))
		return
	_header(repo)
	var tab := str(args.get("tab", "overview"))
	var inside := career().club_id() == org.id
	var tabs: Array[Array] = TABS.duplicate()
	if inside:
		tabs.append_array(INSIDE_TABS)
	add_tabs(tabs, tab)
	if tab == "scouting" and not inside:
		tab = "overview"
	match tab:
		"squad":
			_squad(repo)
		"club":
			_club(repo)
		"matches":
			_matches(repo)
		"finances":
			_finances(repo)
		"history":
			_history(repo)
		"scouting":
			_scouting(repo)
		_:
			_overview(repo)


func _header(repo: CareerRepository) -> void:
	var row := add_row(12)
	var position := repo.circuit.position_of(org.id)
	for tile: Array in [["Tier", CareerCatalog.tier_name(org.tier)], ["Region", CareerCatalog.region_name(org.region_id)],
			["World ranking", WorldSeasons.ordinal(position) if position > 0 else "Unranked"], ["Reputation", str(repo.organisation_reputation(org.id))], ["Form", CareerNewsPage.form_label(repo.organisation_form(org.id))]]:
		UIFactory.stat_tile(row, str(tile[0]), str(tile[1]))
	if career().club_id() != org.id:
		var follow := CareerFollowingPage.button_for(self, Following.CLUB, org.id)
		follow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(follow)


func _overview(repo: CareerRepository) -> void:
	var row := add_row()
	var starting := UIFactory.card(row, "Starting five")
	var lines: Array[Array] = []
	for entry: Dictionary in repo.roster(org.id):
		var contract := entry["contract"] as CareerRecords.ContractRecord
		if contract.is_substitute:
			continue
		var player := entry["player"] as CareerRecords.PlayerRecord
		lines.append([cell_player(player.id, player.nickname + ("  (you)" if player.is_human else "")),
			CareerCatalog.role_name(contract.role), str(entry["rating"])])
	link_table(starting, PackedStringArray(["Player", "Role", "Rating"]), lines)
	starting.add_child(link("Full squad", &"team", {"org_id": org.id, "tab": "squad"}))
	var next_card := UIFactory.card(row, "Next series")
	_series_table(repo, next_card, repo.organisation_series(org.id, 5, true), true)
	var recent := UIFactory.card(self, "Recent results")
	_series_table(repo, recent, repo.organisation_series(org.id, 6), false)
	recent.add_child(link("All matches", &"team", {"org_id": org.id, "tab": "matches"}))
	_rivals(repo)
	var news := UIFactory.card(self, "In the news")
	_news(repo.news_about("", org.id, 8), news)
	var practice := UIFactory.button("Practice match vs %s (MR3, bots)" % org.short_name)
	var org_id := org.id
	practice.pressed.connect(func() -> void: App.start_practice_against(org_id))
	add_child(practice)


## Clubs with a history between them ([Rivalries]).
func _rivals(repo: CareerRepository) -> void:
	var card := UIFactory.card(self, "Rivals")
	var rows: Array[Array] = []
	for rival: Dictionary in Rivalries.of(repo, org.id, repo.current_day()).slice(0, 5):
		rows.append([cell_team(str(rival["organisation_id"]), str(rival["name"])), Rivalries.describe(int(rival["heat"])),
			"%d – %d" % [int(rival["won"]), int(rival["lost"])], GameDate.format(int(rival["last_day"]))])
	if rows.is_empty():
		card.add_child(UIFactory.label("None yet. Rivalries grow from close and important series against the same club.", &"MutedLabel", true))
		return
	link_table(card, PackedStringArray(["Club", "", "Series won and lost", "Last met"]), rows)


func _squad(repo: CareerRepository) -> void:
	var card := UIFactory.card(self, "Squad")
	card.add_child(UIFactory.label("Ratings are perceived (what the world believes). Form is the last 90 days of simulated maps.",
		&"MutedLabel", true))
	var rows: Array[Array] = []
	var today := repo.current_day()
	var squad := repo.roster(org.id)
	var conditions := repo.team.squad_conditions(org.id)
	for entry: Dictionary in squad:
		var player := entry["player"] as CareerRecords.PlayerRecord
		var contract := entry["contract"] as CareerRecords.ContractRecord
		var form := repo.sim_form(player.id, today - 90)
		var person := repo.person(player.id)
		var mood := "—" if person.is_empty() else PersonVoice.mood_word(int(person["happiness"]), int(person["wants_move"]) == 1)
		rows.append([cell_player(player.id, player.nickname + ("  (you)" if player.is_human else "")), mood,
			CareerCatalog.role_name(contract.role) + (" · bench" if contract.is_substitute else ""), str(player.age(today)),
			CareerCatalog.nation_name(player.nation_id), str(entry["rating"]),
			"%.2f (%d maps)" % [float(form["rating"]), int(form["maps"])] if int(form["maps"]) > 0 else "—",
			"%+d" % repo.morale(player.id), _availability(conditions.get(player.id, {}), today), CareerCatalog.format_money(contract.monthly_salary), GameDate.format(contract.end_day)])
	link_table(card, PackedStringArray(["Player", "Mood", "Role", "Age", "Nation", "Rating", "Form", "Morale", "Status", "Salary", "Contract until"]), rows)
	_loans(repo)
	_dynamics(repo, squad)


## Players here on loan and those the club has lent out.
func _loans(repo: CareerRepository) -> void:
	var rows: Array[Array] = []
	var open := repo.market.loans()
	for player_id: String in open:
		var loan := open[player_id]
		var here := str(loan["host_id"]) == org.id
		if here or str(loan["parent_id"]) == org.id:
			rows.append([cell_player(player_id, str(loan["nickname"])), "Here from" if here else "Out at",
				cell_team(str(loan["parent_id"] if here else loan["host_id"]), str(loan["parent_name"] if here else loan["host_name"])),
				GameDate.format(int(loan["until_day"]))])
	if not rows.is_empty():
		link_table(UIFactory.card(self, "Loans"), PackedStringArray(["Player", "", "Club", "Until"]), rows)


## What the club has found out about players elsewhere. Nobody outside the club sees this.
func _scouting(repo: CareerRepository) -> void:
	var card := UIFactory.card(self, "Players the club has watched")
	card.add_child(UIFactory.label("What your club's staff make of players at other clubs, next to what the world believes. Good judges see more in fewer visits, and what they learned fades.",
		&"MutedLabel", true))
	var today := repo.current_day()
	var rows: Array[Array] = []
	for report: Dictionary in repo.market.reports_of(org.id, SHOWN_REPORTS):
		rows.append([cell_player(str(report["player_id"]), str(report["nickname"])), CareerCatalog.role_name(StringName(str(report["preferred_role"]))),
			str(GameDate.age(int(report["birth_day"]), today)), "Free agent" if report["org_name"] == null else str(report["org_name"]),
			str(roundi(float(report["estimate"]))), str(repo.perceived_rating(str(report["player_id"]))), ClubKnowledge.sure_word(float(report["confidence"])),
			GameDate.format(int(report["updated_day"]))])
	if rows.is_empty():
		card.add_child(UIFactory.label("Nobody has been watched yet.", &"MutedLabel"))
	else:
		link_table(card, PackedStringArray(["Player", "Role", "Age", "Club", "Your staff say", "The world says", "How sure", "Last seen"]), rows)


## Whether a player can play, as anyone could read in the news.
static func _availability(condition: Dictionary, today: int) -> String:
	return "Out: %s, until %s" % [condition["injury"], GameDate.format(int(condition["out_until"]))] if PlayerCondition.is_out(condition, today) else "Available"


## Friendships and rivalries inside the squad, strongest first.
func _dynamics(repo: CareerRepository, squad: Array[Dictionary]) -> void:
	var card := UIFactory.card(self, "Dressing room")
	var pairs: Array[Array] = []
	for i: int in squad.size():
		for j: int in range(i + 1, squad.size()):
			var a := squad[i]["player"] as CareerRecords.PlayerRecord
			var b := squad[j]["player"] as CareerRecords.PlayerRecord
			var strength := repo.relationship(a.id, b.id)
			if absi(strength) >= 15:
				pairs.append([strength, a, b])
	pairs.sort_custom(func(x: Array, y: Array) -> bool: return absi(int(x[0])) > absi(int(y[0])))
	if pairs.is_empty():
		card.add_child(UIFactory.label("No strong friendships or rivalries yet. They form month by month.", &"MutedLabel", true))
		return
	var rows: Array[Array] = []
	for pair: Array in pairs.slice(0, 10):
		var a := pair[1] as CareerRecords.PlayerRecord
		var b := pair[2] as CareerRecords.PlayerRecord
		rows.append([cell_player(a.id, a.nickname), cell_player(b.id, b.nickname), PersonVoice.bond_word(int(pair[0])), "%+d" % int(pair[0])])
	link_table(card, PackedStringArray(["Player", "Player", "Relationship", "Strength"]), rows)
	card.add_child(UIFactory.label("Good relationships help a line-up coordinate in matches; rivalries hurt it.", &"MutedLabel", true))


## Who runs the club, who works there and what it has to offer.
func _club(repo: CareerRepository) -> void:
	var staff := UIFactory.card(self, "Staff")
	var opinions := repo.world.staff_abilities(true)
	var rows: Array[Array] = []
	for person: Dictionary in repo.world.staff_at(org.id):
		rows.append([CareerStaffPage.cell_staff(person), StaffCatalog.job_name(StringName(str(person["current_job"]))),
			StaffCatalog.known_for(opinions[str(person["id"])]), str(int(person["reputation"])),
			CareerCatalog.format_money(int(person["monthly_salary"])), GameDate.format(int(person["end_day"]))])
	if rows.is_empty():
		staff.add_child(UIFactory.label("Nobody at the moment.", &"MutedLabel"))
	else:
		link_table(staff, PackedStringArray(["Name", "Job", "Known for", "Reputation", "Salary", "Contract until"]), rows)
	var club := repo.world.club(org.id)
	_approach(repo, club)
	if club.is_empty():
		return
	var row := add_row()
	var about := UIFactory.card(row, "The club")
	UIFactory.key_value_grid(about, [PackedStringArray(["Home", "%s, %s" % [club["city_name"], CareerCatalog.nation_name(str(club["nation_id"]))]]),
		PackedStringArray(["Owned by", "%s (%s)" % [club["owner_name"], club["owner_kind"]]]),
		PackedStringArray(["Supporters", "%d,%03d" % [floori(int(club["fans"]) / 1000.0), int(club["fans"]) % 1000]
			if int(club["fans"]) >= 1000 else str(int(club["fans"]))]),
		PackedStringArray(["Founded", GameDate.format_year(org.founded_day)])] as Array[PackedStringArray])
	var facilities := UIFactory.card(row, "Facilities")
	UIFactory.key_value_grid(facilities, [PackedStringArray(["Training", StaffCatalog.level_word(int(club["training_level"]))]),
		PackedStringArray(["Match analysis", StaffCatalog.level_word(int(club["analysis_level"]))]),
		PackedStringArray(["Player care", StaffCatalog.level_word(int(club["wellbeing_level"]))]),
		PackedStringArray(["Academy", StaffCatalog.level_word(int(club["youth_level"]))])] as Array[PackedStringArray])
	facilities.add_child(UIFactory.label("Staff and facilities decide how much the team gets out of its training, and how well tired players are looked after. A good judge of players on the staff helps the club find better signings.", &"MutedLabel", true))
	var work := repo.board.work_at(org.id)
	if not work.is_empty():
		facilities.add_child(UIFactory.label("Being improved: %s, ready on %s." % [ClubBoard.FACILITY_NAMES[str(work["facility"])],
			GameDate.format(int(work["done_day"]))], &"AccentLabel", true))
	_academy(repo, club)


## How the manager has the team play, and how safe the job looks.
func _approach(repo: CareerRepository, club: Dictionary) -> void:
	var approach := repo.management.approach(org.id)
	if approach.is_empty():
		return
	var card := UIFactory.card(self, "How they play")
	var style := TeamStyle.parse(approach)
	card.add_child(UIFactory.label(TeamStyle.describe(style), &"AccentLabel", true))
	var lines: Array[PackedStringArray] = []
	for part: StringName in TeamStyle.PARTS:
		lines.append(PackedStringArray([TeamStyle.NAMES[part], TeamStyle.word(part, float(style[part]))]))
	lines.append(PackedStringArray(["Players", TeamStyle.suits_word(float(approach["suits"]))]))
	var manager := repo.world.staff_member(str(approach["manager_id"]))
	if not manager.is_empty() and str(manager["organisation_id"]) == org.id:
		var in_charge := str(manager["current_job"]) == String(StaffCatalog.MANAGER)
		lines.append(PackedStringArray(["Decided by", "%s %s%s, since %s" % [manager["first_name"], manager["last_name"],
			"" if in_charge else " (coach, until a manager is found)", GameDate.format(int(approach["since_day"]))]]))
		if in_charge and not club.is_empty():
			lines.append(PackedStringArray(["Manager's position", JobSecurity.position(repo, org.id, float(approach["trust"]))]))
	else:
		lines.append(PackedStringArray(["Decided by", "Nobody at the moment"]))
	UIFactory.key_value_grid(card, lines)


func _matches(repo: CareerRepository) -> void:
	var upcoming := UIFactory.card(self, "Upcoming")
	_series_table(repo, upcoming, repo.organisation_series(org.id, 10, true), true)
	var played := UIFactory.card(self, "Results")
	_series_table(repo, played, repo.organisation_series(org.id, 40), false)


func _finances(repo: CareerRepository) -> void:
	var money := ClubBoard.outlook(repo, org.id)
	var row := add_row(12)
	for tile: Array in [["Balance", repo.organisation_balance(org.id)], ["Income a month", money["income"]], ["Costs a month", money["costs"]]]:
		UIFactory.stat_tile(row, str(tile[0]), CareerCatalog.format_money(int(tile[1])))
	var month := add_row()
	var flow := UIFactory.card(month, "An ordinary month")
	var lines: Array[PackedStringArray] = []
	for part: Array in [["Sponsors", "sponsors"], ["Supporters", "audience"], ["Player wages", "players"], ["Staff wages", "staff"], ["Upkeep and academy", "upkeep"]]:
		lines.append(PackedStringArray([str(part[0]), CareerCatalog.format_money(int(money[part[1]]))]))
	UIFactory.key_value_grid(flow, lines)
	flow.add_child(UIFactory.label("Prize money and transfer fees come on top.", &"MutedLabel", true))
	_owner_plan(repo, month)
	_sponsors(repo)
	var card := UIFactory.card(self, "Ledger")
	var rows: Array[PackedStringArray] = []
	for entry: Dictionary in repo.ledger(org.id, false, 30):
		rows.append(PackedStringArray([GameDate.format(int(entry["day"])), str(entry["kind"]).capitalize(),
			str(entry["note"]), CareerCatalog.format_money(int(entry["amount"]))]))
	UIFactory.table(card, PackedStringArray(["Date", "Kind", "Note", "Amount"]), rows)


## What the owner wants and allows this year.
func _owner_plan(repo: CareerRepository, parent: Container) -> void:
	var plan := repo.board.plan(org.id)
	if plan.is_empty():
		return
	var card := UIFactory.card(parent, "The owner's plan" if repo.manager.owner_of(org.id).is_empty() else "The plan")
	var position := repo.circuit.position_of(org.id)
	UIFactory.key_value_grid(card, [PackedStringArray(["Aims to finish", "%s in the world or better" % WorldSeasons.ordinal(int(plan["target"]))]),
		PackedStringArray(["Now", WorldSeasons.ordinal(position) if position > 0 else "Unranked"]),
		PackedStringArray(["Player wages allowed", "%s a month" % CareerCatalog.format_money(int(plan["wage_budget"]))]),
		PackedStringArray(["Left for transfers", CareerCatalog.format_money(int(plan["transfer_budget"]))])] as Array[PackedStringArray])
	card.add_child(UIFactory.label("Budgets are set every January and July, the place to finish every January.", &"MutedLabel", true))


func _sponsors(repo: CareerRepository) -> void:
	var card := UIFactory.card(self, "Sponsors")
	var rows: Array[PackedStringArray] = []
	for deal: Dictionary in repo.board.sponsors(org.id):
		rows.append(PackedStringArray([str(deal["name"]), "Main sponsor" if str(deal["kind"]) == Sponsors.MAIN else "Partner",
			CareerCatalog.format_money(int(deal["monthly"])), "%s or better" % WorldSeasons.ordinal(int(deal["target"])),
			CareerCatalog.format_money(int(deal["bonus"])) if int(deal["bonus"]) > 0 else "—", GameDate.format(int(deal["end_day"]))]))
	if rows.is_empty():
		card.add_child(UIFactory.label("Nobody at the moment.", &"MutedLabel"))
	else:
		UIFactory.table(card, PackedStringArray(["Company", "Kind", "A month", "Hopes for", "Bonus if so", "Until"]), rows)


## Young amateurs who train with the club.
func _academy(repo: CareerRepository, club: Dictionary) -> void:
	var card := UIFactory.card(self, "Academy")
	var members := repo.board.academy(org.id)
	card.add_child(UIFactory.label("%d of %d places taken. Academy players learn faster than other amateurs and are offered a contract here first." % [
		members.size(), Academies.places(int(club["youth_level"]))], &"MutedLabel", true))
	var today := repo.current_day()
	var rows: Array[PackedStringArray] = []
	for member: Dictionary in members:
		rows.append(PackedStringArray([str(member["nickname"]), "%s %s" % [member["first_name"], member["last_name"]], CareerCatalog.role_name(StringName(str(member["role"]))),
			str(GameDate.age(int(member["birth_day"]), today)), CareerCatalog.nation_name(str(member["nation_id"])), str(int(member["believed"])),
			GameDate.format(int(member["since_day"]))]))
	if not rows.is_empty():
		UIFactory.table(card, PackedStringArray(["Nickname", "Name", "Role", "Age", "Nation", "Rating", "Since"]), rows)


func _history(repo: CareerRepository) -> void:
	var finishes := UIFactory.card(self, "Season finishes")
	var rows: Array[Array] = []
	for entry: Dictionary in repo.organisation_records(org.id):
		rows.append([str(int(entry["season_year"])), cell_link(str(entry["competition_name"]), &"competitions",
			{"competition_id": str(entry["competition_id"]), "year": int(entry["season_year"])}),
			WorldSeasons.ordinal(int(entry["position"])), "%d–%d" % [int(entry["won"]), int(entry["lost"])],
			CareerCatalog.format_money(int(entry["prize"]))])
	if rows.is_empty():
		finishes.add_child(UIFactory.label("No completed seasons yet.", &"MutedLabel"))
	else:
		link_table(finishes, PackedStringArray(["Year", "Competition", "Finish", "Series", "Prize"]), rows)
	var moves := UIFactory.card(self, "Promotions and relegations")
	var move_rows: Array[PackedStringArray] = []
	for entry: Dictionary in repo.organisation_moves(org.id):
		move_rows.append(PackedStringArray([GameDate.format(int(entry["day"])), "Tier %d → %d" % [int(entry["from_tier"]),
			int(entry["to_tier"])], str(entry["reason"])]))
	if move_rows.is_empty():
		moves.add_child(UIFactory.label("Always in this tier.", &"MutedLabel"))
	else:
		UIFactory.table(moves, PackedStringArray(["Date", "Move", "Why"]), move_rows)
	var book: Array[Array] = []
	for entry: Dictionary in repo.stories.club_records(org.id):
		book.append([str(entry["what"]), str(entry["name"]) if str(entry["who"]).is_empty() else cell_player(str(entry["who"]), str(entry["name"])), str(entry["how"])])
	if not book.is_empty():
		link_table(UIFactory.card(self, "Club records"), PackedStringArray(["Record", "Held by", ""]), book)
	var info := UIFactory.card(self, "Club")
	UIFactory.key_value_grid(info, [PackedStringArray(["Short name", org.short_name]),
		PackedStringArray(["Founded", GameDate.format_year(org.founded_day)])] as Array[PackedStringArray])


## A table of series with the opponent and the report linked.
func _series_table(_repo: CareerRepository, card: VBoxContainer, fixtures: Array[Dictionary], upcoming: bool) -> void:
	if fixtures.is_empty():
		card.add_child(UIFactory.label("None.", &"MutedLabel"))
		return
	var rows: Array[Array] = []
	for fixture: Dictionary in fixtures:
		var home := str(fixture["home_id"]) == org.id
		var opponent_id := str(fixture["away_id"]) if home else str(fixture["home_id"])
		var opponent := str(fixture["away_name"]) if home else str(fixture["home_name"])
		var result := ""
		if not upcoming:
			var own := int(fixture["home_maps"]) if home else int(fixture["away_maps"])
			var other := int(fixture["away_maps"]) if home else int(fixture["home_maps"])
			result = "%s %d–%d" % ["W" if own > other else "L", own, other]
		rows.append([GameDate.format(int(fixture["scheduled_day"])), str(fixture["competition_name"]),
			cell_team(opponent_id, ("vs " if home else "@ ") + opponent),
			cell_link(result if not upcoming else "Preview", &"series", {"series_id": int(fixture["id"])})])
	link_table(card, PackedStringArray(["Date", "Competition", "Opponent", "Result"]), rows)


func _news(stories: Array[Dictionary], card: VBoxContainer) -> void:
	if stories.is_empty():
		card.add_child(UIFactory.label("Nothing yet.", &"MutedLabel"))
		return
	var rows: Array[PackedStringArray] = []
	for story: Dictionary in stories:
		rows.append(PackedStringArray([GameDate.format(int(story["day"])), str(story["headline"])]))
	UIFactory.table(card, PackedStringArray(["Date", "Story"]), rows)
