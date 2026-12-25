extends "res://tools/map_plan_base.gd"
## Authoring session for the official map "Whiteout": an Alpine resort on the side of a mountain. The layout and
## every name are original.
##
## The whole map is one descent, 9 m from the summit, where attackers start, to the village at the foot, where
## defenders do. Buildings and rock are the edges of the ways, never islands in them: every way out of a place
## leads somewhere else, and what stands in the open is low cover that belongs there.
##
## - Two ways leave the summit: the Cornice, along the cliff to the Sun Deck over the hotel, and the Black Run to
##   the Halfway Hut, from which one ledge drops to Cable Square and the Traverse leads on to the station.
## - A, the Grand Hotel, is built into the slope: from the Sun Deck into its gallery, over the lobby; from Cable
##   Square through the revolving door; from the village by the Garden Door.
## - B, the cable station, lies at the bottom: down its stairs or off the ledge from the Ski Run, through the Ice
##   Cave from the bottom of the crevasse, or by the turnstiles from the village.
## - The Crevasse cuts Cable Square from the Promenade, with one bridge over it. Anybody may jump in; it leads to
##   the cave and the village.
##
## Run:  <godot> --headless --path <project> --script res://tools/author_whiteout.gd
## (add `-- --dry-run` to validate and print timings without publishing).

const SNOW := "alpine_snow"
const ICE := "alpine_ice"
const CEDAR := "alpine_cedar"
const RED := "alpine_red"
const BLUE := "alpine_blue"
const FIR := "alpine_fir"
const DARK := "metal_dark"
const LIGHT := "lamp_glass"
const OAK := "wood_dark"
const STONE := "ashlar_cold"
const SUMMIT: float = 9.0
const DECK: float = 6.0
const TERRACE: float = 3.0
const VILLAGE: float = 0.0
const BOTTOM: float = -4.0
const HOTEL_TOP: float = 10.6
const HALL_TOP: float = 6.9
const ROCK := "fractured_slate"

const SLOPES: Array = [
	["Cornice", Vector2(-22.4, -47), DECK, Vector2(-13.6, -49), SUMMIT, 5.0],
	["Black Run", Vector2(9.4, -31), DECK, Vector2(8, -39.8), SUMMIT, 6.0],
	["Lower Run", Vector2(-5, -10), TERRACE, Vector2(-6.4, -18.6), DECK, 5.0],
	["Ski Lane", Vector2(33.4, -20), TERRACE, Vector2(33.4, -28.8), DECK, 5.0],
	["Gallery Stair", Vector2(-33.6, -0.4), TERRACE, Vector2(-33.6, -9), DECK, 3.8],
	["Hotel Steps", Vector2(-15.4, 28.6), VILLAGE, Vector2(-19, 20.4), TERRACE, 5.4],
	["Platform Stairs", Vector2(36, 0.8), VILLAGE, Vector2(36, -8), TERRACE, 3.8],
]

const YARDS: Array = [
	["Crevasse", [Vector2(3, -15.6), Vector2(7, -15.6), Vector2(7, -9), Vector2(3.6, -1), Vector2(3.6, 2), Vector2(6.4, 6.6), Vector2(8, 12), Vector2(8.6, 20), Vector2(4, 20), Vector2(3.6, 10), Vector2(-0.8, 3), Vector2(-1.2, -2), Vector2(2.6, -9)], VILLAGE, ICE],
	["Ice Cave", [Vector2(3.4, 2.4), Vector2(10, 1.8), Vector2(20, 4.4), Vector2(20, 8.6), Vector2(9.6, 6.8), Vector2(4, 7)], VILLAGE, ICE],
	["Summit", [Vector2(-13.8, -60), Vector2(-7.6, -63.4), Vector2(6.6, -63.8), Vector2(7.6, -55), Vector2(12.4, -47), Vector2(12.4, -39.4), Vector2(5.6, -39.4), Vector2(3.4, -47.4), Vector2(-6, -46.8), Vector2(-13.8, -46)], SUMMIT, SNOW],
	["Sun Deck", [Vector2(-33, -48), Vector2(-22, -51), Vector2(-20, -44.6), Vector2(-26, -40), Vector2(-25.8, -34), Vector2(-14, -34), Vector2(-14, -27.4), Vector2(-19.6, -21), Vector2(-31, -21), Vector2(-31.6, -34), Vector2(-31.4, -38)], DECK, "planks"],
	["Ski Racks", [Vector2(-15, -34), Vector2(-9, -34), Vector2(-9, -30), Vector2(-15, -30)], DECK, "planks"],
	["Halfway Hut", [Vector2(-9.6, -34.4), Vector2(4, -34), Vector2(6, -41), Vector2(12.4, -41), Vector2(12.4, -26.6), Vector2(4, -22.6), Vector2(-2, -17), Vector2(-9.6, -17), Vector2(-9.6, -24)], DECK, SNOW],
	["Traverse", [Vector2(5, -26), Vector2(13, -28), Vector2(20, -34), Vector2(24.6, -35), Vector2(24.6, -28.6), Vector2(18, -24), Vector2(10, -19.6), Vector2(5, -20)], DECK, SNOW],
	["Ski School", [Vector2(23, -35.4), Vector2(33, -36.6), Vector2(37, -33), Vector2(36.6, -27.6), Vector2(30, -27.6), Vector2(24, -29)], DECK, SNOW],
	["Deck Doors", [Vector2(-27, -21.6), Vector2(-21.4, -21.6), Vector2(-21.4, -16.6), Vector2(-27, -16.6)], DECK, OAK],
	["Gallery", [Vector2(-36, -13.8), Vector2(-28, -14.2), Vector2(-28, -17), Vector2(-13, -17), Vector2(-13, -9), Vector2(-36, -9)], DECK, OAK],
	["Grand Lobby", [Vector2(-36, -9.5), Vector2(-13, -9.5), Vector2(-13, 8.6), Vector2(-36, 8.6)], TERRACE, "planks"],
	["Revolving Door", [Vector2(-13.4, -6), Vector2(-8, -6), Vector2(-8, -2), Vector2(-13.4, -2)], TERRACE, OAK],
	["Garden Door", [Vector2(-21.4, 8.2), Vector2(-16.4, 8.2), Vector2(-16.4, 13), Vector2(-21.4, 13)], TERRACE, OAK],
	["Terrace", [Vector2(-24, 12.4), Vector2(-10, 12), Vector2(-5, 12.6), Vector2(-5, 17), Vector2(-13, 21), Vector2(-24, 21)], TERRACE, "flagstones"],
	["Cable Square", [Vector2(-10.4, -17.6), Vector2(-1, -17.2), Vector2(3.4, -15), Vector2(3.4, -8), Vector2(1.6, 13), Vector2(-1, 17), Vector2(-5.4, 17), Vector2(-8, 13), Vector2(-8, -8), Vector2(-10.4, -11)], TERRACE, SNOW],
	["Promenade", [Vector2(5.6, -15), Vector2(26, -15), Vector2(26, -9.6), Vector2(5.6, -9.4)], TERRACE, SNOW],
	["Ski Run", [Vector2(30, -21.4), Vector2(38, -21.4), Vector2(38.4, -7.8), Vector2(25, -8), Vector2(25, -15.4), Vector2(29, -15.8)], TERRACE, SNOW],
	["Boarding Hall", [Vector2(19.6, -7.9), Vector2(38.2, -7.9), Vector2(38.2, 10.6), Vector2(19.6, 10.6)], VILLAGE, "deck_alloy"],
	["Turnstiles", [Vector2(20.4, 10.2), Vector2(25.4, 10.2), Vector2(25.4, 15.4), Vector2(20.4, 15.4)], VILLAGE, "deck_alloy"],
	["Village", [Vector2(-21, 28.4), Vector2(-10, 28), Vector2(-4, 22), Vector2(3, 19.6), Vector2(8.4, 19.6), Vector2(9.4, 23.2), Vector2(19, 15), Vector2(25.6, 15), Vector2(25.6, 18.6), Vector2(17, 25), Vector2(8, 30.8), Vector2(1.6, 33), Vector2(-12, 33.6), Vector2(-20.4, 33.4)], VILLAGE, SNOW],
	["Base Camp", [Vector2(-12, 33), Vector2(1.6, 32.6), Vector2(1.6, 41), Vector2(-12, 41)], VILLAGE, "flagstones"],
]
## The two chalets are built against the rock; everything else is cover that belongs where it stands.
const ISLES: Array = [
	[[Vector2(-14, -61), Vector2(-7.4, -61), Vector2(-7.2, -52.8), Vector2(-14, -52.6)], SUMMIT, 4.0, CEDAR],
	[[Vector2(-3.4, -36), Vector2(4.2, -36), Vector2(4.2, -29), Vector2(-3, -29.4)], DECK, 4.4, CEDAR],
	[[Vector2(-26, -29.2), Vector2(-21.6, -29.2), Vector2(-21.6, -26), Vector2(-26, -26)], DECK, 1.25, OAK],
	[[Vector2(-19.6, -16), Vector2(-14, -16), Vector2(-14, -14), Vector2(-19.6, -14)], DECK, 1.25, CEDAR],
	[[Vector2(-26.4, -4), Vector2(-22.8, -4), Vector2(-22.8, -0.4), Vector2(-26.4, -0.4)], TERRACE, 7.6, STONE],
	[[Vector2(-30.6, 3.4), Vector2(-26, 3.4), Vector2(-26, 5.2), Vector2(-30.6, 5.2)], TERRACE, 1.2, CEDAR],
	[[Vector2(-15.6, 2.4), Vector2(-13.2, 2.4), Vector2(-13.2, 6.6), Vector2(-15.6, 6.6)], TERRACE, 1.5, OAK],
	[[Vector2(-6, 7), Vector2(-4.9, 5.1), Vector2(-2.7, 5.1), Vector2(-1.6, 7), Vector2(-2.7, 8.9), Vector2(-4.9, 8.9)], TERRACE, 1.1, STONE],
	[[Vector2(34.8, -18.6), Vector2(37.8, -18.6), Vector2(37.8, -13.6), Vector2(34.8, -13.6)], TERRACE, 1.5, RED],
	[[Vector2(22.6, -4.2), Vector2(25.8, -4.2), Vector2(25.8, -2), Vector2(22.6, -2)], VILLAGE, 2.6, RED],
	[[Vector2(30.2, 5.4), Vector2(33.4, 5.4), Vector2(33.4, 7.6), Vector2(30.2, 7.6)], VILLAGE, 2.6, RED],
	[[Vector2(-1.9, 27), Vector2(-0.9, 25.3), Vector2(0.9, 25.3), Vector2(1.9, 27), Vector2(0.9, 28.7), Vector2(-0.9, 28.7)], VILLAGE, 1.0, STONE],
]


func _official_id() -> String:
	return "map_f2f_whiteout"


func _revision() -> int:
	return 3


func _build() -> void:
	controller.set_metadata("Whiteout", "F2F official",
		"A race down a mountain. Attackers start on the summit, defenders in the village at its foot, with snowbound terraces between them that end in ledges to jump from. A is the lobby of a hotel built into the hillside, B the cable car station, and a crevasse with one bridge splits the ground between them.")
	controller.set_lighting({"sun_yaw": 126.0, "sun_pitch": 47.0, "sun_energy": 1.12, "sun_color": "ffdec8",
		"ambient_color": "d4e6ff", "ambient_energy": 1.86, "haze": 0.46, "sky": "highland_afternoon"})
	_plan()
	layer("Mountain")
	lay_ground(BOTTOM, _under)
	for slope: Array in SLOPES:
		var indoor := str(slope[0]).contains("Stair")
		slope_piece(slope, "stairs" if indoor or str(slope[0]).contains("Steps") else "ramp", ("deck_alloy" if float(slope[1].x) > 0 else OAK) if indoor else STONE if str(slope[0]).contains("Steps") else SNOW)
	layer("Rock and walls")
	fill(12.0, BOTTOM, _rock_style, STONE)
	for row: Array in ISLES:
		isle(row[0], float(row[1]), float(row[2]), str(row[3]))
	layer("Bridges")
	_bridges()
	_dress()
	check_clear()
	layer("Gameplay")
	_gameplay()
	layer("Tactics")
	_calls()
	flush()


func _plan() -> void:
	for slope: Array in SLOPES:
		open_ground(str(slope[0]), strip(slope[1], slope[3], float(slope[5])), float(slope[2]), SNOW, true)
		_areas[-1]["high"] = slope[4]
	for yard: Array in YARDS:
		open_ground(str(yard[0]), PackedVector2Array(yard[1] as Array), float(yard[2]), str(yard[3]))


# --- the mountain ---------------------------------------------------------------------------------

func _under(entry: Dictionary) -> String:
	return ICE if str(entry["name"]) in ["Cable Square", "Crevasse", "Ice Cave"] else ROCK


## What stands between the open ground: the hotel and the cable station inside their walls, ice round the
## crevasse, chalets in the village and bare rock on the mountain.
func _rock_style(middle: Vector2, level: float) -> Array:
	var pick := ShapeTools.share(middle, 3)
	if Rect2(-50, -21, 41.4, 34.5).has_point(middle):
		return [HOTEL_TOP - level, STONE if pick < 0.6 else CEDAR]
	if Rect2(12, -9.5, 36, 24.6).has_point(middle):
		return [HALL_TOP - level, ICE if middle.x < 18.5 and absf(middle.y - 5.0) < 6.5 else BLUE]
	if middle.y > 11.0:
		return [(4.8 if level < 0.5 else 3.8) + pick * 2.6, [CEDAR, STONE, BLUE, CEDAR, STONE][int(pick * 4.99)]]
	if absf(middle.x - 6.0) < 12.0 and absf(middle.y - 4.0) < 14.0:
		return [8.0 + pick * 2.4 - level, ICE]
	# Chalets look out over the pistes from between the rocks.
	if level < SUMMIT - 0.5 and pick < 0.42:
		return [4.2 + pick * 2.0, CEDAR if pick < 0.28 else STONE]
	return [3.6 + pick * 3.2, ROCK]


func _bridges() -> void:
	# The one way over the crevasse.
	deck(PackedVector2Array([Vector2(1.2, -13.8), Vector2(7.8, -13.8), Vector2(7.8, -10), Vector2(1.2, -10)]), TERRACE, "planks")
	for z: float in [-13.7, -10.1]:
		run(Vector2(1.8, z), Vector2(7.2, z), 0.14, 0.14, TERRACE + 0.86, RED)
		for i: int in 5:
			_box(1.8 + 1.35 * i, z, 0.16, 0.16, 0.95, OAK, TERRACE)


func _header(outline: Array, y: float, top: float, mat: String) -> void:
	solid(PackedVector2Array(outline), y, top - y, mat)


# --- the hotel ------------------------------------------------------------------------------------

func _hotel() -> void:
	# Doors: the walls carry on over every way in.
	for row: Array in [[-27, -21.4, -20.2, -17.2, DECK], [-12.8, -9.0, -6, -2, TERRACE], [-21.4, -16.4, 8.8, 12.1, TERRACE]]:
		var y := float(row[4]) + 2.9
		_header([Vector2(row[0], row[2]), Vector2(row[1], row[2]), Vector2(row[1], row[3]), Vector2(row[0], row[3])], y, HOTEL_TOP, OAK)
	mass("roof", -36.6, -12.4, -19.4, 10.9, 0.35, OAK, HOTEL_TOP)
	gable(-37.4, -11.6, -20.8, 12.4, HOTEL_TOP + 0.35, HOTEL_TOP + 7.0, SNOW)
	for i: int in 6:
		var z := -16.5 + i * 5.0
		_box(-24.5, z, 23, 0.42, 0.42, CEDAR, HOTEL_TOP - 0.42)
		_box(-24.5, z, 6, 0.18, 0.09, LIGHT, HOTEL_TOP - 0.52)
	# The gallery rail, over the lobby.
	for x: Vector2 in [Vector2(-31.4, -27.0), Vector2(-24.4, -13.2)]:
		run(Vector2(x.x, -9.15), Vector2(x.y, -9.15), 0.16, 0.16, DECK + 0.9, CEDAR)
		for i: int in int((x.y - x.x) / 0.7) + 1:
			_box(x.x + 0.7 * i, -9.15, 0.09, 0.09, 0.92, OAK, DECK)
	# The chimney stands in the middle of the lobby and climbs past the gallery.
	for y: float in [TERRACE + 0.05, TERRACE + 2.7, TERRACE + 5.4]:
		_box(-24.6, -2.2, 4.0, 4.0, 0.2, "brass", y)
	_box(-24.6, -0.28, 2.7, 0.2, 1.6, DARK, TERRACE + 0.3)
	_box(-24.6, -0.16, 2.4, 0.13, 0.7, "embers", TERRACE + 0.4)
	for i: int in 7:
		_peak(-25.6 + i * 0.34, -0.06, TERRACE + 0.46, 0.2, 0.6 + i * 7 % 5 * 0.16, LIGHT, 0.08)
	lamp(Vector3(-24.6, TERRACE + 1.5, 0.8), 3.6, 9, "ff792c")
	_letter(-24.6, -0.32, TERRACE + 2.95, false, 0)
	# Two rows of columns carry the gallery and the roof.
	for at: Vector2 in [Vector2(-29.6, -8.4), Vector2(-18.4, -8.4), Vector2(-29.6, 1.4), Vector2(-18.4, 1.4)]:
		isle([at + Vector2(-0.45, -0.45), at + Vector2(0.45, -0.45), at + Vector2(0.45, 0.45), at + Vector2(-0.45, 0.45)], TERRACE, (DECK if at.y < -5.0 else HOTEL_TOP) - TERRACE - 0.4, CEDAR)
		_box(at.x, at.y, 1.1, 1.1, 0.5, OAK, TERRACE)
	# Chandeliers in the well between the floors.
	for at: Vector2 in [Vector2(-30, 1), Vector2(-18.6, -1)]:
		_box(at.x, at.y, 0.12, 0.12, HOTEL_TOP - DECK - 0.4, "brass", DECK + 0.4)
		for i: int in 8:
			var d := Vector2.from_angle(i * PI / 4) * 1.38
			_box(at.x + d.x, at.y + d.y, 1.2, 0.13, 0.14, "brass", DECK + 0.44, 90 - i * 45)
			_box(at.x + d.x, at.y + d.y, 0.2, 0.2, 0.45, LIGHT, DECK + 0.5)
		lamp(Vector3(at.x, DECK + 0.2, at.y), 3.2, 12, "ffba72")
	# The bar upstairs, the front desk and the benches below.
	_box(-16.8, -15.0, 5.8, 2.2, 0.12, "terrazzo_black", DECK + 1.25)
	_box(-16.8, -13.92, 5.4, 0.1, 0.09, LIGHT, DECK + 1.05)
	_sign("BELLEVUE   BAR", -16.8, DECK + 0.3, -13.92, 4.0, 0.62, 0, DARK)
	_box(-28.3, 4.3, 4.8, 2.0, 0.13, "terrazzo_black", TERRACE + 1.2)
	_box(-28.3, 5.28, 4.2, 0.1, 0.09, LIGHT, TERRACE + 1.02)
	_sign("RECEPTION", -28.3, TERRACE + 0.35, 5.27, 3.4, 0.6, 0, DARK)
	_box(-14.4, 4.5, 2.6, 4.4, 0.12, "keep_banner", TERRACE + 1.5)
	for x: float in [-32, -19]:
		lamp(Vector3(x, DECK + 2.8, -14), 2.6, 11, "ffb663")
	lamp(Vector3(-22, TERRACE + 2.4, 7.6), 2.4, 10, "ffb663")
	lamp(Vector3(-15, TERRACE + 2.4, -5), 2.2, 9, "ffb663")
	_sign("GRAND HOTEL", -18.9, TERRACE + 3.1, 12.44, 5.6, 1.0, 0, FIR)
	_letter(-14.2, 12.3, TERRACE + 0.3, false, 0)
	_sign("GRAND  HOTEL", -24.2, DECK + 3.1, -20.7, 5.0, 0.9, 180, FIR)
	_sign("A    LOBBY", -8.9, TERRACE + 3.1, -4, 3.6, 0.9, 90, RED)


# --- the cable station ----------------------------------------------------------------------------

func _station() -> void:
	for row: Array in [[20.4, 25.4, 10.8, 14.4, 0.0], [17.6, 19.5, 4.0, 8.9, 0.0]]:
		_header([Vector2(row[0], row[2]), Vector2(row[1], row[2]), Vector2(row[1], row[3]), Vector2(row[0], row[3])], float(row[4]) + 2.9, HALL_TOP, BLUE)
	mass("roof", 17.2, 38.6, -8.2, 12.6, 0.35, DARK, HALL_TOP)
	gable(16.4, 39.4, -9.4, 13.8, HALL_TOP + 0.35, HALL_TOP + 3.6, SNOW)
	for i: int in 5:
		_box(27.9, -5.6 + i * 4.2, 20.6, 0.42, 0.42, BLUE, HALL_TOP - 0.42)
		_box(27.9, -5.6 + i * 4.2, 5.0, 0.18, 0.09, LIGHT, HALL_TOP - 0.52)
	# Columns down the middle of the hall, between the two lines.
	for x: float in [23.0, 33.0]:
		isle([Vector2(x - 0.45, 1.3), Vector2(x + 0.45, 1.3), Vector2(x + 0.45, 2.2), Vector2(x - 0.45, 2.2)], VILLAGE, HALL_TOP - 0.4, BLUE)
		_box(x, 1.75, 1.1, 1.1, 0.6, DARK)
	# Cabins wait on the rail inside.
	for z: float in [-3.1, 6.5]:
		_box(27.9, z, 20.4, 0.4, 0.4, DARK, HALL_TOP - 1.0)
		_box(27.9, z, 20.4, 0.46, 0.1, "rail_safety", HALL_TOP - 0.96)
	_cabin(Vector3(24.2, 0.05, -3.1), 0, HALL_TOP - 0.9)
	_cabin(Vector3(31.8, 0.05, 6.5), 0, HALL_TOP - 0.9)
	_letter(27.7, -7.72, 0.2, true, 0)
	_sign("G L A C I E R    E X P R E S S", 27.8, 5.6, 10.5, 10, 0.86, 180, DARK)
	for i: int in 3:
		var x: float = [21.6, 25.2, 31.6][i]
		_sign("0" + str(i + 1) + "   /   TICKETS", x, 2.2, -7.74, 3.1, 0.6, 0, BLUE)
		_box(x, -7.78, 3.0, 0.2, 1.4, "glass", 0.7)
		_box(x, -7.74, 3.1, 0.3, 0.1, LIGHT, 2.06)
	for at: Vector2 in [Vector2(20.5, -1), Vector2(28, 1), Vector2(35, -2), Vector2(22, 10), Vector2(35, 9.6)]:
		lamp(Vector3(at.x, 4.4, at.y), 2.7, 12, "bcefff")
	_sign("B    BOARDING", 22.9, 3.2, 14.5, 4.0, 0.9, 0, BLUE)
	# The line up the mountain, from the station to the summit, with a cabin stranded over the crevasse.
	var low := Vector3(27.6, HALL_TOP + 4.2, 2)
	var high := Vector3(-8, SUMMIT + 9.0, -64)
	for side: float in [-1.6, 1.6]:
		cable(low + Vector3(side, 0, 0), high + Vector3(side, 0, 0), 0.12, DARK)
	for t: float in [0.2, 0.42, 0.66, 0.86]:
		var at := low.lerp(high, t)
		_cabin(Vector3(at.x + (1.6 if int(t * 50) % 2 else -1.6), at.y - 4.2, at.z), -61.6, at.y)
	for t: float in [0.3, 0.6]:
		var at := low.lerp(high, t)
		_box(at.x, at.z, 4.6, 0.5, 0.4, RED, at.y - 0.4, 28)


func _cabin(at: Vector3, turn: float, wire: float) -> void:
	var ahead := Vector2.from_angle(deg_to_rad(-turn))
	var side := ahead.orthogonal()
	_box(at.x, at.z, 3.15, 2.35, 0.26, DARK, at.y, turn)
	_box(at.x, at.z, 3.4, 2.6, 0.87, RED, at.y + 0.26, turn)
	_box(at.x, at.z, 3.18, 2.35, 1.31, "glass", at.y + 1.13, turn)
	_box(at.x, at.z, 3.4, 2.6, 0.21, RED, at.y + 2.44, turn)
	_box(at.x, at.z, 3.48, 2.72, 0.14, SNOW, at.y + 2.65, turn)
	_box(at.x, at.z, 3.43, 2.63, 0.11, SNOW, at.y + 0.6, turn)
	for offset: float in [-1.55, 0, 1.55]:
		_box(at.x + ahead.x * offset, at.z + ahead.y * offset, 0.15, 2.51, 1.34, RED, at.y + 1.11, turn)
	if wire > at.y + 2.9:
		_box(at.x, at.z, 0.16, 0.24, wire - at.y - 2.74, DARK, at.y + 2.74, turn)
	_sign("W   /   0" + str(1 + absi(int(at.x)) % 8), at.x - side.x * 1.34, at.y + 0.72, at.z - side.y * 1.34, 1.74, 0.37, turn, RED)


# --- dressing -------------------------------------------------------------------------------------

func _dress() -> void:
	layer("Hotel")
	_hotel()
	layer("Cable railway")
	_station()
	layer("Roofs and snow")
	_roofs()
	layer("Windows and lamps")
	_fronts()
	layer("Ledges")
	_ledges()
	layer("Ice")
	_ice()
	layer("Pistes")
	_pistes()
	layer("Lamps")
	_lamps()
	layer("Peaks and firs")
	_backdrop()


## Every block is snowed on: chalets under steep roofs, rock under a thick cap with firs on it.
func _roofs() -> void:
	for entry: Dictionary in _blocks:
		var shape := entry["shape"] as PackedVector2Array
		var top := float(entry["top"])
		var middle := centre_of(shape)
		var pick := ShapeTools.share(middle, 7)
		if entry["isle"] and (top - float(entry["base"]) < 2.0 or _indoors(middle)) or absf(top - HOTEL_TOP) < 0.1 or absf(top - HALL_TOP) < 0.1 and middle.x > 14.0:
			continue
		if entry["material"] in [CEDAR, BLUE, RED, FIR] and top - float(entry["base"]) > 3.6:
			peaked_roof(shape, top, 1.5 + minf(sqrt(absf(ShapeTools.area(shape))) * 0.22, 2.4), 0.45, SNOW)
			continue
		cap(shape, top, 0.3, 0.12, SNOW)
		if entry["material"] == ROCK and absf(ShapeTools.area(shape)) > 24.0:
			var inner := Geometry2D.offset_polygon(shape, -1.6)
			if not inner.is_empty() and pick < 0.5:
				peaked_roof(ShapeTools.clean(inner[0]), top + 0.25, 2.0 + pick * 7.0, 0.0, SNOW)
			else:
				_fir(middle.x, middle.y, top + 0.2, 5.0 + pick * 4.0)


func _indoors(at: Vector2) -> bool:
	return str(area_at(at).get("name", "")) in ["Gallery", "Grand Lobby", "Boarding Hall"]


## Walls people see: lit windows and icicles on buildings, icicles and drifts on rock.
func _fronts() -> void:
	var count := 0
	for face: Dictionary in faces():
		if face["slope"] or face["isle"] and _indoors((face["a"] as Vector2) - (face["out"] as Vector2) * 0.4):
			continue
		var a: Vector2 = face["a"]
		var b: Vector2 = face["b"]
		var out: Vector2 = face["out"]
		var length := a.distance_to(b)
		var level := float(face["level"])
		var tall := float(face["top"]) - level
		var turn := -rad_to_deg(Vector2(out.y, -out.x).angle())
		var mat := str(face["material"])
		var indoors := str(face["area"]) in ["Gallery", "Grand Lobby", "Boarding Hall"]
		count += 1
		if mat in [ROCK, ICE]:
			run(a + out * 0.1, b + out * 0.1, 0.34, 0.22, level, SNOW)
			if mat == ROCK and length > 2.4:
				_strata(a, b, out, level, tall, count)
			if tall < 8.0 and length > 1.6:
				_icicles(a + out * 0.14, b + out * 0.14, level + tall, count)
			continue
		if mat in [CEDAR, BLUE, STONE, FIR, OAK] and tall > 3.4 and length > 3.0:
			var slots := maxi(int(length / 4.4), 1)
			for i: int in slots:
				var at := a.lerp(b, (float(i) + 0.5) / float(slots)) + out * 0.02
				if mat != BLUE or not indoors:
					_window(at, level + 1.35, turn)
				if indoors and tall > 7.0:
					_window(at, level + 5.0, turn)
			for end: Vector2 in [a.lerp(b, 0.03), a.lerp(b, 0.97)]:
				_box(end.x + out.x * 0.05, end.y + out.y * 0.05, 0.3, 0.26, tall, OAK if mat != BLUE else DARK, level, turn)
		if not indoors and tall > 2.4 and length > 1.6:
			_icicles(a + out * 0.3, b + out * 0.3, level + tall + 0.02, count)
		if not indoors:
			run(a + out * 0.08, b + out * 0.08, 0.3, 0.16, level, SNOW)


## Bare rock breaks into ledges with snow lying on them, all above anybody's reach.
func _strata(a: Vector2, b: Vector2, out: Vector2, level: float, tall: float, n: int) -> void:
	var length := a.distance_to(b)
	for i: int in maxi(int(length / 3.4), 1):
		var share := (float(i) + 0.5) / float(maxi(int(length / 3.4), 1))
		var at := a.lerp(b, share)
		var wide := 1.7 + float((n + i * 5) % 4) * 0.45
		var y := 2.4 + float((n * 3 + i * 7) % 5) * 0.55
		if y > tall - 0.9 or wide > length * 0.9:
			continue
		# A shoulder of rock, narrower towards the top, under a cap of snow.
		var along := (b - a) / length
		var foot := at - along * wide / 2.0
		var outline := PackedVector2Array([foot - out * 0.1, foot + along * wide - out * 0.1, foot + along * wide * 0.8 + out * 0.42, foot + along * wide * 0.25 + out * 0.5])
		solid(ShapeTools.facing_up(outline), level + y - 0.9, 0.9, ROCK)
		solid(ShapeTools.facing_up(outline), level + y, 0.16, SNOW)


func _icicles(a: Vector2, b: Vector2, y: float, n: int) -> void:
	var length := a.distance_to(b)
	for i: int in mini(int(length / 0.9), 9):
		if (i * 7 + n) % 3 == 0:
			continue
		var at := a.lerp(b, (float(i) + 0.5) / float(int(length / 0.9)))
		_spike(at.x, at.y, y, 0.1, -0.3 - float((i * 7 + n) % 9) * 0.07, ICE)


func _window(at: Vector2, y: float, turn: float) -> void:
	_box(at.x, at.y, 1.9, 0.16, 1.7, OAK, y, turn)
	_box(at.x, at.y, 1.62, 0.2, 1.42, LIGHT, y + 0.14, turn)
	_box(at.x, at.y, 0.1, 0.25, 1.5, OAK, y + 0.1, turn)
	_box(at.x, at.y, 1.7, 0.24, 0.1, OAK, y + 0.98, turn)
	_box(at.x, at.y, 2.05, 0.4, 0.14, SNOW, y - 0.06, turn)


## Where a terrace ends in a drop: a lip of snow to step over, and poles that show it from both sides.
func _ledges() -> void:
	for edge: Dictionary in ledges():
		var a: Vector2 = edge["a"]
		var b: Vector2 = edge["b"]
		var out: Vector2 = edge["out"]
		var level := float(edge["level"])
		if str(edge["area"]) == "Gallery":
			continue
		run(a - out * 0.2, b - out * 0.2, 0.44, 0.24, level, SNOW)
		run(a + out * 0.08, b + out * 0.08, 0.2, 0.34, level - 0.34, ICE)
		_icicles(a + out * 0.1, b + out * 0.1, level - 0.3, int(a.x))
		var length := a.distance_to(b)
		for i: int in int(length / 3.4):
			var at := a.lerp(b, (float(i) + 0.5) / float(int(length / 3.4))) - out * 0.22
			_box(at.x, at.y, 0.08, 0.08, 1.35, RED if i % 2 else "rail_safety", level)
			_box(at.x, at.y, 0.1, 0.1, 0.2, SNOW, level + 0.8)


func _ice() -> void:
	# Crystals leaning out of the walls of the crevasse and the cave.
	for row: Array in [[-0.6, 1.6, 0.8], [1.2, -5.6, 0.7], [4.9, -4.4, 0.7], [7.2, 9.8, 0.8], [4.3, 14.8, 0.8], [5.0, -14.8, 1.0], [9.6, 2.5, 0.7], [13.4, 3.6, 0.7], [12.6, 6.9, 0.6]]:
		var r := float(row[2])
		for i: int in 4:
			var d := Vector2.from_angle(float(i) * 1.7 + float(row[0])) * r * 0.42
			_peak(float(row[0]) + d.x, float(row[1]) + d.y, -0.05, r * 0.42, r * (1.3 + float(i % 3) * 0.7), ICE, d.x * 0.6)
	for at: Vector2 in [Vector2(3.8, -7), Vector2(2, 1.6), Vector2(6, 15.4), Vector2(8.6, 4.4), Vector2(14.6, 6)]:
		lamp(Vector3(at.x, 1.7, at.y), 2.4, 8, "63cfff")
	_header([Vector2(6.8, 2.0), Vector2(10, 1.7), Vector2(17.8, 4.2), Vector2(17.8, 8.8), Vector2(9.6, 6.9), Vector2(6.8, 7.1)], 2.8, 8.0, ICE)
	# A frozen fountain on Cable Square.
	for i: int in 7:
		var d := Vector2.from_angle(i * TAU / 7) * 0.9
		_peak(-3.8 + d.x, 7.0 + d.y, TERRACE + 1.1, 0.5, 0.6 + i % 4 * 0.3, ICE, d.x * 0.5)
	_peak(-3.8, 7.0, TERRACE + 1.1, 0.6, 2.6, ICE)


func _pistes() -> void:
	# The start hut on the summit, and who owns the snow.
	_sign("W H I T E O U T", -7.15, SUMMIT + 2.4, -55.9, 5.4, 1.0, 88, FIR)
	_sign("ALPINE CLUB    /    2 4 8 0 m", -7.15, SUMMIT + 1.85, -55.9, 5.4, 0.5, 88, DARK)
	_snowcat()
	_village_tree()
	for row: Array in [["Black Run", "S T A R T", RED], ["Cornice", "A    HOTEL", RED], ["Lower Run", "C A B L E   S Q U A R E", FIR], ["Ski Lane", "B    STATION", BLUE]]:
		for slope: Array in SLOPES:
			if slope[0] != row[0]:
				continue
			var low: Vector2 = slope[1]
			var high: Vector2 = slope[3]
			var down := (low - high).normalized()
			var side := down.orthogonal()
			var half := float(slope[5]) / 2.0 + 0.1
			var y := float(slope[4])
			var turn := -rad_to_deg(Vector2(-down.y, down.x).angle())
			for s: float in [-1.0, 1.0]:
				_box(high.x + side.x * half * s, high.y + side.y * half * s, 0.3, 0.3, 3.9, OAK, y - 0.4)
				# Slalom poles down both edges.
				for i: int in 3:
					var at := high.lerp(low, 0.2 + 0.3 * i) + side * (half - 0.35) * s
					_box(at.x, at.y, 0.08, 0.08, 1.9, [RED, BLUE][i % 2], lerpf(y, float(slope[2]), 0.2 + 0.3 * i) - 0.2)
			var from := high - side * half
			var to := high + side * half
			run(from, to, 0.34, 0.9, y + 2.7, row[2])
			run(from, to, 0.44, 0.14, y + 3.6, SNOW)
			_sign(str(row[1]), high.x - down.x * 0.2, y + 2.82, high.y - down.y * 0.2, half * 1.9, 0.64, turn + 180, row[2])
	# Skis stood in the snow.
	for row: Array in [[-9.3, -26.0, DECK], [4.6, -32.4, DECK], [-6.8, -51.6, SUMMIT], [11.6, -46, SUMMIT], [25.4, -10.6, TERRACE]]:
		for i: int in 6:
			_box(float(row[0]) + 0.12, float(row[1]) + i * 0.34 - 0.85, 0.1, 0.18, 1.9 + (i % 3) * 0.1, [RED, BLUE, "rail_safety"][i % 3], row[2])
	# Sun beds and tables on the deck of the hotel, a snowman at the ski school.
	for at: Vector2 in [Vector2(-31.6, -32), Vector2(-31.6, -26), Vector2(-21, -33), Vector2(-17, -25)]:
		_box(at.x, at.y, 1.9, 0.75, 0.42, CEDAR, DECK, 20)
		_box(at.x, at.y, 1.8, 0.66, 0.1, "cloth_red", DECK + 0.42, 20)
	put("column", Vector3(35.4, DECK, -34), Vector3(1.1, 0.9, 1.1), 0, {}, SNOW)
	put("column", Vector3(35.4, DECK + 0.85, -34), Vector3(0.75, 0.62, 0.75), 0, {}, SNOW)
	put("column", Vector3(35.4, DECK + 1.45, -34), Vector3(0.7, 0.1, 0.7), 0, {}, DARK)
	put("column", Vector3(35.4, DECK + 1.5, -34), Vector3(0.42, 0.4, 0.42), 0, {}, DARK)
	# Signs in the village.
	_sign("‹  A    HOTEL", -16, 2.6, 33.3, 3.8, 0.8, 179, RED)
	_sign("B    STATION  ›", 12.7, 2.6, 27.6, 4.6, 0.9, 215, BLUE)
	put("quay_clock", Vector3(-8.7, TERRACE + 3.0, 2.4), Vector3(1.4, 1.4, 0.19), 90)


## The piste machine, left where its driver stopped: cover on the way to the station.
func _snowcat() -> void:
	_box(36.3, -16.1, 3.5, 5.4, 0.7, DARK, TERRACE)
	_box(36.3, -15.4, 2.5, 2.2, 0.9, "glass", TERRACE + 1.5)
	_box(36.3, -15.4, 2.7, 2.4, 0.16, RED, TERRACE + 2.4)
	_box(36.3, -13.2, 3.9, 0.3, 1.0, "rail_safety", TERRACE + 0.1)
	for x: float in [35.2, 37.4]:
		_box(x, -15.4, 0.14, 2.3, 0.9, RED, TERRACE + 1.5)
		_box(x, -13.5, 0.4, 0.14, 0.24, LIGHT, TERRACE + 1.1)


func _village_tree() -> void:
	_fir(0, 27, 1.0, 8.6)
	for i: int in 26:
		var t := float(i) / 26.0
		var d := Vector2.from_angle(float(i) * 2.4) * (2.0 - 1.5 * t)
		_box(d.x, 27 + d.y, 0.2, 0.2, 0.2, [LIGHT, "cloth_red", "rail_safety"][i % 3], 2.6 + t * 5.4, float(i) * 31.0)
	_peak(0, 27, 9.4, 0.4, 0.8, LIGHT)
	lamp(Vector3(0, 3.6, 29.6), 2.6, 11, "ffc073")


func _lamps() -> void:
	for row: Array in [[6.2, -58, SUMMIT], [-12.6, -47, SUMMIT], [-31, -46, DECK], [-30.4, -39, DECK], [-32, -22, DECK], [-19, -23, DECK], [12, -37, DECK], [-9.8, -24, DECK], [17, -25, DECK], [36, -29, DECK],
			[-9.4, -13, TERRACE], [-7.4, 11.6, TERRACE], [15, -9.9, TERRACE], [37.4, -14, TERRACE], [-23, 19.8, TERRACE], [-6, 16.4, TERRACE],
			[-19.4, 32.6, 0], [-8, 27, 0], [8, 21, 0], [25, 17.6, 0], [13, 26.6, 0], [-12.2, 40.4, 0], [1, 40.4, 0]]:
		var y := float(row[2])
		if area_at(Vector2(row[0], row[1])).is_empty():
			continue
		_box(row[0], row[1], 0.16, 0.16, 3.4, DARK, y)
		_box(row[0], row[1], 0.5, 0.5, 0.7, LIGHT, y + 3.0)
		_peak(row[0], row[1], y + 3.7, 0.56, 0.45, SNOW)
		lamp(Vector3(row[0], y + 2.8, row[1]), 2.0, 9, "ffc073")


# Sharp folded silhouettes: peaks, crystals and the skirts of the firs.
func _peak(x: float, z: float, y: float, radius: float, height: float, mat: String, lean: float = 0.0, jagged: float = 0.0) -> void:
	var points: Array = [[x + lean, y + height, z]]
	var triangles: Array = []
	for i: int in 10:
		var a := TAU * i / 10
		var r := radius * (1.0 if i % 2 == 0 else 0.76)
		points.append([x + cos(a) * r, y + jagged * (i % 3), z + sin(a) * r])
		triangles.append_array([0, i + 1, (i + 1) % 10 + 1])
	brush(points, triangles, mat)


## A three-sided icicle.
func _spike(x: float, z: float, y: float, radius: float, drop: float, mat: String) -> void:
	var points: Array = [[x, y + drop, z]]
	var triangles: Array = []
	for i: int in 3:
		var a := TAU * i / 3
		points.append([x + cos(a) * radius, y, z + sin(a) * radius])
		triangles.append_array([0, i + 1, (i + 1) % 3 + 1])
	brush(points, triangles, mat)


func _fir(x: float, z: float, y: float, h: float) -> void:
	_box(x, z, 0.39, 0.39, h * 0.81, OAK, y)
	for i: int in 3:
		var level := y + h * (0.13 + 0.21 * i)
		var w := h * (0.23 - 0.041 * i)
		_peak(x, z, level, w, h * 0.42, FIR)
		_peak(x, z, level + 0.082 * h, w * 0.9, h * 0.36, SNOW, 0, 0.024 * h)


func _backdrop() -> void:
	# The snowfields under the peaks.
	_box(0, -10, 260, 260, 1.0, SNOW, -12)
	for i: int in 17:
		var a := TAU * i / 17.0
		var h := 35.0 + (i * 19) % 46
		var x := cos(a) * 112
		var z := sin(a) * 118 - 10
		var lean := 13 * sin(i * 13.0)
		_peak(x, z, -18, 47, h + 18, STONE, lean, 2)
		_peak(x + lean * 0.51, z, h * 0.36, 34, h * 0.65, SNOW, lean * 0.49, 4.3)


# --- signs ----------------------------------------------------------------------------------------

func _box(x: float, z: float, w: float, d: float, h: float, mat: String, y: float = 0.0, turn: float = 0.0) -> void:
	put("block", Vector3(x, y, z), Vector3(w, h, d), turn, {}, mat)


func _sign(caption: String, x: float, y: float, z: float, w: float, h: float, turn: float, mat: String) -> void:
	put("enamel_sign", Vector3(x, y, z), Vector3(w, h, 0.1), turn, {"text": caption}, mat)


func _letter(x: float, z: float, y: float, b: bool, turn: float) -> void:
	_box(x, z, 2.5, 0.12, 2.6, BLUE if b else RED, y, turn)
	var out := Vector2.from_angle(deg_to_rad(90 - turn)) * 0.12
	_sign("B" if b else "A", x + out.x, y + 0.05, z + out.y, 2.38, 2.5, turn, BLUE if b else RED)


# --- gameplay -------------------------------------------------------------------------------------

func _gameplay() -> void:
	spawns("attack", Vector3(0.6, SUMMIT, -60.6), 180, Vector3(12, 3, 5))
	spawns("defence", Vector3(-5.2, 0, 37), 0, Vector3(12, 3, 6))
	put("bombsite", Vector3(-23.6, TERRACE, 0.6), Vector3(10, 3, 9), 0, {"site": "A"})
	put("bombsite", Vector3(27.6, 0, 2.4), Vector3(9, 3, 8), 0, {"site": "B"})


func _calls() -> void:
	zone("Summit", -14, 15, -63, -52, SUMMIT)
	zone("Start Gate", -14, 14, -52, -39.5, SUMMIT)
	zone("Cornice", -22.6, -13.6, -51.6, -45.4, DECK + 0.2, "", 6.2)
	zone("Black Run", 5, 12.6, -39.4, -31, DECK + 0.2, "", 6.2)
	zone("Cliff Path", -33, -20, -51, -35, DECK)
	zone("Sun Deck", -36, -14, -35, -21, DECK)
	zone("Ski Racks", -14, -10, -34, -30, DECK)
	zone("Halfway Hut", -11, 5, -35, -17, DECK)
	zone("Traverse", 5, 23.6, -31, -19.6, DECK)
	zone("Ski School", 23, 38.4, -38, -28.8, DECK)
	zone("Deck Doors", -27, -21.4, -20.4, -17, DECK, "entrance_a")
	zone("Gallery", -36, -13, -17, -9.4, DECK)
	zone("Gallery Stair", -36, -31.6, -9, 0, TERRACE + 0.2, "", 6.2)
	zone("Grand Lobby", -36, -13, -9, 8.6, TERRACE)
	zone("Revolving Door", -13, -9, -6, -2, TERRACE, "entrance_a")
	zone("Garden Door", -21.4, -16.4, 8.6, 12.8, TERRACE, "entrance_a")
	zone("Terrace", -24, -6, 12.8, 21, TERRACE)
	zone("Lower Run", -9, -2, -19, -10, TERRACE + 0.2, "", 6.2)
	zone("Cable Square", -9, 1.6, -10, 12, TERRACE)
	zone("Ice Bridge", 1.4, 7.6, -14, -9.8, TERRACE)
	zone("Promenade", 7.6, 24, -15.4, -9, TERRACE)
	zone("Ski Lane", 30.8, 36, -28.8, -20, TERRACE + 0.2, "", 6.2)
	zone("Ski Run", 24, 38.4, -20, -8, TERRACE)
	zone("Platform Stairs", 33.8, 38.2, -8, 1.4, 0.2, "entrance_b", 6.2)
	zone("Crevasse", -2, 8.6, -15.6, 19, 0, "", 2.6)
	zone("Ice Cave", 7, 19.6, 1.6, 8.8, 0, "entrance_b")
	zone("Boarding Hall", 19.6, 38.2, -8, 10.6, 0)
	zone("Turnstiles", 20.4, 25.4, 10.6, 15, 0, "entrance_b")
	zone("Hotel Steps", -21.8, -12, 20, 29, 0.2, "", 6.2)
	zone("Village", -21, 9.6, 19, 34, 0)
	zone("Station Road", 9.6, 28.4, 15, 34, 0)
	zone("Base Camp", -13, 3, 34, 41, 0)
	anchor("Hearth", "plant", Vector3(-24.2, TERRACE, 1.6))
	anchor("Front desk", "plant", Vector3(-21, TERRACE, 3.4))
	anchor("Platform", "plant", Vector3(28.4, 0, 3.4))
	anchor("Behind the cabin", "plant", Vector3(26.4, 0, 0.4))
	anchor("Hut", "default", Vector3(-4, DECK, -25))
	anchor("Deck", "default", Vector3(-24, DECK, -24))
	anchor("Square", "default", Vector3(-7, TERRACE, 3))
	anchor("Hearth smoke", "utility", Vector3(-27, TERRACE, -6))
	anchor("Station smoke", "utility", Vector3(21, 0, -5))
	anchor("Bridge flash", "utility", Vector3(4.8, TERRACE, -12))
	hint("ai_hold", Vector3(-15, TERRACE, 0.6), 90, "A")
	hint("ai_hold", Vector3(-32, TERRACE, 7), 20, "A")
	hint("ai_hold", Vector3(-29, DECK, -11), 200, "A")
	hint("ai_hold", Vector3(36, 0, 8.6), 40, "B")
	hint("ai_hold", Vector3(21.2, 0, 0), 270, "B")
	hint("ai_angle", Vector3(-7.4, TERRACE, 1), 0, "")
	hint("ai_cover", Vector3(3, 0, 28), 0, "")
