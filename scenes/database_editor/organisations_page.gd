class_name DbOrganisationsPage
extends RecordsPage
## Organisations and their starting teams.

const NEW_SALARY: int = 1000
const MAX_SALARY: int = 1000000

## The player to sign next, from everyone without a team.
var signing: OptionButton


func _what() -> String:
	return "an organisation"


func _build_form() -> void:
	form.line("name", "Name")
	form.line("short_name", "Short name")
	form.option("region_id", "Region", region_choices(false))
	form.option("tier", "Tier", tier_choices())
	form.colour("colour", "Colour")
	form.span("reputation", "Reputation", WorldDbDraft.REPUTATION_LIMITS)


func _rows() -> Array[Dictionary]:
	var rows := draft.world.organisation_rows()
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return [int(a["tier"]), str(a["name"]).to_lower()] < [int(b["tier"]), str(b["name"]).to_lower()])
	var found: Array[Dictionary] = []
	for row: Dictionary in rows:
		found.append({"id": row["id"], "text": "%s  ·  tier %d" % [row["name"], row["tier"]]})
	return found


func _record(id: String) -> Dictionary:
	var row := draft.organisation(id)
	if not row.is_empty():
		row["reputation"] = Vector2i(int(row["reputation_min"]), int(row["reputation_max"]))
	return row


func _add_new() -> Dictionary:
	return draft.add_organisation({"name": _free_name("New organisation", draft.world.organisation_rows()), "short_name": "NEW",
		"region_id": CareerCatalog.REGIONS.keys()[0], "tier": 4, "colour": "#808080", "reputation": Vector2i(10, 20)})


func _change(id: String, values: Dictionary) -> String:
	return draft.change_organisation(id, values)


func _remove(id: String) -> String:
	return draft.remove_organisation(id)


func _removal_question() -> String:
	return "Remove %s? Its players stay in the database without a team." % draft.organisation(current_id)["name"]


func _add_details() -> void:
	var roster := draft.roster(current_id)
	var card := UIFactory.card(details, "Starting team")
	card.add_child(UIFactory.label("Five starters and up to %d substitutes. Salaries are per month; contracts run from the start of a career."
		% (WorldMarket.MAX_SQUAD - WorldDatabase.MIN_STARTERS), &"MutedLabel", true))
	for member: Dictionary in roster:
		_member_row(card, member)
	if roster.size() < WorldMarket.MAX_SQUAD:
		_signing_row(card)


func _member_row(card: Control, member: Dictionary) -> void:
	var player_id := str(member["player_id"])
	var fields := RecordForm.new()
	fields.columns = 8
	fields.option("role", "", role_choices()).custom_minimum_size.x = 110
	fields.toggle("is_substitute", "", "Substitute")
	fields.number("monthly_salary", "salary", Vector2i(0, MAX_SALARY), 50)
	fields.number("months", "months", Vector2i(1, 60))
	@warning_ignore("integer_division")
	var months := maxi(1, int(member["end_day"]) * 12 / GameDate.DAYS_PER_YEAR)
	fields.fill(member.merged({"months": months}))
	var save := UIFactory.button("Save")
	save.disabled = true
	var store := func() -> String:
		var values := fields.values()
		@warning_ignore("integer_division")
		var end_day := int(member["end_day"]) if int(values["months"]) == months else int(values["months"]) * GameDate.DAYS_PER_YEAR / 12
		var start_day := int(member["start_day"])
		return draft.sign_player(player_id, current_id, StringName(str(values["role"])), bool(values["is_substitute"]), int(values["monthly_salary"]),
			start_day, end_day)
	fields.edited.connect(func() -> void:
		save.disabled = false
		_pending[player_id] = store)
	save.pressed.connect(func() -> void: keep())
	var release := UIFactory.button("Release")
	release.pressed.connect(func() -> void:
		_pending.erase(player_id)
		_do(func() -> String: return draft.release_player(player_id)))
	_row(card, str(member["nickname"]), [fields, save, release])


func _signing_row(card: Control) -> void:
	var free := draft.free_players()
	signing = OptionButton.new()
	signing.fit_to_longest_item = false
	signing.custom_minimum_size.x = 260
	for player: Dictionary in free:
		signing.add_item("%s  ·  %s" % [player["nickname"], CareerCatalog.role_name(StringName(str(player["preferred_role"])))])
	var sign_button := UIFactory.button("Sign")
	sign_button.disabled = free.is_empty()
	sign_button.pressed.connect(func() -> void:
		var chosen: Dictionary = free[signing.selected]
		_do(func() -> String:
			var starters := draft.roster(current_id).filter(func(row: Dictionary) -> bool: return int(row["is_substitute"]) == 0).size()
			return draft.sign_player(str(chosen["id"]), current_id, StringName(str(chosen["preferred_role"])), starters >= WorldDatabase.MIN_STARTERS, NEW_SALARY)))
	_row(card, "Sign a player without a team", [signing, sign_button])
