class_name CareerMyManagerPage
extends CareerPage
## Where a professional stands with whoever leads their team ([OwnManager]): what the manager said last, the goal
## they set, what they see in the player, and what the player can ask them for.

const ASKS: Dictionary[String, Array] = {
	OwnManager.PLACE: ["A place in the team", "Ask to start"],
	OwnManager.PAY: ["Better pay", "Ask for a raise"],
	OwnManager.ROLE: ["Another role", "Ask for this role"],
	OwnManager.LOAN: ["A loan", "Ask to go on loan"],
	OwnManager.LEAVE: ["A move", "Ask to leave"],
}

var insist_box: CheckBox
var role_option: OptionButton
var ask_buttons: Dictionary[String, Button] = {}
var _status: Label


func get_page_title() -> String:
	return "My Manager"


func build_page() -> void:
	if add_no_career_notice():
		return
	var repo := career().repo
	var player_id := career().human_player_id
	var contract := repo.active_contract(player_id)
	if contract == null:
		var card := UIFactory.card(self, "No manager yet")
		card.add_child(UIFactory.label("You are a free agent. Once a club signs you, this is where you see what your manager thinks of you and ask them for things.", &"MutedLabel", true))
		card.add_child(link("Find a match", &"matchmaking", {}))
		return
	var now := OwnManager.picture(repo, player_id)
	if now.is_empty() or bool((now["leader"] as Dictionary)["is_human"]):
		var card := UIFactory.card(self, repo.get_organisation(contract.organisation_id).name)
		card.add_child(UIFactory.label(OwnManager.not_now(repo, player_id, OwnManager.PLACE, now), &"MutedLabel", true))
		return
	_leader(repo, now)
	goal_card(self, repo, player_id)
	var row := add_row()
	_seen(UIFactory.card(row, "What they see in you"), repo, now)
	_place(UIFactory.card(row, "Your place"), now)
	_asks(repo, player_id, now)


## The goal a player was set and how it is going (nothing without one).
static func goal_card(page: CareerPage, repo: CareerRepository, player_id: String) -> void:
	var going := OwnManager.progress(repo, player_id, repo.standing.of(player_id))
	if going.is_empty():
		return
	var card := UIFactory.card(page, "Your manager's goal", true)
	card.add_child(UIFactory.label("%s by %s" % [going["text"], GameDate.format(int(going["due_day"]))], &"MatchName", true))
	card.add_child(UIFactory.label("At stake: %s. So far: %s." % [OwnManager.STAKES[str(going["stake"])], going["done"]], &"AccentLabel", true))
	card.add_child(UIFactory.label("Drills and scrims you finish count." if str(going["goal"]) == OwnManager.WORK
		else "Every map you play counts, matchmaking included.", &"MutedLabel", true))


func _leader(repo: CareerRepository, now: Dictionary) -> void:
	var leader := now["leader"] as Dictionary
	var standing := now["standing"] as Dictionary
	var card := UIFactory.card(self, "%s%s" % [leader["name"], " (coach, in charge for now)" if bool(leader["caretaker"]) else ""])
	card.add_child(UIFactory.label(OwnManager.word(float(now["opinion"])), &"AccentLabel", true))
	if standing.is_empty():
		card.add_child(UIFactory.label("You have only just met. They will find time for you today.", &"MutedLabel", true))
	elif not str(standing["said"]).is_empty():
		card.add_child(UIFactory.label("\"%s\"" % standing["said"], &"", true))
		card.add_child(UIFactory.label("Said on %s" % GameDate.format(int(standing["said_day"])), &"MutedLabel"))
	var promise: Dictionary = repo.market.promises().get(career().human_player_id, {})
	if not promise.is_empty():
		card.add_child(UIFactory.label("Promised you %s by %s." % [SquadPromises.NAMES[str(promise["kind"])], GameDate.format(int(promise["due_day"]))], &"", true))
	var loan: Dictionary = repo.market.loans().get(career().human_player_id, {})
	if not loan.is_empty():
		card.add_child(UIFactory.label("You are on loan from %s until %s." % [loan["parent_name"], GameDate.format(int(loan["until_day"]))], &"", true))
	if OwnManager.is_listed(standing, repo.current_day()):
		card.add_child(UIFactory.label("Other clubs know that you may leave.", &"WarningLabel", true))


func _seen(card: VBoxContainer, repo: CareerRepository, now: Dictionary) -> void:
	var form := now["form"] as Dictionary
	var maps := int(form["maps"])
	var held := int(now["held"])
	var bond := float(now["bond"])
	var squad := repo.roster((now["contract"] as CareerRecords.ContractRecord).organisation_id).size()
	UIFactory.key_value_grid(card, [
		PackedStringArray(["Level", "%s of %d in the squad" % [WorldSeasons.ordinal(int(now["place"])), squad]]),
		PackedStringArray(["Form", "No maps in the last %d days" % ManagerDecisions.FORM_DAYS if maps == 0 else "Rating %.2f over %d map%s: %s" % [float(form["rating"]), maps, "" if maps == 1 else "s", _helps(float(now["shown"]))]]),
		PackedStringArray(["Team sessions", "None in the last four weeks" if held == 0 else "You played %d of %d: %s" % [int(now["joined"]), held, _helps(float(now["work"]))]]),
		PackedStringArray(["Between you", "Good" if bond >= 10.0 else ("Strained" if bond <= -10.0 else "Nothing special")]),
	] as Array[PackedStringArray])
	card.add_child(UIFactory.label("Team sessions are the scrims and individual practice in your team's week that you play yourself.", &"MutedLabel", true))


static func _helps(points: float) -> String:
	return "speaks for you" if points >= 0.5 else ("counts against you" if points <= -0.5 else "neither helps nor hurts")


func _place(card: VBoxContainer, now: Dictionary) -> void:
	var bench := (now["contract"] as CareerRecords.ContractRecord).is_substitute
	card.add_child(UIFactory.label("On the bench" if bench else "In the starting five", &"MatchName"))
	var rival := now["rival"] as Dictionary
	if rival.is_empty():
		card.add_child(UIFactory.label("Nobody in the squad competes with you for it.", &"MutedLabel", true))
		return
	var player := rival["player"] as CareerRecords.PlayerRecord
	var lead := float(now["worth"]) - float(now["rival_worth"])
	card.add_child(player_link(player.id, player.nickname))
	var how := "about level with you" if absf(lead) < 1.0 else ("%s behind you" % _far(lead) if lead > 0.0 else "%s ahead of you" % _far(lead))
	card.add_child(UIFactory.label("%s, and your manager sees them %s." % ["Has the place you want" if bench else "Is next in line for your place", how], &"", true))
	if not bench and float(now["worth"]) > float(now["lowest"]):
		card.add_child(UIFactory.label("Someone else in the five is easier to replace than you.", &"", true))
	card.add_child(UIFactory.label("You are told before you lose your place, with a goal and a day." if not bench
		else "Play better than them for long enough and the place is yours. Asking can speed it up.", &"MutedLabel", true))


static func _far(points: float) -> String:
	return "far" if absf(points) >= 5.0 else "a little"


func _asks(repo: CareerRepository, player_id: String, now: Dictionary) -> void:
	var card := UIFactory.card(self, "Ask for something")
	card.add_child(UIFactory.label("What you hear depends on who they are, on how you stand with them, and on how often you have asked.", &"MutedLabel", true))
	insist_box = CheckBox.new()
	insist_box.text = "Insist"
	insist_box.tooltip_text = "Helps when they are happy with you. It always costs you some goodwill."
	card.add_child(insist_box)
	_status = UIFactory.label("", &"WarningLabel", true)
	for topic: String in ASKS:
		var row := UIFactory.hbox(12)
		var title := UIFactory.label(str(ASKS[topic][0]))
		title.custom_minimum_size.x = 190
		row.add_child(title)
		var problem := OwnManager.not_now(repo, player_id, topic, now)
		if topic == OwnManager.ROLE and problem.is_empty():
			role_option = OptionButton.new()
			for role: StringName in CareerCatalog.ROLES:
				if role != (now["contract"] as CareerRecords.ContractRecord).role:
					role_option.add_item(CareerCatalog.role_name(role))
					role_option.set_item_metadata(-1, String(role))
			row.add_child(role_option)
		if problem.is_empty():
			var button := UIFactory.button(str(ASKS[topic][1]))
			button.pressed.connect(func() -> void: decide(self, _status, &"ask_manager", [topic,
				str(role_option.get_selected_metadata()) if topic == OwnManager.ROLE else "", insist_box.button_pressed]))
			ask_buttons[topic] = button
			row.add_child(button)
		else:
			var reason := UIFactory.label(problem, &"MutedLabel", true)
			reason.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(reason)
		card.add_child(row)
	card.add_child(_status)
