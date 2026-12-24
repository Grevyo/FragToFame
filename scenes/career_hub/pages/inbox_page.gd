class_name CareerInboxPage
extends CareerPage
## What needs you and what is about you: your next match, open offers, stories about you or
## your team, and the world's headlines. Holiday "until the next inbox message" stops on a new
## headline here.


func get_page_title() -> String:
	return "Inbox"


func build_page() -> void:
	if add_no_career_notice():
		return
	var session := career()
	var repo := session.repo
	var needs := UIFactory.card(self, "Needs you", true)
	var items := actions(session)
	for item: Dictionary in items:
		var row := UIFactory.hbox(10)
		needs.add_child(row)
		if item.has("club"):
			row.add_child(team_link(item["club"], item["name"]))
		if item.has("detail"):
			var detail := UIFactory.label(item["detail"], &"MutedLabel", true)
			detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(detail)
		row.add_child(link(item["title"], item["route"], {}))
		if item["route"] == &"match_day":
			row.add_child(link("Pick the team", &"squad", {}))
	if items.is_empty():
		needs.add_child(UIFactory.label("Nothing needs you. Continue or go on holiday.", &"MutedLabel", true))
	var about := UIFactory.card(self, "About you and your team")
	story_table(about, repo.news_about(session.human_player_id, session.club_id(), 15),
		"No stories about you yet.")
	var headlines := UIFactory.card(self, "Headlines")
	story_table(headlines, repo.news(20, WorldSimulation.HEADLINE), "No headlines yet.")
	headlines.add_child(link("All news", &"news", {}))


## The badge and Inbox use exactly the same actionable items.
static func actions(session: CareerSession) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	var repo := session.repo
	var fixture := repo.pending_fixture(session.human_player_id)
	if fixture != null:
		items.append({"detail": "Match · %s vs %s · %s" % [fixture.setup.home_team_name, fixture.setup.away_team_name,
			GameDate.format_at(fixture.scheduled_day, fixture.kick_off)], "title": "Play it from Home", "route": &"home"})
	if session.is_manager():
		var asked := repo.nations.asking(session.human_manager_id)
		if not asked.is_empty():
			items.append({"title": "%s want you as their coach" % CareerCatalog.nation_name(str(asked["nation_id"])), "route": &"home"})
		var club := session.club_id()
		var next := repo.manager.series_on(club, repo.current_day())
		if not next.is_empty() and next["home_maps"] == null:
			items.append({"title": "Match day: %s vs %s" % [next["home_name"], next["away_name"]], "route": &"match_day"})
		for deal: Dictionary in repo.deals.asked_of(club):
			if FriendDeals.between_friends(repo, deal):
				items.append({"title": "%s: %s made a bid" % [deal["nickname"], deal["org_name"]], "route": &"transfers"})
		for deal: Dictionary in repo.deals.open(club):
			if CareerTransfersPage.needs_answer(deal):
				var stages := {"counter": "their club named a price", "terms": "contract talks", "offered": "%s made a bid" % deal["other_name"]}
				items.append({"title": "%s: %s" % [deal["nickname"], stages[str(deal["stage"])]], "route": &"transfers"})
		for offer: Dictionary in repo.manager.offers(session.human_manager_id):
			items.append({"title": "%s: %s" % [offer["org_name"], "a new contract" if str(offer["kind"]) == "renewal" else "the manager's job"], "route": &"manager_career"})
	if not session.human_player_id.is_empty():
		var call := NationsCup.waiting(repo, session.human_player_id)
		if not call.is_empty():
			items.append({"title": "%s call you up" % CareerCatalog.nation_name(str(call["nation_id"])), "route": &"home"})
		var moment := DressingRoom.waiting(repo, session.human_player_id)
		if not moment.is_empty():
			items.append({"title": "%s wants a word with you" % moment["mate_name"], "route": &"teammates"})
		for deal: Dictionary in repo.social.deals(session.human_player_id, "offered"):
			if repo.current_day() <= int(deal["made_day"]) + OwnFame.OPEN_DAYS:
				items.append({"title": "%s want to sponsor you" % deal["name"], "route": &"fame"})
	for offer: Dictionary in repo.offers(session.human_player_id, true):
		items.append({"club": str(offer["organisation_id"]), "name": str(offer["org_name"]),
			"detail": "· %s · open until %s" % [str(offer["kind"]).capitalize(), GameDate.format(int(offer["expires_day"]))],
			"title": "Answer on Home", "route": &"home"})
	return items
