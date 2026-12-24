class_name CareerBoardroomPage
extends CareerPage
## The club's business as its manager sees it: the owner, what can be asked of them ([Boardroom]), the budgets, the facilities and the
## money month by month. Somebody who owns the club decides all of it here.

const STEPS: Array[int] = [100, 500, 2000]
const SHOWN: int = 6
const CHART_MONTHS: int = 12
const FACILITY_USE: Dictionary[String, String] = {"training_level": "what sessions teach", "analysis_level": "how well opponents are studied", "wellbeing_level": "how fast tired and injured players recover",
	"youth_level": "how many amateurs train here and how fast they learn"}

var ask_buttons: Dictionary[String, Button] = {}
var build_buttons: Dictionary[String, Button] = {}
var shift_buttons: Array[Button] = []
var transfer_box: SpinBox
var wage_box: SpinBox
var chart: MoneyChart
var _club: String
var _status: Label


func get_page_title() -> String:
	return "Boardroom"


func build_page() -> void:
	if add_no_career_notice():
		return
	var session := career()
	var repo := session.repo
	_club = session.club_id()
	if _club.is_empty() or not session.is_manager():
		var none := UIFactory.card(self, "No club")
		none.add_child(UIFactory.label("You are between jobs.", &"MutedLabel", true))
		none.add_child(link("My Career", &"manager_career", {}))
		return
	_status = UIFactory.label("", &"WarningLabel", true)
	add_child(_status)
	var now := Boardroom.situation(repo, _club)
	var mine := repo.manager.owner_of(_club) == session.human_manager_id
	var row := add_row()
	_owner(UIFactory.card(row, "Your club" if mine else str((now["club"] as Dictionary).get("owner_name", "The owner"))), repo, now, mine)
	_budgets(UIFactory.card(row, "Budgets"), repo, now, mine)
	if not mine:
		_ask(UIFactory.card(self, "Ask for something", true), repo, now)
	_facilities(UIFactory.card(self, "Facilities"), repo, now, mine)
	_money(UIFactory.card(self, "Money, month by month"), repo)
	if not mine:
		_meetings(repo)


func _owner(card: VBoxContainer, repo: CareerRepository, now: Dictionary, mine: bool) -> void:
	var place := repo.circuit.position_of(_club)
	var rows: Array[PackedStringArray] = []
	if not mine:
		var club: Dictionary = now["club"]
		rows.append(PackedStringArray(["Kind of owner", str(club.get("owner_kind", "")).capitalize()]))
		rows.append(PackedStringArray(["Ambition", _much(int(club.get("ambition", 10)))]))
		rows.append(PackedStringArray(["Patience", _much(int(club.get("patience", 10)))]))
		rows.append(PackedStringArray(["Your position", JobSecurity.position(repo, _club, float(repo.management.approach(_club).get("trust", JobSecurity.ORDINARY)))]))
	rows.append(PackedStringArray(["The aim", "%s in the world or better" % WorldSeasons.ordinal(int(now["target"]))]))
	rows.append(PackedStringArray(["Now", WorldSeasons.ordinal(place) if place > 0 else "Unranked"]))
	UIFactory.key_value_grid(card, rows)


static func _much(value: int) -> String:
	return "Very high" if value >= 16 else ("High" if value >= 12 else ("Ordinary" if value >= 8 else "Low"))


func _budgets(card: VBoxContainer, repo: CareerRepository, now: Dictionary, mine: bool) -> void:
	UIFactory.key_value_grid(card, [PackedStringArray(["In the bank", CareerCatalog.format_money(int(now["funds"]))]),
		PackedStringArray(["Left for transfers", CareerCatalog.format_money(int(now["transfer_budget"]))]),
		PackedStringArray(["Player wages", "%s of %s a month" % [CareerCatalog.format_money(int(now["bill"])), CareerCatalog.format_money(int(now["wage_budget"]))]])] as Array[PackedStringArray])
	if not bool(now["planned"]):
		return
	if mine:
		transfer_box = _amount(card, "For transfers", int(now["transfer_budget"]), 1000)
		wage_box = _amount(card, "For player wages a month", int(now["wage_budget"]), 50)
		var keep := UIFactory.button("Set the budgets")
		keep.pressed.connect(func() -> void: decide(self, _status, &"own_budgets", [roundi(transfer_box.value), roundi(wage_box.value)]))
		card.add_child(keep)
		return
	card.add_child(UIFactory.label("Move money between the two: a month's wages cost a year of them in transfer money.", &"MutedLabel", true))
	for sign: int in [1, -1]:
		var row := UIFactory.hbox(8)
		card.add_child(row)
		var name := UIFactory.label("More for wages" if sign > 0 else "More for transfers")
		name.custom_minimum_size.x = 150
		row.add_child(name)
		for step: int in STEPS:
			var button := UIFactory.button("+%s" % CareerCatalog.format_money(step if sign > 0 else step * Boardroom.MONTHS))
			button.disabled = int(now["transfer_budget"]) < step * Boardroom.MONTHS if sign > 0 else int(now["wage_budget"]) - step < int(now["bill"])
			button.pressed.connect(func() -> void: decide(self, _status, &"shift_budget", [sign * step]))
			row.add_child(button)
			shift_buttons.append(button)


func _amount(card: VBoxContainer, caption: String, value: int, step: int) -> SpinBox:
	var row := UIFactory.hbox(8)
	card.add_child(row)
	var name := UIFactory.label(caption)
	name.custom_minimum_size.x = 200
	row.add_child(name)
	var box := SpinBox.new()
	box.max_value = 100000000
	box.step = step
	box.value = value
	box.prefix = "$"
	row.add_child(box)
	return box


func _ask(card: VBoxContainer, repo: CareerRepository, now: Dictionary) -> void:
	var last := repo.board.last_meeting(_club, career().human_manager_id)
	if not last.is_empty():
		card.add_child(UIFactory.label("%s · %s: %s" % [GameDate.format(int(last["day"])), Boardroom.SAID[str(last["about"])], last["text"]], &"MatchName", true))
	var next := Boardroom.next_meeting(repo, _club)
	if repo.current_day() < next:
		card.add_child(UIFactory.label("The owner has time for you again on %s." % GameDate.format(next), &"MutedLabel", true))
		return
	card.add_child(UIFactory.label("One thing a month. The answer depends on the money there is, on who the owner is and on how far they trust you. Better facilities are asked for below.", &"MutedLabel", true))
	var row := UIFactory.hbox(8)
	card.add_child(row)
	for about: String in [Boardroom.TRANSFERS, Boardroom.WAGES, Boardroom.GOAL]:
		var button := UIFactory.button({Boardroom.TRANSFERS: "More for transfers", Boardroom.WAGES: "More for wages", Boardroom.GOAL: "A goal we can reach"}[about] as String)
		button.disabled = not bool(now["planned"])
		button.pressed.connect(func() -> void: decide(self, _status, &"ask_owner", [about, ""]))
		row.add_child(button)
		ask_buttons[about] = button


func _facilities(card: VBoxContainer, repo: CareerRepository, now: Dictionary, mine: bool) -> void:
	var work := repo.board.work_at(_club)
	if not work.is_empty():
		card.add_child(UIFactory.label("Being improved: %s, ready on %s." % [ClubBoard.FACILITY_NAMES[str(work["facility"])], GameDate.format(int(work["done_day"]))], &"AccentLabel", true))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override(&"h_separation", 24)
	grid.add_theme_constant_override(&"v_separation", 8)
	card.add_child(grid)
	for header: String in ["What", "Now", "Decides", "One better costs", ""]:
		grid.add_child(UIFactory.label(header.to_upper(), &"SectionLabel"))
	var may_ask := mine or repo.current_day() >= Boardroom.next_meeting(repo, _club)
	for facility: String in BoardroomStore.FACILITIES:
		var level := int((now["club"] as Dictionary).get(facility, 1))
		grid.add_child(UIFactory.label(ClubBoard.FACILITY_NAMES[facility].capitalize()))
		grid.add_child(UIFactory.label("%s (%d)" % [StaffCatalog.level_word(level), level]))
		grid.add_child(UIFactory.label(FACILITY_USE[facility], &"MutedLabel"))
		grid.add_child(UIFactory.label(CareerCatalog.format_money(ClubBoard.build_cost(level + 1)) if level < Boardroom.LAST_LEVEL else "—"))
		var button := UIFactory.button("Improve" if mine else "Ask for it")
		button.disabled = not work.is_empty() or level >= Boardroom.LAST_LEVEL or not may_ask or not bool(now["planned"])
		if mine:
			button.pressed.connect(func() -> void: decide(self, _status, &"build", [facility]))
		else:
			button.pressed.connect(func() -> void: decide(self, _status, &"ask_owner", [Boardroom.BUILD, facility]))
		grid.add_child(button)
		build_buttons[facility] = button
	card.add_child(UIFactory.label("Better facilities also cost more every month: %s now." % CareerCatalog.format_money(ClubBoard.upkeep(now["club"] as Dictionary)), &"MutedLabel", true))


func _money(card: VBoxContainer, repo: CareerRepository) -> void:
	var months := repo.board.months(_club, repo.current_day(), CHART_MONTHS)
	chart = MoneyChart.new(months)
	card.add_child(chart)
	var came := 0
	var went := 0
	for month: Dictionary in months:
		came += int(month["came"])
		went += int(month["went"])
	card.add_child(UIFactory.label("Blue came in, orange went out. Over these months: %s in, %s out." % [CareerCatalog.format_money(came), CareerCatalog.format_money(went)], &"MutedLabel", true))
	card.add_child(link("Every movement and your sponsors", &"team", {"org_id": _club, "tab": "finances"}))


func _meetings(repo: CareerRepository) -> void:
	var rows: Array[PackedStringArray] = []
	for meeting: Dictionary in repo.board.meetings(_club, career().human_manager_id, SHOWN):
		rows.append(PackedStringArray([GameDate.format(int(meeting["day"])), Boardroom.SAID[str(meeting["about"])], "Yes" if int(meeting["granted"]) == 1 else "No", str(meeting["text"])]))
	if rows.size() > 1:
		UIFactory.table(UIFactory.card(self, "What you have asked for"), PackedStringArray(["Date", "About", "Answer", "The owner said"]), rows)
