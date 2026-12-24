class_name CareerMyAgentPage
extends CareerPage
## The agent who speaks for a human professional ([OwnAgent]), and those who would.

const MOST: int = 8

var hire_buttons: Dictionary[String, Button] = {}
var look_button: Button
var _status: Label


func get_page_title() -> String:
	return "My Agent"


func build_page() -> void:
	if add_no_career_notice():
		return
	var repo := career().repo
	var player_id := career().human_player_id
	_status = UIFactory.label("", &"WarningLabel", true)
	var agent := repo.market.agent_of(player_id)
	if agent.is_empty():
		var card := UIFactory.card(self, "You speak for yourself")
		card.add_child(UIFactory.label("An agent talks for you when clubs offer you a contract and tells more clubs about you. In return they keep a share of your salary. "
			+ "Without one, clubs know they are dealing with somebody who has never done this before.", &"MutedLabel", true))
	else:
		_own(repo, player_id, agent)
	_others(repo, player_id, str(agent.get("id", "")))
	add_child(_status)


func _own(repo: CareerRepository, player_id: String, agent: Dictionary) -> void:
	var card := UIFactory.card(self, OwnAgent.full_name(agent))
	var contract := repo.active_contract(player_id)
	UIFactory.key_value_grid(card, [
		PackedStringArray(["Negotiating", _grade(int(agent["negotiation"]) / 5.0)]),
		PackedStringArray(["Contacts", _grade(float(agent["contacts"]))]),
		PackedStringArray(["Their share", "%.1f%% of your salary%s" % [OwnAgent.share(agent) * 100.0, "" if contract == null else " (%s a month)" % CareerCatalog.format_money(roundi(contract.monthly_salary * OwnAgent.share(agent)))]]),
		PackedStringArray(["Speaks for you since", GameDate.format(repo.market.agent_since(player_id))]),
	] as Array[PackedStringArray])
	var buttons := UIFactory.hbox(8)
	if contract == null:
		card.add_child(UIFactory.label("They are telling clubs about you. How many listen depends on their contacts.", &"", true))
	else:
		var looking := OwnAgent.is_looking(repo, player_id)
		card.add_child(UIFactory.label("They are looking for another club for you. Your manager does not know, unless somebody talks." if looking
			else "You can have them look for another club without telling your manager. If it comes out, your manager will not like it.", &"", true))
		look_button = UIFactory.button("Stop looking" if looking else "Look for another club")
		look_button.pressed.connect(func() -> void: decide(self, _status, &"agent_looks", [not looking]))
		buttons.add_child(look_button)
	var bound := OwnAgent.bound_until(repo, player_id)
	if bound > repo.current_day():
		card.add_child(UIFactory.label("You are with them until %s at least." % GameDate.format(bound), &"MutedLabel", true))
	else:
		var part := UIFactory.button("Part ways")
		part.pressed.connect(func() -> void: decide(self, _status, &"dismiss_agent"))
		buttons.add_child(part)
	if buttons.get_child_count() > 0:
		card.add_child(buttons)
	else:
		buttons.free()


func _others(repo: CareerRepository, player_id: String, own: String) -> void:
	var seen := CareerOffers.own_visibility(repo, player_id)
	var asked := str(repo.standing.agent_talks(player_id).get("approached_by", ""))
	var willing: Array[Dictionary] = []
	var next := INF
	for agent: Dictionary in repo.market.agents().values():
		if str(agent["id"]) == own:
			continue
		if OwnAgent.takes(agent, seen):
			willing.append(agent)
		else:
			next = minf(next, OwnAgent.bar(agent))
	willing.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return OwnAgent.bar(a) > OwnAgent.bar(b) if str(a["id"]) != asked and str(b["id"]) != asked else str(a["id"]) == asked)
	var card := UIFactory.card(self, "Agents who would take you" if own.is_empty() else "Others who would take you")
	if willing.is_empty():
		card.add_child(UIFactory.label("Nobody yet. Agents look for players people have heard of.", &"MutedLabel", true))
	var free := OwnAgent.bound_until(repo, player_id) <= repo.current_day()
	for agent: Dictionary in willing.slice(0, MOST):
		var id := str(agent["id"])
		var row := UIFactory.hbox(12)
		var text := UIFactory.label("%s%s · negotiating: %s · contacts: %s · %d clients · %.1f%% of your salary" % [OwnAgent.full_name(agent), " (asked for you)" if id == asked else "",
			_grade(int(agent["negotiation"]) / 5.0).to_lower(), _grade(float(agent["contacts"])).to_lower(), int(agent["clients"]), OwnAgent.share(agent) * 100.0], &"", true)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		if free:
			var hire := UIFactory.button("Sign with them", &"AccentButton" if id == asked else &"")
			hire.pressed.connect(func() -> void: decide(self, _status, &"hire_agent", [id]))
			hire_buttons[id] = hire
			row.add_child(hire)
		card.add_child(row)
	if next < INF:
		card.add_child(UIFactory.label("Better known agents want better known players: the next one looks from a visibility of %d (yours is %d)." % [ceili(next), floori(seen)], &"MutedLabel", true))


static func _grade(points: float) -> String:
	return "Excellent" if points >= 16.0 else ("Good" if points >= 12.0 else ("Average" if points >= 8.0 else "Weak"))
