class_name TownSuite
extends TestSuite
## The town: places, rooms and doors fit together, everything leads to a page that exists, every room can be walked in, and designed
## scenes take the place of simple rooms.


func suite_name() -> String:
	return "The town"


func run() -> void:
	_test_data()
	_test_open()
	_test_whereabouts()
	await _test_rooms()


func _test_data() -> void:
	section("Places, rooms and doors")
	var wrong: Array[String] = []
	var count := 0
	for place: String in TownMap.PLACES:
		if TownMap.entrance(place).is_empty():
			wrong.append("no way out of %s" % place)
		for room: String in TownMap.PLACES[place]["rooms"]:
			count += 1
			for door: String in TownMap.ROOMS[room]["doors"]:
				if door == String(TownMap.EXIT):
					continue
				if not TownMap.ROOMS.has(door) or TownMap.place_of(door) == place and not (TownMap.ROOMS[door]["doors"] as Array).has(room):
					wrong.append("%s to %s" % [room, door])
			var reached: Array[String] = [TownMap.entrance(place)]
			for next: String in reached:
				for door: String in TownMap.ROOMS[next]["doors"]:
					if TownMap.place_of(door) == place and not reached.has(door):
						reached.append(door)
			if not reached.has(room):
				wrong.append("%s is cut off" % room)
	check(wrong.is_empty() and count == TownMap.ROOMS.size(), "every room belongs to a place and its doors lead both ways (%s)" % [wrong])
	# The career's interface has every page they open.
	var pages: Array = (load("res://scenes/career_hub/career_hub.gd") as GDScript).get_script_constant_map()["PAGES"]
	for id: String in TownMap.THINGS:
		for manager: int in 2:
			var page := StringName(str((TownMap.THINGS[id]["pages"] as Array)[manager]))
			if page in [&"-", &"", &"continue"]:
				continue
			if not pages.any(func(entry: Dictionary) -> bool: return entry["id"] == page and str(entry.get("career", "")) in ["", "manager" if manager == 1 else "player"]):
				wrong.append("%s (%s): %s" % [id, "manager" if manager == 1 else "player", page])
		if not TownMap.ROOMS.values().any(func(room: Dictionary) -> bool: return (room["things"] as Array).has(id)):
			wrong.append("%s is nowhere" % id)
	check(wrong.is_empty(), "everything there is to do opens a page of that career (%s)" % [wrong])


func _test_open() -> void:
	section("Who gets in")
	check(TownMap.closed("mall", true, true, 720) != "" and TownMap.closed("mall", false, false, 720) == "" and TownMap.closed("club", false, false, 720) != "" and TownMap.closed("club", false, true, 180) == "",
		"the shopping centre is for players, the club house for those with a club")
	check(TownMap.closed("gym", false, true, 5 * 60).contains("06:00") and TownMap.closed("gym", false, true, 6 * 60) == "" and TownMap.closed("home", true, false, 180) == "", "places close, home never does")
	check(TownMap.things("gym", false, false).is_empty() and TownMap.things("gym", false, true).size() == 2, "a workout with a teammate needs a team")


func _test_whereabouts() -> void:
	section("Who is where")
	var counts: Dictionary[String, int] = {}
	var keen := 0
	var lazy := 0
	for index: int in 1500:
		var place := AroundTown.haunt("p%d" % index, 10, 3, 15 * 60)
		counts[place] = counts.get(place, 0) + 1
		keen += int(AroundTown.haunt("p%d" % index, 18, 3, 15 * 60) == "gym")
		lazy += int(AroundTown.haunt("p%d" % index, 4, 3, 15 * 60) == "gym")
	check(counts.size() == 6 and counts[""] > 500, "people are all over town, or at home (%s)" % [counts])
	check(keen > lazy * 1.5, "professionals are in the gym more often (%d, %d)" % [keen, lazy])
	check(AroundTown.haunt("p1", 10, 3, 15 * 60) == AroundTown.haunt("p1", 10, 3, 15 * 60 + 20) and AroundTown.haunt("p1", 10, 3, 3 * 60) == "", "they stay a while, and are in bed at night")
	check(MatchNight.is_together(1080, 960) and not MatchNight.is_together(1080, 950) and not MatchNight.is_together(1080, 1200), "before a match the team is together for two hours")
	check(MatchNight.place_for(CareerFixtures.COMPETITION) == TownMap.GAMING and MatchNight.place_for("Open League") == TownMap.ARENA, "matchmaking is played at the gaming centre, everything else at the arena")
	var one: Array[Dictionary] = [{"name": "Waltz"}]
	var many: Array[Dictionary] = [{"name": "Waltz"}, {"name": "Zebu"}, {"name": "Quartz"}]
	check(AroundTown.who_text(one) == "Waltz" and AroundTown.who_text(many) == "Waltz and 2 others", "the map names them")


func _facts(room: String, manager: bool) -> Dictionary:
	return {"name": TownMap.ROOMS[room]["name"], "size": TownMap.ROOMS[room].get("plain", Vector2(9, 8)), "room_for": TownMap.ROOMS[room]["people"], "doors": TownMap.doors(room, manager, true),
		"things": TownMap.things(room, manager, true), "people": [], "club": "Anvil", "short": "ANV", "colour": Color.ORANGE, "minute": 720, "manager": manager, "cups": 2, "every_cup": 2, "medals": 1, "board": ["18:00   ANV vs OTT   Open League"], "match": {},
		"day": "Monday", "date": Vector2i(3, 14), "comfort": 1, "next": "", "level": 9, "plan": [], "practice": ""}


func _test_rooms() -> void:
	section("Every room, for a player and a manager")
	for room: String in TownMap.ROOMS:
		for manager: bool in [false, true]:
			if manager and str(TownMap.PLACES[TownMap.place_of(room)]["for"]) == TownMap.PLAYER:
				continue
			await _walk(WorldScene.make_room(room), _facts(room, manager), "%s (%s)" % [room, "manager" if manager else "player"])
	section("A designed room")
	var facts := _facts("gym", false)
	facts["things"] = TownMap.things("gym", false, true)
	await _walk(DesignedRoom.new(RoomTemplate.make("gym")), facts, "the template")
	var designed := DesignedRoom.new(RoomTemplate.make("home"))
	tree.root.add_child(designed)
	designed.build(_facts("home", true))
	check(designed.spot(&"wardrobe").is_empty() and not designed.spot(&"computer").is_empty() and designed.screen() == null, "shows only what is there for them")
	designed.queue_free()
	await wait_frames(2)


func _walk(place: WorldPlace, facts: Dictionary, title: String) -> void:
	tree.root.add_child(place)
	place.build(facts)
	var walker := WorldWalker.new()
	tree.root.add_child(walker)
	walker.input_enabled = false
	await wait_physics_frames(2)
	var wrong: Array[String] = []
	for entry: Dictionary in (facts["doors"] as Array) + (facts["things"] as Array):
		if place.spot(entry["id"] as StringName).is_empty():
			wrong.append("no %s" % entry["id"])
	for spot: Dictionary in place.spots + place.stands:
		walker.place(spot["at"] as Vector3, spot["look"] as Vector3)
		await wait_physics_frames(6)
		if walker.position.distance_to(spot["at"] as Vector3) > 0.12:
			wrong.append("no space at %s %s" % [spot.get("id", "stand"), spot["at"]])
	if int(facts["room_for"]) > place.stands.size():
		wrong.append("room for %d of %d people" % [place.stands.size(), facts["room_for"]])
	check(wrong.is_empty(), "%s: everything is there and can be stood at (%s)" % [title, wrong])
	walker.queue_free()
	place.queue_free()
	await wait_frames(1)
