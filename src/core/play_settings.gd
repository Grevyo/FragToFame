class_name PlaySettings
extends RefCounted
## How the game feels in the player's hands: mouse, view, crosshair and window, saved to
## user://profile/play_settings.json ([constant FORMAT] v1). A missing or unreadable file gives the defaults.
## Personal settings only: nothing in a career ever changes them.

const DEFAULT_PATH: String = "user://profile/play_settings.json"
const FORMAT: String = "f2f.play_settings"
const FORMAT_VERSION: int = 1

const SENSITIVITY: StringName = &"sensitivity"
const INVERT: StringName = &"invert_y"
const VIEW: StringName = &"field_of_view"
const COLOUR: StringName = &"crosshair_colour"
const LENGTH: StringName = &"crosshair_length"
const THICKNESS: StringName = &"crosshair_thickness"
const GAP: StringName = &"crosshair_gap"
const OPACITY: StringName = &"crosshair_opacity"
const MOVES: StringName = &"crosshair_moves"
const DOT: StringName = &"crosshair_dot"
const OUTLINE: StringName = &"crosshair_outline"
const WINDOW: StringName = &"window"
## How large everything on the screen is drawn, in percent.
const SIZE: StringName = &"interface_size"
## Whether an opened career begins in the room, with its interface on the computer there.
const ROOM: StringName = &"begin_in_room"

## Setting → [default, lowest, highest].
const RANGES: Dictionary[StringName, Array] = {
	SENSITIVITY: [5.73, 0.1, 20.0], INVERT: [0, 0, 1], VIEW: [90, 70, 100],
	COLOUR: [0, 0, 6], LENGTH: [8, 0, 30], THICKNESS: [2, 1, 8], GAP: [4, 0, 20], OPACITY: [95, 20, 100], MOVES: [1, 0, 1], DOT: [0, 0, 1], OUTLINE: [0, 0, 1],
	WINDOW: [0, 0, 2], SIZE: [100, 80, 120], ROOM: [1, 0, 1],
}
const AIMING: Array[StringName] = [SENSITIVITY, INVERT, VIEW]
const CROSSHAIR: Array[StringName] = [COLOUR, LENGTH, THICKNESS, GAP, OPACITY, MOVES, DOT, OUTLINE]
const COLOURS: Array[Color] = [Color(0.6, 1.0, 0.75), Color("ffffff"), Color("ffe14a"), Color("ff5a5a"), Color("4ae3ff"), Color("ff6be8"), Color("55ff4a")]
const COLOUR_NAMES: Array[String] = ["Mint", "White", "Yellow", "Red", "Cyan", "Pink", "Green"]
const WINDOWS: Array[Window.Mode] = [Window.MODE_WINDOWED, Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
const WINDOW_NAMES: Array[String] = ["Window", "Fullscreen", "Exclusive fullscreen"]
## Degrees the view turns for one count of the mouse at a sensitivity of 1.
const DEGREES_PER_COUNT: float = 0.022

static var file_path: String = DEFAULT_PATH
static var _loaded: bool = false
static var _values: Dictionary[StringName, float] = {}


static func value(id: StringName) -> float:
	_ensure_loaded()
	return _values[id]


static func is_on(id: StringName) -> bool:
	return value(id) >= 0.5


## Sets and saves one setting, kept within its range.
static func put(id: StringName, to: float) -> Error:
	if not RANGES.has(id) or not is_finite(to):
		return ERR_INVALID_PARAMETER
	_ensure_loaded()
	_values[id] = clampf(to, float(RANGES[id][1]), float(RANGES[id][2]))
	return _save()


static func restore(ids: Array[StringName]) -> Error:
	_ensure_loaded()
	for id: StringName in ids:
		_values[id] = float(RANGES[id][0])
	return _save()


## How far the view turns, in radians, for a mouse movement in counts.
static func turn(counts: Vector2) -> Vector2:
	var each := deg_to_rad(DEGREES_PER_COUNT) * value(SENSITIVITY)
	return Vector2(counts.x * each, counts.y * each * (-1.0 if is_on(INVERT) else 1.0))


## Centimetres of mouse movement for a full turn with a mouse of [param dpi].
static func centimetres_per_turn(dpi: int) -> float:
	return 360.0 / (DEGREES_PER_COUNT * value(SENSITIVITY)) / float(dpi) * 2.54


static func crosshair_colour() -> Color:
	return Color(COLOURS[int(value(COLOUR))], value(OPACITY) / 100.0)


## Puts the game's window the way the player wants it. At start-up ([param starting]) a plain window is left as it is.
static func apply_size(window: Window) -> void:
	window.content_scale_factor = value(SIZE) / 100.0


static func apply_window(window: Window, starting: bool = false) -> void:
	var mode := WINDOWS[int(value(WINDOW))]
	if DisplayServer.get_name() == "headless" or (starting and mode == Window.MODE_WINDOWED) or window.mode == mode:
		return
	window.mode = mode


## Forgets the loaded values and reads the file again (tests point [member file_path] elsewhere).
static func reread() -> void:
	_loaded = false
	_ensure_loaded()


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	for id: StringName in RANGES:
		_values[id] = float(RANGES[id][0])
	if not FileAccess.file_exists(file_path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(file_path))
	if not parsed is Dictionary or str((parsed as Dictionary).get("format", "")) != FORMAT:
		return
	var saved: Variant = (parsed as Dictionary).get("values", {})
	if not saved is Dictionary:
		return
	for id: StringName in RANGES:
		var found: Variant = (saved as Dictionary).get(String(id))
		if found is float and is_finite(found as float):
			_values[id] = clampf(found as float, float(RANGES[id][1]), float(RANGES[id][2]))


static func _save() -> Error:
	DirAccess.make_dir_recursive_absolute(file_path.get_base_dir())
	var file := FileAccess.open(file_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify({"format": FORMAT, "format_version": FORMAT_VERSION, "values": _values}, "\t"))
	file.close()
	return OK
