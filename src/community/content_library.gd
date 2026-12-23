class_name ContentLibrary
extends RefCounted
## The player's own maps, tactics and world databases as things to share, and other people's packs
## ([ContentPack]) installed among them. Everything goes where the game keeps such content anyway, so
## the map select, the Creation Studio and new careers find it without knowing about packs.
##
## The record (packs.json) remembers which packs are installed, so they can be taken out again, and
## the packs made here, so a new version keeps its ID.

const RECORD: String = "user://community/packs.json"
const FORMAT: String = "f2f.pack_record"
const FORMAT_VERSION: int = 1
## What installing an item would do.
const NEW: String = "new"
const SAME: String = "same"
const NEWER: String = "newer"
const DIFFERENT: String = "different"
const BLOCKED: String = "blocked"

var maps: MapStorage
var tactics: TacticStorage
var worlds: WorldDatabases
var record_path: String
## pack ID -> {"name", "author", "description", "version", "items": {item key: {"name", "sha256"}}}
var installed: Dictionary[String, Dictionary] = {}
## pack ID -> {"name", "author", "description", "version"}
var made: Dictionary[String, Dictionary] = {}


func _init(map_storage: MapStorage = null, tactic_storage: TacticStorage = null, databases: WorldDatabases = null, record: String = RECORD) -> void:
	maps = map_storage if map_storage != null else MapStorage.new()
	tactics = tactic_storage if tactic_storage != null else TacticStorage.new()
	worlds = databases if databases != null else WorldDatabases.new()
	record_path = record
	_load_record()


# --- making packs --------------------------------------------------------------------------------

## Everything of the player's that can be shared: [{"key", "kind", "id", "name", "path", "detail", "problem"}].
func shareable() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for entry: Dictionary in maps.list_maps():
		var doc := maps.load_path(str(entry["path"]))
		var wrong := MapValidator.validate(doc)["errors"] as Array
		list.append(_shareable(ContentPack.MAP, doc.map_id, doc.name, str(entry["path"]), "%d pieces" % doc.pieces.size(),
			"" if wrong.is_empty() else str(wrong[0])))
		for tactic: Dictionary in tactics.list_for_map(doc.map_id):
			list.append(_tactic_line(tactic, doc.name))
	for official: Dictionary in OfficialMaps.listing():
		for tactic: Dictionary in tactics.list_for_map(str(official["map_id"])):
			list.append(_tactic_line(tactic, str(official["name"])))
	for entry: Dictionary in worlds.list():
		if not bool(entry["builtin"]):
			list.append(_shareable(ContentPack.WORLD, str(entry["database_id"]), str(entry["name"]), str(entry["path"]),
				"%d clubs, %d players" % [entry["organisations"], entry["players"]], str(entry["error"])))
	return list


func _tactic_line(tactic: Dictionary, map_name: String) -> Dictionary:
	var doc := tactic["tactic"] as TacticDocument
	return _shareable(ContentPack.TACTIC, doc.tactic_id, doc.display_name, str(tactic["path"]), "for %s" % map_name, "")


func _shareable(kind: String, id: String, name: String, path: String, detail: String, problem: String) -> Dictionary:
	return {"key": "%s:%s" % [kind, id], "kind": kind, "id": id, "name": name, "path": path, "detail": detail, "problem": problem}


## The pack made here before under [param name] ({} when there is none).
func made_as(name: String) -> Dictionary:
	for id: String in made:
		if str(made[id]["name"]).to_lower() == name.strip_edges().to_lower():
			return made[id].merged({"id": id})
	return {}


## Writes a pack of [param keys] (from [method shareable]) to [param path]. A tactic for a map of the
## player's own brings the map along, and so does a world played on it. A pack made again under its name keeps its ID and gets the next
## version. Returns {"error", "pack"}.
func make(path: String, name: String, author: String, description: String, keys: Array[String]) -> Dictionary:
	var pack := ContentPack.new()
	pack.name = name.strip_edges()
	pack.author = author.strip_edges()
	pack.description = description.strip_edges()
	var before := made_as(name)
	pack.id = str(before["id"]) if not before.is_empty() else Ids.generate("pack")
	pack.version = int(before.get("version", 0)) + 1
	var all: Dictionary[String, Dictionary] = {}
	for entry: Dictionary in shareable():
		all[str(entry["key"])] = entry
	var wanted := keys.duplicate()
	for key: String in keys:
		if key.begins_with(ContentPack.TACTIC + ":") and all.has(key):
			var map_key := "%s:%s" % [ContentPack.MAP, TacticStorage.read(str(all[key]["path"])).map_id]
			if all.has(map_key) and not wanted.has(map_key):
				wanted.append(map_key)
		elif key.begins_with(ContentPack.WORLD + ":") and all.has(key):
			for map_key: String in _maps_of_world(str(all[key]["path"])):
				if all.has(map_key) and not wanted.has(map_key):
					wanted.append(map_key)
	for kind: String in ContentPack.KINDS:
		for key: String in wanted:
			if not key.begins_with(kind + ":"):
				continue
			if not all.has(key):
				return {"error": "something chosen is no longer there", "pack": null}
			if not str(all[key]["problem"]).is_empty():
				return {"error": "%s cannot be shared yet: %s" % [all[key]["name"], all[key]["problem"]], "pack": null}
			pack.items.append(_item_from(all[key]))
	var error := pack.save(path)
	if error.is_empty():
		made[pack.id] = {"name": pack.name, "author": pack.author, "description": pack.description, "version": pack.version}
		_save_record()
	return {"error": error, "pack": pack if error.is_empty() else null}


## Item keys of the maps a world is played on.
func _maps_of_world(path: String) -> Array[String]:
	var keys: Array[String] = []
	var world := worlds.open_database(path)
	if world != null:
		for map_id: String in CareerMaps.parse(world.meta_value(CareerMaps.META_KEY)):
			keys.append("%s:%s" % [ContentPack.MAP, map_id])
		world.close()
	return keys


func _item_from(entry: Dictionary) -> ContentPack.Item:
	var item := ContentPack.Item.new()
	item.kind = str(entry["kind"])
	item.id = str(entry["id"])
	item.name = str(entry["name"])
	item.bytes = FileAccess.get_file_as_bytes(str(entry["path"]))
	match item.kind:
		ContentPack.MAP:
			item.version = MapDocument.from_json(item.bytes.get_string_from_utf8()).content_version
		ContentPack.TACTIC:
			item.needs_map = _tactic(item.bytes).map_id
		ContentPack.WORLD:
			var world := worlds.open_database(str(entry["path"]))
			if world != null:
				item.version = world.version()
				world.close()
	return item


# --- installing packs ----------------------------------------------------------------------------

## What each item of [param pack] would do here: {item key: {"state", "note"}}.
func inspect(pack: ContentPack) -> Dictionary[String, Dictionary]:
	var states: Dictionary[String, Dictionary] = {}
	for item: ContentPack.Item in pack.items:
		var wrong := _refusal(pack, item)
		if not wrong.is_empty():
			states[item.key()] = {"state": BLOCKED, "note": wrong}
			continue
		var path := _path_of(item)
		if not FileAccess.file_exists(path):
			states[item.key()] = {"state": NEW, "note": "New"}
		elif FileAccess.get_sha256(path) == item.hash():
			states[item.key()] = {"state": SAME, "note": "You have it"}
		elif _untouched(item) and item.version > _version_here(item, path):
			states[item.key()] = {"state": NEWER, "note": "A newer version of the one you have"}
		else:
			states[item.key()] = {"state": DIFFERENT, "note": "Differs from yours: installing replaces it (yours is kept as a .bak file)"}
	return states


## Installs [param keys] of [param pack]. Returns {"installed": names, "problems": lines}.
func install(pack: ContentPack, keys: Array[String]) -> Dictionary:
	var done: Array[String] = []
	var problems: Array[String] = []
	var record: Dictionary = installed.get(pack.id, {"items": {}})
	var kept := record["items"] as Dictionary
	for kind: String in ContentPack.KINDS:
		for item: ContentPack.Item in pack.items:
			if item.kind != kind or not keys.has(item.key()):
				continue
			var error := _refusal(pack, item)
			if error.is_empty() and item.kind == ContentPack.TACTIC and _map(item.needs_map) == null:
				error = "its map is not installed"
			if error.is_empty():
				error = _install_world(item) if kind == ContentPack.WORLD else _install_file(item)
			if error.is_empty():
				done.append(item.name)
				kept[item.key()] = {"name": item.name, "sha256": FileAccess.get_sha256(_path_of(item))}
			else:
				problems.append("%s: %s" % [item.name, error])
	if not done.is_empty():
		installed[pack.id] = {"name": pack.name, "author": pack.author, "description": pack.description, "version": pack.version, "items": kept}
		_save_record()
	return {"installed": done, "problems": problems}


## Works out the simulation graphs of maps just installed, so a world can be played on them. A map
## without spawns and bombsites has none. The map is built under [param host] for a moment.
func prepare_maps(keys: Array[String], host: Node) -> void:
	for key: String in keys:
		var doc := maps.load_map(key.get_slice(":", 1)) if key.begins_with(ContentPack.MAP + ":") else null
		if doc == null or doc.pieces_of_type("spawn_attack").is_empty() or doc.pieces_of_type("spawn_defence").is_empty() \
				or doc.pieces_of_type("bombsite").is_empty():
			continue
		var folder := SimGraphBuilder.output_dir(doc, maps.directory.path_join("sim"))
		if not SimGraphBuilder.is_current(doc, folder):
			SimGraphBuilder.bake_to(doc, host, folder)


## What of an installed pack would be deleted and what stays because the player changed it or another
## pack brought it too: {"delete": names, "keep": names}.
func removal(pack_id: String) -> Dictionary:
	var goes: Array[String] = []
	var stays: Array[String] = []
	for key: String in _items_of(pack_id):
		(goes if _removable(pack_id, key) else stays).append(str(_items_of(pack_id)[key]["name"]))
	return {"delete": goes, "keep": stays}


## Takes a pack out again. Returns "" or what could not be deleted.
func remove(pack_id: String) -> String:
	var failed: Array[String] = []
	for key: String in _items_of(pack_id):
		if _removable(pack_id, key):
			var path := _path(key.get_slice(":", 0), key.get_slice(":", 1))
			if DirAccess.remove_absolute(path) != OK:
				failed.append(str(_items_of(pack_id)[key]["name"]))
			elif key.begins_with(ContentPack.MAP + ":"):
				DirAccess.remove_absolute(maps.directory.path_join("sim").path_join(key.get_slice(":", 1) + ".json"))
				SimMap.clear_cache()
	if failed.is_empty():
		installed.erase(pack_id)
		_save_record()
		return ""
	return "could not delete %s" % ", ".join(failed)


func _items_of(pack_id: String) -> Dictionary:
	return installed.get(pack_id, {}).get("items", {}) as Dictionary


func _removable(pack_id: String, key: String) -> bool:
	for other: String in installed:
		if other != pack_id and _items_of(other).has(key):
			return false
	var path := _path(key.get_slice(":", 0), key.get_slice(":", 1))
	return FileAccess.file_exists(path) and FileAccess.get_sha256(path) == str(_items_of(pack_id)[key]["sha256"])


## Why [param item] may not be installed ("" = it may). The bytes are read as what they claim to be.
func _refusal(pack: ContentPack, item: ContentPack.Item) -> String:
	match item.kind:
		ContentPack.MAP:
			if OfficialMaps.is_official(item.id) or item.id == MapTemplates.SANDBOX_ARENA_ID:
				return "it has the ID of a map that comes with the game"
			var doc := MapDocument.from_json(item.bytes.get_string_from_utf8())
			if doc == null or doc.map_id != item.id:
				return "the map cannot be read"
			var wrong := MapValidator.validate(doc)["errors"] as Array
			return "" if wrong.is_empty() else "the map is not playable: %s" % wrong[0]
		ContentPack.TACTIC:
			var tactic := _tactic(item.bytes)
			if tactic == null or tactic.tactic_id != item.id or tactic.map_id != item.needs_map:
				return "the tactic cannot be read"
			if _map(tactic.map_id) == null and pack.item("%s:%s" % [ContentPack.MAP, tactic.map_id]) == null:
				return "its map is neither here nor in the pack"
	# A world database is checked in full when it is installed ([WorldDatabases]).
	return ""


## Not changed since a pack brought it.
func _untouched(item: ContentPack.Item) -> bool:
	for pack_id: String in installed:
		if _items_of(pack_id).has(item.key()) and str(_items_of(pack_id)[item.key()]["sha256"]) == FileAccess.get_sha256(_path_of(item)):
			return true
	return false


func _version_here(item: ContentPack.Item, path: String) -> int:
	match item.kind:
		ContentPack.MAP:
			var doc := maps.load_path(path)
			return doc.content_version if doc != null else 0
		ContentPack.WORLD:
			var world := worlds.open_database(path)
			if world != null:
				var version := world.version()
				world.close()
				return version
	return 0


func _map(map_id: String) -> MapDocument:
	return OfficialMaps.find_map(map_id, maps)


func _path_of(item: ContentPack.Item) -> String:
	return _path(item.kind, item.id)


func _path(kind: String, id: String) -> String:
	match kind:
		ContentPack.MAP:
			return maps.path_for(id)
		ContentPack.TACTIC:
			return tactics.path_for(id)
	return worlds.user_dir.path_join("%s.%s" % [id, WorldDbSchema.FILE_EXTENSION]) if Ids.is_file_id(id) else ""


func _install_file(item: ContentPack.Item) -> String:
	var target := _path_of(item)
	var stage := target + "." + Ids.generate("stage")
	var error := _write(stage, item.bytes)
	if error.is_empty() and FileReplacement.install(stage, target, target + ".bak") != OK:
		error = "it could not be stored"
	if not error.is_empty() and FileAccess.file_exists(stage):
		DirAccess.remove_absolute(stage)
	return error


func _install_world(item: ContentPack.Item) -> String:
	var stage := worlds.user_dir.path_join("incoming").path_join("%s.%s" % [Ids.generate("pack"), WorldDbSchema.FILE_EXTENSION])
	var error := _write(stage, item.bytes)
	if error.is_empty():
		var world := WorldDatabase.new()
		error = world.open(stage)
		if error.is_empty() and world.database_id() != item.id:
			error = "the world is not the one the pack names"
		world.close()
	if error.is_empty():
		error = str(worlds.import_database(stage, true)["error"])
	if FileAccess.file_exists(stage):
		DirAccess.remove_absolute(stage)
	return error


static func _write(path: String, bytes: PackedByteArray) -> String:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return "it could not be written: %s" % error_string(FileAccess.get_open_error())
	file.store_buffer(bytes)
	var error := file.get_error()
	file.close()
	return "" if error == OK else "it could not be written: %s" % error_string(error)


static func _tactic(bytes: PackedByteArray) -> TacticDocument:
	var json := JSON.new()
	return TacticDocument.from_dict(json.data as Dictionary) if json.parse(bytes.get_string_from_utf8()) == OK and json.data is Dictionary else null


# --- the record ----------------------------------------------------------------------------------

func _load_record() -> void:
	if not FileAccess.file_exists(record_path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(record_path)) != OK or not json.data is Dictionary \
			or (json.data as Dictionary).get("format") != FORMAT:
		return
	var data := json.data as Dictionary
	for section: String in ["installed", "made"]:
		var into := installed if section == "installed" else made
		var found: Variant = data.get(section)
		if found is Dictionary:
			for id: Variant in found as Dictionary:
				if (found as Dictionary)[id] is Dictionary:
					into[str(id)] = (found as Dictionary)[id] as Dictionary


func _save_record() -> void:
	var error := _write(record_path, JSON.stringify({"format": FORMAT, "format_version": FORMAT_VERSION, "installed": installed, "made": made}, "\t").to_utf8_buffer())
	if not error.is_empty():
		push_warning("The record of community packs: %s" % error)
