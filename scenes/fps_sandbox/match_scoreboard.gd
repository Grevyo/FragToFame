class_name MatchScoreboard
extends PanelContainer
## Everyone in the match: who is alive, kills, deaths, and the money of the player's own team. Held open with the
## scoreboard key, and shown when the match is over.

var _columns: HBoxContainer
var _shown: String = ""


func _init() -> void:
	theme_type_variation = &"OverlayPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_columns = UIFactory.hbox(36)
	add_child(_columns)


## Rebuilds the table when something in it changed.
func show_match(state: MatchState, local_id: String) -> void:
	var own_team := state.players[local_id].team if state.players.has(local_id) else -1
	var tables: Array[Array] = []
	for team: int in 2:
		tables.append(rows(state, team, team == own_team, local_id))
	var now := str(tables, state.teams[0].score, state.teams[1].score)
	if now == _shown:
		return
	_shown = now
	for child: Node in _columns.get_children():
		_columns.remove_child(child)
		child.queue_free()
	for team: int in 2:
		var box := UIFactory.vbox(6)
		box.custom_minimum_size.x = 380
		_columns.add_child(box)
		box.add_child(UIFactory.label("%s   %d" % [state.teams[team].display_name, state.teams[team].score],
			&"AccentLabel" if team == own_team else &"CardTitleLabel"))
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override(&"h_separation", 18)
		box.add_child(grid)
		for heading: String in ["PLAYER", "K", "D", "MONEY" if team == own_team else ""]:
			grid.add_child(_cell(heading, &"SectionLabel", heading == "PLAYER"))
		for row: Dictionary in tables[team]:
			var style: StringName = &"MutedLabel" if not bool(row["alive"]) else (&"AccentLabel" if bool(row["you"]) else &"")
			grid.add_child(_cell(str(row["name"]) + ("" if bool(row["alive"]) else "  ✕"), style, true))
			for value: String in [str(row["kills"]), str(row["deaths"]), str(row["money"])]:
				grid.add_child(_cell(value, style, false))


## One team's players, most kills first: {name, kills, deaths, money ("" for the other team), alive, you}.
static func rows(state: MatchState, team: int, own: bool, local_id: String) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for id: String in state.teams[team].player_ids:
		var player := state.players[id]
		list.append({"name": player.display_name, "kills": player.kills, "deaths": player.deaths, "alive": player.alive,
			"money": "$%d" % player.money if own else "", "you": id == local_id})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["kills"] != b["kills"]:
			return int(a["kills"]) > int(b["kills"])
		return int(a["deaths"]) < int(b["deaths"]) if a["deaths"] != b["deaths"] else str(a["name"]) < str(b["name"]))
	return list


static func _cell(text: String, style: StringName, wide: bool) -> Label:
	var label := UIFactory.label(text, style)
	if wide:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		label.custom_minimum_size.x = 48
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return label
