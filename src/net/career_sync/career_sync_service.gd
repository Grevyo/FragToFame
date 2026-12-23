extends Node
## Autoload "CareerSync": the game's place in a shared career, alive across scene changes. Either this
## game's own career is open to friends ([CareerSyncHost]) or it plays in a friend's
## ([CareerSyncClient]). The FPS runtime never touches this.

signal people_changed()
## Something changed in the open career that this game did not do itself.
signal world_changed()
signal moving_changed(on: bool)
signal joined()
signal needs_human(clubs: Array, problem: String)
signal left(reason: String)
signal match_called(address: String, port: int, code: String, title: String)

var host: CareerSyncHost
var client: CareerSyncClient


func _ready() -> void:
	host = CareerSyncHost.new()
	host.name = "Host"
	add_child(host)
	host.people_changed.connect(people_changed.emit)
	host.world_changed.connect(world_changed.emit)
	host.match_called.connect(match_called.emit)
	client = CareerSyncClient.new()
	client.name = "Client"
	add_child(client)
	client.people_changed.connect(people_changed.emit)
	client.world_changed.connect(world_changed.emit)
	client.moving_changed.connect(moving_changed.emit)
	client.joined.connect(joined.emit)
	client.needs_human.connect(needs_human.emit)
	client.left.connect(left.emit)
	client.match_called.connect(match_called.emit)


func is_hosting() -> bool:
	return host.is_running()


func is_guest() -> bool:
	return client.is_in()


## Whether anybody else is in the open career now.
func has_company() -> bool:
	return is_guest() or (is_hosting() and not host.friends_here().is_empty())


## Opens [param career] to friends. The code they need is in [member CareerSyncHost.code].
func open_to_friends(career: CareerSession, port: int = CareerProtocol.DEFAULT_PORT, bind_address: String = "*") -> Error:
	stop()
	return host.start(career, CoopIdentity.new_code(), port, bind_address)


func join(address: String, code: String, port: int = CareerProtocol.DEFAULT_PORT) -> Error:
	stop()
	return client.connect_to_host(address, code, port)


## Ends the shared career for this game, whichever side it is on.
func stop() -> void:
	client.leave("")
	if host.is_running():
		host.stop()
		people_changed.emit()


## The others who are here, by who they are in this world.
func others_here() -> Array[String]:
	return host.friends_here() if is_hosting() else client.others_here()


## Port for a match this game runs for others: next to the career's, and never the same for the career
## host and a friend on one computer.
func match_port() -> int:
	return host.port + 1 if is_hosting() else client.host_port + 2


func call_to_match(human_ids: Array[String], port: int, word: String, title: String) -> void:
	if is_hosting():
		host.call_to_match(human_ids, port, word, title)
	else:
		client.call_to_match(human_ids, port, word, title)


func people() -> Array[Dictionary]:
	return host.people() if is_hosting() else client.people


func is_ready_on() -> bool:
	return host.host_ready if is_hosting() else client.ready_on


func set_ready(on: bool) -> void:
	if is_hosting():
		host.set_ready(on)
	else:
		client.set_ready(on)
