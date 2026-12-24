class_name CareerManagerPage
extends CareerPage
## The manager's own page: who they are, their job and what the owner thinks, what they decide
## themselves, offers, free jobs, and where they have worked.

var status_label: Label


func get_page_title() -> String:
	return "My Career"


func build_page() -> void:
	if add_no_career_notice():
		return
	var session := career()
	var repo := session.repo
	var me := session.manager()
	if me.is_empty():
		add_child(UIFactory.label("This career has no human manager.", &"WarningLabel"))
		return
	status_label = UIFactory.label("", &"WarningLabel", true)
	add_child(status_label)
	offer_cards(self, repo, session.human_manager_id)
	var row := add_row()
	_person(UIFactory.card(row, "%s %s" % [me["first_name"], me["last_name"]]), repo, me)
	_job(UIFactory.card(row, "Your job"), repo, me)
	_duties(UIFactory.card(self, "What you decide"), repo, session.human_manager_id)
	_vacancies(UIFactory.card(self, "Free jobs"), repo, me)
	if repo.manager.owned_by(session.human_manager_id).is_empty():
		_own_club(UIFactory.card(self, "Start your own club"), repo, me)
	_history(UIFactory.card(self, "Where you have worked"), repo, session.human_manager_id)


func _person(card: VBoxContainer, repo: CareerRepository, me: Dictionary) -> void:
	var background: Array = HumanManager.BACKGROUNDS.get(str(repo.manager.profile(str(me["id"])).get("background", "")), HumanManager.BACKGROUNDS["newcomer"])
	UIFactory.key_value_grid(card, [
		PackedStringArray(["Background", str(background[0])]),
		PackedStringArray(["Nationality", CareerCatalog.nation_name(str(me["nation_id"]))]),
		PackedStringArray(["Age", str(GameDate.age(int(me["birth_day"]), repo.current_day()))]),
		PackedStringArray(["Reputation", "%s (%d)" % [CareerCatalog.reputation_label(int(me["reputation"])), int(me["reputation"])]])])
	if me["player_id"] != null:
		card.add_child(UIFactory.label(CareerProfilePage.career_line(repo, str(me["player_id"])), &"MutedLabel", true))
		card.add_child(link("Your playing career", &"player", {"player_id": str(me["player_id"]), "tab": "career"}))
	for award: Dictionary in repo.awards.of_staff(str(me["id"])):
		card.add_child(UIFactory.label("%s · Year %d · %s" % [SeasonAwards.title(str(award["kind"]), ""), int(award["year"]), award["org_name"]], &"AccentLabel", true))
	var known := repo.world.staff_abilities(false).get(str(me["id"]), {}) as Dictionary
	for ability: StringName in StaffCatalog.ABILITIES:
		UIFactory.rating_bar(card, StaffCatalog.ability_name(ability), int(known.get(ability, 0)))
	card.add_child(UIFactory.label("What you know makes your team's sessions better and your word count for more. You learn it by doing the job.", &"MutedLabel", true))


func _job(card: VBoxContainer, repo: CareerRepository, me: Dictionary) -> void:
	if me["contract_id"] == null:
		card.add_child(UIFactory.label("You are between jobs.", &"MutedLabel", true))
		return
	var org_id := str(me["organisation_id"])
	var approach := repo.management.approach(org_id)
	var own := repo.manager.owned_by(str(me["id"])) == org_id
	card.add_child(team_link(org_id, str(me["org_name"])))
	UIFactory.key_value_grid(card, [
		PackedStringArray(["Since", GameDate.format(int(me["start_day"]))]),
		PackedStringArray(["Contract until", "As long as you like" if own else GameDate.format(int(me["end_day"]))]),
		PackedStringArray(["Salary", "%s a month" % CareerCatalog.format_money(int(me["monthly_salary"]))]),
		PackedStringArray(["Your position", JobSecurity.position(repo, org_id, float(approach.get("trust", 0.0)))])])
	card.add_child(UIFactory.label("The club is yours: nobody can dismiss you. If it runs into debt, someone may buy it from you, or it closes." if own else "Every Monday the owner looks at last week's results and what they expected of them. Beating better teams earns trust; losing to weaker ones costs it.",
		&"MutedLabel", true))
	var leave := UIFactory.button("Resign")
	var sure := ConfirmationDialog.new()
	sure.dialog_text = ("You leave %s and someone else takes the club over. Its money and players stay there." if own else "Leave %s today? You will not be paid off.") % me["org_name"]
	sure.confirmed.connect(func() -> void: decide(self, status_label, &"resign"))
	card.add_child(sure)
	leave.pressed.connect(func() -> void: sure.popup_centered())
	card.add_child(leave)


## A club from nothing: the name, and what the manager can raise for it.
func _own_club(card: VBoxContainer, repo: CareerRepository, me: Dictionary) -> void:
	var saved := OwnClub.savings(repo, me)
	card.add_child(UIFactory.label("You start at the bottom with no players and %s: what people will back you with today%s. The better known you are, the more it is.%s" % [
		CareerCatalog.format_money(OwnClub.backing(int(me["reputation"])) + saved), ", and the %s you earned as a player" % CareerCatalog.format_money(saved) if saved > 0 else "",
		"" if me["contract_id"] == null else " You leave your present job for it."], &"MutedLabel", true))
	var form := NewClubForm.new()
	form.choose_region(CareerCatalog.nation_region(str(me["nation_id"])))
	card.add_child(form)
	var begin := UIFactory.button("Start the club", &"AccentButton" if me["contract_id"] == null else &"")
	begin.pressed.connect(func() -> void:
		var club := form.values()
		decide(self, status_label, &"start_club", [club["name"], club["region_id"], club["colour"]]))
	card.add_child(begin)


func _duties(card: VBoxContainer, repo: CareerRepository, staff_id: String) -> void:
	var own := repo.manager.duties(staff_id)
	for duty: String in HumanManager.DUTIES:
		var box := CheckBox.new()
		box.text = HumanManager.DUTY_NAMES[duty]
		box.button_pressed = own.has(duty)
		box.toggled.connect(func(on: bool) -> void: decide(self, status_label, &"duty", [duty, on]))
		card.add_child(box)
	card.add_child(UIFactory.label("What you leave unticked, your staff decide. The owner's budgets hold whoever decides.",
		&"MutedLabel", true))


func _vacancies(card: VBoxContainer, repo: CareerRepository, me: Dictionary) -> void:
	var free := repo.manager.vacancies()
	if free.is_empty():
		card.add_child(UIFactory.label("Every club has a manager at the moment.", &"MutedLabel", true))
		return
	var asked := repo.manager.applications(str(me["id"]))
	for club: Dictionary in free:
		var org_id := str(club["id"])
		if org_id == str(me["organisation_id"]):
			continue
		var row := UIFactory.hbox(10)
		row.add_child(team_link(org_id, str(club["name"])))
		var text := UIFactory.label("%s · %s · reputation %d · %s" % [CareerCatalog.tier_name(int(club["tier"])), CareerCatalog.region_name(str(club["region_id"])),
			int(club["reputation"]), HumanManager.chances_word(me, club)], &"MutedLabel")
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		var button := UIFactory.button("Withdraw" if asked.has(org_id) else "Apply", &"" if asked.has(org_id) else &"AccentButton")
		button.pressed.connect(func() -> void:
			decide(self, status_label, &"withdraw" if asked.has(org_id) else &"apply", [org_id]))
		row.add_child(button)
		card.add_child(row)
	card.add_child(UIFactory.label("Clubs take a week or more to decide.", &"MutedLabel", true))


func _history(card: VBoxContainer, repo: CareerRepository, staff_id: String) -> void:
	var rows: Array[Array] = []
	for contract: Dictionary in repo.world.staff_contracts(staff_id):
		rows.append([GameDate.format(int(contract["start_day"])), "Now" if str(contract["status"]) == "active" else GameDate.format(int(contract["end_day"])),
			cell_team(str(contract["organisation_id"]), str(contract["org_name"]))])
	if rows.is_empty():
		card.add_child(UIFactory.label("Nowhere yet.", &"MutedLabel"))
		return
	link_table(card, PackedStringArray(["From", "Until", "Club"]), rows)



## A card for every offer open to [param staff_id], with the buttons to answer it.
static func offer_cards(page: CareerPage, repo: CareerRepository, staff_id: String) -> void:
	for offer: Dictionary in repo.manager.offers(staff_id):
		var renewal := str(offer["kind"]) == "renewal"
		var card := UIFactory.card(page, "A new contract at %s" % offer["org_name"] if renewal else "%s want you as their manager" % offer["org_name"])
		card.add_child(page.team_link(str(offer["organisation_id"]), "%s · %s" % [offer["org_name"], CareerCatalog.tier_name(int(offer["tier"]))]))
		card.add_child(UIFactory.label("%s a month until %s. Open until %s." % [CareerCatalog.format_money(int(offer["monthly_salary"])),
			GameDate.format(int(offer["end_day"])), GameDate.format(int(offer["expires_day"]))], &"", true))
		var row := UIFactory.hbox(8)
		card.add_child(row)
		var status := UIFactory.label("", &"WarningLabel", true)
		card.add_child(status)
		for choice: Array in [["Accept", true, &"AccentButton"], ["Decline", false, &""]]:
			var button := UIFactory.button(str(choice[0]), choice[2] as StringName)
			button.pressed.connect(func() -> void:
				decide(page, status, &"answer_offer", [str(offer["id"]), bool(choice[1])]))
			row.add_child(button)
