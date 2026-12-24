extends SceneTree
## Renders the game's original music ([MusicScore]) to res://assets/audio/<track>.wav. Deterministic: running it again gives the same
## files. Supplied replacements go in res://assets/audio/supplied/<track>.ogg and play instead.
##   <godot> --headless --path <project> --script res://tools/generate_music.gd


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var failed := 0
	for track: StringName in MusicScore.TRACKS:
		var error := MusicScore.to_stream(MusicScore.render(track)).save_to_wav(ProjectSettings.globalize_path("%s/%s.wav" % [SoundLibrary.GENERATED_DIR, track]))
		print("%s: %.1f s, %s" % [track, MusicScore.seconds(track), error_string(error)])
		failed += 0 if error == OK else 1
	quit(failed)
