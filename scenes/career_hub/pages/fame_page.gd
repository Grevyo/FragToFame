class_name CareerFamePage
extends CareerPage
## A professional's own name ([OwnFame]): who follows them, what moves the crowd, and the companies that pay to be seen with them.

const WEEKS_SHOWN: int = 8

var stream_button: Button
var deal_buttons: Dictionary[String, Button] = {}


func get_page_title() -> String:
	return "Fans & Sponsors"


func build_page() -> void:
	if add_no_career_notice():
		return
	var repo := career().repo
	var player_id := career().human_player_id
	_offers(repo, player_id)
	var row := add_row()
	_fans(UIFactory.card(row, "Fans"), repo, player_id)
	_stream(UIFactory.card(row, "Your channel"), repo, player_id)
	_deals(UIFactory.card(self, "Personal sponsors"), repo, player_id)


func _fans(card: VBoxContainer, repo: CareerRepository, player_id: String) -> void:
	card.add_child(UIFactory.label(OwnFame.grouped(OwnFame.count(repo, player_id)), &"CardTitleLabel"))
	card.add_child(UIFactory.label("people follow you. Good maps, prizes, a bigger club and a name in the scene bring more; a quiet spell loses some.", &"MutedLabel", true))
	var rows: Array[PackedStringArray] = []
	var history := repo.social.fan_history(player_id, repo.current_day() - WEEKS_SHOWN * 7)
	for index: int in history.size() - 1:
		var change := int(history[index]["fans"]) - int(history[index + 1]["fans"])
		if change != 0:
			rows.append(PackedStringArray([GameDate.format(int(history[index]["day"])), "%s%s · %s" % ["+" if change > 0 else "", OwnFame.grouped(change), history[index]["why"]]]))
	if rows.is_empty():
		card.add_child(UIFactory.label("The count is updated every Monday.", &"MutedLabel", true))
	else:
		UIFactory.key_value_grid(card, rows.slice(0, 8))


func _stream(card: VBoxContainer, repo: CareerRepository, player_id: String) -> void:
	var spent := repo.social.evening(player_id, repo.current_day())
	card.add_child(UIFactory.label("Go live for an evening. More people watch while you play well, and fewer when you are on every night.", &"MutedLabel", true))
	if not spent.is_empty():
		card.add_child(UIFactory.label(str(spent["text"]) if str(spent["kind"]) == OwnEvenings.STREAM else "You already have plans for tonight.", &"", true))
		return
	var status := UIFactory.label("", &"WarningLabel", true)
	stream_button = UIFactory.button(OwnEvenings.NAMES[OwnEvenings.STREAM])
	stream_button.pressed.connect(func() -> void: decide(self, status, &"evening", [OwnEvenings.STREAM]))
	card.add_child(stream_button)
	card.add_child(status)


func _offers(repo: CareerRepository, player_id: String) -> void:
	for deal: Dictionary in repo.social.deals(player_id, "offered"):
		var last := int(deal["made_day"]) + OwnFame.OPEN_DAYS
		if repo.current_day() > last:
			continue
		var card := UIFactory.card(self, "%s want to sponsor you" % deal["name"], true)
		card.add_child(UIFactory.label("%s a month until %s. They want %s." % [CareerCatalog.format_money(int(deal["monthly"])), GameDate.format(int(deal["end_day"])), OwnFame.wants(deal)], &"MatchName", true))
		var status := UIFactory.label("Until %s. A month without what they want pays half; a second one ends the deal." % GameDate.format(last), &"MutedLabel", true)
		var row := UIFactory.hbox(12)
		for action: Array in [["Sign", &"sign_sponsor"], ["No, thanks", &"refuse_sponsor"]]:
			var button := UIFactory.button(str(action[0]))
			button.pressed.connect(func() -> void: decide(self, status, action[1] as StringName, [str(deal["id"])]))
			deal_buttons["%s %s" % [action[1], deal["id"]]] = button
			row.add_child(button)
		card.add_child(row)
		card.add_child(status)


func _deals(card: VBoxContainer, repo: CareerRepository, player_id: String) -> void:
	var running := repo.social.deals(player_id, "active")
	if running.is_empty():
		card.add_child(UIFactory.label("Nobody pays to be seen with you yet. Companies start to look at players with %s fans or more, and turn up on the first of a month." % OwnFame.grouped(OwnFame.NOTICED), &"MutedLabel", true))
	for deal: Dictionary in running:
		card.add_child(UIFactory.label(str(deal["name"]), &"MatchName"))
		var now := OwnFame.going(repo, deal)
		UIFactory.key_value_grid(card, [
			PackedStringArray(["Pays", "%s a month" % CareerCatalog.format_money(int(deal["monthly"]))]),
			PackedStringArray(["Wants", OwnFame.wants(deal)]),
			PackedStringArray(["This month", "%s%s" % [now["text"], " · done" if bool(now["met"]) else ""]]),
			PackedStringArray(["Until", GameDate.format(int(deal["end_day"]))]),
		] as Array[PackedStringArray])
		if int(deal["strikes"]) > 0:
			card.add_child(UIFactory.label("They have been let down once. Another time ends the deal.", &"WarningLabel", true))
