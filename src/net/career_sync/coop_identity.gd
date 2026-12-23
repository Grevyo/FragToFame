class_name CoopIdentity
extends RefCounted
## Who this game is to its friends. A random secret is kept on this computer; each world gets a different
## key made from it, so a friend's career recognises its manager again and learns nothing it could use to
## pose as them somewhere else.

const PATH: String = "user://coop_identity.cfg"
const CODE_LETTERS: String = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const CODE_LENGTH: int = 8

var _secret: String = ""


static func of_this_game(path: String = PATH) -> CoopIdentity:
	var identity := CoopIdentity.new()
	var file := ConfigFile.new()
	if file.load(path) == OK:
		identity._secret = str(file.get_value("identity", "secret", ""))
	if identity._secret.length() < 32:
		identity._secret = Crypto.new().generate_random_bytes(32).hex_encode()
		file.set_value("identity", "secret", identity._secret)
		if file.save(path) != OK:
			push_warning("The co-op identity could not be kept: friends will not recognise this game next time.")
	return identity


func key_for(world_id: String) -> String:
	return ("%s|%s" % [_secret, world_id]).sha256_text()


## What a host gives friends to let them in.
static func new_code() -> String:
	var bytes := Crypto.new().generate_random_bytes(CODE_LENGTH)
	var code := ""
	for value: int in bytes:
		code += CODE_LETTERS[value % CODE_LETTERS.length()]
	return code
