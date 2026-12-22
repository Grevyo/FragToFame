class_name SurfaceCache
extends RefCounted
## Keeps the surfaces [MapMaterials] paints on disk, so each is painted once per computer and not
## once per start. Files live in a folder named after the painter's own code: change the painter
## and everything is painted afresh, with no version number to remember. Losing the folder, or a
## damaged file, costs only the time to paint again.

const ROOT: String = "user://cache/surfaces"
const PAINTER: String = "res://src/maps/map_materials.gd"

static var _folder: String = ""


## The pictures kept for [param id], or [] when there are none (or they do not read back whole).
static func read(id: String) -> Array[Image]:
	var images: Array[Image] = []
	var path := _path(id)
	if not FileAccess.file_exists(path):
		return images
	var file := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return images
	for index: int in file.get_8():
		var size := file.get_16()
		var format := file.get_8() as Image.Format
		var data := file.get_buffer(file.get_32())
		if size != MapMaterials.TEXTURE_SIZE or format not in [Image.FORMAT_RGB8, Image.FORMAT_RGBA8] \
				or data.size() != Image.create_empty(size, size, true, format).get_data_size():
			return [] as Array[Image]
		images.append(Image.create_from_data(size, size, true, format, data))
	return images


static func write(id: String, images: Array[Image]) -> void:
	# Written aside and renamed, so another copy of the game never reads half a file.
	var stage := "%s.%d.tmp" % [_path(id), OS.get_process_id()]
	var file := FileAccess.open_compressed(stage, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return
	file.store_8(images.size())
	for image: Image in images:
		var data := image.get_data()
		file.store_16(image.get_width())
		file.store_8(image.get_format())
		file.store_32(data.size())
		file.store_buffer(data)
	file.close()
	if DirAccess.rename_absolute(stage, _path(id)) != OK:
		DirAccess.remove_absolute(stage)


## Finds (or starts) the folder for this version of the painter and clears away older ones. Call
## on the main thread before reading or writing from others.
static func open() -> void:
	if not _folder.is_empty():
		return
	# An exported game holds the compiled script instead of its source.
	var code := FileAccess.get_file_as_bytes(PAINTER if FileAccess.file_exists(PAINTER) else PAINTER + "c")
	var key := "%s-%s" % [Engine.get_version_info()["hash"], code.hex_encode().md5_text()]
	_folder = ROOT.path_join(key.right(48))
	if DirAccess.dir_exists_absolute(_folder):
		return
	DirAccess.make_dir_recursive_absolute(_folder)
	for old: String in DirAccess.get_directories_at(ROOT):
		if old == _folder.get_file():
			continue
		for file_name: String in DirAccess.get_files_at(ROOT.path_join(old)):
			DirAccess.remove_absolute(ROOT.path_join(old).path_join(file_name))
		DirAccess.remove_absolute(ROOT.path_join(old))


static func _path(id: String) -> String:
	return _folder.path_join(id + ".bin")
