class_name AimTrainer
extends Control
## Practice for the person at the keyboard, without a career: every drill with its best, form and course of scores, one rating for
## their aim and what to work on next ([AimScores]). Drills that should count in a career are started from its Training page.

## What helps with each drill.
const TIPS: Dictionary[StringName, String] = {
	TrainingDrills.FLICK: "Look at the head you want to hit, not at your crosshair, and shoot once.",
	TrainingDrills.REACTION: "Keep the crosshair at head height in the middle, so that every target is a short way off.",
	TrainingDrills.TRACKING: "Move with your arm and keep the pressure on the mouse even; guess where the target turns.",
	TrainingDrills.MOVEMENT: "Let go of W in the air and turn the mouse with A or D.",
	TrainingDrills.GRID: "Plan the next target while you shoot this one. Slow down until nine in ten shots hit, then get faster.",
	TrainingDrills.MICRO: "Use your fingers and wrist. If you keep going past the target, try a lower mouse sensitivity in Settings.",
	TrainingDrills.SWITCH: "Finish a target before you look for the next, and always take the nearest.",
	TrainingDrills.SPRAY: "Pull down evenly for the first bullets, then follow the kick to the side. Learn the first ten before the rest.",
	TrainingDrills.PEEK: "Hold the edge of a gap and let them run into your crosshair; do not chase them.",
	TrainingDrills.STRAFE: "Tap the opposite direction key to stop at once, and shoot only then.",
	TrainingDrills.NERVE: "Breathe, and take the same time for each shot. Hurrying is what ends the run.",
}

var back_button: Button
var start_buttons: Dictionary[StringName, Button] = {}
var rating_label: Label
var advice_label: Label


func _ready() -> void:
	var background := PanelContainer.new()
	background.theme_type_variation = &"BackgroundPanel"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 48)
	add_child(margin)
	var column := UIFactory.vbox(18)
	margin.add_child(column)
	var header := UIFactory.hbox(16)
	header.add_child(UIFactory.label("AIM TRAINER", &"HeaderLabel"))
	header.add_child(UIFactory.expand_spacer())
	back_button = UIFactory.button("◂  Main Menu")
	back_button.pressed.connect(func() -> void: App.go_to(App.SCENE_MAIN_MENU))
	header.add_child(back_button)
	column.add_child(header)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var body := UIFactory.vbox(18)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var scores := AimScores.all()
	_summary(body, scores)
	var row: HBoxContainer = null
	var drills := TrainingDrills.ids()
	drills.sort_custom(func(a: StringName, b: StringName) -> bool: return TrainingDrills.is_aim(a) and not TrainingDrills.is_aim(b))
	for index: int in drills.size():
		if index % 3 == 0:
			row = UIFactory.hbox(18)
			body.add_child(row)
		_drill(row, drills[index], scores.get(String(drills[index]), []))
	# The last row keeps the width of the others.
	for index: int in posmod(-drills.size(), 3):
		row.add_child(UIFactory.expand_spacer())


func _summary(parent: Control, scores: Dictionary[String, Array]) -> void:
	var card := UIFactory.card(parent, "Your aim", true)
	var rating := AimScores.rating(scores)
	rating_label = UIFactory.label("%d / 100  ·  %s" % [rating.x, TrainingDrills.grade(rating.x)] if rating.y > 0 else "Not rated yet", &"HeaderLabel")
	card.add_child(rating_label)
	card.add_child(UIFactory.label("Your form in %d of %d drills: the mean of your last %d runs in each." % [rating.y, TrainingDrills.ids().size(), AimScores.FORM], &"MutedLabel", true))
	advice_label = UIFactory.label(advice(scores), &"", true)
	card.add_child(advice_label)
	card.add_child(UIFactory.label("Everything here uses the real weapons, recoil, movement and your own mouse settings. To let a run count for your career, start it from Training in the career.", &"MutedLabel", true))


func _drill(parent: Control, id: StringName, scores: Array) -> void:
	var card := UIFactory.card(parent, TrainingDrills.drill_name(id))
	card.add_child(UIFactory.label(str(TrainingDrills.DRILLS[id]["summary"]), &"MutedLabel", true))
	if scores.is_empty():
		card.add_child(UIFactory.label("Not played yet."))
	else:
		var trend := AimScores.trend(scores)
		card.add_child(UIFactory.label("Best %d (%s)  ·  form %d%s" % [AimScores.best(scores), TrainingDrills.grade(AimScores.best(scores)), AimScores.form(scores),
			"" if trend == 0 else ", %s %d" % ["up" if trend > 0 else "down", absi(trend)]], &"", true))
		card.add_child(ScoreChart.new(scores))
	card.add_child(UIFactory.expand_spacer())
	var start := UIFactory.button("Start", &"AccentButton")
	start.pressed.connect(func() -> void: App.start_training(id, false))
	card.add_child(start)
	start_buttons[id] = start


## What to work on: the weakest drill there is a record of, or what has not been tried.
static func advice(scores: Dictionary[String, Array]) -> String:
	var weakest: StringName = &""
	for id: String in scores:
		if not scores[id].is_empty() and (weakest == &"" or AimScores.form(scores[id]) < AimScores.form(scores[String(weakest)])):
			weakest = StringName(id)
	if weakest == &"":
		return "Start with Grid: it shows quickly where you stand."
	for id: StringName in TrainingDrills.ids():
		if TrainingDrills.is_aim(id) and not scores.has(String(id)):
			return "Try %s next, so that your rating covers it." % TrainingDrills.drill_name(id)
	return "Work on %s, your weakest. %s" % [TrainingDrills.drill_name(weakest), TIPS[weakest]]
