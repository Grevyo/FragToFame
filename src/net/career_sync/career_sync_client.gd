class_name CareerSyncClient
extends Node
## A friend in someone else's career: keeps an exact copy of its world on this computer, which the career
## hub reads like any other career, and sends decisions to the career host.

## In: [member session] is open and up to date.
signal joined()
signal needs_human(clubs: Array, problem: String)
## Not in any more (or never let in).
signal left(reason: String)
## The copy is newer than what is on screen.
signal world_changed()
signal people_changed()
signal moving_changed(on: bool)
## Something happened in the match this friend leads a team in ([member led]).
signal match_moved()
## Someone is starting a match this friend plays in: where to join it, and what it is.
signal match_called(address: String, port: int, code: String, title: String)

enum State { OFFLINE, CONNECTING, CHOOSING, LOADING, READY }

const ROOT: String = "user://coop"
const COPY_FILE: String = "career.db"
const ANSWER_SECONDS: float = 30.0
const CONNECT_SECONDS: float = 15.0
const LOST: String = "The connection to the career host was lost."

var state: State = State.OFFLINE
## The copy as an open career; decisions go to the host.
var session: CareerSession
var world_id: String = ""
var human_id: String = ""
var revision: int = -1
var people: Array[Dictionary] = []
var moving: bool = false
var ready_on: bool = false
var identity: CoopIdentity
var copies_root: String = ROOT
## Announced to the host. Only changed by tests.
var protocol_version: int = CareerProtocol.PROTOCOL_VERSION

## This game's copy of the match its manager is at, and what is known about it ([method LedMatch.state]).
var led: LiveMatch
var led_state: Dictionary = {}
var _led_number: int = 0
## What happened before the copy was ready.
var _early: Array[Dictionary] = []

var _is_player: bool = false
var _peer: ENetMultiplayerPeer
var _code: String = ""
var _address: String = ""
## Where the career host listens.
var host_port: int = CareerProtocol.DEFAULT_PORT
var _image := PackedByteArray()
var _parts := PackedByteArray()
var _next_part: int = 0
var _asked: int = 0
## Decisions on their way: {id: answer, or null while waiting}.
var _answers: Dictionary[int, Variant] = {}
var _waiting: int = 0
var _news_waits: bool = false
var _since: float = 0.0


func is_in() -> bool:
	return state == State.READY


func connect_to_host(address: String, code: String, port: int = CareerProtocol.DEFAULT_PORT) -> Error:
	leave("")
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		return err
	if identity == null:
		identity = CoopIdentity.of_this_game()
	_peer = peer
	_code = code
	_address = address
	host_port = port
	_since = 0.0
	state = State.CONNECTING
	return OK


## Leaves the career. The copy is closed; the host's career goes on.
func leave(reason: String = "You left the career.") -> void:
	if _peer != null:
		_peer.close()
		_peer = null
	var was_on := state != State.OFFLINE
	state = State.OFFLINE
	if session != null:
		session.close()
		session = null
	human_id = ""
	world_id = ""
	revision = -1
	people.clear()
	moving = false
	ready_on = false
	_image.clear()
	_parts.clear()
	_next_part = 0
	_news_waits = false
	led = null
	led_state = {}
	if was_on:
		left.emit(reason)


func create_human(profile: Dictionary) -> void:
	if state == State.CHOOSING:
		_send(CareerProtocol.make(CareerProtocol.CREATE, {"profile": profile}))


func set_ready(on: bool) -> void:
	if is_in():
		ready_on = on
		_send(CareerProtocol.make(CareerProtocol.READY, {"on": on}))


## The others in the career who are here now, by who they are in this world.
func others_here() -> Array[String]:
	var found: Array[String] = []
	for person: Dictionary in people:
		if bool(person.get("here", false)) and str(person.get("human_id", "")) != human_id:
			found.append(str(person["human_id"]))
	return found


## Has the host call people to the match this game runs on [param match_port].
func call_to_match(human_ids: Array[String], match_port: int, word: String, title: String) -> void:
	if is_in():
		_send(CareerProtocol.make(CareerProtocol.CALL, {"ids": human_ids, "port": match_port, "code": word, "title": title}))


# --- Decisions -------------------------------------------------------------------------------

## Has the host carry out a decision ([HumanActions]) and waits for the answer.
func act(action: StringName, args: Array = []) -> Variant:
	var answer: Variant = await _ask(CareerProtocol.ACT, {"action": String(action), "args": args})
	return HumanActions.refused(action, LOST) if answer == null else answer


## Comes to today's match, which runs on the host's computer; [member led] follows it from the same
## start. "" or why not.
func lead() -> String:
	led = null
	_early.clear()
	var answer: Variant = await _ask(CareerProtocol.LEAD, {})
	if not answer is Dictionary:
		return LOST if answer == null else str(answer)
	var found := answer as Dictionary
	var live := LiveMatch.seeded(session.repo, str(CareerProtocol.field(found, "opened_by", "")), int(CareerProtocol.field(found, "seed", 0)))
	if live == null or not live.replay(CareerProtocol.field(found, "steps", [])):
		leave_match()
		return "The match could not be followed."
	live.club = session.club_id()
	led = live
	led_state = CareerProtocol.field(found, "state", {})
	_led_number = int(CareerProtocol.field(found, "number", 0))
	for message: Dictionary in _early:
		_follow(message)
	_early.clear()
	return ""


## Asks for something to happen in the match ([method LedMatch.ask]). "" or why not.
func wish(what: Array) -> String:
	var answer: Variant = await _ask(CareerProtocol.WISH, {"what": what})
	return LOST if answer == null else str(answer)


func leave_match() -> void:
	led = null
	led_state = {}
	if is_in():
		_send(CareerProtocol.make(CareerProtocol.LEAVE))


func _follow(message: Dictionary) -> void:
	var number := int(CareerProtocol.field(message, "number", 0))
	if number > _led_number:
		_led_number = number
		led.take(CareerProtocol.field(message, "step", []))
	led_state = CareerProtocol.field(message, "state", {})
	match_moved.emit()


func _ask(type: String, payload: Dictionary) -> Variant:
	if not is_in():
		return null
	_asked += 1
	var id := _asked
	var message := CareerProtocol.make(type, payload)
	message["id"] = id
	_answers[id] = null
	_waiting += 1
	_send(message)
	var waited := Time.get_ticks_msec()
	while is_in() and _answers[id] == null and Time.get_ticks_msec() - waited < ANSWER_SECONDS * 1000.0:
		await get_tree().process_frame
	var answer: Variant = _answers[id]
	_answers.erase(id)
	_waiting -= 1
	# Whoever asked shows the answer first; then the rest of the screen may follow the world.
	if _news_waits and _waiting == 0:
		_tell_news.call_deferred()
	return answer


func _tell_news() -> void:
	if _news_waits and _waiting == 0 and is_in():
		_news_waits = false
		world_changed.emit()


# --- Network ---------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _peer == null:
		return
	_peer.poll()
	var status := _peer.get_connection_status()
	if status == MultiplayerPeer.CONNECTION_CONNECTED:
		while _peer != null and _peer.get_available_packet_count() > 0:
			var message := CareerProtocol.decode(_peer.get_packet())
			if not message.is_empty():
				_handle(message)
	if _peer == null:
		return
	_since += delta
	if state == State.CONNECTING and _since > CONNECT_SECONDS:
		leave("Nobody answered at that address.")
	elif status == MultiplayerPeer.CONNECTION_DISCONNECTED:
		leave("Nobody answered at that address." if state == State.CONNECTING else LOST)


func _exit_tree() -> void:
	leave("")


func _handle(message: Dictionary) -> void:
	var type := str(message["type"])
	if type == CareerProtocol.REJECT:
		leave(str(CareerProtocol.field(message, "reason", "The host turned you away.")))
		return
	if int(message["v"]) != CareerProtocol.PROTOCOL_VERSION:
		leave("Your games are different versions.")
		return
	match type:
		CareerProtocol.GREET:
			world_id = str(CareerProtocol.field(message, "world_id", ""))
			CareerProtocol.be_patient(_peer, MultiplayerPeer.TARGET_PEER_SERVER)
			if int(CareerProtocol.field(message, "schema", 0)) != CareerSchema.CURRENT_VERSION or not Ids.is_file_id(world_id):
				leave("Your games are different versions.")
				return
			var hello := CareerProtocol.make(CareerProtocol.HELLO, {"code": _code, "key": identity.key_for(world_id)})
			hello["v"] = protocol_version
			_send(hello)
		CareerProtocol.NEEDS_HUMAN:
			state = State.CHOOSING
			needs_human.emit(CareerProtocol.field(message, "clubs", []), str(CareerProtocol.field(message, "problem", "")))
		CareerProtocol.WELCOME:
			human_id = str(CareerProtocol.field(message, "human_id", ""))
			_is_player = bool(CareerProtocol.field(message, "player", false))
			state = State.LOADING
		CareerProtocol.WORLD:
			_receive_part(message)
		CareerProtocol.ANSWER:
			var id := int(CareerProtocol.field(message, "id", 0))
			if _answers.has(id):
				_answers[id] = message.get("answer", "")
		CareerProtocol.PEOPLE:
			people.clear()
			for person: Variant in CareerProtocol.field(message, "people", []) as Array:
				if person is Dictionary:
					people.append(person as Dictionary)
					if str((person as Dictionary).get("human_id", "")) == human_id:
						ready_on = bool((person as Dictionary).get("ready", false))
			people_changed.emit()
		CareerProtocol.MOVING:
			moving = bool(CareerProtocol.field(message, "on", false))
			moving_changed.emit(moving)
		CareerProtocol.MATCH:
			if led != null:
				_follow(message)
			elif _waiting > 0:
				_early.append(message)
		CareerProtocol.KICK_OFF:
			var match_port := int(CareerProtocol.field(message, "port", 0))
			if state == State.READY and match_port > 0 and match_port < 65536:
				var address := str(CareerProtocol.field(message, "address", "")).left(64)
				match_called.emit(_address if address.is_empty() else address, match_port, str(CareerProtocol.field(message, "code", "")).left(64),
					str(CareerProtocol.field(message, "title", "")).left(120))


func _receive_part(message: Dictionary) -> void:
	if human_id.is_empty():
		return
	var part := int(CareerProtocol.field(message, "part", 0))
	if part == 0:
		_parts.clear()
		_next_part = 0
	if part != _next_part or _parts.size() > SavePages.LARGEST:
		return
	_parts.append_array(CareerProtocol.field(message, "bytes", PackedByteArray()) as PackedByteArray)
	_next_part += 1
	if _next_part < int(CareerProtocol.field(message, "parts", 0)):
		return
	var change: Variant = bytes_to_var(_parts)
	_parts.clear()
	var now := SavePages.apply(_image, change as Dictionary) if change is Dictionary else PackedByteArray()
	if now.is_empty() or SavePages.fingerprint(now) != str(message.get("sha", "")):
		_send(CareerProtocol.make(CareerProtocol.RESYNC))
		return
	_image = now
	revision = int(CareerProtocol.field(message, "revision", 0))
	var problem := _open_copy()
	if not problem.is_empty():
		leave("The copy of the career could not be opened: %s" % problem)
		return
	if state == State.LOADING:
		state = State.READY
		joined.emit()
		return
	_news_waits = true
	if _waiting == 0:
		_tell_news()


## Puts the newest world on disk under the same open career, so that pages keep working with it.
func _open_copy() -> String:
	var folder := "%s/%s_%s" % [copies_root, world_id, human_id.right(8)]
	var path := "%s/%s" % [folder, COPY_FILE]
	if session == null:
		session = CareerSession.new()
		session.repo = CareerRepository.new()
		session.save_id = "coop_%s_%s" % [world_id, human_id]
		if _is_player:
			session.human_player_id = human_id
		else:
			session.human_manager_id = human_id
		session.far_away = act
		session.repo.reader = human_id
	session.repo.close()
	var made := DirAccess.make_dir_recursive_absolute(folder)
	if made != OK:
		return error_string(made)
	for suffix: String in ["-wal", "-shm"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return error_string(FileAccess.get_open_error())
	file.store_buffer(_image)
	file.close()
	var problem := session.repo.open(path)
	if problem.is_empty() and not session.repo.db.refuse_writes():
		problem = session.repo.db.last_error
	return problem


func _send(message: Dictionary) -> void:
	if _peer == null or _peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	_peer.set_target_peer(MultiplayerPeer.TARGET_PEER_SERVER)
	_peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE
	_peer.put_packet(CareerProtocol.encode(message))
