class_name SeriesBatch
extends RefCounted
## Plays several series of the career world side by side on worker threads. What a series needs from the
## database is read before ([method SeriesRun.prepare]) and what comes of it is written after
## ([method SeriesRun.conclude]), both on the calling thread. While they play, nothing is shared:
## each lane has its own copies of the maps' graphs and each series its own dice, so a seed gives the
## same results however many lanes there are.

## Measured in a release build: more lanes are slower again, because reading a named property or key makes
## every thread wait for the same counter inside the engine.
const MOST_LANES: int = 4

var _runs: Array[SeriesRun] = []
var _next: int = 0
var _guard := Mutex.new()


## Plays every one of [param runs] to its end. They must be prepared.
static func play(runs: Array[SeriesRun]) -> void:
	if runs.is_empty():
		return
	# One core is left for the game itself.
	var lanes := mini(runs.size(), clampi(OS.get_processor_count() - 1, 1, MOST_LANES))
	if lanes == 1:
		for run: SeriesRun in runs:
			run.play_out()
		return
	# Everything that is worked out on first use is there before the threads start.
	RoundSim.load_guns()
	for id: StringName in WeaponCatalog.DATA.keys() + EquipmentCatalog.DATA.keys():
		WeaponCatalog.get_definition(id)
	for run: SeriesRun in runs:
		for map_id: String in run.maps:
			for lane: int in lanes:
				SimMap.for_map(map_id, lane)
	var batch := SeriesBatch.new()
	batch._runs = runs
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(batch._work, lanes, lanes, true, "Series"))


## One lane: takes the next series nobody plays yet until there are none.
func _work(lane: int) -> void:
	while true:
		_guard.lock()
		var index := _next
		_next += 1
		_guard.unlock()
		if index >= _runs.size():
			return
		_runs[index].lane = lane
		_runs[index].play_out()
