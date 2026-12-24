class_name CareerMaps
extends RefCounted
## The maps a world plays its matches on. A world database may name its own, official ones and
## community ones alike; a world that names none plays the official maps. The choice is copied into
## the career when it starts and stays for good; which of them are in play changes ([MapRotation]).
##
## A map can be played when the game has it and its simulation graph ([SimMap]): saving a map in the
## Creation Studio and installing a content pack both make that.

const META_KEY: String = "map_pool"
const OFFICIAL: Array[String] = [OfficialMaps.DEFAULT_ID, "map_f2f_switchyard", "map_f2f_cluts", "map_f2f_rooftops",
	"map_f2f_kestrel_keep", "map_f2f_barnwell", "map_f2f_saffra", "map_f2f_jadewell", "map_f2f_whiteout", "map_f2f_afterhours"]
## A best of three needs three maps; a season gives teams time to learn about a dozen.
const LEAST: int = 3
const MOST: int = 12

## Names of a career's maps as its world gave them, for maps this computer does not have.
static var _told: Dictionary[String, String] = {}


## Every map a world can be played on here: [{"map_id", "name", "official"}].
static func available() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for entry: Dictionary in OfficialMaps.listing():
		list.append({"map_id": str(entry["map_id"]), "name": str(entry["name"]), "official": true})
	for entry: Dictionary in MapStorage.new().list_maps():
		if SimMap.for_map(str(entry["map_id"])) != null:
			list.append({"map_id": str(entry["map_id"]), "name": str(entry["name"]), "official": false})
	return list


static func can_play(map_id: String) -> bool:
	if OfficialMaps.is_official(map_id):
		return true
	return SimMap.for_map(map_id) != null and FileAccess.file_exists(MapStorage.new().path_for(map_id))


static func name_of(map_id: String) -> String:
	for entry: Dictionary in OfficialMaps.listing():
		if str(entry["map_id"]) == map_id:
			return str(entry["name"])
	var known := SimMap.for_map(map_id)
	return known.map_name if known != null and not known.map_name.is_empty() else _told.get(map_id, map_id)


## A pool as it is stored: [{"id", "name"}]. The names are there to say what is missing elsewhere.
static func to_text(map_ids: Array[String]) -> String:
	var list: Array[Dictionary] = []
	for map_id: String in map_ids:
		list.append({"id": map_id, "name": name_of(map_id)})
	return JSON.stringify(list)


## The stored pool as {map ID: name}; empty when nothing is stored or it is damaged.
static func parse(text: String) -> Dictionary[String, String]:
	var pool: Dictionary[String, String] = {}
	var json := JSON.new()
	if text.is_empty() or json.parse(text) != OK or not json.data is Array:
		return pool
	for entry: Variant in json.data as Array:
		if entry is Dictionary and Ids.is_file_id(str((entry as Dictionary).get("id", ""))):
			pool[str(entry["id"])] = str((entry as Dictionary).get("name", entry["id"]))
	return pool


## What is wrong with a world's stored pool ("" = nothing).
static func problem(text: String) -> String:
	if text.is_empty():
		return ""
	var count := parse(text).size()
	if count == 0:
		return "the list of maps is damaged"
	return "" if count >= LEAST and count <= MOST else "a world needs %d to %d maps (it has %d)" % [LEAST, MOST, count]


## Names of the maps in [param text] that cannot be played here.
static func missing(text: String) -> Array[String]:
	var names: Array[String] = []
	var pool := parse(text)
	for map_id: String in pool:
		if not can_play(map_id):
			names.append(pool[map_id])
	return names


## The maps of a career, from what it stored. Maps that have gone missing since are left out.
static func pool_from(text: String) -> Array[String]:
	var pool: Array[String] = []
	_told = parse(text)
	for map_id: String in _told:
		if can_play(map_id):
			pool.append(map_id)
	return pool if not pool.is_empty() else OFFICIAL.duplicate()
