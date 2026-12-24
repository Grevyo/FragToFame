class_name CareerAchievementsPage
extends CareerPage
## What the human has achieved in this career, and how far the rest is ([Achievements]).


func get_page_title() -> String:
	return "Achievements"


func build_page() -> void:
	if add_no_career_notice():
		return
	var session := career()
	var manager := session.is_manager()
	var all := Achievements.progress(session.repo, session.human_manager_id if manager else session.human_player_id, manager)
	var done := all.filter(func(entry: Dictionary) -> bool: return int(entry["day"]) >= 0).size()
	add_child(UIFactory.label("%d of %d reached. They are looked at every afternoon and stay yours for good.%s" % [done, all.size(),
		"" if manager else " What is about playing counts only matches you play yourself."], &"MutedLabel", true))
	var group := ""
	var card: VBoxContainer
	for entry: Dictionary in all:
		if str(entry["group"]) != group:
			group = str(entry["group"])
			card = UIFactory.card(self, group)
		card.add_child(_row(entry))


func _row(entry: Dictionary) -> Control:
	var reached := int(entry["day"]) >= 0
	var row := UIFactory.hbox(12)
	var mark := UIFactory.label("✓" if reached else "", &"AccentLabel")
	mark.custom_minimum_size.x = 20
	row.add_child(mark)
	var title := UIFactory.label(str(entry["title"]), &"MatchName" if reached else &"")
	title.custom_minimum_size.x = 260
	row.add_child(title)
	var text := UIFactory.label(str(entry["text"]), &"" if reached else &"MutedLabel", true)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	row.add_child(UIFactory.label(GameDate.format(int(entry["day"])) if reached else _far(entry), &"AccentLabel" if reached else &"MutedLabel"))
	return row


static func _far(entry: Dictionary) -> String:
	var target := float(entry["target"])
	if target <= 1.0:
		return "Not yet"
	if str(entry["fact"]) == "best_rating":
		return "%.2f of %.2f" % [float(entry["value"]), target]
	return "%s of %s" % [OwnFame.grouped(int(minf(float(entry["value"]), target))), OwnFame.grouped(int(target))]
