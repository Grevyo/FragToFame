class_name CareerPage
extends VBoxContainer
## Base class for Career Hub pages. Subclasses override [method get_page_title] and
## [method build_page]. Pages read view data only; they never own career state.
##
## Pages are opened by route ({page id, args}) through the hub's history, so any page can link
## to any other: [method go] navigates, [method link] makes a clickable name, and
## [method link_table] is a table whose cells can be links.

## The route arguments this page was opened with (e.g. {"org_id": ...}).
var args: Dictionary = {}


func _init() -> void:
	add_theme_constant_override(&"separation", 18)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func get_page_title() -> String:
	return "Untitled"


## Builds the page's controls. Called once, before the page is added to the tree.
func build_page() -> void:
	pass


## The open career, or null (pages must render without one, e.g. in tests).
func career() -> CareerSession:
	return App.career if App.has_career() else null


## Opens another page through the hub (keeps history for Back).
func go(page_id: StringName, route_args: Dictionary = {}) -> void:
	var hub := hub_node()
	if hub != null:
		hub.call("navigate", page_id, route_args)


## Called before the calendar moves on under this page.
func leaving() -> void:
	pass


## A decision of the human manager ([HumanActions]): shows the page again, or why it was not possible in
## [param status]. The answer may come from a friend's game, and the page may be gone by then.
static func decide(page: CareerPage, status: Label, action: StringName, given: Array = []) -> void:
	var problem := str(await page.career().act(action, given))
	if not is_instance_valid(page) or not page.is_inside_tree():
		return
	if problem.is_empty():
		page.refresh()
	elif is_instance_valid(status):
		status.text = problem


## The journalists' question waiting for the human, with the ways to answer it (nothing when there is none).
func press_card(human_id: String) -> void:
	var question := PressRoom.waiting(career().repo, human_id)
	if question.is_empty():
		return
	var card := UIFactory.card(self, "The press want a word")
	card.add_child(UIFactory.label(str(question["question"]), &"", true))
	var status := UIFactory.label("Until %s. Teammates, rivals and the public hear what you say, and each takes it their own way." % \
		GameDate.format(int(question["expires_day"])), &"MutedLabel", true)
	for tone: String in PressRoom.TONES:
		var row := UIFactory.hbox(12)
		var button := UIFactory.button(PressRoom.TONE_NAMES[tone])
		button.custom_minimum_size.x = 170
		button.pressed.connect(func() -> void: decide(self, status, &"interview", [int(question["id"]), tone]))
		row.add_child(button)
		var words := UIFactory.label("\"%s\"" % question["answers"][tone], &"", true)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)
		card.add_child(row)
	var decline := UIFactory.button("No comment")
	decline.custom_minimum_size.x = 170
	decline.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	decline.pressed.connect(func() -> void: decide(self, status, &"interview", [int(question["id"]), PressRoom.DECLINED]))
	card.add_child(decline)
	card.add_child(status)


## Opens this page again with the same arguments (after something on it changed).
func refresh() -> void:
	var hub := hub_node()
	if hub != null:
		hub.call("refresh")


func hub_node() -> Node:
	if is_inside_tree():
		return get_tree().get_first_node_in_group(&"career_hub")
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group(&"career_hub") if tree != null else null


## A clickable name that opens [param page_id] with [param route_args].
func link(text: String, page_id: StringName, route_args: Dictionary) -> LinkButton:
	var button := LinkButton.new()
	button.text = text
	button.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	button.theme_type_variation = &"NavLink"
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(func() -> void: go(page_id, route_args))
	return button


## Link to a player's page.
func player_link(player_id: String, text: String) -> LinkButton:
	return link(text, &"player", {"player_id": player_id})


## Link to an organisation's page.
func team_link(org_id: String, text: String) -> LinkButton:
	var nation := NationTeams.nation_of(org_id)
	return link(text, &"team", {"org_id": org_id}) if nation.is_empty() else link(text, &"nations", {"nation": nation})


## A table whose cells are Strings, or link cells from [method cell_link] / [method cell_player] /
## [method cell_team]. The column [param long] holds sentences: it wraps and takes the room the others leave.
func link_table(parent: Control, headers: PackedStringArray, rows: Array[Array], long: int = -1) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = headers.size()
	grid.add_theme_constant_override(&"h_separation", 0)
	grid.add_theme_constant_override(&"v_separation", 0)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for header: String in headers:
		grid.add_child(_panel(UIFactory.label(header.to_upper(), &"SectionLabel"), &"TableHeaderPanel"))
	for i: int in rows.size():
		for value: Variant in rows[i]:
			if value is Dictionary:
				var cell: Dictionary = value
				grid.add_child(_panel(link(str(cell["text"]), cell["page"] as StringName, cell["args"]), UIFactory.row_style(i)))
			else:
				var text := UIFactory.label(str(value))
				if long >= 0 and grid.get_child_count() % headers.size() == long:
					text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					text.custom_minimum_size.x = 320
				grid.add_child(_panel(text, UIFactory.row_style(i)))
	if long >= 0:
		for index: int in grid.get_child_count():
			if index % headers.size() != long:
				(grid.get_child(index) as Control).size_flags_horizontal = Control.SIZE_FILL
	parent.add_child(grid)
	return grid


static func cell_link(text: String, page_id: StringName, route_args: Dictionary) -> Dictionary:
	return {"text": text, "page": page_id, "args": route_args}


static func cell_player(player_id: String, text: String) -> Dictionary:
	return cell_link(text, &"player", {"player_id": player_id})


static func cell_team(org_id: String, text: String) -> Dictionary:
	var nation := NationTeams.nation_of(org_id)
	return cell_link(text, &"team", {"org_id": org_id}) if nation.is_empty() else cell_link(text, &"nations", {"nation": nation})


## A row of tab buttons (FM-style sub-navigation). Each tab re-opens this page with
## {tab: id} merged into its args; the active one is highlighted.
func add_tabs(tabs: Array[Array], active: String) -> HBoxContainer:
	var row := add_row(6)
	var page_id := StringName(str(args.get("_page", "")))
	for entry: Array in tabs:
		var tab_id := str(entry[0])
		var button := UIFactory.button(str(entry[1]), &"AccentButton" if tab_id == active else &"")
		button.pressed.connect(func() -> void: go(page_id, args.merged({"tab": tab_id}, true)))
		row.add_child(button)
	return row


## A news table whose player and organisation columns link to their pages.
func story_table(parent: Control, stories: Array[Dictionary], empty_text: String) -> void:
	if stories.is_empty():
		parent.add_child(UIFactory.label(empty_text, &"MutedLabel", true))
		return
	var repo := career().repo if career() != null else null
	var rows: Array[Array] = []
	for story: Dictionary in stories:
		var marker := "★ " if int(story.get("importance", 1)) >= WorldSimulation.HEADLINE else ""
		var who: Variant = ""
		if story.get("player_id") != null and repo != null:
			var player := repo.get_player(str(story["player_id"]))
			if player != null:
				who = cell_player(player.id, player.nickname)
		var team: Variant = ""
		if story.get("organisation_id") != null and repo != null:
			var org := repo.get_organisation(str(story["organisation_id"]))
			if org != null:
				team = cell_team(org.id, org.short_name)
		rows.append([GameDate.format_at(int(story["day"]), int(story["minute"])) if int(story.get("minute", 0)) > 0 else GameDate.format(int(story["day"])), marker + str(story["headline"]), who, team])
	link_table(parent, PackedStringArray(["Date", "Story", "Player", "Team"]), rows, 1)


## Stories that are still going on ([Storylines]), up to [param most].
func storylines_card(most: int) -> void:
	var stories := Storylines.current(career().repo, career().repo.current_day())
	if stories.is_empty():
		return
	var card := UIFactory.card(self, "Stories to follow")
	for story: Dictionary in stories.slice(0, most):
		var row := UIFactory.hbox(12)
		var title := player_link(str(story["player_id"]), str(story["title"])) if not str(story["player_id"]).is_empty() \
			else team_link(str(story["organisation_id"]), str(story["title"]))
		title.custom_minimum_size.x = 300
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(title)
		var text := UIFactory.label(str(story["text"]), &"", true)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		card.add_child(row)


static var _map_names: Dictionary[String, String] = {}


## Display name of a map id (cached; development maps fall back to their id).
## The way from here to the top ([CareerRoad]): each step, and what to do about the next one.
func road_card() -> void:
	var road := CareerRoad.steps(career())
	var now := CareerRoad.current(road)
	var card := UIFactory.card(self, "Your road to the top")
	var row := UIFactory.hbox(10)
	card.add_child(row)
	for index: int in road.size():
		var step := UIFactory.label("%s  %s" % ["✓" if bool(road[index]["done"]) else str(index + 1), road[index]["title"]],
			&"AccentLabel" if index == now else (&"" if bool(road[index]["done"]) else &"MutedLabel"))
		step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(step)
	if now >= 0:
		var next := UIFactory.hbox(10)
		card.add_child(next)
		var hint := UIFactory.label(str(road[now]["hint"]), &"", true)
		hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		next.add_child(hint)
		if road[now]["page"] != &"home":
			next.add_child(link("Go there", road[now]["page"] as StringName, {}))


static func map_name(map_id: String) -> String:
	if not _map_names.has(map_id):
		_map_names[map_id] = CareerMaps.name_of(map_id)
	return _map_names[map_id]


## Shows "no career open" with a way to open one. Returns true when there is no career.
func add_no_career_notice() -> bool:
	if career() != null:
		return false
	var card := UIFactory.card(self, "No career open")
	card.add_child(UIFactory.label("Create or continue a career to see the world's organisations and players.",
		&"MutedLabel", true))
	var open := UIFactory.button("Open careers", &"AccentButton")
	open.pressed.connect(func() -> void: App.go_to(App.SCENE_CAREER_SELECT))
	card.add_child(open)
	return true


## Adds an HBox row whose children can expand side by side, and returns it.
func add_row(separation: int = 18) -> HBoxContainer:
	var row := UIFactory.hbox(separation)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(row)
	return row


static func _panel(content: Control, variation: StringName) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = variation
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(content)
	return panel


## What the club knows about an opponent ([OpponentReport]), for a key and value grid.
func opponent_rows(rival: String) -> Array[PackedStringArray]:
	var repo := career().repo
	var report := OpponentReport.read(repo, career().club_id(), rival, repo.current_day())
	var position := repo.circuit.position_of(rival)
	var maps: PackedStringArray = []
	for entry: Dictionary in report["maps"]:
		maps.append("%s %d–%d" % [map_name(str(entry["map_id"])), int(entry["won"]), int(entry["played"]) - int(entry["won"])])
	var players: PackedStringArray = []
	for entry: Dictionary in report["players"]:
		players.append("%s (%s) %.2f" % [entry["nickname"], CareerCatalog.role_name(StringName(str(entry["role"]))), float(entry["rating"])])
	var style: Dictionary = report["style"]
	return [
		PackedStringArray(["World ranking", WorldSeasons.ordinal(position) if position > 0 else "Unranked"]),
		PackedStringArray(["Form", CareerNewsPage.form_label(repo.organisation_form(rival))]),
		PackedStringArray(["Maps won and lost", " · ".join(maps) if not maps.is_empty() else "None yet"]),
		PackedStringArray(["Best rated", " · ".join(players) if not players.is_empty() else "Too few maps to say"]),
		PackedStringArray(["How they play", TeamStyle.describe(style) if not style.is_empty()
			else "Unknown until your team has an opponent study session on them"])]
