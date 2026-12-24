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
	road_card()
	CareerManagerPage.offer_cards(self, repo, session.human_manager_id)
	CareerNationsPage.question_card(self, repo, session.human_manager_id, true)
	var country := repo.nations.coached_by(session.human_manager_id)
	if not country.is_empty():
		add_child(link("You coach %s" % NationTeams.called(country), &"nations", {"nation": country}))
	if club.is_empty():
		var card := UIFactory.card(self, "Between jobs")
		card.add_child(UIFactory.label("You have no club. Ask for one of the free jobs, start a club of your own, or let the calendar run: clubs that want you will say so.",
			&"MutedLabel", true))
		card.add_child(link("Free jobs and your own club", &"manager_career", {}))
	else:
		_next_match(repo, club)
		_talk_card(repo, session.human_manager_id)
		press_card(session.human_manager_id)
		var row := add_row()
		_standing(UIFactory.card(row, str(me["org_name"])), repo, club)
		_results(UIFactory.card(row, "Latest results"), repo, club)
	storylines_card(3)
	CareerFollowingPage.home_card(self, 4)
	var news := UIFactory.card(self, "Latest news")
	story_table(news, repo.news(5, WorldSimulation.NOTABLE), "No notable news yet. Press Continue (top right).")
	news.add_child(link("All news", &"news", {}))


## The player who wants a word, and what can be said.
func _talk_card(repo: CareerRepository, staff_id: String) -> void:
	var talk := PlayerTalks.waiting(repo, staff_id)
	if talk.is_empty():
		return
	var card := UIFactory.card(self, "%s wants to talk" % talk["nickname"])
	card.add_child(player_link(str(talk["player_id"]), "About %s" % PlayerTalks.WORDS[str(talk["topic"])][1]))
	card.add_child(UIFactory.label("\"%s\"" % talk["words"], &"", true))
	var status := UIFactory.label("Until %s. No answer is an answer too. What works depends on who they are, on what is between you, and on how often they have asked." % \
		GameDate.format(int(talk["expires_day"])), &"MutedLabel", true)
	var row := UIFactory.hbox(8)
	var names: Dictionary[String, String] = talk["options"]
	for answer: String in names:
		var button := UIFactory.button(names[answer])
		button.pressed.connect(func() -> void: decide(self, status, &"talk", [int(talk["id"]), answer]))
		row.add_child(button)
	card.add_child(row)
	card.add_child(status)


func _next_match(repo: CareerRepository, club: String) -> void:
	var today := repo.current_day()
	var card := UIFactory.card(self, "Next match", true)
	var next := repo.manager.next_series(club, today)
	if next.is_empty():
		card.add_child(UIFactory.label("Nothing is scheduled at the moment.", &"MutedLabel", true))
		return
	var home := str(next["home_id"]) == club
	var opponent := str(next["away_id"] if home else next["home_id"])
	var matchup := UIFactory.hbox(16)
	card.add_child(matchup)
	matchup.add_child(UIFactory.label(str(next["home_name" if home else "away_name"]), &"MatchName"))
	matchup.add_child(UIFactory.label("VS", &"AccentLabel"))
	var rival := team_link(opponent, str(next["away_name" if home else "home_name"]))
	rival.add_theme_font_size_override(&"font_size", 26)
	matchup.add_child(rival)
	card.add_child(UIFactory.label("%s · best of %d · %s" % [next["competition_name"], int(next["best_of"]),
		"today at %s" % GameDate.clock(int(next["kick_off"])) if int(next["scheduled_day"]) == today else GameDate.format_at(int(next["scheduled_day"]), int(next["kick_off"]))], &"MutedLabel", true))
	UIFactory.key_value_grid(card, opponent_rows(opponent))
	var buttons := UIFactory.hbox(8)
	card.add_child(buttons)
	if int(next["scheduled_day"]) == today:
		var play := UIFactory.button("Go to the match", &"PrimaryAction")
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
	var own := not repo.manager.owner_of(club).is_empty()
	var plan := repo.board.plan(club)
	var position := repo.circuit.position_of(club)
	var rows: Array[PackedStringArray] = [
		PackedStringArray(["World ranking", WorldSeasons.ordinal(position) if position > 0 else "Unranked"]),
		PackedStringArray(["Form", CareerNewsPage.form_label(repo.organisation_form(club))]),
		PackedStringArray(["The dressing room", PlayerTalks.room_word(PlayerTalks.dressing_room(repo, club, career().human_manager_id, repo.current_day()))])]
	if not plan.is_empty():
		rows.append(PackedStringArray(["Your aim" if own else "The owner expects", "%s in the world or better" % WorldSeasons.ordinal(int(plan["target"]))]))
	if not approach.is_empty():
		rows.append(PackedStringArray(["Your position", JobSecurity.position(repo, club, float(approach["trust"]))]))
		if int(approach["warned_day"]) > 0:
			rows.append(PackedStringArray(["The owner's deadline", GameDate.format(JobSecurity.warning_ends(int(approach["warned_day"]), int(owner_row.get("patience", 10))))]))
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
