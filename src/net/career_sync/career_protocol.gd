class_name CareerProtocol
extends RefCounted
## Wire protocol for CAREER SYNC (career host <-> friends in the same career).
##
## Low-frequency, reliable, message-based. Every message is a Dictionary with a protocol version "v" and a
## "type", serialised with var_to_bytes (objects are never allowed). Completely separate from in-match
## netcode (see MatchSession).

const PROTOCOL_VERSION: int = 4
const DEFAULT_PORT: int = 24560
const MAX_CLIENTS: int = 16
## The world travels in parts of this size.
const PART_BYTES: int = 256 * 1024

# host -> friend, on connecting
const GREET: String = "greet"          # {world_id, schema}
# friend -> host
const HELLO: String = "hello"          # {code, key}
const CREATE: String = "create"        # {profile}: a human of one's own ([HumanManager], [HumanCareer])
const ACT: String = "act"              # {id, action, args} ([HumanActions])
const READY: String = "ready"          # {on}: nothing left to do before the days go on
const LEAD: String = "lead"            # {id, seed}: leads today's match
const LED: String = "led"              # {id, steps, score}: the match as it was led ([LiveMatch.steps])
const RESYNC: String = "resync"        # the copy went wrong: send the whole world
# host -> friend
const REJECT: String = "reject"        # {reason}
const NEEDS_HUMAN: String = "needs_human" # {clubs, problem}: nobody plays with this key yet
const WELCOME: String = "welcome"      # {human_id, player}; the world follows
const WORLD: String = "world"          # {revision, sha, part, parts, bytes}: a [SavePages] change
const ANSWER: String = "answer"        # {id, answer}
const PEOPLE: String = "people"        # {people: [{human_id, name, club, ready, here, host}]}
const MOVING: String = "moving"        # {on}: the days are passing


static func make(type: String, payload: Dictionary = {}) -> Dictionary:
	var message := payload.duplicate()
	message["v"] = PROTOCOL_VERSION
	message["type"] = type
	return message


static func encode(message: Dictionary) -> PackedByteArray:
	return var_to_bytes(message)


## Returns the decoded message, or an empty Dictionary if the bytes are not a valid message.
static func decode(bytes: PackedByteArray) -> Dictionary:
	if bytes.is_empty():
		return {}
	var value: Variant = bytes_to_var(bytes)
	if not value is Dictionary:
		return {}
	var message := value as Dictionary
	if not message.get("type") is String or not message.get("v") is int:
		return {}
	return message


## A field of a message when it has the type of [param fallback], else [param fallback].
static func field(message: Dictionary, name: String, fallback: Variant) -> Variant:
	var value: Variant = message.get(name, fallback)
	return value if typeof(value) == typeof(fallback) else fallback
