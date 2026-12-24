extends Control
## Career Hub: a manager-game shell. A sidebar of main headings, a top bar with Back / Forward,
## the page title, the date, Holiday and Continue (top right), and a page host.
##
## Every page is opened by route ({page id, args}) and kept in a history, so pages link into
## each other: Teams → a team → its squad → a player → compare, matches, news, and Back again.
## Add a page by writing a CareerPage subclass and adding an entry to PAGES ("group" is the
## sidebar heading; pages without a group are reached through links only; "career" limits a page to a
## Player or a Manager Career).

signal page_changed(page_id: StringName)

const PLAYER: String = "player"
const MANAGER: String = "manager"

const PAGES: Array[Dictionary] = [
	{"id": &"home", "label": "Home", "group": "CAREER", "career": PLAYER, "script": preload("res://scenes/career_hub/pages/home_page.gd")},
	{"id": &"home", "label": "Home", "group": "CAREER", "career": MANAGER, "script": preload("res://scenes/career_hub/pages/manager_home_page.gd")},
	{"id": &"inbox", "label": "Inbox", "group": "CAREER", "script": preload("res://scenes/career_hub/pages/inbox_page.gd")},
	{"id": &"calendar", "label": "Calendar", "group": "CAREER", "script": preload("res://scenes/career_hub/pages/calendar_page.gd")},
	{"id": &"guide", "label": "Guide", "group": "CAREER", "script": preload("res://scenes/career_hub/pages/guide_page.gd")},
	{"id": &"coop", "label": "Friends", "group": "CAREER", "script": preload("res://scenes/career_hub/pages/coop_page.gd")},
	# The player: play, find a team, look the part.
	{"id": &"matchmaking", "label": "Matchmaking", "group": "PLAY", "career": PLAYER, "script": preload("res://scenes/career_hub/pages/matchmaking_page.gd")},
	{"id": &"training", "label": "Training", "group": "PLAY", "career": PLAYER, "script": preload("res://scenes/career_hub/pages/training_page.gd")},
	{"id": &"statistics", "label": "Statistics", "group": "PLAY", "career": PLAYER, "script": preload("res://scenes/career_hub/pages/statistics_page.gd")},
	{"id": &"my_team", "label": "My Team", "group": "TEAM", "career": PLAYER, "script": preload("res://scenes/career_hub/pages/team_page.gd")},
	{"id": &"teammates", "label": "Teammates", "group": "TEAM", "career": PLAYER, "script": preload("res://scenes/career_hub/pages/teammates_page.gd")},
	{"id": &"my_manager", "label": "My Manager", "group": "TEAM", "career": PLAYER, "script": preload("res://scenes/career_hub/pages/my_manager_page.gd")},
	{"id": &"team_week", "label": "Team Week", "group": "TEAM", "career": PLAYER, "script": preload("res://scenes/career_hub/pages/team_week_page.gd")},
	{"id": &"profile", "label": "My Profile", "group": "ME", "career": PLAYER, "script": preload("res://scenes/career_hub/pages/profile_page.gd")},
	{"id": &"my_agent", "label": "My Agent", "group": "ME", "career": PLAYER, "script": preload("res://scenes/career_hub/pages/my_agent_page.gd")},
	{"id": &"fame", "label": "Fans & Sponsors", "group": "ME", "career": PLAYER, "script": preload("res://scenes/career_hub/pages/fame_page.gd")},
	{"id": &"wardrobe", "label": "Wardrobe", "group": "ME", "career": PLAYER, "script": preload("res://scenes/career_hub/pages/wardrobe_page.gd")},
	{"id": &"shopping", "label": "Shopping", "group": "ME", "career": PLAYER, "script": preload("res://scenes/career_hub/pages/shopping_page.gd")},
	{"id": &"locker", "label": "FPS Locker", "group": "ME", "career": PLAYER, "script": preload("res://scenes/career_hub/pages/wardrobe_page.gd")},
	{"id": &"armoury", "label": "Armoury", "group": "ME", "career": PLAYER, "script": preload("res://scenes/career_hub/pages/equipment_page.gd")},
	{"id": &"crates", "label": "Crates", "group": "ME", "career": PLAYER, "script": preload("res://scenes/career_hub/pages/crates_page.gd")},
	# The manager: run a club.
	{"id": &"my_team", "label": "Club", "group": "MY CLUB", "career": MANAGER, "script": preload("res://scenes/career_hub/pages/team_page.gd")},
	{"id": &"squad", "label": "Squad & Tactics", "group": "MY CLUB", "career": MANAGER, "script": preload("res://scenes/career_hub/pages/squad_page.gd")},
	{"id": &"team_week", "label": "Training Week", "group": "MY CLUB", "career": MANAGER, "script": preload("res://scenes/career_hub/pages/team_week_page.gd")},
	{"id": &"transfers", "label": "Transfers & Contracts", "group": "MY CLUB", "career": MANAGER, "script": preload("res://scenes/career_hub/pages/transfers_page.gd")},
	{"id": &"boardroom", "label": "Boardroom", "group": "MY CLUB", "career": MANAGER, "script": preload("res://scenes/career_hub/pages/boardroom_page.gd")},
	{"id": &"staff", "label": "Staff", "group": "MY CLUB", "career": MANAGER, "script": preload("res://scenes/career_hub/pages/staff_page.gd")},
	{"id": &"manager_career", "label": "My Career", "group": "ME", "career": MANAGER, "script": preload("res://scenes/career_hub/pages/manager_page.gd")},
	{"id": &"achievements", "label": "Achievements", "group": "ME", "script": preload("res://scenes/career_hub/pages/achievements_page.gd")},
	{"id": &"review", "label": "Year in Review", "group": "ME", "script": preload("res://scenes/career_hub/pages/review_page.gd")},
	{"id": &"following", "label": "Following", "group": "ME", "script": preload("res://scenes/career_hub/pages/following_page.gd")},
	{"id": &"feed", "label": "The Feed", "group": "WORLD", "script": preload("res://scenes/career_hub/pages/feed_page.gd")},
	{"id": &"competitions", "label": "Competitions", "group": "WORLD", "script": preload("res://scenes/career_hub/pages/competitions_page.gd")},
	{"id": &"rankings", "label": "World Ranking", "group": "WORLD", "script": preload("res://scenes/career_hub/pages/rankings_page.gd")},
	{"id": &"nations", "label": "National Teams", "group": "WORLD", "script": preload("res://scenes/career_hub/pages/nations_page.gd")},
	{"id": &"hall", "label": "Hall of Fame", "group": "WORLD", "script": preload("res://scenes/career_hub/pages/hall_page.gd")},
	{"id": &"teams", "label": "Teams", "group": "WORLD", "script": preload("res://scenes/career_hub/pages/teams_page.gd")},
	{"id": &"players", "label": "Players", "group": "WORLD", "script": preload("res://scenes/career_hub/pages/players_page.gd")},
	{"id": &"amateurs", "label": "Amateur scene", "group": "WORLD", "script": preload("res://scenes/career_hub/pages/amateurs_page.gd")},
	{"id": &"news", "label": "News", "group": "WORLD", "script": preload("res://scenes/career_hub/pages/news_page.gd")},
	# Reached through links.
	{"id": &"staff", "label": "Staff", "group": "", "career": PLAYER, "script": preload("res://scenes/career_hub/pages/staff_page.gd")},
	{"id": &"match_day", "label": "Match Day", "group": "", "career": MANAGER, "script": preload("res://scenes/career_hub/pages/match_day_page.gd")},
	{"id": &"team", "label": "Team", "group": "", "script": preload("res://scenes/career_hub/pages/team_page.gd")},
	{"id": &"player", "label": "Player", "group": "", "script": preload("res://scenes/career_hub/pages/player_page.gd")},
	{"id": &"compare", "label": "Compare players", "group": "", "script": preload("res://scenes/career_hub/pages/compare_page.gd")},
	{"id": &"series", "label": "Match report", "group": "", "script": preload("res://scenes/career_hub/pages/series_page.gd")},
	{"id": &"match_view", "label": "Round by round", "group": "", "script": preload("res://scenes/career_hub/pages/match_view_page.gd")},
]

const DEFAULT_PAGE: StringName = &"home"
const HISTORY_LIMIT: int = 60
## Holiday lengths offered (label, days; 0 = until the next inbox message).
const HOLIDAY_OPTIONS: Array[Array] = [["Until the next inbox message", 0], ["1 week", 7], ["2 weeks", 14],
	["1 month", 30], ["3 months", 91], ["6 months", 182], ["Until the end of the year", -1]]

var current_page_id: StringName = &""
var current_page: CareerPage
var main_menu_button: Button
## Away from the computer, into the human's room.
var room_button: Button
var continue_button: Button
var holiday_button: Button
var back_button: Button
var forward_button: Button
## Opens the guide at the topic of this page.
var guide_button: Button
## Finds anybody and anything by name ([CareerSearch]).
var search_edit: LineEdit
var search_results: VBoxContainer
var _search_panel: PanelContainer
## Why the last Continue / Holiday stopped (shown under the top bar).
var status_label: Label
var _match_notice: String = ""
var holiday_panel: PopupPanel
var holiday_choice: OptionButton
var holiday_simulate: CheckBox

## Sidebar groups the player collapsed (kept for the session, across page and scene changes).
static var collapsed_groups: Dictionary[String, bool] = {}

var _history: Array[Dictionary] = []
var _history_index: int = -1
var _action_count: Label
var _nav_buttons: Dictionary[StringName, Button] = {}
var _nav_group := ButtonGroup.new()
var _group_boxes: Dictionary[String, VBoxContainer] = {}
var _group_headings: Dictionary[String, Button] = {}
var _date_label: Label
var _page_title: Label
var _page_holder: MarginContainer
var _scroll: ScrollContainer
var _days_pass: Control
## Asks whether to join the match a friend is starting (null when nothing is asked).
var match_call_dialog: ConfirmationDialog


func _ready() -> void:
	add_to_group(&"career_hub")
	_build_layout()
	show_page(DEFAULT_PAGE)
	CareerSync.people_changed.connect(_on_people_changed)
	CareerSync.world_changed.connect(_on_world_changed)
	CareerSync.moving_changed.connect(_on_moving_changed)
	App.match_call_changed.connect(_on_match_called)
	_on_people_changed()
	grant_character_unlocks()
	_on_match_called()
	var wanted := App.hub_page
	App.hub_page = &""
	var args := App.hub_args
	App.hub_args = {}
	if wanted == App.HUB_CONTINUE:
		_on_continue_pressed.call_deferred()
	elif wanted != &"" and not _find_page(wanted).is_empty():
		navigate(wanted, args)


## A friend is starting a match this player is in: a bot plays for them unless they join.
func _on_match_called() -> void:
	var call := App.open_match_call()
	if match_call_dialog != null:
		match_call_dialog.queue_free()
		match_call_dialog = null
	if call.is_empty() or not is_inside_tree():
		return
	match_call_dialog = ConfirmationDialog.new()
	match_call_dialog.title = "Your match is starting"
	match_call_dialog.dialog_text = "%s\n\nYour friend is waiting for you. Without you a bot plays your part." % call["title"]
	match_call_dialog.ok_button_text = "Join the match"
	match_call_dialog.cancel_button_text = "Not this time"
	match_call_dialog.confirmed.connect(_join_match)
	match_call_dialog.canceled.connect(func() -> void: App.match_call = {})
	add_child(match_call_dialog)
	match_call_dialog.popup_centered.call_deferred(Vector2i(480, 0))


func _join_match() -> void:
	if App.answer_match_call() != OK:
		status_label.text = "The match has already begun without you."


## Character items earned by what the human has done in this career, added to the player's
## cosmetic profile when the hub opens (after every match). Returns the items newly granted.
func grant_character_unlocks() -> Array[String]:
	var granted: Array[String] = []
	if App.career == null or App.career.repo == null or App.career.human_player_id.is_empty() 			or not (App.career.is_guest() or is_player_save(App.career.repo.db.path)):
		return granted
	var profile := CosmeticProfile.current()
	var catalog := CharacterCatalog.shared()
	granted = CharacterUnlocks.grant_earned(catalog, profile.owned_character_items,
		CareerUnlockProgress.of(App.career.repo, App.career.human_player_id))
	if granted.is_empty():
		return granted
	profile.save()
	var names: PackedStringArray = []
	for item_id: String in granted:
		names.append(catalog.display_name(item_id))
	var notice := AcceptDialog.new()
	notice.title = "Character items unlocked"
	notice.dialog_text = "Earned in your career, now in the Character Creator:
" + ", ".join(names)
	add_child(notice)
	notice.popup_centered.call_deferred(Vector2i(460, 0))
	return granted


## Whether a career database is one of the player's own saves (user://careers). Careers made
## elsewhere (tests, tools) never grant items to the player's profile.
static func is_player_save(database_path: String) -> bool:
	return not database_path.is_empty() and ProjectSettings.globalize_path(database_path).simplify_path() 		.begins_with(ProjectSettings.globalize_path(CareerSaves.ROOT).simplify_path() + "/")


## Displays the page with [param page_id] (no arguments). Returns false if no such page exists.
func show_page(page_id: StringName) -> bool:
	return navigate(page_id, {})


## Opens a route and records it in the history. Returns false if no such page exists.
func navigate(page_id: StringName, route_args: Dictionary = {}) -> bool:
	if _find_page(page_id).is_empty():
		push_error("CareerHub: unknown page '%s'" % page_id)
		return false
	_history.resize(_history_index + 1)
	_history.append({"page": page_id, "args": route_args.duplicate()})
	if _history.size() > HISTORY_LIMIT:
		_history.pop_front()
	_history_index = _history.size() - 1
	return _open(_history[_history_index])


## The guide's topic about the open page, or "".
func _guide_topic() -> String:
	return CareerGuide.for_page(current_page_id, App.has_career() and App.career.is_manager())


func can_go_back() -> bool:
	return _history_index > 0


func go_back() -> bool:
	if not can_go_back():
		return false
	_history_index -= 1
	return _open(_history[_history_index])


func go_forward() -> bool:
	if _history_index >= _history.size() - 1:
		return false
	_history_index += 1
	return _open(_history[_history_index])


## Rebuilds the current page (after the date moved).
func refresh() -> void:
	if _history_index >= 0:
		_open(_history[_history_index])


## Top-bar Continue: time passes until something needs the player, then refreshes the page.
func continue_on() -> Dictionary:
	_leave_page()
	var run := App.begin_continue()
	run.run_all()
	return _continued(run)


## Continue with the time shown on the calendar overlay ([CareerCalendarOverlay]).
func continue_shown() -> void:
	_leave_page()
	var run := App.begin_continue()
	await CareerCalendarOverlay.play(self, run)
	_continued(run)


# --- With friends ----------------------------------------------------------------------------

## The top bar's button: Continue, or with friends in the career "ready": time passes once everyone is.
func _on_continue_pressed() -> void:
	if not CareerSync.has_company():
		continue_shown()
		return
	var on := not CareerSync.is_ready_on()
	if on:
		_leave_page()
	CareerSync.set_ready(on)


func _on_people_changed() -> void:
	if continue_button == null or not is_inside_tree():
		return
	var company := CareerSync.has_company()
	holiday_button.visible = not company
	if not company:
		continue_button.text = "Continue  ▸"
		continue_button.tooltip_text = "Let time pass until something needs you (Space)."
		return
	var here := CareerSync.people().filter(func(person: Dictionary) -> bool: return bool(person["here"]))
	_show_who_waits(here)
	var ready_count := here.filter(func(person: Dictionary) -> bool: return bool(person["ready"])).size()
	continue_button.text = "%s  %d/%d" % ["Ready  ✓" if CareerSync.is_ready_on() else "Ready?", ready_count, here.size()]
	continue_button.tooltip_text = "Time passes when everyone here is ready. Press again if you are not done yet."
	if CareerSync.is_hosting() and CareerSync.host.everyone_ready() and not CareerSync.host.moving:
		_continue_together()


## Says that a friend is at the match against this manager's team, for as long as they are missed there.
func _show_who_waits(here: Array[Dictionary]) -> void:
	var notice := ""
	for person: Dictionary in here:
		if str(person.get("waits_for", "")) == App.career.human_id():
			notice = "%s is at the match against your team. Go to Match Day to lead yours." % person["name"]
	if not notice.is_empty() or status_label.text == _match_notice:
		status_label.text = notice
	_match_notice = notice


## The host runs the calendar for everybody; it stops for whoever is needed first.
func _continue_together() -> void:
	var host := CareerSync.host
	host.set_moving(true)
	_leave_page()
	var run := App.begin_continue()
	run.friends = host.friends_here()
	await CareerCalendarOverlay.play(self, run)
	host.set_moving(false)
	if is_inside_tree():
		_continued(run)


func _exit_tree() -> void:
	# Left while the days passed: the overlay has finished them.
	if CareerSync.is_hosting():
		CareerSync.host.set_moving(false)


## Someone else changed the world. What is being typed, chosen or led is left alone.
func _on_world_changed() -> void:
	if not is_inside_tree():
		return
	_refresh_date()
	var focus := get_viewport().gui_get_focus_owner()
	if current_page_id in [&"match_day", &"wardrobe", &"locker", &"shopping", &"crates", &"armoury"] or focus is LineEdit or focus is Range or focus is OptionButton or focus is CheckBox:
		return
	var place := _scroll.scroll_vertical
	refresh()
	_scroll.set_deferred(&"scroll_vertical", place)


## A guest sees that time passes, and afterwards why it stopped.
func _on_moving_changed(on: bool) -> void:
	if not is_inside_tree():
		return
	if _days_pass != null:
		_days_pass.queue_free()
		_days_pass = null
	if on:
		_days_pass = ColorRect.new()
		(_days_pass as ColorRect).color = Color(0, 0, 0, 0.6)
		_days_pass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var text := UIFactory.label("Time is passing…", &"HeaderLabel")
		text.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		text.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_days_pass.add_child(text)
		add_child(_days_pass)
	elif App.has_career():
		var repo := App.career.repo
		status_label.text = CalendarRun.news_for(repo, App.career.human_id(), repo.current_day())
		_refresh_date()
		refresh()


## A page in the middle of something finishes it before days pass.
func _leave_page() -> void:
	if current_page != null:
		current_page.leaving()


func _continued(run: CalendarRun) -> Dictionary:
	var outcome := App.finish_calendar_run(run)
	status_label.text = str(outcome["reason"]) if not bool(outcome["ok"]) else "%s · %s" % [run.passed(), outcome["reason"]]
	refresh()
	return outcome


## Holiday: [param days] > 0 runs that many days, 0 runs until the next inbox message, -1 to the
## end of the year. [param simulate_matches] (development) simulates your matches instead of
## stopping for them.
func go_on_holiday(days: int, simulate_matches: bool) -> Dictionary:
	_leave_page()
	var run := App.begin_holiday(days, simulate_matches)
	run.run_all()
	return _back_from_holiday(run)


## A holiday with each day shown on the calendar overlay.
func holiday_shown(days: int, simulate_matches: bool) -> void:
	if holiday_panel != null:
		holiday_panel.hide()
	_leave_page()
	var run := App.begin_holiday(days, simulate_matches)
	await CareerCalendarOverlay.play(self, run)
	_back_from_holiday(run)


func _back_from_holiday(run: CalendarRun) -> Dictionary:
	var outcome := App.finish_calendar_run(run)
	status_label.text = "Holiday: %s" % outcome["reason"]
	if holiday_panel != null:
		holiday_panel.hide()
	refresh()
	return outcome


func _open(route: Dictionary) -> bool:
	var page_id := route["page"] as StringName
	var entry := _find_page(page_id)
	if entry.is_empty():
		return false
	if current_page != null:
		_page_holder.remove_child(current_page)
		current_page.queue_free()
	var script := entry["script"] as GDScript
	var page := script.new() as CareerPage
	page.args = (route["args"] as Dictionary).merged({"_page": String(page_id)}, true)
	page.build_page()
	_page_holder.add_child(page)
	current_page = page
	current_page_id = page_id
	_page_title.text = page.get_page_title()
	_page_title.tooltip_text = _page_title.text
	var parents := {&"team": &"teams", &"player": &"players", &"compare": &"players",
		&"series": &"competitions", &"match_view": &"competitions", &"match_day": &"home", &"staff": &"teams" if not _nav_buttons.has(&"staff") else &"staff"}
	var active: StringName = parents.get(page_id, page_id)
	guide_button.visible = not _guide_topic().is_empty()
	_refresh_actions()
	if page is CareerHomePage:
		(page as CareerHomePage).actions_changed.connect(_refresh_actions)
	# set_pressed_no_signal does not release the other buttons in the group, so do it explicitly.
	for id: StringName in _nav_buttons:
		_nav_buttons[id].set_pressed_no_signal(id == active)
	back_button.disabled = not can_go_back()
	forward_button.disabled = _history_index >= _history.size() - 1
	_scroll.scroll_vertical = 0
	page_changed.emit(page_id)
	return true


func _find_page(page_id: StringName) -> Dictionary:
	for entry: Dictionary in PAGES:
		if entry["id"] == page_id and _in_this_career(entry):
			return entry
	return {}


## What a page is called in the sidebar of this career, or "" when it is not there.
func menu_label(page_id: StringName) -> String:
	var entry := _find_page(page_id)
	return "" if entry.is_empty() or str(entry["group"]).is_empty() else str(entry["label"])


static func _in_this_career(entry: Dictionary) -> bool:
	return not entry.has("career") or str(entry["career"]) == (MANAGER if App.has_career() and App.career.is_manager() else PLAYER)


func _build_layout() -> void:
	var background := PanelContainer.new()
	background.theme_type_variation = &"BackgroundPanel"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var root := UIFactory.hbox(0)
	background.add_child(root)
	root.add_child(_build_sidebar())

	var main := UIFactory.vbox(0)
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(main)
	main.add_child(_build_top_bar())
	var status_margin := MarginContainer.new()
	status_margin.add_theme_constant_override(&"margin_left", 28)
	status_margin.add_theme_constant_override(&"margin_top", 6)
	status_label = UIFactory.label("", &"WarningLabel", true)
	status_margin.add_child(status_label)
	main.add_child(status_margin)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Sideways only when a page is wider than the window (a large interface): the top bar always stays in reach.
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	main.add_child(_scroll)

	_page_holder = MarginContainer.new()
	_page_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		_page_holder.add_theme_constant_override(side, 28)
	_scroll.add_child(_page_holder)
	_build_holiday_panel()
	_build_search_panel()


func _refresh_actions() -> void:
	var count := CareerInboxPage.actions(App.career).size() if App.has_career() else 0
	_action_count.text = str(count)
	_action_count.get_parent().visible = count > 0
	_nav_buttons[&"inbox"].tooltip_text = "%d items need your attention" % count


func _build_sidebar() -> Control:
	var sidebar := PanelContainer.new()
	sidebar.theme_type_variation = &"SidebarPanel"
	sidebar.custom_minimum_size.x = 256

	var column := UIFactory.vbox(2)
	sidebar.add_child(column)

	var logo_margin := MarginContainer.new()
	logo_margin.add_theme_constant_override(&"margin_left", 20)
	logo_margin.add_theme_constant_override(&"margin_bottom", 10)
	var logo_box := UIFactory.vbox(0)
	logo_box.add_child(UIFactory.label("FRAG TO FAME", &"LogoLabel"))
	logo_box.add_child(UIFactory.label("MANAGER CAREER" if App.has_career() and App.career.is_manager() else "PLAYER CAREER", &"Kicker"))
	logo_margin.add_child(logo_box)
	column.add_child(logo_margin)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	var sections := UIFactory.vbox(0)
	sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(sections)
	var group := ""
	var group_box: VBoxContainer
	for entry: Dictionary in PAGES:
		if str(entry["group"]).is_empty() or not _in_this_career(entry):
			continue
		if str(entry["group"]) != group:
			group = str(entry["group"])
			var heading_margin := MarginContainer.new()
			heading_margin.add_theme_constant_override(&"margin_top", 8)
			var heading := UIFactory.button("", &"SidebarHeadingButton")
			heading.alignment = HORIZONTAL_ALIGNMENT_LEFT
			heading.tooltip_text = "Show or hide %s" % group.capitalize()
			var group_id := group
			heading.pressed.connect(func() -> void: toggle_group(group_id))
			heading_margin.add_child(heading)
			sections.add_child(heading_margin)
			group_box = UIFactory.vbox(1)
			sections.add_child(group_box)
			_group_boxes[group] = group_box
			_group_headings[group] = heading
		var page_id := entry["id"] as StringName
		var b := UIFactory.button(entry["label"] as String, &"SidebarButton")
		b.icon = UIFactory.icon(page_id)
		if page_id == &"inbox":
			var count := PanelContainer.new()
			count.theme_type_variation = &"ActionCount"
			count.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(count)
			_action_count = UIFactory.label("", &"AccentLabel")
			count.add_child(_action_count)
			count.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
			count.offset_right = -16
			count.offset_left = -42
			count.offset_top = -12
			count.offset_bottom = 12
			_action_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			count.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		b.toggle_mode = true
		b.button_group = _nav_group
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func() -> void: navigate(page_id, {}))
		group_box.add_child(b)
		_nav_buttons[page_id] = b
	for id: String in _group_boxes:
		_show_group(id)



	var footer_margin := MarginContainer.new()
	footer_margin.add_theme_constant_override(&"margin_left", 16)
	footer_margin.add_theme_constant_override(&"margin_right", 16)
	main_menu_button = UIFactory.button("◂  Main Menu")
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	var footer := UIFactory.vbox(8)
	footer_margin.add_child(footer)
	if App.has_career():
		room_button = UIFactory.button("Your room" if App.world_place in [&"", &"home"] else "Walk on")
		room_button.tooltip_text = "Get up from the computer and walk around."
		room_button.pressed.connect(func() -> void: App.go_to(App.SCENE_WORLD))
		footer.add_child(room_button)
	footer.add_child(main_menu_button)
	column.add_child(footer_margin)
	return sidebar


## Expands or collapses a sidebar heading's pages. Returns true when the group is now open.
func toggle_group(group: String) -> bool:
	if not _group_boxes.has(group):
		return false
	collapsed_groups[group] = not bool(collapsed_groups.get(group, false))
	_show_group(group)
	return not collapsed_groups[group]


func _show_group(group: String) -> void:
	var collapsed := bool(collapsed_groups.get(group, false))
	_group_boxes[group].visible = not collapsed
	_group_headings[group].text = "%s  %s" % ["▸" if collapsed else "▾", group]


func _build_top_bar() -> Control:
	var bar := PanelContainer.new()
	bar.theme_type_variation = &"TopBarPanel"
	var row := UIFactory.hbox(12)
	bar.add_child(row)

	back_button = UIFactory.button("◂")
	back_button.tooltip_text = "Back (Alt+Left, or the side button of the mouse)"
	back_button.pressed.connect(func() -> void: go_back())
	row.add_child(back_button)
	forward_button = UIFactory.button("▸")
	forward_button.tooltip_text = "Forward (Alt+Right)"
	forward_button.pressed.connect(func() -> void: go_forward())
	row.add_child(forward_button)
	_page_title = UIFactory.label("", &"HeaderLabel")
	_page_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(_page_title)
	if App.has_career():
		search_edit = LineEdit.new()
		search_edit.placeholder_text = "Search  (Ctrl+F)"
		search_edit.custom_minimum_size.x = 210
		search_edit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		search_edit.text_changed.connect(_search)
		search_edit.text_submitted.connect(func(_text: String) -> void: _open_first_result())
		search_edit.focus_exited.connect(func() -> void: _leave_search.call_deferred())
		row.add_child(search_edit)
	guide_button = UIFactory.button("?")
	guide_button.tooltip_text = "How this works"
	guide_button.pressed.connect(func() -> void: navigate(&"guide", {"topic": _guide_topic()}))
	row.add_child(guide_button)

	if App.has_career():
		_date_label = UIFactory.label("", &"AccentLabel")
		_date_label.custom_minimum_size.x = 270
		_date_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_date_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_date_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_date_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(_date_label)
		_refresh_date()
		App.career_day_changed.connect(_refresh_date)
		holiday_button = UIFactory.button("Holiday")
		holiday_button.tooltip_text = "Go on holiday: until your next inbox message or for a set time."
		holiday_button.pressed.connect(_show_holiday)
		row.add_child(holiday_button)
		continue_button = UIFactory.button("Continue  ▸", &"PrimaryAction")
		continue_button.tooltip_text = "Let time pass until something needs you."
		continue_button.pressed.connect(_on_continue_pressed)
		row.add_child(continue_button)
	else:
		var badge := PanelContainer.new()
		badge.theme_type_variation = &"DevBadgePanel"
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge.add_child(UIFactory.label("NO CAREER OPEN", &"WarningLabel"))
		row.add_child(badge)
	return bar


func _build_search_panel() -> void:
	_search_panel = PanelContainer.new()
	_search_panel.theme_type_variation = &"CardPanel"
	_search_panel.visible = false
	_search_panel.custom_minimum_size.x = 460
	search_results = UIFactory.vbox(2)
	_search_panel.add_child(search_results)
	add_child(_search_panel)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or search_edit == null:
		return
	if key.keycode == KEY_F and key.is_command_or_control_pressed():
		search_edit.grab_focus()
		search_edit.select_all()
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_ESCAPE and _search_panel.visible:
		close_search()
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_SPACE and not key.echo and _calm():
		_on_continue_pressed()
		get_viewport().set_input_as_handled()
	elif key.alt_pressed and key.keycode in [KEY_LEFT, KEY_RIGHT]:
		if key.keycode == KEY_LEFT:
			go_back()
		else:
			go_forward()
		get_viewport().set_input_as_handled()


## A button that was clicked with the mouse keeps the focus, and would take the Space bar for itself. Only one that was reached with
## the keyboard (its outline shows) should get it.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or key.keycode != KEY_SPACE or not key.pressed or key.echo:
		return
	var focused := get_viewport().gui_get_focus_owner() as BaseButton
	if focused != null and not focused.has_focus(true) and _calm():
		get_viewport().set_input_as_handled()
		_on_continue_pressed()


## The side buttons of a mouse go back and forward.
func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed:
		return
	if click.button_index == MOUSE_BUTTON_XBUTTON1:
		go_back()
	elif click.button_index == MOUSE_BUTTON_XBUTTON2:
		go_forward()


## No dialog is open and no time is passing, so that a key may start it.
func _calm() -> bool:
	return is_visible_in_tree() and not holiday_panel.visible and match_call_dialog == null and _days_pass == null and get_tree().get_nodes_in_group(CareerCalendarOverlay.GROUP).is_empty()


## Shows what fits [param text] under the search field.
func _search(text: String) -> void:
	for child: Node in search_results.get_children():
		search_results.remove_child(child)
		child.queue_free()
	var pages: Array[Dictionary] = []
	for entry: Dictionary in PAGES:
		if not str(entry["group"]).is_empty() and _in_this_career(entry):
			pages.append(entry)
	for found: Dictionary in CareerSearch.find(App.career.repo, text, pages):
		var button := UIFactory.button("%s  ·  %s" % [found["label"], found["detail"] if not str(found["detail"]).is_empty() else CareerSearch.KIND_NAMES[str(found["kind"])]], &"SidebarButton")
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.tooltip_text = CareerSearch.KIND_NAMES[str(found["kind"])]
		button.pressed.connect(func() -> void:
			close_search()
			navigate(found["route"] as StringName, found["args"] as Dictionary))
		button.focus_exited.connect(func() -> void: _leave_search.call_deferred())
		search_results.add_child(button)
	if search_results.get_child_count() == 0 and text.strip_edges().length() >= CareerSearch.LEAST_LETTERS:
		search_results.add_child(UIFactory.label("Nothing by that name.", &"MutedLabel"))
	_search_panel.visible = search_results.get_child_count() > 0
	_search_panel.reset_size()
	_search_panel.global_position = search_edit.global_position + Vector2(0, search_edit.size.y + 4)


func _open_first_result() -> void:
	for child: Node in search_results.get_children():
		if child is Button:
			(child as Button).pressed.emit()
			return


func close_search() -> void:
	_search_panel.visible = false
	search_edit.text = ""
	search_edit.release_focus()


## Clicking or tabbing away closes the results; moving into them does not.
func _leave_search() -> void:
	if not is_inside_tree() or not _search_panel.visible:
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus != search_edit and (focus == null or not _search_panel.is_ancestor_of(focus)):
		_search_panel.visible = false


func _build_holiday_panel() -> void:
	holiday_panel = PopupPanel.new()
	var box := UIFactory.vbox(10)
	box.custom_minimum_size = Vector2(360, 0)
	holiday_panel.add_child(box)
	box.add_child(UIFactory.label("HOLIDAY", &"SectionLabel"))
	box.add_child(UIFactory.label("Days pass on their own. Your own matches still stop the holiday so you can play them.",
		&"MutedLabel", true))
	holiday_choice = OptionButton.new()
	for option: Array in HOLIDAY_OPTIONS:
		holiday_choice.add_item(str(option[0]))
	box.add_child(holiday_choice)
	holiday_simulate = CheckBox.new()
	holiday_simulate.text = "Simulate my matches (testing)"
	holiday_simulate.visible = App.can_skip_matches()
	box.add_child(holiday_simulate)
	var go_button := UIFactory.button("Go on holiday", &"AccentButton")
	go_button.pressed.connect(func() -> void:
		holiday_shown(int(HOLIDAY_OPTIONS[holiday_choice.selected][1]), holiday_simulate.button_pressed))
	box.add_child(go_button)
	add_child(holiday_panel)


func _show_holiday() -> void:
	holiday_panel.popup_centered()


func _refresh_date() -> void:
	if _date_label == null or not App.has_career():
		return
	var repo := App.career.repo
	_date_label.text = GameDate.format_long(repo.current_day()) + "  ·  " + GameDate.clock(repo.clock()) + "  ·  " + repo.meta_value("save_name", "Career")
	_date_label.tooltip_text = _date_label.text


func _on_main_menu_pressed() -> void:
	App.go_to(App.SCENE_MAIN_MENU)
