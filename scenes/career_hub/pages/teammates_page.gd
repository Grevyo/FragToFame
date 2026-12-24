class_name CareerTeammatesPage
extends CareerPage
## The people a professional plays with ([OwnEvenings], [DressingRoom]): what one of them wants a word about, who they are and how
## they feel, and what to do together tonight.

const EVENINGS_SHOWN: int = 21

var evening_buttons: Dictionary[String, Button] = {}
var mate_option: OptionButton
var _status: Label


func get_page_title() -> String:
	return "Teammates"


func build_page() -> void:
	if add_no_career_notice():
		return
	var repo := career().repo
	var player_id := career().human_player_id
	var contract := repo.active_contract(player_id)
	if contract == null:
		var card := UIFactory.card(self, "No team yet")
		card.add_child(UIFactory.label("You are a free agent. Once a club signs you, this is where you get to know the people you play with.", &"MutedLabel", true))
		card.add_child(link("Find a match", &"matchmaking", {}))
		return
	moment_card(self, repo, player_id)
	var mates: Array[Dictionary] = repo.roster(contract.organisation_id).filter(func(entry: Dictionary) -> bool:
		return (entry["player"] as CareerRecords.PlayerRecord).id != player_id)
	_tonight(repo, player_id, mates)
	_room(repo, player_id, mates)
	_lately(repo, player_id)


## What a teammate wants to talk about, with the answers (nothing when nobody does).
static func moment_card(page: CareerPage, repo: CareerRepository, player_id: String) -> void:
	var moment := DressingRoom.waiting(repo, player_id)
	if moment.is_empty():
		return
	var card := UIFactory.card(page, "%s wants a word" % moment["mate_name"], true)
	card.add_child(UIFactory.label(str(moment["question"]), &"", true))
	var status := UIFactory.label("Tonight only." if int(moment["expires_day"]) == int(moment["day"]) else "Until %s. How it goes depends on who they are and how you get on." % \
		GameDate.format(int(moment["expires_day"])), &"MutedLabel", true)
	var row := HFlowContainer.new()
	row.add_theme_constant_override(&"h_separation", 12)
	row.add_theme_constant_override(&"v_separation", 8)
	for choice: String in moment["answers"]:
		var button := UIFactory.button(str(moment["answers"][choice]))
		button.pressed.connect(func() -> void: decide(page, status, &"answer_teammate", [int(moment["id"]), choice]))
		row.add_child(button)
	card.add_child(row)
	card.add_child(status)


func _tonight(repo: CareerRepository, player_id: String, mates: Array[Dictionary]) -> void:
	var card := UIFactory.card(self, "Your evening")
	var spent := repo.social.evening(player_id, repo.current_day())
	if not spent.is_empty():
		card.add_child(UIFactory.label(str(spent["text"]), &"", true))
		card.add_child(UIFactory.label("That was today. Tomorrow there is another evening.", &"MutedLabel", true))
		return
	card.add_child(UIFactory.label("One thing an evening. People differ: what one enjoys, another only puts up with, and the night before a match is not for everything. "
		+ "Teammates who like you say yes to matchmaking more often, and a five that gets on is better together when a match is simulated.", &"MutedLabel", true))
	mate_option = OptionButton.new()
	for entry: Dictionary in mates:
		var mate := entry["player"] as CareerRecords.PlayerRecord
		if not mate.is_human:
			mate_option.add_item(mate.nickname)
			mate_option.set_item_metadata(-1, mate.id)
	_status = UIFactory.label("", &"WarningLabel", true)
	var row := HFlowContainer.new()
	row.add_theme_constant_override(&"h_separation", 12)
	row.add_theme_constant_override(&"v_separation", 8)
	if mate_option.item_count > 0:
		row.add_child(mate_option)
		for kind: String in OwnEvenings.WITH_MATE:
			var button := UIFactory.button(OwnEvenings.NAMES[kind])
			button.pressed.connect(func() -> void: decide(self, _status, &"evening", [kind, str(mate_option.get_selected_metadata())]))
			evening_buttons[kind] = button
			row.add_child(button)
	else:
		mate_option.free()
		mate_option = null
	var stream := UIFactory.button(OwnEvenings.NAMES[OwnEvenings.STREAM])
	stream.pressed.connect(func() -> void: decide(self, _status, &"evening", [OwnEvenings.STREAM]))
	evening_buttons[OwnEvenings.STREAM] = stream
	row.add_child(stream)
	card.add_child(row)
	card.add_child(_status)
	if mate_option != null:
		mate_option.item_selected.connect(func(_index: int) -> void: _allow(repo, player_id))
		_allow(repo, player_id)


## Only what is possible with the chosen teammate can be pressed; the tooltip says why not.
func _allow(repo: CareerRepository, player_id: String) -> void:
	for kind: String in OwnEvenings.WITH_MATE:
		var problem := OwnEvenings.problem(repo, player_id, kind, str(mate_option.get_selected_metadata()))
		evening_buttons[kind].disabled = not problem.is_empty()
		evening_buttons[kind].tooltip_text = problem


func _room(repo: CareerRepository, player_id: String, mates: Array[Dictionary]) -> void:
	var card := UIFactory.card(self, "The dressing room")
	if mates.is_empty():
		card.add_child(UIFactory.label("Nobody else is here yet.", &"MutedLabel"))
		return
	for entry: Dictionary in mates:
		var mate := entry["player"] as CareerRecords.PlayerRecord
		var contract := entry["contract"] as CareerRecords.ContractRecord
		var row := UIFactory.hbox(12)
		var name := player_link(mate.id, mate.nickname)
		name.custom_minimum_size.x = 170
		row.add_child(name)
		var about := UIFactory.vbox(2)
		about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		about.add_child(UIFactory.label("%s%s · %d" % [CareerCatalog.role_name(contract.role), ", on the bench" if contract.is_substitute else "", GameDate.age(mate.birth_day, repo.current_day())], &"MutedLabel", true))
		if mate.is_human:
			about.add_child(UIFactory.label("Plays in this career like you.", &"", true))
		else:
			var person := repo.person(mate.id)
			if not person.is_empty():
				about.add_child(UIFactory.label("%s. %s." % [_sentence(", ".join(PersonVoice.descriptors(person))),
					PersonVoice.mood_word(int(person["happiness"]), int(person["wants_move"]) == 1)], &"", true))
		row.add_child(about)
		var bond := repo.relationship(player_id, mate.id)
		row.add_child(UIFactory.label(PersonVoice.bond_word(bond), &"AccentLabel" if bond >= CareerPeople.FRIEND_LEVEL else (&"WarningLabel" if bond <= OwnEvenings.STRAINED else &"")))
		card.add_child(row)


func _lately(repo: CareerRepository, player_id: String) -> void:
	var told: Array[Dictionary] = []
	told.append_array(repo.social.evenings(player_id, repo.current_day() - EVENINGS_SHOWN))
	told.append_array(repo.social.past_moments(player_id, 6))
	told.sort_custom(func(first: Dictionary, second: Dictionary) -> bool: return int(first["day"]) > int(second["day"]))
	if told.is_empty():
		return
	var card := UIFactory.card(self, "Lately")
	for entry: Dictionary in told.slice(0, 10):
		card.add_child(UIFactory.label(GameDate.format(int(entry["day"])), &"MutedLabel"))
		card.add_child(UIFactory.label(str(entry["text"]), &"", true))


static func _sentence(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1).to_lower()
