class_name TrainingDrills
extends RefCounted
## The training ground's drills: what each one measures, how long it runs and how its measured
## numbers become a 1–100 score. Pure data and maths (no nodes), so scoring is testable.
##
## Drills measure the person at the keyboard. Their results are recorded as measured evidence;
## they never change aim, recoil, movement or reaction in the FPS runtime.

const FLICK: StringName = &"flick"
const REACTION: StringName = &"reaction"
const TRACKING: StringName = &"tracking"
const MOVEMENT: StringName = &"movement"
## The aim trainer ([AimSession]).
const GRID: StringName = &"grid"
const MICRO: StringName = &"micro"
const SWITCH: StringName = &"switch"
const SPRAY: StringName = &"spray"
const PEEK: StringName = &"peek"
const STRAFE: StringName = &"strafe"
const NERVE: StringName = &"nerve"
## A 5v5 practice match against an organisation (played through the match runtime).
const SCRIM: StringName = &"scrim"

const MAP_RANGE: String = "range"
const MAP_COURSE: String = "course"
const MAP_AIM: String = "aim"
## What a score is called, from its lowest on.
const GRADES: Array[Array] = [[95, "World class"], [86, "Elite"], [74, "Professional"], [62, "Semi-pro"], [48, "Club player"], [30, "Casual"], [0, "Beginner"]]

## id → {name, summary, ability (career attribute the evidence speaks to), map, duration (s),
## reps, weapon}.
const DRILLS: Dictionary[StringName, Dictionary] = {
	FLICK: {"name": "Flick range", "summary": "Targets appear one at a time around the range. Kill as many as you can in 60 seconds.",
		"ability": &"aim", "map": MAP_RANGE, "duration": 60.0, "reps": 0, "weapon": WeaponCatalog.AK47},
	REACTION: {"name": "Reaction test", "summary": "Wait for the target, then hit it as fast as you can. Twelve reps; shooting early is a false start.",
		"ability": &"reaction", "map": MAP_RANGE, "duration": 0.0, "reps": 12, "weapon": WeaponCatalog.G17},
	TRACKING: {"name": "Tracking lane", "summary": "Stay on a strafing target for 30 seconds. Accuracy and damage count.",
		"ability": &"aim", "map": MAP_RANGE, "duration": 30.0, "reps": 0, "weapon": WeaponCatalog.M4A1},
	MOVEMENT: {"name": "Movement course", "summary": "Jump and run the course through every checkpoint to the finish. Falling sends you back to the last checkpoint.",
		"ability": &"movement", "map": MAP_COURSE, "duration": 0.0, "reps": 0, "weapon": WeaponCatalog.G17},
	GRID: {"name": "Grid", "summary": "Three targets are always up. Clear as many as you can in 60 seconds: big, fast flicks.",
		"ability": &"aim", "map": MAP_AIM, "duration": 60.0, "reps": 0, "weapon": WeaponCatalog.G17},
	MICRO: {"name": "Small corrections", "summary": "One tiny target, and the next is always close by. Precision before speed, for 45 seconds.",
		"ability": &"crosshair_placement", "map": MAP_AIM, "duration": 45.0, "reps": 0, "weapon": WeaponCatalog.G17},
	SWITCH: {"name": "Target switching", "summary": "Four drifting targets that take five hits each. Finish one, go to the next, for 60 seconds.",
		"ability": &"aim", "map": MAP_AIM, "duration": 60.0, "reps": 0, "weapon": WeaponCatalog.M4A1},
	SPRAY: {"name": "Spray control", "summary": "Hold the AK on one target through the recoil. Only bullets from the fifth on really count. 45 seconds; let go for a new magazine.",
		"ability": &"spray_control", "map": MAP_AIM, "duration": 45.0, "reps": 0, "weapon": WeaponCatalog.AK47},
	PEEK: {"name": "Peekers", "summary": "Twenty heads cross the gaps between the pillars. Hit them before they are gone.",
		"ability": &"reaction", "map": MAP_AIM, "duration": 0.0, "reps": 20, "weapon": WeaponCatalog.AK47},
	STRAFE: {"name": "Stop and shoot", "summary": "Every target makes you run first. Stop, shoot, run on, for 60 seconds. Shots on the move cost points.",
		"ability": &"movement", "map": MAP_AIM, "duration": 60.0, "reps": 0, "weapon": WeaponCatalog.AK47},
	NERVE: {"name": "Pressure", "summary": "Each target is smaller and gone sooner than the last. Miss three and it is over.",
		"ability": &"composure", "map": MAP_AIM, "duration": 0.0, "reps": 0, "weapon": WeaponCatalog.G17},
}

const COUNTDOWN: float = 3.0
## Reaction test: random wait before the target appears, and how long it stays up.
const REACTION_WAIT_MIN: float = 1.2
const REACTION_WAIT_MAX: float = 3.0
const REACTION_WINDOW: float = 1.5
## Tracking: seconds before a downed target stands up again.
const TRACKING_RESPAWN: float = 0.3
## Movement course par time (seconds) when the map does not set one.
const COURSE_PAR: float = 40.0


static func ids() -> Array[StringName]:
	var list: Array[StringName] = []
	list.assign(DRILLS.keys())
	return list


## Whether [AimSession] runs it.
static func is_aim(id: StringName) -> bool:
	return DRILLS.has(id) and str(DRILLS[id]["map"]) == MAP_AIM


static func grade(value: int) -> String:
	for step: Array in GRADES:
		if value >= int(step[0]):
			return str(step[1])
	return str(GRADES[-1][1])


static func is_drill(id: StringName) -> bool:
	return DRILLS.has(id)


static func drill_name(id: StringName) -> String:
	if id == SCRIM:
		return "Scrim (5v5)"
	return str(DRILLS[id]["name"]) if DRILLS.has(id) else String(id)


## The career attribute a drill's evidence speaks to (&"" for scrims).
static func ability(id: StringName) -> StringName:
	return DRILLS[id]["ability"] as StringName if DRILLS.has(id) else &""


## 1–100 from a drill's measured numbers. Benchmarks: a strong flick run is ~50 kills a minute
## at 60% accuracy; an elite reaction average is under 200 ms; a clean course is under par.
static func score(id: StringName, metrics: Dictionary) -> int:
	var value := 0.0
	match id:
		FLICK:
			var per_minute := float(metrics.get("kills", 0)) * 60.0 / maxf(float(metrics.get("duration", 60.0)), 1.0)
			value = per_minute * 1.25 + float(metrics.get("accuracy", 0.0)) * 22.0 + float(metrics.get("headshot_rate", 0.0)) * 10.0
		REACTION:
			if int(metrics.get("reps_hit", 0)) == 0:
				return 1
			value = 160.0 - float(metrics.get("average_ms", 500.0)) * 0.32 - float(metrics.get("false_starts", 0)) * 3.0 \
				- float(metrics.get("misses", 0)) * 4.0
		TRACKING:
			var per_second := float(metrics.get("damage", 0)) / maxf(float(metrics.get("duration", 30.0)), 1.0)
			value = float(metrics.get("accuracy", 0.0)) * 75.0 + per_second * 0.35
		MOVEMENT:
			var time := float(metrics.get("time", 0.0))
			if time <= 0.0 or not bool(metrics.get("finished", false)):
				return 1
			value = 70.0 * float(metrics.get("par", COURSE_PAR)) / time - float(metrics.get("resets", 0)) * 2.0
		GRID:
			value = _per_minute(metrics) * 0.8 + float(metrics.get("accuracy", 0.0)) * 20.0
		MICRO:
			value = _per_minute(metrics) * 0.9 + float(metrics.get("accuracy", 0.0)) * 25.0
		SWITCH:
			value = _per_minute(metrics) * 2.0 + float(metrics.get("accuracy", 0.0)) * 30.0
		SPRAY:
			# Too few late bullets are no spray.
			value = (float(metrics.get("late_accuracy", 0.0)) * 90.0 + float(metrics.get("accuracy", 0.0)) * 15.0) * minf(float(metrics.get("late_shots", 0)) / 120.0, 1.0)
		PEEK:
			var hit := float(metrics.get("kills", 0)) / maxf(float(metrics.get("reps", 0)), 1.0)
			value = hit * (65.0 + clampf((1000.0 - float(metrics.get("average_ms", 1000.0))) / 14.0, 0.0, 35.0))
		STRAFE:
			value = _per_minute(metrics) * 1.3 + float(metrics.get("accuracy", 0.0)) * 10.0 + float(metrics.get("still", 0.0)) * 20.0 if int(metrics.get("kills", 0)) > 0 else 1.0
		NERVE:
			value = float(metrics.get("kills", 0)) * 1.6
		_:
			return 0
	return clampi(roundi(value), 1, 100)


static func _per_minute(metrics: Dictionary) -> float:
	return float(metrics.get("kills", 0)) * 60.0 / maxf(float(metrics.get("duration", 60.0)), 1.0)


## One line summary of a result's numbers for tables ("42 kills · 61% acc · 38% HS").
static func describe(id: StringName, metrics: Dictionary) -> String:
	match id:
		FLICK:
			return "%d kills · %d%% accuracy · %d%% headshots" % [int(metrics.get("kills", 0)),
				roundi(float(metrics.get("accuracy", 0.0)) * 100.0), roundi(float(metrics.get("headshot_rate", 0.0)) * 100.0)]
		REACTION:
			return "average %d ms · best %d ms · %d false starts · %d missed" % [roundi(float(metrics.get("average_ms", 0.0))),
				roundi(float(metrics.get("best_ms", 0.0))), int(metrics.get("false_starts", 0)), int(metrics.get("misses", 0))]
		TRACKING:
			return "%d damage · %d%% accuracy · %d kills" % [int(metrics.get("damage", 0)),
				roundi(float(metrics.get("accuracy", 0.0)) * 100.0), int(metrics.get("kills", 0))]
		MOVEMENT:
			if not bool(metrics.get("finished", false)):
				return "not finished · %d of %d checkpoints" % [int(metrics.get("checkpoints", 0)), int(metrics.get("checkpoint_total", 0))]
			return "%.2f s (par %.0f s) · %d resets" % [float(metrics.get("time", 0.0)), float(metrics.get("par", COURSE_PAR)),
				int(metrics.get("resets", 0))]
		GRID, MICRO, SWITCH:
			return "%d cleared · %d%% accuracy · %d ms each" % [int(metrics.get("kills", 0)), roundi(float(metrics.get("accuracy", 0.0)) * 100.0), roundi(float(metrics.get("average_ms", 0.0)))]
		SPRAY:
			return "%d%% of the bullets from the fifth on · %d%% of all" % [roundi(float(metrics.get("late_accuracy", 0.0)) * 100.0), roundi(float(metrics.get("accuracy", 0.0)) * 100.0)]
		PEEK:
			return "%d of %d hit · %d ms after they set off" % [int(metrics.get("kills", 0)), int(metrics.get("reps", 0)), roundi(float(metrics.get("average_ms", 0.0)))]
		STRAFE:
			return "%d cleared · %d%% accuracy · %d%% of the shots standing" % [int(metrics.get("kills", 0)), roundi(float(metrics.get("accuracy", 0.0)) * 100.0), roundi(float(metrics.get("still", 0.0)) * 100.0)]
		NERVE:
			return "%d cleared · %d%% accuracy" % [int(metrics.get("kills", 0)), roundi(float(metrics.get("accuracy", 0.0)) * 100.0)]
		SCRIM:
			return "%s %d–%d vs %s · %d–%d K–D" % ["Won" if bool(metrics.get("won", false)) else "Lost", int(metrics.get("score_for", 0)),
				int(metrics.get("score_against", 0)), str(metrics.get("opponent", "?")), int(metrics.get("kills", 0)), int(metrics.get("deaths", 0))]
	return ""
