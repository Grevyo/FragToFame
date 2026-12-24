extends "res://tools/map_plan_base.gd"
## Authoring session for the official map "Afterhours": a neon district at midnight. The layout and every
## name are original.
##
## The map follows a canal, not a grid of streets. The canal winds through the whole district 3.6 m below it,
## and everything is on, over or beside the water:
##
## - A, the Helix, is a nightclub on the water's edge, sunk to the level of the canal. A balcony looks down on
##   its dance floor, and boats, a stage door and two grand stairs lead in.
## - B, the Night Market, stands on a broad bridge over the canal, with moorings underneath it.
## - The last train of the night has stopped on its viaduct, bending over the water 4 m above the streets: the
##   third level, and the only way over the middle.
## - Streets run crooked along both banks. Anybody may jump down into the canal; five stairs climb out.
##
## Run:  <godot> --headless --path <project> --script res://tools/author_afterhours.gd
## (add `-- --dry-run` to validate and print timings without publishing).

const ROSE := "neon_rose"
const BLUE := "neon_aqua"
const UV := "neon_iris"
const FIRE := "neon_amber"
const MINT := "neon_jade"
const GOLD := "neon_lemon"
const INK := "night_ink"
const ROAD := "night_road"
const TILE := "night_tile"
const HIGH := "night_tower"
const IRON := "rail_iron"
const WOOD := "keep_oak"
const RED := "estate_claret"
const PAPER := "lamp_glass"
const GLASS := "glass"
const WALL := "concrete"
const LINE := "plaster_white"
const WATER := "water"

const CANAL: float = -3.6
const TRAIN: float = 4.0
const BOTTOM: float = -7.0
const CANAL_LINE: Array = [Vector2(-45, -14.5), Vector2(-31, -9.5), Vector2(-16, -9), Vector2(-7, -3.4), Vector2(-3, 9), Vector2(5, 17.6), Vector2(24, 19.5), Vector2(41, 14.5)]
const CANAL_HALF: float = 4.6
const RAIL_LINE: Array = [Vector2(-21, 20.6), Vector2(-9, 11.5), Vector2(-1, 0), Vector2(3.5, -12), Vector2(5.6, -20.6)]

## [name, low end, its level, high end, its level, width]
const SLOPES: Array = [
	["Red Carpet", Vector2(-30.4, -23.5), CANAL, Vector2(-39.6, -23.5), 0.0, 4.4],
	["Green Room", Vector2(-9.4, -23), CANAL, Vector2(-0.2, -23), 0.0, 4.2],
	["Quay Steps", Vector2(-12.7, -1.95), CANAL, Vector2(-18.5, 5.35), 0.0, 4.4],
	["Lantern Steps", Vector2(0.4, 19), CANAL, Vector2(-5.8, 26), 0.0, 4.2],
	["Boat Steps", Vector2(0.9, 6.2), CANAL, Vector2(7.9, 0.1), 0.0, 4.2],
	["Stall Steps", Vector2(10.4, 11.6), CANAL, Vector2(19.7, 11.6), 0.0, 4.0],
	["Ferry Steps", Vector2(37.4, 11.6), CANAL, Vector2(37.4, 2.3), 0.0, 4.2],
]

const YARDS: Array = [
	["Helix", [Vector2(-30.4, -29.6), Vector2(-9.4, -29.6), Vector2(-9.4, -15), Vector2(-30.4, -17.4)], CANAL, INK],
	["Boat Door", [Vector2(-27, -18), Vector2(-22.8, -17.5), Vector2(-22.8, -11), Vector2(-27, -11)], CANAL, INK],
	["Stage Door", [Vector2(-16.4, -17), Vector2(-12.6, -17), Vector2(-12.6, -9), Vector2(-16.4, -10)], CANAL, INK],
	["Balcony", [Vector2(-30.4, -34.6), Vector2(-9.4, -34.6), Vector2(-9.4, -29.6), Vector2(-30.4, -29.6)], 0.0, INK],
	["Cloakroom", [Vector2(-41, -35.5), Vector2(-30.2, -34.2), Vector2(-30.2, -30), Vector2(-41, -30)], 0.0, TILE],
	["Queue", [Vector2(-45.5, -33), Vector2(-39.5, -33), Vector2(-39.5, -20), Vector2(-33, -19.6), Vector2(-33, -14), Vector2(-45.5, -16)], 0.0, ROAD],
	["Boat Landing", [Vector2(3, 12), Vector2(10.6, 9.6), Vector2(10.6, 13.6), Vector2(9, 16)], CANAL, WALL],
	["Ferry Landing", [Vector2(35.3, 17), Vector2(35.3, 11.4), Vector2(39.5, 11.4), Vector2(39.5, 17)], CANAL, WALL],
	["Taxi Rank", [Vector2(-46, 33.5), Vector2(-25, 31.5), Vector2(-22, 38), Vector2(-26, 55), Vector2(-46, 55)], 0.0, TILE],
	["West Street", [Vector2(-42, 34), Vector2(-34, 33), Vector2(-31.4, 21), Vector2(-34, 10), Vector2(-31, -5), Vector2(-42.5, -8), Vector2(-43.5, 4), Vector2(-40, 17)], 0.0, ROAD],
	["Station Square", [Vector2(-32.4, 21), Vector2(-33.2, 12.5), Vector2(-23, 3), Vector2(-14, 2), Vector2(-8.5, 5), Vector2(-5, 14), Vector2(-4, 23), Vector2(-9, 30), Vector2(-18, 32.5), Vector2(-26, 32.6), Vector2(-31, 28)], 0.0, ROAD],
	["Lantern Street", [Vector2(-13, 29), Vector2(-5, 23), Vector2(3, 27), Vector2(10, 27.4), Vector2(17, 23), Vector2(33, 23), Vector2(35, 32), Vector2(21, 36.4), Vector2(4, 34.6), Vector2(-9, 37), Vector2(-17, 32)], 0.0, TILE],
	["Drum Gate", [Vector2(18.4, 2), Vector2(33, 0), Vector2(33, 16), Vector2(18.4, 16)], 0.0, TILE],
	["Ferry Street", [Vector2(31, -5), Vector2(40, -4), Vector2(40, 2.6), Vector2(32, 2.6)], 0.0, ROAD],
	["Shrine Street", [Vector2(15, -26), Vector2(24, -25), Vector2(30, -29), Vector2(35, -20), Vector2(32, -9), Vector2(35, 0), Vector2(32, 3), Vector2(18.4, 5), Vector2(15, -6)], 0.0, ROAD],
	["Hotel Row", [Vector2(0.6, -21.4), Vector2(9, -26.6), Vector2(17, -26), Vector2(17, -8), Vector2(19, 0), Vector2(8, 4), Vector2(0, -3), Vector2(-3, -9), Vector2(-1, -16)], 0.0, ROAD],
	["North Street", [Vector2(-9.6, -35), Vector2(12, -38.5), Vector2(12, -26), Vector2(4, -20.6), Vector2(-0.4, -20.8), Vector2(-0.4, -26.6), Vector2(-9.6, -30)], 0.0, ROAD],
	["Police Box", [Vector2(11, -39), Vector2(22, -40), Vector2(37, -37), Vector2(37, -25), Vector2(24, -24.4), Vector2(11, -25.4)], 0.0, TILE],
]

## Buildings standing in the streets: [outline, height, material].
const ISLES: Array = [
	# The west side: a flatiron and the arcade's two halves, with an alley between.
	[[Vector2(-39.6, 27), Vector2(-36.4, 28.6), Vector2(-35.4, 21), Vector2(-38, 18)], 7.0, RED],
	[[Vector2(-39.8, 9), Vector2(-37, 11), Vector2(-36.4, 3), Vector2(-39.8, 1.4)], 8.0, "blue_zinc"],
	[[Vector2(-28.6, 17.4), Vector2(-21, 10.4), Vector2(-17.4, 13.2), Vector2(-25, 19.8)], 3.4, "rail_louvers"],
	[[Vector2(-27, 26), Vector2(-20, 24.6), Vector2(-18, 29), Vector2(-25, 29.6)], 7.0, RED],
	[[Vector2(-14.4, 21.6), Vector2(-9.6, 17), Vector2(-7.6, 20), Vector2(-9.4, 25), Vector2(-13, 26.4)], 8.0, "rail_brick"],
	[[Vector2(-16.6, 6.6), Vector2(-12, 5.4), Vector2(-11.4, 9.2), Vector2(-15.2, 10.6)], 3.2, IRON],
	[[Vector2(-41, 21), Vector2(-39, 20.4), Vector2(-38.4, 25), Vector2(-41, 25)], 6.0, IRON],
	[[Vector2(-37.4, -6), Vector2(-34.4, -5.4), Vector2(-34.6, -1.6), Vector2(-37.6, -1.6)], 3.0, "flaked_teal"],
	[[Vector2(-33.4, 14), Vector2(-31.4, 14.4), Vector2(-31.6, 18.4), Vector2(-33.4, 18.4)], 5.0, "blue_zinc"],
	[[Vector2(-26, -32.8), Vector2(-22.6, -32.8), Vector2(-22.6, -30.4), Vector2(-26, -30.4)], 2.6, INK],
	[[Vector2(-16.4, -34.7), Vector2(-13, -34.7), Vector2(-13, -32.4), Vector2(-16.4, -32.4)], 2.6, INK],
	[[Vector2(9, -38.6), Vector2(12.4, -38.6), Vector2(12.4, -34.6), Vector2(9, -34.6)], 6.0, WALL],
	[[Vector2(20.6, -36), Vector2(23.2, -36), Vector2(23.2, -31.6), Vector2(20.6, -31.6)], 3.0, IRON],
	[[Vector2(-0.4, -12), Vector2(3, -13), Vector2(3.6, -9), Vector2(0.4, -8.4)], 3.4, IRON],
	[[Vector2(26.4, -1), Vector2(30, -1), Vector2(30, 1.6), Vector2(26.4, 1.6)], 3.0, "rail_louvers"],
	[[Vector2(21.4, 24.4), Vector2(24.4, 24.4), Vector2(24.4, 27), Vector2(21.4, 27)], 2.7, WOOD],
	[[Vector2(-34, 39), Vector2(-30, 38), Vector2(-29.4, 40.6), Vector2(-33.6, 41.4)], 2.6, INK],
	# Lantern Street.
	[[Vector2(-6, 30.4), Vector2(0, 29.4), Vector2(1, 32), Vector2(-5, 33.4)], 6.0, WOOD],
	[[Vector2(6, 29.4), Vector2(12.4, 29.6), Vector2(12.4, 32.4), Vector2(6, 32)], 6.0, RED],
	[[Vector2(17, 27.6), Vector2(20.4, 27.4), Vector2(20.4, 32), Vector2(17, 32)], 5.0, WOOD],
	[[Vector2(27, 28), Vector2(30.4, 27.4), Vector2(31, 30.4), Vector2(27.4, 31)], 2.6, RED],
	# The defenders' side.
	[[Vector2(20.4, 4), Vector2(25, 3.4), Vector2(25.4, 6.6), Vector2(20.6, 7)], 5.4, WOOD],
	[[Vector2(33, 0.2), Vector2(35, 0.2), Vector2(35, 2.4), Vector2(33, 2.4)], 3.0, "flaked_teal"],
	[[Vector2(18.2, -2.6), Vector2(21.8, -2.4), Vector2(22, 1.2), Vector2(18.4, 1.4)], 7.0, "rail_brick"],
	[[Vector2(18.5, 16.2), Vector2(20, 16.2), Vector2(20, 20.8), Vector2(18.5, 20.8)], 2.6, RED],
	[[Vector2(29.4, 6), Vector2(33, 6), Vector2(33, 10.4), Vector2(29.4, 10.4)], 6.0, RED],
	[[Vector2(20, -20), Vector2(26, -21.6), Vector2(28.4, -12), Vector2(26, -4), Vector2(21, -4.6)], 9.0, INK],
	[[Vector2(8.6, -18.2), Vector2(13.4, -17.2), Vector2(12.4, -10), Vector2(9, -11.6)], 9.0, "blue_zinc"],
	[[Vector2(9.4, -7.4), Vector2(14, -6), Vector2(14.6, -2), Vector2(11, -2.6)], 7.0, IRON],
	[[Vector2(-0.6, -34), Vector2(4.2, -34.6), Vector2(4.2, -28), Vector2(1, -27)], 7.0, "flaked_teal"],
	[[Vector2(16, -38), Vector2(19.6, -38), Vector2(19.6, -33.4), Vector2(16, -33.4)], 4.0, INK],
	[[Vector2(14.6, -29.6), Vector2(18.4, -30.2), Vector2(18.8, -27.4), Vector2(15, -26.8)], 5.0, WALL],
	[[Vector2(-43.6, -27.4), Vector2(-41.6, -27.4), Vector2(-41.6, -23), Vector2(-43.6, -23)], 5.0, INK],
]


func _official_id() -> String:
	return "map_f2f_afterhours"


func _revision() -> int:
	return 2


func _build() -> void:
	controller.set_metadata("Afterhours", "F2F official",
		"A neon district wrapped round a sunken canal, at midnight. A is a nightclub on the water's edge; B is a night market on a bridge. The last train has stopped on its viaduct over the middle, crooked streets follow both banks, and anybody can drop into the canal.")
	controller.set_lighting({"sun_yaw": 215.0, "sun_pitch": 52.0, "sun_energy": 0.48, "sun_color": "aebcff",
		"ambient_color": "8492d8", "ambient_energy": 1.25, "haze": 0.48, "sky": "neon_night"})
	_plan()
	layer("Streets")
	lay_ground(BOTTOM, func(entry: Dictionary) -> String: return "rail_brick" if float(entry["level"]) > CANAL else WALL)
	for slope: Array in SLOPES:
		slope_piece(slope, "stairs", WALL)
	layer("City blocks")
	fill(13.0, BOTTOM, _block_style, WALL)
	for row: Array in ISLES:
		isle(row[0], 0.0, float(row[1]), str(row[2]))
	layer("Helix")
	_club()
	layer("Water")
	_canal()
	layer("Bridges")
	_bridges()
	layer("The last train")
	_train()
	_dress()
	layer("Gameplay")
	_match()
	layer("Tactics")
	_tactics()
	flush()


func _canal_shape() -> PackedVector2Array:
	return ShapeTools.clean(Geometry2D.offset_polyline(PackedVector2Array(CANAL_LINE), CANAL_HALF, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT)[0])


func _plan() -> void:
	for slope: Array in SLOPES:
		open_ground(str(slope[0]), strip(slope[1], slope[3], float(slope[5])), float(slope[2]), WALL, true)
		_areas[-1]["high"] = slope[4]
	open_ground("Canal", _canal_shape(), CANAL, WATER)
	for yard: Array in YARDS:
		open_ground(str(yard[0]), PackedVector2Array(yard[1] as Array), float(yard[2]), str(yard[3]))
	# Nothing may be built through the viaduct: the ground under it is street, open to the canal.
	open_ground("Viaduct", strip(RAIL_LINE[2], RAIL_LINE[3], 5.4), 0.0, ROAD)


func _block_style(middle: Vector2, _level: float) -> Array:
	if Rect2(-33, -38, 26, 26).has_point(middle):
		return [8.0, INK]
	var pick := ShapeTools.share(middle, 3)
	return [7.0 + pick * 9.0, [HIGH, INK, "blue_zinc", IRON, "rail_brick", HIGH, "flaked_teal", RED][int(pick * 7.99)]]


# --- the canal ------------------------------------------------------------------------------------

func _canal() -> void:
	# Pleasure boats and barges moored along one bank: the cover of the canal.
	_boat(0, 0.36, 1, 8.0)
	_boat(1, 0.62, 1, 8.4)
	_boat(3, 0.42, 1, 7.0)
	_boat(5, 0.32, 1, 7.4)
	_boat(6, 0.5, 1, 5.4)
	for i: int in CANAL_LINE.size() - 1:
		var a: Vector2 = CANAL_LINE[i]
		var b: Vector2 = CANAL_LINE[i + 1]
		for t: float in [0.25, 0.75]:
			var at := a.lerp(b, t)
			lamp(Vector3(at.x, CANAL + 2.5, at.y), 2.4, 10, ["1ccfff", "a257ff", "ff3273"][(i * 2 + int(t * 2)) % 3])


func _boat(leg: int, t: float, side: int, long: float) -> void:
	var a: Vector2 = CANAL_LINE[leg]
	var b: Vector2 = CANAL_LINE[leg + 1]
	var ahead := (b - a).normalized()
	var beam := Vector2(-ahead.y, ahead.x) * float(side)
	var at := a.lerp(b, t) + beam * 2.75
	var half := long / 2.0
	isle([at - ahead * half - beam * 1.5, at + ahead * (half - 1.3) - beam * 1.5, at + ahead * half, at + ahead * (half - 1.3) + beam * 1.5, at - ahead * half + beam * 1.5], CANAL, 1.0, RED)
	isle([at - ahead * (half - 0.7) - beam * 1.25, at + ahead * (half - 1.9) - beam * 1.25, at + ahead * (half - 1.9) + beam * 1.25, at - ahead * (half - 0.7) + beam * 1.25], CANAL + 1.0, 1.8, WOOD)
	var middle := at - ahead * 0.6
	put("block", Vector3(middle.x, CANAL + 2.8, middle.y), Vector3(long - 2.0, 0.16, 3.1), -rad_to_deg(ahead.angle()), {}, INK)
	for s: float in [-1.0, 1.0]:
		var edge := middle + beam * 1.31 * s
		run(edge - ahead * (half - 1.5), edge + ahead * (half - 1.5), 0.08, 0.85, CANAL + 1.5, PAPER)
		run(edge - ahead * (half - 1.2), edge + ahead * (half - 1.2), 0.12, 0.09, CANAL + 1.36, GOLD)
		run(edge - ahead * (half - 1.4), edge + ahead * (half - 1.4), 0.14, 0.1, CANAL + 1.9, WOOD)
		for i: int in int(long / 1.3):
			var hang := edge + beam * s * 0.2 + ahead * (float(i) * 1.2 - half + 1.4)
			_lantern(hang.x, hang.y, CANAL + 2.02, FIRE if i % 2 else PAPER)
	lamp(Vector3(middle.x, CANAL + 3.2, middle.y) - Vector3(beam.x, 0, beam.y) * 2.4, 2.4, 8, "ff9963")


# --- bridges --------------------------------------------------------------------------------------

func _bridges() -> void:
	deck(PackedVector2Array([Vector2(-38.6, -5), Vector2(-34, -5), Vector2(-34, -18), Vector2(-38.6, -18)]), 0.0, WOOD)
	for x: float in [-38.5, -34.1]:
		run(Vector2(x, -16.4), Vector2(x, -7.4), 0.16, 1.0, 0.0, RED)
		run(Vector2(x, -16.4), Vector2(x, -7.4), 0.24, 0.1, 1.0, ROSE)
		for z: float in [-16.4, -7.4]:
			_box(x, z, 0.4, 0.4, 1.5, INK)
			_lantern(x, z, 1.55, FIRE)
	deck(PackedVector2Array([Vector2(18.4, 14), Vector2(32, 14), Vector2(32, 25), Vector2(18.4, 25)]), 0.0, TILE)
	for x: float in [18.5, 31.9]:
		run(Vector2(x, 15.6), Vector2(x, 23.4), 0.2, 1.05, 0.0, RED)
		run(Vector2(x, 15.6), Vector2(x, 23.4), 0.3, 0.1, 1.05, FIRE)
	for x: float in [21.6, 28.6]:
		lamp(Vector3(x, -1.1, 19.4), 2.4, 9, "ff9963")


# --- the last train -------------------------------------------------------------------------------

func _train() -> void:
	var line := PackedVector2Array(RAIL_LINE)
	deck(ShapeTools.clean(Geometry2D.offset_polyline(line, 2.1, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT)[0]), TRAIN, "deck_alloy")
	slope_piece(["", Vector2(-30.2, 27.0), 0.0, Vector2(-20.9, 20.55), TRAIN, 3.4], "stairs", "steel_grating")
	slope_piece(["", Vector2(8.45, -32.2), 0.0, Vector2(5.6, -20.6), TRAIN, 3.4], "stairs", "steel_grating")
	for leg: int in 4:
		var a := line[leg]
		var b := line[leg + 1]
		var ahead := (b - a).normalized()
		var side := Vector2(-ahead.y, ahead.x)
		for s: float in [-1.0, 1.0]:
			var edge := side * s * 2.0
			run(a + edge, b + edge, 0.22, 0.12, TRAIN - 0.52, ROSE if s > 0 else BLUE)
			if leg in [0, 3]:
				# The two platforms: a rail, a canopy and the name of the line.
				var from := a + edge + ahead * (2.6 if leg == 0 else 1.0)
				var to := b + edge - ahead * (1.0 if leg == 0 else 3.4)
				run(from, to, 0.12, 1.05, TRAIN, IRON)
				run(from, to, 0.16, 0.08, TRAIN + 1.05, GOLD)
				for t: float in [0.1, 0.9]:
					var post := from.lerp(to, t)
					_box(post.x, post.y, 0.22, 0.22, 3.1, IRON, TRAIN)
			else:
				_carriage_side(a, b, edge, leg, s)
		var middle := (a + b) / 2.0
		var length := a.distance_to(b)
		var turn := -rad_to_deg(ahead.angle())
		if leg in [0, 3]:
			put("block", Vector3(middle.x, TRAIN + 3.1, middle.y), Vector3(length - 4.4, 0.2, 5.0), turn, {}, IRON)
			_front(middle.x + side.x * 2.5, middle.y + side.y * 2.5, turn)
			_text("02    夜行線  /  NIGHT LINE", 0, TRAIN + 2.2, minf(length - 5, 5.6), 0.86, INK, 0.1)
			_front(middle.x - side.x * 2.5, middle.y - side.y * 2.5, turn + 180)
			_text("02    夜行線  /  NIGHT LINE", 0, TRAIN + 2.2, minf(length - 5, 5.6), 0.86, INK, 0.1)
			lamp(Vector3(middle.x, TRAIN + 2.6, middle.y), 3.0, 9, "b1e8ff")
		else:
			put("block", Vector3(middle.x, TRAIN + 3.05, middle.y), Vector3(length - 0.7, 0.3, 4.35), turn, {}, "deck_seam")
			for t: float in [0.25, 0.75]:
				var at := a.lerp(b, t)
				lamp(Vector3(at.x, TRAIN + 2.5, at.y), 2.0, 7, "b8f1ff")
			for s: float in [-1.0, 1.0]:
				run(a + ahead * 0.8 + side * s * 1.3, b - ahead * 0.8 + side * s * 1.3, 0.15, 0.08, TRAIN + 2.96, PAPER)
			# One block of seats a carriage, on alternate sides, breaks the view down the train.
			var seat := a.lerp(b, 0.36 if leg == 1 else 0.62) + side * (1.15 if leg == 1 else -1.15)
			put("block", Vector3(seat.x, TRAIN, seat.y), Vector3(1.8, 2.5, 1.5), turn, {}, IRON)
		lamp(Vector3(middle.x, TRAIN - 1.0, middle.y), 2.4, 9, "5aabff" if leg % 2 else "ee6dfc")
	# Piers, clear of the streets and the towpath.
	for at: Vector2 in [Vector2(-14.6, 15.6), Vector2(-9.6, 12.2), Vector2(1.2, -3.0), Vector2(3.6, -13.6)]:
		var low := area_at(at)
		var base := float(low["level"]) if not low.is_empty() else 0.0
		isle([at + Vector2(-0.6, -0.6), at + Vector2(0.6, -0.6), at + Vector2(0.6, 0.6), at + Vector2(-0.6, 0.6)], base, TRAIN - 0.4 - base, WALL)


## One side of a carriage: walls with a lit window band, and an open pair of doors.
func _carriage_side(a: Vector2, b: Vector2, edge: Vector2, leg: int, s: float) -> void:
	var length := a.distance_to(b)
	var ahead := (b - a) / length
	var door := length * (0.62 if (s > 0) == (leg == 1) else 0.34)
	for part: Vector2 in [Vector2(0.4, door - 1.2), Vector2(door + 1.2, length - 0.4)]:
		var from := a + ahead * part.x + edge
		var to := a + ahead * part.y + edge
		run(from, to, 0.2, 1.0, TRAIN, "deck_alloy")
		run(from, to, 0.1, 1.2, TRAIN + 1.0, GLASS)
		run(from, to, 0.2, 0.9, TRAIN + 2.2, "deck_alloy")
		run(from, to, 0.26, 0.14, TRAIN + 0.84, BLUE)
		run(from, to, 0.26, 0.1, TRAIN + 2.24, PAPER)
		for i: int in int(from.distance_to(to) / 1.9) + 1:
			var post := from + ahead * minf(1.9 * float(i) + 0.1, from.distance_to(to) - 0.1)
			put("block", Vector3(post.x, TRAIN + 1.0, post.y), Vector3(0.2, 1.2, 0.2), -rad_to_deg(ahead.angle()), {}, "deck_alloy")
	var sign_at := a + ahead * door + edge * 1.06
	_front(sign_at.x, sign_at.y, -rad_to_deg(ahead.angle()) + (0.0 if (edge.dot(Vector2(-ahead.y, ahead.x)) > 0) else 180.0))
	_text("終電   /   LAST TRAIN", 0, TRAIN + 2.35, 3.6, 0.5, INK, 0.1)


# --- the Helix ------------------------------------------------------------------------------------

func _club() -> void:
	# The DJ stands under the balcony; booths and speaker stacks break the floor.
	isle([Vector2(-22.4, -29.6), Vector2(-17.6, -29.6), Vector2(-17.6, -28), Vector2(-22.4, -28)], CANAL, 1.3, INK)
	isle([Vector2(-27.6, -27), Vector2(-24.4, -27.8), Vector2(-23.6, -25), Vector2(-26.8, -24.2)], CANAL, 2.5, INK)
	isle([Vector2(-15.4, -26), Vector2(-12.6, -26), Vector2(-12.6, -22.8), Vector2(-15.4, -22.8)], CANAL, 2.8, IRON)
	isle([Vector2(-21, -19.4), Vector2(-17.8, -19), Vector2(-18, -17), Vector2(-21.2, -17.2)], CANAL, 1.25, INK)
	mass("roof", -30.6, -9.2, -34.8, -14.8, 0.4, INK, 5.0)
	# Walls over every way in, so the club is a room and not a yard.
	solid(PackedVector2Array([Vector2(-30.6, -25.7), Vector2(-30.0, -25.7), Vector2(-30.0, -21.3), Vector2(-30.6, -21.3)]), -1.1, 6.1, INK)
	solid(PackedVector2Array([Vector2(-9.7, -25.1), Vector2(-9.1, -25.1), Vector2(-9.1, -20.9), Vector2(-9.7, -20.9)]), -1.1, 6.1, INK)
	solid(PackedVector2Array([Vector2(-27.1, -16.4), Vector2(-22.7, -16.4), Vector2(-22.7, -13.4), Vector2(-27.1, -13.4)]), -0.8, 5.8, INK)
	solid(PackedVector2Array([Vector2(-16.5, -15.4), Vector2(-12.5, -15.4), Vector2(-12.5, -12.6), Vector2(-16.5, -12.6)]), -0.8, 5.8, INK)
	# The balcony rail.
	for span: Vector2 in [Vector2(-30.2, -21.4), Vector2(-18.6, -9.6)]:
		run(Vector2(span.x, -29.75), Vector2(span.y, -29.75), 0.2, 1.0, 0.0, INK)
		run(Vector2(span.x, -29.72), Vector2(span.y, -29.72), 0.26, 0.1, 1.0, ROSE)
	run(Vector2(-30.2, -29.5), Vector2(-9.6, -29.5), 0.1, 0.16, -0.5, UV)
	_helix()


func _ring(at: Vector3, r: float, mat: String) -> void:
	var vertices: Array = []
	var triangles: Array = []
	for i: int in 40:
		var a := i * TAU / 40
		for radius: float in [r, r * 0.93]:
			vertices.append([at.x + cos(a) * radius, at.y + sin(a) * radius, at.z])
		var j := i * 2
		var k := (j + 2) % 80
		triangles.append_array([j, k, k + 1, j, k + 1, j + 1])
	brush(vertices, triangles, mat)


func _helix() -> void:
	# The sign fills the wall behind the balcony, and is seen from the whole floor.
	_ring(Vector3(-20, 2.5, -34.4), 2.3, UV)
	_ring(Vector3(-20, 2.5, -34.37), 1.98, ROSE)
	_ring(Vector3(-20, 2.5, -34.34), 1.66, BLUE)
	_front(-20, -34.6, 0)
	_text("H E L I X", 0, 2.0, 5.6, 1.1, INK, 0.36)
	_text("ナイトクラブ", 0, 1.4, 3.2, 0.6, INK, 0.36)
	for i: int in 15:
		var t := (i - 7) * 1.25
		if absf(t) > 3.4:
			_trim(t, 0.5, 0.36, 1.2 + 2.4 * absf(sin(i * 23.1)), BLUE if i % 3 == 0 else ROSE, 0.2)
	_front(-20, -28, 0)
	_text("A   /   MAIN STAGE", 0, CANAL + 0.15, 4.4, 0.5, INK, 0.08)
	for i: int in 21:
		_trim(i * 0.21 - 2.1, CANAL + 0.72, 0.14, 0.18 + (i * 3 % 8) * 0.05, UV if i % 2 else BLUE, 0.06)
	# The dance floor.
	for i: int in 8:
		_box(-20, -26.6 + 1.22 * i, 9, 0.06, 0.05, UV, CANAL - 0.035)
	for i: int in 8:
		_box(-24.4 + 1.25 * i, -22.4, 0.06, 8.6, 0.05, ROSE, CANAL - 0.035)
	for i: int in 5:
		var r := 1.8 + i * 1.15
		for side: int in [-1, 1]:
			_box(-20, -22.4 + side * r, r * 2, 0.12, 0.11, UV if i % 2 else ROSE, 4.85)
			_box(-20 + side * r, -22.4, 0.12, r * 2, 0.11, UV if i % 2 else ROSE, 4.85)
	for side: float in [-1.0, 1.0]:
		for y: float in [0.75, 2.1]:
			_ring(Vector3(-14, CANAL + y, -24.4 + side * 1.65), 0.58, UV)
			_ring(Vector3(-14, CANAL + y, -24.4 + side * 1.67), 0.36, ROSE)
	for row: Array in [[-26, -21, UV], [-20, -23, ROSE], [-13, -19, BLUE], [-12, -28, UV], [-27, -28.4, ROSE], [-20, -18.4, BLUE]]:
		lamp(Vector3(row[0], CANAL + 4.4, row[1]), 3.8, 12, COLOURS[row[2]])
	for x: float in [-27, -20, -13]:
		lamp(Vector3(x, 3.6, -32), 2.6, 9, "fab0ff")
	# What each way in says.
	_front(-24.9, -13.4, 0)
	_text("A    /    HELIX", 0, 0.5, 4.0, 1.1, UV, 0.06)
	_trim(0, -0.75, 4.2, 0.12, ROSE, 0.1)
	_front(-14.5, -12.6, 0)
	_text("楽屋  /  STAGE  DOOR", 0, 0.1, 3.7, 0.8, INK, 0.06)
	_trim(0, -0.75, 3.8, 0.12, BLUE, 0.1)
	_front(-30.6, -23.5, -90)
	_text("H E L I X", 0, 2.0, 4.0, 1.2, INK, 0.06)
	_trim(0, -1.0, 4.2, 0.14, ROSE, 0.1)
	_front(-9.1, -23, 90)
	_text("A    ↓    HELIX", 0, 2.0, 3.9, 1.0, UV, 0.06)
	_trim(0, -1.0, 4.0, 0.14, BLUE, 0.1)


# --- dressing -------------------------------------------------------------------------------------

func _dress() -> void:
	layer("Tower district")
	_skyline()
	layer("Shopfronts")
	_fronts()
	layer("Quays")
	_quays()
	layer("Night market")
	_festival()
	layer("Street furniture")
	_street()


func _skyline() -> void:
	for side: int in [-1, 1]:
		for i: int in 12:
			var u := i * 14 - 77
			var h := 16 + (i * 13 + 19 * side + 40) % 34
			for axis: int in 2:
				var x := u if axis == 0 else side * 76
				var z := side * 74 + 6 if axis == 0 else u + 6
				var top := h + axis * 8
				_box(x, z, 12, 12, top, HIGH)
				_box(x, z, 12.2, 12.2, 0.22, ROSE if i % 3 == 0 else BLUE, top - 1)
				_box(x, z, 5, 5, 3, IRON, top)
				_box(x, z, 0.24, 0.24, 6, IRON, top + 3)
				_box(x, z, 0.37, 0.37, 0.39, ROSE, top + 9)
	# Every city block carries a cornice, and most of them a tower set back from the street.
	for entry: Dictionary in _blocks:
		var shape := entry["shape"] as PackedVector2Array
		var top := float(entry["top"])
		if top < 5.0:
			continue
		var pick := ShapeTools.share(centre_of(shape), 5)
		cap(shape, top, 0.24, 0.12, "deck_seam")
		if entry["isle"] and pick < 0.4:
			continue
		for inner: PackedVector2Array in Geometry2D.offset_polygon(shape, -1.3):
			if absf(ShapeTools.area(inner)) > 9.0:
				solid(ShapeTools.clean(inner), top + 0.24, 4.0 + pick * 12.0, HIGH)
				cap(inner, top + 4.24 + pick * 12.0, 0.2, 0.05, [ROSE, BLUE, UV][int(pick * 2.99)])


func _angle_to(facing: Vector2) -> float:
	return -rad_to_deg(Vector2(facing.y, -facing.x).angle())


## Dresses every wall by what it looks onto: shops on the streets, brick and pipes on the water.
func _fronts() -> void:
	var count := 0
	for face: Dictionary in faces():
		if face["slope"] or str(face["area"]) in ["Helix", "Balcony", "Boat Door", "Stage Door"] or float(face["base"]) > BOTTOM and float(face["base"]) < 0.0:
			continue
		var a: Vector2 = face["a"]
		var b: Vector2 = face["b"]
		var length := a.distance_to(b)
		var level := float(face["level"])
		var tall := float(face["top"]) - level
		var middle := (a + b) / 2.0
		var facing: Vector2 = face["out"]
		var turn := _angle_to(facing)
		if level < 0.0:
			_front(middle.x, middle.y, turn)
			_trim(0, 0, length, 0.5, WALL, 0.03, 0.12)
			_trim(0, 3.1 + CANAL, length, 0.1, [BLUE, UV, ROSE][count % 3], 0.1)
			if length > 3.0 and tall > 7.0:
				_trim(0, 1.2, length * 0.8, 1.5, GLASS, 0.06)
				_trim(0, 1.1, length * 0.84, 0.1, PAPER, 0.12)
			count += 1
			continue
		if tall < 5.1:
			_front(middle.x, middle.y, turn)
			_trim(0, tall - 0.16, length, 0.12, FIRE if face["material"] in [RED, WOOD] else [BLUE, ROSE, MINT][count % 3], 0.05)
			if length > 2.6 and tall > 2.4:
				var words: Array = NAMES[(count * 7) % NAMES.size()]
				_text(str(words[0]), 0, tall - 1.35, minf(length - 0.4, 2.6), 0.95, INK, 0.08)
			count += 1
			continue
		if length < 2.6:
			continue
		if length < 4.4:
			var advert: Array = NAMES[(count * 4 + 3) % NAMES.size()]
			_front(middle.x, middle.y, turn)
			_trim(0, 0.57, 2.35, 3.44, advert[2], 0.08)
			_text(advert[0], 0, 1.72, 2.16, 2.19, INK, 0.18)
			_text(advert[1], 0, 0.65, 2.16, 1.04, INK, 0.18)
			_lit(0, 2.48, advert[2], 1.4, 6)
			count += 1
			continue
		var shops := maxi(int(length / 6.4), 1)
		for i: int in shops:
			var at := a.lerp(b, (float(i) + 0.5) / float(shops))
			_shop(at.x, at.y, turn, minf(length / float(shops) - 0.3, 8.0), count, tall)
			count += 1


func _shop(x: float, z: float, angle: float, width: float, n: int, tall: float) -> void:
	_front(x, z, angle)
	var data: Array = NAMES[(n * 4) % NAMES.size()]
	var colour := str(data[2])
	var rail := width * 0.5 - 0.24
	var accent := n % 3
	_trim(0, 0, width, 4.8, INK, 0.035)
	_trim(0, 0.4, width - 0.45, 2.36, "rail_louvers" if accent == 1 else GLASS, 0.12)
	_trim(0, 0.11, width - 0.12, 0.15, colour, 0.14)
	for i: int in [-1, 1]:
		_trim(rail * i, 0, 0.24, 4.9, IRON, 0.16, 0.26)
		_trim(rail * i, 0.1, 0.075, 4.6, colour, 0.32)
		_trim(rail * i * 0.4, 0.4, 0.12, 2.5, "brass", 0.21)
	_trim(0, 2.68, width, 0.23, INK, 0.38, 0.84)
	_trim(0, 2.8, width, 0.095, colour, 0.83)
	_trim(0, 3, width - 0.18, 1.64, colour, 0.18)
	_text(data[0], 0, 3.5, width - 0.36, 1.06, INK, 0.26)
	_text(data[1], 0, 3.08, width - 0.36, 0.45, INK, 0.26)
	if accent == 0:
		for i: int in 5:
			_trim((i - 2) * width * 0.169, 2.02, width * 0.159, 0.63, RED, 0.42)
		_text("営 業 中", 0, 1.13, 1.49, 0.55, INK, 0.28)
	elif accent == 2:
		_trim(0, 2.17, width - 0.4, 0.09, PAPER, 0.21)
		_trim(-width * 0.32, 0.7, width * 0.17, 1.15, "cloth_red", 0.22)
		_text("24", width * 0.3, 1.26, 0.86, 0.78, colour, 0.25)
	_lit(0, 2.8, colour, 2.65, 8, 1.35)
	if tall < 6.9:
		return
	_trim(0, 4.75, width + 0.12, 0.25, "deck_seam", 0.22, 0.62)
	for i: int in [-1, 1]:
		_trim(i * width * 0.23, 5.2, width * 0.39, 1.35, GLASS, 0.08)
		_trim(i * width * 0.23, 6.45, width * 0.39, 0.08, PAPER if i == 1 else colour, 0.15)
	if n % 2 == 0:
		_blade(rail - 0.5, 5.1, n + 3)


## The edges of the streets over the water: a low kerb to vault, and light under the lip.
func _quays() -> void:
	var count := 0
	for edge: Dictionary in ledges():
		var a: Vector2 = edge["a"]
		var b: Vector2 = edge["b"]
		var out: Vector2 = edge["out"]
		if str(edge["area"]) == "Balcony":
			continue
		run(a - out * 0.14, b - out * 0.14, 0.26, 0.32, 0.0, WALL)
		run(a + out * 0.06, b + out * 0.06, 0.1, 0.12, -0.34, [BLUE, ROSE, UV][count % 3])
		run(a + out * 0.05, b + out * 0.05, 0.1, 0.5, CANAL, WALL)
		var length := a.distance_to(b)
		for i: int in int(length / 4.0):
			var at := a.lerp(b, (float(i) + 0.5) / float(int(length / 4.0))) - out * 0.14
			_box(at.x, at.y, 0.16, 0.16, 0.9, IRON, 0.3)
			_lantern(at.x, at.y, 1.22, PAPER if i % 2 else FIRE)
		count += 1


func _festival() -> void:
	# Paper lanterns over the bridge, a drum tower above the middle of it and a gate at each end.
	for z: float in [16, 19.4, 22.8]:
		_box(25.2, z, 14.4, 0.1, 0.12, INK, 5.9)
		for i: int in 10:
			var x := 18.9 + 1.4 * i
			if z == 19.4 and absf(x - 25.2) < 1.9:
				continue
			var drop := 0.3 + absf(sin(PI * i / 9)) * 1.1
			_box(x, z, 0.06, 0.06, drop, INK, 5.94 - drop)
			_lantern(x, z, 5.15 - drop, PAPER if i % 3 == 0 else FIRE)
	for z: float in [14.2, 24.8]:
		for x: float in [18.6, 31.8]:
			_box(x, z, 0.6, 0.6, 5.6, RED)
			_box(x, z, 0.74, 0.74, 0.7, INK)
		_box(25.2, z, 15.4, 0.5, 0.44, RED, 4.7)
		_box(25.2, z, 16.4, 0.7, 0.3, INK, 5.6)
		_front(25.2, z, 180 if z < 20 else 0)
		_text("B    /    夜 市", 0, 3.5, 5.2, 1.15, INK, 0.3)
		_front(25.2, z, 0 if z < 20 else 180)
		_text("祭    /    YOI", 0, 3.6, 5.0, 1.0, INK, 0.3)
	put("column", Vector3(25.2, 4.2, 19.4), Vector3(2.6, 1.9, 2.6), 0, {}, RED)
	for y: float in [4.1, 6.0]:
		put("column", Vector3(25.2, y, 19.4), Vector3(2.8, 0.19, 2.8), 0, {}, "brass")
	for x: float in [21, 29.4]:
		for z: float in [16.6, 22.4]:
			lamp(Vector3(x, 3.2, z), 3.3, 10, "ff9963" if x < 28 else "ff5663")
	# Stalls: open counters under striped awnings, never taller than a crouch at the site itself.
	isle([Vector2(27.6, 15.4), Vector2(31, 15.4), Vector2(31, 17), Vector2(27.6, 17)], 0.0, 1.15, WOOD)
	isle([Vector2(28.8, 20.4), Vector2(30.6, 20.4), Vector2(30.6, 22.8), Vector2(28.8, 22.8)], 0.0, 2.4, RED)
	_box(29.3, 16.2, 3.8, 2.2, 0.14, "cloth_red", 2.75)
	for x: float in [27.7, 30.9]:
		_box(x, 17.1, 0.1, 0.1, 2.75, WOOD)
	for i: int in 5:
		put("column", Vector3(27.9 + 0.7 * i, 1.15, 16.3), Vector3(0.3, 0.2, 0.3), 0, {}, LINE)
	# Strings of lanterns across Lantern Street and the Drum Gate.
	for row: Array in [[-10, 31, 5.6], [4, 28.4, 5.8], [14.6, 31, 5.6], [24, 31.6, 5.4], [26.6, 8.6, 5.4], [31, 13, 5.2]]:
		for i: int in 5:
			_lantern(float(row[0]) + 0.5 * i, float(row[1]) - 2.6 + 1.3 * i, float(row[2]) - 1.0 - absf(sin(PI * i / 4.0)) * 0.4, FIRE if i % 2 else PAPER)
		cable(Vector3(float(row[0]), float(row[2]), float(row[1]) - 2.6), Vector3(float(row[0]) + 2.0, float(row[2]), float(row[1]) + 2.6), 0.06, INK)
		lamp(Vector3(float(row[0]) + 1, 3.6, row[1]), 2.4, 9, "ff9963")


func _street() -> void:
	_marquee()
	for row: Array in [[-38, 40], [-30, 50], [-42, 29], [-37, 14], [-41, -3], [-42, -20], [-36, -32], [-24, 7], [-29, 22], [-16, 27], [-6, 16], [-2, 27], [10, 34], [24, 25.6], [33, 26],
			[28, 11.6], [20, 9], [24, 1.6], [35, -1.6], [30, -16], [18, -14], [17, -22.6], [5.6, -6], [-1, -15], [6, -15], [-4.6, -32], [8.6, -30.4], [22, -28], [31, -30], [14, -33]]:
		lamp(Vector3(row[0], 3.9, row[1]), 2.6, 12, "adc8ff")
	for row: Array in [[-31.9, 35.4, 0, ROSE], [28.2, 11.4, 0, BLUE], [10.4, 0.8, 0, MINT]]:
		var at := Vector2(row[0], row[1])
		if area_at(at).is_empty() or is_blocked(at, 0.0):
			continue
		_vendor(at.x, at.y, float(row[2]), str(row[3]))
	# A zebra crossing before the square, and the police box over the defenders' heads.
	for i: int in 8:
		_box(-37.2 + i * 0.81, 30.6, 0.34, 3.0, 0.05, LINE, -0.035)
	_front(17.8, -33.4, 0)
	_text("交番    /    POLICE", 0, 2.7, 3.4, 0.9, INK, 0.1)


## The name of the map, on the building behind the attackers' taxi rank.
func _marquee() -> void:
	_front(-36, 54.9, 180)
	_trim(0, 0, 14, 8.9, INK, 0.05)
	_trim(0, 2.06, 13.6, 1.86, ROSE, 0.15)
	_text("A F T E R H O U R S", 0, 2.16, 13.4, 1.66, INK, 0.26)
	_text("‹   A     H E L I X", -3.4, 0.77, 6.4, 1.13, INK, 0.26)
	_text("B    夜 市    ›", 3.4, 0.77, 6.4, 1.13, INK, 0.26)
	_trim(-3.4, 0.68, 6.4, 0.1, UV, 0.3)
	_trim(3.4, 0.68, 6.4, 0.1, FIRE, 0.3)
	_text("不\n夜\n城", -4.8, 4.24, 1.87, 4.36, INK)
	_text("夜\n遊\nび", 4.8, 4.24, 1.87, 4.36, INK)
	for i: int in [-1, 1]:
		_trim(i * 6.8, 0.66, 0.15, 7.83, BLUE, 0.32)
		_lit(i * 3.5, 3.7, ROSE if i < 0 else BLUE, 2.0, 8)
	_cat(0, 4.24, 0.31)


# --- gameplay -------------------------------------------------------------------------------------

func _match() -> void:
	for i: int in 5:
		var x := float([0, -2, 2, -4, 4][i])
		put("spawn_attack", Vector3(-36.0 + x, 0, 52.4), Vector3.ZERO, 0)
		put("spawn_defence", Vector3(30.0 + x, 0, -31), Vector3.ZERO, 180)
	put("buy_zone", Vector3(-36, 0, 50), Vector3(17, 3, 8), 0, {"team": "attack"})
	put("buy_zone", Vector3(30, 0, -32.5), Vector3(13, 3, 8), 0, {"team": "defence"})
	put("bombsite", Vector3(-20, CANAL, -22.6), Vector3(9, 3, 8), 0, {"site": "A"})
	put("bombsite", Vector3(25.2, 0, 19.4), Vector3(9, 3, 8), 0, {"site": "B"})


func _tactics() -> void:
	zone("Taxi Rank", -46, -22, 33, 55)
	zone("West Street", -43, -31.4, 9, 33)
	zone("Arcade", -43.5, -31, -8, 9)
	zone("Moon Bridge", -38.6, -34, -18, -8)
	zone("Queue", -45.5, -33, -30, -18)
	zone("Red Carpet", -39.6, -30.4, -25.7, -21.3, CANAL, "entrance_a", 6.4)
	zone("Cloakroom", -45.5, -30.4, -36, -30)
	zone("Balcony", -30.4, -9.6, -34.6, -29.7)
	zone("Helix", -30.4, -9.4, -29.5, -17, CANAL)
	zone("Boat Door", -27, -22.8, -17, -12.8, CANAL, "entrance_a")
	zone("Stage Door", -16.4, -12.6, -17, -12, CANAL, "entrance_a")
	zone("Green Room", -9.4, -0.4, -25.1, -20.9, CANAL, "entrance_a", 6.4)
	zone("Old Moorings", -45, -23, -19, -4, CANAL)
	zone("Canal Bend", -23, -9.6, -12, -1, CANAL)
	zone("Under the Rails", -11, 2, -4, 12, CANAL)
	zone("Boat Landing", 2, 10.6, 9.6, 21, CANAL)
	zone("Moorings", 10.6, 33, 13.6, 24.5, CANAL)
	zone("Canal Mouth", 33, 42, 10, 21, CANAL)
	zone("Quay Steps", -21, -12, -1, 7.4, CANAL, "", 6.4)
	zone("Lantern Steps", -7, 2, 17.4, 27, CANAL, "", 6.4)
	zone("Boat Steps", 0, 9, -1, 7.6, CANAL, "", 6.4)
	zone("Stall Steps", 11.0, 19.6, 9.6, 13.6, CANAL, "entrance_b", 6.4)
	zone("Ferry Steps", 35.3, 39.5, 2, 11.4, CANAL, "", 6.4)
	zone("Station Square", -31, -5, 7.4, 29)
	zone("West Stairs", -31, -21, 19, 29, 0.3, "", 6.4)
	zone("West Platform", -21, -9, 10, 21, TRAIN)
	zone("Last Train", -9, 3.4, -12, 12, TRAIN)
	zone("East Platform", 1, 7, -21, -12, TRAIN)
	zone("Hotel Stairs", 3.6, 10.4, -32, -21, 0.3, "", 6.4)
	zone("Lantern Street", -16, 11, 27, 37)
	zone("Lantern Bridge", 16.4, 34, 25, 36, 0, "entrance_b")
	zone("Ramen Corner", 11, 16.4, 23, 36)
	zone("Night Market", 18.4, 32, 14, 25)
	zone("Drum Gate", 18.4, 33, 3, 14)
	zone("Ferry Street", 32, 40, -5, 2)
	zone("Shrine Street", 26, 35, -25, -4)
	zone("Neon Alley", 14, 21, -24, 3)
	zone("Hotel Row", -3, 14, -20, 3)
	zone("North Street", -9.4, 11, -39, -25)
	zone("Police Box", 11, 37, -40, -25)
	anchor("Dance floor", "plant", Vector3(-20, CANAL, -23.4))
	anchor("Back booth", "plant", Vector3(-22.8, CANAL, -21))
	anchor("Drum side", "plant", Vector3(23, 0, 18.4))
	anchor("Open market", "plant", Vector3(26.6, 0, 20.6))
	anchor("Square", "default", Vector3(-19, 0, 9))
	anchor("Bend", "default", Vector3(-12, CANAL, -6.4))
	anchor("Lanterns", "default", Vector3(3.4, 0, 33.4))
	anchor("Boat smoke", "utility", Vector3(-24.9, CANAL, -14))
	anchor("Bridge smoke", "utility", Vector3(25.2, 0, 26))
	anchor("Train flash", "utility", Vector3(-1, TRAIN, 0))
	hint("ai_hold", Vector3(-28.6, CANAL, -20), 200, "A")
	hint("ai_hold", Vector3(-11.2, CANAL, -28), 150, "A")
	hint("ai_hold", Vector3(-20, 0, -32), 180, "A")
	hint("ai_hold", Vector3(24, 0, 12), 180, "B")
	hint("ai_hold", Vector3(30.8, 0, 18.6), 200, "B")
	hint("ai_angle", Vector3(6, 0, -4), 200, "")
	hint("ai_cover", Vector3(17, 0, -8), 180, "")


# --- signs and shopfronts -------------------------------------------------------------------------

func _box(x: float,z: float,w: float,d: float,h: float,mat: String,y: float=0.0,turn: float=0.0) -> void:
	put("block",Vector3(x,y,z),Vector3(w,h,d),turn,{},mat)


const COLOURS := {ROSE:"ff3273",BLUE:"1ccfff",UV:"a257ff",MINT:"2dffcd",FIRE:"ff6420",GOLD:"ffd249"}
const NAMES := [
	["カラオケ","ECHO   /   7F",ROSE],["ゲーム","PIXEL   CLUB",BLUE],["ラーメン","MIDNIGHT   RAMEN",FIRE],
	["レコード","VINYL   ROOM",MINT],["ホテル","LUNA    HOTEL",UV],["居酒屋","SAKE   HOUSE",GOLD],
	["喫茶店","KISSA   24",BLUE],["焼き鳥","YAKITORI",FIRE],["シネマ","CINEMA   88",ROSE],
	["麻雀","JADE   TABLE",MINT],["写真館","FLASH   STUDIO",UV],["寿司","SUSHI   BAR",GOLD],
	["音楽","SOUND   WAVE",UV],["夜市","NIGHT   MARKET",FIRE],["花屋","BLOOM",ROSE],
]

# Local axes on the face of a shop. Positive depth comes out towards the street.
var front := Vector2.ZERO
var along := Vector2.RIGHT
var out := Vector2.DOWN
var yaw := 0.0


func _front(x: float,z: float,angle: float) -> void:
	front = Vector2(x,z)
	yaw = angle
	along = Vector2.from_angle(deg_to_rad(-angle))
	out = -along.orthogonal()


func _trim(t: float,y: float,w: float,h: float,mat: String,depth: float=0.1,thick: float=0.1) -> void:
	var p := front+along*t+out*depth
	_box(p.x,p.y,w,thick,h,mat,y,yaw)


func _text(words: String,t: float,y: float,w: float,h: float,mat: String=INK,depth: float=0.22) -> void:
	var p := front+along*t+out*depth
	put("enamel_sign",Vector3(p.x,y,p.y),Vector3(w,h,0.09),yaw,{"text":words},mat)


func _lit(t: float,y: float,colour: String,energy: float=2.4,reach: float=9,depth: float=1.9) -> void:
	var p := front+along*t+out*depth
	lamp(Vector3(p.x,y,p.y),energy,reach,COLOURS.get(colour,colour))


func _blade(t: float,y: float,n: int) -> void:
	var data: Array = NAMES[n%NAMES.size()]
	var colour := str(data[2])
	var p := front+along*t+out*1.04
	var old := front
	var degrees := yaw
	var h := len(str(data[0]))*1.2+0.66
	for off: float in [0.25,h-0.42]:
		_trim(t,y+off,0.18,0.17,IRON,0.75,1.54)
	_trim(t,y,0.23,h,colour,1.18,1.53)
	for side: int in [-1,1]:
		_front(p.x,p.y,degrees+90*side)
		_text("\n".join(str(data[0]).split("")),0.14*side,y+0.11,1.37,h-0.22,INK,0.16)
	_front(old.x,old.y,degrees)


func _lantern(x: float,z: float,y: float,mat: String) -> void:
	put("column",Vector3(x,y,z),Vector3(0.54,0.72,0.54),0,{},mat)
	for off: float in [-0.09,0.72]:
		put("column",Vector3(x,y+off,z),Vector3(0.33,0.095,0.33),0,{},INK)


func _vendor(x: float,z: float,angle: float,mat: String) -> void:
	_front(x,z,angle)
	_trim(0,0,2.2,2.44,RED if mat==ROSE else "alpine_blue",0,1.08)
	_trim(0,1.08,2,1.22,GLASS,0.55)
	_trim(0,0.28,1.4,0.31,INK,0.54)
	_trim(0.81,0.67,0.27,0.19,MINT,0.56)
	for i: int in 3:
		for j: int in 7:
			_trim(j*0.27-0.81,1.22+i*0.34,0.16,0.245,[mat,BLUE,GOLD,MINT,ROSE][(i+j)%5],0.6)
		_trim(0,1.13+i*0.34,1.9,0.06,PAPER,0.62)
	_text("ラムネ   /   SODA",0,0.65,1.35,0.33,INK,0.56)
	_lit(0,1.8,mat,1.55,5,1.38)


# Original pixel-art fortune cat. Contiguous pixels share one tube.
func _cat(t: float,y: float,step: float) -> void:
	var rows := ["..p.......p....","..pp.....pp....","..pwwwwwwwp....","..wwwwwwwww..w.",
		".wwwdwwwdwww.ww",".wppwwpwwppw.ww",".wwwwdddwww.ww.","..wwwwwwwww.ww.","...pppppppppp..",
		"...wwwggwww....","..wwwggggwww...","..wwwggdgwww...","..wwwggggwww...","..www.dd.www..."]
	for i: int in rows.size():
		var line := str(rows[i])
		var j := 0
		while j<line.length():
			var start := j
			var ch := line[j]
			j += 1
			while j<line.length() and line[j]==ch:
				j += 1
			if ch in ["w","g","p"]:
				_trim(t+((start+j)*0.5-7.5)*step,y+(rows.size()-i-1)*step,(j-start)*step,step,{"w":"neon_pearl","g":GOLD,"p":ROSE}[ch],0.36)
