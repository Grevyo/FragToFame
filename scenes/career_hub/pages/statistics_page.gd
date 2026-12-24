class_name CareerStatisticsPage
extends CareerPage
## A professional's record ([OwnStatistics]), sliced by kind of match and period.

const SITUATION_NAMES: Dictionary[String, String] = {
	MatchStatistics.ATTACK: "Attacking", MatchStatistics.DEFENCE: "Defending", MatchStatistics.PISTOL: "Pistol rounds",
	MatchStatistics.SAVE: "Saving after a lost round", MatchStatistics.POST_PLANT: "Bomb down, attacking", MatchStatistics.RETAKE: "Bomb down, defending",
}
const RECENT: int = 20
const MONTHS: int = 12
const WEAPONS: int = 12

var kind_option: OptionButton
var period_option: OptionButton


func get_page_title() -> String:
	return "Statistics"


func build_page() -> void:
	if add_no_career_notice():
		return
	var kind := str(args.get("kind", OwnStatistics.ALL))
	var period := str(args.get("period", OwnStatistics.EVER))
	var bar := add_row(12)
	kind_option = _choice(bar, OwnStatistics.KINDS, kind, "kind")
	period_option = _choice(bar, OwnStatistics.PERIODS, period, "period")
	var maps := OwnStatistics.matches(career().repo, career().human_player_id, kind, period)
	if maps.is_empty():
		var empty := UIFactory.card(self, "No recorded match statistics")
		empty.add_child(UIFactory.label("Finish a match from Home or Matchmaking to record your first one." if kind == OwnStatistics.ALL and period == OwnStatistics.EVER
			else "Nothing in this selection. Choose another kind of match or a longer period.", &"MutedLabel", true))
		return
	var played := OwnStatistics.played(maps)
	var all := OwnStatistics.total(maps)
	var own := OwnStatistics.total(played)
	_tiles(maps, all, own, played.size())
	if not played.is_empty():
		var row := add_row()
		_impact(UIFactory.card(row, "Round impact"), own)
		_utility(UIFactory.card(row, "Utility and the bomb"), own)
		_situations(own)
	_by_map(maps)
	_by_month(maps)
	_bests(OwnStatistics.bests(maps))
	_weapons(own["weapons"] as Dictionary)
	_history(maps)


func _choice(parent: Control, options: Dictionary[String, String], chosen: String, key: String) -> OptionButton:
	var box := OptionButton.new()
	for id: String in options:
		box.add_item(options[id])
		box.set_item_metadata(-1, id)
		if id == chosen:
			box.select(box.item_count - 1)
	box.item_selected.connect(func(index: int) -> void: go(&"statistics", args.merged({key: str(box.get_item_metadata(index))}, true)))
	parent.add_child(box)
	return box


func _tiles(maps: Array[Dictionary], all: Dictionary, own: Dictionary, played: int) -> void:
	var tiles := GridContainer.new()
	tiles.columns = 4
	tiles.add_theme_constant_override(&"h_separation", 18)
	tiles.add_theme_constant_override(&"v_separation", 18)
	tiles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(tiles)
	UIFactory.stat_tile(tiles, "F2F rating", "%.2f" % OwnStatistics.rating(maps))
	UIFactory.stat_tile(tiles, "Won", "%d of %d" % [OwnStatistics.wins(maps), maps.size()])
	UIFactory.stat_tile(tiles, "K/D", "—" if int(all["deaths"]) == 0 else "%.2f" % _ratio(all, "kills", "deaths"))
	UIFactory.stat_tile(tiles, "ADR", "%.1f" % _ratio(all, "damage", "rounds"))
	UIFactory.stat_tile(tiles, "KAST", _share(all, "kast_rounds", "rounds"))
	UIFactory.stat_tile(tiles, "Accuracy", _share(own, "hits", "shots"))
	UIFactory.stat_tile(tiles, "First-shot accuracy", _share(own, "first_hits", "first_shots"))
	UIFactory.stat_tile(tiles, "Headshot kills", _share(own, "headshot_kills", "kills"))
	add_child(UIFactory.label("%d map%s, %s rounds. %s" % [maps.size(), "" if maps.size() == 1 else "s", OwnFame.grouped(int(all["rounds"])),
		"You played all of them yourself." if played == maps.size() else "All of them were simulated. Accuracy, headshots and situations appear once you play one yourself." if played == 0 else "You played %d yourself; accuracy, headshots and everything about rounds come from those." % played], &"MutedLabel", true))


func _impact(card: VBoxContainer, counts: Dictionary) -> void:
	var rows: Array[PackedStringArray] = [
		PackedStringArray(["Opening duels won", _of(int(counts["opening_kills"]), int(counts["opening_kills"]) + int(counts["opening_deaths"]))]),
		PackedStringArray(["Trade kills / deaths traded", "%d / %d" % [counts["trade_kills"], counts["traded_deaths"]]]),
		PackedStringArray(["Clutches won", _of(int(counts["clutch_wins"]), int(counts["clutch_attempts"]))]),
	]
	var sizes := counts["clutches"] as Dictionary
	for size: int in range(1, 6):
		if sizes.has(str(size)):
			rows.append(PackedStringArray(["   1 against %d" % size, _of(int(sizes[str(size)]["wins"]), int(sizes[str(size)]["attempts"]))]))
	UIFactory.key_value_grid(card, rows)


func _utility(card: VBoxContainer, counts: Dictionary) -> void:
	UIFactory.key_value_grid(card, [
		PackedStringArray(["Grenades thrown a round", "%.2f" % _ratio(counts, "utility_thrown", "rounds")]),
		PackedStringArray(["Grenade damage a round", "%.1f" % _ratio(counts, "utility_damage", "rounds")]),
		PackedStringArray(["Enemies blinded", str(counts["enemies_flashed"])]),
		PackedStringArray(["Flash assists", str(counts["flash_assists"])]),
		PackedStringArray(["Bombs planted / defused", "%d / %d" % [counts["plants"], counts["defuses"]]]),
	] as Array[PackedStringArray])


func _situations(counts: Dictionary) -> void:
	var kinds := counts["situations"] as Dictionary
	if kinds.is_empty():
		return
	var card := UIFactory.card(self, "Situations")
	var rows: Array[PackedStringArray] = []
	for id: String in MatchStatistics.SITUATIONS:
		if kinds.has(id):
			var line := kinds[id] as Dictionary
			rows.append(PackedStringArray([SITUATION_NAMES[id], str(line["rounds"]), _share(line, "won", "rounds"), "%d – %d" % [line["kills"], line["deaths"]],
				"%.2f" % _ratio(line, "kills", "rounds"), "%.1f" % _ratio(line, "damage", "rounds")]))
	UIFactory.table(card, PackedStringArray(["Rounds when", "Rounds", "Won", "K – D", "Kills a round", "ADR"]), rows)
	card.add_child(UIFactory.label("With the bomb down, only what happens after the plant counts.", &"MutedLabel", true))


func _by_map(maps: Array[Dictionary]) -> void:
	var groups := OwnStatistics.groups(maps, func(line: Dictionary) -> String: return map_name(str(line["map_id"])))
	var rows: Array[PackedStringArray] = []
	for map: String in groups:
		rows.append(_group_row(map, groups[map] as Array[Dictionary]))
	rows.sort_custom(func(first: PackedStringArray, second: PackedStringArray) -> bool: return int(first[1]) > int(second[1]))
	UIFactory.table(UIFactory.card(self, "By map"), PackedStringArray(["Map", "Played", "Won", "Rating", "K – D", "ADR"]), rows)


func _by_month(maps: Array[Dictionary]) -> void:
	var groups := OwnStatistics.groups(maps, func(line: Dictionary) -> String: return GameDate.format(int(line["day"])).substr(3))
	if groups.size() < 2:
		return
	var rows: Array[PackedStringArray] = []
	for month: String in groups:
		if rows.size() < MONTHS:
			rows.append(_group_row(month, groups[month] as Array[Dictionary]))
	UIFactory.table(UIFactory.card(self, "Month by month"), PackedStringArray(["Month", "Played", "Won", "Rating", "K – D", "ADR"]), rows)


func _group_row(title: String, maps: Array[Dictionary]) -> PackedStringArray:
	var counts := OwnStatistics.total(maps)
	return PackedStringArray([title, str(maps.size()), "%d%%" % roundi(100.0 * OwnStatistics.wins(maps) / maps.size()), "%.2f" % OwnStatistics.rating(maps),
		"%d – %d" % [counts["kills"], counts["deaths"]], "%.1f" % _ratio(counts, "damage", "rounds")])


func _bests(bests: Dictionary) -> void:
	var best := bests["best"] as Dictionary
	var kills := bests["kills"] as Dictionary
	UIFactory.key_value_grid(UIFactory.card(self, "Your best"), [
		PackedStringArray(["Rating on a map", "%.2f against %s, %s" % [float(best["rating"]), best["opponent"], GameDate.format(int(best["day"]))]]),
		PackedStringArray(["Kills on a map", "%d against %s, %s" % [int((kills["counts"] as Dictionary)["kills"]), kills["opponent"], GameDate.format(int(kills["day"]))]]),
		PackedStringArray(["Maps won in a row", str(bests["streak"])]),
	] as Array[PackedStringArray])


func _weapons(weapons: Dictionary) -> void:
	if weapons.is_empty():
		return
	var ids := weapons.keys()
	ids.sort_custom(func(first: String, second: String) -> bool: return int(weapons[first]["kills"]) > int(weapons[second]["kills"]))
	var rows: Array[PackedStringArray] = []
	for id: String in ids.slice(0, WEAPONS):
		var line := weapons[id] as Dictionary
		rows.append(PackedStringArray([WeaponCatalog.recorded_name(StringName(id)), str(line["kills"]), str(line["shots"]), _share(line, "hits", "shots")]))
	UIFactory.table(UIFactory.card(self, "By weapon"), PackedStringArray(["Weapon", "Kills", "Shots", "Accuracy"]), rows)


func _history(maps: Array[Dictionary]) -> void:
	var rows: Array[Array] = []
	for line: Dictionary in maps.slice(0, RECENT):
		var counts := line["counts"] as Dictionary
		var score := "%s %s" % ["W" if bool(line["won"]) else "L", line["score"]]
		var report: Variant = cell_link(score, &"match_view", {"fixture_id": line["fixture_id"]}) if not str(line["fixture_id"]).is_empty() \
			else (cell_link(score, &"series", {"series_id": line["series_id"]}) if int(line["series_id"]) >= 0 else score)
		rows.append([GameDate.format(int(line["day"])), "Matchmaking" if bool(line["amateur"]) else str(line["competition"]), str(line["opponent"]), map_name(str(line["map_id"])),
			report, "%d-%d-%d" % [counts["kills"], counts["deaths"], counts["assists"]],
			"%.1f" % _ratio(counts, "damage", "rounds"), "%.2f%s" % [float(line["rating"]), " · sim" if bool(line["simulated"]) else ""]])
	link_table(UIFactory.card(self, "Recent matches"), PackedStringArray(["Date", "Match", "Opponent", "Map", "Score", "K-D-A", "ADR", "Rating"]), rows)


static func _of(won: int, tried: int) -> String:
	return "None yet" if tried == 0 else "%d of %d (%d%%)" % [won, tried, roundi(100.0 * won / tried)]


static func _share(counts: Dictionary, numerator: String, denominator: String) -> String:
	return "—" if int(counts[denominator]) == 0 else "%.1f%%" % (100.0 * _ratio(counts, numerator, denominator))


static func _ratio(counts: Dictionary, numerator: String, denominator: String) -> float:
	return MatchStatistics.ratio(float(counts[numerator]), float(counts[denominator]))
