class_name CareerCalendarPage
extends CareerPage
## The date and time, Continue (time runs until something needs you), the latest world
## news, the week's organisation series across every league, and the player's own fixtures.

const WEEK: int = 7
const NEWS_SHOWN: int = 8
## Dates listed under "The season ahead".
const DATES_SHOWN: int = 12

var continue_button: Button
## Development option, shown while a match is pending (debug builds only).
var simulate_button: Button
var status_label: Label
## Outcome of the last Continue, kept across the rebuild that follows it.
var _last_status: String = ""


func get_page_title() -> String:
	return "Calendar"


func build_page() -> void:
	if add_no_career_notice():
		return
	var session := career()
	var repo := session.repo
	var today := repo.current_day()

	var day_card := UIFactory.card(self, "Now · %s" % GameDate.format_at(today, repo.clock()))
	day_card.add_child(UIFactory.label("Continue lets time pass until something needs you: your match, an offer, a headline or a new day. "
		+ "Other teams' series are played at their kick-offs and the world moves on every morning.", &"MutedLabel", true))
	var buttons := UIFactory.hbox(8)
	# With friends here time passes when everyone is ready (the top bar's button).
	buttons.visible = not CareerSync.has_company()
	continue_button = UIFactory.button("Continue", &"AccentButton")
	continue_button.pressed.connect(continue_shown)
	buttons.add_child(continue_button)
	if App.can_skip_matches() and session.repo.pending_fixture(session.human_player_id) != null:
		simulate_button = UIFactory.button("Simulate match (testing)")
		simulate_button.tooltip_text = "Testing option: resolve your match like a world series and keep testing days."
		simulate_button.pressed.connect(simulate_match)
		buttons.add_child(simulate_button)
	day_card.add_child(buttons)
	status_label = UIFactory.label(_last_status, &"WarningLabel", true)
	day_card.add_child(status_label)

	var news_card := UIFactory.card(self, "World news")
	story_table(news_card, repo.news(NEWS_SHOWN), "No news yet. Move the calendar on.")

	_season_ahead(repo, today, session.club_id())
	_nations_card(repo, today)
	_series_card("Series this week", repo.league_fixtures_between(today, today + WEEK - 1))
	_series_card("Recent results", repo.league_fixtures_between(today - WEEK, today - 1))
	_own_fixtures(session)


## Continue: advances until an event and rebuilds the page with why it stopped. Returns the
## outcome ({days, reason, ok}).
func continue_on() -> Dictionary:
	var run := App.begin_continue()
	run.run_all()
	return _continued(run)


## Continue with the time shown on the calendar overlay ([CareerCalendarOverlay]).
func continue_shown() -> void:
	var run := App.begin_continue()
	await CareerCalendarOverlay.play(self, run)
	_continued(run)


func _continued(run: CalendarRun) -> Dictionary:
	var outcome := App.finish_calendar_run(run)
	if not bool(outcome["ok"]):
		status_label.text = str(outcome["reason"])
		return outcome
	_last_status = "%s passed. %s" % [run.passed(), outcome["reason"]]
	_rebuild()
	return outcome


## Development option: simulates the pending match, then rebuilds with the score.
func simulate_match() -> Dictionary:
	var outcome := App.simulate_career_fixture()
	if not bool(outcome["ok"]):
		status_label.text = str(outcome["message"])
		return outcome
	_last_status = str(outcome["message"])
	_rebuild()
	return outcome


func _rebuild() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	build_page()


## What begins next: competitions, the Nations Cup and the prizes of the year. A club's own competitions are marked.
static func season_ahead(repo: CareerRepository, today: int, club: String) -> Array[Dictionary]:
	var dates: Array[Dictionary] = []
	for year: int in [GameDate.year_of(today), GameDate.year_of(today) + 1]:
		for competition: CareerRecords.CompetitionRecord in repo.competitions():
			var entered := not club.is_empty() and repo.league_entrants(competition.id, year).any(func(team: Dictionary) -> bool: return str(team["organisation_id"]) == club)
			dates.append({"day": CareerCompetitions.start_of(competition, year), "text": competition.name, "route": &"competitions", "args": {"competition_id": competition.id},
				"note": "You play" if entered else ("League" if competition.kind == "league" else "Event"), "tier": competition.tier})
		for stage: Array in [[NationsCup.QUALIFYING, NationsCup.QUALIFYING_DAYS[0]], [NationsCup.FINALS, NationsCup.GROUP_DAYS[0]]]:
			dates.append({"day": GameDate.make(year, 1, 1) + int(stage[1]), "text": NationsCup.title(str(stage[0])), "route": &"nations", "args": {}, "note": "National teams", "tier": 1})
		dates.append({"day": GameDate.make(year, 12, 31), "text": "Prizes of the year", "route": &"hall", "args": {}, "note": "", "tier": 1})
	var ahead := dates.filter(func(date: Dictionary) -> bool: return int(date["day"]) >= today)
	ahead.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["day"]) < int(b["day"]) if int(a["day"]) != int(b["day"]) else int(a["tier"]) < int(b["tier"]))
	var next: Array[Dictionary] = []
	next.assign(ahead.slice(0, DATES_SHOWN))
	return next


func _season_ahead(repo: CareerRepository, today: int, club: String) -> void:
	var rows: Array[Array] = []
	for date: Dictionary in season_ahead(repo, today, club):
		var days := int(date["day"]) - today
		rows.append([GameDate.format(int(date["day"])), "Today" if days == 0 else ("Tomorrow" if days == 1 else "In %d days" % days),
			cell_link(str(date["text"]), date["route"], date["args"]), str(date["note"])])
	link_table(UIFactory.card(self, "The season ahead"), PackedStringArray(["Begins", "", "", ""]), rows)


## Matches between nations around today, in the weeks that have them.
func _nations_card(repo: CareerRepository, today: int) -> void:
	var near := repo.nations.series_of(GameDate.year_of(today)).filter(func(series: Dictionary) -> bool: return absi(int(series["day"]) - today) < WEEK)
	if near.is_empty():
		return
	var rows: Array[Array] = []
	for series: Dictionary in near:
		rows.append([GameDate.format_at(int(series["day"]), int(series["kick_off"])), str(NationsCup.STAGE_NAMES[str(series["stage"])]), CareerNationsPage.cell_nation(str(series["home_id"])),
			"vs" if series["home_maps"] == null else "%d – %d" % [int(series["home_maps"]), int(series["away_maps"])], CareerNationsPage.cell_nation(str(series["away_id"]))])
	link_table(UIFactory.card(self, NationsCup.NAME), PackedStringArray(["When", "", "", "Score", ""]), rows)


func _series_card(title: String, fixtures: Array[Dictionary]) -> void:
	var card := UIFactory.card(self, title)
	if fixtures.is_empty():
		card.add_child(UIFactory.label("No league series on these days.", &"MutedLabel"))
		return
	var rows: Array[Array] = []
	for fixture: Dictionary in fixtures:
		var score := "Preview" if fixture["home_maps"] == null else "%d – %d" % [
			int(fixture["home_maps"]), int(fixture["away_maps"])]
		rows.append([GameDate.format_at(int(fixture["scheduled_day"]), int(fixture["kick_off"])), str(fixture["competition_name"]),
			cell_team(str(fixture["home_id"]), str(fixture["home_name"])), cell_team(str(fixture["away_id"]), str(fixture["away_name"])),
			cell_link(score, &"series", {"series_id": int(fixture["id"])}), map_summary(int(fixture["id"]))])
	link_table(card, PackedStringArray(["Date", "Competition", "Home", "Away", "Maps", "Map scores · MVP"]), rows)


## "9–6, 7–9, 12–10 · MVP Vex" for a simulated series ("" when it was not simulated).
func map_summary(series_id: int) -> String:
	var maps := career().repo.sim_maps(series_id)
	if maps.is_empty():
		return ""
	var scores: PackedStringArray = []
	var mvps: Dictionary[String, int] = {}
	for map: Dictionary in maps:
		scores.append("%d–%d" % [int(map["home_rounds"]), int(map["away_rounds"])])
		if map["mvp_name"] != null:
			mvps[str(map["mvp_name"])] = mvps.get(str(map["mvp_name"]), 0) + 1
	var mvp := ""
	for name: String in mvps:
		if mvp.is_empty() or mvps[name] > mvps[mvp]:
			mvp = name
	return ", ".join(scores) + ("" if mvp.is_empty() else " · MVP %s" % mvp)


func _own_fixtures(session: CareerSession) -> void:
	var card := UIFactory.card(self, "Your fixtures")
	var rows: Array[PackedStringArray] = []
	for fixture: CareerFixture in session.repo.fixtures(session.human_player_id):
		var setup := fixture.setup
		var result := fixture.result
		rows.append(PackedStringArray([GameDate.format_at(fixture.scheduled_day, fixture.kick_off), setup.competition,
			"%s vs %s" % [setup.home_team_name, setup.away_team_name], "MR%d" % setup.max_rounds,
			"Scheduled" if result == null else "%d – %d" % [result.home_score, result.away_score]]))
	if rows.is_empty():
		card.add_child(UIFactory.label("Schedule your first amateur match from Home.", &"MutedLabel"))
	else:
		UIFactory.table(card, PackedStringArray(["Date", "Event", "Teams", "Format", "Result"]), rows)
