class_name CareerReviewPage
extends CareerPage
## A year looked back on ([YearReview]): your own next to the year before, the stories about you, and what the world will remember.


## Goals on offer (tests use them).
var goal_buttons: Dictionary[String, Button] = {}


func get_page_title() -> String:
	return "Year in Review"


func build_page() -> void:
	if add_no_career_notice():
		return
	var session := career()
	var repo := session.repo
	var now := GameDate.year_of(repo.current_day())
	# The first weeks of a year belong to the one before.
	var newest := now - 1 if now > 1 and GameDate.day_of_year(repo.current_day()) < 31 else now
	var year := clampi(int(args.get("year", newest)), 1, now)
	if now > 1:
		var row := HFlowContainer.new()
		add_child(row)
		for other: int in range(now, 0, -1):
			var button := UIFactory.button("Year %d" % other, &"AccentButton" if other == year else &"")
			button.pressed.connect(func() -> void: go(&"review", {"year": other}))
			row.add_child(button)
	if year == now:
		add_child(UIFactory.label("This year is still going on.", &"MutedLabel", true))
	_goals(repo, year, year == now)
	if not session.human_player_id.is_empty() and not session.is_manager():
		_player(repo, session.human_player_id, year)
	if not session.club_id().is_empty():
		_club(repo, session.club_id(), year)
	var stories := repo.awards.year_stories(session.human_id(), YearReview.first_day(year), YearReview.STORIES)
	var about := UIFactory.card(self, "What was written about you")
	story_table(about, stories, "Nothing with your name in it.")
	_world(repo, year)


## Your own goals for the year ([YearGoals]).
func _goals(repo: CareerRepository, year: int, current: bool) -> void:
	var human := career().human_id()
	var manager := career().is_manager()
	var chosen := repo.social.goals(human, year)
	if human.is_empty() or (chosen.is_empty() and not current):
		return
	var card := UIFactory.card(self, "Your goals for Year %d" % year)
	var status := UIFactory.label("", &"MutedLabel", true)
	for goal: Dictionary in chosen:
		var row := UIFactory.hbox(16)
		card.add_child(row)
		var text := UIFactory.label(str(goal["text"]))
		text.custom_minimum_size.x = 420
		row.add_child(text)
		var reached := int(goal["reached_day"])
		if reached >= 0:
			row.add_child(UIFactory.label("★ Reached on %s" % GameDate.format(reached), &"AccentLabel"))
			continue
		if not current:
			row.add_child(UIFactory.label("Not reached", &"MutedLabel"))
			continue
		var bar := ProgressBar.new()
		bar.max_value = 100
		bar.value = roundi(100.0 * YearGoals.share(goal, YearGoals.value(repo, human, manager, goal)))
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(260, 9)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		var drop := UIFactory.button("Drop")
		drop.pressed.connect(func() -> void: decide(self, status, &"drop_goal", [str(goal["id"])]))
		row.add_child(drop)
	if current and chosen.size() < YearGoals.MOST:
		card.add_child(UIFactory.label("What do you want from this year? Choose up to %d. Nobody judges you by them but yourself." % YearGoals.MOST, &"MutedLabel", true))
		var offers := HFlowContainer.new()
		card.add_child(offers)
		for offer: Dictionary in YearGoals.offers(repo, human, manager):
			var button := UIFactory.button(str(offer["text"]))
			button.pressed.connect(func() -> void: decide(self, status, &"goal", [str(offer["id"])]))
			offers.add_child(button)
			goal_buttons[str(offer["id"])] = button
	card.add_child(status)


func _player(repo: CareerRepository, player_id: String, year: int) -> void:
	var all := OwnStatistics.matches(repo, player_id)
	var own := YearReview.player_year(repo, player_id, year, all)
	var before := YearReview.player_year(repo, player_id, year - 1, all) if year > 1 else {}
	var card := UIFactory.card(self, "Your year", true)
	var row := UIFactory.hbox(18)
	card.add_child(row)
	UIFactory.stat_tile(row, "Maps", _next_to(str(own["maps"]), before, "maps", "%d"))
	UIFactory.stat_tile(row, "Won", "%d%%" % roundi(100.0 * int(own["wins"]) / int(own["maps"])) if int(own["maps"]) > 0 else "—")
	UIFactory.stat_tile(row, "Rating", _next_to("%.2f" % float(own["rating"]) if int(own["maps"]) > 0 else "—", before, "rating", "%.2f"))
	UIFactory.stat_tile(row, "Kills – deaths", "%d – %d" % [own["kills"], own["deaths"]])
	UIFactory.stat_tile(row, "Earned", CareerCatalog.format_money(int(own["earned"])))
	UIFactory.stat_tile(row, "Titles", str((own["titles"] as Array).size()))
	var best := own["best"] as Dictionary
	if not best.is_empty():
		var counts := best["counts"] as Dictionary
		card.add_child(UIFactory.label("Your best map: %s against %s on %s, %d–%d and a %.2f rating." % [map_name(str(best["map_id"])), best["opponent"],
			GameDate.format(int(best["day"])), int(counts["kills"]), int(counts["deaths"]), float(best["rating"])], &"", true))
	for title: String in own["titles"]:
		card.add_child(UIFactory.label("★ %s" % title, &"AccentLabel", true))


## "61 (48)": this year's number, and last year's when there was one.
static func _next_to(text: String, before: Dictionary, key: String, format: String) -> String:
	return text if before.is_empty() or int(before["maps"]) == 0 else "%s  (%s)" % [text, format % before[key]]


func _club(repo: CareerRepository, club: String, year: int) -> void:
	var own := YearReview.club_year(repo, club, year)
	var card := UIFactory.card(self, "%s in Year %d" % [repo.get_organisation(club).name, year], true)
	UIFactory.key_value_grid(card, [
		PackedStringArray(["Series won and lost", "%d – %d" % [own["won"], own["lost"]]]),
		PackedStringArray(["World ranking", "%s, from %s" % [_place(int(own["position"])), _place(int(own["before"]))] if int(own["before"]) > 0 else _place(int(own["position"]))])] as Array[PackedStringArray])
	for title: String in own["titles"]:
		card.add_child(UIFactory.label("★ %s" % title, &"AccentLabel", true))


static func _place(position: int) -> String:
	return WorldSeasons.ordinal(position) if position > 0 else "unranked"


func _world(repo: CareerRepository, year: int) -> void:
	var titles := UIFactory.card(self, "Who won what in Year %d" % year)
	var rows: Array[Array] = []
	for cup: Dictionary in repo.nations.cups():
		if int(cup["year"]) == year:
			rows.append([GameDate.format(int(cup["day"])), cell_link(NationsCup.NAME, &"nations", {"tab": "cup", "year": year}), CareerNationsPage.cell_nation(str(cup["winner_id"]))])
	for record: Dictionary in repo.awards.champions(year):
		rows.append([GameDate.format(int(record["completed_day"])), cell_link(str(record["competition_name"]), &"competitions", {"competition_id": str(record["competition_id"]), "year": year}),
			cell_team(str(record["organisation_id"]), str(record["name"]))])
	if rows.is_empty():
		titles.add_child(UIFactory.label("Nothing has been decided yet.", &"MutedLabel", true))
	else:
		link_table(titles, PackedStringArray(["Decided", "Competition", "Winner"]), rows)
	titles.add_child(link("Prizes and best players", &"hall", {"tab": "awards", "year": year}))
	var row := add_row()
	var climbers := YearReview.climbers(repo, year)
	if not climbers.is_empty():
		var up: Array[Array] = []
		for one: Dictionary in climbers:
			up.append([cell_team(str(one["organisation_id"]), repo.get_organisation(str(one["organisation_id"])).name), "%s → %s" % [_place(int(one["from"])), _place(int(one["to"]))]])
		link_table(UIFactory.card(row, "Climbed most"), PackedStringArray(["Club", "World ranking"]), up)
	var fees: Array[Array] = []
	for fee: Dictionary in repo.awards.highest_fees(YearReview.FEES, YearReview.first_day(year), YearReview.first_day(year + 1) - 1):
		fees.append([str(fee["note"]), cell_team(str(fee["organisation_id"]), str(fee["name"])), CareerCatalog.format_money(int(fee["amount"]))])
	if not fees.is_empty():
		link_table(UIFactory.card(row, "Highest fees"), PackedStringArray(["", "Paid by", ""]), fees)
