class_name CareerGuidePage
extends CareerPage
## The guide to the career ([CareerGuide]): one topic opened from the page it is about, or all of them with a search.

var search_edit: LineEdit
var _list: VBoxContainer


func get_page_title() -> String:
	return "Guide"


func build_page() -> void:
	var manager := career() != null and career().is_manager()
	var wanted := str(args.get("topic", ""))
	if not wanted.is_empty():
		for topic: Dictionary in CareerGuide.topics(manager):
			if str(topic["id"]) == wanted:
				_topic(self, topic, true)
		add_child(link("All topics", &"guide", {}))
		return
	search_edit = LineEdit.new()
	search_edit.placeholder_text = "Search the guide"
	search_edit.clear_button_enabled = true
	search_edit.text_changed.connect(func(text: String) -> void: _show(manager, text))
	add_child(search_edit)
	_list = UIFactory.vbox(18)
	add_child(_list)
	_show(manager, "")


func _show(manager: bool, text: String) -> void:
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var found := CareerGuide.search(manager, text)
	for topic: Dictionary in found:
		_topic(_list, topic, false)
	if found.is_empty():
		_list.add_child(UIFactory.label("Nothing about that.", &"MutedLabel"))


func _topic(parent: Control, topic: Dictionary, featured: bool) -> void:
	var card := UIFactory.card(parent, str(topic["title"]), featured)
	for paragraph: String in topic["text"]:
		card.add_child(UIFactory.label(paragraph, &"", true))
	var row := UIFactory.hbox(18)
	for page_id: StringName in topic["pages"]:
		var title := str(hub_node().call("menu_label", page_id)) if hub_node() != null else ""
		if not title.is_empty():
			row.add_child(link(title, page_id, {}))
	card.add_child(row)
