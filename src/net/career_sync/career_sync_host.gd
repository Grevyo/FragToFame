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
## A friend's game runs a match the host's own player is in.
signal match_called(address: String, port: int, code: String, title: String)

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

## peer_id -> {let_in: bool, key: String, human_id: String, ready: bool}
var _friends: Dictionary[int, Dictionary] = {}
## Matches with a manager in the room, the host's own too.
var _matches: Array[LedMatch] = []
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

## The friends who are here, by who they are in this world.
func friends_here() -> Array[String]:
	var found: Array[String] = []
	for peer_id: int in _friends:
		var id := str(_friends[peer_id]["human_id"])
		if not id.is_empty():
			found.append(id)
	return found


## The humans of this world: [{human_id, name, club, player, ready, here, host, waits_for}], the host first.
## waits_for is the manager who is missing at the match this one leads.
func people() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if session == null or not session.is_ok():
		return found
	var ready_now: Dictionary[String, bool] = {session.human_id(): host_ready}
	for peer_id: int in _friends:
		ready_now[str(_friends[peer_id]["human_id"])] = bool(_friends[peer_id]["ready"])
	var ids: Array[String] = [session.human_id()]
	ids.append_array(session.repo.manager.friends())
	for id: String in ids:
		var org := session.repo.get_organisation(session.repo.human_club(id))
		found.append({"human_id": id, "name": session.repo.human_name(id), "club": org.name if org != null else "",
			"player": not session.repo.human_profile(id).is_empty(), "ready": bool(ready_now.get(id, false)),
			"here": ready_now.has(id), "host": id == session.human_id(), "waits_for": _waits_for(id)})
	return found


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
	if on:
		for led: LedMatch in _matches.duplicate():
			led.everyone_goes()
		_matches.clear()
	moving = on
	if not on:
		publish()
		host_ready = false
		for peer_id: int in _friends:
			_friends[peer_id]["ready"] = false
	_to_everyone(CareerProtocol.make(CareerProtocol.MOVING, {"on": on}))
	_tell_people()


## Everyone who can play now: the host's own player and the friends who are here.
func company() -> Array[String]:
	var found := friends_here()
	found.append(session.human_id())
	return found


## Calls friends to a match that runs on [param match_port], which only opens to [param word]: on this
## computer, or on a friend's at [param address].
func call_to_match(human_ids: Array[String], match_port: int, word: String, title: String, address: String = "") -> void:
	for peer_id: int in _friends:
		if human_ids.has(str(_friends[peer_id]["human_id"])):
			_send(peer_id, CareerProtocol.make(CareerProtocol.KICK_OFF, {"address": address, "port": match_port, "code": word, "title": title}))


## A friend runs their match and the others in it are called. Only people of that match are, and only to
## where the friend's connection comes from.
func _pass_on_call(sender: int, message: Dictionary) -> void:
	var caller := str(_friends[sender]["human_id"])
	var fixture := session.repo.pending_fixture(caller)
	var match_port := int(CareerProtocol.field(message, "port", 0))
	if fixture == null or match_port < 1 or match_port > 65535:
		return
	var playing := fixture.setup.home_lineup + fixture.setup.away_lineup
	var ids: Array[String] = []
	for id: Variant in CareerProtocol.field(message, "ids", []) as Array:
		if id is String and str(id) != caller and playing.any(func(member: Dictionary) -> bool: return str(member["player_id"]) == str(id)):
			ids.append(str(id))
	var word := str(CareerProtocol.field(message, "code", "")).left(64)
	var title := str(CareerProtocol.field(message, "title", "")).left(120)
	var address := _peer.get_peer(sender).get_remote_address()
	# A game on this very computer is where the others already found this one.
	var same_computer := address.begins_with("127.") or address == "::1" or address == "0:0:0:0:0:0:0:1"
	call_to_match(ids, match_port, word, title, "" if same_computer else address)
	if ids.has(session.human_id()):
		match_called.emit("127.0.0.1" if same_computer else address, match_port, word, title)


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
		if not str(_friends[peer_id]["human_id"]).is_empty():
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
	for led: LedMatch in _matches.duplicate():
		led.pass_time(delta)
	_watch += delta
	if _watch >= WATCH_SECONDS and _peer != null and not moving:
		_watch = 0.0
		if not friends_here().is_empty():
			publish()


func _exit_tree() -> void:
	stop()


# --- Friends ---------------------------------------------------------------------------------

func _on_peer_connected(peer_id: int) -> void:
	CareerProtocol.be_patient(_peer, peer_id)
	_friends[peer_id] = {"let_in": false, "key": "", "human_id": "", "ready": false}
	_send(peer_id, CareerProtocol.make(CareerProtocol.GREET, {"world_id": world_id, "schema": CareerSchema.CURRENT_VERSION}))


func _on_peer_disconnected(peer_id: int) -> void:
	if _friends.has(peer_id):
		var human_id := str(_friends[peer_id]["human_id"])
		_friends.erase(peer_id)
		leave_match(human_id)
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
	var human_id := str(friend["human_id"])
	if type == CareerProtocol.CREATE and human_id.is_empty():
		_create(sender, message)
		return
	if human_id.is_empty():
		return
	match type:
		CareerProtocol.ACT:
			var action := StringName(str(CareerProtocol.field(message, "action", "")))
			var given: Array = CareerProtocol.field(message, "args", [])
			if action == &"schedule":
				given = [given[0] if not given.is_empty() else "", given[1] if given.size() > 1 else [], company()]
			_answer(sender, message, HumanActions.refused(action, DAYS_PASS) if moving
				else HumanActions.run(session.repo, human_id, action, given))
		CareerProtocol.LEAD:
			_answer(sender, message, DAYS_PASS if moving else _invitation(human_id))
		CareerProtocol.WISH:
			var led := match_of(human_id)
			_answer(sender, message, LedMatch.NOT_HERE if led == null else led.ask(human_id, CareerProtocol.field(message, "what", [])))
		CareerProtocol.LEAVE:
			leave_match(human_id)
		CareerProtocol.READY:
			friend["ready"] = bool(CareerProtocol.field(message, "on", false)) and not moving
			_tell_people()
		CareerProtocol.CALL:
			if not moving:
				_pass_on_call(sender, message)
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
	var human_id := session.repo.manager.member(key)
	if human_id.is_empty():
		_ask_who(sender, "")
	elif friends_here().has(human_id):
		_turn_away(sender, "You are already in this career.")
	else:
		_welcome(sender, human_id)


func _ask_who(peer_id: int, problem: String) -> void:
	var clubs: Array[Dictionary] = []
	var taken := session.repo.manager.clubs()
	for entry: Dictionary in session.repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		if org.active and not taken.has(org.id):
			clubs.append({"id": org.id, "name": org.name, "tier": org.tier, "region_id": org.region_id})
	clubs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["tier"]) < int(b["tier"]) if int(a["tier"]) != int(b["tier"]) else str(a["name"]) < str(b["name"]))
	_send(peer_id, CareerProtocol.make(CareerProtocol.NEEDS_HUMAN, {"clubs": clubs, "problem": problem}))


func _create(sender: int, message: Dictionary) -> void:
	if moving:
		_ask_who(sender, DAYS_PASS)
		return
	var given: Dictionary = CareerProtocol.field(message, "profile", {})
	var profile := {}
	for name: String in ["first_name", "last_name", "nickname", "nation_id", "background", "organisation_id", "preferred_role", "difficulty"]:
		profile[name] = str(CareerProtocol.field(given, name, "")).left(40)
	profile["age"] = int(CareerProtocol.field(given, "age", 0))
	var playing := str(CareerProtocol.field(given, "career", "")) == "player"
	var repo := session.repo
	var errors: Array[String] = []
	var made: Array[String] = [""]
	var ok := repo.transaction(func() -> bool:
		made[0] = HumanCareer.create(repo, profile, repo.next_player_slot(), errors) if playing \
			else HumanManager.create(repo, profile, repo.manager.next_slot(), errors)
		return not made[0].is_empty() and repo.manager.add_member(str(_friends[sender]["key"]), made[0], repo.current_day()) \
			and (not playing or repo.add_news(repo.current_day(), WorldSimulation.NEWS_SIGNING, WorldSimulation.NOTABLE,
				"%s starts looking for a first team." % repo.human_name(made[0]), made[0])))
	if not ok:
		_ask_who(sender, "; ".join(errors) if not errors.is_empty() else "That could not be created.")
		return
	_welcome(sender, made[0])
	world_changed.emit()


func _welcome(peer_id: int, human_id: String) -> void:
	# The others hear of what is new first, so that everybody continues from the same world.
	publish()
	_friends[peer_id]["human_id"] = human_id
	_send(peer_id, CareerProtocol.make(CareerProtocol.WELCOME, {"human_id": human_id,
		"player": not session.repo.human_profile(human_id).is_empty()}))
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


# --- Matches with a manager in the room ------------------------------------------------------

## The match [param human_id] is leading a team in now, or null.
func match_of(human_id: String) -> LedMatch:
	for led: LedMatch in _matches:
		if led.here.has(human_id):
			return led
	return null


## Brings [param human_id] to today's match of their club: into the one the other manager has opened, or
## a new one. Null when there is none left to play.
func enter_match(human_id: String) -> LedMatch:
	leave_match(human_id)
	for led: LedMatch in _matches:
		if led.concerns(human_id) and led.come(human_id):
			_tell_people()
			return led
	var opened := LedMatch.open(session.repo, human_id, randi())
	if opened == null:
		return null
	opened.time_passes = friends_here().is_empty()
	_matches.append(opened)
	opened.stepped.connect(_on_stepped.bind(opened))
	opened.changed.connect(_tell_match.bind(opened, 0, []))
	_tell_people()
	return opened


func leave_match(human_id: String) -> void:
	var led := match_of(human_id)
	if led == null:
		return
	led.go(human_id)
	if led.closed:
		_matches.erase(led)
	_tell_people()


func _waits_for(human_id: String) -> String:
	var led := match_of(human_id)
	return "" if led == null else led.missing()


## Everything a friend's game needs to be at the match, or why there is none.
func _invitation(human_id: String) -> Variant:
	var led := enter_match(human_id)
	if led == null:
		return "Your team has nothing left to play today."
	return {"seed": led.dice_seed, "opened_by": led.opened_by, "steps": led.live.steps.duplicate(true), "number": led.count, "state": led.state()}


func _on_stepped(step: Array, number: int, led: LedMatch) -> void:
	_tell_match(led, number, step)
	if led.closed:
		_matches.erase(led)
		world_changed.emit()
		_tell_people()


func _tell_match(led: LedMatch, number: int, step: Array) -> void:
	for peer_id: int in _friends:
		if led.here.has(str(_friends[peer_id]["human_id"])):
			_send(peer_id, CareerProtocol.make(CareerProtocol.MATCH, {"number": number, "step": step, "state": led.state()}))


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
