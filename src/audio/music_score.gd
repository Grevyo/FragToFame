class_name MusicScore
extends RefCounted
## Composes and renders the game's original music: quiet, slow loops of pads, bass and plucked notes over a chord progression.
## Pure and deterministic, like [SoundSynth]. Notes that ring past the end come back in at the beginning, so a loop has no seam.
## The files are made by tools/generate_music.gd.

const RATE: int = 22050
## Track → {bpm, chords (each a bar of four beats: MIDI notes, the first is the bass), arp (steps of the chord, -1 a rest), seed}.
const TRACKS: Dictionary[StringName, Dictionary] = {
	&"music_menu": {"bpm": 76.0, "seed": 11, "arp": [0, 2, 3, 1, -1, 2, 1, -1], "chords": [
		[45, 57, 60, 64, 71], [41, 57, 60, 64, 67], [48, 55, 60, 64, 71], [43, 55, 59, 62, 69],
		[45, 57, 60, 64, 71], [41, 57, 60, 65, 67], [50, 57, 60, 65, 69], [40, 56, 59, 62, 68]]},
	&"music_career": {"bpm": 68.0, "seed": 23, "arp": [0, -1, 2, -1, 3, -1, 1, -1], "chords": [
		[38, 57, 60, 65, 69], [46, 58, 62, 65, 69], [41, 57, 60, 65, 67], [48, 55, 60, 64, 67],
		[38, 57, 60, 64, 65], [43, 58, 62, 65, 69], [46, 58, 62, 65, 67], [45, 57, 61, 64, 67]]},
}
const PEAK: float = 0.5
## Times the chords go round before the loop begins again; the plucked notes differ each time.
const PASSES: int = 3


static func seconds(track: StringName) -> float:
	return PASSES * (TRACKS[track]["chords"] as Array).size() * 4.0 * 60.0 / float(TRACKS[track]["bpm"])


static func frequency(note: float) -> float:
	return 440.0 * pow(2.0, (note - 69.0) / 12.0)


static func render(track: StringName) -> PackedFloat32Array:
	var score := TRACKS[track]
	var mix := PackedFloat32Array()
	mix.resize(int(seconds(track) * RATE))
	var dice := RandomNumberGenerator.new()
	dice.seed = int(score["seed"])
	var beat := 60.0 / float(score["bpm"])
	var chords: Array = score["chords"]
	var arp: Array = score["arp"]
	for bar: int in chords.size() * PASSES:
		var start := bar * 4.0 * beat
		var chord: Array = chords[bar % chords.size()]
		# The bass, softly on the first beat and again on the third.
		_note(mix, start, float(chord[0]), beat * 2.4, 0.04, 0.30, 0.25)
		_note(mix, start + beat * 2.5, float(chord[0]), beat * 1.4, 0.04, 0.16, 0.25)
		for note: int in chord.slice(1):
			# Two voices a hair apart make a pad breathe.
			for detune: float in [-0.05, 0.05]:
				_pad(mix, start, note + detune, beat * 4.0, 0.055)
		for step: int in arp.size():
			if int(arp[step]) < 0 or dice.randf() < 0.18:
				continue
			_note(mix, start + step * beat * 0.5, float(chord[1 + int(arp[step])]) + 12.0, 0.9, 0.006, dice.randf_range(0.07, 0.12), 0.35)
	var loudest := 0.0
	for sample: float in mix:
		loudest = maxf(loudest, absf(sample))
	for index: int in mix.size():
		mix[index] *= PEAK / loudest
	return mix


## A struck note: it starts at once and dies away over [param ring] seconds.
static func _note(mix: PackedFloat32Array, at: float, note: float, ring: float, attack: float, gain: float, overtone: float) -> void:
	var step := TAU * frequency(note) / RATE
	var first := int(at * RATE)
	var phase := 0.0
	for index: int in int(ring * 3.0 * RATE):
		var t := float(index) / RATE
		phase += step
		mix[(first + index) % mix.size()] += (sin(phase) + overtone * sin(phase * 2.0) * exp(-t * 3.0)) * minf(t / attack, 1.0) * exp(-t * 2.2 / ring) * gain


## A held note that swells and fades into the next bar.
static func _pad(mix: PackedFloat32Array, at: float, note: float, length: float, gain: float) -> void:
	var step := TAU * frequency(note) / RATE
	var first := int(at * RATE)
	var count := int(length * 1.5 * RATE)
	var phase := 0.0
	for index: int in count:
		phase += step
		var along := float(index) / count
		mix[(first + index) % mix.size()] += (sin(phase) + 0.18 * sin(phase * 2.0) + 0.06 * sin(phase * 3.0)) * pow(sin(PI * along), 1.3) * gain


## A looping 16-bit stream of [param samples].
static func to_stream(samples: PackedFloat32Array) -> AudioStreamWAV:
	var stream := SoundSynth.to_stream(samples)
	stream.mix_rate = RATE
	return looped(stream)


static func looped(stream: AudioStreamWAV) -> AudioStreamWAV:
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	# By length, not by bytes: imported files are compressed.
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	return stream
