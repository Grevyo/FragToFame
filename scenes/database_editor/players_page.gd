class_name DbPlayersPage
extends RecordsPage
## Professionals: who they are, the range each ability is rolled from and their traits.

var ranges_form: RecordForm
var _teams: Dictionary[String, String] = {}


func _what() -> String:
	return "a player"


func _build_form() -> void:
	form.line("first_name", "First name")
	form.line("last_name", "Last name")
	form.line("nickname", "Nickname")
	var nations: Array[Array] = []
	for id: String in CareerCatalog.NATIONS:
		nations.append([id, CareerCatalog.nation_name(id)])
	nations.sort_custom(func(a: Array, b: Array) -> bool: return str(a[1]) < str(b[1]))
	form.option("nation_id", "Nation", nations)
	form.option("preferred_role", "Preferred role", role_choices())
	form.number("age", "Age reached in the first year", Vector2i(16, 45))
	var months: Array[Array] = []
	for month: int in 12:
		months.append([month + 1, GameDate.MONTH_NAMES[month]])
	form.option("month", "Birthday month", months)
	form.number("day", "Birthday day", Vector2i(1, 31))
	form.span("reputation", "Reputation", WorldDbDraft.REPUTATION_LIMITS)


func _rows() -> Array[Dictionary]:
	_teams.clear()
	var names: Dictionary[String, String] = {}
	for org: Dictionary in draft.world.organisation_rows():
		names[str(org["id"])] = str(org["name"])
	for contract: Dictionary in draft.world.roster_rows():
		_teams[str(contract["player_id"])] = names.get(str(contract["organisation_id"]), "")
	var rows := draft.world.player_rows()
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["nickname"]).to_lower() < str(b["nickname"]).to_lower())
	var found: Array[Dictionary] = []
	for row: Dictionary in rows:
		found.append({"id": row["id"], "text": "%s  ·  %s" % [row["nickname"], _teams.get(str(row["id"]), "no team")]})
	return found


func _record(id: String) -> Dictionary:
	var row := draft.player(id)
	if row.is_empty():
		return row
	var born := GameDate.month_and_day(int(row["birth_day"]))
	return row.merged({"age": 1 - GameDate.year_of(int(row["birth_day"])), "month": born.x + 1, "day": born.y,
		"reputation": Vector2i(int(row["reputation_min"]), int(row["reputation_max"]))})


func _add_new() -> Dictionary:
	return draft.add_player({"first_name": "New", "last_name": "Player", "nickname": "newplayer", "nation_id": "gb", "preferred_role": "rifler",
		"birth_day": GameDate.make(1 - 20, 6, 15), "reputation": Vector2i(5, 15)})


func _change(id: String, values: Dictionary) -> String:
	var month := int(values["month"])
	if int(values["day"]) > GameDate.MONTH_LENGTHS[month - 1]:
		return "%s has %d days." % [GameDate.MONTH_NAMES[month - 1], GameDate.MONTH_LENGTHS[month - 1]]
	values["birth_day"] = GameDate.make(1 - int(values["age"]), month, int(values["day"]))
	return draft.change_player(id, values)


func _remove(id: String) -> String:
	return draft.remove_player(id)


func _removal_question() -> String:
	var team := str(_teams.get(current_id, ""))
	return "Remove %s from the database%s?" % [draft.player(current_id)["nickname"], "" if team.is_empty() else " and from %s" % team]


func _add_details() -> void:
	var card := UIFactory.card(details, "Abilities")
	card.add_child(UIFactory.label("Every new career rolls each ability and the potential between these two values.", &"MutedLabel", true))
	ranges_form = RecordForm.new()
	ranges_form.columns = 4
	var spans := draft.world.ranges(current_id)
	var shown: Dictionary = {}
	for ability: StringName in [CareerCatalog.POTENTIAL] + CareerCatalog.ABILITIES:
		ranges_form.span(String(ability), "Potential" if ability == CareerCatalog.POTENTIAL else CareerCatalog.ability_name(ability), WorldDbDraft.ABILITY_LIMITS)
		shown[String(ability)] = spans.get(ability, WorldDbDraft.NEW_SPAN)
	ranges_form.fill(shown)
	card.add_child(ranges_form)
	var save := UIFactory.button("Save abilities", &"AccentButton")
	save.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	save.disabled = true
	ranges_form.edited.connect(func() -> void:
		save.disabled = false
		_pending["ranges"] = _store_ranges)
	save.pressed.connect(func() -> void: keep())
	card.add_child(save)
	_add_traits()


## Saves every ability of the form together, or none.
func _store_ranges() -> String:
	var spans: Dictionary[StringName, Vector2i] = {}
	var entered := ranges_form.values()
	for ability: String in entered:
		spans[StringName(ability)] = entered[ability]
	return draft.set_ranges(current_id, spans)


func _add_traits() -> void:
	var card := UIFactory.card(details, "Traits")
	var held := draft.world.traits(current_id)
	for trait_id: StringName in held:
		var strength := OptionButton.new()
		for text: String in ["Slight", "Clear", "Strong"]:
			strength.add_item(text)
		strength.select(held[trait_id] - 1)
		strength.item_selected.connect(func(index: int) -> void: _do(func() -> String: return draft.set_trait(current_id, trait_id, index + 1)))
		var remove := UIFactory.button("Remove")
		remove.pressed.connect(func() -> void: _do(func() -> String: return draft.set_trait(current_id, trait_id, 0)))
		_row(card, TraitLibrary.trait_name(trait_id), [strength, remove])
	var free: Array[StringName] = []
	for trait_id: StringName in TraitLibrary.ids():
		if not held.has(trait_id) and not held.keys().any(func(other: StringName) -> bool: return TraitLibrary.conflicts(other, trait_id)):
			free.append(trait_id)
	if free.is_empty():
		return
	var choice := OptionButton.new()
	for trait_id: StringName in free:
		choice.add_item(TraitLibrary.trait_name(trait_id))
	var add_button := UIFactory.button("Add")
	add_button.pressed.connect(func() -> void: _do(func() -> String: return draft.set_trait(current_id, free[choice.selected], 1)))
	_row(card, "Add a trait", [choice, add_button])
