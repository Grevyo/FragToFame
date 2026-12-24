class_name CareerFeedPage
extends CareerPage
## What everybody is talking about ([WorldFeed]), and a human professional's own voice in it ([OwnVoice]).

const KIND_LABELS: Dictionary[String, StringName] = {WorldFeed.FAN: &"", WorldFeed.PLAYER: &"AccentLabel", WorldFeed.PRESS: &"SectionLabel", WorldFeed.YOU: &"AccentLabel"}

var tone_buttons: Dictionary[String, Button] = {}
var post_count: int = 0


func get_page_title() -> String:
	return "The Feed"


func build_page() -> void:
	if add_no_career_notice():
		return
	var session := career()
	var me := "" if session.is_manager() else session.human_player_id
	if not me.is_empty():
		_say_something(session.repo, me)
	var posts := WorldFeed.posts(session.repo, me, session.club_id())
	post_count = posts.size()
	var card := UIFactory.card(self, "Lately")
	if posts.is_empty():
		card.add_child(UIFactory.label("It is quiet. Let a few matches be played.", &"MutedLabel", true))
	for post: Dictionary in posts:
		card.add_child(_row(post))


func _say_something(repo: CareerRepository, me: String) -> void:
	var card := UIFactory.card(self, "Say something", true)
	var today := repo.social.post_of(me, repo.current_day())
	if not today.is_empty():
		card.add_child(UIFactory.label("\"%s\"" % today["text"], &"MatchName", true))
		card.add_child(UIFactory.label("%s You can say something again tomorrow." % OwnVoice.reaction(int(today["fans"])), &"MutedLabel", true))
		return
	var last := OwnVoice.lately(repo, me)
	card.add_child(UIFactory.label(("Your last days: %d map%s, a %.2f rating. " % [last["maps"], "" if int(last["maps"]) == 1 else "s", float(last["rating"])] if int(last["maps"]) > 0 else "You have not played for days. ")
		+ "%s people follow you, and your teammates read it too. How it goes down depends on what you have just done." % OwnFame.grouped(OwnFame.count(repo, me)), &"MutedLabel", true))
	var status := UIFactory.label("", &"WarningLabel", true)
	var row := UIFactory.hbox(8)
	card.add_child(row)
	for tone: String in OwnVoice.TONES:
		var button := UIFactory.button(OwnVoice.TONES[tone])
		button.pressed.connect(func() -> void: decide(self, status, &"post", [tone]))
		row.add_child(button)
		tone_buttons[tone] = button
	card.add_child(status)


func _row(post: Dictionary) -> Control:
	var box := UIFactory.vbox(2)
	var head := UIFactory.hbox(8)
	box.add_child(head)
	var kind := str(post["kind"])
	if kind == WorldFeed.FAN:
		head.add_child(UIFactory.label("@" + str(post["handle"]), &"SectionLabel"))
	else:
		var player := str(post["player_id"])
		head.add_child(player_link(player, str(post["name"])) if kind != WorldFeed.PRESS else UIFactory.label(str(post["name"]), KIND_LABELS[kind]))
		head.add_child(UIFactory.label("@" + str(post["handle"]), &"MutedLabel"))
	head.add_child(UIFactory.label("·  " + GameDate.format_at(int(post["day"]), int(post["minute"])), &"MutedLabel"))
	head.add_child(UIFactory.expand_spacer())
	head.add_child(UIFactory.label("♥ %s" % OwnFame.grouped(int(post["likes"])), &"MutedLabel"))
	var text := UIFactory.label(str(post["text"]), &"MatchName" if kind == WorldFeed.YOU else &"", true)
	box.add_child(text)
	if kind == WorldFeed.YOU:
		box.add_child(UIFactory.label(OwnVoice.reaction(int(post["change"])), &"MutedLabel"))
	box.add_child(HSeparator.new())
	return box
