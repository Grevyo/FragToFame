class_name CareerProfilePage
extends CareerPage

var spending_status: Label


func get_page_title() -> String:
	return "Player Profile"


func build_page() -> void:
	if add_no_career_notice():
		return
	var session := career()
	var me := session.human()
	if me == null:
		add_child(UIFactory.label("This career has no human professional.", &"WarningLabel"))
		return
	PlayerView.build(self, session.repo, me.id, false, me.id)
	var story := UIFactory.card(self, "Your career so far")
	story.add_child(UIFactory.label(career_line(session.repo, me.id), &"MutedLabel", true))
	story.add_child(link("Year by year, prizes and moments", &"player", {"player_id": me.id, "tab": "career"}))
	var training := UIFactory.card(self, "Training")
	training.add_child(UIFactory.label("Train for real on the training ground: drills and scrims you play yourself.", &"MutedLabel", true))
	training.add_child(link("Open the training ground", &"training", {}))
	_build_spending(session, me.id)
	_build_retirement(session)


## A playing career in one line.
static func career_line(repo: CareerRepository, player_id: String) -> String:
	var maps := 0
	var kills := 0
	var clubs: Array[String] = []
	for season: Dictionary in repo.awards.seasons_of(player_id):
		maps += int(season["maps"])
		kills += int(season["kills"])
		if season["org_name"] != null and not clubs.has(str(season["org_name"])):
			clubs.append(str(season["org_name"]))
	if maps == 0:
		return "Your story starts with your first match for a club."
	var titles := 0
	for honour: Dictionary in repo.honours(player_id):
		titles += 1 if int(honour["position"]) == 1 else 0
	clubs.reverse()
	var prizes := repo.awards.of_player(player_id).size()
	return "%d map%s for %s · %d kills · %d title%s · %d prize%s." % [maps, "" if maps == 1 else "s", ", ".join(clubs), kills, titles, "" if titles == 1 else "s", prizes, "" if prizes == 1 else "s"]


## Stop playing and go on as a manager in the same world ([SecondCareer]).
func _build_retirement(session: CareerSession) -> void:
	var card := UIFactory.card(self, "Life after playing")
	card.add_child(UIFactory.label("When you have had enough, become a manager in this world. What people saw in you as a player is what you know as a manager, and part of your name goes with you. You then look for a club or start your own, with the money you earned.",
		&"MutedLabel", true))
	if session.is_guest():
		card.add_child(UIFactory.label("Only possible in your own career.", &"MutedLabel", true))
		return
	var status := UIFactory.label("", &"WarningLabel", true)
	var sure := ConfirmationDialog.new()
	sure.title = "Stop playing?"
	sure.dialog_text = career_line(session.repo, session.human_player_id) + "\n\nYou leave your team today and never play a career match in this world again. A backup of the career is kept."
	sure.ok_button_text = "Become a manager"
	sure.confirmed.connect(func() -> void: status.text = App.become_manager())
	card.add_child(sure)
	var button := UIFactory.button("Retire and become a manager")
	button.pressed.connect(func() -> void: sure.popup_centered(Vector2i(480, 0)))
	card.add_child(button)
	card.add_child(status)


## Your own money: balance, monthly services (hire / cancel) and the bootcamp.
func _build_spending(session: CareerSession, player_id: String) -> void:
	var repo := session.repo
	var card := UIFactory.card(self, "Your money · %s" % CareerCatalog.format_money(repo.player_balance(player_id)))
	card.add_child(UIFactory.label("Earn from salary, season bonuses and amateur wins (%s each). Spending only changes "
		% CareerCatalog.format_money(CareerSpending.AMATEUR_WIN_PRIZE)
		+ "how the career world sees you; it never changes how you aim or move in a match.", &"MutedLabel", true))
	spending_status = UIFactory.label("", &"WarningLabel", true)
	var active := repo.services(player_id)
	for service_id: String in CareerSpending.SERVICES:
		var entry: Array = CareerSpending.SERVICES[service_id]
		var row := UIFactory.hbox(8)
		var caption := UIFactory.label("%s · %s a month · %s" % [entry[0], CareerCatalog.format_money(int(entry[1])), entry[2]], &"", true)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(caption)
		var hired := active.has(service_id)
		var button := UIFactory.button("Cancel" if hired else "Hire", &"" if hired else &"AccentButton")
		button.pressed.connect(func() -> void: spend(service_id, not hired))
		row.add_child(button)
		card.add_child(row)
	var camp := UIFactory.hbox(8)
	var wait := CareerSpending.bootcamp_wait(repo, player_id)
	var camp_text := UIFactory.label("Bootcamp · %s · a week of real sessions you play: every drill and a scrim within %d days. How the week goes shapes what the world thinks of you and how your teammates see you%s" % [
		CareerCatalog.format_money(CareerSpending.BOOTCAMP_COST), CareerSpending.BOOTCAMP_DAYS,
		"" if wait == 0 else " · next one available in %d days" % wait], &"", true)
	camp_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	camp.add_child(camp_text)
	var book := UIFactory.button("Book bootcamp", &"AccentButton")
	book.disabled = wait > 0
	book.pressed.connect(func() -> void: spend(CareerSpending.BOOTCAMP_ID, true))
	camp.add_child(book)
	card.add_child(camp)
	if bool(CareerSpending.bootcamp_state(repo, player_id)["active"]):
		card.add_child(link("Your bootcamp is on: open the training ground", &"training", {}))
	card.add_child(spending_status)


## Hires (or cancels) a service, or books the bootcamp; rebuilds the page. Returns "" or why not.
func spend(item_id: String, buy: bool) -> String:
	var problem := ""
	if item_id == CareerSpending.BOOTCAMP_ID:
		problem = await App.buy_career_bootcamp()
	else:
		problem = (await App.hire_career_service(item_id)) if buy else (await App.cancel_career_service(item_id))
	if not problem.is_empty():
		spending_status.text = problem
		return problem
	if is_queued_for_deletion():
		return ""
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	build_page()
	return ""
