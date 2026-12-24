extends Control
## Main menu: entry point into the three game environments.

## The two careers, and the one that is open (null when none is).
var career_button: Button
var manager_button: Button
var resume_button: Button
var sandbox_button: Button
var studio_button: Button
var database_button: Button
var community_button: Button
var settings_button: Button
var credits_button: Button
var armoury_button: Button
var aim_button: Button
## Developer tools (marked as such): the Character Creator.
var character_creator_button: Button
var quit_button: Button


func _ready() -> void:
	_build()
	(resume_button if resume_button != null else career_button).grab_focus.call_deferred()


func _build() -> void:
	var background := PanelContainer.new()
	background.theme_type_variation = &"BackgroundPanel"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var center := CenterContainer.new()
	background.add_child(center)
	var column := UIFactory.vbox(22)
	column.custom_minimum_size.x = 1200
	center.add_child(column)
	var masthead := UIFactory.hbox(24)
	column.add_child(masthead)
	masthead.add_child(UIFactory.label("FRAG TO FAME", &"MenuTitle"))
	masthead.add_child(UIFactory.expand_spacer())
	masthead.add_child(UIFactory.label("FPS Career Simulator", &"SubtitleLabel"))

	var body := UIFactory.hbox(28)
	column.add_child(body)
	var feature := UIFactory.vbox(0)
	feature.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(feature)
	var art := TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art.texture = _cup()
	feature.add_child(art)
	var career := UIFactory.card(feature)
	if App.has_career():
		resume_button = UIFactory.button("Continue  %s" % App.career.repo.meta_value("save_name", "your career"), &"PrimaryAction")
		resume_button.pressed.connect(func() -> void: App.open_career_hub())
		career.add_child(resume_button)
	var modes := UIFactory.hbox(18)
	career.add_child(modes)
	career_button = _mode(modes, "Player Career", "Climb the matchmaking ranks, win a place in a professional team and play for trophies in first person.", "player")
	manager_button = _mode(modes, "Manager Career", "Take over a club or start your own, build a team and lead it to trophies.", "manager")

	var tools := UIFactory.vbox(10)
	tools.custom_minimum_size.x = 460
	body.add_child(tools)
	tools.add_child(UIFactory.label("PLAY   /   CUSTOMISE", &"Kicker"))
	sandbox_button = _menu_button(tools, "FPS Sandbox", &"training", _on_sandbox_pressed)
	aim_button = _menu_button(tools, "Aim Trainer", &"matchmaking", func() -> void: App.go_to(App.SCENE_AIM_TRAINER))
	armoury_button = _menu_button(tools, "Armoury", &"armoury", func() -> void: App.go_to(App.SCENE_ARMOURY))
	community_button = _menu_button(tools, "Community Content", &"coop", func() -> void: App.go_to(App.SCENE_COMMUNITY))
	tools.add_child(HSeparator.new())
	tools.add_child(UIFactory.label("CREATION TOOLS", &"Kicker"))
	studio_button = _menu_button(tools, "Creation Studio", &"studio", _on_studio_pressed)
	database_button = _menu_button(tools, "Database Editor", &"database", func() -> void: App.go_to(App.SCENE_DATABASE_EDITOR))
	character_creator_button = _menu_button(tools, "Character Creator  ·  developer tool", &"profile",
		func() -> void: App.go_to(App.SCENE_CHARACTER_CREATOR))
	character_creator_button.tooltip_text = "Developer preview of the character models"
	column.add_child(HSeparator.new())
	var footer := UIFactory.hbox(14)
	column.add_child(footer)
	footer.add_child(UIFactory.label("v%s  ·  Alpha development build" % App.VERSION, &"MutedLabel"))
	footer.add_child(UIFactory.expand_spacer())
	credits_button = UIFactory.button("Credits")
	credits_button.pressed.connect(func() -> void: App.go_to(App.SCENE_CREDITS))
	footer.add_child(credits_button)
	settings_button = UIFactory.button("Settings")
	settings_button.pressed.connect(_on_settings_pressed)
	footer.add_child(settings_button)
	quit_button = UIFactory.button("Quit")
	quit_button.pressed.connect(_on_quit_pressed)
	footer.add_child(quit_button)


## A faceted tournament cup under the arena lights.
static func _cup() -> Texture2D:
	var image := Image.new()
	image.load_svg_from_string("""<svg xmlns="http://www.w3.org/2000/svg" width="720" height="320" viewBox="0 0 720 320">
	<defs>
	<linearGradient id="sky" x2="0" y2="1"><stop stop-color="#101d34"/><stop offset="1" stop-color="#245875"/></linearGradient>
	<linearGradient id="sun" x2="0" y2="1"><stop stop-color="#ffc278"/><stop offset="1" stop-color="#fa5629"/></linearGradient>
	<linearGradient id="steel"><stop stop-color="#457c9d"/><stop offset=".36" stop-color="#e2ffff"/><stop offset=".54" stop-color="#7facc9"/><stop offset=".79" stop-color="#284965"/><stop offset="1" stop-color="#93f8ff"/></linearGradient>
	</defs>
	<path fill="url(#sky)" d="M0 0H720V320H0Z"/>
	<path fill="#54daff" opacity=".11" d="M0 0H75L375 290H300Z M130 0H158L350 290Z M720 0H645L345 290H420Z M590 0H562L370 290Z"/>
	<circle cx="360" cy="170" r="144" fill="url(#sun)"/>
	<circle cx="360" cy="170" r="157" fill="none" stroke="#fc9e62" opacity=".5"/>
	<path fill="#0f2239" d="M0 105L274 240H446L720 105V320H0Z"/>
	<path fill="none" stroke="#63e6eb" stroke-width="4" d="M0 120L248 238M720 120L472 238"/>
	<path fill="none" stroke="#305875" stroke-width="25" stroke-dasharray="4 8" d="M0 157L238 255M720 157L482 255"/>
	<path fill="none" stroke="#f88752" stroke-width="3" d="M0 199L246 269M720 199L474 269"/>
	<path fill="#091320" d="M0 250L240 292H480L720 250V320H0Z"/>
	<path fill="#192b42" d="M235 274H485L575 320H145Z"/>
	<path fill="none" stroke="#8afaff" stroke-width="3" d="M150 320L240 275H480L570 320"/>
	<path fill="#11253e" stroke="url(#steel)" stroke-width="9" d="M296 95H245L266 152L339 190M424 95H475L454 152L381 190"/>
	<path fill="url(#steel)" d="M274 68H446L412 160L373 203L380 238L409 251H311L340 238L347 203L308 160Z"/>
	<path fill="#204260" d="M293 82H427L398 154L360 196L322 154Z"/>
	<path fill="#0d2039" d="M360 82H427L398 154L360 196Z"/>
	<path fill="#76a7c3" d="M293 82L360 196L322 154Z"/>
	<path fill="#ff9751" d="M329 106H395L385 119H345L352 130H377L367 143H359L360 158Z"/>
	<path fill="#e0ffff" d="M271 65H449V72H271Z"/>
	<path fill="#0c192b" stroke="#75adc4" stroke-width="2" d="M308 250H412L426 281H294Z"/>
	<path fill="#ff8a48" d="M332 260H388V270H332Z"/>
	</svg>""", 2.0)
	return ImageTexture.create_from_image(image)


func _on_settings_pressed() -> void:
	App.go_to(App.SCENE_SETTINGS)


func _menu_button(parent: Control, text: String, icon_id: StringName, handler: Callable) -> Button:
	var b := UIFactory.button(text, &"MenuButtonLarge")
	b.icon = UIFactory.icon(icon_id)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(handler)
	parent.add_child(b)
	return b


func _mode(parent: Control, title: String, text: String, kind: String) -> Button:
	var box := UIFactory.vbox(8)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(box)
	var button := UIFactory.button(title, &"AccentButton" if App.has_career() else &"PrimaryAction")
	button.pressed.connect(func() -> void: App.open_careers(kind))
	box.add_child(button)
	var about := UIFactory.label(text, &"MutedLabel", true)
	about.custom_minimum_size.x = 250
	box.add_child(about)
	return button


func _on_sandbox_pressed() -> void:
	App.go_to(App.SCENE_MAP_SELECT)


func _on_studio_pressed() -> void:
	App.go_to(App.SCENE_CREATION_STUDIO)


func _on_quit_pressed() -> void:
	App.quit_game()
