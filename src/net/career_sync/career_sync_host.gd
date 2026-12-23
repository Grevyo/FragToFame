class_name CareerSyncHost
extends Node
## Career host: owns the one real career. Friends get exact copies of it ([SavePages]), send their
## decisions here ([HumanActions]) and see everything that changes, whoever changed it.
##
## Uses a raw ENetMultiplayerPeer (no SceneMultiplayer / RPC), so it is independent of the scene tree and
## of any in-match networking running in the same process.

signal people_changed()
## A friend changed the world.
signal world_changed()

## How often the career is checked for changes to send (seconds).
const WATCH_SECONDS: float = 0.25
const DAYS_PASS: String = "The days are passing. Try again in a moment."

var session: CareerSession
var world_id: String = ""
var code: String = ""
var port: int = 0
var revision: int = 0
## The host is done for today too.
var host_ready: bool = false
## While the days pass nothing is decided, and the world is sent when they have passed.
var moving: bool = false
## Why the world could not be sent, "" when all is well.
var trouble: String = ""

## peer_id -> {let_in: bool, key: String, manager_id: String, ready: bool}
var _friends: Dictionary[int, Dictionary] = {}
## Matches being led by friends: {manager_id: LiveMatch}.
var _matches: Dictionary[String, LiveMatch] = {}
var _image := PackedByteArray()
var _sha: String = ""
var _seen_changes: int = -1
var _watch: float = 0.0
var _peer: ENetMultiplayerPeer


func is_running() -> bool:
	return _peer != null


## Opens [param career] to friends who know [param join_code]. [param bind_address] "*" for LAN/internet,
## "127.0.0.1" for local only.
func start(career: CareerSession, join_code: String, listen_port: int = CareerProtocol.DEFAULT_PORT, bind_address: String = "*") -> Error:
	stop()
	if career == null or not career.is_ok() or career.is_guest() or join_code.is_empty():
		return ERR_INVALID_PARAMETER
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip(bind_address)
	var err := peer.create_server(listen_port, CareerProtocol.MAX_CLIENTS)
	if err != OK:
		return err
	peer.peer_connected.connect(_on_peer_connected)
	peer.peer_disconnected.connect(_on_peer_disconnected)
	_peer = peer
	session = career
	world_id = career.repo.meta_value("world_id")
	code = join_code
	port = listen_port
	revision = 0
	_image.clear()
	_seen_changes = -1
	return OK


func stop() -> void:
	if _peer != null:
		_peer.close()
		_peer = null
	_friends.clear()
	_matches.clear()
	_image.clear()
	session = null
	host_ready = false
	moving = false
	trouble = ""


# --- Who is here -----------------------------------------------------------------------------

## Managers of the friends who are here.
func friends_here() -> Array[String]:
	var found: Array[String] = []
	for peer_id: int in _friends:
		var id := str(_friends[peer_id]["manager_id"])
		if not id.is_empty():
			found.append(id)
	return found


## The humans of this world: [{manager_id, name, club, ready, here, host}], the host first.
func people() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if session == null or not session.is_ok():
		return found
	var repo := session.repo
	if not session.is_manager():
		var player := session.human()
		found.append({"manager_id": "", "name": player.nickname if player != null else "Host", "club": _club_name(session.club_id()),
			"ready": host_ready, "here": true, "host": true})
	var ready_now: Dictionary[String, bool] = {}
	for peer_id: int in _friends:
		ready_now[str(_friends[peer_id]["manager_id"])] = bool(_friends[peer_id]["ready"])
	for staff_id: String in repo.manager.humans():
		var person := repo.world.staff_member(staff_id)
		var host := staff_id == session.human_manager_id
		found.append({"manager_id": staff_id, "name": "%s %s" % [person["first_name"], person["last_name"]],
			"club": _club_name(repo.manager.club_of(staff_id)), "ready": host_ready if host else bool(ready_now.get(staff_id, false)),
			"here": host or ready_now.has(staff_id), "host": host})
	return found


func _club_name(org_id: String) -> String:
	var org := session.repo.get_organisation(org_id) if not org_id.is_empty() else null
	return org.name if org != null else ""


func everyone_ready() -> bool:
	return host_ready and people().all(func(person: Dictionary) -> bool: return bool(person["ready"]) or not bool(person["here"]))


func set_ready(on: bool) -> void:
	if host_ready != on:
		host_ready = on
		_tell_people()


## The days start or stop passing. Afterwards everyone decides again.
func set_moving(on: bool) -> void:
	if not is_running() or moving == on:
		return
	moving = on
	if not on:
		publish()
		host_ready = false
		_matches.clear()
		for peer_id: int in _friends:
			_friends[peer_id]["ready"] = false
	_to_everyone(CareerProtocol.make(CareerProtocol.MOVING, {"on": on}))
	_tell_people()


func _tell_people() -> void:
	_to_everyone(CareerProtocol.make(CareerProtocol.PEOPLE, {"people": people()}))
	people_changed.emit()


# --- The world -------------------------------------------------------------------------------

## Sends friends what changed since the last time. True when nothing is left to send.
func publish() -> bool:
	if session == null or not session.is_ok():
		return false
	var changed := session.repo.db.change_count()
	if changed == _seen_changes:
		return true
	var now := SavePages.image(session.repo.db)
	if now.is_empty():
		trouble = "The career could not be read for your friends."
		return false
	trouble = ""
	_seen_changes = changed
	if now == _image:
		return true
	var change := SavePages.changes(_image, now) if not friends_here().is_empty() and not _image.is_empty() else {}
	_image = now
	_sha = SavePages.fingerprint(now)
	revision += 1
	if not change.is_empty():
		_send_world(friend_peers(), change)
	return true


func friend_peers() -> Array[int]:
	var ids: Array[int] = []
	for peer_id: int in _friends:
		if not str(_friends[peer_id]["manager_id"]).is_empty():
			ids.append(peer_id)
	return ids


func _send_world(peers: Array[int], change: Dictionary) -> void:
	var bytes := var_to_bytes(change)
	@warning_ignore("integer_division")
	var parts := (bytes.size() + CareerProtocol.PART_BYTES - 1) / CareerProtocol.PART_BYTES
	for part: int in parts:
		var message := CareerProtocol.make(CareerProtocol.WORLD, {"revision": revision, "sha": _sha, "part": part, "parts": parts,
			"bytes": bytes.slice(part * CareerProtocol.PART_BYTES, (part + 1) * CareerProtocol.PART_BYTES)})
		for peer_id: int in peers:
			_send(peer_id, message)


func _process(delta: float) -> void:
	if _peer == null:
		return
	_peer.poll()
	while _peer != null and _peer.get_available_packet_count() > 0:
		var sender := _peer.get_packet_peer()
		var message := CareerProtocol.decode(_peer.get_packet())
		if not message.is_empty():
			_handle(sender, message)
	_watch += delta
	if _watch >= WATCH_SECONDS and _peer != null and not moving:
		_watch = 0.0
		if not friends_here().is_empty():
			publish()


func _exit_tree() -> void:
	stop()


# --- Friends ---------------------------------------------------------------------------------

func _on_peer_connected(peer_id: int) -> void:
	_friends[peer_id] = {"let_in": false, "key": "", "manager_id": "", "ready": false}
	_send(peer_id, CareerProtocol.make(CareerProtocol.GREET, {"world_id": world_id, "schema": CareerSchema.CURRENT_VERSION}))


func _on_peer_disconnected(peer_id: int) -> void:
	if _friends.has(peer_id):
		_matches.erase(str(_friends[peer_id]["manager_id"]))
		_friends.erase(peer_id)
		if friends_here().is_empty():
			host_ready = false
		_tell_people()


func _handle(sender: int, message: Dictionary) -> void:
	if not _friends.has(sender) or session == null:
		return
	var type := str(message["type"])
	if int(message["v"]) != CareerProtocol.PROTOCOL_VERSION:
		_turn_away(sender, "Your games are different versions.")
		return
	var friend := _friends[sender]
	if type == CareerProtocol.HELLO:
		_hello(sender, message)
		return
	if not bool(friend["let_in"]):
		return
	var manager_id := str(friend["manager_id"])
	if type == CareerProtocol.CREATE and manager_id.is_empty():
		_create(sender, message)
		return
	if manager_id.is_empty():
		return
	match type:
		CareerProtocol.ACT:
			var action := StringName(str(CareerProtocol.field(message, "action", "")))
			var given: Array = CareerProtocol.field(message, "args", [])
			_answer(sender, message, HumanActions.refused(action, DAYS_PASS) if moving
				else HumanActions.run(session.repo, manager_id, action, given))
		CareerProtocol.LEAD:
			_answer(sender, message, DAYS_PASS if moving else _lead(manager_id, int(CareerProtocol.field(message, "seed", 0))))
		CareerProtocol.LED:
			_answer(sender, message, DAYS_PASS if moving else _led(manager_id, message))
		CareerProtocol.READY:
			friend["ready"] = bool(CareerProtocol.field(message, "on", false)) and not moving
			_tell_people()
		CareerProtocol.RESYNC:
			_send_everything(sender)


func _hello(sender: int, message: Dictionary) -> void:
	var friend := _friends[sender]
	if bool(friend["let_in"]):
		return
	if str(CareerProtocol.field(message, "code", "")).strip_edges().to_upper() != code:
		_turn_away(sender, "That code does not open this career.")
		return
	var key := str(CareerProtocol.field(message, "key", ""))
	if key.length() != 64:
		_turn_away(sender, "This game could not say who it is.")
		return
	friend["let_in"] = true
	friend["key"] = key
	var manager_id := session.repo.manager.member(key)
	if manager_id.is_empty():
		_ask_for_manager(sender, "")
	elif friends_here().has(manager_id):
		_turn_away(sender, "You are already in this career.")
	else:
		_welcome(sender, manager_id)


func _ask_for_manager(peer_id: int, problem: String) -> void:
	var clubs: Array[Dictionary] = []
	var taken := session.repo.manager.clubs()
	for entry: Dictionary in session.repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if org.active and not taken.has(org.id):
			clubs.append({"id": org.id, "name": org.name, "tier": org.tier, "region_id": org.region_id})
	clubs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["tier"]) < int(b["tier"]) if int(a["tier"]) != int(b["tier"]) else str(a["name"]) < str(b["name"]))
	_send(peer_id, CareerProtocol.make(CareerProtocol.NEEDS_MANAGER, {"clubs": clubs, "problem": problem}))


func _create(sender: int, message: Dictionary) -> void:
	if moving:
		_ask_for_manager(sender, DAYS_PASS)
		return
	var given: Dictionary = CareerProtocol.field(message, "profile", {})
	var profile := {}
	for name: String in ["first_name", "last_name", "nation_id", "background", "organisation_id"]:
		profile[name] = str(CareerProtocol.field(given, name, "")).left(40)
	profile["age"] = int(CareerProtocol.field(given, "age", 35))
	var repo := session.repo
	var errors: Array[String] = []
	var made: Array[String] = [""]
	var ok := repo.transaction(func() -> bool:
		made[0] = HumanManager.create(repo, profile, repo.manager.next_slot(), errors)
		return not made[0].is_empty() and repo.manager.add_member(str(_friends[sender]["key"]), made[0], repo.current_day()))
	if not ok:
		_ask_for_manager(sender, "; ".join(errors) if not errors.is_empty() else "The manager could not be created.")
		return
	_welcome(sender, made[0])
	world_changed.emit()


func _welcome(peer_id: int, manager_id: String) -> void:
	# The others hear of what is new first, so that everybody continues from the same world.
	publish()
	_friends[peer_id]["manager_id"] = manager_id
	_send(peer_id, CareerProtocol.make(CareerProtocol.WELCOME, {"manager_id": manager_id}))
	_send_everything(peer_id)
	_send(peer_id, CareerProtocol.make(CareerProtocol.MOVING, {"on": moving}))
	_tell_people()


func _send_everything(peer_id: int) -> void:
	if not _image.is_empty():
		_send_world([peer_id], SavePages.changes(PackedByteArray(), _image))


## The answer follows the world it speaks of.
func _answer(peer_id: int, message: Dictionary, answer: Variant) -> void:
	var before := revision
	if not moving:
		publish()
	_send(peer_id, CareerProtocol.make(CareerProtocol.ANSWER, {"id": int(CareerProtocol.field(message, "id", 0)), "answer": answer}))
	if revision != before:
		world_changed.emit()
		_tell_people()


# --- Matches led from afar -------------------------------------------------------------------

## Both games set the match up from the same world and the same dice. "" or why not.
func _lead(manager_id: String, dice_seed: int) -> String:
	var live := _set_up(manager_id, dice_seed)
	if live == null:
		return "Your team has nothing left to play today."
	for other: String in _matches:
		if other != manager_id and int(_matches[other].run.fixture["id"]) == int(live.run.fixture["id"]):
			return "The other manager is leading this match already."
	_matches[manager_id] = live
	return ""


## Whether a friend is leading the series [param fixture_id] now.
func is_led(fixture_id: int) -> bool:
	return _matches.values().any(func(live: LiveMatch) -> bool: return int(live.run.fixture["id"]) == fixture_id)


func _set_up(manager_id: String, dice_seed: int) -> LiveMatch:
	var dice := RandomNumberGenerator.new()
	dice.seed = dice_seed
	return LiveMatch.today(session.repo, manager_id, dice)


## Plays the match the way it was led and writes it into the world. "" or what to tell the manager.
func _led(manager_id: String, message: Dictionary) -> String:
	if not _matches.has(manager_id):
		return "This match is no longer open."
	var live := _matches[manager_id]
	_matches.erase(manager_id)
	var steps: Array = CareerProtocol.field(message, "steps", [])
	if not live.replay(steps):
		return "The match could not be followed. It is still to be played."
	if not live.save():
		return "This match has been played already."
	if live.run.score != (CareerProtocol.field(message, "score", Vector2i(-1, -1)) as Vector2i):
		return "On the host's side it ended %d–%d, and that is what counts." % [live.maps_won().x, live.maps_won().y]
	return ""


# --- Sending ---------------------------------------------------------------------------------

func _turn_away(peer_id: int, reason: String) -> void:
	_send(peer_id, CareerProtocol.make(CareerProtocol.REJECT, {"reason": reason}))
	if _peer != null:
		_friends.erase(peer_id)
		_peer.get_peer(peer_id).peer_disconnect_later()


func _to_everyone(message: Dictionary) -> void:
	for peer_id: int in friend_peers():
		_send(peer_id, message)


func _send(peer_id: int, message: Dictionary) -> void:
	if _peer == null or not _friends.has(peer_id):
		return
	_peer.set_target_peer(peer_id)
	_peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE
	_peer.put_packet(CareerProtocol.encode(message))
