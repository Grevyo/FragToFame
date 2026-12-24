class_name CareerFollowingPage
extends CareerPage
## The players and clubs you keep an eye on, your notes, and what was written about them ([Following]).

const STORIES: int = 25

## Id → the note's field (tests use them).
var notes: Dictionary[String, LineEdit] = {}
var _status: Label


func get_page_title() -> String:
	return "Following"


func build_page() -> void:
	if add_no_career_notice():
		return
	var repo := career().repo
	var me := career().human_id()
	var follows := repo.social.follows(me)
	_status = UIFactory.label("", &"WarningLabel", true)
	add_child(_status)
	if follows.is_empty():
		UIFactory.card(self, "Nobody yet").add_child(UIFactory.label("Press Follow on the page of a player or a club: a rival, an old teammate, somebody you want to sign one day. You find them here with your own note.", &"MutedLabel", true))
		var row := UIFactory.hbox(16)
		row.add_child(link("Browse players", &"players", {}))
		row.add_child(link("Browse teams", &"teams", {}))
		add_child(row)
		return
	var players := follows.filter(func(row: Dictionary) -> bool: return str(row["kind"]) == Following.PLAYER)
	var clubs := follows.filter(func(row: Dictionary) -> bool: return str(row["kind"]) == Following.CLUB)
	if not players.is_empty():
		_players(repo, players)
	if not clubs.is_empty():
		_clubs(repo, clubs)
	story_table(UIFactory.card(self, "What was written about them"), repo.social.news_of_followed(me, STORIES), "Nothing so far.")


func _grid(title: String, headers: Array[String]) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = headers.size()
	grid.add_theme_constant_override(&"h_separation", 18)
	grid.add_theme_constant_override(&"v_separation", 8)
	UIFactory.card(self, title).add_child(grid)
	for header: String in headers:
		grid.add_child(UIFactory.label(header.to_upper(), &"SectionLabel"))
	return grid


func _players(repo: CareerRepository, rows: Array) -> void:
	var today := repo.current_day()
	var grid := _grid("Players", ["Player", "Age", "Club", "Rating", "Now", "Your note", ""])
	for row: Dictionary in rows:
		var player := repo.get_player(str(row["target_id"]))
		if player == null:
			continue
		var contract := repo.active_contract(player.id)
		grid.add_child(player_link(player.id, player.nickname))
		grid.add_child(UIFactory.label(str(player.age(today))))
		grid.add_child(UIFactory.label("—") if contract == null else team_link(contract.organisation_id, repo.get_organisation(contract.organisation_id).short_name))
		var rating := repo.perceived_rating(player.id)
		grid.add_child(_level(str(rating), Following.change(int(row["level"]), rating, false)))
		var now := UIFactory.label(Following.situation(repo, player, today), &"MutedLabel", true)
		now.custom_minimum_size.x = 230
		grid.add_child(now)
		_note(grid, row)


func _clubs(repo: CareerRepository, rows: Array) -> void:
	var grid := _grid("Clubs", ["Club", "World ranking", "Form", "Your note", ""])
	for row: Dictionary in rows:
		var club := repo.get_organisation(str(row["target_id"]))
		if club == null:
			continue
		var place := repo.circuit.position_of(club.id)
		grid.add_child(team_link(club.id, club.name))
		grid.add_child(_level(WorldSeasons.ordinal(place) if place > 0 else "Unranked", Following.change(int(row["level"]), place, true)))
		grid.add_child(UIFactory.label(CareerNewsPage.form_label(repo.organisation_form(club.id))))
		_note(grid, row)


static func _level(text: String, change: String) -> Label:
	return UIFactory.label(text if change.is_empty() else "%s  (%s)" % [text, change], &"AccentLabel" if change.begins_with("+") else &"")


func _note(grid: GridContainer, row: Dictionary) -> void:
	var id := str(row["target_id"])
	var field := LineEdit.new()
	field.text = str(row["note"])
	field.max_length = Following.NOTE_LENGTH
	field.placeholder_text = "Write a note"
	field.custom_minimum_size.x = 360
	# Kept when one is done writing, without building the page again.
	var kept: Array[String] = [field.text]
	var keep := func() -> void:
		if field.text == kept[0] or career() == null:
			return
		kept[0] = field.text
		var problem := str(await career().act(&"follow_note", [id, field.text]))
		if is_instance_valid(_status):
			_status.text = problem
	field.focus_exited.connect(keep)
	field.text_submitted.connect(func(_text: String) -> void: keep.call())
	grid.add_child(field)
	notes[id] = field
	var stop := UIFactory.button("Unfollow")
	stop.pressed.connect(func() -> void: decide(self, _status, &"unfollow", [id]))
	grid.add_child(stop)


## A Follow button for the page of a player or a club; null about oneself.
static func button_for(page: CareerPage, kind: String, id: String) -> Button:
	var session := page.career()
	if id == session.human_id():
		return null
	var follows := not session.repo.social.followed(session.human_id(), id).is_empty()
	var button := UIFactory.button("★ Following" if follows else "Follow", &"AccentButton" if follows else &"")
	button.tooltip_text = "Me → Following lists everybody you keep an eye on"
	button.pressed.connect(func() -> void:
		var problem := str(await session.act(&"unfollow" if follows else &"follow", [id] if follows else [kind, id]))
		if not is_instance_valid(page) or not page.is_inside_tree():
			return
		if problem.is_empty():
			page.refresh()
		else:
			button.text = problem)
	return button


## What was written lately about whom one follows, for Home (nothing when there is nothing).
static func home_card(page: CareerPage, most: int) -> void:
	var session := page.career()
	var stories := session.repo.social.news_of_followed(session.human_id(), most, session.repo.current_day() - 14)
	if stories.is_empty():
		return
	var card := UIFactory.card(page, "About those you follow")
	page.story_table(card, stories, "")
	card.add_child(page.link("Everybody you follow", &"following", {}))
