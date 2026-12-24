class_name CareerPlayerPage
extends CareerPage
## One player's pages: Overview (profile and scouting), Stats, Maps, Career and News, with a
## Compare button. Opened from any player name ({player_id, tab}).

const TABS: Array[Array] = [["overview", "Overview"], ["stats", "Stats"], ["maps", "Maps"],
	["career", "Career"], ["news", "News"]]
## Form windows on the Stats tab (label, days back; 0 = all time).
const STORY_LENGTH: int = 20
const FORM_WINDOWS: Array[Array] = [["Last 30 days", 30], ["Last 90 days", 90], ["Last year", 365], ["All time", 0]]

## Development card: months listed, the period progress is judged over, and how well (scouting
## confidence, %) the world must know a player before their progress is common knowledge.
const SHOWN_MONTHS: int = 6
const TREND_DAYS: int = 182
const TREND_CONFIDENCE: int = 45

var player: CareerRecords.PlayerRecord
## Recent months and progress (Overview tab, AI professionals after their first month).
var development_card: VBoxContainer
## The scouting card (Overview tab, AI professionals only).
var scouting_card: VBoxContainer


func get_page_title() -> String:
	return player.display_name() if player != null else "Player"


func build_page() -> void:
	if add_no_career_notice():
		return
	var repo := career().repo
	player = repo.get_player(str(args.get("player_id", "")))
	if player == null:
		var missing := UIFactory.card(self, "Pick a player")
		missing.add_child(UIFactory.label("Open a player from Players, a squad, a table or a match report.", &"MutedLabel", true))
		missing.add_child(link("Browse players", &"players", {}))
		return
	_header(repo)
	var tab := str(args.get("tab", "overview"))
	add_tabs(TABS, tab)
	match tab:
		"stats":
			_stats(repo)
		"maps":
			_maps(repo)
		"career":
			_career(repo)
		"news":
			var talks := UIFactory.card(self, "Interviews")
			var said: Array[Dictionary] = []
			var stories: Array[Dictionary] = []
			for story: Dictionary in repo.news_about(player.id, "", 60):
				if str(story["kind"]) == WorldSimulation.NEWS_INTERVIEW:
					said.append(story)
				else:
					stories.append(story)
			story_table(talks, said, "Has not spoken to the press yet.")
			var card := UIFactory.card(self, "In the news")
			story_table(card, stories, "No stories about this player yet.")
		_:
			_overview()


func _header(repo: CareerRepository) -> void:
	var row := add_row(12)
	var contract := repo.active_contract(player.id)
	if contract != null:
		var org := repo.get_organisation(contract.organisation_id)
		if org != null:
			row.add_child(team_link(org.id, org.name))
			row.add_child(UIFactory.label("· %s%s" % [CareerCatalog.role_name(contract.role),
				" (bench)" if contract.is_substitute else ""], &"MutedLabel"))
	else:
		row.add_child(UIFactory.label("Free agent" if player.status == "active" else player.status.capitalize(), &"MutedLabel"))
	var condition := repo.team.condition(player.id)
	if PlayerCondition.is_out(condition, repo.current_day()):
		row.add_child(UIFactory.label("Out with %s until %s" % [condition["injury"], GameDate.format(int(condition["out_until"]))], &"WarningLabel"))
	var second_career := repo.world.staff_of_player(player.id)
	if not second_career.is_empty():
		row.add_child(link("Now: %s" % StaffCatalog.job_name(StringName(str(second_career["job"]))).to_lower(), &"staff",
			{"staff_id": str(second_career["id"])}))
	var country := repo.nations.record_of(player.id)
	if not country.is_empty():
		row.add_child(link("%d %s for %s" % [int(country["caps"]), "match" if int(country["caps"]) == 1 else "matches", NationTeams.called(str(country["nation_id"]))], &"nations", {"nation": str(country["nation_id"])}))
	row.add_child(UIFactory.expand_spacer())
	row.add_child(UIFactory.label("Rating %d · Reputation %d" % [repo.perceived_rating(player.id), repo.reputation(player.id)],
		&"AccentLabel"))
	var compare := UIFactory.button("Compare…")
	var player_id := player.id
	compare.pressed.connect(func() -> void: go(&"compare", {"a": player_id}))
	row.add_child(compare)
	var follow := CareerFollowingPage.button_for(self, Following.PLAYER, player.id)
	if follow != null:
		row.add_child(follow)


func _overview() -> void:
	var session := career()
	if session.is_manager():
		if not session.club_id().is_empty():
			CareerTransfersPage.approach_card(self, session.repo, session.club_id(), player)
		_club_report(session)
	elif not player.is_human and player.status == "active":
		_build_scouting(session)
	_development(session.repo)
	_person(session.repo)
	PlayerView.build(self, session.repo, player.id, false, session.human_player_id)


## What their latest months were like, and so why they are improving or not (AI professionals). Shows
## what anyone could see; whether it is working is only known about players the world knows well.
func _development(repo: CareerRepository) -> void:
	var months := repo.growth_months(player.id, SHOWN_MONTHS)
	if player.is_human or months.is_empty():
		return
	development_card = UIFactory.card(self, "Development")
	var trend := repo.ability_trend(player.id, repo.current_day() - TREND_DAYS)
	var read := "Not known well enough to judge their progress. Scout them to learn more."
	if repo.perceived_confidence(player.id) >= TREND_CONFIDENCE:
		read = "Improving quickly" if trend >= 4 else ("Improving" if trend >= 1 else ("Declining" if trend <= -1 else "Holding their level"))
	development_card.add_child(UIFactory.label(read, &"AccentLabel", true))
	var rows: Array[PackedStringArray] = []
	for month: Dictionary in months:
		var maps := int(month["maps"])
		rows.append(PackedStringArray([GameDate.format(int(month["day"]) - 1).substr(3), str(maps),
			"%.2f" % float(month["rating"]) if maps > 0 else "—", str(month["note"])]))
	UIFactory.table(development_card, PackedStringArray(["Month", "Maps", "Rating", "What shaped it"]), rows)


## Who speaks for them, where they really belong and what they were promised, as the news would have it.
func _business(repo: CareerRepository, card: VBoxContainer) -> void:
	var agent := repo.market.agent_of(player.id)
	var lines: Array[PackedStringArray] = [PackedStringArray(["Agent", "Speaks for themselves" if agent.is_empty() else "%s %s" % [agent["first_name"], agent["last_name"]]])]
	var loan: Dictionary = repo.market.loans().get(player.id, {})
	if not loan.is_empty():
		lines.append(PackedStringArray(["On loan", "From %s until %s" % [loan["parent_name"], GameDate.format(int(loan["until_day"]))]]))
	var promise: Dictionary = repo.market.promises().get(player.id, {})
	if not promise.is_empty():
		lines.append(PackedStringArray(["Was promised", "%s, by %s" % [SquadPromises.NAMES[str(promise["kind"])].capitalize(), GameDate.format(int(promise["due_day"]))]]))
	var buyout := repo.market.buyout_of(player.id)
	if buyout > 0:
		lines.append(PackedStringArray(["Buy-out", CareerCatalog.format_money(buyout)]))
	UIFactory.key_value_grid(card, lines)


## Who they are: personality, drive, goal, mood and relationships (AI professionals).
func _person(repo: CareerRepository) -> void:
	var person := repo.person(player.id)
	var bonds := repo.relationships_of(player.id, 8)
	if person.is_empty() and bonds.is_empty():
		return
	var row := add_row()
	if not person.is_empty():
		var card := UIFactory.card(row, "The person")
		card.add_child(UIFactory.label(" · ".join(PersonVoice.descriptors(person)), &"AccentLabel", true))
		var happiness := int(person["happiness"])
		var wants := int(person["wants_move"]) == 1
		var goal := PersonVoice.goal_text(str(person["goal"]), repo.life.name_of(str(person["goal_target"])))
		UIFactory.key_value_grid(card, [PackedStringArray(["Background", str(person["background"])]),
			PackedStringArray(["Driven by", PersonVoice.drive_text(str(person["drive"]))]),
			PackedStringArray(["Career goal", goal]),
			PackedStringArray(["Mood", "%s (%s)" % [PersonVoice.mood_word(happiness, wants), person["mood_reason"]]
				if not str(person["mood_reason"]).is_empty() else PersonVoice.mood_word(happiness, wants)]),
			PackedStringArray(["Speaks", PersonVoice.tone(person).capitalize()])] as Array[PackedStringArray])
		_business(repo, card)
		_story(repo)
	var people := UIFactory.card(row, "Relationships")
	if bonds.is_empty():
		people.add_child(UIFactory.label("No strong feelings either way yet.", &"MutedLabel", true))
		return
	var rows: Array[Array] = []
	for bond: Dictionary in bonds:
		rows.append([cell_player(str(bond["other_id"]), str(bond["nickname"])), PersonVoice.bond_word(int(bond["strength"])),
			"%+d" % int(bond["strength"])])
	link_table(people, PackedStringArray(["With", "Relationship", "Strength"]), rows)


## What has happened to them, how they still feel about it, and what they wanted before.
func _story(repo: CareerRepository) -> void:
	var card := UIFactory.card(self, "Their story")
	var told: Array[Array] = []
	for memory: Dictionary in repo.life.memories_of(player.id, STORY_LENGTH):
		told.append([int(memory["day"]), Memories.story(memory)])
	for goal: Dictionary in repo.life.past_goals(player.id):
		told.append([int(goal["ended_day"]), "%s: %s" % [Ambitions.OUTCOMES[str(goal["outcome"])],
			PersonVoice.within(PersonVoice.goal_text(str(goal["goal"]), repo.life.name_of(str(goal["target"]))))]])
	if told.is_empty():
		card.add_child(UIFactory.label("Nothing they will look back on yet.", &"MutedLabel", true))
		return
	told.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	var rows: Array[PackedStringArray] = []
	for entry: Array in told.slice(0, STORY_LENGTH):
		rows.append(PackedStringArray([GameDate.format(int(entry[0])), str(entry[1])]))
	UIFactory.table(card, PackedStringArray(["When", "What happened"]), rows)


func _stats(repo: CareerRepository) -> void:
	var card := UIFactory.card(self, "Simulated series")
	card.add_child(UIFactory.label("Maps the match engine simulated round by round. Separate from the statistics of matches you play.",
		&"MutedLabel", true))
	var rows: Array[PackedStringArray] = []
	var today := repo.current_day()
	for window: Array in FORM_WINDOWS:
		var days := int(window[1])
		var form := repo.sim_form(player.id, today - days if days > 0 else 0)
		var maps := int(form["maps"])
		rows.append(PackedStringArray([str(window[0]), str(maps), str(int(form["won"])),
			"%.2f" % float(form["rating"]) if maps > 0 else "—",
			"%d – %d" % [int(form["kills"]), int(form["deaths"])], str(int(form["assists"])),
			str(int(form["opening_kills"])), str(int(form["clutch_wins"]))]))
	UIFactory.table(card, PackedStringArray(["Period", "Maps", "Won", "Rating", "K – D", "Assists", "Openings", "Clutches"]), rows)
	var recorded := UIFactory.card(self, "Recorded matches")
	var totals := repo.performance_totals(player.id)
	var matches := int(totals.get("matches", 0))
	if matches == 0:
		recorded.add_child(UIFactory.label("No matches played in the FPS yet.", &"MutedLabel"))
		return
	UIFactory.key_value_grid(recorded, [PackedStringArray(["Matches", str(matches)]),
		PackedStringArray(["Kills – deaths", "%d – %d" % [int(totals.get("kills", 0)), int(totals.get("deaths", 0))]]),
		PackedStringArray(["F2F performance rating", "%.2f" % MatchStatistics.rating(totals)])] as Array[PackedStringArray])
	recorded.add_child(link("Full statistics", &"statistics", {}))


func _maps(repo: CareerRepository) -> void:
	var summary := UIFactory.card(self, "By map")
	var map_rows: Array[PackedStringArray] = []
	for entry: Dictionary in repo.player_map_stats(player.id):
		map_rows.append(PackedStringArray([map_name(str(entry["map_id"])), str(int(entry["maps"])),
			"%d%%" % roundi(100.0 * float(entry["won"]) / maxf(float(entry["maps"]), 1.0)), "%.2f" % float(entry["rating"]),
			"%d – %d" % [int(entry["kills"]), int(entry["deaths"])]]))
	if map_rows.is_empty():
		summary.add_child(UIFactory.label("No simulated maps yet.", &"MutedLabel"))
	else:
		UIFactory.table(summary, PackedStringArray(["Map", "Played", "Won", "Rating", "K – D"]), map_rows)
	var recent := UIFactory.card(self, "Recent maps")
	var rows: Array[Array] = []
	for line: Dictionary in repo.player_lines(player.id, 40):
		var score := "—"
		if line["home_rounds"] != null:
			var home := int(line["at_home"]) == 1
			score = "%d–%d" % [int(line["home_rounds"]) if home else int(line["away_rounds"]),
				int(line["away_rounds"]) if home else int(line["home_rounds"])]
		var opponent: Variant = "Your match" if line["opponent_id"] == null else cell_team(str(line["opponent_id"]),
			str(line["opponent_name"]))
		if line["other_nation"] != null:
			opponent = cell_team(NationTeams.PREFIX + str(line["other_nation"]), CareerCatalog.nation_name(str(line["other_nation"])))
		var report: Variant = score if line["series_id"] == null else cell_link(score, &"series", {"series_id": int(line["series_id"])})
		rows.append([GameDate.format(int(line["day"])), str(line["competition_name"]) if line["competition_name"] != null else (NationsCup.NAME if line["other_nation"] != null else ""),
			opponent, map_name(str(line["map_id"])) if line["map_id"] != null else "", report,
			"%d – %d – %d" % [int(line["kills"]), int(line["deaths"]), int(line["assists"])], "%.2f" % float(line["rating"])])
	if rows.is_empty():
		recent.add_child(UIFactory.label("No simulated maps yet.", &"MutedLabel"))
	else:
		link_table(recent, PackedStringArray(["Date", "Competition", "Opponent", "Map", "Score", "K – D – A", "Rating"]), rows)


func _career(repo: CareerRepository) -> void:
	_seasons(repo)
	var clubs := UIFactory.card(self, "Contracts")
	var rows: Array[Array] = []
	var history := repo.contract_history(player.id)
	history.reverse()
	for contract: CareerRecords.ContractRecord in history:
		var org := repo.get_organisation(contract.organisation_id)
		rows.append([GameDate.format(contract.start_day), GameDate.format(contract.end_day),
			cell_team(contract.organisation_id, org.name if org != null else contract.organisation_id),
			CareerCatalog.role_name(contract.role), CareerCatalog.format_money(contract.monthly_salary), contract.status.capitalize()])
	if rows.is_empty():
		clubs.add_child(UIFactory.label("Never signed for an organisation.", &"MutedLabel"))
	else:
		link_table(clubs, PackedStringArray(["From", "Until", "Organisation", "Role", "Salary", "Status"]), rows)
	var past := CareerStaffPage.past_rows(repo, player.id)
	if not past.is_empty():
		link_table(UIFactory.card(self, "Earlier career"), PackedStringArray(["From", "Until", "Organisation", "Role"]), past)
	var honours := UIFactory.card(self, "Honours")
	var honour_rows: Array[Array] = []
	for honour: Dictionary in repo.honours(player.id):
		honour_rows.append([str(int(honour["season_year"])), WorldSeasons.ordinal(int(honour["position"])),
			cell_link(str(honour["competition_name"]), &"competitions", {"competition_id": str(honour["competition_id"]),
				"year": int(honour["season_year"])}), cell_team(str(honour["organisation_id"]), str(honour["org_name"]))])
	if honour_rows.is_empty():
		honours.add_child(UIFactory.label("No honours yet.", &"MutedLabel"))
	else:
		link_table(honours, PackedStringArray(["Year", "Finish", "Competition", "With"]), honour_rows)


## Year by year: the clubs, the matches for them, titles, prizes and (for humans) what it paid.
func _seasons(repo: CareerRepository) -> void:
	var earned: Dictionary[int, int] = {}
	if player.is_human:
		earned = repo.awards.earnings_of(player.id)
	var titles: Dictionary[int, int] = {}
	for honour: Dictionary in repo.honours(player.id):
		if int(honour["position"]) == 1:
			titles[int(honour["season_year"])] = titles.get(int(honour["season_year"]), 0) + 1
	var rows: Array[Array] = []
	var told: Array[int] = []
	for season: Dictionary in repo.awards.seasons_of(player.id):
		var year := int(season["year_index"]) + 1
		var first := not told.has(year)
		told.append(year)
		var row: Array = ["Year %d" % year, "—" if season["organisation_id"] == null else cell_team(str(season["organisation_id"]), str(season["org_name"])),
			str(int(season["maps"])), "%d%%" % roundi(100.0 * int(season["won"]) / maxi(int(season["maps"]), 1)), "%d – %d" % [int(season["kills"]), int(season["deaths"])],
			"%.2f" % float(season["rating"]), str(titles.get(year, 0)) if first else ""]
		if player.is_human:
			row.append(CareerCatalog.format_money(earned.get(year - 1, 0)) if first else "")
		rows.append(row)
	if not rows.is_empty():
		var headers := PackedStringArray(["Year", "Club", "Maps", "Won", "K – D", "Rating", "Titles"])
		if player.is_human:
			headers.append("Earned")
		link_table(UIFactory.card(self, "Year by year"), headers, rows)
	var prizes: Array[Array] = []
	for award: Dictionary in repo.awards.of_player(player.id):
		var kind := str(award["kind"])
		prizes.append(["Year %d" % int(award["year"]), "%s · %s" % [SeasonAwards.NAMES[kind], award["competition_name"]] if kind == SeasonAwards.EVENT else SeasonAwards.title(kind, str(award["detail"])),
			"—" if award["organisation_id"] == null else cell_team(str(award["organisation_id"]), str(award["org_name"])), "%.2f" % float(award["value"])])
	if not prizes.is_empty():
		link_table(UIFactory.card(self, "Prizes"), PackedStringArray(["Year", "Prize", "Club", "Rating"]), prizes)
	if player.is_human:
		var moments := repo.awards.milestones(player.id, [WorldSimulation.NEWS_SIGNING, WorldSimulation.NEWS_TRANSFER, WorldSimulation.NEWS_LOAN, WorldSimulation.NEWS_SEASON])
		if not moments.is_empty():
			moments.reverse()
			story_table(UIFactory.card(self, "Moments to remember"), moments, "")


## Manager Career: what the club's own people make of a player at another club.
func _club_report(session: CareerSession) -> void:
	var club := session.club_id()
	var contract := session.repo.active_contract(player.id)
	if club.is_empty() or player.status != "active" or (contract != null and contract.organisation_id == club):
		return
	scouting_card = UIFactory.card(self, "What your staff say")
	var report: Dictionary = (session.repo.market.reports().get(club, {}) as Dictionary).get(player.id, {})
	if report.is_empty():
		scouting_card.add_child(UIFactory.label("Nobody at the club has watched this player yet.", &"MutedLabel", true))
		return
	UIFactory.key_value_grid(scouting_card, [
		PackedStringArray(["They would say", str(roundi(ClubKnowledge.view(float(session.repo.perceived_rating(player.id)), report)))]),
		PackedStringArray(["The world says", str(session.repo.perceived_rating(player.id))]),
		PackedStringArray(["How sure they are", ClubKnowledge.sure_word(float(report["confidence"]))])])


func _build_scouting(session: CareerSession) -> void:
	scouting_card = UIFactory.card(self, "Scouting report")
	var subject_id := player.id
	var report := session.repo.last_scout_report(session.human_player_id, subject_id)
	if not report.is_empty():
		scouting_card.add_child(UIFactory.label("Last report · %s · confidence +%d" % [
			GameDate.format(int(report["day"])), int(report["change"])], &"MutedLabel", true))
	if not session.repo.development_today(session.human_player_id, CareerDevelopment.SCOUTING).is_empty():
		scouting_card.add_child(UIFactory.label("Today's scouting report is complete.", &"MutedLabel", true))
		return
	var scout := UIFactory.button("Scout player", &"AccentButton")
	var status := UIFactory.label("", &"WarningLabel", true)
	scouting_card.add_child(scout)
	scouting_card.add_child(status)
	scout.pressed.connect(func() -> void:
		decide(self, status, &"scout", [subject_id]))
