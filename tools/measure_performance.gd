extends SceneTree
## Developer aid (needs a window): measures how smoothly the FPS runtime runs, with the frame cap
## and vsync off. Prints, for each map, a 5v5 bot match's average frame rate, the slowest 1% of
## frames, processor and graphics time per frame and draw calls; then the longest frame caused by
## each weapon swap, first time and again.
##
## Run:  <godot> --path <project> --script res://tools/measure_performance.gd -- [--maps=barnwell,saffra]
##       [--seconds=6] [--set=ink:0,bounce:0] [--size=1920x1080] [--no-swaps]
## Settings given with --set apply to this run only; nothing is saved.

const SWAPS: Array[StringName] = [&"wpn_ak47", &"wpn_m4a1", &"wpn_l118a1", &"wpn_m24", &"wpn_sks", &"wpn_m14_ebr"]

var _args: Dictionary[String, String] = {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	for argument: String in OS.get_cmdline_user_args():
		var pair := argument.trim_prefix("--").split("=")
		_args[pair[0]] = pair[1] if pair.size() > 1 else "1"
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var app := root.get_node("App")
	for map_id: String in OfficialMaps.ids():
		if _args.has("maps") and not Array(_args["maps"].split(",")).any(func(part: String) -> bool: return map_id.contains(part)):
			continue
		await _measure_map(app, map_id)
	quit(0)


func _measure_map(app: Node, map_id: String) -> void:
	var loading := Time.get_ticks_msec()
	app.call("start_practice_match", OfficialMaps.load_map(map_id))
	for i: int in 30:
		await process_frame
	loading = Time.get_ticks_msec() - loading
	var sandbox := current_scene
	if sandbox == null or sandbox.get("graphics") == null:
		printerr("the match did not start on ", map_id)
		return
	var graphics: Variant = sandbox.get("graphics")
	graphics.options.merge(VideoSettings.DEFAULTS, true)
	graphics.options["display"] = 0
	graphics.options["limit"] = 1  # No VSync.
	for entry: String in str(_args.get("set", "")).split(",", false):
		graphics.options[entry.get_slice(":", 0)] = int(entry.get_slice(":", 1))
	graphics.apply_options()
	var size: PackedStringArray = str(_args.get("size", "2560x1440")).split("x")
	root.size = Vector2i(int(size[0]), int(size[1]))
	await create_timer(2.0).timeout
	var frames: Array[float] = []
	var cpu := 0.0
	var gpu := 0.0
	var draws := 0.0
	var process := 0.0
	var physics := 0.0
	var started := Time.get_ticks_usec()
	var last := started
	while Time.get_ticks_usec() - started < int(float(str(_args.get("seconds", "6"))) * 1000000.0):
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		last = now
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu()
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		process += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		physics += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var count := frames.size()
	var average := (last - started) / 1000.0 / count
	frames.sort()
	print("%s %s: %.0f fps (%.2f ms), slowest 1%% %.1f ms, longest %.1f ms | render cpu %.2f gpu %.2f, process %.2f, physics tick %.2f ms, %d draws | load %d ms" % [
		map_id.trim_prefix("map_f2f_"), root.size, 1000.0 / average, average, frames[int(count * 0.99)], frames.back(), cpu / count, gpu / count,
		process / count, physics / count, int(draws / count), loading])
	if not _args.has("no-swaps"):
		await _measure_swaps(sandbox)
		_args["no-swaps"] = "1"


## The longest frame in the half second after each swap, twice round.
func _measure_swaps(sandbox: Node) -> void:
	var player := sandbox.get_node("Player") as FirstPersonController
	for round_number: int in 2:
		var parts: PackedStringArray = []
		for id: StringName in SWAPS:
			for slot: int in [1, 2]:
				var worst := 0.0
				var last := Time.get_ticks_usec()
				if slot == 1:
					player.weapons.set_loadout([id, &"wpn_mk23"])
				player.weapons.select_slot(slot)
				var until := last + 400000
				while last < until:
					await process_frame
					var now := Time.get_ticks_usec()
					worst = maxf(worst, (now - last) / 1000.0)
					last = now
				parts.append("%s %.0f" % [player.weapons.current().definition.id, worst])
		print("swaps, round %d, longest frame in ms: %s" % [round_number + 1, ", ".join(parts)])
