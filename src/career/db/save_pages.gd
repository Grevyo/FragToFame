class_name SavePages
extends RefCounted
## Exact copies of a career for friends who play in it: the save file as bytes, and what changed in it
## since the last time, page by page. A day in the world touches a small part of the file, so only that
## part has to travel.

const PAGE: int = 4096
## Nothing larger is unpacked (a broken or hostile message).
const LARGEST: int = 1 << 30


## The whole save as bytes (everything still in the journal is written to the file first); empty when it
## cannot be read now.
static func image(db: CareerDatabase) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(db.path) if db.settle() else PackedByteArray()


static func fingerprint(bytes: PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	if not bytes.is_empty():
		context.update(bytes)
	return context.finish().hex_encode()


## What turns [param before] into [param after]: {size, pages, data, raw}. An empty [param before] gives all.
static func changes(before: PackedByteArray, after: PackedByteArray) -> Dictionary:
	var pages := PackedInt32Array()
	var data := PackedByteArray()
	if before.is_empty():
		data = after
	else:
		@warning_ignore("integer_division")
		var count := (after.size() + PAGE - 1) / PAGE
		for index: int in count:
			var page := after.slice(index * PAGE, (index + 1) * PAGE)
			if before.slice(index * PAGE, (index + 1) * PAGE) != page:
				pages.append(index)
				data.append_array(page)
	return {"size": after.size(), "all": before.is_empty(), "pages": pages, "raw": data.size(),
		"data": data.compress(FileAccess.COMPRESSION_ZSTD) if not data.is_empty() else data}


## [param before] with [param change] made to it; empty when the change does not fit.
static func apply(before: PackedByteArray, change: Dictionary) -> PackedByteArray:
	var size := int(change.get("size", 0))
	var raw := int(change.get("raw", 0))
	var packed: Variant = change.get("data")
	var list: Variant = change.get("pages")
	if size <= 0 or size > LARGEST or raw < 0 or raw > LARGEST or not packed is PackedByteArray or not list is PackedInt32Array:
		return PackedByteArray()
	var data := (packed as PackedByteArray).decompress(raw, FileAccess.COMPRESSION_ZSTD) if raw > 0 else PackedByteArray()
	if data.size() != raw:
		return PackedByteArray()
	if bool(change.get("all", false)):
		return data if size == raw else PackedByteArray()
	var after := before.duplicate()
	after.resize(size)
	var pages := list as PackedInt32Array
	var parts: Array[PackedByteArray] = []
	var done := 0
	var at := 0
	for index: int in pages:
		var start := index * PAGE
		if start < done or start >= size:
			return PackedByteArray()
		var length := mini(PAGE, size - start)
		parts.append(after.slice(done, start))
		parts.append(data.slice(at, at + length))
		done = start + length
		at += length
	parts.append(after.slice(done, size))
	if at != raw:
		return PackedByteArray()
	var whole := PackedByteArray()
	for part: PackedByteArray in parts:
		whole.append_array(part)
	return whole
