class_name CareerAmateursPage
extends CareerPage
## The amateur scene: the most promising young players below the professional level. At New Year
## the first of them turn professional. Shows opinions only, never real levels or ceilings.

const LIST_LIMIT: int = 60

var listed: int = 0


func get_page_title() -> String:
	return "Amateur scene"


func build_page() -> void:
	if add_no_career_notice():
		return
	var repo := career().repo
	var today := repo.current_day()
	var card := UIFactory.card(self, "Most promising")
	card.add_child(UIFactory.label("%d amateurs are playing. They are ranked by how good they look for their age. At New Year the most promising aged %d or over turn professional; most give up by %d."
		% [repo.world.count("amateur"), WorldRookies.MIN_AGE, WorldAmateurs.LAST_AGE], &"MutedLabel", true))
	var rows: Array[PackedStringArray] = []
	for amateur: Dictionary in repo.world.best_amateurs(LIST_LIMIT, today, WorldAmateurs.YOUTH_PROMISE):
		rows.append(PackedStringArray([str(rows.size() + 1), str(amateur["nickname"]), "%s %s" % [amateur["first_name"], amateur["last_name"]],
			CareerCatalog.role_name(StringName(str(amateur["role"]))), str(GameDate.age(int(amateur["birth_day"]), today)),
			CareerCatalog.nation_name(str(amateur["nation_id"])), str(int(amateur["believed"]))]))
	listed = rows.size()
	UIFactory.table(card, PackedStringArray(["#", "Nickname", "Name", "Role", "Age", "Nation", "Rating"]), rows)
