class_name CareerTeamWeekPage
extends CareerPage
## Your team's week: what the manager has planned and why, the sessions you can play yourself, how the
## finished ones went, and the state the squad is in. Free agents have no week to show.

const HISTORY_DAYS: int = 21
const DAY_NAMES: Array[String] = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]

var scrim_button: Button
var status_label: Label


func get_page_title() -> String:
	return "Team Week"


func build_page() -> void:
	if add_no_career_notice():
		return
	var repo := career().repo
	var human_id := career().human_player_id
	var contract := repo.active_contract(human_id)
	if contract == null:
		var card := UIFactory.card(self, "No team yet")
		card.add_child(UIFactory.label("Teams train together through the week. Until you join one, practise on the Training page.", &"MutedLabel", true))
		card.add_child(link("Training", &"training", {}))
		return
	var org_id := contract.organisation_id
	var today := repo.current_day()
	var start := TeamWeeks.monday(today)
	_plan(repo, org_id, start, today)
	_today(repo, human_id)
	_squad(repo, org_id, today)
	_maps(repo, org_id)
	_history(repo, org_id, start, today)


func _plan(repo: CareerRepository, org_id: String, start: int, today: int) -> void:
	var week := repo.team.week(org_id, start)
	var card := UIFactory.card(self, "%s · %s" % [repo.get_organisation(org_id).name,
		TeamPlanner.KIND_NAMES.get(StringName(str(week.get("kind", ""))), "This week")])
	if week.is_empty():
		card.add_child(UIFactory.label("The week has not been planned yet. Move the calendar on a day.", &"MutedLabel", true))
		return
	card.add_child(UIFactory.label("%s." % week["reason"], &"MutedLabel", true))
	var matches: Dictionary[int, String] = {}
	for fixture: Dictionary in repo.team.matches_between(start, start + 6):
		for side: Array in [[fixture["home_id"], fixture["away_id"]], [fixture["away_id"], fixture["home_id"]]]:
			if str(side[0]) == org_id:
				matches[int(fixture["scheduled_day"])] = "Match vs %s" % repo.get_organisation(str(side[1])).name
	var by_place: Dictionary[int, String] = {}
	for session: Dictionary in repo.team.sessions(org_id, start, start + 6):
		by_place[int(session["day"]) * 2 + int(session["slot"])] = _describe(session)
	var rows: Array[PackedStringArray] = []
	for index: int in 7:
		var day := start + index
		var first: String = matches.get(day, by_place.get(day * 2, ""))
		var second: String = "" if matches.has(day) else by_place.get(day * 2 + 1, "")
		if first.is_empty() and second.is_empty():
			first = "Rest" if day >= today or index > 0 and not by_place.is_empty() else "—"
		rows.append(PackedStringArray([("▶ " if day == today else "") + DAY_NAMES[index], first, second]))
	UIFactory.table(card, PackedStringArray(["Day", "First session", "Second session"]), rows)


static func _describe(session: Dictionary) -> String:
	var activity := StringName(str(session["activity"]))
	var text := TeamSessions.activity_name(activity)
	if not str(session["partner_name"]).is_empty():
		text += " vs %s" % session["partner_name"] if activity == TeamSessions.SCRIM else ": %s" % session["partner_name"]
	if not str(session["note"]).is_empty():
		text += " (%s)" % session["note"]
	return text


## What you can play yourself today.
func _today(repo: CareerRepository, human_id: String) -> void:
	var card := UIFactory.card(self, "Your part today")
	status_label = UIFactory.label("", &"WarningLabel", true)
	var scrim := TeamWeeks.session_to_play(repo, human_id, TeamSessions.SCRIM)
	var own := TeamWeeks.session_to_play(repo, human_id, TeamSessions.INDIVIDUAL)
	if scrim.is_empty() and own.is_empty():
		card.add_child(UIFactory.label("Nothing left to play today. The team's other sessions happen when you move the calendar on.", &"MutedLabel", true))
	if not scrim.is_empty():
		card.add_child(UIFactory.label("Scrim against %s. Play it and the result is your team's; move the calendar on and they play it without you at the controls."
			% scrim["partner_name"], &"", true))
		scrim_button = UIFactory.button("Play the scrim", &"AccentButton")
		var partner := str(scrim["partner_id"])
		scrim_button.pressed.connect(func() -> void:
			var error := App.start_scrim(partner)
			if error != OK:
				status_label.text = "Could not start the scrim: %s." % error_string(error))
		card.add_child(scrim_button)
	if not own.is_empty():
		card.add_child(UIFactory.label("Individual practice. Any drill you play today is part of it; if your team has a coach, they watch, so it says more about you.",
			&"", true))
		card.add_child(link("Choose a drill", &"training", {}))
	card.add_child(status_label)


func _squad(repo: CareerRepository, org_id: String, today: int) -> void:
	var card := UIFactory.card(self, "How the squad is doing")
	var conditions := repo.team.squad_conditions(org_id)
	var rows: Array[Array] = []
	for entry: Dictionary in repo.roster(org_id):
		var player := entry["player"] as CareerRecords.PlayerRecord
		var condition: Dictionary = conditions.get(player.id, {})
		if condition.is_empty():
			continue
		rows.append([cell_player(player.id, player.nickname + ("  (you)" if player.is_human else "")),
			"—" if player.is_human else PlayerCondition.tired_word(float(condition["tiredness"])),
			PlayerCondition.confidence_word(float(condition["confidence"])), "%d%%" % roundi(float(condition["understanding"])),
			"Out until %s: %s" % [GameDate.format(int(condition["out_until"])), condition["injury"]] if PlayerCondition.is_out(condition, today) else "Available"])
	link_table(card, PackedStringArray(["Player", "Tiredness", "Confidence", "Knows the system", "Status"]), rows)
	card.add_child(UIFactory.label("Confidence is built by playing regularly and preparing well, and fades without them. "
		+ "None of this changes how you play in the FPS: it counts when your matches are simulated, and for the AI players in every match.",
		&"MutedLabel", true))


func _maps(repo: CareerRepository, org_id: String) -> void:
	var card := UIFactory.card(self, "Maps")
	var ids: Array[String] = []
	for member: Dictionary in repo.lineup(org_id):
		ids.append(str(member["player_id"]))
	for map_id: String in CareerLeagueMatches.MAP_POOL:
		var map_name := map_id
		for entry: Dictionary in OfficialMaps.listing():
			if str(entry["map_id"]) == map_id:
				map_name = str(entry["name"])
		UIFactory.rating_bar(card, "%s: how well the line-up knows it" % map_name, roundi(repo.team.readiness(ids, map_id).x * 100.0))


func _history(repo: CareerRepository, org_id: String, start: int, today: int) -> void:
	var card := UIFactory.card(self, "Recent sessions")
	var rows: Array[PackedStringArray] = []
	var sessions := repo.team.sessions(org_id, maxi(start - HISTORY_DAYS, 0), today)
	sessions.reverse()
	for session: Dictionary in sessions:
		if session["quality"] == null or float(session["quality"]) <= 0.0:
			continue
		rows.append(PackedStringArray([GameDate.format(int(session["day"])), _describe(session),
			TeamSessions.quality_word(float(session["quality"])), "Yes" if int(session["played"]) == 1 else ""]))
	if rows.is_empty():
		card.add_child(UIFactory.label("No sessions yet.", &"MutedLabel"))
		return
	UIFactory.table(card, PackedStringArray(["Date", "Session", "How it went", "Played by you"]), rows)
	card.add_child(UIFactory.label("How good a session is depends on the staff who lead it, the club's facilities, the squad's professionalism and how the squad gets on.",
		&"MutedLabel", true))
