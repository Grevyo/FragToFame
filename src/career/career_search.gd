class_name CareerSearch
extends RefCounted
## Finds anybody and anything in the career's world by name: players, clubs, staff, competitions and nations. No scenes, no writes.

const MOST: int = 12
const LEAST_LETTERS: int = 2
## What comes first among names that fit equally well.
const ORDER: Array[String] = ["page", "club", "player", "competition", "nation", "staff"]
const KIND_NAMES: Dictionary[String, String] = {"page": "Page", "club": "Club", "player": "Player", "competition": "Competition", "nation": "Nation", "staff": "Staff"}


## What fits [param text], the best first: {kind, label, detail, route, args}. [param pages] are the hub's own: {label, id}.
static func find(repo: CareerRepository, text: String, pages: Array[Dictionary] = []) -> Array[Dictionary]:
	var wanted := text.strip_edges().to_lower()
	if wanted.length() < LEAST_LETTERS:
		return []
	var found: Array[Dictionary] = []
	for page: Dictionary in pages:
		_add(found, wanted, "page", str(page["label"]), "", page["id"] as StringName, {}, 100)
	for nation: String in CareerCatalog.NATIONS:
		_add(found, wanted, "nation", CareerCatalog.nation_name(nation), "", &"nations", {"nation": nation}, 50)
	for row: Dictionary in repo.stories.named_like(wanted):
		var id := str(row["id"])
		var weight := int(row["weight"])
		match str(row["kind"]):
			"player":
				_add(found, wanted, "player", str(row["name"]), "%s · %s" % [row["full_name"], row["detail"]], &"player", {"player_id": id}, weight)
			"club":
				_add(found, wanted, "club", str(row["name"]), "Tier %s" % row["detail"], &"team", {"org_id": id}, weight)
			"staff":
				_add(found, wanted, "staff", str(row["name"]), StaffCatalog.job_name(StringName(str(row["detail"]))), &"staff", {"staff_id": id}, weight)
			"competition":
				_add(found, wanted, "competition", str(row["name"]), "Tier %s" % row["detail"], &"competitions", {"competition_id": id}, weight)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		for key: String in ["fit", "weight"]:
			if int(a[key]) != int(b[key]):
				return int(a[key]) > int(b[key])
		var first := ORDER.find(str(a["kind"]))
		var second := ORDER.find(str(b["kind"]))
		return str(a["label"]) < str(b["label"]) if first == second else first < second)
	return found.slice(0, MOST)


static func _add(found: Array[Dictionary], wanted: String, kind: String, label: String, detail: String, route: StringName, args: Dictionary, weight: int) -> void:
	var fit := how_well(label, wanted)
	if fit == 0 and kind == "player":
		fit = mini(how_well(detail, wanted), 2)
	if fit > 0:
		found.append({"kind": kind, "label": label, "detail": detail, "route": route, "args": args, "fit": fit, "weight": weight})


## 4 the whole name, 3 its beginning, 2 the beginning of a word in it, 1 somewhere inside, 0 not at all. Pure.
static func how_well(name: String, wanted: String) -> int:
	var lower := name.to_lower()
	if lower == wanted:
		return 4
	if lower.begins_with(wanted):
		return 3
	if lower.contains(" " + wanted):
		return 2
	return 1 if lower.contains(wanted) else 0
