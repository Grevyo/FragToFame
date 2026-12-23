class_name CareerTransfersPage
extends CareerPage
## Transfers and contracts in a Manager Career: open talks and bids, what the owner allows, the squad's
## contracts, the academy's best, and the players the staff were asked to watch.

const SHOWN_FINISHED: int = 8

var status_label: Label

var _club: String = ""


func get_page_title() -> String:
	return "Transfers & Contracts"


func build_page() -> void:
	if add_no_career_notice():
		return
	_club = career().club_id()
	if _club.is_empty():
		var card := UIFactory.card(self, "No club")
		card.add_child(UIFactory.label("You are between jobs.", &"MutedLabel", true))
		card.add_child(link("Free jobs", &"manager_career", {}))
		return
	var repo := career().repo
	status_label = UIFactory.label("", &"WarningLabel", true)
	add_child(status_label)
	for deal: Dictionary in repo.deals.open(_club):
		talk_card(self, repo, deal)
	_budget(repo)
	_contracts(repo)
	_academy(repo)
	_watched(repo)
	_finished(repo)


func _budget(repo: CareerRepository) -> void:
	var card := UIFactory.card(self, "What you can spend")
	var plan := repo.board.plan(_club)
	var rows: Array[PackedStringArray] = [
		PackedStringArray(["In the bank", CareerCatalog.format_money(repo.organisation_balance(_club))])]
	if not plan.is_empty():
		rows.append(PackedStringArray(["Left for transfers", CareerCatalog.format_money(int(plan["transfer_budget"]))]))
		rows.append(PackedStringArray(["Player wages", "%s of %s a month" % [CareerCatalog.format_money(repo.wage_bill(_club)), CareerCatalog.format_money(int(plan["wage_budget"]))]]))
	rows.append(PackedStringArray(["Squad", "%d of %d places" % [repo.roster(_club).size(), WorldMarket.MAX_SQUAD]]))
	UIFactory.key_value_grid(card, rows)
	var row := UIFactory.hbox(8)
	card.add_child(row)
	row.add_child(link("Find players", &"players", {}))
	row.add_child(UIFactory.label("·", &"MutedLabel"))
	row.add_child(link("What your staff know", &"team", {"org_id": _club, "tab": "scouting"}))


func _contracts(repo: CareerRepository) -> void:
	var card := UIFactory.card(self, "Your players' contracts")
	var today := repo.current_day()
	var talks := repo.manager.runs(_club, HumanManager.CONTRACTS)
	var trades := repo.manager.runs(_club, HumanManager.TRANSFERS)
	var loans := repo.market.loans()
	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override(&"h_separation", 18)
	grid.add_theme_constant_override(&"v_separation", 8)
	card.add_child(grid)
	for header: String in ["Player", "Rating", "Age", "Salary", "Until", "About staying", ""]:
		grid.add_child(UIFactory.label(header.to_upper(), &"SectionLabel"))
	for member: Dictionary in repo.roster(_club):
		var player := member["player"] as CareerRecords.PlayerRecord
		var contract := member["contract"] as CareerRecords.ContractRecord
		grid.add_child(player_link(player.id, player.nickname))
		grid.add_child(UIFactory.label(str(int(member["rating"]))))
		grid.add_child(UIFactory.label(str(player.age(today))))
		grid.add_child(UIFactory.label(CareerCatalog.format_money(contract.monthly_salary)))
		grid.add_child(UIFactory.label(GameDate.format(contract.end_day), &"WarningLabel" if contract.end_day - today <= ManagerDeals.WARN_DAYS else &""))
		if loans.has(player.id):
			grid.add_child(UIFactory.label("On loan here", &"MutedLabel"))
			grid.add_child(UIFactory.label(""))
			continue
		grid.add_child(UIFactory.label(ManagerDeals.interest_word(ManagerDeals.interest(repo, player.id, _club))))
		var actions := UIFactory.hbox(8)
		grid.add_child(actions)
		if talks:
			if contract.end_day - today <= ManagerDeals.RENEW_FROM:
				_action(actions, "New contract", func() -> String: return ManagerDeals.open_renewal(repo, _club, player.id))
			_release_button(actions, repo, player, contract, today)
		if trades and contract.is_substitute and player.age(today) <= Loans.OLDEST:
			_action(actions, "Find a loan", func() -> String: return ManagerDeals.lend(repo, _club, player.id))
	if not talks or not trades:
		card.add_child(UIFactory.label("Your staff decide what is not shown here. You can take it back under My Career.", &"MutedLabel", true))


func _release_button(actions: Control, repo: CareerRepository, player: CareerRecords.PlayerRecord, contract: CareerRecords.ContractRecord, today: int) -> void:
	var sure := ConfirmationDialog.new()
	sure.dialog_text = "Release %s today? Paying off the contract costs %s." % [player.nickname, CareerCatalog.format_money(ManagerDeals.release_cost(contract, today))]
	sure.confirmed.connect(func() -> void: _done(ManagerDeals.release(repo, _club, player.id)))
	add_child(sure)
	var button := UIFactory.button("Release")
	button.pressed.connect(func() -> void: sure.popup_centered())
	actions.add_child(button)


func _academy(repo: CareerRepository) -> void:
	if not repo.manager.runs(_club, HumanManager.TRANSFERS):
		return
	var today := repo.current_day()
	var grown: Array[Dictionary] = repo.board.academy(_club).filter(func(member: Dictionary) -> bool:
		return GameDate.age(int(member["birth_day"]), today) >= WorldRookies.MIN_AGE)
	if grown.is_empty():
		return
	var card := UIFactory.card(self, "Old enough to turn professional")
	for member: Dictionary in grown:
		var row := UIFactory.hbox(10)
		card.add_child(row)
		var age := GameDate.age(int(member["birth_day"]), today)
		var text := UIFactory.label("%s · %s · %d · rating %d%s" % [member["nickname"], CareerCatalog.role_name(StringName(str(member["role"]))), age,
			int(member["believed"]), " · leaves the academy soon" if age >= Academies.LAST_AGE else ""])
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		_action(row, "Sign as a substitute", func() -> String: return Academies.promote(repo, _club, str(member["id"])))


func _watched(repo: CareerRepository) -> void:
	var card := UIFactory.card(self, "Players you asked your staff to watch")
	var reports: Dictionary = repo.market.reports().get(_club, {})
	var rows: Array[Array] = []
	for player_id: String in repo.deals.watched(_club):
		var player := repo.get_player(player_id)
		var contract := repo.active_contract(player_id)
		var report: Dictionary = reports.get(player_id, {})
		rows.append([cell_player(player_id, player.nickname), CareerCatalog.role_name(player.preferred_role), str(player.age(repo.current_day())),
			"Free agent" if contract == null else cell_team(contract.organisation_id, repo.get_organisation(contract.organisation_id).name),
			str(repo.perceived_rating(player_id)), "—" if report.is_empty() else str(roundi(float(report["estimate"]))),
			"Not seen yet" if report.is_empty() else ClubKnowledge.sure_word(float(report["confidence"]))])
	if rows.is_empty():
		card.add_child(UIFactory.label("Nobody. Open a player's page to have them watched.", &"MutedLabel", true))
		return
	link_table(card, PackedStringArray(["Player", "Role", "Age", "Club", "The world says", "Your staff say", "How sure"]), rows)


func _finished(repo: CareerRepository) -> void:
	var rows: Array[Array] = []
	for deal: Dictionary in repo.deals.finished(_club, SHOWN_FINISHED):
		rows.append([GameDate.format(int(deal["answer_day"])), cell_player(str(deal["player_id"]), str(deal["nickname"])),
			{"buy": "Signing", "sell": "Sale", "renew": "New contract"}[str(deal["kind"])], "Agreed" if str(deal["stage"]) == "done" else "Broke down", str(deal["note"])])
	if not rows.is_empty():
		link_table(UIFactory.card(self, "Recent talks"), PackedStringArray(["Date", "Player", "About", "Result", ""]), rows)


func _action(parent: Control, text: String, act: Callable) -> void:
	var button := UIFactory.button(text)
	button.pressed.connect(func() -> void: _done(str(act.call())))
	parent.add_child(button)


func _done(problem: String) -> void:
	if problem.is_empty():
		refresh()
	else:
		status_label.text = problem


# --- Shared with the player page --------------------------------------------------------------

## Whether an open deal waits for the manager rather than for the other side.
static func needs_answer(deal: Dictionary) -> bool:
	return str(deal["stage"]) != "bid"


## Open talks about one player, with what the manager can do next.
static func talk_card(page: CareerPage, repo: CareerRepository, deal: Dictionary) -> void:
	var id := str(deal["id"])
	var stage := str(deal["stage"])
	var fee := CareerCatalog.format_money(int(deal["fee"]))
	var title: String = {"bid": "Your bid for %s", "counter": "Your bid for %s", "terms": "Talks with %s", "offered": "A bid for %s"}[stage]
	var card := UIFactory.card(page, title % deal["nickname"])
	card.add_child(page.player_link(str(deal["player_id"]), "%s's page" % deal["nickname"]))
	var status := UIFactory.label("", &"WarningLabel", true)
	var row := UIFactory.hbox(8)
	match stage:
		"bid":
			card.add_child(UIFactory.label("%s are thinking about %s. They answer in a few days." % [deal["other_name"], fee], &"", true))
		"counter":
			card.add_child(UIFactory.label("%s want %s." % [deal["other_name"], fee], &"", true))
			_button(row, "Pay it", &"AccentButton", func() -> void: _finish(page, status, ManagerDeals.meet_price(repo, id)))
		"terms":
			_terms(page, card, repo, deal, row, status)
		"offered":
			card.add_child(UIFactory.label("%s offer %s." % [deal["other_name"], fee], &"", true))
			_button(row, "Accept", &"AccentButton", func() -> void: _show(page, status, ManagerDeals.answer_bid(repo, id, true), true))
			_button(row, "Turn down", &"", func() -> void: _show(page, status, ManagerDeals.answer_bid(repo, id, false), true))
			if int(deal["tries"]) == 0:
				var more := _amount(row, roundi(int(deal["fee"]) * 1.2 / 1000.0) * 1000, 1000)
				_button(row, "Ask for this", &"", func() -> void: _show(page, status, ManagerDeals.ask_more(repo, id, roundi(more.value)), true))
	if stage != "offered":
		_button(row, "Break off", &"", func() -> void: _finish(page, status, ManagerDeals.break_off(repo, id)))
	card.add_child(row)
	card.add_child(status)
	card.add_child(UIFactory.label("Open until %s." % GameDate.format(int(deal["expires_day"])), &"MutedLabel", true))


static func _terms(page: CareerPage, card: VBoxContainer, repo: CareerRepository, deal: Dictionary, row: HBoxContainer, status: Label) -> void:
	var player_id := str(deal["player_id"])
	var org_id := str(deal["organisation_id"])
	var contract := repo.active_contract(player_id)
	var about: PackedStringArray = [ManagerDeals.interest_word(ManagerDeals.interest(repo, player_id, org_id))]
	if contract != null:
		about.append("earns %s a month until %s" % [CareerCatalog.format_money(contract.monthly_salary), GameDate.format(contract.end_day)])
	if int(deal["fee"]) > 0:
		about.append("agreed fee %s" % CareerCatalog.format_money(int(deal["fee"])))
	about.append("%d more offer%s before they walk away" % [ManagerDeals.PATIENCE - int(deal["tries"]), "" if ManagerDeals.PATIENCE - int(deal["tries"]) == 1 else "s"])
	card.add_child(UIFactory.label(" · ".join(about), &"MutedLabel", true))
	var usual := WorldMarket.salary_for(repo.get_organisation(org_id).tier, repo.perceived_rating(player_id))
	row.add_child(UIFactory.label("Salary a month", &"MutedLabel"))
	var salary := _amount(row, usual if contract == null else maxi(usual, contract.monthly_salary), 50)
	var years := OptionButton.new()
	for count: int in range(WorldMarket.MIN_YEARS, WorldMarket.MAX_YEARS + 1):
		years.add_item("%d year%s" % [count, "" if count == 1 else "s"])
	years.select(mini(1, years.item_count - 1))
	row.add_child(years)
	var promise := OptionButton.new()
	var kinds: Array[String] = ManagerDeals.PROMISE_WORTH.keys()
	for kind: String in kinds:
		promise.add_item("No promise" if kind.is_empty() else "Promise %s" % SquadPromises.NAMES[kind])
	row.add_child(promise)
	_button(row, "Offer", &"AccentButton", func() -> void:
		_show(page, status, ManagerDeals.offer_terms(repo, str(deal["id"]), roundi(salary.value), WorldMarket.MIN_YEARS + years.selected, kinds[promise.selected]), false))
	card.add_child(UIFactory.label("A promise counts: a player who does not play as promised is let down and may want to leave.", &"MutedLabel", true))


## What a manager can do about a player who is not theirs.
static func approach_card(page: CareerPage, repo: CareerRepository, org_id: String, player: CareerRecords.PlayerRecord) -> void:
	var deal := repo.deals.open_for(org_id, player.id)
	if not deal.is_empty():
		talk_card(page, repo, deal)
		return
	var contract := repo.active_contract(player.id)
	if (contract != null and contract.organisation_id == org_id) or player.is_human or player.status != "active":
		return
	var card := UIFactory.card(page, "Sign them")
	var status := UIFactory.label("", &"WarningLabel", true)
	card.add_child(UIFactory.label("About joining you: %s." % ManagerDeals.interest_word(ManagerDeals.interest(repo, player.id, org_id)).to_lower(), &"", true))
	var row := UIFactory.hbox(8)
	card.add_child(row)
	if repo.manager.runs(org_id, HumanManager.TRANSFERS):
		if contract == null:
			_button(row, "Open talks", &"AccentButton", func() -> void: _finish(page, status, ManagerDeals.bid(repo, org_id, player.id, 0)))
		else:
			var worth := WorldFinance.transfer_fee(repo.perceived_rating(player.id), player.age(repo.current_day()), contract.end_day - repo.current_day())
			card.add_child(UIFactory.label("Players like this usually go for about %s." % CareerCatalog.format_money(worth), &"MutedLabel", true))
			var fee := _amount(row, worth, 1000)
			_button(row, "Bid", &"AccentButton", func() -> void: _finish(page, status, ManagerDeals.bid(repo, org_id, player.id, roundi(fee.value))))
	var watched := repo.deals.watched(org_id).has(player.id)
	_button(row, "Stop watching" if watched else "Have them watched", &"", func() -> void:
		var ok := repo.deals.unwatch(org_id, player.id) if watched else repo.deals.watch(org_id, player.id, repo.current_day())
		_finish(page, status, "" if ok else "That could not be saved."))
	card.add_child(status)


static func _amount(parent: Control, value: int, step: int) -> SpinBox:
	var box := SpinBox.new()
	box.max_value = 100000000
	box.step = step
	box.value = value
	box.prefix = "$"
	box.custom_minimum_size.x = 150
	parent.add_child(box)
	return box


static func _button(parent: Control, text: String, variation: StringName, act: Callable) -> void:
	var button := UIFactory.button(text, variation)
	button.pressed.connect(act)
	parent.add_child(button)


static func _finish(page: CareerPage, status: Label, problem: String) -> void:
	if problem.is_empty():
		page.refresh()
	else:
		status.text = problem


## Shows an answer. The page is built again when the talks moved on, and says there what happened.
static func _show(page: CareerPage, status: Label, answer: Dictionary, always: bool) -> void:
	status.text = str(answer["message"])
	if bool(answer["ok"]) and (bool(answer["signed"]) or always):
		page.refresh()
