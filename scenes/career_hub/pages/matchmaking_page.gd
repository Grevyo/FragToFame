class_name CareerMatchmakingPage
extends CareerHomePage
## Matchmaking: the lobby with who comes along ([MatchLobby]), the next match, where the player stands and
## the last matches. The match card is the one on Home.

const SHOWN: int = 10
const MET_SHOWN: int = 12
const KINDS: Dictionary[String, String] = {MatchLobby.HERE: "In this career now", MatchLobby.FRIEND: "Friends", MatchLobby.TEAMMATE: "Teammates"}

## Who is in the lobby. It stays together from one match to the next, less whoever cannot come any more.
static var invited: Array[String] = []

var _people: Array[Dictionary] = []
var _status: Label


func get_page_title() -> String:
	return "Matchmaking"


func build_page() -> void:
	if add_no_career_notice():
		return
	var repo := career().repo
	var me := career().human_player_id
	_people = MatchLobby.people(repo, me, CareerSync.others_here())
	invited.assign(invited.filter(func(id: String) -> bool: return _people.any(func(person: Dictionary) -> bool:
		return str(person["id"]) == id and str(person["why"]).is_empty())))
	_fixture_card = UIFactory.card(self, "Your next match", true)
	_refresh_fixture_card()
	_status = UIFactory.label("", &"WarningLabel", true)
	add_child(_status)
	if not repo.pending_fixtures(me).any(func(fixture: CareerFixture) -> bool: return fixture.setup.competition == CareerFixtures.COMPETITION):
		_lobby()
	_met(repo, me)
	var elo := CareerDevelopment.current_elo(repo, me)
	var change := int(repo.amateur_rating(me).get("last_change", 0))
	var played: Array[CareerFixture] = []
	var wins := 0
	for fixture: CareerFixture in repo.fixtures(me, 1000):
		if fixture.result != null and fixture.setup.competition == CareerFixtures.COMPETITION:
			played.append(fixture)
			wins += 1 if fixture.result.winner_side() == "home" else 0
	var standing := UIFactory.card(self, "Where you stand")
	UIFactory.key_value_grid(standing, [
		PackedStringArray(["ELO", "%d (%+d last match)" % [elo, change] if change != 0 else str(elo)]),
		PackedStringArray(["Won and lost", "%d – %d" % [wins, played.size() - wins]])] as Array[PackedStringArray])
	standing.add_child(UIFactory.label("The higher your ELO, the better the people you play with and against, and the more clubs notice you.",
		&"MutedLabel", true))
	var card := UIFactory.card(self, "Last matches")
	if played.is_empty():
		card.add_child(UIFactory.label("No matches yet.", &"MutedLabel"))
		return
	var rows: Array[Array] = []
	for fixture: CareerFixture in played.slice(0, SHOWN):
		var result := fixture.result
		rows.append([GameDate.format_at(fixture.scheduled_day, fixture.kick_off), fixture.setup.away_team_name, map_name(fixture.setup.map_id),
			cell_link("%s %d–%d" % ["Won" if result.winner_side() == "home" else "Lost", result.home_score, result.away_score], &"match_view", {"fixture_id": fixture.setup.fixture_id})])
	link_table(card, PackedStringArray(["Date", "Against", "Map", "Result"]), rows)


func _party() -> Array[String]:
	return invited


func _queue_text() -> String:
	return "Queue solo" if invited.is_empty() else ("Queue as a full team" if invited.size() == MatchLobby.PLACES else "Queue as %d" % (invited.size() + 1))


func _below_queue() -> void:
	pass


## Everybody who can be invited, by where the player knows them from.
func _lobby() -> void:
	var card := UIFactory.card(self, "Your lobby")
	var names: PackedStringArray = ["You"]
	for person: Dictionary in _people:
		if invited.has(str(person["id"])):
			names.append(str(person["nickname"]))
	card.add_child(UIFactory.label("%s%s" % ["  ·  ".join(names), "" if invited.size() == MatchLobby.PLACES
		else "   +  %d found by the queue" % (MatchLobby.PLACES - invited.size())], &"AccentLabel", true))
	for kind: String in KINDS:
		var group := _people.filter(func(person: Dictionary) -> bool: return str(person["kind"]) == kind)
		if group.is_empty():
			continue
		card.add_child(UIFactory.label(KINDS[kind], &"SectionLabel"))
		# Who can come first, otherwise in the order they came.
		group = group.filter(_can_come) + group.filter(func(person: Dictionary) -> bool: return not _can_come(person))
		for person: Dictionary in group:
			card.add_child(_person_row(person))
	if _people.is_empty():
		card.add_child(UIFactory.label("Nobody to invite yet. Play a match and add the people you got on with; once you have a club, your teammates are here too.",
			&"MutedLabel", true))


static func _can_come(person: Dictionary) -> bool:
	return str(person["why"]).is_empty()


func _person_row(person: Dictionary) -> HBoxContainer:
	var id := str(person["id"])
	var why := str(person["why"])
	var state := "Online" if why.is_empty() else why
	var row := _row(person, str(person["club"]) if not str(person["club"]).is_empty() else ("Amateur" if bool(person["amateur"]) else "No club"))
	var shown := UIFactory.label(state, &"AccentLabel" if why.is_empty() else &"MutedLabel")
	shown.custom_minimum_size.x = 220
	row.add_child(shown)
	var inside := invited.has(id)
	var button := UIFactory.button("Remove" if inside else "Invite", &"" if inside else &"AccentButton")
	button.custom_minimum_size.x = 110
	button.disabled = not inside and (not why.is_empty() or invited.size() >= MatchLobby.PLACES)
	button.pressed.connect(func() -> void:
		if inside:
			invited.erase(id)
		else:
			invited.append(id)
		refresh())
	row.add_child(button)
	if str(person["kind"]) == MatchLobby.FRIEND:
		var remove := UIFactory.button("Unfriend")
		remove.pressed.connect(func() -> void: decide(self, _status, &"unfriend", [id]))
		row.add_child(remove)
	return row


## The people from the last matches, to make friends with.
func _met(repo: CareerRepository, me: String) -> void:
	var met := repo.lobby.met(me, MET_SHOWN)
	if met.is_empty():
		return
	var card := UIFactory.card(self, "People you met")
	card.add_child(UIFactory.label("Who you win with, and who sees you play well, is more likely to accept.", &"MutedLabel", true))
	for person: Dictionary in met:
		var id := str(person["person_id"])
		var row := _row(person, "%d with you (%d won), %d against" % [int(person["together"]), int(person["won"]), int(person["against"])])
		var add := UIFactory.button("Add friend")
		add.custom_minimum_size.x = 110
		add.pressed.connect(func() -> void: decide(self, _status, &"befriend", [id]))
		row.add_child(add)
		card.add_child(row)


func _row(person: Dictionary, note: String) -> HBoxContainer:
	var row := UIFactory.hbox(12)
	for column: Array in [[str(person["nickname"]), 150, &""], [CareerCatalog.role_name(StringName(str(person["role"]))), 130, &"MutedLabel"],
			["Rated %d" % int(person["rating"]), 90, &"MutedLabel"]]:
		var label := UIFactory.label(str(column[0]), column[2] as StringName)
		label.custom_minimum_size.x = float(column[1])
		row.add_child(label)
	var about := UIFactory.label(note, &"MutedLabel")
	about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(about)
	return row
