class_name AimScores
extends RefCounted
## Everything the person at this computer has scored in the drills, inside a career or not: for bests, form and a rating of their aim.
## Kept beside the settings, not in a career. A career keeps its own record of what was played in it.

const FORMAT_VERSION: int = 1
const KEPT: int = 60
## Runs that make up how good somebody is now.
const FORM: int = 5

static var path: String = "user://training_scores.json"


## {drill id: scores, the latest last}.
static func all() -> Dictionary[String, Array]:
	var found: Dictionary[String, Array] = {}
	if not FileAccess.file_exists(path):
		return found
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary or int((parsed as Dictionary).get("format_version", 0)) != FORMAT_VERSION:
		return found
	var drills: Variant = (parsed as Dictionary).get("drills", {})
	if drills is Dictionary:
		for id: String in drills as Dictionary:
			if TrainingDrills.is_drill(StringName(id)) and (drills as Dictionary)[id] is Array:
				found[id] = ((drills as Dictionary)[id] as Array).map(func(score: Variant) -> int: return clampi(int(score), 1, 100))
	return found


static func add(result: TrainingResult) -> bool:
	if result == null or not result.completed or not TrainingDrills.is_drill(result.drill_id):
		return false
	var scores := all()
	var list: Array = scores.get(String(result.drill_id), [])
	list.append(result.score)
	scores[String(result.drill_id)] = list.slice(-KEPT)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"format_version": FORMAT_VERSION, "drills": scores}))
	return true


static func best(scores: Array) -> int:
	return int(scores.max()) if not scores.is_empty() else 0


## The mean of the last [constant FORM] runs (0 without any). Pure.
static func form(scores: Array) -> int:
	var last := scores.slice(-FORM)
	return roundi(last.reduce(func(sum: int, score: int) -> int: return sum + score, 0) / float(last.size())) if not last.is_empty() else 0


## How the last runs compare with the ones before them (0 while there are too few). Pure.
static func trend(scores: Array) -> int:
	return form(scores) - form(scores.slice(0, -FORM)) if scores.size() >= FORM * 2 else 0


## One figure for somebody's aim: their form over the drills they have played, and how many that is. Pure.
static func rating(scores: Dictionary[String, Array]) -> Vector2i:
	var total := 0
	var count := 0
	for id: String in scores:
		if not scores[id].is_empty():
			total += form(scores[id])
			count += 1
	return Vector2i(roundi(float(total) / count) if count > 0 else 0, count)
