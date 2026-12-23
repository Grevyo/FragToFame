extends TestSuite
## Community content: packs of maps, tactics and worlds made on one computer and installed on another.

const ROOT: String = "user://tests/community"


func suite_name() -> String:
	return "Community content"


func run() -> void:
	_clean(ProjectSettings.globalize_path(ROOT))
	var anna := _library("anna")
	var bo := _library("bo")
	var map := MapTemplates.sandbox_arena()
	map.map_id = "map_anna_yard"
	map.name = "Anna's Yard"
	check(anna.maps.save(map) == OK, "a map of one's own")
	var tactic := _tactic(anna, map)
	_test_file(anna, tactic)
	_test_sharing(anna, bo, map, tactic)
	_test_worlds(anna, bo)
	_test_bad_files(anna, bo)
	await _test_screen(anna, bo)
	_test_world_maps()
	_clean(ProjectSettings.globalize_path(ROOT))


func _library(who: String) -> ContentLibrary:
	var folder := ROOT.path_join(who)
	return ContentLibrary.new(MapStorage.new(folder.path_join("maps")), TacticStorage.new(folder.path_join("tactics")),
		WorldDatabases.new(folder.path_join("databases")), folder.path_join("packs.json"))


func _tactic(library: ContentLibrary, map: MapDocument) -> TacticDocument:
	var tactic := TacticDocument.create(map)
	tactic.display_name = "Fast A"
	for index: int in tactic.slots.size():
		tactic.slots[index].set_start(Vector3(index, 0, 0))
	check(library.tactics.save(tactic, map).is_empty(), "with a tactic for it")
	return tactic


func _key(kind: String, id: String) -> String:
	return "%s:%s" % [kind, id]


func _keys(pack: ContentPack) -> Array[String]:
	var keys: Array[String] = []
	for item: ContentPack.Item in pack.items:
		keys.append(item.key())
	return keys


func _test_file(anna: ContentLibrary, tactic: TacticDocument) -> void:
	section("A pack")
	var path := ROOT.path_join("yard.f2fpack")
	check(not str(anna.make(path, "Yard", "Anna", "", [])["error"]).is_empty() and not FileAccess.file_exists(path), "an empty one is not written")
	check(not str(anna.make(path, " ", "Anna", "", [_key(ContentPack.TACTIC, tactic.tactic_id)])["error"]).is_empty(), "nor one without a name")
	var result := anna.make(path, "Yard", "Anna", "A small map", [_key(ContentPack.TACTIC, tactic.tactic_id)])
	check(str(result["error"]).is_empty(), "one is written (%s)" % result["error"])
	var pack := ContentPack.open(path)
	check(pack != null and pack.name == "Yard" and pack.author == "Anna" and pack.description == "A small map" and pack.version == 1, "and says what it is")
	if pack == null:
		return
	check(pack.items.size() == 2 and pack.items[0].kind == ContentPack.MAP and pack.items[1].needs_map == "map_anna_yard", "a tactic brings its map along")
	check(pack.items[0].bytes == FileAccess.get_file_as_bytes(anna.maps.path_for("map_anna_yard")), "the map is the very same file")


func _test_sharing(anna: ContentLibrary, bo: ContentLibrary, map: MapDocument, tactic: TacticDocument) -> void:
	section("Installing it elsewhere")
	var path := ROOT.path_join("yard.f2fpack")
	var pack := ContentPack.open(path)
	var map_key := _key(ContentPack.MAP, map.map_id)
	var tactic_key := _key(ContentPack.TACTIC, tactic.tactic_id)
	var states := bo.inspect(pack)
	check(states[map_key]["state"] == ContentLibrary.NEW and states[tactic_key]["state"] == ContentLibrary.NEW and bo.maps.list_maps().is_empty(), "looking installs nothing")
	check((bo.install(pack, [tactic_key])["problems"] as Array).size() == 1 and bo.installed.is_empty(), "a tactic is no use without its map")
	var result := bo.install(pack, [tactic_key, map_key])
	check((result["installed"] as Array).size() == 2 and (result["problems"] as Array).is_empty(), "map and tactic together")
	var theirs := bo.maps.load_map(map.map_id)
	check(theirs != null and theirs.content_fingerprint() == map.content_fingerprint(), "the map is the same there")
	check(theirs != null and str(bo.tactics.load_path(bo.tactics.path_for(tactic.tactic_id), theirs)["error"]).is_empty()
		and (bo.tactics.load_path(bo.tactics.path_for(tactic.tactic_id), theirs)["warnings"] as Array).is_empty(), "and the tactic fits it")
	check(bo.inspect(pack)[map_key]["state"] == ContentLibrary.SAME, "a second time there is nothing new")

	map.add_piece(MapDocument.make_piece("wall", Vector3(3, 1, 3)))
	check(anna.maps.save(map) == OK, "the author changes the map")
	var again := anna.make(ROOT.path_join("yard2.f2fpack"), "yard", "Anna", "", [map_key])["pack"] as ContentPack
	check(again != null and again.id == pack.id and again.version == 2, "the pack's next version is the same pack")
	var second := ContentPack.open(ROOT.path_join("yard2.f2fpack"))
	check(bo.inspect(second)[map_key]["state"] == ContentLibrary.NEWER, "which the other side sees as newer")
	check((bo.install(second, [map_key])["installed"] as Array).size() == 1 and int(bo.installed[pack.id]["version"]) == 2, "and takes")
	check(ContentLibrary.new(bo.maps, bo.tactics, bo.worlds, bo.record_path).installed.has(pack.id), "installed packs are remembered")

	theirs = bo.maps.load_map(map.map_id)
	theirs.add_piece(MapDocument.make_piece("wall", Vector3(-3, 1, -3)))
	check(bo.maps.save(theirs) == OK and bo.inspect(second)[map_key]["state"] == ContentLibrary.DIFFERENT, "a map changed here is not silently replaced")
	var plan := bo.removal(pack.id)
	check((plan["keep"] as Array).size() == 1 and (plan["delete"] as Array).size() == 1, "taking the pack out would leave it alone")
	check(bo.remove(pack.id).is_empty() and bo.maps.load_map(map.map_id) != null and not FileAccess.file_exists(bo.tactics.path_for(tactic.tactic_id))
		and bo.installed.is_empty(), "and does")


func _test_worlds(anna: ContentLibrary, bo: ContentLibrary) -> void:
	section("Worlds")
	var folder := ProjectSettings.globalize_path(anna.worlds.user_dir)
	DirAccess.make_dir_recursive_absolute(folder)
	var errors: Array[String] = []
	var shipped := anna.worlds.open_database(WorldDatabases.default_path(), errors)
	check(shipped != null, "the shipped world opens")
	if shipped == null:
		return
	var own := folder.path_join("db_anna.f2fdb")
	check(shipped.export_to(own).is_empty(), "a copy of it")
	shipped.close()
	var copy := WorldDatabase.new()
	check(copy.open_to_edit(own).is_empty() and copy.set_meta_value("database_id", "db_anna") and copy.set_meta_value("name", "Anna's World"), "becomes a world of one's own")
	copy.close()
	var key := _key(ContentPack.WORLD, "db_anna")
	var path := ROOT.path_join("world.f2fpack")
	var result := anna.make(path, "Worlds", "Anna", "", [key])
	check(str(result["error"]).is_empty(), "is packed (%s)" % result["error"])
	var pack := ContentPack.open(path)
	if pack == null:
		return
	var installed := bo.install(pack, [key])
	check((installed["installed"] as Array).size() == 1, "and installed (%s)" % [installed["problems"]])
	check(bo.worlds.list().any(func(entry: Dictionary) -> bool: return str(entry["name"]) == "Anna's World" and str(entry["error"]).is_empty()), "new careers can start from it")
	pack.items[0].id = "db_other"
	check((bo.install(pack, _keys(pack))["problems"] as Array).size() == 1, "a world under another name than its own is refused")
	pack.items[0].bytes = "no database".to_utf8_buffer()
	check((bo.install(pack, _keys(pack))["problems"] as Array).size() == 1 and bo.worlds.list().size() == 2, "and so is something that is no world")


func _test_bad_files(anna: ContentLibrary, bo: ContentLibrary) -> void:
	section("Files not to trust")
	var good := FileAccess.get_file_as_bytes(ROOT.path_join("yard.f2fpack"))
	var path := ROOT.path_join("bad.f2fpack")
	var refused := 0
	var tried := 0
	for change: Callable in [
			func(bytes: PackedByteArray) -> PackedByteArray: return bytes.slice(0, bytes.size() - 10),
			func(bytes: PackedByteArray) -> PackedByteArray: return bytes + PackedByteArray([1, 2, 3]),
			func(bytes: PackedByteArray) -> PackedByteArray: return "hello".to_utf8_buffer(),
			func(bytes: PackedByteArray) -> PackedByteArray:
				bytes[bytes.size() - 40] ^= 0xff
				return bytes,
			func(bytes: PackedByteArray) -> PackedByteArray:
				bytes.encode_u32(8, 0x7fffffff)
				return bytes]:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_buffer(change.call(good.duplicate()) as PackedByteArray)
		file.close()
		tried += 1
		refused += 1 if ContentPack.open(path) == null else 0
	check(refused == tried, "cut short, added to, changed or no pack at all: refused (%d of %d)" % [refused, tried])
	# A manifest that promises less than what unpacks out of it.
	var bomb := PackedByteArray()
	bomb.resize(4 * 1024 * 1024)
	var packed := bomb.compress(FileAccess.COMPRESSION_ZSTD)
	var manifest := JSON.stringify({"format": ContentPack.FORMAT, "format_version": 1, "id": "pack_x", "name": "X", "version": 1,
		"items": [{"kind": "map", "id": "map_x", "name": "X", "size": 100, "packed": packed.size(), "sha256": ContentPack.hash_of(bomb)}]}).to_utf8_buffer()
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(ContentPack.MAGIC.to_ascii_buffer())
	file.store_32(manifest.size())
	file.store_buffer(manifest)
	file.store_buffer(packed)
	file.close()
	check(ContentPack.open(path) == null, "something that unpacks to more than it says is refused")

	var pack := ContentPack.open(ROOT.path_join("yard.f2fpack"))
	pack.items[0].id = "../../escape"
	check(not pack.save(path).is_empty(), "an ID that is a path is no ID")
	pack = ContentPack.open(ROOT.path_join("yard.f2fpack"))
	var official := OfficialMaps.load_map(OfficialMaps.DEFAULT_ID)
	pack.items[0].id = official.map_id
	pack.items[0].bytes = official.to_json().to_utf8_buffer()
	check(bo.inspect(pack)[pack.items[0].key()]["state"] == ContentLibrary.BLOCKED and (bo.install(pack, [pack.items[0].key()])["installed"] as Array).is_empty(),
		"nobody replaces an official map")
	pack.items[0].bytes = "{}".to_utf8_buffer()
	pack.items[0].id = "map_empty"
	check(bo.inspect(pack)[pack.items[0].key()]["state"] == ContentLibrary.BLOCKED, "a map that cannot be read is not offered")
	check(anna.maps.list_maps().size() == 1, "and nothing else has changed")


func _test_screen(anna: ContentLibrary, bo: ContentLibrary) -> void:
	section("The screen")
	var scene := load("res://scenes/community/community_content.tscn") as PackedScene
	var mine := scene.instantiate() as Control
	mine.set("library", anna)
	tree.root.add_child(mine)
	await wait_frames(2)
	var boxes := mine.get("share_boxes") as Dictionary
	check(boxes.size() == 3, "lists a map, a tactic and a world (%d)" % boxes.size())
	for key: String in boxes:
		(boxes[key] as CheckBox).button_pressed = key.begins_with(ContentPack.MAP)
	(mine.get("name_edit") as LineEdit).text = "From the screen"
	var path := ROOT.path_join("screen.f2fpack")
	check(str(mine.call("export_pack", path)).is_empty() and ContentPack.open(path).items.size() == 1, "packs what is ticked")
	mine.queue_free()
	var other := scene.instantiate() as Control
	other.set("library", bo)
	tree.root.add_child(other)
	await wait_frames(2)
	check(not bool(other.call("open_pack", ROOT.path_join("bad.f2fpack"))) and not (other.get("message") as Label).text.is_empty(), "says why a file will not open")
	check(bool(other.call("open_pack", path)), "opens a pack")
	var offered := other.get("install_boxes") as Dictionary
	check(offered.size() == 1 and not (offered.values()[0] as CheckBox).button_pressed, "one's own changed map is not ticked by itself")
	(offered.values()[0] as CheckBox).button_pressed = true
	check(((other.call("install_pack") as Dictionary)["installed"] as Array).size() == 1, "and replaced when asked")
	var pack_id := str(ContentPack.open(path).id)
	other.call("_ask_removal", pack_id)
	other.call("remove_pack", pack_id)
	check(not bo.installed.has(pack_id) and bo.maps.load_map("map_anna_yard") == null, "taken out from the list")
	other.queue_free()
	await wait_frames(2)


## A map of one's own, a world played on it, both in one pack, and a career in that world. Careers look
## for maps in the player's own folder, so this part uses it and cleans up.
func _test_world_maps() -> void:
	section("Worlds with maps of their own")
	var library := ContentLibrary.new(null, null, WorldDatabases.new(ROOT.path_join("cleo/databases")), ROOT.path_join("cleo/packs.json"))
	var map := OfficialMaps.load_map("map_f2f_kestrel_keep")
	map.map_id = "map_test_cleo_keep"
	map.name = "Cleo's Keep"
	check(library.maps.save(map) == OK and not CareerMaps.can_play(map.map_id), "a saved map is not ready for careers by itself")
	var errors: Array[String] = []
	var shipped := library.worlds.open_database(WorldDatabases.default_path(), errors)
	var draft := WorldDbDraft.start(shipped, "Cleo's World", "Cleo", errors, ROOT.path_join("cleo/drafts"))
	shipped.close()
	check(draft != null and draft.map_pool() == CareerMaps.OFFICIAL, "a world is played on the official maps")
	check(not draft.set_map(map.map_id, true).is_empty(), "a map without a simulation graph is refused")
	library.prepare_maps([_key(ContentPack.MAP, map.map_id)], tree.root)
	check(CareerMaps.can_play(map.map_id) and CareerMaps.name_of(map.map_id) == "Cleo's Keep", "until its graph is made")
	check(draft.publish(library.worlds).is_empty(), "the world is published")
	var version := draft.world.version()
	check(draft.set_map(map.map_id, true).is_empty(), "then the world takes it")
	for official: String in CareerMaps.OFFICIAL.slice(2):
		draft.set_map(official, false)
	check(draft.map_pool().size() == 3 and not draft.set_map(map.map_id, false).is_empty(), "three maps are the least")
	check(draft.publish(library.worlds).is_empty() and draft.world.version() == version + 1, "other maps make a new version")
	var key := _key(ContentPack.WORLD, draft.world.database_id())
	draft.close()
	var path := ROOT.path_join("cleo.f2fpack")
	var made := library.make(path, "Cleo", "Cleo", "", [key])
	check(str(made["error"]).is_empty() and (made["pack"] as ContentPack).items.size() == 2, "a world brings its map along")

	_forget(library, map.map_id)
	var saves := CareerSaves.new(ROOT.path_join("cleo/careers"), library.worlds)
	var profile := {"first_name": "Cleo", "last_name": "Rook", "nickname": "Cleo", "nation_id": "se", "preferred_role": &"support", "difficulty": &"standard", "age": 20}
	var world_path := "%s/%s.f2fdb" % [library.worlds.user_dir, key.get_slice(":", 1)]
	var refused := saves.create_career("Without", profile, world_path)
	check(refused.error.contains("Cleo's Keep"), "without the map no career starts, and it says which (%s)" % refused.error)
	var pack := ContentPack.open(path)
	check((library.install(pack, _keys(pack))["problems"] as Array).is_empty(), "the pack brings it")
	library.prepare_maps(_keys(pack), tree.root)
	var session := saves.create_career("With", profile, world_path)
	check(session.error.is_empty(), "and a career starts (%s)" % session.error)
	if session.error.is_empty():
		var repo := session.repo
		check(repo.map_pool().size() == 3 and repo.map_pool().has(map.map_id), "played on the world's maps")
		var dice := RandomNumberGenerator.new()
		dice.seed = 5
		check(CareerCalendar.advance_to(repo, 28, dice), "four weeks pass")
		var used := repo.db.rows("SELECT map_id, COUNT(*) AS maps FROM sim_map GROUP BY map_id;")
		check(used.size() == 3 and used.any(func(entry: Dictionary) -> bool: return str(entry["map_id"]) == map.map_id), "and nothing else (%s)" % [used])
	check(library.remove(pack.id).is_empty() and not CareerMaps.can_play(map.map_id), "taken out, it is gone with its graph")
	if session.error.is_empty():
		check(session.repo.missing_maps() == (["Cleo's Keep"] as Array[String]) and CareerMaps.name_of(map.map_id) == "Cleo's Keep", "the career still knows it by name, and that it is missing")
		session.close()
	_forget(library, map.map_id)


func _forget(library: ContentLibrary, map_id: String) -> void:
	for file: String in [library.maps.path_for(map_id), library.maps.path_for(map_id) + ".bak", SimMap.LOCAL_DIR.path_join(map_id + ".json")]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	SimMap.clear_cache()


func _clean(folder: String) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for file: String in dir.get_files():
		DirAccess.remove_absolute(folder.path_join(file))
	for child: String in dir.get_directories():
		_clean(folder.path_join(child))
	DirAccess.remove_absolute(folder)
