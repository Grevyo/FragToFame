extends SceneTree
## Writes a scene to start designing a room of the town from: the simple room with a marker for everything the game needs in it.
##   godot --headless --path . --script res://tools/make_room_template.gd -- --room=gym
## The game uses scenes/world/places/<room>.tscn as soon as it is there. A scene that exists is never overwritten. docs/WORLD_PLACES.md.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var id := ""
	var to := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--room="):
			id = argument.trim_prefix("--room=")
		elif argument.begins_with("--to="):
			to = argument.trim_prefix("--to=")
	if not TownMap.ROOMS.has(id):
		print("Which room? --room=<one of %s>" % ", ".join(PackedStringArray(TownMap.ROOMS.keys())))
		quit(1)
		return
	if to.is_empty():
		to = DesignedRoom.path_of(id)
	if FileAccess.file_exists(to):
		print("%s exists already; it stays as it is." % to)
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(to.get_base_dir()))
	var problem := ResourceSaver.save(RoomTemplate.make(id), to)
	print("Wrote %s" % to if problem == OK else "Could not write %s: %s" % [to, error_string(problem)])
	quit(0 if problem == OK else 1)
