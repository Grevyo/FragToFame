class_name CareerPlayersPage
extends CareerPage
## Every professional: search, filter by role, region, nation, age, contract and more, and sort. What was chosen stays chosen while
## the game runs, so that a look at a player does not lose it. Each name opens the player's page; each team its team page.

const PAGE_SIZE: int = 40
const SORTS: Array[Array] = [["Best first", "rating"], ["Best known first", "reputation"], ["Youngest first", "age"], ["Contract ends soonest", "contract"], ["Highest paid", "salary"],
	["Best form", "form"]]
const AGES: Array[Array] = [["Any age", 0, 0], ["Up to 19", 0, 19], ["20 to 23", 20, 23], ["24 to 27", 24, 27], ["28 and older", 28, 0]]
const CONTRACTS: Array[Array] = [["Any contract", 0], ["Free agents", -1], ["Ends within 3 months", 91], ["Ends within 6 months", 182], ["Ends within a year", 365]]
const LEVELS: Array[int] = [0, 50, 60, 70, 80]

## The filters last used, by name: indices, and "text" and "watched".
static var chosen: Dictionary = {}

var search_edit: LineEdit
var role_option: OptionButton
var region_option: OptionButton
var nation_option: OptionButton
var age_option: OptionButton
var contract_option: OptionButton
var level_option: OptionButton
var sort_option: OptionButton
var watched_check: CheckBox
var results: VBoxContainer
var result_count: int = 0
var offset: int = 0

var _region_ids: Array[String] = []
var _nation_ids: Array[String] = []


func get_page_title() -> String:
	return "Players"


func build_page() -> void:
	if add_no_career_notice():
		return
	var filters := UIFactory.card(self, "Find players")
	var bar := HFlowContainer.new()
	bar.add_theme_constant_override(&"h_separation", 10)
	bar.add_theme_constant_override(&"v_separation", 10)
	filters.add_child(bar)
	search_edit = LineEdit.new()
	search_edit.placeholder_text = "Name or nickname"
	search_edit.custom_minimum_size.x = 220
	search_edit.text = str(chosen.get("text", ""))
	search_edit.text_changed.connect(func(_text: String) -> void: _changed())
	bar.add_child(search_edit)
	var roles: Array[String] = ["Any role"]
	for role: StringName in CareerCatalog.ROLES:
		roles.append(CareerCatalog.role_name(role))
	role_option = _option(bar, "role", roles)
	var regions: Array[String] = ["Any region"]
	for region_id: String in CareerCatalog.REGIONS:
		_region_ids.append(region_id)
		regions.append(CareerCatalog.REGIONS[region_id])
	region_option = _option(bar, "region", regions)
	_nation_ids.assign(CareerCatalog.NATIONS.keys())
	_nation_ids.sort_custom(func(a: String, b: String) -> bool: return CareerCatalog.nation_name(a) < CareerCatalog.nation_name(b))
	var nations: Array[String] = ["Any nation"]
	for nation: String in _nation_ids:
		nations.append(CareerCatalog.nation_name(nation))
	nation_option = _option(bar, "nation", nations)
	age_option = _option(bar, "age", _names(AGES))
	contract_option = _option(bar, "contract", _names(CONTRACTS))
	var levels: Array[String] = []
	for level: int in LEVELS:
		levels.append("Any rating" if level == 0 else "Rated %d or better" % level)
	level_option = _option(bar, "level", levels)
	sort_option = _option(bar, "sort", _names(SORTS))
	watched_check = CheckBox.new()
	watched_check.text = "Watched by our scouts"
	watched_check.button_pressed = bool(chosen.get("watched", false))
	watched_check.visible = career().is_manager() and not career().club_id().is_empty()
	watched_check.toggled.connect(func(_on: bool) -> void: _changed())
	bar.add_child(watched_check)
	var clear := UIFactory.button("Clear")
	clear.pressed.connect(func() -> void:
		chosen = {}
		refresh_page())
	bar.add_child(clear)

	results = UIFactory.vbox(8)
	UIFactory.card(self, "Professionals").add_child(results)
	refresh()


## Builds the page again from what is chosen.
func refresh_page() -> void:
	go(&"players", {})


static func _names(rows: Array[Array]) -> Array[String]:
	var names: Array[String] = []
	for row: Array in rows:
		names.append(str(row[0]))
	return names


func _option(bar: Control, key: String, names: Array[String]) -> OptionButton:
	var option := OptionButton.new()
	for text: String in names:
		option.add_item(text)
	option.selected = clampi(int(chosen.get(key, 0)), 0, names.size() - 1)
	option.item_selected.connect(func(_index: int) -> void: _changed())
	option.set_meta(&"key", key)
	bar.add_child(option)
	return option


func _changed() -> void:
	offset = 0
	chosen = {"text": search_edit.text, "watched": watched_check.button_pressed}
	for option: OptionButton in [role_option, region_option, nation_option, age_option, contract_option, level_option, sort_option]:
		chosen[str(option.get_meta(&"key"))] = option.selected
	refresh()


func filter() -> Dictionary:
	var today := career().repo.current_day()
	var wanted := {"limit": PAGE_SIZE + 1, "offset": offset, "sort": str(SORTS[sort_option.selected][1]), "day": today}
	if not search_edit.text.strip_edges().is_empty():
		wanted["text"] = search_edit.text
	if role_option.selected > 0:
		wanted["role"] = String(CareerCatalog.ROLES[role_option.selected - 1])
	if region_option.selected > 0:
		wanted["region"] = _region_ids[region_option.selected - 1]
	if nation_option.selected > 0:
		wanted["nation"] = _nation_ids[nation_option.selected - 1]
	var ages: Array = AGES[age_option.selected]
	if int(ages[1]) > 0:
		wanted["youngest"] = int(ages[1])
	if int(ages[2]) > 0:
		wanted["oldest"] = int(ages[2])
	var contract := int(CONTRACTS[contract_option.selected][1])
	if contract < 0:
		wanted["free_agents"] = true
	elif contract > 0:
		wanted["ends_by"] = today + contract
	if level_option.selected > 0:
		wanted["least_rating"] = LEVELS[level_option.selected]
	if watched_check.visible and watched_check.button_pressed:
		wanted["watched_by"] = career().club_id()
	return wanted


func refresh() -> void:
	for child: Node in results.get_children():
		results.remove_child(child)
		child.queue_free()
	var found := career().repo.search_players(filter())
	var more := found.size() > PAGE_SIZE
	found = found.slice(0, PAGE_SIZE)
	result_count = found.size()
	if found.is_empty():
		results.add_child(UIFactory.label("No players match.", &"MutedLabel"))
		return
	var today := career().repo.current_day()
	var rows: Array[Array] = []
	for entry: Dictionary in found:
		var free := entry["organisation_name"] == null
		rows.append([str(int(entry["rating"])), cell_player(str(entry["id"]), str(entry["nickname"]) + ("  (you)" if str(entry["id"]) == career().human_player_id else "")),
			CareerCatalog.role_name(StringName(str(entry["preferred_role"]))), str(GameDate.age(int(entry["birth_day"]), today)), CareerCatalog.nation_name(str(entry["nation_id"])),
			"Free agent" if free else cell_team(str(entry["organisation_id"]), str(entry["organisation_name"])), "%.2f" % float(entry["form"]) if entry["form"] != null else "—",
			"—" if free else CareerCatalog.format_money(int(entry["salary"])), "—" if free else GameDate.format(int(entry["end_day"])), str(int(entry["reputation"]))])
	link_table(results, PackedStringArray(["Rating", "Player", "Role", "Age", "Nation", "Team", "Lately", "Salary", "Contract until", "Reputation"]), rows)
	if offset > 0 or more:
		var row := UIFactory.hbox(8)
		results.add_child(row)
		for step: Array in [["◂  Earlier", -PAGE_SIZE, offset > 0], ["Later  ▸", PAGE_SIZE, more]]:
			var button := UIFactory.button(str(step[0]))
			button.disabled = not bool(step[2])
			button.pressed.connect(func() -> void:
				offset = maxi(offset + int(step[1]), 0)
				refresh())
			row.add_child(button)
		row.add_child(UIFactory.label("%d to %d" % [offset + 1, offset + result_count], &"MutedLabel"))
