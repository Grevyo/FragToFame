class_name CareerSquadPage
extends CareerPage
## Squad and tactics in a Manager Career: who starts and in which role, and how the team plays.

var status_label: Label
var sliders: Dictionary[StringName, HSlider] = {}
var apply_button: Button
## Player id → [focus, mentor] (tests use them).
var plan_options: Dictionary[String, Array] = {}

var _club: String = ""


func get_page_title() -> String:
	return "Squad & Tactics"


func build_page() -> void:
	if add_no_career_notice():
		return
	_club = career().club_id()
	if _club.is_empty():
		var card := UIFactory.card(self, "No club")
		card.add_child(UIFactory.label("You are between jobs.", &"MutedLabel", true))
		card.add_child(link("Free jobs", &"manager_career", {}))
		return
	status_label = UIFactory.label("", &"WarningLabel", true)
	add_child(status_label)
	_line_up(career().repo)
	_plans(career().repo)
	_tactics(career().repo)


func _line_up(repo: CareerRepository) -> void:
	var own := repo.manager.runs(_club, HumanManager.LINEUP)
	var today := repo.current_day()
	var conditions := repo.team.squad_conditions(_club)
	var ratings := repo.management.ratings_since(today - ManagerDecisions.FORM_DAYS)
	var starters: Array[Dictionary] = []
	var bench: Array[Dictionary] = []
	for member: Dictionary in repo.roster(_club):
		(bench if (member["contract"] as CareerRecords.ContractRecord).is_substitute else starters).append(member)
	for part: Array in [["Starting five", starters, bench], ["Substitutes", bench, starters]]:
		var card := UIFactory.card(self, str(part[0]))
		var members: Array[Dictionary] = part[1]
		if members.is_empty():
			card.add_child(UIFactory.label("Nobody.", &"MutedLabel"))
			continue
		var grid := GridContainer.new()
		grid.columns = 8
		grid.add_theme_constant_override(&"h_separation", 18)
		grid.add_theme_constant_override(&"v_separation", 8)
		card.add_child(grid)
		for header: String in ["Player", "Role", "At home as", "Rating", "Last two months", "Shape", "Confidence", ""]:
			grid.add_child(UIFactory.label(header.to_upper(), &"SectionLabel"))
		for member: Dictionary in members:
			_player_row(grid, member, part[2], conditions, ratings, own, today)
	if not own:
		add_child(UIFactory.label("Your staff pick the team. You can take that back under My Career.", &"MutedLabel", true))


func _player_row(grid: GridContainer, member: Dictionary, others: Array[Dictionary], conditions: Dictionary[String, Dictionary],
		ratings: Dictionary[String, Dictionary], own: bool, today: int) -> void:
	var player := member["player"] as CareerRecords.PlayerRecord
	var contract := member["contract"] as CareerRecords.ContractRecord
	var condition: Dictionary = conditions.get(player.id, {})
	var form: Dictionary = ratings.get(player.id, {})
	grid.add_child(player_link(player.id, player.nickname))
	if own:
		var roles := OptionButton.new()
		for role: StringName in CareerCatalog.ROLES:
			roles.add_item(CareerCatalog.role_name(role))
		roles.select(CareerCatalog.ROLES.find(contract.role))
		roles.item_selected.connect(func(index: int) -> void: decide(self, status_label, &"role", [player.id, String(CareerCatalog.ROLES[index])]))
		grid.add_child(roles)
	else:
		grid.add_child(UIFactory.label(CareerCatalog.role_name(contract.role)))
	grid.add_child(UIFactory.label(CareerCatalog.role_name(player.preferred_role), &"MutedLabel"))
	grid.add_child(UIFactory.label(str(int(member["rating"]))))
	grid.add_child(UIFactory.label("—" if form.is_empty() else "%.2f in %d map%s" % [float(form["rating"]), int(form["maps"]), "" if int(form["maps"]) == 1 else "s"]))
	var out := PlayerCondition.is_out(condition, today)
	grid.add_child(UIFactory.label("Out until %s" % GameDate.format(int(condition["out_until"])) if out
		else PlayerCondition.tired_word(float(condition.get("tiredness", 0.0))), &"WarningLabel" if out else &""))
	grid.add_child(UIFactory.label(PlayerCondition.confidence_word(float(condition.get("confidence", 50.0)))))
	if own and contract.is_substitute and others.size() < CareerFixtures.TEAM_SIZE:
		var start := UIFactory.button("Put in the five", &"AccentButton")
		start.pressed.connect(func() -> void: decide(self, status_label, &"promote", [player.id]))
		grid.add_child(start)
		return
	if not own or others.is_empty():
		grid.add_child(UIFactory.label(""))
		return
	var swap := MenuButton.new()
	swap.flat = false
	swap.text = "Swap with…"
	for other: Dictionary in others:
		swap.get_popup().add_item((other["player"] as CareerRecords.PlayerRecord).nickname)
	swap.get_popup().index_pressed.connect(func(index: int) -> void:
		var other_id := (others[index]["player"] as CareerRecords.PlayerRecord).id
		decide(self, status_label, &"swap", [other_id if contract.is_substitute else player.id, player.id if contract.is_substitute else other_id]))
	grid.add_child(swap)


## What each player works on by themselves, and whom they learn from.
func _plans(repo: CareerRepository) -> void:
	var card := UIFactory.card(self, "Plans for each player")
	if not repo.manager.runs(_club, HumanManager.TRAINING):
		card.add_child(UIFactory.label("Your staff run the training. You can take that back under My Career.", &"MutedLabel", true))
		return
	card.add_child(UIFactory.label("Working on one thing leaves less time for the rest. A mentor passes on how to be a professional, so look at who they are, and at whether the two get on.", &"MutedLabel", true))
	var plans := repo.team.plans()
	var today := repo.current_day()
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override(&"h_separation", 18)
	grid.add_theme_constant_override(&"v_separation", 8)
	card.add_child(grid)
	for header: String in ["Player", "Age", "Works on", "Learns from", "How it goes"]:
		grid.add_child(UIFactory.label(header.to_upper(), &"SectionLabel"))
	for member: Dictionary in repo.roster(_club):
		var player := member["player"] as CareerRecords.PlayerRecord
		if player.is_human:
			continue
		var plan: Dictionary = plans.get(player.id, {})
		grid.add_child(player_link(player.id, player.nickname))
		grid.add_child(UIFactory.label(str(player.age(today))))
		var focuses: Array[String] = []
		focuses.assign(DevelopmentPlans.FOCUSES.keys())
		if (member["contract"] as CareerRecords.ContractRecord).role == player.preferred_role:
			focuses.erase(DevelopmentPlans.ROLE)
		var focus := OptionButton.new()
		for id: String in focuses:
			focus.add_item(str(DevelopmentPlans.FOCUSES[id][0]))
		focus.select(maxi(focuses.find(str(plan.get("focus", ""))), 0))
		grid.add_child(focus)
		var mentors: Array[String] = [""]
		var mentor := OptionButton.new()
		mentor.add_item("Nobody")
		for other: Dictionary in DevelopmentPlans.mentors(repo, _club, player.id):
			mentors.append(str(other["id"]))
			mentor.add_item(str(other["nickname"]))
		mentor.select(0 if plan.get("mentor_id") == null else maxi(mentors.find(str(plan["mentor_id"])), 0))
		mentor.disabled = mentors.size() == 1
		grid.add_child(mentor)
		var save := func(_index: int) -> void: decide(self, status_label, &"plan", [player.id, focuses[focus.selected], mentors[mentor.selected]])
		focus.item_selected.connect(save)
		mentor.item_selected.connect(save)
		plan_options[player.id] = [focus, mentor]
		grid.add_child(UIFactory.label("" if plan.is_empty() else DevelopmentPlans.going(repo, plan, player.id), &"MutedLabel"))


func _tactics(repo: CareerRepository) -> void:
	var card := UIFactory.card(self, "How the team plays")
	var approach := repo.management.approach(_club)
	if approach.is_empty():
		card.add_child(UIFactory.label("Not decided yet. Move the calendar on a day.", &"MutedLabel", true))
		return
	var own := repo.manager.runs(_club, HumanManager.TACTICS)
	var map_id := str(args.get("map", ""))
	var plan := repo.manager.map_plan(_club, map_id) if not map_id.is_empty() else {}
	_map_choice(card, repo, map_id)
	var usual := TeamStyle.parse(approach)
	var now := usual if plan.is_empty() else TeamStyle.parse(plan)
	var nature: Dictionary = ManagerDecisions.squad_natures(repo).get(_club, TeamStyle.neutral())
	var verdict := UIFactory.label("", &"AccentLabel", true)
	var cost := UIFactory.label("", &"MutedLabel", true)
	var words: Dictionary[StringName, Label] = {}
	var show_choice := func() -> void:
		var wanted := chosen_style()
		for part: StringName in TeamStyle.PARTS:
			words[part].text = TeamStyle.word(part, float(wanted[part]))
		verdict.text = "%s. %s." % [TeamStyle.describe(wanted), TeamStyle.suits_word(TeamStyle.suits(wanted, nature))]
		var change := TeamStyle.distance(now, wanted)
		if not map_id.is_empty():
			var apart := TeamStyle.distance(usual, wanted)
			cost.text = "As the team plays everywhere." if apart < 0.5 else \
				"This differs from the system they drill. They hold on to about %d%% of it here, and to more the better they know the map." % roundi(ManagerDecisions.kept_after(apart) * 100.0)
			apply_button.disabled = change < 0.5 or not own
			return
		cost.text = "As the team plays now." if change < 0.5 else \
			"The squad would forget about %d%% of the system it knows and have to work on it again." % roundi((1.0 - ManagerDecisions.kept_after(change)) * 100.0)
		apply_button.disabled = change < 0.5 or not own
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override(&"h_separation", 18)
	card.add_child(grid)
	for part: StringName in TeamStyle.PARTS:
		grid.add_child(UIFactory.label(TeamStyle.NAMES[part]))
		var slider := HSlider.new()
		slider.max_value = 100
		slider.step = 1
		slider.value = float(now[part])
		slider.editable = own
		slider.custom_minimum_size.x = 340
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(slider)
		sliders[part] = slider
		words[part] = UIFactory.label("")
		words[part].custom_minimum_size.x = 190
		grid.add_child(words[part])
		grid.add_child(UIFactory.label("The players: %s" % TeamStyle.word(part, float(nature[part])).to_lower(), &"MutedLabel"))
		slider.value_changed.connect(func(_value: float) -> void: show_choice.call())
	card.add_child(verdict)
	card.add_child(cost)
	apply_button = UIFactory.button("Play this way" if map_id.is_empty() else "Play this way on %s" % map_name(map_id), &"AccentButton")
	apply_button.pressed.connect(func() -> void:
		if map_id.is_empty():
			decide(self, status_label, &"style", [chosen_style()])
		else:
			decide(self, status_label, &"map_plan", [map_id, chosen_style()]))
	card.add_child(apply_button)
	if own and not plan.is_empty():
		var back := UIFactory.button("Play the usual way here")
		back.pressed.connect(func() -> void: decide(self, status_label, &"map_plan", [map_id, {}]))
		card.add_child(back)
	card.add_child(UIFactory.label("Pace is how quickly the team acts, risk how much it gambles with its money and its lives, structure how much is rehearsed. Players do better in a style that suits them.",
		&"MutedLabel", true))
	show_choice.call()


## Which map the sliders are about: every map, or one with a plan of its own (marked).
func _map_choice(card: VBoxContainer, repo: CareerRepository, map_id: String) -> void:
	var row := UIFactory.hbox(8)
	card.add_child(row)
	var choices: Array[String] = [""]
	choices.append_array(repo.map_pool())
	for choice: String in choices:
		var text := "Every map" if choice.is_empty() else map_name(choice)
		if not choice.is_empty() and not repo.manager.map_plan(_club, choice).is_empty():
			text += " •"
		var button := UIFactory.button(text, &"AccentButton" if choice == map_id else &"")
		button.pressed.connect(func() -> void: go(&"squad", {"map": choice}))
		row.add_child(button)


func chosen_style() -> Dictionary:
	var style: Dictionary = {}
	for part: StringName in TeamStyle.PARTS:
		style[part] = sliders[part].value
	return style
