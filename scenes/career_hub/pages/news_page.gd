class_name CareerNewsPage
extends CareerPage
## The world's news, newest first, by topic and by how important a story is, page by page back to the first day.

const PAGE_SIZE: int = 50
const FILTERS: Array[Array] = [["All stories", 1], ["Notable", 2], ["Headlines", 3]]
## Topics and the kinds of stories they hold.
const TOPICS: Array[Array] = [["Everything", []], ["Transfers and contracts", ["signing", "transfer", "loan", "release", "contract"]], ["Seasons and prizes", ["season", "breakthrough"]],
	["Clubs and staff", ["staff", "club", "team"]], ["People", ["people", "interview", "retirement", "rookies"]]]

var list_card: VBoxContainer


func get_page_title() -> String:
	return "News"


func build_page() -> void:
	if add_no_career_notice():
		return
	var importance := int(args.get("importance", 1))
	var topic := clampi(int(args.get("topic", 0)), 0, TOPICS.size() - 1)
	var page := maxi(int(args.get("page", 0)), 0)
	if page == 0:
		storylines_card(Storylines.SHOWN)
	var filters := add_row(8)
	for index: int in TOPICS.size():
		_choice(filters, str(TOPICS[index][0]), index == topic, {"topic": index, "page": 0})
	filters.add_child(UIFactory.expand_spacer())
	for entry: Array in FILTERS:
		_choice(filters, str(entry[0]), int(entry[1]) == importance, {"importance": int(entry[1]), "page": 0})
	list_card = UIFactory.card(self, "World news")
	var kinds: Array[String] = []
	kinds.assign(TOPICS[topic][1])
	var stories := career().repo.news(PAGE_SIZE + 1, importance, page * PAGE_SIZE, kinds)
	story_table(list_card, stories.slice(0, PAGE_SIZE), "Nothing like that has happened yet.")
	if page == 0 and stories.size() <= PAGE_SIZE:
		return
	var row := UIFactory.hbox(8)
	list_card.add_child(row)
	for step: Array in [["◂  Newer", page - 1, page > 0], ["Older  ▸", page + 1, stories.size() > PAGE_SIZE]]:
		var button := UIFactory.button(str(step[0]))
		button.disabled = not bool(step[2])
		button.pressed.connect(func() -> void: go(&"news", args.merged({"page": int(step[1])}, true)))
		row.add_child(button)


func _choice(row: Control, text: String, active: bool, change: Dictionary) -> void:
	var button := UIFactory.button(text, &"AccentButton" if active else &"")
	button.pressed.connect(func() -> void: go(&"news", args.merged(change, true)))
	row.add_child(button)


## "Hot (+48)" style label for an organisation's form value (-100..100).
static func form_label(form: int) -> String:
	var word := "Neutral"
	if form >= 40:
		word = "Hot"
	elif form >= 12:
		word = "Good"
	elif form <= -40:
		word = "Poor"
	elif form <= -12:
		word = "Shaky"
	return "%s (%+d)" % [word, form]
