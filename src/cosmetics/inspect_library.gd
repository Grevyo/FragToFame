class_name InspectLibrary
extends RefCounted
## Weapon inspections as data: each is a short choreography of poses the viewmodel moves
## through when the player presses Inspect. Presentation only.
##
## A pose key is {"t": 0..1 share of the inspection, "pos": metres added to the viewmodel,
## "rot": degrees (x pitch, y yaw, z roll) added to it}. Keys may also turn the item about a
## point other than its centre: "pivot" is that point as a share of the item's size in weapon
## space (z -0.5 = muzzle / blade tip … 0.5 = butt / pommel). Keys may also swing a model's moving
## parts: "parts" maps a part name (WeaponModels.parts) to degrees from rest; a part a key does not
## name is at rest there. Keys may also move the firing hand's fingers: "fingers" maps a finger
## ("Index", "Middle", "Ring", "Little", "Thumb") to how closed it is as a share of its usual grip (1 holds
## as usual, 0 open, a little over 1 clenched); a finger a key does not name holds as usual there.
## Between keys poses ease in and out. Every inspection starts and ends at
## rest (t 0 and t 1 have no offset; whole turns count as rest).
##
## Euler angles apply roll first, then pitch, then yaw, so a roll ("rot" z) spins an item about its
## own length and a pitch about its own side-to-side axis before the yaw turns it.
##
## A knife's "rot" turns it in the fist's own axes instead (see WeaponModels.knife_hold): x
## twists the forearm, y bends the wrist toward the thumb or little finger (the plane of a
## hammer-held blade), z bends it up or down. So a knife turns the way a hand can turn it, and a
## spin past what the wrist allows carries on in the fingers.
##
## Entries are keyed by the model in hand: utility by its item ID, knives by their knife look
## (WeaponModels.KNIVES), so every knife has its own. Guns use [constant DEFAULT] (rifles) or
## [constant PISTOL] (show the left side, then the right).
##
## Optional entry fields shape how the player's hands take part: "grip_pivot" true turns the
## item about the firing hand's grip (a wrist turn), "support" false lets the support hand go for
## the inspection, and "toss" (Vector2 start, end share) is when the item is in the air, out of
## the hand.

const DEFAULT_SECONDS: float = 3.2

## Rifles: lifted, then rolled and turned to show each side, both hands staying on.
const DEFAULT: Dictionary = {
	"seconds": DEFAULT_SECONDS,
	"grip_pivot": true,
	"keys": [
		{"t": 0.0},
		{"t": 0.15, "pos": Vector3(-0.05, 0.05, -0.04), "rot": Vector3(6, 0, 0)},
		{"t": 0.35, "pos": Vector3(-0.05, 0.06, 0.03), "rot": Vector3(5, 55, 10)},
		{"t": 0.5, "pos": Vector3(-0.05, 0.05, -0.04), "rot": Vector3(6, 0, 0)},
		{"t": 0.7, "pos": Vector3(-0.04, 0.07, 0.01), "rot": Vector3(15, 40, -70)},
		{"t": 0.85, "pos": Vector3(-0.05, 0.05, -0.04), "rot": Vector3(6, 0, 0)},
		{"t": 1.0},
	],
}

## Pistols: the support hand lets go and the firing hand turns the pistol over to show each side.
const PISTOL: Dictionary = {
	"seconds": 2.8,
	"grip_pivot": true,
	"support": false,
	"keys": [
		{"t": 0.0},
		{"t": 0.15, "pos": Vector3(-0.06, 0.06, -0.02), "rot": Vector3(10, 0, 0)},
		{"t": 0.35, "pos": Vector3(-0.06, 0.06, 0.0), "rot": Vector3(5, 70, 10)},
		{"t": 0.5, "pos": Vector3(-0.06, 0.06, -0.02), "rot": Vector3(10, 0, 0)},
		{"t": 0.7, "pos": Vector3(-0.06, 0.06, 0.0), "rot": Vector3(5, 60, 105)},
		{"t": 0.85, "pos": Vector3(-0.06, 0.06, -0.02), "rot": Vector3(10, 0, 0)},
		{"t": 1.0},
	],
}

const INSPECTS: Dictionary[StringName, Dictionary] = {
	# Rock the curved magazine into view and roll across the stock.
	&"wpn_ak47": {
		"seconds": 3.2, "grip_pivot": true,
		"keys": [
			{"t": 0.0},
			{"t": 0.14, "pos": Vector3(-0.04, 0.04, -0.02), "rot": Vector3(6, 12, -9)},
			{"t": 0.35, "pos": Vector3(-0.05, 0.06, 0.01), "rot": Vector3(5, 56, 9)},
			{"t": 0.48, "pos": Vector3(-0.06, 0.07, 0.0), "rot": Vector3(9, 49, 8)},
			{"t": 0.68, "pos": Vector3(-0.04, 0.07, -0.02), "rot": Vector3(6, 35, 4)},
			{"t": 0.84, "pos": Vector3(-0.03, 0.04, -0.03), "rot": Vector3(4, 21, 0)},
			{"t": 1.0},
		],
	},
	# Throw the carbine into a barrel roll.
	&"wpn_m4a1": {
		"seconds": 3.45, "grip_pivot": true,
		"keys": [
			{"t": 0.0},
			{"t": 0.15, "pos": Vector3(-0.043, 0.067, -0.045), "rot": Vector3(9, 32, 21)},
			{"t": 0.28, "pos": Vector3(-0.052, -0.027, -0.035), "rot": Vector3(-8, 41, 14)},
			{"t": 0.36, "pos": Vector3(-0.061, 0.043, -0.048), "rot": Vector3(3, 40, 0)},
			{"t": 0.49, "pos": Vector3(-0.061, 0.043, -0.048), "rot": Vector3(3, 40, 0)},
			{"t": 0.55, "pos": Vector3(-0.066, -0.021, -0.032), "rot": Vector3(-6, 37, -9)},
			{"t": 0.68, "pos": Vector3(-0.052, 0.067, -0.048), "rot": Vector3(6, 47, -42)},
			{"t": 0.83, "pos": Vector3(-0.064, 0.039, -0.047), "rot": Vector3(2, 11, -9)},
			{"t": 1.0},
		],
	},
	# Pass across the body, seat the slide on the index, tip and catch.
	&"wpn_g17": {
		"seconds": 4.6, "grip_pivot": true,
		"keys": [
			{"t": 0.0},
			{"t": 0.07, "pos": Vector3(0.04, -0.028, -0.025), "rot": Vector3(-9, 20, -8)},
			{"t": 0.115, "pos": Vector3(0.035, 0.068, -0.054), "rot": Vector3(12, 31, 5)},
			{"t": 0.215, "pos": Vector3(-0.205, 0.086, -0.052), "rot": Vector3(3, 52, 22)},
			{"t": 0.245, "pos": Vector3(-0.208, 0.056, -0.05), "rot": Vector3(-6, 54, 25)},
			{"t": 0.35, "pos": Vector3(-0.115, 0.224, -0.092), "rot": Vector3(0, 74, 75)},
			{"t": 0.405, "pos": Vector3(0.018, 0.228, -0.114), "rot": Vector3(0, 74, 90)},
			{"t": 0.46, "pos": Vector3(0.018, 0.172, -0.114), "rot": Vector3(0, 74, 90)},
			{"t": 0.77, "pos": Vector3(0.018, 0.172, -0.114), "rot": Vector3(0, 74, 90)},
			{"t": 0.805, "pos": Vector3(0.088, 0.132, -0.093), "rot": Vector3(4, 70, 55)},
			{"t": 0.855, "pos": Vector3(0.08, 0.024, -0.065), "rot": Vector3(8, 52, 8)},
			{"t": 0.884, "pos": Vector3(0.073, -0.006, -0.051), "rot": Vector3(-6, 46, 3)},
			{"t": 0.935, "pos": Vector3(-0.01, 0.046, -0.04), "rot": Vector3(10, 29, 4)},
			{"t": 1.0},
		],
	},
	# Flick the trigger guard onto the index finger for a heavy flip.
	&"wpn_desert_eagle": {
		"seconds": 3.1, "grip_pivot": true,
		"support": false,
		"keys": [
			{"t": 0.0},
			{"t": 0.13, "pos": Vector3(-0.05, 0.06, -0.03), "rot": Vector3(14, 15, 4)},
			{"t": 0.31, "pos": Vector3(-0.06, 0.095, 0.0), "rot": Vector3(6, 71, 12)},
			{"t": 0.38, "pos": Vector3(-0.055, 0.11, -0.016), "rot": Vector3(-10, 71, 3)},
			{"t": 0.51, "pos": Vector3(-0.065, 0.176, -0.05), "rot": Vector3(9, 79, 2)},
			{"t": 0.61, "pos": Vector3(-0.055, 0.127, -0.02), "rot": Vector3(-6, 70, 10)},
			{"t": 0.72, "pos": Vector3(-0.05, 0.06, 0.0), "rot": Vector3(6, 55, 103)},
			{"t": 0.83, "pos": Vector3(-0.05, 0.05, -0.01), "rot": Vector3(9, 52, 99)},
			{"t": 1.0},
		],
	},
	# Sweep up from the grip and turn the polished slide into the light.
	&"wpn_m1911": {
		"seconds": 3.05, "grip_pivot": true,
		"support": false,
		"keys": [
			{"t": 0.0},
			{"t": 0.16, "pos": Vector3(-0.07, 0.04, -0.03), "rot": Vector3(20, 22, -34)},
			{"t": 0.34, "pos": Vector3(-0.06, 0.06, -0.01), "rot": Vector3(10, 66, -7)},
			{"t": 0.48, "pos": Vector3(-0.06, 0.06, 0.0), "rot": Vector3(16, 64, 25)},
			{"t": 0.69, "pos": Vector3(-0.05, 0.06, 0.0), "rot": Vector3(11, 45, 100)},
			{"t": 0.87, "pos": Vector3(-0.04, 0.05, -0.02), "rot": Vector3(22, 20, 42)},
			{"t": 1.0},
		],
	},
	# Twist off the suppressor, punch it back on and absorb the impact.
	&"wpn_mk23": {
		"seconds": 3.35, "grip_pivot": true,
		"keys": [
			{"t": 0.0},
			{"t": 0.22, "pos": Vector3(0.018, 0.055, 0.015), "rot": Vector3(5, 45, 5)},
			{"t": 0.39, "pos": Vector3(0.046, 0.065, 0.04), "rot": Vector3(7, 66, -6)},
			{"t": 0.52, "pos": Vector3(0.065, 0.048, 0.05), "rot": Vector3(3, 66, -4)},
			{"t": 0.61, "pos": Vector3(0.04, 0.053, 0.03), "rot": Vector3(4, 64, -2)},
			{"t": 0.65, "pos": Vector3(0.073, 0.043, 0.055), "rot": Vector3(15, 61, 4)},
			{"t": 0.74, "pos": Vector3(-0.01, 0.051, 0.0), "rot": Vector3(4, 39, -10)},
			{"t": 0.87, "pos": Vector3(-0.04, 0.05, -0.02), "rot": Vector3(9, 37, -75)},
			{"t": 1.0},
		],
	},
	# Pop the optic off, reseat it, then toss the whole rifle.
	&"wpn_l118a1": {
		"seconds": 5.3, "grip_pivot": true,
		"keys": [
			{"t": 0.0},
			{"t": 0.12, "pos": Vector3(-0.046, 0.021, -0.057), "rot": Vector3(2, 33, 7)},
			{"t": 0.23, "pos": Vector3(-0.036, 0.019, -0.065), "rot": Vector3(1, 43, 12)},
			{"t": 0.38, "pos": Vector3(-0.03, 0.011, -0.065), "rot": Vector3(-4, 42, 9)},
			{"t": 0.51, "pos": Vector3(-0.03, 0.023, -0.062), "rot": Vector3(2, 44, 7)},
			{"t": 0.58, "pos": Vector3(-0.042, 0.004, -0.058), "rot": Vector3(-4, 43, 7)},
			{"t": 0.66, "pos": Vector3(-0.064, -0.029, -0.025), "rot": Vector3(-6, 35, -7)},
			{"t": 0.71, "pos": Vector3(-0.065, 0.045, -0.045), "rot": Vector3(3, 35, 0)},
			{"t": 0.79, "pos": Vector3(-0.065, 0.045, -0.045), "rot": Vector3(3, 35, 0)},
			{"t": 0.835, "pos": Vector3(-0.07, -0.026, -0.022), "rot": Vector3(-5, 28, 8)},
			{"t": 0.91, "pos": Vector3(-0.08, 0.032, -0.035), "rot": Vector3(1, 16, 12)},
			{"t": 1.0},
		],
	},
	# Try a borrowed optic twice, give up and pull it away.
	&"wpn_m24": {
		"seconds": 4.3, "grip_pivot": true,
		"keys": [
			{"t": 0.0},
			{"t": 0.17, "pos": Vector3(-0.03, 0.023, -0.063), "rot": Vector3(2, 38, 6)},
			{"t": 0.33, "pos": Vector3(-0.048, 0.028, -0.067), "rot": Vector3(1, 46, 3)},
			{"t": 0.4, "pos": Vector3(-0.044, 0.002, -0.061), "rot": Vector3(-4, 45, 5)},
			{"t": 0.47, "pos": Vector3(-0.044, 0.031, -0.062), "rot": Vector3(3, 39, 2)},
			{"t": 0.55, "pos": Vector3(-0.044, -0.004, -0.06), "rot": Vector3(-6, 43, 6)},
			{"t": 0.66, "pos": Vector3(-0.04, 0.028, -0.06), "rot": Vector3(2, 37, -8)},
			{"t": 0.79, "pos": Vector3(-0.052, 0.052, -0.048), "rot": Vector3(8, 48, 25)},
			{"t": 0.87, "pos": Vector3(-0.054, 0.039, -0.044), "rot": Vector3(5, 27, -12)},
			{"t": 1.0},
		],
	},
	# Tip the woodwork up, follow the fore-end and roll back.
	&"wpn_sks": {
		"seconds": 3.45, "grip_pivot": true,
		"keys": [
			{"t": 0.0},
			{"t": 0.17, "pos": Vector3(-0.05, 0.05, -0.01), "rot": Vector3(18, 14, -4)},
			{"t": 0.32, "pos": Vector3(-0.04, 0.06, -0.02), "rot": Vector3(13, 47, -18)},
			{"t": 0.55, "pos": Vector3(-0.06, 0.07, -0.03), "rot": Vector3(4, 52, -33)},
			{"t": 0.73, "pos": Vector3(-0.04, 0.05, -0.01), "rot": Vector3(9, 28, 46)},
			{"t": 0.89, "pos": Vector3(-0.03, 0.04, -0.03), "rot": Vector3(14, 16, 12)},
			{"t": 1.0},
		],
	},
	# Two deliberate stops at the chassis and magazine well.
	&"wpn_m14_ebr": {
		"seconds": 3.6, "grip_pivot": true,
		"keys": [
			{"t": 0.0},
			{"t": 0.2, "pos": Vector3(-0.04, 0.04, -0.02), "rot": Vector3(7, 27, 23)},
			{"t": 0.33, "pos": Vector3(-0.05, 0.05, -0.02), "rot": Vector3(5, 46, 18)},
			{"t": 0.46, "pos": Vector3(-0.05, 0.05, -0.02), "rot": Vector3(4, 46, 14)},
			{"t": 0.63, "pos": Vector3(-0.05, 0.07, -0.01), "rot": Vector3(14, 33, -62)},
			{"t": 0.79, "pos": Vector3(-0.04, 0.06, -0.02), "rot": Vector3(10, 26, -48)},
			{"t": 1.0},
		],
	},
	# Frag: tossed up, a full flip, caught, then rolled between the fingers.
	EquipmentCatalog.FRAG: {
		"seconds": 2.8,
		"toss": Vector2(0.13, 0.46),
		"keys": [
			{"t": 0.0},
			{"t": 0.12, "pos": Vector3(-0.08, 0.02, -0.08), "rot": Vector3(-10, 0, 0)},
			{"t": 0.3, "pos": Vector3(-0.08, 0.2, -0.1), "rot": Vector3(-190, 20, 0)},
			{"t": 0.46, "pos": Vector3(-0.08, 0.03, -0.08), "rot": Vector3(-360, 30, 0)},
			{"t": 0.7, "pos": Vector3(-0.1, 0.05, -0.1), "rot": Vector3(-360, 160, 15)},
			{"t": 0.86, "pos": Vector3(-0.08, 0.03, -0.08), "rot": Vector3(-360, 360, 0)},
			{"t": 1.0, "rot": Vector3(-360, 360, 0)},
		],
	},
	# Roll the flashbang outwards to read it without crossing the wrist over the can.
	EquipmentCatalog.FLASH: {
		"seconds": 2.6,
		"keys": [
			{"t": 0.0},
			{"t": 0.2, "pos": Vector3(-0.1, 0.09, -0.08), "rot": Vector3(8, -18, -32)},
			{"t": 0.45, "pos": Vector3(-0.1, 0.1, -0.08), "rot": Vector3(4, -43, -40)},
			{"t": 0.65, "pos": Vector3(-0.08, 0.14, -0.12), "rot": Vector3(-22, -20, -14)},
			{"t": 0.85, "pos": Vector3(-0.06, 0.06, -0.06), "rot": Vector3(6, 9, 8)},
			{"t": 1.0},
		],
	},
	# Smoke: shaken like a can, then a quick look at the top.
	EquipmentCatalog.SMOKE: {
		"seconds": 2.4,
		"keys": [
			{"t": 0.0},
			{"t": 0.12, "pos": Vector3(-0.06, 0.06, -0.06), "rot": Vector3(0, 0, 20)},
			{"t": 0.2, "pos": Vector3(-0.06, 0.12, -0.06), "rot": Vector3(0, 0, -10)},
			{"t": 0.28, "pos": Vector3(-0.06, 0.04, -0.06), "rot": Vector3(0, 0, 20)},
			{"t": 0.36, "pos": Vector3(-0.06, 0.12, -0.06), "rot": Vector3(0, 0, -10)},
			{"t": 0.44, "pos": Vector3(-0.06, 0.04, -0.06), "rot": Vector3(0, 0, 20)},
			{"t": 0.52, "pos": Vector3(-0.06, 0.12, -0.06), "rot": Vector3(0, 0, -10)},
			{"t": 0.75, "pos": Vector3(-0.08, 0.06, -0.1), "rot": Vector3(-38, 12, -12)},
			{"t": 1.0},
		],
	},
	# Incendiary: the bottle swirled in a slow circle, then tipped to check the rag.
	EquipmentCatalog.FIRE: {
		"seconds": 3.0,
		"keys": [
			{"t": 0.0},
			{"t": 0.12, "pos": Vector3(-0.08, 0.05, -0.08), "rot": Vector3(10, 0, 10)},
			{"t": 0.24, "pos": Vector3(-0.04, 0.05, -0.12), "rot": Vector3(-10, 0, 10)},
			{"t": 0.36, "pos": Vector3(-0.08, 0.05, -0.16), "rot": Vector3(-10, 0, -10)},
			{"t": 0.48, "pos": Vector3(-0.12, 0.05, -0.12), "rot": Vector3(10, 0, -10)},
			{"t": 0.6, "pos": Vector3(-0.08, 0.05, -0.08), "rot": Vector3(10, 0, 10)},
			{"t": 0.8, "pos": Vector3(-0.1, 0.1, -0.1), "rot": Vector3(-20, -40, 60)},
			{"t": 1.0},
		],
	},
	# --- knives -------------------------------------------------------------------------------
	# Knife turns are in the fist's own axes (see the class notes): x twists the forearm, y bends
	# the wrist toward the thumb (+) or little finger, z bends it up or down.
	# Combat knife: the forearm twisted to show one face, then the other, then the blade raised
	# to catch the light with the index finger along the spine, and a squeeze to regrip.
	&"knf_combat": {
		"seconds": 3.0,
		"keys": [
			{"t": 0.0},
			{"t": 0.2, "pos": Vector3(-0.03, 0.036, -0.04), "rot": Vector3(-85, 0, 15), "fingers": {"Index": 0.8}},
			{"t": 0.45, "pos": Vector3(-0.03, 0.036, -0.04), "rot": Vector3(80, 0, 15), "fingers": {"Index": 0.8}},
			{"t": 0.65, "pos": Vector3(-0.024, 0.054, -0.06), "rot": Vector3(0, 20, 30), "fingers": {"Index": 0.15, "Middle": 0.9, "Thumb": 1.3}},
			{"t": 0.85, "pos": Vector3(-0.012, 0.018, -0.02), "fingers": {"Index": 1.1, "Middle": 1.1, "Ring": 1.1, "Little": 1.1}},
			{"t": 1.0},
		],
	},
	# Bayonet: twisted flat to face the player and spun like a wheel on the open palm.
	&"knf_bayonet": {
		"seconds": 3.0,
		"keys": [
			{"t": 0.0},
			{"t": 0.16, "pos": Vector3(-0.03, 0.036, -0.05), "rot": Vector3(85, 0, 0), "fingers": {"Index": 0.6, "Middle": 0.6, "Ring": 0.6, "Little": 0.6}},
			{"t": 0.36, "pos": Vector3(-0.03, 0.036, -0.05), "rot": Vector3(85, 180, 0), "fingers": {"Index": 0.15, "Middle": 0.15, "Ring": 0.15, "Little": 0.15, "Thumb": 0.1}},
			{"t": 0.56, "pos": Vector3(-0.03, 0.036, -0.05), "rot": Vector3(85, 360, 0), "fingers": {"Index": 0.3, "Middle": 0.3, "Ring": 0.3, "Little": 0.3, "Thumb": 0.3}},
			{"t": 0.76, "pos": Vector3(-0.024, 0.048, -0.06), "rot": Vector3(30, 360, 20), "fingers": {"Index": 0.7}},
			{"t": 1.0, "rot": Vector3(0, 360, 0)},
		],
	},
	# Butterfly knife: the handles swing round their pins to close it, then roll on round to open
	# it again while the knife rolls over in the fingers.
	&"knf_butterfly": {
		"seconds": 3.6,
		"keys": [
			{"t": 0.0},
			{"t": 0.12, "pos": Vector3(-0.024, 0.03, -0.04), "rot": Vector3(-30, 0, 0), "fingers": {"Little": 0.6}},
			{"t": 0.28, "pos": Vector3(-0.024, 0.036, -0.04), "rot": Vector3(-50, 0, 10), "parts": {&"handle_a": 180.0},
				"fingers": {"Middle": 0.7, "Ring": 0.2, "Little": 0.1, "Thumb": 0.4}},
			{"t": 0.44, "pos": Vector3(-0.03, 0.036, -0.05), "rot": Vector3(-20, 15, 25),
				"parts": {&"handle_a": 180.0, &"handle_b": -180.0}, "fingers": {"Index": 0.4, "Middle": 0.5, "Ring": 0.9, "Little": 0.9}},
			{"t": 0.6, "pos": Vector3(-0.024, 0.042, -0.05), "rot": Vector3(180, 0, 0),
				"parts": {&"handle_a": 360.0, &"handle_b": -180.0}, "fingers": {"Index": 0.8, "Ring": 0.2, "Little": 0.1, "Thumb": 0.4}},
			{"t": 0.78, "pos": Vector3(-0.024, 0.03, -0.04), "rot": Vector3(360, 0, 0),
				"parts": {&"handle_a": 360.0, &"handle_b": -360.0}},
			{"t": 1.0, "rot": Vector3(360, 0, 0), "parts": {&"handle_a": 360.0, &"handle_b": -360.0}},
		],
	},
	# Karambit: spun twice round the index finger through the ring, the other fingers opening out of
	# its way, then caught and held up side-on.
	&"knf_karambit": {
		"seconds": 3.0,
		"keys": [
			{"t": 0.0, "pivot": Vector3(0, 0.152, 0.385)},
			{"t": 0.1, "pos": Vector3(-0.018, 0.018, -0.03), "pivot": Vector3(0, 0.152, 0.385), "fingers": {"Middle": 0.5, "Ring": 0.4, "Little": 0.3, "Thumb": 0.3}},
			{"t": 0.325, "pos": Vector3(-0.018, 0.018, -0.03), "rot": Vector3(0, -360, 0), "pivot": Vector3(0, 0.152, 0.385),
				"fingers": {"Index": 1.05, "Middle": 0.05, "Ring": 0.05, "Little": 0.05, "Thumb": 0.25}},
			{"t": 0.55, "pos": Vector3(-0.018, 0.018, -0.03), "rot": Vector3(0, -720, 0), "pivot": Vector3(0, 0.152, 0.385),
				"fingers": {"Middle": 0.15, "Ring": 0.15, "Little": 0.15, "Thumb": 0.25}},
			{"t": 0.78, "pos": Vector3(-0.03, 0.042, -0.05), "rot": Vector3(80, -720, 15), "pivot": Vector3(0, 0.152, 0.385)},
			{"t": 1.0, "rot": Vector3(0, -720, 0), "pivot": Vector3(0, 0.152, 0.385)},
		],
	},
	# Nomad: tossed up end over end from a clenched fist, the hand opening to catch it, then a look
	# along the side.
	&"knf_nomad": {
		"seconds": 2.8,
		"toss": Vector2(0.13, 0.55),
		"keys": [
			{"t": 0.0},
			{"t": 0.12, "pos": Vector3(-0.018, -0.006, -0.03), "rot": Vector3(0, 0, -15), "fingers": {"Index": 1.1, "Middle": 1.1, "Ring": 1.1, "Little": 1.1}},
			{"t": 0.35, "pos": Vector3(-0.04, 0.28, -0.08), "rot": Vector3(0, 180, 0), "fingers": {"Index": 0.1, "Middle": 0.1, "Ring": 0.1, "Little": 0.1, "Thumb": 0.25}},
			{"t": 0.55, "pos": Vector3(-0.018, 0.012, -0.04), "rot": Vector3(0, 360, 0)},
			{"t": 0.77, "pos": Vector3(-0.03, 0.036, -0.05), "rot": Vector3(-80, 360, 15), "fingers": {"Index": 0.6}},
			{"t": 1.0, "rot": Vector3(0, 360, 0)},
		],
	},
	# Skeleton knife: two flat helicopter spins about its finger ring, flicked round by the
	# fingers, then a look down the side.
	&"knf_skeleton": {
		"seconds": 3.2,
		"keys": [
			{"t": 0.0, "pivot": Vector3(0, 0, 0.054)},
			{"t": 0.12, "pos": Vector3(-0.024, 0.03, -0.04), "pivot": Vector3(0, 0, 0.054), "fingers": {"Index": 0.7, "Middle": 0.6, "Ring": 0.5, "Little": 0.4}},
			{"t": 0.36, "pos": Vector3(-0.024, 0.03, -0.04), "rot": Vector3(0, 360, 0), "pivot": Vector3(0, 0, 0.054), "fingers": {"Index": 0.9, "Middle": 0.3, "Ring": 0.2, "Little": 0.2, "Thumb": 0.4}},
			{"t": 0.6, "pos": Vector3(-0.024, 0.03, -0.04), "rot": Vector3(0, 720, 0), "pivot": Vector3(0, 0, 0.054), "fingers": {"Index": 0.5, "Middle": 0.8, "Ring": 0.4, "Little": 0.3}},
			{"t": 0.8, "pos": Vector3(-0.03, 0.042, -0.05), "rot": Vector3(-80, 720, 10), "pivot": Vector3(0, 0, 0.054)},
			{"t": 1.0, "rot": Vector3(0, 720, 0), "pivot": Vector3(0, 0, 0.054)},
		],
	},
	# T-handle dagger: drawn back, punched forward, then twisted to show both faces.
	&"knf_t_dagger": {
		"seconds": 2.6,
		"keys": [
			{"t": 0.0},
			{"t": 0.14, "pos": Vector3(0, -0.006, 0.05), "rot": Vector3(0, 0, 15), "fingers": {"Index": 1.15, "Middle": 1.15, "Ring": 1.15, "Little": 1.15}},
			{"t": 0.28, "pos": Vector3(-0.012, 0, -0.12), "fingers": {"Index": 1.15, "Middle": 1.15, "Ring": 1.15, "Little": 1.15, "Thumb": 1.3}},
			{"t": 0.44, "pos": Vector3(-0.024, 0.03, -0.04), "fingers": {"Index": 0.8, "Middle": 0.8, "Ring": 0.8, "Little": 0.8}},
			{"t": 0.66, "pos": Vector3(-0.03, 0.036, -0.05), "rot": Vector3(-85, 0, 10), "fingers": {"Index": 0.6, "Little": 0.6}},
			{"t": 0.86, "pos": Vector3(-0.018, 0.018, -0.03), "rot": Vector3(80, 0, 10)},
			{"t": 1.0},
		],
	},
}


static func has_inspect(id: StringName) -> bool:
	return INSPECTS.has(id)


static func for_item(id: StringName) -> Dictionary:
	if INSPECTS.has(id):
		return INSPECTS[id]
	var grips: Dictionary = WeaponModels.GRIPS.get(id, {})
	return PISTOL if grips.has("right") and not grips.has("left") else DEFAULT


static func seconds(id: StringName) -> float:
	return float(for_item(id).get("seconds", DEFAULT_SECONDS))


## The pose at [param progress] 0..1 of [param id]'s inspection:
## {"pos": Vector3, "rot": Vector3 degrees, "pivot": Vector3 share of the item's size,
## "parts": {part name: degrees}}.
static func sample(id: StringName, progress: float) -> Dictionary:
	var keys: Array = for_item(id)["keys"]
	var t := clampf(progress, 0.0, 1.0)
	var before: Dictionary = keys[0]
	var after: Dictionary = keys[keys.size() - 1]
	for i: int in range(1, keys.size()):
		var key: Dictionary = keys[i]
		if float(key["t"]) >= t:
			before = keys[i - 1]
			after = key
			break
	var span := float(after["t"]) - float(before["t"])
	var blend := smoothstep(0.0, 1.0, (t - float(before["t"])) / span) if span > 0.0 else 1.0
	var pos := (before.get("pos", Vector3.ZERO) as Vector3).lerp(after.get("pos", Vector3.ZERO), blend)
	var rot := (before.get("rot", Vector3.ZERO) as Vector3).lerp(after.get("rot", Vector3.ZERO), blend)
	if id == &"wpn_g17" and t > 0.115 and t < 0.215:
		var flight := (t - 0.115) / 0.1
		pos = (before["pos"] as Vector3).lerp(after["pos"], flight)
		pos.y += 0.18 * 4.0 * flight * (1.0 - flight)
	if id == &"wpn_ak47":
		pos += Vector3(-0.02, 0.11, -0.038) * (smoothstep(0.12, 0.3, t) - smoothstep(0.6, 0.75, t))
	elif id == &"wpn_sks":
		var beat := sin((t - 0.27) * TAU * 6.0) * (smoothstep(0.21, 0.33, t) - smoothstep(0.64, 0.76, t))
		rot.x += 7.0 * beat
		pos.y += 0.024 * beat
	elif id == &"wpn_m14_ebr":
		# Wind up the scope like a clock and let it kick three times.
		for kick: float in [0.61, 0.69, 0.77]:
			var recoil := smoothstep(kick, kick + 0.021, t) - smoothstep(kick + 0.021, kick + 0.076, t)
			rot.x += 9.0 * recoil
			pos.z += 0.046 * recoil
	elif id == &"wpn_mk23":
		pos += Vector3(-0.012, 0.116, -0.056) * (smoothstep(0.1, 0.34, t) - smoothstep(0.65, 0.84, t))
	if id == EquipmentCatalog.FRAG and t >= 0.12 and t <= 0.46:
		var u := (t - 0.12) / 0.34
		pos = Vector3(-0.08, lerpf(0.02, 0.03, u), -0.08) + Vector3(0, 0.175, -0.024) * (4.0 * u * (1.0 - u))
		rot = Vector3(-10.0 - 350.0 * u, 30.0 * smoothstep(0.0, 1.0, u), 0)
	elif id == EquipmentCatalog.FIRE and t >= 0.12 and t <= 0.6:
		var angle := TAU * (t - 0.12) / 0.48
		pos = Vector3(-0.08 + 0.04 * sin(angle), 0.05, -0.12 + 0.04 * cos(angle))
		rot = Vector3(10.0 * cos(angle), 0, 10.0 * sin(angle))
	if WeaponModels.is_knife(id):
		# The wrist traces a shallow arc between catches. Keep all authored contact keys.
		pos.y += sin(PI * blend) * (0.014 if id == &"knf_bayonet" else 0.008)
		if id == &"knf_nomad" and t >= 0.12 and t <= 0.55:
			# Ballistic flight and constant angular velocity through the apex.
			var u := (t - 0.12) / 0.43
			pos = Vector3(-0.018, -0.006, -0.03).lerp(Vector3(-0.018, 0.012, -0.04), u)
			pos += Vector3(-0.022, 0.277, -0.045) * (4.0 * u * (1.0 - u))
			rot.y = 360.0 * u
		elif id == &"knf_karambit" and t > 0.1 and t < 0.55:
			# Carry momentum through the first revolution.
			rot.y = -720.0 * smoothstep(0.1, 0.55, t)
	return {
		"pos": pos,
		"rot": rot,
		"pivot": (before.get("pivot", Vector3.ZERO) as Vector3).lerp(after.get("pivot", Vector3.ZERO), blend),
		"parts": _blend_parts(before.get("parts", {}), after.get("parts", {}), blend),
		"fingers": _blend_fingers(before.get("fingers", {}), after.get("fingers", {}), blend),
	}


## Finger grips between two keys (see the class notes); fingers neither key names are left out.
static func _blend_fingers(before: Dictionary, after: Dictionary, blend: float) -> Dictionary[StringName, float]:
	var result: Dictionary[StringName, float] = {}
	for finger: Variant in before.keys() + after.keys():
		result[StringName(str(finger))] = lerpf(float(before.get(finger, 1.0)), float(after.get(finger, 1.0)), blend)
	return result


static func _blend_parts(before: Dictionary, after: Dictionary, blend: float) -> Dictionary[StringName, float]:
	var result: Dictionary[StringName, float] = {}
	for part: Variant in before.keys() + after.keys():
		result[StringName(str(part))] = lerpf(float(before.get(part, 0.0)), float(after.get(part, 0.0)), blend)
	return result
