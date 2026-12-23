class_name RoundReplay
extends RefCounted
## One simulated round as it can be watched: where everyone was each second, and what happened. Written by
## [RoundSim] while a match is led live ([LiveMatch]) and shown by the match viewer. Plain data: it knows
## nothing of the career world, of nodes or of the simulation. Players are referred to by their index in
## [member players], places by their index in [member places].

const HIDDEN: int = 1
const BUSY: int = 2
const BOMB: int = 4

var map_id: String = ""
## Counts from 1.
var number: int = 0
var attackers: int = 0
var winner: int = -1
## "eliminated", "defused", "detonated" or "time".
var how: String = ""
## The score before the round, by team.
var score: Array[int] = [0, 0]
## {id, name, team, weapon, hp} as the round starts.
var players: Array[Dictionary] = []
## {id, centre: Vector3, floor: float (square metres), spawn: bool}
var places: Array[Dictionary] = []
## What each side set out to do, by team, for the caption.
var plans: Array[String] = ["", ""]
## Per player, one entry a second starting with 0: the place they are in, the place they walk to (-1 = they
## stand), how much of that way is done (0..1), health and flags.
var at: Array[PackedInt32Array] = []
var to: Array[PackedInt32Array] = []
var share: Array[PackedFloat32Array] = []
var hp: Array[PackedInt32Array] = []
var flags: Array[PackedInt32Array] = []
## In order: {t: second, kind, by, to, ...}. Kinds: "burst" (weapon, rounds), "damage" (hp, weapon), "kill" (weapon,
## headshot), "throw" (item, place, good), "flashed" (seconds), "planted", "defused".
var events: Array[Dictionary] = []

var _player_index: Dictionary[String, int] = {}
var _place_index: Dictionary[String, int] = {}


func add_place(id: String, centre: Vector3, floor_area: float, spawn: bool) -> void:
	_place_index[id] = places.size()
	places.append({"id": id, "centre": centre, "floor": floor_area, "spawn": spawn})


func add_player(id: String, player_name: String, team: int, weapon: String) -> void:
	_player_index[id] = players.size()
	players.append({"id": id, "name": player_name, "team": team, "weapon": weapon})
	at.append(PackedInt32Array())
	to.append(PackedInt32Array())
	share.append(PackedFloat32Array())
	hp.append(PackedInt32Array())
	flags.append(PackedInt32Array())


func add_second(player: int, place: String, next: String, done: float, health: int, flag: int) -> void:
	at[player].append(place_of(place))
	to[player].append(place_of(next))
	share[player].append(clampf(done, 0.0, 1.0))
	hp[player].append(health)
	flags[player].append(flag)


func note(time: float, kind: String, by: String, on: String = "", more: Dictionary = {}) -> void:
	var event := {"t": roundi(time), "kind": kind, "by": player_of(by), "to": player_of(on)}
	event.merge(more)
	events.append(event)


func player_of(id: String) -> int:
	return _player_index.get(id, -1)


func place_of(id: String) -> int:
	return _place_index.get(id, -1)


## Seconds the round took.
func seconds() -> int:
	return maxi(at[0].size() - 1, 0) if not at.is_empty() else 0
