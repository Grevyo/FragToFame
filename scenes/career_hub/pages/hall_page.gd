class_name CareerHallPage
extends CareerPage
## The Hall of Fame: the prizes of each year, who leads the race for this year's, and the best there have ever been
## in this world ([SeasonAwards], [AwardStore]).

const TABS: Array[Array] = [["awards", "Prizes"], ["legends", "Legends"], ["week", "Team of the week"], ["records", "All-time records"]]
const SHOWN: int = 10
const EVENTS_SHOWN: int = 40
## A career has to be this long to count among the best by rating.
const CAREER_MAPS: int = 50


func get_page_title() -> String:
	return "Hall of Fame"


func build_page() -> void:
	if add_no_career_notice():
		return
	var repo := career().repo
	var tab := str(args.get("tab", "awards"))
	add_tabs(TABS, tab)
	if tab == "records":
		_records(repo)
	elif tab == "week":
		_week(repo)
	elif tab == "legends":
		_legends(repo)
	else:
		_awards(repo)


func _awards(repo: CareerRepository) -> void:
	var now := GameDate.year_of(repo.current_day())
	var years := repo.awards.years()
	if not years.has(now):
		years.push_front(now)
	# In the first weeks nobody has done much yet: last year's prizes are the news.
	var newest := now - 1 if years.has(now - 1) and SeasonAwards.lines(repo, now).is_empty() else now
	var year := int(args.get("year", newest))
	if years.size() > 1:
		var row := add_row(6)
		for other: int in years:
			var button := UIFactory.button("Year %d" % other, &"AccentButton" if other == year else &"")
			button.pressed.connect(func() -> void: go(&"hall", {"tab": "awards", "year": other}))
			row.add_child(button)
	var given := repo.awards.of_year(year)
	var prizes: Array[Array] = []
	var five: Array[Array] = []
	var events: Array[Array] = []
	for award: Dictionary in given:
		var kind := str(award["kind"])
		if kind == SeasonAwards.EVENT:
			events.push_front([cell_link(str(award["competition_name"]), &"competitions", {"competition_id": str(award["detail"]), "year": year}),
				_who(award), _club(award), "%.2f" % float(award["value"]), str(int(award["maps"]))])
		elif kind == SeasonAwards.TEAM:
			five.append([CareerCatalog.role_name(StringName(str(award["detail"]))), _who(award), _club(award), "%.2f" % float(award["value"]), str(int(award["maps"]))])
		else:
			prizes.append([SeasonAwards.title(kind, str(award["detail"])), _who(award), _club(award), _why(award)])
	if prizes.is_empty():
		_race(repo, year)
	else:
		link_table(UIFactory.card(self, "The prizes of Year %d" % year, true), PackedStringArray(["Prize", "Winner", "Club", ""]), prizes)
		if not five.is_empty():
			link_table(UIFactory.card(self, "Team of the year"), PackedStringArray(["Role", "Player", "Club", "Rating", "Maps"]), five)
	var card := UIFactory.card(self, "Most valuable players of Year %d" % year)
	if events.is_empty():
		card.add_child(UIFactory.label("No event has been decided yet.", &"MutedLabel", true))
	else:
		link_table(card, PackedStringArray(["Event", "Player", "Club", "Rating", "Maps"]), events.slice(0, EVENTS_SHOWN))


## Who has been taken in, and whose career would be good enough so far.
func _legends(repo: CareerRepository) -> void:
	var card := UIFactory.card(self, "Legends", true)
	card.add_child(UIFactory.label("On the last evening of a year, retired players whose careers are among the %d best there have been are taken in, if they played at least %d maps for clubs. Titles count most, then prizes and the Nations Cup." % [Legends.BEST_EVER, Legends.LEAST_MAPS],
		&"MutedLabel", true))
	var rows: Array[Array] = []
	for legend: Dictionary in repo.awards.legends():
		rows.append([cell_player(str(legend["player_id"]), str(legend["nickname"])), "%s %s" % [legend["first_name"], legend["last_name"]], CareerCatalog.nation_name(str(legend["nation_id"])),
			"Year %d" % int(legend["year"]), str(legend["text"])])
	if rows.is_empty():
		card.add_child(UIFactory.label("Nobody has been taken in yet.", &"", true))
	else:
		link_table(card, PackedStringArray(["Player", "Name", "Nation", "Since", "Career"]), rows)
	var best := repo.awards.best_careers(Legends.BEST_EVER)
	var on_the_way: Array[Array] = []
	for index: int in best.size():
		var line := best[index]
		if str(line["status"]) == "active" and Legends.belongs(line, index + 1) and on_the_way.size() < Legends.WAITING_SHOWN:
			on_the_way.append([WorldSeasons.ordinal(index + 1), cell_player(str(line["player_id"]), str(line["nickname"])), Legends.words(line)])
	if not on_the_way.is_empty():
		link_table(UIFactory.card(self, "Would be, if they stopped today"), PackedStringArray(["Of all careers", "Player", "So far"]), on_the_way)


## The best of the last week that is over.
func _week(repo: CareerRepository) -> void:
	var monday := WeekBest.latest(repo)
	var card := UIFactory.card(self, "Team of the week", true)
	if monday < 0:
		card.add_child(UIFactory.label("Hardly anybody has played lately.", &"MutedLabel", true))
		return
	card.add_child(UIFactory.label("From %s to %s. %d maps for a club are needed; ratings count more against better opposition." % [GameDate.format(monday), GameDate.format(monday + WeekBest.DAYS - 1),
		WeekBest.LEAST_MAPS], &"MutedLabel", true))
	var all := WeekBest.lines(repo, monday)
	link_table(card, PackedStringArray(["Role", "Player", "Club", "Rating", "Maps"]), _week_rows(SeasonAwards.best_five(all)))
	link_table(UIFactory.card(self, "Best of the week"), PackedStringArray(["Role", "Player", "Club", "Rating", "Maps"]), _week_rows(all.slice(0, SHOWN * 2)))


func _week_rows(lines: Array[Dictionary]) -> Array[Array]:
	var rows: Array[Array] = []
	for line: Dictionary in lines:
		rows.append([CareerCatalog.role_name(StringName(str(line["role"]))), cell_player(str(line["player_id"]), str(line["nickname"])),
			cell_team(str(line["organisation_id"]), str(line["org_name"])) if line["organisation_id"] != null else "—", "%.2f" % float(line["rating"]), str(int(line["maps"]))])
	return rows


## Before the last evening of the year: who would win today.
func _race(repo: CareerRepository, year: int) -> void:
	var card := UIFactory.card(self, "The race for player of the year", true)
	card.add_child(UIFactory.label("Given on 31 December for ratings in matches for a club, the level they were played at, and titles won. %d maps are needed to count." % SeasonAwards.YEAR_MAPS,
		&"MutedLabel", true))
	var rows: Array[Array] = []
	var lines := SeasonAwards.lines(repo, year)
	var me := career().human_player_id
	for index: int in lines.size():
		var line := lines[index]
		if index >= SHOWN and str(line["player_id"]) != me:
			continue
		rows.append([WorldSeasons.ordinal(index + 1), cell_player(str(line["player_id"]), str(line["nickname"])),
			"—" if line["organisation_id"] == null else cell_team(str(line["organisation_id"]), str(line["org_name"])), "%.2f" % float(line["rating"]), str(int(line["maps"]))])
	if rows.is_empty():
		card.add_child(UIFactory.label("Nobody has played enough yet.", &"MutedLabel", true))
	else:
		link_table(card, PackedStringArray(["", "Player", "Club", "Rating", "Maps"]), rows)


func _who(award: Dictionary) -> Variant:
	if str(award["kind"]) == SeasonAwards.CLUB:
		return _club(award)
	if award["player_id"] != null:
		return cell_player(str(award["player_id"]), str(award["nickname"]))
	return str(award["staff_name"]) if award["staff_name"] != null else "—"


func _club(award: Dictionary) -> Variant:
	return "—" if award["organisation_id"] == null else cell_team(str(award["organisation_id"]), str(award["org_name"]))


static func _why(award: Dictionary) -> String:
	match str(award["kind"]):
		SeasonAwards.CLUB:
			return "First in the world ranking"
		SeasonAwards.MANAGER:
			return "The biggest climb in the world ranking"
	return "%.2f rating over %d maps" % [float(award["value"]), int(award["maps"])]


func _records(repo: CareerRepository) -> void:
	add_child(UIFactory.label("Everything since this world began, in matches for a club.", &"MutedLabel", true))
	var top := add_row()
	_list(top, "Most titles · players", ["Player", "Titles"], repo.awards.most_titles(SHOWN).map(func(row: Dictionary) -> Array:
		return [cell_player(str(row["player_id"]), str(row["nickname"])), str(int(row["amount"]))]))
	_list(top, "Most titles · clubs", ["Club", "Titles"], repo.awards.most_club_titles(SHOWN).map(func(row: Dictionary) -> Array:
		return [cell_team(str(row["organisation_id"]), str(row["name"])), str(int(row["amount"]))]))
	var middle := add_row()
	_list(middle, "Best rating · %d maps or more" % CAREER_MAPS, ["Player", "Rating", "Maps"], repo.awards.best_ratings(CAREER_MAPS, SHOWN).map(func(row: Dictionary) -> Array:
		return [cell_player(str(row["player_id"]), str(row["nickname"])), "%.2f" % float(row["rating"]), str(int(row["maps"]))]))
	_list(middle, "Most kills", ["Player", "Kills", "Maps"], repo.awards.most_kills(SHOWN).map(func(row: Dictionary) -> Array:
		return [cell_player(str(row["player_id"]), str(row["nickname"])), str(int(row["amount"])), str(int(row["maps"]))]))
	_list(self, "Most kills on one map", ["Player", "Club", "K – D", "Rating", "Date"], repo.awards.best_maps(SHOWN).map(func(row: Dictionary) -> Array:
		return [cell_player(str(row["player_id"]), str(row["nickname"])), str(row["org_name"]) if row["org_name"] != null else "—",
			"%d – %d" % [int(row["kills"]), int(row["deaths"])], "%.2f" % float(row["rating"]), GameDate.format(int(row["day"]))]))
	_list(self, "Highest fees paid", ["What", "By", "Fee", "Date"], repo.awards.highest_fees(SHOWN).map(func(row: Dictionary) -> Array:
		return [str(row["note"]), cell_team(str(row["organisation_id"]), str(row["name"])), CareerCatalog.format_money(int(row["amount"])), GameDate.format(int(row["day"]))]))


func _list(parent: Control, title: String, headers: Array, rows: Array) -> void:
	var card := UIFactory.card(parent, title)
	if rows.is_empty():
		card.add_child(UIFactory.label("Nothing yet.", &"MutedLabel", true))
		return
	var typed: Array[Array] = []
	typed.assign(rows)
	link_table(card, PackedStringArray(headers), typed)
