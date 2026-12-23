extends TestSuite
## Watching a simulated match in 3D: the round as it is written down, the movement made of it, and the viewer.

const MAP_ID: String = "map_f2f_kilnmarket"


func suite_name() -> String:
	return "Match viewer"


func run() -> void:
	var map := SimMap.for_map(MAP_ID)
	check(map != null, "the test map has a simulation graph")
	if map == null:
		return
	var engine := _test_recording(map)
	_test_movement(engine)
	_test_corner()
	await _test_viewer(engine)


func _team(name: String, level: float) -> MatchEngine.SimTeam:
	var team := MatchEngine.SimTeam.new()
	team.id = name
	team.name = name
	var roles: Array[StringName] = [&"igl", &"sniper", &"entry", &"lurker", &"support"]
	for index: int in 5:
		var player := MatchEngine.SimPlayer.new()
		player.id = "%s_%d" % [name, index]
		player.name = "Player %s%d" % [name, index]
		player.role = roles[index]
		for key: StringName in CareerCatalog.ABILITIES:
			player.skills[key] = roundi(level)
		team.players.append(player)
	return team


func _engine(map: SimMap, keeps: bool) -> MatchEngine:
	var dice := RandomNumberGenerator.new()
	dice.seed = 77
	var engine := MatchEngine.new(dice, 8)
	engine.sim_map = map
	engine.keeps_replays = keeps
	return engine


func _test_recording(map: SimMap) -> MatchEngine:
	section("A round written down")
	var plain := _engine(map, false)
	var without := plain.play_map(_team("H", 66.0), _team("A", 64.0))
	var engine := _engine(map, true)
	var played := engine.play_map(_team("H", 66.0), _team("A", 64.0))
	check(played["score"] == without["score"] and played["events"] == without["events"], "being watched changes nothing about the match")
	var rounds := (played["timeline"] as Dictionary)["rounds"] as Array
	check(plain.replays.is_empty() and engine.replays.size() == rounds.size(), "every round is kept, and only when asked for")
	var fits := true
	var whole := true
	for index: int in rounds.size():
		var replay := engine.replays[index]
		var story := rounds[index] as Dictionary
		var kills := replay.events.filter(func(event: Dictionary) -> bool: return str(event["kind"]) == "kill")
		fits = fits and replay.winner == int(story["winner"]) and replay.how == str(story["how"]) and kills.size() == (story["kills"] as Array).size()
		for event: Dictionary in kills:
			fits = fits and replay.hp[int(event["to"])][int(event["t"])] <= 0 and replay.hp[int(event["to"])][int(event["t"]) - 1] > 0
		for player: int in 10:
			whole = whole and replay.at[player].size() == replay.seconds() + 1 and replay.hp[player].size() == replay.seconds() + 1
		whole = whole and replay.at.size() == 10 and not Array(replay.at[0]).has(-1)
	check(fits, "with the same winner, ending and kills as the match report")
	check(whole, "and everybody's place and health in every second")
	return engine


## A bare floor: every way is straight, everything is in sight.
static func _open_ground() -> RoundChoreographer:
	return RoundChoreographer.new(func(from: Vector3, to: Vector3) -> PackedVector3Array: return PackedVector3Array([from, to]),
		func(_from: Vector3, _to: Vector3) -> bool: return true, func(point: Vector3) -> Vector3: return point)


func _test_movement(engine: MatchEngine) -> void:
	section("Movement")
	var fastest := 0.0
	var still := true
	var faced := 0
	var fights := 0
	var ordered := true
	for replay: RoundReplay in engine.replays:
		var motion := _open_ground().work_out(replay)
		var before := -1.0
		for event: Dictionary in motion.events:
			ordered = ordered and float(event["at"]) >= before and float(event["at"]) <= motion.seconds
			before = float(event["at"])
			if str(event["kind"]) == "burst":
				var by := int(event["by"])
				var on := int(event["to"])
				var way := motion.position_of(on, before) - motion.position_of(by, before)
				if way.length() > 1.0:
					fights += 1
					faced += 1 if absf(angle_difference(motion.yaw_of(by, before), atan2(-way.x, -way.z))) < 0.5 else 0
		for player: int in 10:
			var line := motion.points[player]
			for index: int in range(1, line.size()):
				fastest = maxf(fastest, line[index].distance_to(line[index - 1]) * RoundChoreographer.RATE)
			var died := motion.died[player]
			still = still and (died == INF or motion.position_of(player, died) == motion.position_of(player, died + 5.0))
	check(fastest <= RoundChoreographer.TOP_SPEED + 0.01, "nobody runs faster than a player can (%.1f m/s)" % fastest)
	check(still, "the dead stay where they fell")
	check(ordered, "things happen in the order they were simulated")
	check(fights > 50 and faced > fights * 0.9, "who shoots looks at who they shoot (%d of %d)" % [faced, fights])


## One attacker walks toward a defender behind a wall along x = 0 with a gap at z > 10.
func _test_corner() -> void:
	section("Round the corner")
	var replay := RoundReplay.new()
	replay.add_place("a", Vector3(-12, 0, 0), 4.0, true)
	replay.add_place("b", Vector3(12, 0, 0), 4.0, false)
	replay.add_player("one", "One", 0, "wpn_ak47")
	replay.add_player("two", "Two", 1, "wpn_ak47")
	for second: int in 8:
		replay.add_second(0, "a", "b", second * 0.05, 100, 0)
		replay.add_second(1, "b", "", 0.0, 100, 0)
	replay.note(6, "burst", "one", "two", {"weapon": "wpn_ak47", "rounds": 2})
	var sees := func(from: Vector3, to: Vector3) -> bool:
		if signf(from.x) == signf(to.x):
			return true
		return from.lerp(to, from.x / (from.x - to.x)).z > 10.0
	var walk := func(from: Vector3, to: Vector3) -> PackedVector3Array:
		return PackedVector3Array([from, to]) if sees.call(from, to) else PackedVector3Array([from, Vector3(0, 0, 11), to])
	var motion := RoundChoreographer.new(walk, sees, func(point: Vector3) -> Vector3: return point).work_out(replay)
	var at := float(motion.events[0]["at"])
	check(sees.call(motion.position_of(0, at), motion.position_of(1, at)), "whoever comes is where they see the other when they shoot")
	check(motion.position_of(0, at).distance_to(motion.position_of(1, at)) >= RoundChoreographer.CLOSE - 1.0, "and not on top of them")


func _test_viewer(engine: MatchEngine) -> void:
	section("The viewer")
	var viewer := MatchViewer.new()
	tree.root.add_child(viewer)
	var names: Array[String] = ["Home", "Away"]
	var replay := engine.replays[3]
	var problem := await viewer.play(replay, names)
	check(problem.is_empty() and viewer.is_playing(), "a real map with ten players in it (%s)" % problem)
	if not problem.is_empty():
		viewer.queue_free()
		return
	var seen := 0
	var kills := 0
	for event: Dictionary in viewer.motion.events:
		if str(event["kind"]) == "kill" and not EquipmentCatalog.is_utility(StringName(str(event["weapon"]))):
			kills += 1
			if viewer._sees(viewer.motion.position_of(int(event["by"]), float(event["at"])) + RoundChoreographer.EYES,
					viewer.motion.position_of(int(event["to"]), float(event["at"])) + RoundChoreographer.EYES):
				seen += 1
	check(kills > 0 and seen * 3 >= kills * 2, "most kills happen in sight of each other (%d of %d)" % [seen, kills])
	var ended: Array[bool] = [false]
	viewer.round_seen.connect(func() -> void: ended[0] = true)
	viewer.speed = 2
	viewer.time = viewer.motion.seconds - 8.0
	for frame: int in 1200:
		await wait_frames(1)
		if ended[0]:
			break
	check(ended[0], "the round is shown to its end")
	var standing := 0
	for player: int in 10:
		standing += 1 if viewer._health[player] > 0 else 0
	var alive := 0
	for player: int in 10:
		alive += 1 if replay.hp[player][replay.seconds()] > 0 else 0
	check(standing == alive, "with as many left as in the match (%d)" % standing)
	check((await viewer.play(engine.replays[4], names)).is_empty(), "and the next round follows")
	for view: int in MatchViewer.View.size():
		viewer._on_pressed(&"camera")
		await wait_frames(1)
	viewer._on_pressed(&"next")
	check(viewer.view == MatchViewer.View.PLAYER, "the camera can stay with a player")
	viewer._on_pressed(&"pause")
	var stopped := viewer.time
	await wait_frames(3)
	check(is_equal_approx(viewer.time, stopped), "and the picture stops on Pause")
	viewer.close()
	check(not viewer.visible and not viewer.is_playing(), "Back closes it")
	viewer.queue_free()
	await wait_frames(2)
