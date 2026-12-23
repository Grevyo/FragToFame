class_name CareerManagerHomePage
extends CareerPage
## Home in a Manager Career: the next match, the last results, where the manager stands with the owner,
## and any offer waiting for an answer.

const SHOWN_RESULTS: int = 5


func get_page_title() -> String:
	return "Home"


func build_page() -> void:
	if add_no_career_notice():
		return
	var session := career()
	var repo := session.repo
	var me := session.manager()
	var club := session.club_id()
	if not session.warning.is_empty():
		add_child(UIFactory.label(session.warning, &"WarningLabel", true))
	CareerManagerPage.offer_cards(self, repo, session.human_manager_id)
	if club.is_empty():
		var card := UIFactory.card(self, "Between jobs")
		card.add_child(UIFactory.label("You have no club. Ask for one of the free jobs, or let the calendar run: clubs that want you will say so.",
			&"MutedLabel", true))
		card.add_child(link("Free jobs", &"manager_career", {}))
	else:
		_next_match(repo, club)
		var row := add_row()
		_standing(UIFactory.card(row, str(me["org_name"])), repo, club)
		_results(UIFactory.card(row, "Latest results"), repo, club)
	var news := UIFactory.card(self, "Latest news")
	story_table(news, repo.news(5, WorldSimulation.NOTABLE), "No notable news yet. Press Continue (top right).")
	news.add_child(link("All news", &"news", {}))


func _next_match(repo: CareerRepository, club: String) -> void:
	var today := repo.current_day()
	var card := UIFactory.card(self, "Next match")
	var next := repo.manager.next_series(club, today)
	if next.is_empty():
		card.add_child(UIFactory.label("Nothing is scheduled at the moment.", &"MutedLabel", true))
		return
	var home := str(next["home_id"]) == club
	var opponent := str(next["away_id"] if home else next["home_id"])
	card.add_child(team_link(opponent, "Against %s" % next["away_name" if home else "home_name"]))
	card.add_child(UIFactory.label("%s · best of %d · %s" % [next["competition_name"], int(next["best_of"]),
		"today" if int(next["scheduled_day"]) == today else GameDate.format_at(int(next["scheduled_day"]), int(next["kick_off"]))], &"MutedLabel", true))
	var approach := repo.management.approach(opponent)
	var position := repo.circuit.position_of(opponent)
	UIFactory.key_value_grid(card, [
		PackedStringArray(["World ranking", WorldSeasons.ordinal(position) if position > 0 else "Unranked"]),
		PackedStringArray(["Form", CareerNewsPage.form_label(repo.organisation_form(opponent))]),
		PackedStringArray(["How they play", TeamStyle.describe(TeamStyle.parse(approach)) if not approach.is_empty() else "Unknown"])])
	var buttons := UIFactory.hbox(8)
	card.add_child(buttons)
	if int(next["scheduled_day"]) == today:
		var play := UIFactory.button("Go to the match", &"AccentButton")
		play.pressed.connect(func() -> void: go(&"match_day"))
		buttons.add_child(play)
	var squad := UIFactory.button("Pick the team", &"" if int(next["scheduled_day"]) == today else &"AccentButton")
	squad.pressed.connect(func() -> void: go(&"squad"))
	buttons.add_child(squad)
	var week := UIFactory.button("Plan the week")
	week.pressed.connect(func() -> void: go(&"team_week"))
	buttons.add_child(week)


func _standing(card: VBoxContainer, repo: CareerRepository, club: String) -> void:
	var approach := repo.management.approach(club)
	var owner_row := repo.world.club(club)
	var plan := repo.board.plan(club)
	var position := repo.circuit.position_of(club)
	var rows: Array[PackedStringArray] = [
		PackedStringArray(["World ranking", WorldSeasons.ordinal(position) if position > 0 else "Unranked"]),
		PackedStringArray(["Form", CareerNewsPage.form_label(repo.organisation_form(club))])]
	if not plan.is_empty():
		rows.append(PackedStringArray(["The owner expects", "%s in the world or better" % WorldSeasons.ordinal(int(plan["target"]))]))
	if not approach.is_empty():
		rows.append(PackedStringArray(["Your position", JobSecurity.word(float(approach["trust"]), int(owner_row.get("patience", 10)))]))
		rows.append(PackedStringArray(["How the team plays", TeamStyle.describe(TeamStyle.parse(approach))]))
	UIFactory.key_value_grid(card, rows)
	var row := UIFactory.hbox(8)
	card.add_child(row)
	row.add_child(team_link(club, "The club"))
	row.add_child(UIFactory.label("·", &"MutedLabel"))
	row.add_child(link("Transfers & contracts", &"transfers", {}))


func _results(card: VBoxContainer, repo: CareerRepository, club: String) -> void:
	var rows: Array[Array] = []
	for series: Dictionary in repo.manager.last_series(club, SHOWN_RESULTS):
		var home := str(series["home_id"]) == club
		var own := int(series["home_maps"] if home else series["away_maps"])
		var other := int(series["away_maps"] if home else series["home_maps"])
		rows.append([GameDate.format(int(series["scheduled_day"])), str(series["away_name"] if home else series["home_name"]),
			cell_link("%s %d-%d" % ["Won" if own > other else "Lost", own, other], &"series", {"series_id": int(series["id"])})])
	if rows.is_empty():
		card.add_child(UIFactory.label("No matches played yet.", &"MutedLabel", true))
		return
	link_table(card, PackedStringArray(["Date", "Against", "Result"]), rows)
	card.add_child(UIFactory.label("Open a result to see the report and watch it round by round.", &"MutedLabel", true))
