class_name ContentPack
extends RefCounted
## One file of community content to pass on: any mix of maps, tactics and world databases.
##
## Layout of a .f2fpack: 8 bytes of magic, the manifest's length (32 bits), the manifest (JSON), then
## every item's bytes one after another, each compressed on its own. The manifest gives each item's
## packed and unpacked size and its SHA-256, so a reader knows what it will get before unpacking and
## never unpacks more than the limits allow. A pack holds data only: nothing in it can run.

const EXTENSION: String = "f2fpack"
const MAGIC: String = "F2FPACK1"
const FORMAT: String = "f2f.pack"
const FORMAT_VERSION: int = 1
const MAP: String = "map"
const TACTIC: String = "tactic"
const WORLD: String = "world"
## Kinds in the order they are installed: a tactic needs its map.
const KINDS: Array[String] = [MAP, TACTIC, WORLD]
const MAX_ITEMS: int = 200
const MAX_MANIFEST_BYTES: int = 1024 * 1024
const MAX_FILE_BYTES: int = 128 * 1024 * 1024
## Largest unpacked item of each kind, and of a whole pack.
const MAX_ITEM_BYTES: Dictionary[String, int] = {MAP: 16 * 1024 * 1024, TACTIC: TacticStorage.MAX_FILE_BYTES, WORLD: 64 * 1024 * 1024}
const MAX_TOTAL_BYTES: int = 256 * 1024 * 1024
const MAX_NAME: int = 60
const MAX_TEXT: int = 1000


## One thing in a pack.
class Item extends RefCounted:
	var kind: String = ""
	var id: String = ""
	var name: String = ""
	## The content's own version (a map's content version, a world's version; 0 = it has none).
	var version: int = 0
	## The map a tactic is for ("" = needs nothing).
	var needs_map: String = ""
	var bytes: PackedByteArray = PackedByteArray()

	func key() -> String:
		return "%s:%s" % [kind, id]

	func hash() -> String:
		return ContentPack.hash_of(bytes)


var id: String = ""
var name: String = ""
var author: String = ""
var description: String = ""
var version: int = 1
var items: Array[Item] = []


static func hash_of(bytes: PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	if not bytes.is_empty():
		context.update(bytes)
	return context.finish().hex_encode()


func item(key: String) -> Item:
	for entry: Item in items:
		if entry.key() == key:
			return entry
	return null


## What is wrong with the pack's own details ("" = nothing).
func problem() -> String:
	if not Ids.is_file_id(id):
		return "the pack has no valid ID"
	if name.strip_edges().is_empty() or name.length() > MAX_NAME:
		return "give the pack a name of 1 to %d characters" % MAX_NAME
	if author.length() > MAX_NAME or description.length() > MAX_TEXT:
		return "the author or description is too long"
	if version < 1:
		return "the pack has no valid version"
	if items.is_empty():
		return "choose something to put in the pack"
	if items.size() > MAX_ITEMS:
		return "a pack holds at most %d items" % MAX_ITEMS
	var seen: Dictionary[String, bool] = {}
	var total := 0
	for entry: Item in items:
		if not KINDS.has(entry.kind) or not Ids.is_file_id(entry.id) or seen.has(entry.key().to_lower()):
			return "the pack has an unknown or repeated item"
		seen[entry.key().to_lower()] = true
		if entry.bytes.is_empty() or entry.bytes.size() > MAX_ITEM_BYTES[entry.kind]:
			return "%s is empty or too large to share" % entry.name
		total += entry.bytes.size()
	return "" if total <= MAX_TOTAL_BYTES else "the pack is too large"


## Writes the pack. Returns "" or the reason it was not written.
func save(path: String) -> String:
	var wrong := problem()
	if not wrong.is_empty():
		return wrong
	var listed: Array[Dictionary] = []
	var blobs: Array[PackedByteArray] = []
	for entry: Item in items:
		var packed := entry.bytes.compress(FileAccess.COMPRESSION_ZSTD)
		blobs.append(packed)
		listed.append({"kind": entry.kind, "id": entry.id, "name": entry.name, "version": entry.version, "needs_map": entry.needs_map,
			"size": entry.bytes.size(), "packed": packed.size(), "sha256": entry.hash()})
	var manifest := JSON.stringify({"format": FORMAT, "format_version": FORMAT_VERSION, "id": id, "name": name, "author": author,
		"description": description, "version": version, "items": listed}).to_utf8_buffer()
	if manifest.size() > MAX_MANIFEST_BYTES:
		return "the pack has too much text"
	var stage := path + "." + Ids.generate("stage")
	var file := FileAccess.open(stage, FileAccess.WRITE)
	if file == null:
		return "could not write there: %s" % error_string(FileAccess.get_open_error())
	file.store_buffer(MAGIC.to_ascii_buffer())
	file.store_32(manifest.size())
	file.store_buffer(manifest)
	for blob: PackedByteArray in blobs:
		file.store_buffer(blob)
	var error := file.get_error()
	file.close()
	var errors: Array[String] = []
	if error != OK or ContentPack.open(stage, errors) == null:
		DirAccess.remove_absolute(stage)
		return "could not write the pack%s" % ("" if errors.is_empty() else ": " + errors[0])
	error = FileReplacement.install(stage, path, path + ".bak")
	if error != OK:
		DirAccess.remove_absolute(stage)
		return "could not write the pack: %s" % error_string(error)
	return ""


## Reads a pack without installing anything. Returns null when it is damaged, too large or not a pack
## (the reason goes to [param errors]).
static func open(path: String, errors: Array[String] = []) -> ContentPack:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		errors.append("the file could not be read")
		return null
	var length := file.get_length()
	if length < 12 or length > MAX_FILE_BYTES or file.get_buffer(8) != MAGIC.to_ascii_buffer():
		errors.append("this is not a Frag to Fame content pack")
		return null
	var manifest_size := file.get_32()
	if manifest_size > MAX_MANIFEST_BYTES or manifest_size > length - 12:
		errors.append("the pack is damaged")
		return null
	var json := JSON.new()
	if json.parse(file.get_buffer(manifest_size).get_string_from_utf8()) != OK or not json.data is Dictionary:
		errors.append("the pack is damaged")
		return null
	var data := json.data as Dictionary
	if str(data.get("format", "")) != FORMAT or _whole(data.get("format_version")) != FORMAT_VERSION:
		errors.append("the pack was made for another version of the game")
		return null
	var pack := ContentPack.new()
	pack.id = _text(data, "id")
	pack.name = _text(data, "name")
	pack.author = _text(data, "author")
	pack.description = _text(data, "description")
	pack.version = _whole(data.get("version"))
	var listed: Variant = data.get("items")
	if not listed is Array or (listed as Array).size() > MAX_ITEMS:
		errors.append("the pack is damaged")
		return null
	var total := 0
	for raw: Variant in listed as Array:
		var read: Item = _read_item(raw as Dictionary, file, MAX_TOTAL_BYTES - total) if raw is Dictionary else null
		if read == null:
			errors.append("the pack is damaged: its contents do not match its list")
			return null
		total += read.bytes.size()
		pack.items.append(read)
	if file.get_position() != length:
		errors.append("the pack is damaged: there is more in it than its list says")
		return null
	var wrong := pack.problem()
	if not wrong.is_empty():
		errors.append(wrong)
		return null
	return pack


static func _read_item(raw: Dictionary, file: FileAccess, room: int) -> Item:
	var read := Item.new()
	read.kind = _text(raw, "kind")
	read.id = _text(raw, "id")
	read.name = _text(raw, "name").left(MAX_NAME * 2)
	read.version = maxi(_whole(raw.get("version")), 0)
	read.needs_map = _text(raw, "needs_map")
	var size := _whole(raw.get("size"))
	var packed := _whole(raw.get("packed"))
	if not KINDS.has(read.kind) or size < 1 or size > mini(MAX_ITEM_BYTES[read.kind], room) \
			or packed < 1 or packed > file.get_length() - file.get_position():
		return null
	read.bytes = file.get_buffer(packed).decompress(size, FileAccess.COMPRESSION_ZSTD)
	return read if read.bytes.size() == size and read.hash() == _text(raw, "sha256") else null


static func _text(data: Dictionary, key: String) -> String:
	var value: Variant = data.get(key, "")
	return value as String if value is String else ""


static func _whole(value: Variant) -> int:
	return int(value) if (value is float or value is int) and is_finite(float(value)) and absf(float(value)) < 2.0e9 else -1
