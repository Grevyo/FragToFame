class_name CareerHomePage
extends CareerPage

signal actions_changed

const MISSING_MAPS: String = "This world is played on maps you do not have: %s. Install the pack it came in (main menu → Community Content) to play your own matches there."

var _fixture_card: VBoxContainer
var _fixture_status: Label
var offers_card: VBoxContainer
var offer_status: Label


func get_page_title() -> String:
	return "Home"


func build_page() -> void:
	if add_no_career_notice():
		return
	var session := career()
	var repo := session.repo
	var me := session.human()
	var today := repo.current_day()

	var welcome := UIFactory.vbox(6)
	add_child(welcome)
	var intro := UIFactory.hbox(16)
	welcome.add_child(intro)
	intro.add_child(UIFactory.label("Welcome, %s" % (me.nickname if me != null else "professional"), &"CardTitleLabel"))
	intro.add_child(UIFactory.expand_spacer())
	if me != null:
		intro.add_child(UIFactory.label("AMATEUR ELO", &"SectionLabel"))
		intro.add_child(UIFactory.label(str(CareerDevelopment.current_elo(repo, me.id)), &"AccentLabel"))
		intro.add_child(link("My Profile", &"profile", {}))
	var missing := repo.missing_maps()
	if not missing.is_empty():
		welcome.add_child(UIFactory.label(MISSING_MAPS % ", ".join(missing), &"WarningLabel", true))
	if me != null:
		road_card()
	_fixture_card = UIFactory.card(self, "Your next match", true)
	_refresh_fixture_card()
	if me != null:
		press_card(me.id)
	if me != null:
		CareerNationsPage.question_card(self, repo, me.id, false)
		CareerMyManagerPage.goal_card(self, repo, me.id)
		CareerTeammatesPage.moment_card(self, repo, me.id)
	offers_card = UIFactory.card(self, "Offers")
	refresh_offers()

	if not session.warning.is_empty():
		welcome.add_child(UIFactory.label(session.warning, &"WarningLabel", true))

	var row := add_row()
	var status_card := UIFactory.card(row, "Career status")
	var contract := repo.active_contract(me.id) if me != null else null
	var team := "Free agent"
	if contract != null:
		team = "%s (%s)" % [repo.get_organisation(contract.organisation_id).name, CareerCatalog.role_name(contract.role)]
		status_card.add_child(link("My team", &"my_team", {}))
		status_card.add_child(link("My manager", &"my_manager", {}))
		status_card.add_child(link("My teammates", &"teammates", {}))
		status_card.add_child(link("This week with the team", &"team_week", {}))
	var reputation := repo.reputation(me.id) if me != null else 0
	var profile := repo.human_profile(me.id) if me != null else {}
	var status_rows: Array[PackedStringArray] = [
		PackedStringArray(["Date", GameDate.format(today)]),
		PackedStringArray(["Team", team]),
		PackedStringArray(["Preferred role", CareerCatalog.role_name(me.preferred_role) if me != null else "—"]),
		PackedStringArray(["Reputation", "%s (%d)" % [CareerCatalog.reputation_label(reputation), reputation]]),
		PackedStringArray(["Balance", CareerCatalog.format_money(repo.player_balance(me.id)) if me != null else "—"]),
		PackedStringArray(["Difficulty", CareerCatalog.DIFFICULTY_NAMES.get(StringName(str(profile.get("difficulty", ""))), "—")]),
	]
	if me != null:
		var elo := CareerDevelopment.current_elo(repo, me.id)
		var saved := repo.amateur_rating(me.id)
		var change := int(saved.get("last_change", 0))
		var detail := "%d (%+d last match)" % [elo, change] if change != 0 else str(elo)
		status_rows.append(PackedStringArray(["Amateur ELO", detail]))
	UIFactory.key_value_grid(status_card, status_rows)

	storylines_card(3)
	CareerFollowingPage.home_card(self, 4)
	var news := UIFactory.card(self, "Latest news")
	story_table(news, repo.news(5, WorldSimulation.NOTABLE), "No notable news yet. Press Continue (top right).")
	news.add_child(link("All news", &"news", {}))


func _refresh_fixture_card() -> void:
	for child: Node in _fixture_card.get_children().slice(2):
		_fixture_card.remove_child(child)
		child.queue_free()
	var session := career()
	if session == null:
		return
	_fixture_status = UIFactory.label("", &"WarningLabel", true)
	actions_changed.emit()
	var booked := session.repo.pending_fixtures(session.human_player_id)
	if App.has_unsaved_fixture_result():
		_fixture_card.add_child(UIFactory.label("Your finished match is waiting to be saved.", &"MutedLabel"))
		var retry := UIFactory.button("Retry saving result", &"AccentButton")
		retry.pressed.connect(func() -> void:
			var problem: String = await App.retry_career_result()
			if problem.is_empty():
				App.open_career_hub()
			else:
				_fixture_status.text = problem)
		_fixture_card.add_child(retry)
	else:
		for fixture: CareerFixture in booked:
			_booked_match(session, fixture)
		if not booked.any(func(fixture: CareerFixture) -> bool: return fixture.setup.competition == CareerFixtures.COMPETITION):
			_queue_card(session)
	_fixture_card.add_child(_fixture_status)


## A match that is booked: when it is, and the button to play it.
func _booked_match(session: CareerSession, fixture: CareerFixture) -> void:
	var setup := fixture.setup
	_fixture_card.add_child(UIFactory.label("%s vs %s" % [setup.home_team_name, setup.away_team_name],
		&"MatchName", true))
	_fixture_card.add_child(UIFactory.label("%s · %s · MR%d · %s" % [setup.competition,
		GameDate.format_at(fixture.scheduled_day, fixture.kick_off), setup.max_rounds, _map_name(setup.map_id)], &"MutedLabel", true))
	var buttons := UIFactory.hbox(8)
	var due := CareerFixtures.can_start(session.repo, fixture)
	var play := UIFactory.button("Play fixture" if due else "Starts at %s" % GameDate.clock(fixture.kick_off), &"PrimaryAction")
	play.disabled = not due
	play.tooltip_text = "" if due else "Continue goes on to it."
	play.pressed.connect(func() -> void: _fixture_status.text = App.start_career_fixture(setup.fixture_id))
	buttons.add_child(play)
	if App.can_skip_matches() and not session.is_guest():
		var simulate := UIFactory.button("Simulate match (testing)")
		simulate.tooltip_text = "Testing option: resolve this match like a world series (perceived ratings for you). The result counts for ELO and reputation; no match statistics are recorded."
		simulate.pressed.connect(simulate_fixture)
		buttons.add_child(simulate)
	_fixture_card.add_child(buttons)


## Queueing for a matchmaking game, or why there is no time for one now.
func _queue_card(session: CareerSession) -> void:
	var not_now := CareerFixtures.queue_problem(session.repo, session.human_player_id)
	if not not_now.is_empty():
		_fixture_card.add_child(UIFactory.label(not_now, &"MutedLabel", true))
		return
	var series := CareerFixtures.team_match_today(session.repo, session.human_player_id)
	if not series.is_empty():
		_fixture_card.add_child(UIFactory.label("Your team plays at %s today." % GameDate.clock(int(series["kick_off"])), &"AccentLabel", true))
	_fixture_card.add_child(UIFactory.label(
		"A 5v5 matchmaking game with people of your level. Results build your ELO and reputation, which "
		+ "organisations watch when deciding whom to invite to trials. You can play as many a day as you have time for.", &"MutedLabel", true))
	var map_ids: Array[String] = []
	var map_option := OptionButton.new()
	map_option.add_item("Any map")
	map_ids.append("")
	map_option.tooltip_text = ("Map for this fixture. " + MapRotation.describe(career().repo)).strip_edges()
	for map_id: String in career().repo.map_pool():
		map_option.add_item("%s%s" % [map_name(map_id), " (official)" if OfficialMaps.is_official(map_id) else ""])
		map_ids.append(map_id)
	if OS.is_debug_build():
		map_option.add_item("Sandbox Arena (dev)")
		map_ids.append(MapTemplates.SANDBOX_ARENA_ID)
	_fixture_card.add_child(map_option)
	var schedule := UIFactory.button(_queue_text(), &"PrimaryAction")
	schedule.pressed.connect(func() -> void:
		var problem: String = await App.schedule_career_fixture(_chosen_map(map_ids, map_option.selected), _party())
		if not is_inside_tree():
			return
		if problem.is_empty():
			_refresh_fixture_card()
		else:
			_fixture_status.text = problem)
	_fixture_card.add_child(schedule)
	_below_queue()


## Who queues with the player, and how the button and the space below it say so. Home only queues alone.
func _party() -> Array[String]:
	return []


func _queue_text() -> String:
	return "Queue solo"


func _below_queue() -> void:
	_fixture_card.add_child(link("Invite people to your lobby", &"matchmaking", {}))


## The map picked for an amateur match; "Any map" draws one from the world's pool.
func _chosen_map(map_ids: Array[String], index: int) -> String:
	if index > 0:
		return map_ids[index]
	var pool := career().repo.map_pool()
	return pool[randi() % pool.size()]


## Trial invitations and contract offers with Accept / Decline, plus a short history.
func refresh_offers() -> void:
	for child: Node in offers_card.get_children().slice(1):
		offers_card.remove_child(child)
		child.queue_free()
	var session := career()
	if session == null:
		return
	var repo := session.repo
	offer_status = UIFactory.label("", &"WarningLabel", true)
	actions_changed.emit()
	var open := repo.offers(session.human_player_id, true)
	if open.is_empty():
		var signed := repo.active_contract(session.human_player_id) != null
		var seen := CareerOffers.seen_by_clubs(repo, session.human_player_id)
		var played := repo.amateur_matches_since(session.human_player_id, repo.current_day() - CareerOffers.WATCHED_DAYS)
		if not signed and played < CareerOffers.SEEN_ENOUGH:
			offers_card.add_child(UIFactory.label("Clubs have to see you play before they invite you to a trial: %d of %d amateur matches in the last month."
				% [played, CareerOffers.SEEN_ENOUGH], &"", true))
		offers_card.add_child(UIFactory.label(("You are under contract. Higher-tier organisations may bid for you once your visibility (%d / 100) reaches their level; renewal talks open %d days before your contract ends."
			% [roundi(seen), CareerHumanContracts.RENEWAL_NOTICE]) if signed else
			"No offers right now. Visibility %d / 100: tier 4 organisations look from %d, tier 3 from %d, tier 2 from %d, tier 1 from %d."
			% [roundi(seen), roundi(CareerOffers.TIER_VISIBILITY[4]), roundi(CareerOffers.TIER_VISIBILITY[3]),
				roundi(CareerOffers.TIER_VISIBILITY[2]), roundi(CareerOffers.TIER_VISIBILITY[1])], &"MutedLabel", true))
	for offer: Dictionary in open:
		var row := UIFactory.hbox(8)
		var trial := str(offer["kind"]) == CareerOffers.KIND_TRIAL
		var kind := str(offer["kind"])
		var text := "%s · %s" % [offer["org_name"], CareerCatalog.tier_name(int(offer["tier"]))]
		if trial:
			text += " · trial invitation" if str(offer["status"]) == "pending" else " · trial booked (play it above)"
		elif kind == CareerOffers.KIND_LOAN:
			text += " · on loan until %s as a starter, same pay" % GameDate.format(Loans.over_on(int(offer["created_day"])))
		else:
			text += " · %s%d-year %s, %s a month%s" % ["transfer for %s · " % CareerCatalog.format_money(int(offer["fee"]))
				if kind == CareerHumanContracts.KIND_TRANSFER else "", int(offer["years"]),
				"extension" if kind == CareerHumanContracts.KIND_RENEWAL else "contract",
				CareerCatalog.format_money(int(offer["monthly_salary"])), "" if int(offer["negotiated"]) == 0 else (" (final)" if FriendDeals.behind(repo, offer).is_empty() else " (you asked for more)")]
		if not str(offer["promise"]).is_empty():
			text += " · promised %s" % SquadPromises.NAMES[str(offer["promise"])]
		if int(offer["buyout"]) > 0:
			text += " · buy-out %s" % CareerCatalog.format_money(int(offer["buyout"]))
		text += " · open until %s" % GameDate.format(int(offer["expires_day"]))
		var caption := UIFactory.label(text, &"", true)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(caption)
		if str(offer["status"]) == "pending":
			var offer_id := str(offer["id"])
			var accept := UIFactory.button("Accept trial" if trial else ("Go on loan" if kind == CareerOffers.KIND_LOAN else "Sign"), &"AccentButton")
			accept.pressed.connect(func() -> void: _answer_offer(offer_id, true))
			row.add_child(accept)
			if not trial and kind != CareerOffers.KIND_LOAN and int(offer["negotiated"]) == 0:
				var ask := UIFactory.button("Ask for more")
				ask.tooltip_text = "Ask once for about %d%% more. They may refuse; the offer stays open." % roundi(
					CareerOffers.RAISE_SHARE * 100.0)
				ask.pressed.connect(func() -> void: negotiate_offer(offer_id))
				row.add_child(ask)
				if FriendDeals.behind(repo, offer).is_empty():
					var promise := UIFactory.button("Ask for a starting place")
					promise.tooltip_text = "Ask for a promise instead of more money. You can ask for one of the three."
					promise.pressed.connect(func() -> void: negotiate_offer(offer_id, &"ask_promise"))
					row.add_child(promise)
					var clause := UIFactory.button("Ask for a buy-out")
					clause.tooltip_text = "A sum for which any club may sign you, whatever yours says. You can ask for one of the three."
					clause.pressed.connect(func() -> void: negotiate_offer(offer_id, &"ask_buyout"))
					row.add_child(clause)
			var decline := UIFactory.button("Decline")
			decline.pressed.connect(func() -> void: _answer_offer(offer_id, false))
			row.add_child(decline)
		offers_card.add_child(row)
	offers_card.add_child(offer_status)


## Accepts or declines an offer and refreshes the cards. Returns "" or why not.
func _answer_offer(offer_id: String, accept: bool) -> String:
	var problem: String = (await App.accept_career_offer(offer_id)) if accept else (await App.decline_career_offer(offer_id))
	if not problem.is_empty():
		offer_status.text = problem
		return problem
	_refresh_fixture_card()
	refresh_offers()
	return ""


## Development option: simulates the pending match and refreshes the cards. Returns the message.
func simulate_fixture() -> String:
	var outcome := App.simulate_career_fixture()
	_refresh_fixture_card()
	refresh_offers()
	_fixture_status.text = str(outcome["message"])
	return str(outcome["message"])


## Contract talks from the Offers card. Returns the organisation's answer.
func negotiate_offer(offer_id: String, about: StringName = &"negotiate") -> String:
	var answer: Dictionary = await App.negotiate_career_offer(offer_id, about)
	refresh_offers()
	offer_status.text = str(answer["message"])
	return str(answer["message"])


func _map_name(map_id: String) -> String:
	return "Sandbox Arena (development map)" if map_id == MapTemplates.SANDBOX_ARENA_ID else map_name(map_id)
