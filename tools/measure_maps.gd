extends SceneTree
## Measures how tight maps play ([MapSpace]) and prints each against the limits.
##   <godot> --headless --path <project> --script res://tools/measure_maps.gd -- [--map=<id>] [--plan=<dir>] [--check]
## --plan writes <dir>/<map id>.json for drawing plans: spots, widths, sightlines, solids, callouts.
## --check also runs full map validation and prints the route timings.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var only := ""
	var plan := ""
	var full := false
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--map="):
			only = argument.substr(6)
		elif argument.begins_with("--plan="):
			plan = argument.substr(7)
		elif argument == "--check":
			full = true
	var outside := 0
	for map_id: String in OfficialMaps.ids():
		if not only.is_empty() and map_id != only:
			continue
		var doc := OfficialMaps.load_map(map_id)
		var report := MapAnalysis.full_validation(doc, root)
		var analysis := report["analysis"] as MapAnalysis
		if full or analysis == null:
			print(map_id, " errors ", report["errors"], " warnings ", report["warnings"])
		if analysis == null:
			outside += 1
			continue
		if full:
			print(analysis.timing_text())
		var space := await MapSpace.measure(doc, analysis, root)
		outside += 0 if space.within_limits() else 1
		print("%s %s: %s" % ["ok " if space.within_limits() else "OFF", map_id, space.summary()])
		for line: String in space.longest_lines(5):
			print("    ", line)
		if not plan.is_empty():
			_write_plan(plan.path_join(map_id + ".json"), doc, space)
	quit(1 if outside > 0 else 0)


func _write_plan(path: String, doc: MapDocument, space: MapSpace) -> void:
	var spots: Array[Array] = []
	for i: int in space.points.size():
		var at := space.points[i]
		var end := space.sight_ends[i]
		spots.append([at.x, at.y, at.z, space.widths[i], space.sights[i], end.x, end.z])
	var pieces: Array[Dictionary] = []
	for piece: Dictionary in doc.pieces:
		var raw := MapDocument.piece_to_raw(piece)
		raw["kind"] = PieceCatalog.kind(str(piece["type"]))
		pieces.append(raw)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"spots": spots, "pieces": pieces}))
