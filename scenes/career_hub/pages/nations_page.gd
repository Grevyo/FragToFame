class_name CareerNationsPage
extends CareerPage
## National teams ([NationTeams], [NationsCup]): this year's Cup with its groups and bracket, all nations by strength, past winners, and
## one nation's squad and history ({nation}). A human coach picks the squad here.

const TABS: Array[Array] = [["cup", "Nations Cup"], ["teams", "All nations"], ["history", "Winners and records"]]
const SHOWN: int = 12

var status_label: Label


func get_page_title() -> String:
	var nation := str(args.get("nation", ""))
	return "National teams" if nation.is_empty() else CareerCatalog.nation_name(nation)


func build_page() -> void:
	if add_no_career_notice():
		return
	var repo := career().repo
	var nation := str(args.get("nation", ""))
	if not nation.is_empty():
		_nation(repo, nation)
		return
	var tab := str(args.get("tab", "cup"))
	add_tabs(TABS, tab)
	match tab:
		"teams":
			_teams(repo)
		"history":
			_history(repo)
		_:
			_cup(repo)


static func cell_nation(nation: String) -> Dictionary:
	return cell_link(CareerCatalog.nation_name(nation), &"nations", {"nation": nation})


# --- The Cup -------------------------------------------------------------------------------------

func _cup(repo: CareerRepository) -> void:
	var now := GameDate.year_of(repo.current_day())
	var newest := now if not repo.nations.entries(now).is_empty() or now == 1 else now - 1
	var year := int(args.get("year", newest))
	var row := add_row(6)
	for other: int in range(newest, 0, -1):
		if not repo.nations.entries(other).is_empty():
			var button := UIFactory.button("Year %d" % other, &"AccentButton" if other == year else &"")
			button.pressed.connect(func() -> void: go(&"nations", {"tab": "cup", "year": other}))
			row.add_child(button)
	var entries := repo.nations.entries(year)
	if entries.is_empty():
		var card := UIFactory.card(self, "The %s of Year %d" % [NationsCup.NAME, year], true)
		card.add_child(UIFactory.label("Every nation with five professionals can play. The squads for qualifying are named on %s; the finals are played before New Year." % \
			GameDate.format((year - 1) * GameDate.DAYS_PER_YEAR + NationsCup.QUALIFYING_SQUADS), &"MutedLabel", true))
		return
	for cup: Dictionary in repo.nations.cups():
		if int(cup["year"]) == year:
			var card := UIFactory.card(self, "%s are champions" % CareerCatalog.nation_name(str(cup["winner_id"])), true)
			UIFactory.key_value_grid(card, [PackedStringArray(["Beaten in the final", CareerCatalog.nation_name(str(cup["runner_up_id"]))]),
				PackedStringArray(["Coach", str(cup["coach_name"]) if not str(cup["coach_name"]).is_empty() else "—"]),
				PackedStringArray(["Most valuable player", "%s (%.2f)" % [cup["mvp_name"], float(cup["mvp_rating"])] if cup["mvp_id"] != null else "—"])] as Array[PackedStringArray])
	for stage: String in [NationsCup.FINAL, NationsCup.SEMI, NationsCup.QUARTER]:
		var series := repo.nations.series_of(year, stage)
		if not series.is_empty():
			link_table(UIFactory.card(self, NationsCup.STAGE_NAMES[stage] + ("s" if series.size() > 1 else "")), PackedStringArray(["When", "", "Score", "", "Maps"]), _series_rows(repo, series))
	_groups(repo, year, NationsCup.GROUP, "The finals")
	var leaders := repo.nations.leaders(year, NationsCup.FINALS, 1, SHOWN)
	if not leaders.is_empty():
		var rows: Array[Array] = []
		for line: Dictionary in leaders:
			rows.append([cell_player(str(line["player_id"]), str(line["nickname"])), cell_nation(str(line["nation_id"])), str(int(line["maps"])),
				"%d – %d" % [int(line["kills"]), int(line["deaths"])], "%.2f" % float(line["rating"])])
		link_table(UIFactory.card(self, "Best players of the finals"), PackedStringArray(["Player", "Nation", "Maps", "K – D", "Rating"]), rows)
	_groups(repo, year, NationsCup.QUALIFYING, "Qualifying")


func _groups(repo: CareerRepository, year: int, stage: String, title: String) -> void:
	var series := repo.nations.series_of(year, stage)
	if series.is_empty():
		return
	var card := UIFactory.card(self, title)
	card.add_child(UIFactory.label("The first two of each group go through." if stage == NationsCup.GROUP else "The first of each group goes to the finals, where the strongest nations are waiting.",
		&"MutedLabel", true))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override(&"h_separation", 18)
	flow.add_theme_constant_override(&"v_separation", 18)
	card.add_child(flow)
	for group: String in NationsCup.groups_of(series):
		var box := UIFactory.vbox(4)
		box.custom_minimum_size.x = 400
		flow.add_child(box)
		box.add_child(UIFactory.label("GROUP %s" % group, &"SectionLabel"))
		var rows: Array[Array] = []
		for line: Dictionary in NationsCup.table(series, group):
			rows.append([cell_nation(str(line["nation_id"])), str(line["played"]), "%d – %d" % [line["won"], line["lost"]], "%+d" % line["maps"], "%+d" % line["rounds"]])
		link_table(box, PackedStringArray(["Nation", "Played", "W – L", "Maps", "Rounds"]), rows)
	link_table(card, PackedStringArray(["When", "", "Score", "", "Maps"]), _series_rows(repo, series))


func _series_rows(repo: CareerRepository, series: Array[Dictionary]) -> Array[Array]:
	var rows: Array[Array] = []
	for one: Dictionary in series:
		var maps := repo.nations.maps_of(int(one["id"]))
		var report: Variant = ""
		for map: Dictionary in maps:
			if map["home_rounds"] == null:
				continue
			var text := "%s %d–%d" % [map_name(str(map["map_id"])), int(map["home_rounds"]), int(map["away_rounds"])]
			# One link: the map that decided it.
			var key := str(map["match_key"])
			var route: Dictionary = {"fixture_id": key} if not str(map["human_id"]).is_empty() else {"key": key}
			report = cell_link(text if maps.size() == 1 else "%d maps, last %s" % [maps.size(), text], &"match_view", route)
		rows.append([GameDate.format_at(int(one["day"]), int(one["kick_off"])), cell_nation(str(one["home_id"])),
			"vs" if one["home_maps"] == null else "%d – %d" % [int(one["home_maps"]), int(one["away_maps"])], cell_nation(str(one["away_id"])), report])
	return rows


# --- Nations -------------------------------------------------------------------------------------

func _teams(repo: CareerRepository) -> void:
	var card := UIFactory.card(self, "All nations", true)
	var rows: Array[Array] = []
	var place := 0
	for team: Dictionary in repo.nations.teams():
		place += 1
		var latest := repo.nations.history(str(team["nation_id"]))
		rows.append([str(place), cell_nation(str(team["nation_id"])), str(roundi(float(team["points"]))), str(team["coach_name"]) if not str(team["coach_name"]).is_empty() else "—",
			"Year %d: %s" % [latest[0]["year"], NationsCup.RESULTS[str(latest[0]["result"])]] if not latest.is_empty() else "—"])
	if rows.is_empty():
		card.add_child(UIFactory.label("National teams are formed in April.", &"MutedLabel", true))
	else:
		card.add_child(UIFactory.label("Points rise and fall with every series, by whom it was against.", &"MutedLabel", true))
		link_table(card, PackedStringArray(["", "Nation", "Points", "Coach", "Last Cup"]), rows)


func _history(repo: CareerRepository) -> void:
	var card := UIFactory.card(self, "Winners", true)
	var rows: Array[Array] = []
	for cup: Dictionary in repo.nations.cups():
		rows.append([cell_link("Year %d" % int(cup["year"]), &"nations", {"tab": "cup", "year": int(cup["year"])}), cell_nation(str(cup["winner_id"])), cell_nation(str(cup["runner_up_id"])),
			str(cup["coach_name"]), cell_player(str(cup["mvp_id"]), str(cup["mvp_name"])) if cup["mvp_id"] != null else "—"])
	if rows.is_empty():
		card.add_child(UIFactory.label("Nobody has won it yet.", &"MutedLabel", true))
	else:
		link_table(card, PackedStringArray(["Year", "Champions", "Runner-up", "Coach", "Most valuable player"]), rows)
	_caps(repo, "")


func _caps(repo: CareerRepository, nation: String) -> void:
	var rows: Array[Array] = []
	for line: Dictionary in repo.nations.most_caps(nation, SHOWN):
		rows.append([cell_player(str(line["player_id"]), str(line["nickname"])), cell_nation(str(line["nation_id"])), str(int(line["caps"]))])
	if not rows.is_empty():
		link_table(UIFactory.card(self, "Most matches for their country"), PackedStringArray(["Player", "Nation", "Matches"]), rows)


func _nation(repo: CareerRepository, nation: String) -> void:
	var team := repo.nations.team(nation)
	var head := UIFactory.card(self, CareerCatalog.nation_name(nation), true)
	head.add_child(link("All national teams", &"nations", {"tab": "teams"}))
	if team.is_empty():
		head.add_child(UIFactory.label("Too few professionals for a team, or it is not formed yet.", &"MutedLabel", true))
		_professionals(repo, nation, {}, false)
		return
	UIFactory.key_value_grid(head, [PackedStringArray(["Points", str(roundi(float(team["points"])))]),
		PackedStringArray(["Coach", str(team["coach_name"]) if not str(team["coach_name"]).is_empty() else "Nobody at the moment"])] as Array[PackedStringArray])
	var mine := career().is_manager() and repo.nations.coached_by(career().human_manager_id) == nation
	status_label = UIFactory.label("", &"WarningLabel", true)
	var latest := repo.nations.latest_squad(nation)
	var open := NationsCup.open_squad(repo, nation) if mine else {}
	if mine:
		head.add_child(UIFactory.label("This is your team. Change who goes until the first match, and who starts at any time." if not open.is_empty() else
			"This is your team. You can change who starts at any time; the next squad is named before the next event.", &"", true))
		var leave := UIFactory.button("Step down")
		leave.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		leave.pressed.connect(func() -> void: decide(self, status_label, &"leave_nation"))
		head.add_child(leave)
	head.add_child(status_label)
	var there: Dictionary[String, bool] = {}
	if not latest.is_empty():
		var squad := repo.nations.squad(int(latest["year"]), str(latest["event"]), nation, true)
		var rows: Array[Array] = []
		for member: Dictionary in squad:
			there[str(member["player_id"])] = true
			rows.append([cell_player(str(member["player_id"]), str(member["nickname"])), CareerCatalog.role_name(StringName(str(member["role"]))),
				cell_team(str(member["org_id"]), str(member["org_name"])) if not str(member["org_id"]).is_empty() else "No club", str(int(member["caps"])),
				{"refused": "Said no", "called": "Asked"}.get(str(member["status"]), "Starts" if int(member["starter"]) == 1 else "Bench")])
		var card := UIFactory.card(self, "Squad · %s, Year %d" % [NationsCup.title(str(latest["event"])), int(latest["year"])])
		link_table(card, PackedStringArray(["Player", "Role", "Club", "Matches", ""]), rows)
		if mine:
			_change_five(card, squad)
	_professionals(repo, nation, there, not open.is_empty())
	var past: Array[PackedStringArray] = []
	for one: Dictionary in repo.nations.history(nation):
		past.append(PackedStringArray(["Year %d" % int(one["year"]), NationsCup.RESULTS[str(one["result"])]]))
	if not past.is_empty():
		UIFactory.key_value_grid(UIFactory.card(self, NationsCup.NAME), past)
	_caps(repo, nation)


## A human coach: somebody from the bench starts.
func _change_five(card: VBoxContainer, squad: Array[Dictionary]) -> void:
	var here := squad.filter(func(member: Dictionary) -> bool: return str(member["status"]) == "in")
	var bench := _choice(here.filter(func(member: Dictionary) -> bool: return int(member["starter"]) == 0))
	var five := _choice(here.filter(func(member: Dictionary) -> bool: return int(member["starter"]) == 1))
	if bench.item_count == 0 or five.item_count == 0:
		bench.free()
		five.free()
		return
	var row := UIFactory.hbox(8)
	card.add_child(row)
	row.add_child(bench)
	row.add_child(UIFactory.label("starts instead of", &"MutedLabel"))
	row.add_child(five)
	var button := UIFactory.button("Change the five")
	button.pressed.connect(func() -> void: decide(self, status_label, &"nation_start", [str(five.get_selected_metadata()), str(bench.get_selected_metadata())]))
	row.add_child(button)


static func _choice(people: Array) -> OptionButton:
	var option := OptionButton.new()
	for person: Dictionary in people:
		option.add_item(str(person["nickname"]))
		option.set_item_metadata(option.item_count - 1, str(person["player_id"]))
	return option


## The nation's best, in the order a coach sees them.
func _professionals(repo: CareerRepository, nation: String, there: Dictionary[String, bool], can_change: bool) -> void:
	var pros: Array = repo.nations.professionals(repo.current_day() - NationTeams.FORM_DAYS).get(nation, [])
	var card := UIFactory.card(self, "Professionals from %s" % CareerCatalog.nation_name(nation))
	if pros.is_empty():
		card.add_child(UIFactory.label("There are none at the moment.", &"MutedLabel", true))
		return
	var rows: Array[Array] = []
	var others: Array[Dictionary] = []
	for player: Dictionary in NationTeams.choose(pros, {}, SHOWN * 2):
		if not there.has(str(player["player_id"])):
			others.append(player)
		rows.append([cell_player(str(player["player_id"]), str(player["nickname"])), CareerCatalog.role_name(StringName(str(player["role"]))),
			cell_team(str(player["org_id"]), str(player["org_name"])) if not str(player["org_id"]).is_empty() else "No club", str(roundi(float(player["rating"]))),
			"%.2f" % float(player["form"]) if int(player["form_maps"]) > 0 else "—", "In the squad" if there.has(str(player["player_id"])) else ""])
	link_table(card, PackedStringArray(["Player", "Role", "Club", "Rating", "Lately", ""]), rows)
	if not can_change or others.is_empty():
		return
	var latest := repo.nations.latest_squad(nation)
	var into := _choice(others)
	var out_of := _choice(repo.nations.squad(int(latest["year"]), str(latest["event"]), nation))
	var row := UIFactory.hbox(8)
	card.add_child(row)
	row.add_child(into)
	row.add_child(UIFactory.label("goes instead of", &"MutedLabel"))
	row.add_child(out_of)
	var button := UIFactory.button("Change the squad")
	button.pressed.connect(func() -> void: decide(self, status_label, &"nation_swap", [str(out_of.get_selected_metadata()), str(into.get_selected_metadata())]))
	row.add_child(button)


# --- Home ----------------------------------------------------------------------------------------

## The call-up or the offer that waits for the human, with the two answers. Nothing when there is none.
static func question_card(page: CareerPage, repo: CareerRepository, human_id: String, manager: bool) -> void:
	var nation := ""
	var title := ""
	var text := ""
	if manager:
		var asked := repo.nations.asking(human_id)
		if asked.is_empty():
			return
		nation = str(asked["nation_id"])
		title = "%s want you as their coach" % CareerCatalog.nation_name(nation)
		text = "You name the squad in June and December and decide who starts. It goes well with a job at a club. Until %s." % GameDate.format(int(asked["asked_day"]) + NationTeams.ANSWER_DAYS)
	else:
		var call := NationsCup.waiting(repo, human_id)
		if call.is_empty():
			return
		nation = str(call["nation_id"])
		title = "%s call you up" % CareerCatalog.nation_name(nation)
		text = "For the %s. There are no club matches in those weeks. If you say no somebody else goes, and the coach will remember it next year. Until %s." % [
			NationsCup.title(str(call["event"])), GameDate.format(int(call["until"]))]
	var card := UIFactory.card(page, title, true)
	card.add_child(UIFactory.label(text, &"", true))
	var row := UIFactory.hbox(8)
	card.add_child(row)
	var status := UIFactory.label("", &"WarningLabel", true)
	card.add_child(status)
	for choice: Array in [["Accept", true, &"AccentButton"], ["Decline", false, &""]]:
		var button := UIFactory.button(str(choice[0]), choice[2] as StringName)
		button.pressed.connect(func() -> void: decide(page, status, &"answer_nation" if manager else &"answer_country", [bool(choice[1])]))
		row.add_child(button)
	row.add_child(page.link("The team", &"nations", {"nation": nation}))
