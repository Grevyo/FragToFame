class_name DbCompetitionsPage
extends RecordsPage
## Leagues and cups, how they are played and which lead into which.

const MAX_POOL: int = 100000000
const LENGTHS: Array[Array] = [[1, "Best of 1"], [3, "Best of 3"], [5, "Best of 5"]]

var _length: Label


func _what() -> String:
	return "a competition"


func _build_form() -> void:
	form.line("name", "Name")
	form.line("short_name", "Short name")
	form.option("play", "Played as", [["league/standard", "League"], ["league/playoffs", "League with playoffs"], ["cup/standard", "Knockout cup"],
		["cup/groups", "Cup with groups first"], ["cup/double_groups", "Cup with double elimination groups first"],
		["cup/swiss", "Cup with a Swiss stage first"], ["cup/double", "Double elimination cup"],
		["cup/ladder", "Ladder for every organisation"]] as Array[Array])
	form.option("region_id", "Open to", region_choices(true))
	form.option("tier", "Tier", tier_choices())
	form.number("team_count", "Teams", Vector2i(4, 64))
	var months: Array[Array] = []
	for month: int in 12:
		months.append([month + 1, GameDate.MONTH_NAMES[month]])
	form.option("start_month", "Starts in", months)
	form.number("start_day", "Starts on day", Vector2i(1, 28))
	form.number("round_days", "Days between rounds", WorldDbDraft.ROUND_DAYS)
	form.option("opening_length", "Before the knockout", LENGTHS)
	form.option("series_length", "Knockout series", LENGTHS)
	form.option("final_length", "Final", LENGTHS)
	form.number("half_rounds", "Rounds in a half", WorldDbDraft.HALF_ROUNDS)
	form.number("overtime_rounds", "Rounds in a half of overtime", WorldDbDraft.OVERTIME_ROUNDS)
	form.toggle("at_venue", "Venue", "The cup, or the league's playoffs, are played at a venue")
	form.option("venue_id", "Played at", _venues())
	form.number("prize_pool", "Prize pool (0: usual for the tier)", Vector2i(0, MAX_POOL), 1000)
	_length = UIFactory.label("", &"MutedLabel")
	form.add_child(UIFactory.label("Length", &"MutedLabel"))
	form.add_child(_length)
	form.edited.connect(_show_length)


func _venues() -> Array[Array]:
	var cities: Dictionary[String, String] = {}
	for city: Dictionary in draft.world.foundation_rows("city"):
		cities[str(city["id"])] = str(city["name"])
	var found: Array[Array] = []
	for venue: Dictionary in draft.world.foundation_rows("venue"):
		found.append([str(venue["id"]), "%s, %s  ·  %d seats" % [venue["name"], cities.get(str(venue["city_id"]), ""), venue["capacity"]]])
	found.sort_custom(func(a: Array, b: Array) -> bool: return str(a[1]) < str(b[1]))
	return found


func _rows() -> Array[Dictionary]:
	var rows := draft.world.competition_rows()
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return [int(a["start_month"]), int(a["start_day"]), str(a["name"])] < [int(b["start_month"]), int(b["start_day"]), str(b["name"])])
	var found: Array[Dictionary] = []
	for row: Dictionary in rows:
		found.append({"id": row["id"], "text": "%d %s  ·  %s" % [row["start_day"], GameDate.MONTH_NAMES[int(row["start_month"]) - 1], row["name"]]})
	return found


func _record(id: String) -> Dictionary:
	var row := draft.competition(id)
	if not row.is_empty():
		row["play"] = "%s/%s" % [row["kind"], row["format"]]
		row["region_id"] = "" if row["region_id"] == null else str(row["region_id"])
	return row


func _add_new() -> Dictionary:
	return draft.add_competition({"name": _free_name("New cup", draft.world.competition_rows()), "short_name": "NEW", "kind": "cup",
		"format": CompetitionStages.STANDARD, "region_id": "", "tier": 4, "team_count": 8, "start_month": 3, "start_day": 1, "round_days": 5,
		"at_venue": false, "venue_id": "", "prize_pool": 0})


func _change(id: String, values: Dictionary) -> String:
	var play := str(values["play"]).split("/")
	return draft.change_competition(id, values.merged({"kind": play[0], "format": play[1]}))


func _remove(id: String) -> String:
	return draft.remove_competition(id)


func _removal_question() -> String:
	return "Remove %s from the database?" % draft.competition(current_id)["name"]


func _show_length() -> void:
	var values := form.values()
	form.show_field("venue_id", bool(values["at_venue"]) and (form.fields["venue_id"] as OptionButton).item_count > 0)
	var play := str(values["play"]).split("/")
	if play.size() == 2:
		var teams := int(values["team_count"])
		form.show_field("team_count", play[1] != CompetitionStages.LADDER)
		form.show_field("opening_length", CompetitionStages.opening_rounds(play[0], play[1], teams) > 0)
		form.show_field("series_length", CompetitionStages.knockout_size(play[0], play[1], teams) > 0)
		form.show_field("final_length", CompetitionStages.knockout_size(play[0], play[1], teams) > 0)
		_length.text = "%d days from first to last round" % (WorldDbDraft.season_days(play[0], play[1], int(values["team_count"]), int(values["round_days"])) + 1)


func _add_details() -> void:
	_show_length()
	var cups := draft.world.competition_rows().filter(func(row: Dictionary) -> bool: return str(row["kind"]) == "cup" and str(row["id"]) != current_id)
	var card := UIFactory.card(details, "Leads into")
	card.add_child(UIFactory.label("The best teams of this competition earn places in these cups.", &"MutedLabel", true))
	var known: Array[String] = []
	for place: Dictionary in draft.places_from(current_id):
		var to_id := str(place["to_id"])
		known.append(to_id)
		var places := SpinBox.new()
		places.min_value = 1
		places.max_value = WorldDbDraft.MAX_PLACES
		places.value = int(place["places"])
		places.value_changed.connect(func(value: float) -> void:
			_pending[to_id] = func() -> String: return draft.set_places(current_id, to_id, int(value)))
		var save := UIFactory.button("Save")
		save.pressed.connect(func() -> void: keep())
		var remove := UIFactory.button("Remove")
		remove.pressed.connect(func() -> void:
			_pending.erase(to_id)
			_do(func() -> String: return draft.set_places(current_id, to_id, 0)))
		_row(card, str(place["name"]), [places, save, remove])
	var free := cups.filter(func(row: Dictionary) -> bool: return not known.has(str(row["id"])))
	if free.is_empty():
		return
	var choice := OptionButton.new()
	choice.fit_to_longest_item = false
	choice.custom_minimum_size.x = 320
	for cup: Dictionary in free:
		choice.add_item(str(cup["name"]))
	var add_button := UIFactory.button("Give a place")
	add_button.pressed.connect(func() -> void: _do(func() -> String: return draft.set_places(current_id, str(free[choice.selected]["id"]), 1)))
	_row(card, "Another cup", [choice, add_button])
