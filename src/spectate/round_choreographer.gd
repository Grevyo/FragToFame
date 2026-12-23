class_name RoundChoreographer
extends RefCounted
## Turns a [RoundReplay] into movement on the real map: the simulation knows who is in which place each
## second, this works out where exactly they stand, the way they walk, when they come round the corner for a
## fight and where they look. It changes nothing about what happened. It has no nodes: the map answers
## through [member walk], [member sees] and [member ground], so it can be tested with a made-up map.

## Samples of movement a second.
const RATE: int = 10
## Fastest anyone moves (m/s); whoever is behind the simulation catches up at this pace.
const TOP_SPEED: float = 6.8
const EYES := Vector3(0, 1.55, 0)
## How far someone may leave their way to see the opponent they are fighting (m).
const PEEK: float = 24.0
## Fights start from about this far apart when the way there allows it (m).
const CLOSE: float = 8.0
const FAR: float = 20.0
## Seconds around a fight in which both look at each other.
const AIM_BEFORE: float = 0.55
const AIM_AFTER: float = 0.45
## How fast heads turn (radians a second).
const TURN: float = 9.0
const GOLDEN: float = 2.39996


## What the viewer plays. All times are seconds into the round as shown.
class Motion extends RefCounted:
	var seconds: float = 0.0
	## Per player: a position and a facing every 1 / RATE seconds, and when they died (INF: they lived).
	var points: Array[PackedVector3Array] = []
	var yaws: Array[PackedFloat32Array] = []
	var died: Array[float] = []
	## The replay's events in order with "at", the second they are seen.
	var events: Array[Dictionary] = []
	## Where the bomb was planted, and when (INF: never).
	var planted_at: float = INF

	## Where a player is at [param time].
	func position_of(player: int, time: float) -> Vector3:
		var line := points[player]
		var exact := clampf(minf(time, died[player]) * RATE, 0.0, line.size() - 1.0)
		var index := int(exact)
		return line[index].lerp(line[mini(index + 1, line.size() - 1)], exact - index)

	func yaw_of(player: int, time: float) -> float:
		var line := yaws[player]
		var exact := clampf(minf(time, died[player]) * RATE, 0.0, line.size() - 1.0)
		var index := int(exact)
		return lerp_angle(line[index], line[mini(index + 1, line.size() - 1)], exact - index)


## (from, to) -> the way there on foot, both ends included; [] when there is none.
var walk: Callable
## (eye, eye) -> whether nothing of the map stands between.
var sees: Callable
## (point) -> the same point on the floor.
var ground: Callable

var _replay: RoundReplay
var _want: Array[PackedVector3Array] = []
var _spots: Dictionary[Vector2i, Vector3] = {}
var _legs: Dictionary[Vector3i, PackedVector3Array] = {}


func _init(walk_way: Callable, line_of_sight: Callable, floor_at: Callable) -> void:
	walk = walk_way
	sees = line_of_sight
	ground = floor_at


func work_out(replay: RoundReplay) -> Motion:
	_replay = replay
	_want.clear()
	_spots.clear()
	_legs.clear()
	var motion := Motion.new()
	motion.seconds = float(replay.seconds())
	motion.events = _timed(replay.events)
	for event: Dictionary in motion.events:
		if str(event["kind"]) == "planted":
			motion.planted_at = float(event["at"])
	for player: int in replay.players.size():
		motion.died.append(INF)
		_want.append(_wishes(player))
	for event: Dictionary in motion.events:
		if str(event["kind"]) == "kill" and int(event["to"]) >= 0:
			motion.died[int(event["to"])] = float(event["at"])
	_meet()
	for player: int in replay.players.size():
		motion.points.append(_steps(player))
	for player: int in replay.players.size():
		motion.yaws.append(_looks(motion, player))
	return motion


## Spreads what the simulation decided in one second over that second, in its order.
static func _timed(events: Array[Dictionary]) -> Array[Dictionary]:
	var per_second: Dictionary[int, int] = {}
	for event: Dictionary in events:
		per_second[int(event["t"])] = per_second.get(int(event["t"]), 0) + 1
	var seen: Dictionary[int, int] = {}
	var timed: Array[Dictionary] = []
	for event: Dictionary in events:
		var second := int(event["t"])
		var index: int = seen.get(second, 0)
		seen[second] = index + 1
		timed.append(event.merged({"at": second - 1 + 0.1 + 0.85 * index / per_second[second]}))
	return timed


## Where a player wants to be at every second.
func _wishes(player: int) -> PackedVector3Array:
	var wishes := PackedVector3Array()
	for second: int in _replay.at[player].size():
		var place := _replay.at[player][second]
		var next := _replay.to[player][second]
		if next < 0:
			wishes.append(_spot(player, place))
		else:
			wishes.append(_along(_leg(player, place, next), _replay.share[player][second]))
	return wishes


## A player's own spot in a place, so five people in one place do not stand inside each other.
func _spot(player: int, place: int) -> Vector3:
	var key := Vector2i(player, place)
	if _spots.has(key):
		return _spots[key]
	var data := _replay.places[place]
	var centre: Vector3 = data["centre"]
	var reach := clampf(sqrt(float(data["floor"])) * 0.32, 1.3, 5.0)
	var spot := centre
	for attempt: int in 4:
		var angle := GOLDEN * (player + attempt * 10) + place
		var tried: Vector3 = ground.call(centre + Vector3(cos(angle), 0.0, sin(angle)) * reach * (0.55 + 0.45 * fmod(player * 0.37, 1.0)))
		# A spot behind a wall or on another floor is no spot of this place.
		if absf(tried.y - centre.y) < 1.2 and _length(walk.call(centre, tried)) < reach * 1.6:
			spot = tried
			break
	_spots[key] = spot
	return spot


func _leg(player: int, place: int, next: int) -> PackedVector3Array:
	var key := Vector3i(player, place, next)
	if not _legs.has(key):
		_legs[key] = _way(_spot(player, place), _spot(player, next))
	return _legs[key]


func _way(from: Vector3, to: Vector3) -> PackedVector3Array:
	var found: PackedVector3Array = walk.call(from, to)
	return found if found.size() >= 2 else PackedVector3Array([from, to])


## Whoever fights has to see the other: the one on the move (or else the shooter) comes round the corner in time,
## and stays there while the fight lasts.
func _meet() -> void:
	var done: Dictionary[Vector3i, bool] = {}
	# Who a fight has already placed in that second: a second opponent has to come to them.
	var placed: Dictionary[Vector2i, bool] = {}
	for event: Dictionary in _replay.events:
		if str(event["kind"]) != "burst" or int(event["by"]) < 0 or int(event["to"]) < 0:
			continue
		var by := int(event["by"])
		var on := int(event["to"])
		var second := int(event["t"])
		var pair := Vector3i(mini(by, on), maxi(by, on), second)
		if done.has(pair) or second < 1:
			continue
		done[pair] = true
		var now := second - 1
		if _want[by][now].distance_to(_want[on][now]) < CLOSE or not bool(sees.call(_want[by][now] + EYES, _want[on][now] + EYES)):
			var mover := by if _replay.to[on][now] < 0 else on
			var other := on if mover == by else by
			if placed.has(Vector2i(mover, now)) or not _peek(mover, other, now):
				if not placed.has(Vector2i(other, now)):
					_peek(other, mover, now)
		for player: int in [by, on]:
			placed[Vector2i(player, now)] = true
			if second < _want[player].size():
				_want[player][second] = _want[player][now]


## Brings [param mover] to where they first see [param other]. False when there is no such point near their way.
func _peek(mover: int, other: int, now: int) -> bool:
	var target := _want[other][now]
	# From where they were a moment ago: they stop as soon as they see the other.
	var way := _way(_want[mover][maxi(now - 3, 0)], target)
	var length := _length(way)
	var step := 0.0
	while step < minf(length, PEEK):
		var point := _along(way, step / length)
		if point.distance_to(target) <= FAR and bool(sees.call(point + EYES, target + EYES)):
			# They set off early enough to be there on time.
			var back := step
			for second: int in range(now, 0, -1):
				_want[mover][second] = _along(way, maxf(back, 0.0) / length)
				if back <= 0.0:
					break
				back -= TOP_SPEED * 0.9
			return true
		step += 1.0
	return false


## The walk through all wishes at a human pace.
func _steps(player: int) -> PackedVector3Array:
	var wishes := _want[player]
	var line := PackedVector3Array()
	if wishes.is_empty():
		return line
	var here := wishes[0]
	line.append(ground.call(here))
	for second: int in range(1, wishes.size()):
		if _replay.hp[player][second - 1] <= 0 or here.distance_to(wishes[second]) < 0.15:
			for index: int in RATE:
				line.append(line[-1])
			continue
		var way := _way(here, wishes[second])
		var length := _length(way)
		var share := minf(length, TOP_SPEED) / maxf(length, 0.01)
		for index: int in RATE:
			line.append(ground.call(_along(way, share * (index + 1) / RATE)))
		here = _along(way, share)
	return line


## Eyes on the opponent in a fight, on the way when walking, and toward where the enemy comes from when holding.
func _looks(motion: Motion, player: int) -> PackedFloat32Array:
	var line := motion.points[player]
	var fights: Array[Vector3] = []
	for event: Dictionary in motion.events:
		if str(event["kind"]) == "burst" and int(event["to"]) >= 0 and (int(event["by"]) == player or int(event["to"]) == player):
			fights.append(Vector3(float(event["at"]) - AIM_BEFORE, float(event["at"]) + AIM_AFTER,
				float(int(event["to"]) if int(event["by"]) == player else int(event["by"]))))
	var enemy_spawn := _enemy_spawn(int(_replay.players[player]["team"]))
	var yaws := PackedFloat32Array()
	var yaw := 0.0
	var watched := Vector3.INF
	var watch_yaw := 0.0
	for index: int in line.size():
		var time := float(index) / RATE
		var wanted := yaw
		var ahead := line[mini(index + 3, line.size() - 1)] - line[index]
		var fight := _fight_at(fights, time)
		if fight >= 0:
			wanted = _yaw_to(line[index], motion.position_of(fight, time), yaw)
		elif Vector2(ahead.x, ahead.z).length() > 0.25:
			wanted = _yaw_to(line[index], line[index] + ahead, yaw)
		else:
			if watched.distance_to(line[index]) > 1.0:
				watched = line[index]
				var way := _way(watched, enemy_spawn)
				watch_yaw = _yaw_to(watched, _along(way, minf(6.0 / maxf(_length(way), 0.01), 1.0)), yaw)
			wanted = watch_yaw
		yaw = wanted if index == 0 else rotate_toward(yaw, wanted, TURN / RATE * (1.8 if fight >= 0 else 1.0))
		yaws.append(yaw)
	return yaws


static func _fight_at(fights: Array[Vector3], time: float) -> int:
	for fight: Vector3 in fights:
		if time >= fight.x and time <= fight.y:
			return int(fight.z)
	return -1


## The middle of the other team's start.
func _enemy_spawn(team: int) -> Vector3:
	for player: int in _replay.players.size():
		if int(_replay.players[player]["team"]) != team:
			return _want[player][0]
	return Vector3.ZERO


static func _yaw_to(from: Vector3, to: Vector3, fallback: float) -> float:
	var way := to - from
	return atan2(-way.x, -way.z) if Vector2(way.x, way.z).length() > 0.05 else fallback


static func _length(way: PackedVector3Array) -> float:
	var length := 0.0
	for index: int in range(1, way.size()):
		length += way[index - 1].distance_to(way[index])
	return length


## The point a share (0..1) of the way along.
static func _along(way: PackedVector3Array, share: float) -> Vector3:
	var left := _length(way) * clampf(share, 0.0, 1.0)
	for index: int in range(1, way.size()):
		var part := way[index - 1].distance_to(way[index])
		if left <= part:
			return way[index - 1].lerp(way[index], left / maxf(part, 0.0001))
		left -= part
	return way[-1]
