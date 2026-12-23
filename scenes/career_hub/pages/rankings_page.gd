class_name CareerRankingsPage
extends CareerPage
## The world ranking: every organisation by what it did over the last year, and how that changed.

const MONTH_DAYS: int = 28

var row_count: int = 0


func get_page_title() -> String:
	return "World ranking"


func build_page() -> void:
	if add_no_career_notice():
		return
	var repo := career().repo
	var ranking := repo.circuit.ranking()
	var card := UIFactory.card(self, "World ranking")
	card.add_child(UIFactory.label(("Results of the last year: the best wins, prize money and how often a team beats opponents of its level, recent ones "
		+ "counting most. New every Monday. It decides invitations and seedings."), &"MutedLabel", true))
	if ranking.is_empty():
		card.add_child(UIFactory.label("The first ranking comes with the first Monday.", &"MutedLabel", true))
		return
	var before := repo.circuit.positions_at(repo.current_day() - MONTH_DAYS)
	var rows: Array[Array] = []
	for entry: Dictionary in ranking:
		var id := str(entry["organisation_id"])
		rows.append([str(int(entry["position"])), change_text(int(before.get(id, 0)), int(entry["position"])), cell_team(id, str(entry["name"])),
			CareerCatalog.region_name(str(entry["region_id"])), CareerCatalog.tier_name(int(entry["tier"])), str(int(entry["points"]))])
	row_count = rows.size()
	link_table(card, PackedStringArray(["Pos", "In 4 weeks", "Organisation", "Region", "Tier", "Points"]), rows)


## "+3", "-1", "=" or "" when it was not ranked then.
static func change_text(before: int, now: int) -> String:
	if before <= 0:
		return ""
	return "=" if before == now else "%+d" % (before - now)
