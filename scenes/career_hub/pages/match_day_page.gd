class_name CareerMatchDayPage
extends CareerPage
## The manager's own match, live ([LiveMatch]): rounds as they are played, who is doing well and who is
## rattled, and at half-time, in time-outs and between maps what the manager says and changes. Leaving the
## page leaves the rest of the match to the staff.

## Seconds between rounds at each speed.
const SPEEDS: Array[Array] = [["Slow", 2.4], ["Normal", 1.2], ["Fast", 0.4]]
const SHOWN_ROUNDS: int = 8

var live: LiveMatch
var speed: int = 1

var _body: VBoxContainer
var _timer: Timer
var _running: bool = false
var _said: Array[Dictionary] = []
var _status: String = ""
var _sliders: Dictionary[StringName, HSlider] = {}


func get_page_title() -> String:
	return "Match Day"


func build_page() -> void:
	if add_no_career_notice():
		return
	var dice := RandomNumberGenerator.new()
	dice.randomize()
	_body = UIFactory.vbox(18)
	add_child(_body)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(_on_time)
	add_child(_timer)
	if career().is_guest():
		_set_up_afar(dice)
		return
	live = LiveMatch.today(career().repo, career().human_manager_id, dice)
	if live != null and CareerSync.host.is_led(int(live.run.fixture["id"])):
		live = null
		_status = "The other manager is leading this match already."
	_draw_all()


## In a friend's career the host sets up the same match with the same dice, to follow it afterwards.
func _set_up_afar(dice: RandomNumberGenerator) -> void:
	_body.add_child(UIFactory.label("Setting up the match…", &"MutedLabel"))
	var dice_seed := dice.randi()
	_status = await CareerSync.client.lead(dice_seed)
	if career() == null:
		return
	if _status.is_empty():
		dice.seed = dice_seed
		live = LiveMatch.today(career().repo, career().human_manager_id, dice)
	_draw_all()


## Ends the match without the manager and saves it (the page closes, or the calendar moves on).
func leaving() -> void:
	if live == null or live.saved or career() == null or career().repo != live.repo:
		return
	_running = false
	# Nobody has turned up yet: the match waits for the calendar as usual.
	if live.run.map_number == 0:
		if career().is_guest():
			CareerSync.client.led(live)
		live = null
		return
	live.finish_alone()
	_save()


func _exit_tree() -> void:
	leaving()


func _save() -> void:
	if live.saved:
		return
	if career().is_guest():
		live.saved = true
		_hand_in()
	elif not live.save():
		_status = "The match could not be saved: %s" % live.repo.db.last_error


## The host writes the match into the world as it was led.
func _hand_in() -> void:
	_status = await CareerSync.client.led(live)
	if live != null and career() != null:
		_draw_all()


# --- Playing ---------------------------------------------------------------------------------

func run_on(on: bool) -> void:
	_running = on
	if on:
		_timer.start(float(SPEEDS[speed][1]))
	else:
		_timer.stop()
	_draw_all()


func _on_time() -> void:
	if not _running:
		return
	step()
	if _running:
		_timer.start(float(SPEEDS[speed][1]))


## Plays the next round and shows it.
func step() -> void:
	live.play_round()
	_after()


## Plays until something stops the game.
func skip() -> void:
	while live.stage == LiveMatch.Stage.PLAYING:
		live.play_round()
	_after()


func _after() -> void:
	if live.stage != LiveMatch.Stage.PLAYING:
		_running = false
		_timer.stop()
		_said = []
	if live.stage == LiveMatch.Stage.OVER:
		_save()
	_draw_all()


func start_map() -> void:
	_status = ""
	live.start_map()
	run_on(true)


func speak(kind: String) -> void:
	_said = live.talk(kind)
	_draw_all()


func change_style() -> void:
	var style: Dictionary = {}
	for part: StringName in TeamStyle.PARTS:
		style[part] = _sliders[part].value
	var problem := live.change_style(style)
	_status = problem if not problem.is_empty() else "The team knows what you want."
	_draw_all()


# --- Drawing ---------------------------------------------------------------------------------

func _draw_all() -> void:
	for child: Node in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_sliders.clear()
	if live == null and not _status.is_empty():
		_body.add_child(UIFactory.label(_status, &"WarningLabel", true))
		return
	if live == null:
		var none := UIFactory.card(_body, "No match today")
		none.add_child(UIFactory.label("Your team has nothing left to play today.", &"MutedLabel", true))
		none.add_child(link("Home", &"home", {}))
		return
	_head()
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
	_button(controls, "Pause" if _running else "Play", &"AccentButton", func() -> void: run_on(not _running))
	_button(controls, "Next round", &"", step)
	_button(controls, "Skip to the next break", &"", skip)
	var left: int = live.timeouts[live.club]
	_button(controls, "Time-out (%d left)" % left, &"", func() -> void:
		if live.call_timeout():
			_after()).disabled = left == 0
	var option := OptionButton.new()
	for entry: Array in SPEEDS:
		option.add_item(str(entry[0]))
	option.select(speed)
	option.item_selected.connect(func(index: int) -> void: speed = index)
	controls.add_child(option)


func _before_map() -> void:
	_next_map()
	UIFactory.key_value_grid(UIFactory.card(_body, live.rival().name), opponent_rows(live.rival().id))


func _next_map() -> void:
	var run := live.run
	var card := UIFactory.card(_body, "Next: %s" % map_name(run.maps[run.map_number]))
	var row := UIFactory.hbox(8)
	card.add_child(row)
	_button(row, "Start the map", &"AccentButton", start_map)
	_button(row, "Leave it to your staff", &"", func() -> void:
		live.finish_alone()
		_after())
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
			_button(line, "%s in" % other.nickname, &"", func() -> void:
				_status = live.substitute(player.id, other.id)
				_draw_all())


func _break() -> void:
	var card := UIFactory.card(_body, live.break_name)
	if live.can_talk:
		var row := UIFactory.hbox(8)
		card.add_child(row)
		for kind: String in TeamTalk.KINDS:
			_button(row, TeamTalk.NAMES[kind], &"", func() -> void: speak(kind))
	elif not _said.is_empty():
		var parts: PackedStringArray = []
		for answer: Dictionary in _said:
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
	_button(card, "Back to the game", &"AccentButton", func() -> void:
		_status = ""
		live.resume()
		run_on(true))


func _over() -> void:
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
