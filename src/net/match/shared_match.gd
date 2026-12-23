class_name SharedMatch
extends Node
## IN-MATCH netcode for one competitive match several people play together (Milestone 15).
##
## The host's game runs the whole match: rules, economy, bots, health and the bomb. A friend's
## game moves and aims its own player, sees hits where its player sees them, and shows everything
## else as the host tells it. This class only carries messages, checks who sent them and drops
## what is malformed; [MatchFriends] connects them to the match on both sides.
##
## Like [MatchSession] it installs its own SceneMultiplayer on its own branch, so its RPCs never
## mix with anything else, and it never touches career sync: the address and the code to enter
## come from whoever set the match up.
##
## Order matters for what happens in a round, so everything except positions is reliable and
## arrives in the order it was sent. Positions carry the round they belong to.

## Host: a friend's game has loaded the match and is ready to play.
signal friend_ready(player_id: String)
signal friend_left(player_id: String)
signal friend_state(player_id: String, round_number: int, state: Array)
signal friend_hit(player_id: String, victim_id: String, info: DamageInfo)
signal friend_wants(player_id: String, item_id: StringName)
signal friend_called(player_id: String, index: int)
## Both: a shot, swing or throw by someone playing on another computer.
signal shot(player_id: String, weapon_id: StringName, origin: Vector3, end: Vector3)
signal swung(player_id: String, heavy: bool)
signal thrown(player_id: String, utility_id: StringName, origin: Vector3, velocity: Vector3)
## Friend: the host let this game in; [param data] is what the host passed to [method host].
signal welcomed(data: Dictionary)
signal looks_known(looks: Dictionary)
signal snapshot(round_number: int, states: Dictionary)
signal mirrored(data: Dictionary)
## Friend: something happened in the match; [param mirror] is the match right after it.
signal happened(what: StringName, args: Array, mirror: Dictionary)
signal hurt(victim_id: String, info: DamageInfo, health: int, armour: int, helmet: bool)
signal flashed(seconds: float)
signal bought(item_id: StringName, problem: String)
signal ended(reason: String)

enum Role { NONE, HOST, FRIEND }

const PROTOCOL_VERSION: int = 1
const MAX_FRIENDS: int = 9
const MAX_WELCOME_BYTES: int = 32 * 1024 * 1024
const MAX_LOOK_BYTES: int = 8192
## A game that connects but never says who it is is dropped after this long.
const HELLO_SECONDS: float = 10.0
## A game that loads the map is silent for a while; only a longer silence counts as gone.
const PATIENCE_MSEC: int = 45000
## Players per position packet, so that each fits into one datagram.
const STATES_PER_PACKET: int = 5
## Bits of the last entry of a player's state.
const GROUNDED: int = 1
const INTERACTING: int = 2
## [position, yaw, crouch, pitch, weapon ID, shown model ID, action, progress, flags]
const STATE_TYPES: Array[int] = [TYPE_VECTOR3, TYPE_FLOAT, TYPE_FLOAT, TYPE_FLOAT, TYPE_STRING, TYPE_STRING,
	TYPE_INT, TYPE_FLOAT, TYPE_INT]

var role: Role = Role.NONE
## Host: the players who may join, and the word their games must know.
var expected: Array[String] = []
var code: String = ""
## Character looks by player ID ([method CharacterAppearance.to_dict]), untrusted.
var looks: Dictionary[String, Dictionary] = {}
var player_id: String = ""

var _multiplayer: SceneMultiplayer
var _welcome: PackedByteArray
## Host: peer -> player ID once it said hello, and seconds left to say it before that.
var _players: Dictionary[int, String] = {}
var _strangers: Dictionary[int, float] = {}
var _ready_players: Array[String] = []
var _look: Dictionary = {}
var _refusal: String = ""


func _enter_tree() -> void:
	_multiplayer = SceneMultiplayer.new()
	_multiplayer.server_relay = false
	get_tree().set_multiplayer(_multiplayer, get_path())
	_multiplayer.peer_connected.connect(_on_peer_connected)
	_multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	_multiplayer.connection_failed.connect(func() -> void: leave("could not reach the match"))
	_multiplayer.server_disconnected.connect(func() -> void:
		leave(_refusal if not _refusal.is_empty() else "the host left the match"))


func _exit_tree() -> void:
	leave("closed")
	get_tree().set_multiplayer(null, get_path())


## Opens the match for [param friends] (player IDs) who know [param word]. [param welcome] is
## given to each of them: everything their game needs to show the match.
func host(port: int, friends: Array[String], word: String, welcome: Dictionary, bind_address: String = "*") -> Error:
	leave("restarting")
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip(bind_address)
	var error := peer.create_server(port, MAX_FRIENDS)
	if error != OK:
		return error
	_multiplayer.multiplayer_peer = peer
	expected = friends.duplicate()
	code = word
	_welcome = var_to_bytes(welcome)
	role = Role.HOST
	return OK


## Friend: joins the match at [param address] as [param own_player_id].
func join(address: String, port: int, word: String, own_player_id: String, look: Dictionary = {}) -> Error:
	leave("restarting")
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, port)
	if error != OK:
		return error
	_multiplayer.multiplayer_peer = peer
	_refusal = ""
	code = word
	player_id = own_player_id
	_look = look
	role = Role.FRIEND
	return OK


func leave(reason: String = "left") -> void:
	if role == Role.NONE:
		return
	role = Role.NONE
	if _multiplayer.multiplayer_peer != null:
		_multiplayer.multiplayer_peer.close()
	_multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_players.clear()
	_strangers.clear()
	_ready_players.clear()
	looks.clear()
	ended.emit(reason)


## Host: the friends whose games are ready to play.
func ready_players() -> Array[String]:
	return _ready_players.duplicate()


func _process(delta: float) -> void:
	if role != Role.HOST:
		return
	for peer: int in _strangers.keys():
		_strangers[peer] -= delta
		if _strangers[peer] <= 0.0:
			_strangers.erase(peer)
			_multiplayer.disconnect_peer(peer)


func _on_peer_connected(peer: int) -> void:
	var line := (_multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(peer)
	if line != null:
		line.set_timeout(0, PATIENCE_MSEC, PATIENCE_MSEC * 2)
	if role == Role.HOST:
		_strangers[peer] = HELLO_SECONDS
	elif role == Role.FRIEND and peer == 1:
		_rpc_hello.rpc_id(1, PROTOCOL_VERSION, code, player_id, _look)


func _on_peer_disconnected(peer: int) -> void:
	_strangers.erase(peer)
	if role != Role.HOST or not _players.has(peer):
		return
	var id := _players[peer]
	_players.erase(peer)
	_ready_players.erase(id)
	friend_left.emit(id)


## Whose game the current message came from ("" when it has not been let in).
func _sender() -> String:
	return _players.get(_multiplayer.get_remote_sender_id(), "") if role == Role.HOST else ""


func _peer_of(id: String) -> int:
	return _players.find_key(id) if _players.values().has(id) else 0


# --- Sending -----------------------------------------------------------------------------------

## Friend: this game has loaded the match.
func say_ready() -> void:
	_rpc_ready.rpc_id(1)


func send_state(round_number: int, state: Array) -> void:
	_rpc_state.rpc_id(1, round_number, state)


func send_hit(victim_id: String, info: DamageInfo) -> void:
	_rpc_hit.rpc_id(1, victim_id, info.to_array())


func send_want(item_id: StringName) -> void:
	_rpc_want.rpc_id(1, String(item_id))


func send_call(index: int) -> void:
	_rpc_call.rpc_id(1, index)


## Host: tells every ready friend's game, except the one it is about when [param but] names it.
func send_shot(id: String, weapon_id: StringName, origin: Vector3, end: Vector3, but: String = "") -> void:
	_to_all(_rpc_shot, [id, String(weapon_id), origin, end], but)


func send_swing(id: String, heavy: bool, but: String = "") -> void:
	_to_all(_rpc_swing, [id, heavy], but)


func send_throw(id: String, utility_id: StringName, origin: Vector3, velocity: Vector3, but: String = "") -> void:
	_to_all(_rpc_throw, [id, String(utility_id), origin, velocity], but)


func send_looks() -> void:
	_to_all(_rpc_looks, [looks])


func send_snapshot(round_number: int, states: Dictionary) -> void:
	var part: Dictionary = {}
	for id: String in states:
		part[id] = states[id]
		if part.size() == STATES_PER_PACKET:
			_to_all(_rpc_snapshot, [round_number, part])
			part = {}
	if not part.is_empty():
		_to_all(_rpc_snapshot, [round_number, part])


func send_mirror(data: Dictionary) -> void:
	_to_all(_rpc_mirror, [data])


func send_happened(what: StringName, args: Array, mirror: Dictionary) -> void:
	_to_all(_rpc_happened, [String(what), args, mirror])


func send_hurt(victim_id: String, info: DamageInfo, health: int, armour: int, helmet: bool) -> void:
	_to_all(_rpc_hurt, [victim_id, info.to_array(), health, armour, helmet])


func send_flash(id: String, seconds: float) -> void:
	if _ready_players.has(id):
		_rpc_flash.rpc_id(_peer_of(id), seconds)


func send_bought(id: String, item_id: StringName, problem: String) -> void:
	if _ready_players.has(id):
		_rpc_bought.rpc_id(_peer_of(id), String(item_id), problem)


## A friend's game sends to the host; the host to every game that is ready.
func _to_all(message: Callable, args: Array, but: String = "") -> void:
	if role == Role.FRIEND:
		message.rpc_id.callv([1] + args)
		return
	for peer: int in _players:
		if _players[peer] != but and _ready_players.has(_players[peer]):
			message.rpc_id.callv([peer] + args)


# --- Letting friends in ------------------------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func _rpc_hello(version: int, word: String, id: String, look: Dictionary) -> void:
	var peer := _multiplayer.get_remote_sender_id()
	if role != Role.HOST or not _strangers.has(peer):
		return
	var problem := ""
	if version != PROTOCOL_VERSION:
		problem = "the two games are different versions"
	elif word != code or not expected.has(id):
		problem = "this match is not yours to join"
	elif _players.values().has(id):
		problem = "that player is already in the match"
	if not problem.is_empty():
		_rpc_refused.rpc_id(peer, problem)
		_strangers[peer] = minf(_strangers[peer], 0.5)
		return
	_strangers.erase(peer)
	_players[peer] = id
	if JSON.stringify(look).length() <= MAX_LOOK_BYTES:
		looks[id] = look
	_rpc_welcome.rpc_id(peer, _welcome.size(), _welcome.compress(FileAccess.COMPRESSION_ZSTD))


@rpc("authority", "call_remote", "reliable")
func _rpc_refused(problem: String) -> void:
	_refusal = problem.left(200)


@rpc("authority", "call_remote", "reliable")
func _rpc_welcome(size: int, packed: PackedByteArray) -> void:
	if role != Role.FRIEND or size <= 0 or size > MAX_WELCOME_BYTES:
		return
	var data: Variant = bytes_to_var(packed.decompress(size, FileAccess.COMPRESSION_ZSTD))
	if data is Dictionary:
		welcomed.emit(data as Dictionary)
	else:
		leave("the host's match could not be read")


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ready() -> void:
	var id := _sender()
	if not id.is_empty() and not _ready_players.has(id):
		_ready_players.append(id)
		friend_ready.emit(id)


# --- Friend to host ----------------------------------------------------------------------------

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _rpc_state(round_number: int, state: Array) -> void:
	var id := _sender()
	if not id.is_empty() and is_state(state):
		friend_state.emit(id, round_number, state)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_hit(victim_id: String, info: Array) -> void:
	var id := _sender()
	var damage := DamageInfo.from_array(info)
	if not id.is_empty() and damage != null:
		friend_hit.emit(id, victim_id, damage)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_want(item_id: String) -> void:
	var id := _sender()
	if not id.is_empty():
		friend_wants.emit(id, StringName(item_id.left(64)))


@rpc("any_peer", "call_remote", "reliable")
func _rpc_call(index: int) -> void:
	var id := _sender()
	if not id.is_empty():
		friend_called.emit(id, index)


# --- Both ways ---------------------------------------------------------------------------------

## Whose shot, swing or throw a message is about: a friend only ever speaks for themself.
func _doer(claimed: String) -> String:
	return _sender() if role == Role.HOST else (claimed if role == Role.FRIEND else "")


@rpc("any_peer", "call_remote", "reliable")
func _rpc_shot(id: String, weapon_id: String, origin: Vector3, end: Vector3) -> void:
	var who := _doer(id)
	if not who.is_empty() and origin.is_finite() and end.is_finite():
		shot.emit(who, StringName(weapon_id.left(64)), origin, end)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_swing(id: String, heavy: bool) -> void:
	var who := _doer(id)
	if not who.is_empty():
		swung.emit(who, heavy)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_throw(id: String, utility_id: String, origin: Vector3, velocity: Vector3) -> void:
	var who := _doer(id)
	var utility := StringName(utility_id.left(64))
	if not who.is_empty() and EquipmentCatalog.UTILITY.has(utility) and origin.is_finite() and velocity.is_finite():
		thrown.emit(who, utility, origin, velocity)


# --- Host to friends ---------------------------------------------------------------------------

@rpc("authority", "call_remote", "reliable")
func _rpc_looks(all: Dictionary) -> void:
	looks.clear()
	for id: Variant in all:
		if all[id] is Dictionary and JSON.stringify(all[id]).length() <= MAX_LOOK_BYTES:
			looks[str(id)] = all[id]
	looks_known.emit(looks)


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _rpc_snapshot(round_number: int, states: Dictionary) -> void:
	snapshot.emit(round_number, states)


@rpc("authority", "call_remote", "reliable")
func _rpc_mirror(data: Dictionary) -> void:
	mirrored.emit(data)


@rpc("authority", "call_remote", "reliable")
func _rpc_happened(what: String, args: Array, mirror: Dictionary) -> void:
	happened.emit(StringName(what), args, mirror)


@rpc("authority", "call_remote", "reliable")
func _rpc_hurt(victim_id: String, info: Array, health: int, armour: int, helmet: bool) -> void:
	var damage := DamageInfo.from_array(info)
	if damage != null:
		hurt.emit(victim_id, damage, health, armour, helmet)


@rpc("authority", "call_remote", "reliable")
func _rpc_flash(seconds: float) -> void:
	flashed.emit(seconds)


@rpc("authority", "call_remote", "reliable")
func _rpc_bought(item_id: String, problem: String) -> void:
	bought.emit(StringName(item_id), problem)


# --- States ------------------------------------------------------------------------------------

## The state of [param body] as sent. [param model] is the weapon model it is seen holding.
static func state_of(body: CombatantMovementBody, model: StringName, action: int, progress: float, grounded: bool,
		interacting: bool) -> Array:
	var held := body.weapons.current()
	return [body.global_position, body.global_rotation.y, body.crouch_amount, body.head.rotation.x,
		String(held.definition.id) if held != null else "", String(model), action, progress,
		(GROUNDED if grounded else 0) | (INTERACTING if interacting else 0)]


## Whether a received state has the right shape and sane numbers.
static func is_state(state: Array) -> bool:
	if state.size() != STATE_TYPES.size():
		return false
	for i: int in STATE_TYPES.size():
		if typeof(state[i]) != STATE_TYPES[i] or (state[i] is float and not is_finite(state[i] as float)):
			return false
	return (state[0] as Vector3).is_finite()
