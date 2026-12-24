class_name AimSession
extends TrainingSession
## The rules of the aim trainer's drills, without nodes: which targets are up, where they are and how they move. The runtime
## ([code]AimDirector[/code]) shows [member targets] as they are and says what was shot. Everything is played with the game's own
## weapons, recoil and sensitivity, so what is learnt here is what a match asks for.


## One target. [code]hits_left[/code] shots clear it; it is gone when [code]life[/code] seconds are over (negative = never).
class Target extends RefCounted:
	var id: int = 0
	var at: Vector3 = Vector3.ZERO
	var velocity: Vector3 = Vector3.ZERO
	var radius: float = 0.3
	var hits_left: int = 1
	var life: float = -1.0
	var age: float = 0.0


## The wall of targets: how far to each side, how high, and how far away (the shooter stands at z = 10).
const HALF_WIDTH: float = 5.0
const LOW: float = 0.9
const HIGH: float = 3.7
const WALL: float = -4.0
const GRID_SIZE: Vector2i = Vector2i(5, 3)
const GRID_UP: int = 3
const SWITCH_UP: int = 4
const SWITCH_HITS: int = 5
## Small corrections: the next target is this near to the last.
const MICRO_REACH: float = 1.4
const MICRO_RADIUS: float = 0.15
## Spray: a pause this long ends a burst, and from this bullet on recoil has to be controlled.
const BURST_PAUSE: float = 0.3
const LATE_BULLET: int = 5
## Stop and shoot: how far to run before the next target, and the speed at which a shot counts as standing.
const STRAFE_RUN: float = 1.3
const STILL_SPEED: float = 1.5
## Peekers cross the gap between two pillars.
const PILLARS: Array[float] = [-6.0, -2.0, 2.0, 6.0]
const PEEK_SPEED: float = 3.6
const PEEK_WAIT: Vector2 = Vector2(0.4, 1.5)
## Pressure: lives, and how each target is smaller and shorter than the one before.
const LIVES: int = 3
const NERVE_LIFE: Vector2 = Vector2(1.8, 0.42)
const NERVE_RADIUS: Vector2 = Vector2(0.32, 0.13)
const NERVE_PACE: float = 0.97

var targets: Array[Target] = []
## How fast the shooter moves (m/s), told by the runtime.
var speed: float = 0.0
var lives: int = LIVES
var cleared: int = 0
var escaped: int = 0
var still_shots: int = 0
var late_shots: int = 0
var late_hits: int = 0
var clear_times: Array[float] = []

var _ids: int = 0
var _burst: int = 0
var _since_shot: float = 1.0
var _run_left: float = 0.0
var _side: int = 1
var _next_in: float = -1.0


func record_shot() -> void:
	if phase != Phase.RUNNING:
		return
	shots += 1
	if speed < STILL_SPEED:
		still_shots += 1
	_burst = 1 if _since_shot > BURST_PAUSE else _burst + 1
	_since_shot = 0.0
	if _burst >= LATE_BULLET:
		late_shots += 1


## A shot hit target [param id].
func record_target_hit(id: int) -> void:
	if phase != Phase.RUNNING:
		return
	for target: Target in targets:
		if target.id != id:
			continue
		hits += 1
		if _burst >= LATE_BULLET:
			late_hits += 1
		if drill_id == TrainingDrills.SPRAY:
			return  # It stays up: only the spray counts.
		target.hits_left -= 1
		if target.hits_left <= 0:
			cleared += 1
			kills += 1
			clear_times.append(target.age * 1000.0)
			targets.erase(target)
			_refill(target)
		return


func metrics() -> Dictionary:
	var total := 0.0
	for ms: float in clear_times:
		total += ms
	return {"duration": minf(elapsed, duration()) if duration() > 0.0 else elapsed, "shots": shots, "hits": hits, "kills": kills,
		"accuracy": float(hits) / shots if shots > 0 else 0.0, "average_ms": total / maxf(clear_times.size(), 1.0), "escaped": escaped, "reps": rep,
		"still": float(still_shots) / shots if shots > 0 else 0.0, "late_shots": late_shots, "late_accuracy": float(late_hits) / late_shots if late_shots > 0 else 0.0}


func _begin() -> void:
	match drill_id:
		TrainingDrills.GRID:
			for index: int in GRID_UP:
				_add(_free_cell(), 0.32)
		TrainingDrills.SWITCH:
			for index: int in SWITCH_UP:
				_add_drifter()
		TrainingDrills.MICRO:
			_add(Vector3(0.0, 1.8, WALL), MICRO_RADIUS)
		TrainingDrills.SPRAY:
			_add(Vector3(0.0, 1.6, 0.0), 0.3)
		TrainingDrills.STRAFE:
			_add_side()
		_:
			_next_in = 0.5


func _run(delta: float) -> void:
	_since_shot += delta
	for target: Target in targets.duplicate() as Array[Target]:
		if phase != Phase.RUNNING:
			return
		target.age += delta
		target.at += target.velocity * delta
		if drill_id == TrainingDrills.SWITCH:
			# They turn round at the edges.
			if absf(target.at.x) > HALF_WIDTH and signf(target.at.x) == signf(target.velocity.x):
				target.velocity.x = -target.velocity.x
			if (target.at.y < LOW and target.velocity.y < 0.0) or (target.at.y > HIGH and target.velocity.y > 0.0):
				target.velocity.y = -target.velocity.y
		if target.life >= 0.0 and target.age >= target.life:
			targets.erase(target)
			escaped += 1
			lives -= 1
			_refill(target)
	if phase != Phase.RUNNING:
		return
	if _run_left > 0.0:
		_run_left -= speed * delta
		if _run_left <= 0.0:
			_add_side()
	if _next_in >= 0.0:
		_next_in -= delta
		if _next_in < 0.0:
			_appear()
	if duration() > 0.0 and elapsed >= duration():
		targets.clear()
		_finish(true)


## What follows when [param gone] was cleared or got away.
func _refill(gone: Target) -> void:
	match drill_id:
		TrainingDrills.GRID:
			_add(_free_cell(gone.at), 0.32)
		TrainingDrills.SWITCH:
			_add_drifter()
		TrainingDrills.MICRO:
			var at := gone.at
			while at.distance_to(gone.at) < 0.35:
				at = Vector3(clampf(gone.at.x + _rng.randf_range(-MICRO_REACH, MICRO_REACH), -HALF_WIDTH, HALF_WIDTH), clampf(gone.at.y + _rng.randf_range(-MICRO_REACH, MICRO_REACH) * 0.5, LOW, HIGH), WALL)
			_add(at, MICRO_RADIUS)
		TrainingDrills.STRAFE:
			_run_left = STRAFE_RUN
		TrainingDrills.PEEK:
			_next_in = _rng.randf_range(PEEK_WAIT.x, PEEK_WAIT.y)
		TrainingDrills.NERVE:
			_next_in = 0.12
	if (drill_id == TrainingDrills.NERVE and lives <= 0) or (drill_id == TrainingDrills.PEEK and rep >= int(_definition["reps"])):
		targets.clear()
		_next_in = -1.0
		_finish(true)


func _appear() -> void:
	rep += 1
	if drill_id == TrainingDrills.PEEK:
		var gap := _rng.randi_range(0, PILLARS.size() - 2)
		var right := _rng.randf() < 0.5
		var from := PILLARS[gap] if right else PILLARS[gap + 1]
		var target := _add(Vector3(from, _rng.randf_range(1.35, 1.65), WALL), 0.2)
		target.velocity = Vector3(PEEK_SPEED if right else -PEEK_SPEED, 0.0, 0.0)
		target.life = absf(PILLARS[gap + 1] - PILLARS[gap]) / PEEK_SPEED
		return
	var pace := pow(NERVE_PACE, rep - 1)
	var target := _add(Vector3(_rng.randf_range(-HALF_WIDTH, HALF_WIDTH), _rng.randf_range(LOW, HIGH), WALL), maxf(NERVE_RADIUS.x * pace, NERVE_RADIUS.y))
	target.life = maxf(NERVE_LIFE.x * pace, NERVE_LIFE.y)


func _add(at: Vector3, radius: float) -> Target:
	var target := Target.new()
	_ids += 1
	target.id = _ids
	target.at = at
	target.radius = radius
	targets.append(target)
	return target


func _add_drifter() -> void:
	var target := _add(Vector3(_rng.randf_range(-HALF_WIDTH, HALF_WIDTH), _rng.randf_range(LOW, HIGH), WALL), 0.3)
	target.hits_left = SWITCH_HITS
	target.velocity = Vector3(_rng.randf_range(0.8, 1.8) * (1.0 if _rng.randf() < 0.5 else -1.0), _rng.randf_range(-0.5, 0.5), 0.0)


func _add_side() -> void:
	_run_left = 0.0
	_side = -_side
	_add(Vector3(_side * _rng.randf_range(1.0, 4.0), _rng.randf_range(1.3, 1.8), WALL), 0.2)


## A place of the grid nothing stands on, and not [param but].
func _free_cell(but: Vector3 = Vector3.INF) -> Vector3:
	var free: Array[Vector3] = []
	for x: int in GRID_SIZE.x:
		for y: int in GRID_SIZE.y:
			var at := Vector3(lerpf(-2.8, 2.8, float(x) / (GRID_SIZE.x - 1)), lerpf(LOW, HIGH - 0.4, float(y) / (GRID_SIZE.y - 1)), WALL)
			if not at.is_equal_approx(but) and not targets.any(func(other: Target) -> bool: return other.at.is_equal_approx(at)):
				free.append(at)
	return free[_rng.randi() % free.size()]
