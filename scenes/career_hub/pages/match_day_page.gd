class_name CareerMatchDayPage
extends CareerPage
## The manager's own match, live ([LiveMatch]): rounds as they are played, who is doing well and who is
## rattled, and at half-time, in time-outs and between maps what the manager says and changes. It runs in
## the game that owns the career ([LedMatch]); this page asks, and shows what happened. When a friend manages
## the other team, both can lead. Leaving the page leaves the rest of the match to the staff.

## Seconds between rounds at each speed.
const SPEEDS: Array[Array] = [["Slow", 2.4], ["Normal", 1.2], ["Fast", 0.4]]
const SHOWN_ROUNDS: int = 8

## The match as it is seen here: the real one, or a guest's copy of it.
var live: LiveMatch
var speed: int = 1

var _body: VBoxContainer
var _timer: Timer
var _running: bool = false
var _playing: bool = false
## The rounds went on by themselves until now, because both managers were here.
var _together: bool = false
var _status: String = ""
var _sliders: Dictionary[StringName, HSlider] = {}
## The match itself, null in a friend's career.
var _led: LedMatch
## The match in 3D: kept from round to round, so the map is built once.
var _viewer: MatchViewer
var _watching: bool = false
## A time-out the manager asked for while a round was being shown.
var _wants_timeout: bool = false


func get_page_title() -> String:
	return "Match Day"


func build_page() -> void:
	if add_no_career_notice():
		return
	_body = UIFactory.vbox(18)
	add_child(_body)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(_on_time)
	add_child(_timer)
	if career().is_guest():
		_come_from_afar()
		return
	var me := career().human_manager_id
	_led = CareerSync.host.enter_match(me) if CareerSync.is_hosting() else LedMatch.open(career().repo, me, randi())
	if _led != null:
		live = _led.live
		live.club = career().club_id()
		_led.stepped.connect(_on_stepped)
		_led.changed.connect(_moved)
	_draw_all()


## In a friend's career the match runs on the host's computer; this game follows it.
func _come_from_afar() -> void:
	_body.add_child(UIFactory.label("Going to the match…", &"MutedLabel"))
	var client := CareerSync.client
	var problem := await client.lead()
	# The page may have been closed in the meantime.
	if not is_inside_tree() or career() == null:
		if problem.is_empty():
			client.leave_match()
		return
	_status = problem
	live = client.led
	client.match_moved.connect(_moved)
	_draw_all()


## Leaves the team to its staff (the page closes, or the calendar moves on). A match that has not begun
## waits for the calendar as usual.
func leaving() -> void:
	_stop_watching()
	if live == null:
		return
	var before := live
	_stop_clock()
	live = null
	if career() != null and career().repo == before.repo and before.stage != LiveMatch.Stage.OVER:
		if career().is_guest():
			CareerSync.client.leave_match()
		elif CareerSync.is_hosting():
			CareerSync.host.leave_match(career().human_manager_id)
		else:
			_led.go(career().human_manager_id)
	_led = null
	_status = "You have left the match."
	_draw_all.call_deferred()


func _exit_tree() -> void:
	leaving()


# --- Playing ---------------------------------------------------------------------------------

func _state() -> Dictionary:
	return _led.state() if _led != null else CareerSync.client.led_state


## Whether the other team's manager is at the match too: then the rounds follow each other for both.
func _in_company() -> bool:
	return (_state().get("here", []) as Array).size() > 1


## Asks for something to happen in the match.
func _wish(what: Array) -> void:
	if live == null:
		return
	if _led != null:
		_status = _led.ask(career().human_manager_id, what)
	else:
		var answer := await CareerSync.client.wish(what)
		if not is_inside_tree():
			return
		_status = answer
	_moved()


func _on_stepped(_step: Array, _number: int) -> void:
	_moved()


## The match went on, here or on the host's computer.
func _moved() -> void:
	if live == null:
		return
	var playing := live.stage == LiveMatch.Stage.PLAYING
	var company := _in_company()
	if not playing or company:
		_stop_clock()
	elif _watching:
		pass  # The viewer asks for the next round when this one has been seen.
	elif not _playing or _together:
		_running = true
		_timer.start(float(SPEEDS[speed][1]))
	var goes_on := playing and not _playing and _watching and not company
	_playing = playing
	_together = company
	_draw_all()
	if goes_on:
		watch()


func _stop_clock() -> void:
	_running = false
	if _timer != null:
		_timer.stop()


func run_on(on: bool) -> void:
	_running = on
	if on:
		_timer.start(float(SPEEDS[speed][1]))
	else:
		_timer.stop()
	_draw_all()


func _on_time() -> void:
	if _running and live != null:
		_timer.start(float(SPEEDS[speed][1]))
		step()


## Plays the next round.
func step() -> void:
	_wish(["rounds", 1])


## Plays until something stops the game.
func skip() -> void:
	_wish(["rounds", LiveMatch.MOST_ROUNDS])


# --- Watching in 3D --------------------------------------------------------------------------

## Shows the coming rounds in 3D ([MatchViewer]): each is played when the one before has been seen.
func watch() -> void:
	if live == null or live.stage != LiveMatch.Stage.PLAYING or _in_company():
		return
	run_on(false)
	if _viewer == null:
		_viewer = MatchViewer.new()
		_viewer.round_seen.connect(_watch_next)
		_viewer.closed.connect(_on_viewer_closed)
		_viewer.timeout_wanted.connect(func() -> void:
			_wants_timeout = true
			_viewer.say("You take the time-out after this round."))
		get_tree().root.add_child(_viewer)
	_watching = true
	_watch_next()


func _watch_next() -> void:
	if not _watching or live == null:
		return
	if _wants_timeout:
		_wants_timeout = false
		if live.stage == LiveMatch.Stage.PLAYING:
			await _wish(["timeout"])
	if live == null or live.stage != LiveMatch.Stage.PLAYING or _in_company():
		_rest_viewer()
		return
	await _wish(["rounds", 1])
	if not _watching or live == null:
		return
	var rounds := live.run.engine.replays
	if rounds.is_empty() or rounds[-1].number != live.run.engine.rounds_log.size():
		_status = "This map cannot be watched."
		_viewer.close()
		return
	var names: Array[String] = []
	for team: MatchEngine.SimTeam in live.run.engine.playing_teams():
		names.append(team.name)
	_viewer.hud.buttons[&"timeout"].disabled = live.timeouts[live.club] == 0
	var problem := await _viewer.play(rounds[-1], names)
	if not problem.is_empty() and is_inside_tree():
		_status = problem
		_viewer.close()


## Half-time, a time-out or the end of the map: back to the bench, and to the match when play goes on.
func _rest_viewer() -> void:
	_viewer.visible = false
	_draw_all()


func _on_viewer_closed() -> void:
	_watching = false
	_wants_timeout = false
	if live != null:
		_draw_all()


func _stop_watching() -> void:
	_watching = false
	if _viewer != null:
		_viewer.queue_free()
		_viewer = null


func start_map() -> void:
	_wish(["start"])


func speak(kind: String) -> void:
	_wish(["talk", kind])


func change_style() -> void:
	var style: Dictionary = {}
	for part: StringName in TeamStyle.PARTS:
		style[part] = _sliders[part].value
	await _wish(["style", style])
	if live != null and _status.is_empty():
		_status = "The team knows what you want."
		_draw_all()


# --- Drawing ---------------------------------------------------------------------------------

func _draw_all() -> void:
	for child: Node in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_sliders.clear()
	if live == null and not _status.is_empty():
		_body.add_child(UIFactory.label(_status, &"WarningLabel", true))
		var row := UIFactory.hbox(12)
		_body.add_child(row)
		_button(row, "Go to the match", &"", refresh)
		row.add_child(link("Home", &"home", {}))
		return
	if live == null:
		var none := UIFactory.card(_body, "No match today")
		none.add_child(UIFactory.label("Your team has nothing left to play today.", &"MutedLabel", true))
		none.add_child(link("Home", &"home", {}))
		return
	_head()
	_company()
	if not _status.is_empty():
		_body.add_child(UIFactory.label(_status, &"WarningLabel", true))
	match live.stage:
		LiveMatch.Stage.BEFORE_MAP:
			_before_map()
		LiveMatch.Stage.BREAK:
			_break()
		LiveMatch.Stage.OVER:
			_over()
	if live.run.map_number > 0:
		_map()


func _head() -> void:
	var run := live.run
	var card := UIFactory.card(_body, str(run.fixture["competition_name"]))
	var row := UIFactory.hbox(16)
	card.add_child(row)
	row.add_child(UIFactory.label(run.home.name, &"HeaderLabel"))
	row.add_child(UIFactory.label("%d – %d" % [run.score.x, run.score.y], &"HeaderLabel"))
	row.add_child(UIFactory.label(run.away.name, &"HeaderLabel"))
	var parts: PackedStringArray = []
	for index: int in run.maps.size():
		var text := map_name(run.maps[index])
		if index < run.finished.size():
			var map_score: Vector2i = run.finished[index]["score"]
			text += " %d–%d" % [map_score.x, map_score.y]
		elif index == run.map_number - 1 and run.map_open:
			text += " (now)"
		parts.append(text)
	card.add_child(UIFactory.label("Best of %d · %s" % [int(run.fixture["best_of"]), " · ".join(parts)], &"MutedLabel", true))
	if live.stage != LiveMatch.Stage.PLAYING:
		return
	var controls := UIFactory.hbox(8)
	card.add_child(controls)
	var company := _in_company()
	if not company:
		_button(controls, "Pause" if _running else "Play", &"AccentButton", func() -> void: run_on(not _running))
		_button(controls, "Watch in 3D", &"AccentButton", watch)
		_button(controls, "Next round", &"", step)
		_button(controls, "Skip to the next break", &"", skip)
	var left: int = live.timeouts[live.club]
	_button(controls, "Time-out (%d left)" % left, &"", func() -> void: _wish(["timeout"])).disabled = left == 0
	if company:
		return
	var option := OptionButton.new()
	for entry: Array in SPEEDS:
		option.add_item(str(entry[0]))
	option.select(speed)
	option.item_selected.connect(func(index: int) -> void: speed = index)
	controls.add_child(option)


## Who leads the other team, when that is a friend.
func _company() -> void:
	var rival := live.rival().id
	var human := live.repo.manager.manager_of(rival)
	if human.is_empty() or live.stage == LiveMatch.Stage.OVER:
		return
	var who := live.repo.human_name(human)
	var text := "%s leads %s." % [who, live.rival().name]
	if not (_state().get("here", []) as Array).has(rival):
		text = "%s manages %s but is not at the match: their staff lead the team until they come." % [who, live.rival().name]
	elif live.stage != LiveMatch.Stage.PLAYING:
		var waits := _state().get("ready", []) as Array
		text += " They are ready." if waits.has(rival) else (" You are ready; they are not yet." if waits.has(live.club) else " Play goes on when both of you are ready.")
	_body.add_child(UIFactory.label(text, &"AccentLabel", true))


func _before_map() -> void:
	_next_map()
	UIFactory.key_value_grid(UIFactory.card(_body, live.rival().name), opponent_rows(live.rival().id))


func _next_map() -> void:
	var run := live.run
	var card := UIFactory.card(_body, "Next: %s" % map_name(run.maps[run.map_number]))
	var row := UIFactory.hbox(8)
	card.add_child(row)
	_button(row, "Start the map", &"AccentButton", start_map)
	_button(row, "Leave it to your staff", &"", _leave_it)
	card.add_child(UIFactory.label("You can speak to the team at half-time and in time-outs. Leaving this page once the match has begun leaves the rest to your staff.", &"MutedLabel", true))
	var bench := live.bench()
	if bench.is_empty() or not live.repo.manager.runs(live.club, HumanManager.LINEUP):
		return
	card.add_child(UIFactory.label("CHANGE A PLAYER FOR THIS MATCH", &"SectionLabel"))
	for player: MatchEngine.SimPlayer in live.own_team().players:
		var line := UIFactory.hbox(12)
		card.add_child(line)
		var who := UIFactory.label("%s · %s" % [player.name, CareerCatalog.role_name(player.role)])
		who.custom_minimum_size.x = 260
		line.add_child(who)
		for member: Dictionary in bench:
			var other := member["player"] as CareerRecords.PlayerRecord
			_button(line, "%s in" % other.nickname, &"", func() -> void: _wish(["substitute", player.id, other.id]))


## The staff lead the rest; a friend on the other side plays on.
func _leave_it() -> void:
	if not _in_company():
		_wish(["alone"])
		return
	leaving()


func _break() -> void:
	var card := UIFactory.card(_body, live.break_name)
	if not live.said.has(live.club):
		var row := UIFactory.hbox(8)
		card.add_child(row)
		for kind: String in TeamTalk.KINDS:
			_button(row, TeamTalk.NAMES[kind], &"", func() -> void: speak(kind))
	else:
		var parts: PackedStringArray = []
		for answer: Dictionary in live.said[live.club]:
			parts.append("%s: %s" % [answer["name"], TeamTalk.reaction_word(float(answer["value"]))])
		card.add_child(UIFactory.label(" · ".join(parts), &"AccentLabel", true))
	if live.repo.manager.runs(live.club, HumanManager.TACTICS):
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override(&"h_separation", 18)
		card.add_child(grid)
		for part: StringName in TeamStyle.PARTS:
			grid.add_child(UIFactory.label(TeamStyle.NAMES[part]))
			var slider := HSlider.new()
			slider.max_value = 100
			slider.step = 1
			slider.value = float(live.own_team().style[part])
			slider.custom_minimum_size.x = 340
			slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			grid.add_child(slider)
			_sliders[part] = slider
			var word := UIFactory.label(TeamStyle.word(part, slider.value))
			word.custom_minimum_size.x = 190
			grid.add_child(word)
			slider.value_changed.connect(func(value: float) -> void: word.text = TeamStyle.word(part, value))
		var row := UIFactory.hbox(8)
		card.add_child(row)
		_button(row, "Play this way now", &"", change_style)
		row.add_child(UIFactory.label("The further from what they have drilled, the less sure they are.", &"MutedLabel"))
	_button(card, "Back to the game", &"AccentButton", func() -> void: _wish(["resume"]))


func _over() -> void:
	var problem := str(_state().get("problem", ""))
	if not problem.is_empty():
		_body.add_child(UIFactory.label(problem, &"WarningLabel", true))
	elif _state().get("score", live.run.score) != live.run.score:
		var real: Vector2i = _state()["score"]
		_body.add_child(UIFactory.label("On the host's computer it ended %d–%d, and that is what counts." % [real.x, real.y], &"WarningLabel", true))
	var won := live.maps_won()
	var card := UIFactory.card(_body, "You %s %d–%d" % ["win" if won.x > won.y else "lose", won.x, won.y])
	var row := UIFactory.hbox(12)
	card.add_child(row)
	row.add_child(link("Match report", &"series", {"series_id": int(live.run.fixture["id"])}))
	row.add_child(link("Home", &"home", {}))


func _map() -> void:
	var line := live.timeline()
	var row := UIFactory.hbox(18)
	_body.add_child(row)
	var score := live.run.round_score()
	var feed := UIFactory.card(row, "%s · %d–%d" % [map_name(live.run.maps[live.run.map_number - 1]), score.x, score.y])
	(feed.get_parent() as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if line.is_empty():
		feed.add_child(UIFactory.label("The first round is about to start.", &"MutedLabel"))
	else:
		var rounds := line["rounds"] as Array
		for index: int in range(rounds.size() - 1, maxi(rounds.size() - 1 - SHOWN_ROUNDS, -1), -1):
			_round(feed, line, rounds[index])
	if not live.notes.is_empty():
		feed.add_child(UIFactory.label("\n".join(live.notes), &"MutedLabel", true))
	_players(UIFactory.card(row, "Players"))


## One round in two lines: who won it and how, and who did the damage.
func _round(parent: Control, line: Dictionary, round_data: Dictionary) -> void:
	var teams := line["teams"] as Array
	var players := line["players"] as Array
	var ours := str(teams[int(round_data["winner"])]["id"]) == live.club
	parent.add_child(UIFactory.label("Round %d · %s · %s" % [int(round_data["n"]), teams[int(round_data["winner"])]["name"], MatchTimeline.how_text(str(round_data["how"]))],
		&"AccentLabel" if ours else &"", true))
	var kills: Dictionary[int, int] = {}
	for kill: Array in round_data["kills"] as Array:
		kills[int(kill[1])] = kills.get(int(kill[1]), 0) + 1
	var best: Array[Array] = []
	for who: int in kills:
		if who >= 0:
			best.append([kills[who], str(players[who]["name"])])
	best.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	var names: PackedStringArray = []
	for entry: Array in best.slice(0, 4):
		names.append("%s %d" % [entry[1], entry[0]])
	var parts: PackedStringArray = ["Kills: " + ", ".join(names)] if not names.is_empty() else []
	var buys := round_data.get("buys", []) as Array
	if buys.size() == 2:
		var side := 0 if str(teams[0]["id"]) == live.club else 1
		parts.append("You: %s buy, they: %s buy" % [buys[side], buys[1 - side]])
	parent.add_child(UIFactory.label(" · ".join(parts), &"MutedLabel", true))


func _players(card: VBoxContainer) -> void:
	for team: MatchEngine.SimTeam in [live.own_team(), live.rival()]:
		card.add_child(UIFactory.label(team.name.to_upper(), &"SectionLabel"))
		var grid := GridContainer.new()
		grid.columns = 4 if team == live.own_team() else 3
		grid.add_theme_constant_override(&"h_separation", 18)
		card.add_child(grid)
		for player: MatchEngine.SimPlayer in team.players:
			var line := live.kills_deaths(player.id)
			grid.add_child(UIFactory.label(player.name))
			grid.add_child(UIFactory.label(CareerCatalog.role_name(player.role), &"MutedLabel"))
			grid.add_child(UIFactory.label("%d–%d" % [line.x, line.y]))
			if team == live.own_team():
				var rattled := TeamTalk.rattled(player, team)
				grid.add_child(UIFactory.label("Rattled" if rattled >= 0.4 else ("Tense" if rattled >= 0.15 else "Calm"), &"WarningLabel" if rattled >= 0.4 else &"MutedLabel"))


static func _button(parent: Control, text: String, variation: StringName, act: Callable) -> Button:
	var button := UIFactory.button(text, variation)
	button.pressed.connect(act)
	parent.add_child(button)
	return button
