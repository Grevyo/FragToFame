class_name UtilityLineup
extends RefCounted
## A grenade throw solved against the real map: the view angles and throw speed that make a
## grenade thrown from an eye position go off where it is wanted. Solving runs the same
## deterministic flight ([GrenadeFlight]) and detonation rule ([method ThrownGrenade.goes_off]) as
## a live grenade, from the same origin [WeaponController] throws from, so a solved line-up lands
## where it says, and one the geometry blocks is never found (no throwing through walls).

## Pitches tried on the coarse pass (degrees, up is positive), and the yaw offsets around the
## straight line to the target (bank throws round a corner).
const COARSE_PITCH: Vector3 = Vector3(-15.0, 70.0, 5.0)
const YAW_OFFSETS: Array[float] = [0.0, -6.0, 6.0]
const SPEEDS: Array[float] = [EquipmentCatalog.THROW_SPEED_FULL, EquipmentCatalog.THROW_SPEED_MEDIUM,
	EquipmentCatalog.THROW_SPEED_LOB]
## The fine pass searches this far (degrees) around the best coarse throw in these steps.
const FINE_SPAN: float = 4.0
const FINE_STEP: float = 1.0

var utility_id: StringName = &""
## View angles (degrees, as [method BotController.view_angles]) and throw speed (m/s).
var yaw: float = 0.0
var pitch: float = 0.0
var speed: float = 0.0
## Where the grenade goes off, how far that is from the target (metres) and after how long.
var burst: Vector3 = Vector3.ZERO
var error: float = INF
var seconds: float = 0.0


## The view direction for yaw/pitch in degrees (forward is −Z, as [method AimModel.angles_to]).
static func aim_direction(yaw_degrees: float, pitch_degrees: float) -> Vector3:
	var yaw_rad := deg_to_rad(yaw_degrees)
	var pitch_rad := deg_to_rad(pitch_degrees)
	return Vector3(-sin(yaw_rad) * cos(pitch_rad), sin(pitch_rad), -cos(yaw_rad) * cos(pitch_rad))


## Where and when a grenade of [param id] thrown from [param eye] along the angles at
## [param throw_speed] goes off: {position, time}. With [param skip] the flight takes that many
## steps at a time through clear air (much quicker, a few centimetres out).
static func simulate(space: PhysicsDirectSpaceState3D, id: StringName, eye: Vector3, yaw_degrees: float,
		pitch_degrees: float, throw_speed: float, exclude: Array[RID] = [], skip: int = 0) -> Dictionary:
	var aim := aim_direction(yaw_degrees, pitch_degrees)
	var origin := eye + aim * 0.25 + Vector3(0, -0.05, 0)
	var flight := GrenadeFlight.new(origin, GrenadeFlight.throw_velocity(aim, throw_speed, Vector3.ZERO), exclude)
	var params := EquipmentCatalog.params(id)
	var limit := maxf(float(params.get("max_fuse", 0.0)), float(params.get("fuse", 2.0))) + 0.1
	var fuse := float(params.get("fuse", 2.0))
	while not ThrownGrenade.goes_off(params, flight) and flight.time < limit:
		if skip > 0 and flight.resting:
			flight.time = maxf(flight.time + GrenadeFlight.STEP, fuse)
			continue
		var room := (fuse if flight.time < fuse else limit) - flight.time
		if skip > 0 and room > GrenadeFlight.STEP * skip and flight.skip(space, skip):
			continue
		for i: int in maxi(skip, 1):
			flight.step(space)
			if ThrownGrenade.goes_off(params, flight):
				break
	return {"position": flight.position, "time": flight.time}


## How far a burst at [param at] is from [param target] for this kind of utility: smokes and
## fire must land on the right floor (height counts double); a flash only needs to be over the
## spot and not more than a metre below it (popping higher clears the wall it is thrown over).
static func miss_distance(id: StringName, at: Vector3, target: Vector3) -> float:
	var flat := Vector2(at.x - target.x, at.z - target.z).length()
	if EquipmentCatalog.utility_kind(id) == EquipmentCatalog.KIND_FLASH:
		return flat + maxf(target.y - at.y - 1.0, 0.0)
	return flat + absf(at.y - target.y) * 2.0


## The best throw of [param id] from [param eye] to go off within [param tolerance] metres of
## [param target], or null when the map allows none. Works it out in one go; bots in a match use
## a [Search] a few flights at a time, because a whole one takes longer than a frame.
static func solve(space: PhysicsDirectSpaceState3D, id: StringName, eye: Vector3, target: Vector3,
		tolerance: float, exclude: Array[RID] = []) -> UtilityLineup:
	var search := Search.new(id, eye, target, tolerance, exclude)
	while not search.advance(space, 64):
		pass
	return search.result


## A line-up being worked out: a coarse search over speeds, pitches and small yaw offsets, then a
## finer one around the best, then the best throw flown once more exactly as a live grenade.
class Search extends RefCounted:
	## Fixed steps tried at once while the grenade is in clear air.
	const SKIP: int = 8

	var utility_id: StringName
	## The line-up found, once [method advance] returns true (null: the map allows none).
	var result: UtilityLineup = null

	var _eye: Vector3
	var _target: Vector3
	var _tolerance: float
	var _exclude: Array[RID]
	var _best := UtilityLineup.new()
	var _straight: float
	## Throws still to try in this pass: (yaw, pitch, speed).
	var _queue: Array[Vector3] = []
	var _pass: int = 0
	var _refined: bool = false


	func _init(id: StringName, eye: Vector3, target: Vector3, tolerance: float, exclude: Array[RID] = []) -> void:
		utility_id = id
		_eye = eye
		_target = target
		_tolerance = tolerance
		_exclude = exclude
		_best.utility_id = id
		_straight = AimModel.angles_to(eye, target).x


	## Tries up to [param flights] throws. Returns true when the search is over.
	func advance(space: PhysicsDirectSpaceState3D, flights: int) -> bool:
		for i: int in flights:
			if _queue.is_empty() and not _next_pass():
				_finish(space)
				return true
			_try(space, _queue.pop_back() as Vector3)
		return false


	## Straight throws first; a bank or another speed is only searched while nothing is close yet
	## (each throw tried is a whole flight, so a good early answer saves most of the work).
	func _next_pass() -> bool:
		if _refined:
			return false
		if _best.error > _tolerance * 0.5 and _pass < YAW_OFFSETS.size() * SPEEDS.size():
			@warning_ignore("integer_division")
			var offset := YAW_OFFSETS[_pass / SPEEDS.size()]
			var pitch_degrees := COARSE_PITCH.x
			while pitch_degrees <= COARSE_PITCH.y:
				_queue.push_front(Vector3(_straight + offset, pitch_degrees, SPEEDS[_pass % SPEEDS.size()]))
				pitch_degrees += COARSE_PITCH.z
			_pass += 1
			return true
		_refined = true
		if _best.error == INF:
			return false
		var yaw_step := -FINE_SPAN
		while yaw_step <= FINE_SPAN:
			var pitch_step := -FINE_SPAN
			while pitch_step <= FINE_SPAN:
				_queue.push_front(Vector3(_best.yaw + yaw_step, _best.pitch + pitch_step, _best.speed))
				pitch_step += FINE_STEP
			yaw_step += FINE_STEP * 2.0
		return true


	func _try(space: PhysicsDirectSpaceState3D, throw: Vector3) -> void:
		var clamped := clampf(throw.y, -80.0, 80.0)
		var landing := UtilityLineup.simulate(space, utility_id, _eye, throw.x, clamped, throw.z, _exclude, SKIP)
		var miss := UtilityLineup.miss_distance(utility_id, landing["position"] as Vector3, _target)
		if miss < _best.error:
			_best.error = miss
			_best.yaw = wrapf(throw.x, -180.0, 180.0)
			_best.pitch = clamped
			_best.speed = throw.z


	func _finish(space: PhysicsDirectSpaceState3D) -> void:
		if _best.error == INF:
			return
		var landing := UtilityLineup.simulate(space, utility_id, _eye, _best.yaw, _best.pitch, _best.speed, _exclude)
		_best.burst = landing["position"] as Vector3
		_best.seconds = float(landing["time"])
		_best.error = UtilityLineup.miss_distance(utility_id, _best.burst, _target)
		if _best.error <= _tolerance:
			result = _best
