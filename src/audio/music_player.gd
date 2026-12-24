class_name MusicPlayer
extends Node
## Plays the music of the menus and fades from one track to the next. It is silent in matches and where a map is being made. A file
## res://assets/audio/supplied/<track>.ogg (or .mp3, .wav) plays instead of the game's own ([SoundLibrary]).

const BUS: StringName = &"Music"
const MENU: StringName = &"music_menu"
const CAREER: StringName = &"music_career"
const FADE: float = 1.6
const SILENT_DB: float = -50.0

## The track that is playing or coming in; "" when there is none.
var track: StringName = &""
var _playing: AudioStreamPlayer


## The music that belongs to a scene, "" for silence.
static func track_for(scene_id: StringName) -> StringName:
	match String(scene_id):
		"fps_sandbox", "creation_studio":
			return &""
		"career_hub", "room":
			return CAREER
	return MENU


func play(wanted: StringName) -> void:
	if wanted == track:
		return
	track = wanted
	if _playing != null:
		var leaving := _playing
		_playing = null
		var fade := create_tween()
		fade.tween_property(leaving, ^"volume_db", SILENT_DB, FADE)
		fade.tween_callback(leaving.queue_free)
	if wanted.is_empty():
		return
	var stream := SoundLibrary.stream(wanted)
	if stream == null:
		return
	if stream is AudioStreamWAV:
		MusicScore.looped(stream as AudioStreamWAV)
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	_playing = AudioStreamPlayer.new()
	_playing.stream = stream
	_playing.bus = BUS
	_playing.volume_db = SILENT_DB
	add_child(_playing)
	_playing.play()
	create_tween().tween_property(_playing, ^"volume_db", 0.0, FADE)
