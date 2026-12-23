class_name CareerCoopPage
extends CareerPage
## Friends: opens this career to friends who play or manage in the same world, or shows who is in the
## friend's career this game plays in.

var port_edit: LineEdit
var open_button: Button
var status_label: Label
var _people_box: VBoxContainer


func get_page_title() -> String:
	return "Friends"


func build_page() -> void:
	if add_no_career_notice():
		return
	var card := UIFactory.card(self, "Play together")
	if career().is_guest():
		card.add_child(UIFactory.label("You are in a friend's career. It is saved on their computer, and you can come back whenever they open it. While you are away your matches are played without you.",
			&"MutedLabel", true))
		var leave := UIFactory.button("Leave")
		leave.pressed.connect(func() -> void: CareerSync.client.leave())
		card.add_child(leave)
	elif CareerSync.is_hosting():
		_opened(card)
	else:
		_closed(card)
	status_label = UIFactory.label("", &"WarningLabel", true)
	card.add_child(status_label)
	_people_box = UIFactory.vbox(6)
	UIFactory.card(self, "Who is here").add_child(_people_box)
	# Removed with the page.
	CareerSync.people_changed.connect(_show_people)
	_show_people()


func _closed(card: VBoxContainer) -> void:
	card.add_child(UIFactory.label("Friends can join this career as professionals with matches of their own, or as managers of other clubs (or of yours if you are a player). The career stays on your computer: they can play while you have it open.",
		&"MutedLabel", true))
	var row := UIFactory.hbox(10)
	card.add_child(row)
	row.add_child(UIFactory.label("Port", &"MutedLabel"))
	port_edit = LineEdit.new()
	port_edit.text = str(CareerProtocol.DEFAULT_PORT)
	port_edit.custom_minimum_size.x = 90
	row.add_child(port_edit)
	open_button = UIFactory.button("Open to friends", &"AccentButton")
	open_button.pressed.connect(open_to_friends)
	row.add_child(open_button)


func open_to_friends() -> void:
	var port := int(port_edit.text) if port_edit.text.is_valid_int() else CareerProtocol.DEFAULT_PORT
	var err: Error = CareerSync.open_to_friends(career(), port)
	if err != OK:
		status_label.text = "The career could not be opened on port %d. Another program may be using it." % port
		return
	refresh()


func _opened(card: VBoxContainer) -> void:
	var host := CareerSync.host
	card.add_child(UIFactory.label("This career is open. Your friends choose Join a friend on their Careers screen and need:", &"", true))
	UIFactory.key_value_grid(card, [
		PackedStringArray(["Code", host.code]),
		PackedStringArray(["Your address in this network", ", ".join(_addresses())]),
		PackedStringArray(["Ports", "%d and %d (UDP)" % [host.port, host.port + 1]])])
	card.add_child(UIFactory.label("Friends elsewhere need your internet address, and your router has to pass these two ports on to this computer (the second is for matches you play together). Only give the code to people you want in.",
		&"MutedLabel", true))
	var row := UIFactory.hbox(10)
	card.add_child(row)
	var copy := UIFactory.button("Copy the code")
	copy.pressed.connect(func() -> void: DisplayServer.clipboard_set(host.code))
	row.add_child(copy)
	var close := UIFactory.button("Close to friends")
	close.pressed.connect(func() -> void:
		CareerSync.stop()
		refresh())
	row.add_child(close)


## This computer's addresses in home networks.
static func _addresses() -> PackedStringArray:
	var found: PackedStringArray = []
	for address: String in IP.get_local_addresses():
		var parts := address.split(".")
		if parts.size() == 4 and (parts[0] == "10" or (parts[0] == "192" and parts[1] == "168")
				or (parts[0] == "172" and int(parts[1]) >= 16 and int(parts[1]) <= 31)):
			found.append(address)
	return found if not found.is_empty() else PackedStringArray(["127.0.0.1"])


func _show_people() -> void:
	for child: Node in _people_box.get_children():
		_people_box.remove_child(child)
		child.queue_free()
	if not CareerSync.is_hosting() and not CareerSync.is_guest():
		_people_box.add_child(UIFactory.label("Only you.", &"MutedLabel"))
		return
	var rows: Array[PackedStringArray] = []
	for person: Dictionary in CareerSync.people():
		rows.append(PackedStringArray(["%s%s" % [person["name"], " (host)" if bool(person["host"]) else ""],
			"Player" if bool(person["player"]) else "Manager",
			str(person["club"]) if not str(person["club"]).is_empty() else "No club",
			"Away" if not bool(person["here"]) else ("Ready" if bool(person["ready"]) else "Busy")]))
	UIFactory.table(_people_box, PackedStringArray(["Name", "Is", "Club", ""]), rows)
	if CareerSync.is_hosting() and not CareerSync.host.trouble.is_empty():
		_people_box.add_child(UIFactory.label(CareerSync.host.trouble, &"WarningLabel", true))
