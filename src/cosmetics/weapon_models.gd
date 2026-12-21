class_name WeaponModels
extends RefCounted
## Presentation data for every weapon that has a 3D model: where the model is, how to turn and
## scale it into the game's weapon space, its Coat texture layout and its five Magnet slots.
## Gameplay numbers stay in WeaponCatalog; nothing here affects how a weapon shoots.
##
## Weapon space (what WeaponVisual produces): barrel along -Z with the muzzle at -Z, up +Y, the
## weapon's LEFT side facing -X, centred on the model's bounds, [code]length[/code] metres long.
##
## "rotation" is the Euler rotation (degrees) that brings the raw model into that orientation.
## "coat_size" is the pixel size of the weapon's Coat texture (the size its kit exports).
## "kit" is the folder under authoring/coat_kits. "zones" are the kit's paint-zone masks, shipped
## in assets/weapons/<id>/zones for Coat composition.
## "slots" are the five Magnet slots: side ("left" / "right"), "z" along the weapon (-0.5 muzzle
## … 0.5 butt, as a share of its length), "y" up the weapon (-0.5 … 0.5, share of its height)
## and "size" in metres. tools/build_magnet_slots.gd projects them onto the mesh and stores the
## surface points in data/weapons/magnet_slots.json. Knives have no slots.
##
## Knife entries ("knife": true) are not weapons of their own: they are the looks a player can
## pick for the one knife everyone carries. "name" is the knife's display name. "parts" names
## nodes that move during an inspection (the butterfly knife's handles) and the axis each turns
## about, in the model's own space; each such node sits on its pivot.

const SLOT_COUNT: int = 5
const ASSET_ROOT: String = "res://assets/weapons"
const SLOT_DATA_PATH: String = "res://data/weapons/magnet_slots.json"
const SLOT_FORMAT: String = "f2f.magnet_slots"
const SLOT_FORMAT_VERSION: int = 1

const DATA: Dictionary[StringName, Dictionary] = {
	&"wpn_ak47": {
		"rotation": Vector3(0, 0, 0), "length": 0.88, "kit": "AK-47", "coat_size": Vector2i(1024, 1024),
		"zones": ["01_receiver_and_cover", "02_handguard", "03_stock", "04_grip", "05_magazine", "06_barrel"],
		"slots": [["left", 0.05, 0.3, 0.045], ["left", 0.38, 0.17, 0.05], ["left", -0.17, 0.3, 0.035],
			["right", 0.05, 0.3, 0.045], ["right", 0.38, 0.17, 0.05]],
		"credit": {"title": "AK-47", "author": "", "license": "", "source": ""},
	},
	&"wpn_m4a1": {
		"rotation": Vector3(0, 0, 0), "length": 0.84, "kit": "M4A1", "coat_size": Vector2i(2048, 979),
		"zones": ["01_receiver_and_grip", "02_stock", "03_handguard", "04_magazine", "05_barrel"],
		"slots": [["left", 0.05, 0.2, 0.045], ["left", 0.38, 0.2, 0.045], ["left", -0.2, 0.33, 0.035],
			["right", 0.05, 0.2, 0.045], ["right", 0.38, 0.2, 0.045]],
		"credit": {"title": "M4A1", "author": "", "license": "", "source": ""},
	},
	&"wpn_desert_eagle": {
		"rotation": Vector3(0, 90, 0), "length": 0.27, "kit": "Desert-Eagle", "coat_size": Vector2i(2048, 2048),
		"zones": ["01_slide_and_upper", "02_frame", "03_grip_panels"],
		"slots": [["left", -0.28, 0.33, 0.028], ["left", 0.05, 0.33, 0.028], ["left", 0.27, -0.15, 0.03],
			["right", -0.28, 0.33, 0.028], ["right", 0.27, -0.15, 0.03]],
		"credit": {"title": "Low-Poly Desert Eagle", "author": "TastyTony (https://sketchfab.com/TastyTony)", "license": "CC-BY-4.0",
			"source": "https://sketchfab.com/3d-models/low-poly-desert-eagle-b81da261345f4462b2c4412352162287"},
	},
	&"wpn_g17": {
		"rotation": Vector3(0, 90, 0), "length": 0.2, "kit": "G17", "coat_size": Vector2i(2048, 2048),
		"zones": ["01_slide", "02_frame_and_grip", "03_barrel"],
		"slots": [["left", -0.25, 0.35, 0.024], ["left", 0.12, 0.35, 0.024], ["left", 0.3, -0.2, 0.026],
			["right", -0.25, 0.35, 0.024], ["right", 0.3, -0.2, 0.026]],
		"credit": {"title": "Low-Poly G17", "author": "TastyTony (https://sketchfab.com/TastyTony)", "license": "CC-BY-4.0",
			"source": "https://sketchfab.com/3d-models/low-poly-g17-60efc54ac59e47d18bdff94b2f5144ff"},
	},
	&"wpn_m1911": {
		"rotation": Vector3(0, 90, 0), "length": 0.22, "kit": "M1911", "coat_size": Vector2i(2048, 2048),
		"zones": ["01_slide", "02_frame", "03_grip_panels"],
		"slots": [["left", -0.25, 0.33, 0.024], ["left", 0.1, 0.33, 0.024], ["left", 0.3, -0.12, 0.026],
			["right", -0.25, 0.33, 0.024], ["right", 0.3, -0.12, 0.026]],
		"credit": {"title": "Low-Poly M1911", "author": "TastyTony (https://sketchfab.com/TastyTony)", "license": "CC-BY-4.0",
			"source": "https://sketchfab.com/3d-models/low-poly-m1911-117f542d21954ae0a59afaedadcff338"},
	},
	&"wpn_mk23": {
		"rotation": Vector3(0, 0, 0), "length": 0.42, "kit": "Mk23-SOCOM", "coat_size": Vector2i(2048, 2048),
		# The source file lays the suppressor, a spare aiming module and a loose round beside the pistol.
		"hide": ["round_7", "LAM_old_16", "thread_protector_1"],
		"align": {"suppressor_base_2": "barrel_18", "suppressor_body_3": "barrel_18"},
		"zones": ["01_slide", "02_frame", "03_grip_texture", "04_suppressor", "05_magazine_base", "06_accessory_housings"],
		"slots": [["left", 0.2, 0.3, 0.026], ["left", -0.3, 0.33, 0.024], ["left", 0.38, -0.2, 0.026],
			["right", 0.2, 0.3, 0.026], ["right", -0.3, 0.33, 0.024]],
		"credit": {"title": "Low-Poly Mk23 Mod0", "author": "notcplkerry (https://sketchfab.com/notcplkerry)", "license": "CC-BY-4.0",
			"source": "https://sketchfab.com/3d-models/low-poly-mk23-mod0-9698a59bea1d4504a8ca6f8c79455671"},
	},
	&"wpn_l118a1": {
		"rotation": Vector3(0, 90, 0), "length": 1.18, "kit": "L118A1", "coat_size": Vector2i(2048, 2048),
		"zones": ["01_stock_and_chassis", "02_barrel_and_action", "03_buttplate", "04_magazine", "05_scope_housing"],
		"slots": [["left", -0.08, -0.02, 0.04], ["left", 0.12, -0.08, 0.04], ["left", 0.4, -0.15, 0.05],
			["right", -0.08, -0.02, 0.04], ["right", 0.4, -0.15, 0.05]],
		"credit": {"title": "Low-Poly L118A1", "author": "TastyTony (https://sketchfab.com/TastyTony)", "license": "CC-BY-4.0",
			"source": "https://sketchfab.com/3d-models/low-poly-l118a1-5e2f001d6e6245bcacf2b1e2de8892f4"},
	},
	&"wpn_m24": {
		"rotation": Vector3(0, 180, 0), "length": 1.09, "kit": "M24", "coat_size": Vector2i(2048, 2048),
		"zones": ["01_stock_and_chassis", "02_barrel_and_action", "03_buttplate", "04_bolt_and_stock_hardware"],
		"slots": [["left", -0.12, 0.22, 0.035], ["left", 0.1, 0.15, 0.035], ["left", 0.4, 0.02, 0.05],
			["right", -0.12, 0.22, 0.035], ["right", 0.4, 0.02, 0.05]],
		"credit": {"title": "M24 Low-Poly", "author": "GoldbergR (https://sketchfab.com/GoldbergR)", "license": "CC-BY-4.0",
			"source": "https://sketchfab.com/3d-models/m24-low-poly-1244656c19994cbe9126f2e0bb8dfbbe"},
	},
	&"wpn_sks": {
		"rotation": Vector3(0, 0, 0), "length": 1.02, "kit": "SKS", "coat_size": Vector2i(2048, 2048),
		"zones": ["01_wood_stock", "02_handguard", "03_receiver_and_cover", "04_magazine", "05_barrel"],
		"slots": [["left", -0.15, 0.15, 0.035], ["left", 0.08, 0.12, 0.035], ["left", 0.4, -0.1, 0.05],
			["right", -0.15, 0.15, 0.035], ["right", 0.4, -0.1, 0.05]],
		"credit": {"title": "Russian SKS", "author": "raveenpath45 (https://sketchfab.com/raveenpath45)", "license": "CC-BY-4.0",
			"source": "https://sketchfab.com/3d-models/russian-sks-2f44bffbd75a4b359fe1d2538b5d6d10"},
	},
	&"wpn_m14_ebr": {
		"rotation": Vector3(0, 0, 0), "length": 1.0, "kit": "M14-EBR", "coat_size": Vector2i(4096, 4096),
		"zones": ["01_receiver_and_rail", "02_handguard_panel", "03_grips", "04_magazine", "05_barrel", "06_stock_assembly", "07_scope_housing"],
		"slots": [["left", -0.16, 0.1, 0.035], ["left", 0.0, 0.05, 0.035], ["left", 0.09, -0.25, 0.035],
			["right", -0.16, 0.1, 0.035], ["right", 0.0, 0.05, 0.035]],
		"credit": {"title": "M14 EBR", "author": "3dartist63 (https://sketchfab.com/3dartist63)", "license": "CC-BY-4.0",
			"source": "https://sketchfab.com/3d-models/m14-ebr-4d3b43b49c69441881cc565fb341bcb1"},
	},
	# Knife models: looks for the one knife every player carries ([constant EquipmentCatalog.KNIFE]).
	# Made by tools/import_knife_assets.py; the blade points along -X in the source, so all turn
	# the same way. Knives take Coats but no Magnets ("slots" is empty).
	&"knf_combat": {
		"knife": true, "name": "Combat Knife", "rotation": Vector3(0, -90, 0), "length": 0.29, "kit": "Combat",
		"coat_size": Vector2i(2048, 2048), "zones": ["01_blade", "02_grip", "03_guard_and_pommel"], "slots": [],
		"credit": {"title": "Low Poly Knife Collection", "author": "BUttERflY_Bee (https://sketchfab.com/BUttERflY_Bee)", "license": "CC-BY-4.0",
			"source": "https://sketchfab.com/3d-models/low-poly-knife-collection-000c0c7c9ee740a28469e3c393ae133d"},
	},
	&"knf_bayonet": {
		"knife": true, "name": "Bayonet", "rotation": Vector3(0, -90, 0), "length": 0.31, "kit": "Bayonet",
		"coat_size": Vector2i(2048, 2048), "zones": ["01_blade", "02_grip", "03_guard_and_pommel"], "slots": [],
		"credit": {"title": "Low Poly Knife Collection", "author": "BUttERflY_Bee (https://sketchfab.com/BUttERflY_Bee)", "license": "CC-BY-4.0",
			"source": "https://sketchfab.com/3d-models/low-poly-knife-collection-000c0c7c9ee740a28469e3c393ae133d"},
	},
	&"knf_butterfly": {
		"knife": true, "name": "Butterfly Knife", "rotation": Vector3(0, -90, 0), "length": 0.23, "kit": "Butterfly",
		"coat_size": Vector2i(2048, 2048), "zones": ["01_blade", "02_handles", "03_hardware"], "slots": [],
		"parts": {"handle_a": Vector3(0, 0, 1), "handle_b": Vector3(0, 0, 1)},
		"credit": {"title": "Low Poly Knife Collection", "author": "BUttERflY_Bee (https://sketchfab.com/BUttERflY_Bee)", "license": "CC-BY-4.0",
			"source": "https://sketchfab.com/3d-models/low-poly-knife-collection-000c0c7c9ee740a28469e3c393ae133d"},
	},
	&"knf_karambit": {
		"knife": true, "name": "Karambit", "rotation": Vector3(0, -90, 0), "length": 0.2, "kit": "Karambit",
		"coat_size": Vector2i(2048, 2048), "zones": ["01_blade", "02_handle", "03_finger_ring"], "slots": [],
		"credit": {"title": "Low Poly Knife Collection", "author": "BUttERflY_Bee (https://sketchfab.com/BUttERflY_Bee)", "license": "CC-BY-4.0",
			"source": "https://sketchfab.com/3d-models/low-poly-knife-collection-000c0c7c9ee740a28469e3c393ae133d"},
	},
	&"knf_nomad": {
		"knife": true, "name": "Nomad Knife", "rotation": Vector3(0, -90, 0), "length": 0.25, "kit": "Nomad",
		"coat_size": Vector2i(2048, 2048), "zones": ["01_blade", "02_handle", "03_bolsters"], "slots": [],
		"credit": {"title": "Low Poly Knife Collection", "author": "BUttERflY_Bee (https://sketchfab.com/BUttERflY_Bee)", "license": "CC-BY-4.0",
			"source": "https://sketchfab.com/3d-models/low-poly-knife-collection-000c0c7c9ee740a28469e3c393ae133d"},
	},
	&"knf_skeleton": {
		"knife": true, "name": "Skeleton Knife", "rotation": Vector3(0, -90, 0), "length": 0.24, "kit": "Skeleton",
		"coat_size": Vector2i(2048, 2048), "zones": ["01_blade", "02_cord_wrap", "03_frame"], "slots": [],
		"credit": {"title": "Low Poly Knife Collection", "author": "BUttERflY_Bee (https://sketchfab.com/BUttERflY_Bee)", "license": "CC-BY-4.0",
			"source": "https://sketchfab.com/3d-models/low-poly-knife-collection-000c0c7c9ee740a28469e3c393ae133d"},
	},
	&"knf_t_dagger": {
		"knife": true, "name": "T-Handle Dagger", "rotation": Vector3(0, -90, 0), "length": 0.17, "kit": "T-Dagger",
		"coat_size": Vector2i(2048, 2048), "zones": ["01_blade", "02_handle"], "slots": [],
		"credit": {"title": "Low Poly Knife Collection", "author": "BUttERflY_Bee (https://sketchfab.com/BUttERflY_Bee)", "license": "CC-BY-4.0",
			"source": "https://sketchfab.com/3d-models/low-poly-knife-collection-000c0c7c9ee740a28469e3c393ae133d"},
	},
}

## The knife looks in the order the Armoury lists them, and the one a new player carries.
const KNIVES: Array[StringName] = [&"knf_combat", &"knf_bayonet", &"knf_butterfly", &"knf_karambit", &"knf_nomad",
	&"knf_skeleton", &"knf_t_dagger"]
const DEFAULT_KNIFE: StringName = &"knf_combat"

## Where the hands hold each gun: the palm's contact point in weapon space (metres), measured from
## side-on renders of the models. "right" is the firing grip; "left" the support hand on the
## handguard, rake of the knuckles and grip strength (pistols: none, the support hand cups the firing hand, see [constant PISTOL_SUPPORT]).
const GRIPS: Dictionary[StringName, Dictionary] = {
	&"wpn_ak47": {"right": Vector3(-0.014, 0.002, 0.184), "rake": -0.13, "curl": 0.91, "thumb": 0.7, "left": Vector3(0, 0.085, -0.11)},
	&"wpn_m4a1": {"right": Vector3(-0.014, -0.018, 0.144), "rake": -0.16, "curl": 0.91, "thumb": 0.69, "left": Vector3(0, 0.08, -0.12)},
	&"wpn_desert_eagle": {"right": Vector3(-0.003, -0.022, 0.083), "rake": 0.02, "curl": 0.87, "thumb": 0.64},
	&"wpn_g17": {"right": Vector3(-0.004, -0.02, 0.071), "rake": -0.03, "curl": 0.9, "thumb": 0.67},
	&"wpn_m1911": {"right": Vector3(-0.003, -0.013, 0.079), "rake": -0.03, "curl": 0.86, "thumb": 0.65},
	&"wpn_mk23": {"right": Vector3(-0.004, -0.022, 0.164), "rake": -0.02, "curl": 0.87, "thumb": 0.65},
	&"wpn_l118a1": {"right": Vector3(-0.023, -0.032, 0.282), "rake": -0.18, "curl": 0.86, "thumb": 0.64, "left": Vector3(0, 0.01, 0.047)},
	&"wpn_m24": {"right": Vector3(-0.018, -0.002, 0.302), "rake": -0.35, "curl": 0.8, "thumb": 0.61, "left": Vector3(-0.012, 0.03, 0.01)},
	&"wpn_sks": {"right": Vector3(-0.018, 0.011, 0.311), "rake": -0.79, "curl": 0.79, "thumb": 0.6, "left": Vector3(-0.01, 0.035, -0.03)},
	&"wpn_m14_ebr": {"right": Vector3(-0.017, -0.053, 0.272), "rake": -0.15, "curl": 0.91, "thumb": 0.69, "left": Vector3(0, 0.03, -0.014)},
}
## Where the firing hand closes on an item with no grip data, as a share of its length from the
## centre toward the back.
const KNIFE_GRIP_SHARE: float = 0.36
## The support hand of a two-handed pistol grip, from the firing grip (weapon space, metres): it
## wraps the firing hand from below and the left.
const PISTOL_SUPPORT := Vector3(-0.021, -0.012, -0.02)
## How far a pistol's firing hand closes in from its grip point toward the support hand (weapon
## space, metres), so the two hands meet around the grip.
const PISTOL_FIRING_SHIFT := Vector3(-0.008, 0, 0)

## How the hands are turned on their grips, in weapon space: [wrist-to-knuckles direction, palm
## direction]. Firing hand: palm against the grip's right side, knuckles forward and a little up.
## Support hand on a handguard: palm up under it, fingers wrapping up its right side. Support hand
## on a pistol: palm cupping the firing hand from the left.
const RIGHT_GRIP_FRAME: Array[Vector3] = [Vector3(0, 0.3, -1), Vector3(-1, 0, 0)]
const LEFT_HANDGUARD_FRAME: Array[Vector3] = [Vector3(0.72, 0.34, -0.62), Vector3(-0.3, 0.94, 0.04)]
const LEFT_PISTOL_FRAME: Array[Vector3] = [Vector3(0.2, -0.2, -1), Vector3(1, 0.3, 0)]

## How the fist holds each knife (knife space: blade toward -Z, spine up): "grip" is the middle of
## the closed fist (metres, measured from side-on renders of each model), "knuckles" and "palm"
## turn the hand as in [constant RIGHT_GRIP_FRAME]. The straight knives sit in a hammer grip:
## palm on the handle's right side, thumb toward the blade, the handle across the palm on the
## slant from the heel of the hand to the first knuckle. The karambit has the index finger through
## its ring and the blade curving out below the little finger. The T-handle dagger is a push
## dagger: crossbar across the palm, blade out between the middle fingers.
const KNIFE_GRIPS: Dictionary[StringName, Dictionary] = {
	&"knf_combat": {"grip": Vector3(0, 0.003, 0.09), "knuckles": HAMMER_KNUCKLES, "palm": Vector3(-1, 0, 0)},
	&"knf_bayonet": {"grip": Vector3(0, 0.005, 0.085), "knuckles": HAMMER_KNUCKLES, "palm": Vector3(-1, 0, 0)},
	&"knf_butterfly": {"grip": Vector3(0, 0.009, 0.048), "knuckles": HAMMER_KNUCKLES, "palm": Vector3(-1, 0, 0)},
	&"knf_karambit": {"grip": Vector3(0, 0.032, 0.042), "knuckles": Vector3(0, -1, -0.6), "palm": Vector3(1, 0, 0)},
	&"knf_nomad": {"grip": Vector3(0, 0.005, 0.062), "knuckles": HAMMER_KNUCKLES, "palm": Vector3(-1, 0, 0)},
	&"knf_skeleton": {"grip": Vector3(0, 0.0, 0.068), "knuckles": HAMMER_KNUCKLES, "palm": Vector3(-1, 0, 0)},
	&"knf_t_dagger": {"grip": Vector3(0, 0.0, 0.062), "knuckles": Vector3(0, -0.35, -1), "palm": Vector3(-1, 0, 0)},
}
## Wrist to knuckles in a hammer grip on a knife: toward the edge, slanted toward the blade.
const HAMMER_KNUCKLES := Vector3(0, -0.82, -0.57)
## Where the hand closes from a knife's grip, in the hand frame (x knuckles, y out of the palm,
## z thumb): a little further toward the palm, so the handle sits in the fingers rather than on
## their tips.
const KNIFE_SEAT := Vector3(0, 0.016, 0)

static var _slot_cache: Dictionary = {}


## Utility bodies start at the base. Grip centres and curls are fitted to the
## barrel or bottle, below the lever, neck and safety ring.
const UTILITY_GRIPS := {
	EquipmentCatalog.FRAG: [Vector3(-0.008, 0.043, 0.01), [0.82, 0.74, 0.8, 0.94, 0.68]],
	EquipmentCatalog.FLASH: [Vector3(-0.013, 0.05, 0.011), [0.87, 0.91, 0.89, 0.84, 0.68]],
	EquipmentCatalog.SMOKE: [Vector3(-0.011, 0.053, 0.01), [0.84, 0.85, 0.85, 0.82, 0.69]],
	EquipmentCatalog.FIRE: [Vector3(-0.01, 0.046, 0.009), [0.86, 0.8, 0.82, 0.82, 0.7]],
}


static func utility_curls(id: StringName, open: float) -> Dictionary:
	var amounts: Array = UTILITY_GRIPS[id][1]
	var result := {}
	var i := 0
	for digit: String in ["Index", "Middle", "Ring", "Little", "Thumb"]:
		result[digit] = lerpf(amounts[i], 0.08, open)
		i += 1
	return result


## Individual fingers wrap progressively lower along the backstrap. Action-specific
## overrides (release, magazine changes and spins) take priority.
static func seat_fingers(id: StringName, curls: Dictionary[StringName, Dictionary]) -> void:
	if not GRIPS.has(id):
		return
	var grip := GRIPS[id]
	var bend: float = grip["curl"]
	var fingers: Dictionary = curls.get(&"Right", {})
	fingers.merge({"Index": 0.29, "Middle": bend, "Ring": bend + 0.03,
		"Little": bend + 0.05, "Thumb": grip["thumb"]})
	curls[&"Right"] = fingers


## Where each hand closes to hold [param model_id] (weapon space, metres; [param size] is the
## model's size from [WeaponVisual]): &"Right" always for a modelled item, &"Left" for guns.
## Knives and items without grip data are held in the right hand at the handle. The retargeter
## fits each rig's own hand around these points ([member CharacterRetargeter.reach]).
static func hand_points(model_id: StringName, size: Vector3) -> Dictionary[StringName, Vector3]:
	var points: Dictionary[StringName, Vector3] = {}
	var grips: Dictionary = GRIPS.get(model_id, {})
	var right := Vector3(0, 0, size.z * KNIFE_GRIP_SHARE)
	if UTILITY_GRIPS.has(model_id):
		right = UTILITY_GRIPS[model_id][0]
	elif KNIFE_GRIPS.has(model_id):
		var hold := knife_hold(model_id)
		right = hold.origin + hold.basis * KNIFE_SEAT
	elif grips.has("right"):
		right = grips["right"] as Vector3
	points[&"Right"] = right
	if grips.has("left"):
		points[&"Left"] = grips["left"] as Vector3
	elif not grips.is_empty():
		points[&"Left"] = right + PISTOL_SUPPORT
		points[&"Right"] = right + PISTOL_FIRING_SHIFT
	return points


## How each hand in [method hand_points] is turned (weapon space): Basis x = wrist to knuckles,
## y = out of the palm (see [member CharacterRetargeter.hand_frames]).
static func hand_frames(model_id: StringName) -> Dictionary[StringName, Basis]:
	var frames: Dictionary[StringName, Basis] = {}
	frames[&"Right"] = _frame_basis(RIGHT_GRIP_FRAME)
	if UTILITY_GRIPS.has(model_id):
		frames[&"Right"] = hand_basis(Vector3(0, 0.04, -1), Vector3.LEFT)
	elif KNIFE_GRIPS.has(model_id):
		frames[&"Right"] = knife_hold(model_id).basis
	var grips: Dictionary = GRIPS.get(model_id, {})
	if grips.has("right"):
		frames[&"Right"] = hand_basis(Vector3(0, float(grips["rake"]), -1), Vector3.LEFT)
	if grips.has("left"):
		frames[&"Left"] = _frame_basis(LEFT_HANDGUARD_FRAME)
	elif not grips.is_empty():
		frames[&"Left"] = _frame_basis(LEFT_PISTOL_FRAME)
	return frames


static func _frame_basis(frame: Array[Vector3]) -> Basis:
	return hand_basis(frame[0], frame[1])


## A hand frame (see [member CharacterRetargeter.hand_frames]) from the wrist-to-knuckles
## direction and roughly where the palm faces.
static func hand_basis(knuckles: Vector3, palm_direction: Vector3) -> Basis:
	var forward := knuckles.normalized()
	var palm := (palm_direction - forward * palm_direction.dot(forward)).normalized()
	return Basis(forward, palm, forward.cross(palm))


## The fist holding knife [param model_id], in knife space: origin at the middle of the closed
## fist, basis the hand frame (see [constant KNIFE_GRIPS]). Identity for anything else.
static func knife_hold(model_id: StringName) -> Transform3D:
	if not KNIFE_GRIPS.has(model_id):
		return Transform3D.IDENTITY
	var grip: Dictionary = KNIFE_GRIPS[model_id]
	return Transform3D(hand_basis(grip["knuckles"] as Vector3, grip["palm"] as Vector3), grip["grip"] as Vector3)


## Where knife [param model_id] goes for a fist [param fist] (origin the middle of the fist, basis
## the hand frame, in the parent's space): each knife sits in the fist its own way.
static func knife_in_fist(model_id: StringName, fist: Transform3D) -> Transform3D:
	return fist * knife_hold(model_id).affine_inverse()


## The modelled guns (knife looks are listed by [constant KNIVES]).
static func ids() -> Array[StringName]:
	var list: Array[StringName] = []
	for id: StringName in DATA:
		if not is_knife(id):
			list.append(id)
	return list


## Every model a player can customise: the guns, then the knife looks.
static func all_ids() -> Array[StringName]:
	var list := ids()
	list.append_array(KNIVES)
	return list


static func has_model(weapon_id: StringName) -> bool:
	return DATA.has(weapon_id)


static func info(weapon_id: StringName) -> Dictionary:
	return DATA.get(weapon_id, {})


## True for a knife look (see [constant KNIVES]).
static func is_knife(model_id: StringName) -> bool:
	return bool(info(model_id).get("knife", false))


## The name players see: a knife's own name, or the weapon's.
static func display_name(model_id: StringName) -> String:
	if info(model_id).has("name"):
		return str(info(model_id)["name"])
	var definition := WeaponCatalog.get_definition(model_id) if WeaponCatalog.has(model_id) else null
	return definition.display_name if definition != null else String(model_id)


## True when the model takes Magnets (every gun; no knife).
static func has_slots(model_id: StringName) -> bool:
	return not (info(model_id).get("slots", []) as Array).is_empty()


## Moving parts: node name -> the axis it turns about (empty for one-piece models).
static func parts(model_id: StringName) -> Dictionary:
	return info(model_id).get("parts", {})


static func model_path(weapon_id: StringName) -> String:
	return "%s/%s/model.glb" % [ASSET_ROOT, weapon_id]


static func coat_size(weapon_id: StringName) -> Vector2i:
	return info(weapon_id).get("coat_size", Vector2i.ZERO)


## Paint-zone mask paths of the weapon's Coat kit, in kit order.
static func zone_paths(weapon_id: StringName) -> Array[String]:
	var list: Array[String] = []
	for zone: String in info(weapon_id).get("zones", []):
		list.append("%s/%s/zones/%s.png" % [ASSET_ROOT, weapon_id, zone])
	return list


## Readable zone names ("Receiver and cover"), in kit order.
static func zone_names(weapon_id: StringName) -> Array[String]:
	var list: Array[String] = []
	for zone: String in info(weapon_id).get("zones", []):
		list.append(zone.substr(3).replace("_", " ").capitalize())
	return list


## The authored slot layout: [{"side", "z", "y", "size"}] (always five).
static func slot_specs(weapon_id: StringName) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for spec: Array in info(weapon_id).get("slots", []):
		list.append({"side": spec[0], "z": float(spec[1]), "y": float(spec[2]), "size": float(spec[3])})
	return list


## The slots projected onto the mesh, in weapon space: [{"position", "normal", "size", "uv"}].
## "uv" is the Coat texture coordinate under the slot (which part of a Coat a Magnet sits on).
## Empty until tools/build_magnet_slots.gd has been run for the weapon.
static func slots(weapon_id: StringName) -> Array[Dictionary]:
	if _slot_cache.is_empty():
		_load_slots()
	var list: Array[Dictionary] = []
	list.assign(_slot_cache.get(String(weapon_id), []))
	return list


static func _load_slots() -> void:
	_slot_cache = {"_loaded": []}
	if not FileAccess.file_exists(SLOT_DATA_PATH):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(SLOT_DATA_PATH)) != OK or not json.data is Dictionary:
		return
	var data := json.data as Dictionary
	if data.get("format") != SLOT_FORMAT or int(data.get("format_version", 0)) != SLOT_FORMAT_VERSION:
		return
	var weapons := data.get("weapons", {}) as Dictionary
	for weapon_id: String in weapons:
		var list: Array[Dictionary] = []
		for raw: Dictionary in weapons[weapon_id] as Array:
			var p := raw["position"] as Array
			var n := raw["normal"] as Array
			var uv := raw.get("uv", [0.0, 0.0]) as Array
			list.append({"position": Vector3(p[0], p[1], p[2]), "normal": Vector3(n[0], n[1], n[2]), "size": float(raw["size"]),
				"uv": Vector2(uv[0], uv[1])})
		_slot_cache[weapon_id] = list
