class_name CareerTransfersPage
extends CareerPage
## Transfers and contracts in a Manager Career: open talks and bids, what the owner allows, the squad's
## contracts, the academy's best, and the players the staff were asked to watch.

const SHOWN_FINISHED: int = 8

var status_label: Label
var brief_role: OptionButton
var brief_region: OptionButton
var brief_age: OptionButton
var brief_easy: CheckBox
var brief_button: Button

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
	for deal: Dictionary in repo.deals.asked_of(_club):
		if FriendDeals.between_friends(repo, deal):
			_friends_bid(deal)
	for deal: Dictionary in repo.deals.open(_club):
		talk_card(self, repo, deal)
	_budget(repo)
	_contracts(repo)
	_academy(repo)
	_brief(repo)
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
	row.add_child(link("Budgets and the owner", &"boardroom", {}))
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
		grid.add_child(UIFactory.label(feeling(repo, player.id, _club)))
		var actions := UIFactory.hbox(8)
		grid.add_child(actions)
		if talks:
			if contract.end_day - today <= ManagerDeals.RENEW_FROM:
				_action(actions, "New contract", &"open_renewal", player.id)
			_release_button(actions, repo, player, contract, today)
		if trades and not player.is_human and contract.is_substitute and player.age(today) <= Loans.OLDEST:
			_action(actions, "Find a loan", &"lend", player.id)
	if not talks or not trades:
		card.add_child(UIFactory.label("Your staff decide what is not shown here. You can take it back under My Career.", &"MutedLabel", true))


func _release_button(actions: Control, repo: CareerRepository, player: CareerRecords.PlayerRecord, contract: CareerRecords.ContractRecord, today: int) -> void:
	var sure := ConfirmationDialog.new()
	sure.dialog_text = "Release %s today? Paying off the contract costs %s." % [player.nickname, CareerCatalog.format_money(ManagerDeals.release_cost(contract, today))]
	sure.confirmed.connect(func() -> void: decide(self, status_label, &"release", [player.id]))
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
		_action(row, "Sign as a substitute", &"promote_youth", str(member["id"]))


## What the scouts look for. They name whoever they find in the Inbox on Mondays.
func _brief(repo: CareerRepository) -> void:
	var card := UIFactory.card(self, "What your scouts look for")
	var brief := repo.board.brief(_club)
	card.add_child(UIFactory.label("Scouts, analysts and you yourself watch a few players every week. Say whom to look for, and on Mondays they name the best they have found, once they are sure enough.", &"MutedLabel", true))
	var row := HFlowContainer.new()
	row.add_theme_constant_override(&"h_separation", 10)
	row.add_theme_constant_override(&"v_separation", 10)
	card.add_child(row)
	var roles: Array[String] = [""]
	for role: StringName in CareerCatalog.ROLES:
		roles.append(String(role))
	var regions: Array[String] = [""]
	regions.append_array(CareerCatalog.REGIONS.keys())
	var role_names: Array[String] = ["Any role"]
	for role: String in roles.slice(1):
		role_names.append(CareerCatalog.role_name(StringName(role)))
	var region_names: Array[String] = ["Any region"]
	for region_id: String in regions.slice(1):
		region_names.append(CareerCatalog.region_name(region_id))
	var age_names: Array[String] = ["Any age"]
	for age: int in ScoutBrief.AGES.slice(1):
		age_names.append("%d or younger" % age)
	brief_role = _choice(row, role_names, roles.find(str(brief.get("role", ""))))
	brief_region = _choice(row, region_names, regions.find(str(brief.get("region_id", ""))))
	brief_age = _choice(row, age_names, ScoutBrief.AGES.find(int(brief.get("max_age", 0))))
	brief_easy = CheckBox.new()
	brief_easy.text = "Free agents and ending contracts only"
	brief_easy.button_pressed = int(brief.get("easy", 0)) == 1
	row.add_child(brief_easy)
	brief_button = UIFactory.button("Send them out" if brief.is_empty() else "Change it")
	brief_button.pressed.connect(func() -> void: decide(self, status_label, &"scout_brief", [roles[brief_role.selected], regions[brief_region.selected], ScoutBrief.AGES[brief_age.selected], brief_easy.button_pressed]))
	row.add_child(brief_button)
	if not brief.is_empty():
		var stop := UIFactory.button("Let them choose")
		stop.pressed.connect(func() -> void: decide(self, status_label, &"no_brief"))
		row.add_child(stop)


func _choice(parent: Control, names: Array[String], selected: int) -> OptionButton:
	var option := OptionButton.new()
	for name: String in names:
		option.add_item(name)
	option.select(maxi(selected, 0))
	parent.add_child(option)
	return option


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


## Another human's club wants one of ours: the same answers as to a club of the world.
func _friends_bid(deal: Dictionary) -> void:
	var id := str(deal["id"])
	var card := UIFactory.card(self, "A bid for %s" % deal["nickname"])
	card.add_child(player_link(str(deal["player_id"]), "%s's page" % deal["nickname"]))
	card.add_child(UIFactory.label("%s offer %s." % [deal["org_name"], CareerCatalog.format_money(int(deal["fee"]))], &"", true))
	var status := UIFactory.label("", &"WarningLabel", true)
	var row := UIFactory.hbox(8)
	_answers(self, row, status, deal)
	card.add_child(row)
	card.add_child(status)
	card.add_child(UIFactory.label("A friend manages %s, so you can name your price as often as you like. Open until %s." % [deal["org_name"],
		GameDate.format(int(deal["expires_day"]))], &"MutedLabel", true))


func _finished(repo: CareerRepository) -> void:
	var rows: Array[Array] = []
	for deal: Dictionary in repo.deals.finished(_club, SHOWN_FINISHED):
		rows.append([GameDate.format(int(deal["answer_day"])), cell_player(str(deal["player_id"]), str(deal["nickname"])),
			"Sale" if str(deal["organisation_id"]) != _club else {"buy": "Signing", "sell": "Sale", "renew": "New contract"}[str(deal["kind"])], "Agreed" if str(deal["stage"]) == "done" else "Broke down", str(deal["note"])])
	if not rows.is_empty():
		link_table(UIFactory.card(self, "Recent talks"), PackedStringArray(["Date", "Player", "About", "Result", ""]), rows)


func _action(parent: Control, text: String, action: StringName, about: String) -> void:
	var button := UIFactory.button(text)
	button.pressed.connect(func() -> void: decide(self, status_label, action, [about]))
	parent.add_child(button)


# --- Shared with the player page --------------------------------------------------------------

## Whether an open deal waits for the manager rather than for the other side.
static func needs_answer(deal: Dictionary) -> bool:
	return str(deal["stage"]) != "bid"


## What a player thinks of a club; a friend is asked, not judged.
static func feeling(repo: CareerRepository, player_id: String, org_id: String) -> String:
	return FriendDeals.DECIDES if repo.get_player(player_id).is_human else ManagerDeals.interest_word(ManagerDeals.interest(repo, player_id, org_id))


static func _answers(page: CareerPage, row: HBoxContainer, status: Label, deal: Dictionary) -> void:
	var id := str(deal["id"])
	_button(row, "Accept", &"AccentButton", func() -> void: _talk(page, status, &"answer_bid", [id, true], true))
	_button(row, "Turn down", &"", func() -> void: _talk(page, status, &"answer_bid", [id, false], true))
	if int(deal["tries"]) == 0:
		var more := _amount(row, roundi(int(deal["fee"]) * 1.2 / 1000.0) * 1000, 1000)
		_button(row, "Ask for this", &"", func() -> void: _talk(page, status, &"ask_more", [id, roundi(more.value)], true))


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
			card.add_child(UIFactory.label("%s are thinking about %s. %s" % [deal["other_name"], fee, "Your friend there answers." if FriendDeals.between_friends(repo, deal)
				else "They answer in a few days."], &"", true))
		"counter":
			card.add_child(UIFactory.label("%s want %s." % [deal["other_name"], fee], &"", true))
			_button(row, "Pay it", &"AccentButton", func() -> void: decide(page, status, &"meet_price", [id]))
			if FriendDeals.between_friends(repo, deal):
				var other := _amount(row, int(deal["fee"]), 1000)
				_button(row, "Bid this instead", &"", func() -> void: decide(page, status, &"raise_bid", [id, roundi(other.value)]))
		"terms":
			_terms(page, card, repo, deal, row, status)
		"offered":
			card.add_child(UIFactory.label("%s offer %s." % [deal["other_name"], fee], &"", true))
			_answers(page, row, status, deal)
	if stage != "offered":
		_button(row, "Break off", &"", func() -> void: decide(page, status, &"break_off", [id]))
	card.add_child(row)
	card.add_child(status)
	card.add_child(UIFactory.label("Open until %s." % GameDate.format(int(deal["expires_day"])), &"MutedLabel", true))


static func _terms(page: CareerPage, card: VBoxContainer, repo: CareerRepository, deal: Dictionary, row: HBoxContainer, status: Label) -> void:
	var player_id := str(deal["player_id"])
	var org_id := str(deal["organisation_id"])
	var contract := repo.active_contract(player_id)
	var human := repo.get_player(player_id).is_human
	var about: PackedStringArray = [feeling(repo, player_id, org_id)]
	if contract != null:
		about.append("earns %s a month until %s" % [CareerCatalog.format_money(contract.monthly_salary), GameDate.format(contract.end_day)])
	if int(deal["fee"]) > 0:
		about.append("agreed fee %s" % CareerCatalog.format_money(int(deal["fee"])))
	if not human:
		about.append("%d more offer%s before they walk away" % [ManagerDeals.PATIENCE - int(deal["tries"]), "" if ManagerDeals.PATIENCE - int(deal["tries"]) == 1 else "s"])
	card.add_child(UIFactory.label(" · ".join(about), &"MutedLabel", true))
	if human:
		var waiting := FriendDeals.open_offer(repo, org_id, player_id)
		if not waiting.is_empty() and str(waiting["kind"]) != CareerOffers.KIND_TRIAL:
			card.add_child(UIFactory.label("Your offer of %s a month for %d year%s waits for their answer until %s%s. A new offer replaces it." % [
				CareerCatalog.format_money(int(waiting["monthly_salary"])), int(waiting["years"]), "" if int(waiting["years"]) == 1 else "s",
				GameDate.format(int(waiting["expires_day"])), "; they asked for more" if int(waiting["negotiated"]) == 1 else ""], &"", true))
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
	var worth := Buyouts.value(repo, player_id, repo.current_day(), WorldMarket.MAX_YEARS)
	var clause := OptionButton.new()
	var sums: Array[int] = []
	for times: float in Buyouts.CHOICES:
		sums.append(Buyouts.written(worth, times) if times > 0.0 else 0)
		clause.add_item("Buy-out %s" % CareerCatalog.format_money(sums[-1]) if times > 0.0 else "No buy-out")
	if not human:
		row.add_child(promise)
		row.add_child(clause)
	_button(row, "Offer", &"AccentButton", func() -> void:
		_talk(page, status, &"offer_terms", [str(deal["id"]), roundi(salary.value), WorldMarket.MIN_YEARS + years.selected, "" if human else kinds[promise.selected], 0 if human else sums[clause.selected]], human))
	if human:
		promise.free()
		clause.free()
		return
	card.add_child(UIFactory.label("A promise counts: a player who does not play as promised is let down and may want to leave. A buy-out makes the ambitious ask for less, and lets any club that pays it take them.", &"MutedLabel", true))


## What a manager can do about a player who is not theirs.
static func approach_card(page: CareerPage, repo: CareerRepository, org_id: String, player: CareerRecords.PlayerRecord) -> void:
	var deal := repo.deals.open_for(org_id, player.id)
	if not deal.is_empty():
		talk_card(page, repo, deal)
		return
	var contract := repo.active_contract(player.id)
	if (contract != null and contract.organisation_id == org_id) or player.status != "active":
		return
	var card := UIFactory.card(page, "Sign them")
	var status := UIFactory.label("", &"WarningLabel", true)
	card.add_child(UIFactory.label("About joining you: %s." % feeling(repo, player.id, org_id).to_lower(), &"", true))
	var row := UIFactory.hbox(8)
	card.add_child(row)
	if repo.manager.runs(org_id, HumanManager.TRANSFERS):
		if contract == null:
			_button(row, "Open talks", &"AccentButton", func() -> void: decide(page, status, &"bid", [player.id, 0]))
		else:
			var worth := WorldFinance.transfer_fee(repo.perceived_rating(player.id), player.age(repo.current_day()), contract.end_day - repo.current_day())
			card.add_child(UIFactory.label("Players like this usually go for about %s." % CareerCatalog.format_money(worth), &"MutedLabel", true))
			var buyout := repo.market.buyout_of(player.id)
			if buyout > 0:
				card.add_child(UIFactory.label("There is a buy-out of %s in their contract. Whoever bids that talks to the player at once." % CareerCatalog.format_money(buyout), &"AccentLabel", true))
			var fee := _amount(row, mini(worth, buyout) if buyout > 0 else worth, 1000)
			_button(row, "Bid", &"AccentButton", func() -> void: decide(page, status, &"bid", [player.id, roundi(fee.value)]))
	var watched := repo.deals.watched(org_id).has(player.id)
	_button(row, "Stop watching" if watched else "Have them watched", &"", func() -> void: decide(page, status, &"watch", [player.id, not watched]))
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


## A word in the talks ([constant HumanActions.TALKS]): shows the answer. The page is built again when the
## talks moved on, and says there what happened.
static func _talk(page: CareerPage, status: Label, action: StringName, given: Array, always: bool) -> void:
	var answer: Dictionary = await page.career().act(action, given)
	if not is_instance_valid(page) or not is_instance_valid(status):
		return
	status.text = str(answer["message"])
	if bool(answer["ok"]) and (bool(answer["signed"]) or always):
		page.refresh()
