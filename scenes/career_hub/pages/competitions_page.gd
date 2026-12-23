class_name CareerCompetitionsPage
extends CareerPage
## Leagues and cups: standings, brackets, top performers, records and the calendar of series.
## Opens on {competition_id, year} when linked from a team or player; every team, player and
## series links onwards.

var _definitions: Array[CareerRecords.CompetitionRecord] = []
var _choice: OptionButton
var _year_choice: OptionButton
var _detail: VBoxContainer


func get_page_title() -> String:
	return "Competitions"


func build_page() -> void:
	if add_no_career_notice():
		return
	_definitions = career().repo.competitions()
	if _definitions.is_empty():
		add_child(UIFactory.label("This world database has no competitions.", &"MutedLabel"))
		return

	var selectors := add_row(12)
	_choice = OptionButton.new()
	_choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selectors.add_child(_choice)
	var initial_index := 0
	var wanted := str(args.get("competition_id", ""))
	for idx: int in _definitions.size():
		_choice.add_item(_definitions[idx].name)
	if wanted.is_empty():
		initial_index = _of_interest(career().repo)
	for idx: int in _definitions.size():
		if _definitions[idx].id == wanted:
			initial_index = idx
	_year_choice = OptionButton.new()
	selectors.add_child(_year_choice)
	_detail = UIFactory.vbox(18)
	add_child(_detail)
	_choice.item_selected.connect(_select_competition)
	_year_choice.item_selected.connect(func(_idx: int) -> void: _show_season())
	_choice.select(initial_index)
	_select_competition(initial_index)


## The competition to open with: one under way that the human's organisation plays in, else the
## highest league under way, else the first.
func _of_interest(repo: CareerRepository) -> int:
	var contract := repo.active_contract(career().human_player_id)
	var year := GameDate.year_of(repo.current_day())
	var league := 0
	for idx: int in range(_definitions.size() - 1, -1, -1):
		var id := _definitions[idx].id
		if repo.league_season(id, year).is_empty() or not repo.league_record(id, year).is_empty():
			continue
		if contract != null and repo.is_league_entrant(id, year, contract.organisation_id):
			return idx
		if _definitions[idx].kind == "league":
			league = idx
	return league


func _select_competition(index: int) -> void:
	var repo := career().repo
	var competition := _definitions[index]
	var current_year := GameDate.year_of(repo.current_day())
	var published_years := repo.league_years(competition.id)
	_year_choice.clear()
	_year_choice.add_item("Year %d" % current_year, current_year)
	for year: int in published_years:
		if year != current_year:
			_year_choice.add_item("Year %d" % year, year)
	_year_choice.select(0)
	if args.has("year") and competition.id == str(args.get("competition_id", "")):
		for item: int in _year_choice.item_count:
			if _year_choice.get_item_id(item) == int(args["year"]):
				_year_choice.select(item)
	_year_choice.visible = true
	_show_season()


func _show_season() -> void:
	for child: Node in _detail.get_children():
		_detail.remove_child(child)
		child.queue_free()
	var repo := career().repo
	var competition := _definitions[_choice.selected]
	var year := _year_choice.get_selected_id()
	var season := repo.circuit.season(competition.id, year)
	_show_about(repo, competition, year, season)
	if season.is_empty():
		return
	var state := CareerCompetitions.season_state(repo, season)
	var fixtures := repo.league_fixtures(competition.id, year)
	var record := repo.league_record(competition.id, year)
	if not record.is_empty():
		_show_final_table(record)
	var teams := repo.league_entrants(competition.id, year).size()
	if not (state["bracket"] as Dictionary).is_empty():
		_show_knockout(competition, state, fixtures, teams)
	var tables: Array = state["tables"]
	for index: int in tables.size():
		_show_table(tables[index], "Standings" if tables.size() == 1 else "Group %s" % "ABCDEFGH"[index],
			CompetitionStages.knockout_size(competition.kind, competition.format, teams) if tables.size() == 1 else CompetitionStages.GROUP_ADVANCE)
	_add_performers(repo, competition.id, year)
	_add_history(repo, competition.id)
	if not tables.is_empty():
		_add_fixture_rounds(competition, fixtures, repo.current_day(), teams)


## What the competition is, who plays in it and where it leads.
func _show_about(repo: CareerRepository, competition: CareerRecords.CompetitionRecord, year: int, season: Dictionary) -> void:
	var card := UIFactory.card(_detail, competition.name)
	var start_day := CareerCompetitions.start_of(competition, year)
	var info: Array[PackedStringArray] = [
		PackedStringArray(["Format", _format_text(competition)]),
		PackedStringArray(["Open to", "The world" if competition.is_international() else CareerCatalog.region_name(competition.region_id)]),
		PackedStringArray(["Level", CareerCatalog.tier_name(competition.tier)]),
		PackedStringArray(["Teams", str(repo.league_entrants(competition.id, year).size()) if not season.is_empty() else "Up to %d" % competition.team_count]),
		PackedStringArray(["Prize pool", CareerCatalog.format_money(WorldSeasons.pool_of(competition.tier, competition.prize_pool))]),
		PackedStringArray(["Starts", GameDate.format(start_day)]),
	]
	var host := repo.world.host_venue(competition.id)
	if not host.is_empty():
		info.append(PackedStringArray(["Playoffs at" if competition.kind == "league" else "Played at",
			"%s, %s (%d seats)" % [host["name"], host["city_name"], int(host["capacity"])]]))
	UIFactory.key_value_grid(card, info)
	for place: Dictionary in repo.circuit.places_into(competition.id):
		card.add_child(link("%d place%s from the %s" % [int(place["places"]), "" if int(place["places"]) == 1 else "s", place["name"]],
			&"competitions", {"competition_id": str(place["from_id"])}))
	for place: Dictionary in repo.circuit.places_from(competition.id):
		card.add_child(link("Best %d go to the %s" % [int(place["places"]), place["name"]] if int(place["places"]) > 1 else "The best team goes to the %s" % place["name"],
			&"competitions", {"competition_id": str(place["to_id"])}))
	if not season.is_empty():
		return
	var league := competition.kind == "league"
	var notice := "The %s is published on %s." % ["fixture list" if league else "draw",
		GameDate.format(start_day - (CareerCompetitions.LEAGUE_NOTICE if league else CareerCompetitions.CUP_NOTICE))]
	if repo.current_day() > start_day:
		notice = "Not enough teams could enter this season."
	else:
		var waiting := CareerCompetitions.waiting_for(repo, competition, year)
		if not waiting.is_empty():
			notice += " Places are still being decided in the %s." % ", ".join(waiting)
	card.add_child(UIFactory.label(notice, &"MutedLabel", true))


static func _format_text(competition: CareerRecords.CompetitionRecord) -> String:
	if competition.kind == "league":
		return "League, then playoffs between the best" if competition.format == CompetitionStages.PLAYOFFS else "League"
	return "Groups of four, then a knockout" if competition.format == CompetitionStages.GROUPS else "Knockout"


func _show_final_table(record: Array[Dictionary]) -> void:
	var card := UIFactory.card(_detail, "Final placings · completed %s" % GameDate.format(int(record[0]["completed_day"])))
	var rows: Array[Array] = []
	for entry: Dictionary in record:
		rows.append([WorldSeasons.ordinal(int(entry["position"])), cell_team(str(entry["organisation_id"]), str(entry["name"])),
			str(entry["won"]), str(entry["lost"]), "%+d" % int(entry["map_diff"]), CareerCatalog.format_money(int(entry["prize"]))])
	link_table(card, PackedStringArray(["Pos", "Organisation", "Wins", "Losses", "Map diff", "Prize"]), rows)


func _show_table(table: Array, title: String, go_on: int) -> void:
	var card := UIFactory.card(_detail, title)
	if go_on > 0:
		card.add_child(UIFactory.label("The best %d go on to the knockout." % go_on, &"MutedLabel", true))
	var rows: Array[Array] = []
	for index: int in table.size():
		var entry: Dictionary = table[index]
		rows.append([str(index + 1), cell_team(str(entry["organisation_id"]), str(entry["name"])), str(entry["won"]), str(entry["lost"]),
			"%+d" % int(entry["map_diff"])])
	link_table(card, PackedStringArray(["Pos", "Organisation", "Wins", "Losses", "Map diff"]), rows)


## The bracket round by round.
func _show_knockout(competition: CareerRecords.CompetitionRecord, state: Dictionary, fixtures: Array[Dictionary], teams: int) -> void:
	var card := UIFactory.card(_detail, "Bracket" if competition.kind == "cup" else "Playoffs")
	var opening := int(state["opening"])
	if opening == 0:
		card.add_child(UIFactory.label("Seeded by the world ranking; the best seeds go straight to the next round when the field is short.", &"MutedLabel", true))
	var field: Array[String] = state["field"]
	for round_number: int in range(opening + 1, opening + CareerCups.round_count(field.size()) + 1):
		var rows: Array[Array] = []
		for fixture: Dictionary in fixtures:
			if int(fixture["round_number"]) != round_number:
				continue
			var score := "Awaiting result · %s" % GameDate.format(int(fixture["scheduled_day"])) if fixture["home_maps"] == null else (
				"%d – %d" % [int(fixture["home_maps"]), int(fixture["away_maps"])])
			rows.append([cell_team(str(fixture["home_id"]), str(fixture["home_name"])), cell_team(str(fixture["away_id"]), str(fixture["away_name"])),
				cell_link(score, &"series", {"series_id": int(fixture["id"])})])
		card.add_child(UIFactory.label(CompetitionStages.round_name(competition.kind, competition.format, teams, round_number).to_upper(), &"SectionLabel"))
		if rows.is_empty():
			card.add_child(UIFactory.label("Drawn when the previous round is decided.", &"MutedLabel", true))
		else:
			link_table(card, PackedStringArray(["Home", "Away", "Series score"]), rows)


## The season's best players in simulated series (average rating, at least four maps).
func _add_performers(repo: CareerRepository, competition_id: String, year: int) -> void:
	var best := repo.top_performers(competition_id, year, 4)
	if best.is_empty():
		return
	var card := UIFactory.card(_detail, "Top performers · simulated series")
	var rows: Array[Array] = []
	for entry: Dictionary in best:
		rows.append([cell_player(str(entry["player_id"]), str(entry["nickname"])), str(entry["org"]) if entry["org"] != null else "",
			str(int(entry["maps"])), "%d – %d" % [int(entry["kills"]), int(entry["deaths"])], "%.2f" % float(entry["rating"])])
	link_table(card, PackedStringArray(["Player", "Team", "Maps", "K – D", "Rating"]), rows)


## Past podiums of a competition (season records).
func _add_history(repo: CareerRepository, competition_id: String) -> void:
	var podiums := repo.league_podiums(competition_id)
	if podiums.is_empty():
		return
	var card := UIFactory.card(_detail, "Season records")
	var by_year: Dictionary[int, PackedStringArray] = {}
	var years: Array[int] = []
	for entry: Dictionary in podiums:
		var year := int(entry["season_year"])
		if not by_year.has(year):
			by_year[year] = PackedStringArray([GameDate.format_year(GameDate.make(year, 1, 1)), "", "", ""])
			years.append(year)
		by_year[year][int(entry["position"])] = str(entry["name"])
	var rows: Array[PackedStringArray] = []
	for year: int in years:
		rows.append(by_year[year])
	UIFactory.table(card, PackedStringArray(["Season", "Champion", "Runner-up", "Third"]), rows)


func _add_fixture_rounds(competition: CareerRecords.CompetitionRecord, fixtures: Array[Dictionary], today: int, teams: int) -> void:
	if fixtures.is_empty():
		return
	var card := UIFactory.card(_detail, "League calendar" if competition.kind == "league" else "Calendar")
	var selector := OptionButton.new()
	card.add_child(selector)
	var by_round: Dictionary[int, Array] = {}
	var default_index := -1
	for fixture: Dictionary in fixtures:
		var round_number := int(fixture["round_number"])
		if not by_round.has(round_number):
			by_round[round_number] = []
			var day := int(fixture["scheduled_day"])
			selector.add_item("%s  ·  %s" % [CompetitionStages.round_name(competition.kind, competition.format, teams, round_number),
				GameDate.format(day)], round_number)
			if default_index == -1 and day >= today:
				default_index = selector.item_count - 1
		by_round[round_number].append(fixture)
	var round_detail := UIFactory.vbox(0)
	card.add_child(round_detail)
	var show_round := func(index: int) -> void:
		for child: Node in round_detail.get_children():
			round_detail.remove_child(child)
			child.queue_free()
		var rows: Array[Array] = []
		for fixture: Dictionary in by_round[selector.get_item_id(index)]:
			var score := "Awaiting result" if fixture["home_maps"] == null else (
				"%d – %d" % [int(fixture["home_maps"]), int(fixture["away_maps"])])
			rows.append([cell_team(str(fixture["home_id"]), str(fixture["home_name"])),
				cell_team(str(fixture["away_id"]), str(fixture["away_name"])),
				cell_link(score, &"series", {"series_id": int(fixture["id"])})])
		link_table(round_detail, PackedStringArray(["Home", "Away", "Series score"]), rows)
	selector.item_selected.connect(show_round)
	selector.select(default_index if default_index >= 0 else selector.item_count - 1)
	show_round.call(selector.selected)
