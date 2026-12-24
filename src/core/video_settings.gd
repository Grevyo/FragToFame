class_name VideoSettings
extends RefCounted
## The player's graphics options for matches, kept in user://fps_video.cfg: chosen in Settings or in a match's pause
## menu ([GraphicsOptions]) and put to work by the match (fps_graphics.gd).

const FILE: String = "user://fps_video.cfg"
## Settings saved before this version kept softer image options; they are reset once.
const SETTINGS_VERSION: int = 4
## Options a settings file older than [constant SETTINGS_VERSION] does not keep.
const RESET_OPTIONS: Array[String] = ["aa", "distance", "ink", "display"]
const DEFAULTS: Dictionary = {"aa": 5, "distance": 0, "exposure": 110, "shadow": 1, "players": 1,
	"display": 0, "ink": 3, "ao": 1, "bounce": 1, "sun": 2, "scale": 0, "limit": 0}
## What each quality level sets; everything else (brightness, outlines…) is the player's taste.
const QUALITY: Array[Dictionary] = [
	{"aa": 1, "ao": 0, "bounce": 0, "sun": 0, "scale": 2},
	{"aa": 2, "ao": 1, "bounce": 0, "sun": 1, "scale": 0},
	{"aa": 5, "ao": 1, "bounce": 1, "sun": 2, "scale": 0},
]
const QUALITY_NAMES: Array[String] = ["Low (fastest)", "Medium", "High", "Custom"]
## Brightness is a percentage between these.
const EXPOSURE: Vector2i = Vector2i(80, 145)
## Every other option: [key, title, choices].
const CHOICES: Array[Array] = [
	["scale", "Render resolution", ["100%", "85%", "75%", "67%", "50%"]],
	["limit", "Frame limit", ["VSync", "Unlimited", "60", "120", "144", "240"]],
	["display", "Display", ["Same as menus", "Fullscreen in matches"]],
	["aa", "Anti-aliasing", ["Off", "FXAA (soft)", "MSAA 2×", "MSAA 4× + SMAA", "TAA (soft)", "MSAA 4× (native)"]],
	["distance", "Distant textures", ["Extra sharp", "Sharp", "Smooth"]],
	["sun", "Shadow quality", ["Low", "Medium", "High"]],
	["shadow", "Shadow detail", ["Map lighting", "Lift shadows", "Extra fill"]],
	["players", "Player contrast", ["Standard", "Enhanced", "High"]],
	["ink", "Ink outlines", ["Off", "Distance fade", "Full", "Fine ink"]],
	["ao", "Ambient occlusion", ["Off", "Soft", "Strong"]],
	["bounce", "Global illumination", ["Off", "On"]],
]


## The saved options, or what suits this computer when there are none.
static func read(path: String = FILE) -> Dictionary:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return first_options(RenderingServer.get_video_adapter_type())
	var options := DEFAULTS.duplicate()
	var current := int(config.get_value("video", "version", 1)) >= SETTINGS_VERSION
	for key: String in options:
		var value: Variant = config.get_value("video", key, options[key])
		if value is int and (current or key not in RESET_OPTIONS):
			options[key] = value
	for choice: Array in CHOICES:
		options[choice[0]] = clampi(int(options[choice[0]]), 0, (choice[2] as Array).size() - 1)
	options["exposure"] = clampi(int(options["exposure"]), EXPOSURE.x, EXPOSURE.y)
	return options


static func write(options: Dictionary, path: String = FILE) -> Error:
	var config := ConfigFile.new()
	config.set_value("video", "version", SETTINGS_VERSION)
	for key: String in options:
		config.set_value("video", key, options[key])
	return config.save(path)


## What a player who has never opened the menu gets: everything on, except on graphics built into
## the processor, which start on Low.
static func first_options(adapter: RenderingDevice.DeviceType) -> Dictionary:
	var first := DEFAULTS.duplicate()
	if adapter in [RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, RenderingDevice.DEVICE_TYPE_CPU]:
		first.merge(QUALITY[0], true)
	return first


## The quality level the options add up to, or [code]QUALITY.size()[/code] for a mix of their own.
static func quality_of(chosen: Dictionary) -> int:
	for level: int in QUALITY.size():
		if QUALITY[level].keys().all(func(key: String) -> bool: return chosen[key] == QUALITY[level][key]):
			return level
	return QUALITY.size()
