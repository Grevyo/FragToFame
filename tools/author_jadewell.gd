extends "res://tools/map_author_base.gd"
## Authoring session for the official map "Jadewell": a jungle temple city round a great sinkhole,
## in the hour after a storm. The layout and every name are original.
##
## There are no lanes. The map is one bowl with a city round its rim, and the choice is high or low:
##
## - The Well, a sinkhole 32 m across and 4.5 m deep, is the middle of everything. A giant kapok, the World
##   Tree, grows from a mound in it, and three fallen trunks reach the deck round its foot from the rims.
## - B, the Drowned Court, is on the floor of the Well. The Moss Steps, the Garden Steps, the Priest's Stair and
##   the Serpent Tunnel walk down to it, and anybody may jump in from the rim.
## - A, the Sun Terrace, stands 3 m above the rim at the foot of a pyramid, open towards the Well.
## - Round the rim: the Meadow (attackers), the Ruined Palace (rooms, with a loft whose aqueduct crosses to A),
##   the Hanging Gardens (a ledge half way down), the Priest's Court and the North Rim (defenders).
##
## Ground is drawn as yards (YARDS) at their own level; the rock round them is what is left when those are cut
## out of it ([method _rock]), and ISLES are the ruins left standing inside a yard.
##
## Bots climb at most 0.1 m and walk slopes up to about 24 degrees, so stairs are long and floors flush.
##
## Run:  <godot> --headless --path <project> --script res://tools/author_jadewell.gd
## (add `-- --dry-run` to validate and print timings without publishing).

const POOL: float = -4.5
const GARDEN: float = -2.2
const TERRACE: float = 3.0
const DEPTH: float = -9.0
const TREE: Vector2 = Vector2(-3, 2)
const MOUND_RADIUS: float = 4.7
const SITE_A: Vector3 = Vector3(30, TERRACE, -21.5)
const SITE_B: Vector3 = Vector3(-13, POOL, -3.6)
const GRASS: String = "jungle_grass"
const PAVED: String = "temple_paving"
## The floor of the sinkhole.
const BOWL: Array = [Vector2(-17, -10), Vector2(-8, -14.5), Vector2(3, -13.5), Vector2(10, -7), Vector2(11.5, 3),
	Vector2(7.5, 13), Vector2(-3, 17), Vector2(-13, 15), Vector2(-19, 9), Vector2(-20.5, -1)]

## Slopes: [name, low end (x, z), its level, high end, its level, width]. Their ground is cut first.
const SLOPES: Array = [
	["Moss Steps", Vector2(5.4, 11.2), POOL, Vector2(5.4, 23.6), 0.0, 4.6],
	["Priest's Stair", Vector2(-9, -13.4), POOL, Vector2(-9, -25.6), 0.0, 5.0],
	["Serpent Tunnel", Vector2(10, -2.2), POOL, Vector2(22.2, -2.2), 0.0, 4.6],
	["Garden Steps", Vector2(-18.4, 5.2), POOL, Vector2(-25.2, 5.2), GARDEN, 6.0],
	["Garden Ramp", Vector2(-29.5, 15.4), GARDEN, Vector2(-28, 22.9), 0.0, 5.6],
	["Priest's Ramp", Vector2(-30, -5.6), GARDEN, Vector2(-30, -12.9), 0.0, 5.0],
	["Sun Stairs", Vector2(27.5, -4.9), 0.0, Vector2(27.5, -13.1), TERRACE, 7.0],
	["Rim Stair", Vector2(6.2, -24), 0.0, Vector2(14.2, -24), TERRACE, 5.0],
	["Terrace Steps", Vector2(29, -39.7), 0.0, Vector2(29, -31.9), TERRACE, 6.0],
	["Loft Stairs", Vector2(35.6, 18.4), 0.0, Vector2(35.6, 10.0), TERRACE, 4.6],
]
## Yards: [name, outline, level, floor]. Where two overlap the earlier one wins.
const YARDS: Array = [
	["Jade Pool", [Vector2(-2, -12.5), Vector2(3, -12.6), Vector2(9.6, -6.8), Vector2(11, 3), Vector2(7, 12.4), Vector2(-2, 16), Vector2(-5, 12), Vector2(-8.6, 7), Vector2(-7.6, -2), Vector2(-5, -7)], POOL, "jade_water"],
	["Well Floor", BOWL, POOL, GRASS],
	["Palace Loft", [Vector2(31.4, 1.9), Vector2(39, 1.9), Vector2(39, 11.1), Vector2(31.4, 11.1)], TERRACE, PAVED],
	["Aqueduct", [Vector2(34, -5), Vector2(37, -5), Vector2(37, -13.2), Vector2(34, -13.2)], TERRACE, PAVED],
	["Hanging Gardens", [Vector2(-38, -3), Vector2(-34, -6), Vector2(-23, -6), Vector2(-19, -3), Vector2(-18.5, 9), Vector2(-21, 15.8), Vector2(-35, 16), Vector2(-39, 8)], GARDEN, GRASS],
	["Basecamp", [Vector2(-8, 37), Vector2(11, 37), Vector2(13, 45), Vector2(11, 56), Vector2(-8, 56.5), Vector2(-10.5, 47)], 0.0, GRASS],
	["Rain Balcony", [Vector2(5, 14), Vector2(10.5, 4), Vector2(10.9, 0.9), Vector2(13.6, 0.9), Vector2(13.6, 18.2), Vector2(8, 17)], 0.0, PAVED],
	["Ruined Palace", [Vector2(13.5, 1.4), Vector2(39, 1.4), Vector2(39, 21.6), Vector2(13.5, 21.6)], 0.0, PAVED],
	["Idol Court", [Vector2(22, -5), Vector2(39, -5), Vector2(39, 1.5), Vector2(22, 1.5)], 0.0, PAVED],
	["Meadow", [Vector2(-33, 23), Vector2(-21, 19.5), Vector2(-15, 13), Vector2(6, 12), Vector2(13.6, 18), Vector2(13.6, 21.5), Vector2(34, 21.5), Vector2(36, 27), Vector2(26, 34), Vector2(13, 38), Vector2(-12, 38.5), Vector2(-26, 35), Vector2(-34, 29)], 0.0, GRASS],
	["Sun Terrace", [Vector2(14, -27), Vector2(20, -32), Vector2(37, -32), Vector2(41, -24), Vector2(40, -13), Vector2(16, -13), Vector2(14, -15)], TERRACE, PAVED],
	["North Rim", [Vector2(-6.6, -27), Vector2(-6.6, -12), Vector2(3, -12), Vector2(9.5, -5.6), Vector2(14.1, -5.4), Vector2(14.1, -27)], 0.0, GRASS],
	["Priest's Court", [Vector2(-37, -12.4), Vector2(-22, -12.2), Vector2(-17.5, -9), Vector2(-11.3, -12), Vector2(-11.3, -28), Vector2(-21, -35), Vector2(-32, -31), Vector2(-38, -21)], 0.0, GRASS],
	["Observatory", [Vector2(-20, -34.6), Vector2(-11.4, -25.5), Vector2(14, -26.9), Vector2(13, -34), Vector2(11, -42), Vector2(-8, -43.5), Vector2(-16, -40)], 0.0, PAVED],
	["Sun Yard", [Vector2(11, -43), Vector2(13, -33), Vector2(22, -35.5), Vector2(26, -39.5), Vector2(34, -39.5), Vector2(34, -46), Vector2(20, -47)], 0.0, PAVED],
]
## Ruins and rocks left standing inside a yard: [outline, base, height above it, ruin].
const ISLES: Array = [
	# The Meadow: what hides the camp from the Well, and breaks the field into clearings.
	[[Vector2(-20, 24), Vector2(-14.6, 25.4), Vector2(-15, 31), Vector2(-19, 32)], 0.0, 5.2, false],
	[[Vector2(-5, 29.6), Vector2(6.4, 28.2), Vector2(9.6, 31.4), Vector2(9.2, 34.4), Vector2(-3.6, 35)], 0.0, 4.6, true],
	[[Vector2(16.6, 26.4), Vector2(22, 25.4), Vector2(23.4, 29.4), Vector2(18.4, 31)], 0.0, 5.6, false],
	[[Vector2(-28.2, 27.2), Vector2(-25, 26), Vector2(-24.4, 29.4), Vector2(-27.6, 30.2)], 0.0, 3.4, true],
	# The Hanging Gardens: planted beds, low enough to shoot over from the rims.
	[[Vector2(-33.6, 1), Vector2(-29.4, 0), Vector2(-28.8, 4.4), Vector2(-32.4, 6)], GARDEN, 3.2, false],
	[[Vector2(-27.4, 10.4), Vector2(-24, 9.8), Vector2(-23.6, 12.6), Vector2(-26.8, 13.2)], GARDEN, 1.3, true],
	# The Priest's Court and the North Rim.
	[[Vector2(-29, -19), Vector2(-25, -17.6), Vector2(-24, -23), Vector2(-28, -24)], 0.0, 5.0, true],
	[[Vector2(-19.6, -24.4), Vector2(-16, -24), Vector2(-16.4, -28), Vector2(-19, -28.6)], 0.0, 4.2, true],
	[[Vector2(0, -19), Vector2(4.6, -18.4), Vector2(4.2, -22.4), Vector2(-0.4, -22)], 0.0, 3.8, true],
	# The arcade round the Well: broken walls on its rims, with the trunks and stairs between them.
	[[Vector2(-6, -15.4), Vector2(-0.6, -14.9), Vector2(-0.6, -14), Vector2(-6, -14.4)], 0.0, 3.0, true],
	[[Vector2(4.6, -13.2), Vector2(7.6, -10.6), Vector2(8.2, -11.3), Vector2(5.2, -14)], 0.0, 3.2, true],
	[[Vector2(-22.2, -5.6), Vector2(-21.2, -5.6), Vector2(-21.4, 1.6), Vector2(-22.4, 1.6)], GARDEN, 4.4, true],
	[[Vector2(-21.6, 8.8), Vector2(-20.4, 8.8), Vector2(-20.4, 13), Vector2(-21.6, 13.4)], GARDEN, 4.2, true],
	[[Vector2(-12.6, 14.6), Vector2(-5.6, 15.8), Vector2(-5.6, 18.6), Vector2(-12.6, 17.4)], 0.0, 3.4, true],
	[[Vector2(-1.2, 15.8), Vector2(2.7, 14.6), Vector2(2.7, 17.4), Vector2(-1.2, 18)], 0.0, 3.0, true],
	[[Vector2(9.2, 11.4), Vector2(10.1, 11.8), Vector2(8.6, 15), Vector2(7.7, 14.6)], 0.0, 3.0, true],
	[[Vector2(-17.2, -10.6), Vector2(-13.4, -12.6), Vector2(-13.8, -13.5), Vector2(-17.6, -11.5)], 0.0, 3.2, true],
	[[Vector2(-12.6, -25), Vector2(-11.8, -25), Vector2(-11.8, -19.5), Vector2(-12.6, -19.5)], 0.0, 3.2, true],
	[[Vector2(-6.2, -24), Vector2(-5.4, -24), Vector2(-5.4, -18), Vector2(-6.2, -18)], 0.0, 3.4, true],
	[[Vector2(-19, 17.6), Vector2(-15.4, 12.2), Vector2(-12.6, 14.8), Vector2(-13.3, 16), Vector2(-18, 19.2)], 0.0, 3.2, true],
	# Down in the Well.
	[[Vector2(-14, 6.6), Vector2(-10.6, 6), Vector2(-10, 9.4), Vector2(-13.4, 10)], POOL, 3.4, true],
	[[Vector2(4.2, -7.4), Vector2(7.4, -6.4), Vector2(6.6, -3.6), Vector2(3.8, -4.6)], POOL, 3.4, true],
	[[Vector2(-5.4, -12), Vector2(-2, -12.2), Vector2(-2.4, -8.8), Vector2(-5, -9)], POOL, 3.2, true],
	# The camp and the Meadow.
	[[Vector2(-13, 31.6), Vector2(-7.6, 32), Vector2(-7.4, 34.4), Vector2(-12.6, 34.2)], 0.0, 4.6, false],
	[[Vector2(4, 41.5), Vector2(8, 41), Vector2(8.4, 43.6), Vector2(4.6, 44)], 0.0, 3.4, false],
	[[Vector2(-7.2, 41.2), Vector2(-3, 41.6), Vector2(-3.4, 43.8), Vector2(-7.2, 43.4)], 0.0, 3.2, true],
	[[Vector2(9.6, 25), Vector2(13, 24.4), Vector2(13.6, 27.6), Vector2(10.2, 28)], 0.0, 4.0, true],
	[[Vector2(-7.3, 22.4), Vector2(-1.4, 22.2), Vector2(-1.2, 25.8), Vector2(-7.2, 26)], 0.0, 4.2, false],
	# The defenders' side.
	[[Vector2(-5.4, -27.6), Vector2(4.8, -28.4), Vector2(4.8, -30.6), Vector2(-5, -30)], 0.0, 4.6, true],
	[[Vector2(7.6, -33), Vector2(11, -32.6), Vector2(10.8, -36), Vector2(7.4, -36)], 0.0, 4.4, true],
	[[Vector2(-1.8, -36), Vector2(2, -36.4), Vector2(2.2, -38.6), Vector2(-1.6, -38.2)], 0.0, 3.4, true],
	[[Vector2(13.9, -36.8), Vector2(17.6, -37.6), Vector2(17.6, -41), Vector2(14.2, -41)], 0.0, 4.0, true],
	[[Vector2(-12.8, -32), Vector2(-7.6, -31.4), Vector2(-7.8, -29.8), Vector2(-12.6, -30.2)], 0.0, 4.2, true],
	[[Vector2(-21.6, -20.6), Vector2(-18, -21.4), Vector2(-17.4, -18.4), Vector2(-20.8, -17.6)], 0.0, 4.0, false],
	[[Vector2(8.4, -17.6), Vector2(11.4, -17), Vector2(11, -14.4), Vector2(8.2, -15)], 0.0, 3.6, true],
	# The loft and the terrace, and the walls beside their stairs.
	[[Vector2(7.6, -27.5), Vector2(14.2, -27.5), Vector2(14.2, -26.45), Vector2(7.6, -26.45)], 0.0, 4.2, true],
	[[Vector2(7.6, -21.55), Vector2(14.2, -21.55), Vector2(14.2, -20.7), Vector2(7.6, -20.7)], 0.0, 3.4, true],
	[[Vector2(32.2, 11.6), Vector2(33.35, 11.6), Vector2(33.35, 18.3), Vector2(32.2, 18.3)], 0.0, 3.4, true],
	[[Vector2(31.4, 3.4), Vector2(32.1, 3.4), Vector2(32.1, 9), Vector2(31.4, 9)], TERRACE, 2.6, true],
	[[Vector2(18.2, -29.4), Vector2(21.4, -30), Vector2(21.6, -26.8), Vector2(18.6, -26.4)], TERRACE, 3.6, true],
	[[Vector2(18.2, -21.6), Vector2(20.8, -21.8), Vector2(21, -19.2), Vector2(18.4, -19)], TERRACE, 3.0, true],
	# The Ruined Palace, room by room: the wall on the balcony, the south front, the cross walls, the north front.
	[[Vector2(13.4, 0.9), Vector2(14.4, 0.9), Vector2(14.4, 4), Vector2(13.4, 4)], 0.0, 4.4, true],
	[[Vector2(13.4, 7), Vector2(14.4, 7), Vector2(14.4, 13), Vector2(13.4, 13)], 0.0, 4.4, true],
	[[Vector2(13.4, 16), Vector2(14.4, 16), Vector2(14.4, 20.8), Vector2(18, 20.8), Vector2(18, 21.8), Vector2(13.4, 21.8)], 0.0, 4.4, true],
	[[Vector2(21.4, 20.8), Vector2(28.6, 20.8), Vector2(28.6, 21.8), Vector2(21.4, 21.8)], 0.0, 4.4, true],
	[[Vector2(32, 20.8), Vector2(39.2, 20.8), Vector2(39.2, 21.8), Vector2(32, 21.8)], 0.0, 4.4, true],
	[[Vector2(14.3, 10.8), Vector2(17.2, 10.8), Vector2(17.2, 11.8), Vector2(14.3, 11.8)], 0.0, 4.4, true],
	[[Vector2(20.4, 10.8), Vector2(23.8, 10.8), Vector2(23.8, 8), Vector2(24.8, 8), Vector2(24.8, 14), Vector2(23.8, 14), Vector2(23.8, 11.8), Vector2(20.4, 11.8)], 0.0, 4.4, true],
	[[Vector2(23.8, 17), Vector2(24.8, 17), Vector2(24.8, 20.9), Vector2(23.8, 20.9)], 0.0, 4.4, true],
	[[Vector2(28, 10.8), Vector2(31.5, 10.8), Vector2(31.5, 11.8), Vector2(28, 11.8)], 0.0, 3.0, true],
	[[Vector2(14.3, 0.9), Vector2(25.6, 0.9), Vector2(25.6, 1.9), Vector2(24.8, 1.9), Vector2(24.8, 4.6), Vector2(23.8, 4.6), Vector2(23.8, 1.9), Vector2(14.3, 1.9)], 0.0, 4.4, true],
	[[Vector2(29, 0.9), Vector2(33.8, 0.9), Vector2(33.8, 1.9), Vector2(29, 1.9)], 0.0, 4.4, true],
	[[Vector2(37.2, 0.9), Vector2(39.2, 0.9), Vector2(39.2, 1.9), Vector2(37.2, 1.9)], 0.0, 4.4, true],
]
## Fallen trunks from the tree's deck to the rims: south, east and north.
const BRIDGES: Array = [[Vector2(-3.0, 5.8), Vector2(-3.4, 18.0)], [Vector2(0.8, 3.6), Vector2(11.0, 8.4)], [Vector2(-1.6, -1.8), Vector2(2.4, -15.2)]]
## Rock over the slopes: [slope, underside, from and to as shares of its length].
const CAVE_ROOFS: Array = [["Serpent Tunnel", 2.9, 0.1, 0.93]]

## The playable ground: {name, shape, level, floor}, earlier entries win where two overlap.
var _areas: Array[Dictionary] = []
## The rock standing between the lanes: {shape, top, ruin}.
var _chunks: Array[Dictionary] = []


func _official_id() -> String:
	return "map_f2f_jadewell"


func _revision() -> int:
	return 2


func _build() -> void:
	controller.set_metadata("Jadewell", "F2F official",
		"A jungle temple city round a great sinkhole, just after a storm. There are no lanes: choose high or low. B, the Drowned Court, lies on the floor of the Well under a giant tree; A, the Sun Terrace, looks down on it from the foot of a pyramid. Fallen trunks, gardens, a ruined palace and a tunnel join them.")
	controller.set_lighting({"sun_yaw": 137.0, "sun_pitch": 63.0, "sun_energy": 1.25, "sun_color": "fff0c8",
		"ambient_color": "eef0e0", "ambient_energy": 2.0, "haze": 0.4, "sky": "jungle_rainbow"})
	_plan()
	layer("Ground")
	_ground()
	layer("Slopes")
	for slope: Array in SLOPES:
		_slope(slope)
	layer("Rock and ruins")
	_rock()
	layer("Caves")
	_caves()
	layer("The Well")
	_well()
	layer("Sun Terrace")
	_sun_terrace()
	layer("Drowned Court")
	_drowned_court()
	layer("Ruined Palace")
	_palace()
	layer("Cover")
	_cover()
	layer("Jungle")
	_edges()
	_jungle()
	layer("Lights")
	_lights()
	layer("Gameplay")
	_gameplay()
	layer("Tactics: callouts")
	_callouts()
	layer("Tactics")
	_tactical()


# --- plan -----------------------------------------------------------------------------------------

func _add(area_name: String, shape: PackedVector2Array, level: float, floor_material: String) -> void:
	if Geometry2D.is_polygon_clockwise(shape):
		shape.reverse()
	_areas.append({"name": area_name, "shape": shape, "level": level, "floor": floor_material})


static func ring(centre: Vector2, radius: float, corners: int, turn: float = 0.0) -> PackedVector2Array:
	var shape := PackedVector2Array()
	for i: int in corners:
		shape.append(centre + Vector2.from_angle(TAU * (float(i) + turn) / float(corners)) * radius)
	return shape


static func strip(a: Vector2, b: Vector2, width: float) -> PackedVector2Array:
	var side := (b - a).normalized().orthogonal() * width / 2.0
	var shape := PackedVector2Array([a - side, b - side, b + side, a + side])
	if Geometry2D.is_polygon_clockwise(shape):
		shape.reverse()
	return shape


func _plan() -> void:
	for slope: Array in SLOPES:
		_add(str(slope[0]), strip(slope[1], slope[3], float(slope[5])), float(slope[2]), "temple_paving")
	_add("World Tree", ring(TREE, MOUND_RADIUS, 10, 0.5), 0.0, GRASS)
	for yard: Array in YARDS:
		_add(str(yard[0]), PackedVector2Array(yard[1] as Array), float(yard[2]), str(yard[3]))


## What is left of [param shapes] once [param cutter] is cut out.
func _minus(shapes: Array[PackedVector2Array], cutter: PackedVector2Array) -> Array[PackedVector2Array]:
	var rest: Array[PackedVector2Array] = []
	for shape: PackedVector2Array in shapes:
		if Geometry2D.intersect_polygons(shape, cutter).is_empty():
			rest.append(shape)
		else:
			for part: PackedVector2Array in _cut(shape, cutter):
				if absf(_area(part)) > 0.06:
					rest.append(part)
	return rest


func area_at(point: Vector2) -> Dictionary:
	for entry: Dictionary in _areas:
		if Geometry2D.is_point_in_polygon(point, entry["shape"] as PackedVector2Array):
			return entry
	return {}


static func hash01(point: Vector2, salt: int = 0) -> float:
	return float(pick_at(point, salt) % 1000) / 1000.0


# --- ground ---------------------------------------------------------------------------------------

func _ground() -> void:
	for i: int in _areas.size():
		var entry := _areas[i]
		var level := float(entry["level"])
		var parts: Array[PackedVector2Array] = [entry["shape"] as PackedVector2Array]
		for before: int in i:
			parts = _minus(parts, _areas[before]["shape"] as PackedVector2Array)
		for part: PackedVector2Array in parts:
			_floor_surface(part, level, 0.4, str(entry["floor"]))
			var body := _clean(part)
			if body.size() >= 3 and level > DEPTH + 1.0:
				prism(Array(body), DEPTH, level - 0.4 - DEPTH, "kapok_bark" if str(entry["name"]) == "World Tree" else "temple_blocks" if level == TERRACE else "jungle_cliff")


func _slope(slope: Array) -> void:
	var low: Vector2 = slope[1]
	var high: Vector2 = slope[3]
	var middle := (low + high) / 2.0
	var along := (high - low).normalized()
	var grassy := str(slope[0]) in ["Garden Ramp", "Priest's Ramp"]
	put("ramp_earth" if grassy else "stairs_stone", Vector3(middle.x, float(slope[2]), middle.y),
		Vector3(float(slope[5]), float(slope[4]) - float(slope[2]), low.distance_to(high)),
		rad_to_deg(atan2(-along.x, -along.y)), {}, GRASS if grassy else "temple_blocks")


# --- rock -----------------------------------------------------------------------------------------

## Everything within reach of the lanes that is not open ground, in uneven chunks: cliffs with a lip of
## grass, and overgrown temple walls near the sites and the defenders.
func _rock() -> void:
	var seeds: Array[Vector2] = []
	for gx: int in range(-7, 7):
		for gz: int in range(-7, 7):
			var base := Vector2(float(gx) * 10.0 + 5.0, float(gz) * 10.0 + 9.0)
			seeds.append(base + Vector2(hash01(base, 1) - 0.5, hash01(base, 2) - 0.5) * 7.0)
	for i: int in seeds.size():
		var cell := PackedVector2Array([Vector2(-64, -60), Vector2(64, -60), Vector2(64, 68), Vector2(-64, 68)])
		for j: int in seeds.size():
			if i != j and seeds[i].distance_to(seeds[j]) < 34.0:
				cell = _nearer(cell, seeds[i], seeds[j])
		var level := -INF
		var ruin := false
		var parts: Array[PackedVector2Array] = [cell]
		var near := Geometry2D.offset_polygon(cell, 0.6)
		for entry: Dictionary in _areas:
			var shape := entry["shape"] as PackedVector2Array
			if not Geometry2D.intersect_polygons(near[0], shape).is_empty():
				level = maxf(level, float(entry["level"]))
				ruin = ruin or str(entry["name"]) in ["Sun Terrace", "Observatory", "Idol Court", "Rim Stair", "Sun Stairs", "Terrace Steps", "Palace Loft"]
			parts = _minus(parts, shape)
		if is_inf(level):
			continue
		for slope: Array in SLOPES:
			if not Geometry2D.intersect_polygons(near[0], strip(slope[1], slope[3], float(slope[5]))).is_empty():
				level = maxf(level, float(slope[4]))
		var pick := hash01(seeds[i], 3)
		var top := maxf(level, 0.0) + 4.4 + pick * 2.8
		for part: PackedVector2Array in parts:
			if Geometry2D.offset_polygon(part, -0.45).is_empty():
				_seam(part)
			else:
				_chunk(part, top, ruin and pick > 0.25)
	for isle: Array in ISLES:
		var outline := PackedVector2Array(isle[0] as Array)
		if Geometry2D.is_polygon_clockwise(outline):
			outline.reverse()
		_chunk(outline, float(isle[1]) + float(isle[2]), bool(isle[3]))
		_chunks[-1]["crown"] = _tiers(outline, float(isle[1]) + float(isle[2]), bool(isle[3]))


## A sliver left where two yards do not quite meet: floor at the higher yard's level, never a wall.
func _seam(part: PackedVector2Array) -> void:
	var body := _clean(part)
	if body.size() < 3:
		return
	var level := -INF
	var beside := -INF
	for entry: Dictionary in _areas:
		var touch := false
		for grown: PackedVector2Array in Geometry2D.offset_polygon(body, 0.1):
			touch = touch or not Geometry2D.intersect_polygons(grown, entry["shape"] as PackedVector2Array).is_empty()
		if not touch:
			continue
		var slope := SLOPES.filter(func(row: Array) -> bool: return row[0] == entry["name"])
		if slope.is_empty():
			level = maxf(level, float(entry["level"]))
		else:
			beside = maxf(beside, float((slope[0] as Array)[4]))
	level = beside if is_inf(level) else level
	prism(Array(body), DEPTH, level - DEPTH, PAVED)


static func _nearer(cell: PackedVector2Array, a: Vector2, b: Vector2) -> PackedVector2Array:
	var normal := (b - a).normalized()
	var limit := normal.dot((a + b) / 2.0)
	var kept := PackedVector2Array()
	for i: int in cell.size():
		var p := cell[i]
		var q := cell[(i + 1) % cell.size()]
		var dp := normal.dot(p) - limit
		var dq := normal.dot(q) - limit
		if dp <= 0.0:
			kept.append(p)
		if (dp < 0.0 and dq > 0.0) or (dp > 0.0 and dq < 0.0):
			kept.append(p.lerp(q, dp / (dp - dq)))
	return kept


func _chunk(part: PackedVector2Array, top: float, ruin: bool) -> void:
	var body := _clean(part)
	if body.size() < 3 or absf(_area(body)) < 0.1:
		return
	if body.size() > 28:
		var middle := Vector2.ZERO
		for corner: Vector2 in body:
			middle += corner / float(body.size())
		for half: PackedVector2Array in _halves(body, middle.x):
			_chunk(half, top, ruin)
		return
	_chunks.append({"shape": body, "top": top, "ruin": ruin, "crown": top})
	prism(Array(body), DEPTH, top - 0.7 - DEPTH, "temple_blocks" if ruin else "jungle_cliff")
	for lip: PackedVector2Array in Geometry2D.offset_polygon(body, 0.16, Geometry2D.JOIN_MITER):
		var cap := _clean(lip)
		if cap.size() >= 3 and not Geometry2D.is_polygon_clockwise(cap):
			prism(Array(cap), top - 0.7, 0.7, "temple_glyphs" if ruin else GRASS)


## Steps the top of a standing ruin or rock back like a small pyramid; returns the height of its crown.
func _tiers(outline: PackedVector2Array, top: float, ruin: bool) -> float:
	for step: int in 2:
		var inner := Geometry2D.offset_polygon(outline, -0.75 * float(step + 1), Geometry2D.JOIN_MITER)
		if inner.size() != 1 or absf(_area(inner[0])) < 3.0:
			break
		var tier := _clean(inner[0])
		var high := 0.55 + 0.5 * hash01(tier[0], 9)
		prism(Array(tier), top, high, "temple_blocks" if ruin else "jungle_cliff")
		for lip: PackedVector2Array in Geometry2D.offset_polygon(tier, 0.12, Geometry2D.JOIN_MITER):
			prism(Array(_clean(lip)), top + high, 0.25, "temple_turquoise" if ruin and step == 1 else GRASS)
		top += high + 0.25
	return top


func _caves() -> void:
	for roof: Array in CAVE_ROOFS:
		for slope: Array in SLOPES:
			if slope[0] == roof[0]:
				var low: Vector2 = slope[1]
				var high: Vector2 = slope[3]
				var shape := strip(low.lerp(high, float(roof[2])), low.lerp(high, float(roof[3])), float(slope[5]) + 0.4)
				var thick := maxf(2.0, 3.6 - float(roof[1]))
				prism(Array(shape), float(roof[1]), thick, "jungle_cliff")
				prism(Array(shape), float(roof[1]) + thick, 0.6, GRASS)


# --- the Well --------------------------------------------------------------------------------------

## A fallen trunk: a round log with a trodden, mossy path along its top.
func _log(a: Vector2, b: Vector2, radius: float) -> void:
	var along := (b - a).normalized()
	var side := along.orthogonal()
	var vertices: Array = []
	for end: Vector2 in [a, b]:
		for i: int in 8:
			var angle := TAU * (float(i) + 0.5) / 8.0
			var at := end + side * cos(angle) * radius
			vertices.append([at.x, -0.12 - radius * cos(TAU / 16.0) + sin(angle) * radius, at.y])
	var faces: Array = []
	for i: int in 8:
		var next := (i + 1) % 8
		faces.append_array([i, next, next + 8, i, next + 8, i + 8])
	for i: int in range(1, 7):
		faces.append_array([0, i, i + 1, 8, i + 9, i + 8])
	studio.call("draw_brushes", [{"vertices": vertices, "faces": faces, "two_sided": true, "material": "kapok_bark"}])


func _well() -> void:
	var mound := ring(TREE, MOUND_RADIUS, 10, 0.5)
	for bridge: Array in BRIDGES:
		var a: Vector2 = bridge[0]
		var b: Vector2 = bridge[1]
		_log(a, b, 1.05)
		# Only over the open Well: the rims and the mound are floor already.
		var path: Array[PackedVector2Array] = []
		path.assign(Geometry2D.intersect_polygons(strip(a, b, 2.4), PackedVector2Array(BOWL)))
		path = _minus(path, mound)
		for part: PackedVector2Array in path:
			_floor_surface(part, 0.0, 0.3, "kapok_bark")
	# The World Tree. Its crown covers the Well, and its trunk ends every sightline across it.
	put("kapok_tree", Vector3(TREE.x, 0, TREE.y), Vector3(15, 30, 15), 20, {}, "jungle_leaves")
	# Its roots run down the mound and out over the floor; they are cover below.
	for k: int in 9:
		var out := Vector2.from_angle(TAU * (float(k) + 0.2) / 9.0)
		var at := TREE + out * (MOUND_RADIUS + 0.1)
		put("block", Vector3(at.x, POOL, at.y), Vector3(0.9, 4.1 - 1.5 * hash01(at, 4), 1.1), rad_to_deg(atan2(out.x, out.y)), {}, "kapok_bark")
		at += out * 0.95
		put("block", Vector3(at.x, POOL, at.y), Vector3(0.7, 1.5 - 0.7 * hash01(at, 4), 1.0), rad_to_deg(atan2(out.x, out.y)), {}, "kapok_bark")
	put("block", Vector3(-6.2, 0, 3.6), Vector3(0.5, 1.15, 1.9), 28, {}, "temple_blocks")
	put("block", Vector3(-4.6, 0, -1.4), Vector3(1.8, 1.15, 0.5), 28, {}, "temple_blocks")
	# Two streams fall from the rim, out of serpents' mouths.
	for fall: Array in [[Vector2(8.7, 10.0), 2.4], [Vector2(6.5, -10.25), 3.0], [Vector2(-18.8, -5.4), 2.8]]:
		var at: Vector2 = fall[0]
		var inward := (TREE - at).normalized()
		var bowl := PackedVector2Array(BOWL)
		for i: int in bowl.size():
			var near := Geometry2D.get_closest_point_to_segment(at, bowl[i], bowl[(i + 1) % bowl.size()])
			if near.distance_to(at) < 0.6:
				at = near
				inward = (bowl[(i + 1) % bowl.size()] - bowl[i]).orthogonal().normalized()
				if inward.dot(TREE - at) < 0.0:
					inward = -inward
		var yaw := rad_to_deg(atan2(inward.x, inward.y))
		var foot := at + inward * 0.18
		put("block", Vector3(foot.x, POOL, foot.y), Vector3(float(fall[1]), 4.55, 0.3), yaw, {}, "falling_water")
		foot = at + inward * 0.55
		put("block", Vector3(foot.x, POOL, foot.y), Vector3(float(fall[1]) + 0.8, 0.28, 0.8), yaw, {}, "falling_water")
		var spout := at - inward * 0.7
		if float(fall[1]) < 2.8:
			put("serpent_head", Vector3(spout.x, 0, spout.y), Vector3(1.3, 1.2, 1.8), yaw)
	put("stone_head", Vector3(0.4, POOL, 12.6), Vector3(2.2, 2.6, 1.9), 215)
	put("block", Vector3(1.6, POOL, -10.4), Vector3(1.6, 1.4, 1.2), 12, {}, "temple_glyphs")
	put("stela", Vector3(-6.4, POOL, 11.4), Vector3(1.5, 3.0, 0.7), 30)


# --- the sites ------------------------------------------------------------------------------------

func _sun_terrace() -> void:
	var y := TERRACE
	# The high altar the bomb goes round, under a sun stone.
	put("block", Vector3(30.5, y, -25.6), Vector3(5.4, 0.9, 2.6), 0, {}, "temple_blocks")
	put("block", Vector3(30.5, y + 0.9, -26.2), Vector3(4.2, 0.5, 1.2), 0, {}, "temple_red")
	put("sun_stone", Vector3(30.5, y + 1.4, -26.3), Vector3(3.4, 3.4, 0.5), 0)
	# Cover: pillars along the terrace, a toppled column, blocks and offerings.
	for at: Vector2 in [Vector2(25.2, -17.6), Vector2(25.2, -24.2), Vector2(36.6, -26.4), Vector2(36.2, -18.4)]:
		put("block", Vector3(at.x, y, at.y), Vector3(1.4, 0.4, 1.4), 0, {}, "temple_blocks")
		put("column", Vector3(at.x, y + 0.4, at.y), Vector3(1.05, 3.4, 1.05), 0, {}, "temple_red")
		put("block", Vector3(at.x, y + 3.8, at.y), Vector3(1.5, 0.4, 1.5), 0, {}, "temple_glyphs")
	put("block", Vector3(30.4, y, -17.4), Vector3(3.4, 1.15, 1.2), 14, {}, "temple_glyphs")
	put("block", Vector3(38.2, y, -22.4), Vector3(1.5, 1.9, 1.5), 8, {}, "temple_blocks")
	put("pottery_jar", Vector3(33.9, y, -25.4), Vector3(0.7, 0.9, 0.7), 0, {}, "temple_turquoise")
	put("pottery_jar", Vector3(27.2, y, -25.2), Vector3(0.7, 0.9, 0.7), 0, {}, "brass")
	# Serpents guard the Sun Stairs.
	put("serpent_head", Vector3(23.2, y, -14.2), Vector3(1.2, 1.3, 1.8), 0)
	put("serpent_head", Vector3(31.8, y, -14.2), Vector3(1.2, 1.3, 1.8), 0)
	# The west end looks down on the North Rim and into the Well, over a broken parapet.
	put("block", Vector3(14.6, y, -18.6), Vector3(0.7, 1.1, 3.0), 0, {}, "temple_glyphs")
	put("block", Vector3(18.6, y, -13.6), Vector3(2.8, 1.1, 0.7), 0, {}, "temple_glyphs")
	put("block", Vector3(35.5, y, -15.6), Vector3(2.6, 1.15, 1.0), 0, {}, "temple_blocks")
	# The pyramid behind the terrace, seen from all over the map.
	var foot := Vector2(56, -25)
	for step: int in 8:
		var half := 14.5 - 1.6 * float(step)
		put("block", Vector3(foot.x, 7.0 + 2.6 * float(step), foot.y), Vector3(half * 2.0, 2.6, half * 2.0), 0, {}, "temple_blocks")
		put("block", Vector3(foot.x, 9.3 + 2.6 * float(step), foot.y), Vector3(half * 2.0 + 0.3, 0.34, half * 2.0 + 0.3), 0, {}, GRASS if step % 3 == 1 else "temple_glyphs")
	put("block", Vector3(foot.x, 27.8, foot.y), Vector3(5.6, 3.6, 5.6), 0, {}, "temple_red")
	put("block", Vector3(foot.x, 31.4, foot.y), Vector3(6.4, 0.7, 6.4), 0, {}, "temple_glyphs")
	put("block", Vector3(foot.x, 32.1, foot.y), Vector3(4.2, 2.4, 1.0), 90, {}, "temple_turquoise")
	put("sun_stone", Vector3(foot.x - 3.0, 28.1, foot.y), Vector3(3.0, 3.0, 0.4), 270)


func _drowned_court() -> void:
	var y := POOL
	# The two sloping benches of the ball court with a ring on each, and water standing between them.
	for side: float in [-1.0, 1.0]:
		var z := SITE_B.z + side * 4.9
		put("block", Vector3(-13, y, z), Vector3(6.4, 1.15, 1.2), 0, {}, "temple_blocks")
		put("block", Vector3(-13, y + 1.15, z + side * 0.3), Vector3(6.4, 1.2, 0.6), 0, {}, "temple_turquoise")
		put("court_ring", Vector3(-13, y + 1.35, z - side * 0.2), Vector3(1.5, 1.5, 0.5), 0.0 if side < 0.0 else 180.0)
	put("floor_paved", Vector3(-13, y - 0.18, -3.6), Vector3(7.0, 0.2, 4.6), 0, {}, "jade_water")
	put("stone_head", Vector3(-18.2, y, -4.6), Vector3(2.2, 2.6, 1.9), 100)
	put("block", Vector3(-10.4, y, -4.8), Vector3(1.3, 1.3, 1.3), 24, {}, "temple_glyphs")
	put("column", Vector3(-15.4, y, -1.2), Vector3(0.9, 2.6, 0.9), 0, {}, "temple_turquoise")


# --- palace and cover -----------------------------------------------------------------------------

## A gate across a lane: two posts and a lintel, [param clear] metres wide inside.
func _gate(at: Vector2, facing: float, clear: float, base: float, frieze: String, height: float = 3.4) -> void:
	var across := Vector2(cos(deg_to_rad(facing)), -sin(deg_to_rad(facing)))
	for side: float in [-1.0, 1.0]:
		var post := at + across * side * (clear / 2.0 + 0.7)
		put("block", Vector3(post.x, base, post.y), Vector3(1.4, height, 1.2), facing, {}, "temple_blocks")
	put("block", Vector3(at.x, base + height, at.y), Vector3(clear + 3.4, 0.9, 1.4), facing, {}, frieze)
	put("block", Vector3(at.x, base + height + 0.9, at.y), Vector3(clear + 2.2, 0.5, 1.1), facing, {}, GRASS)


## Lintels over the doors, a roof with a hole in it over the Rain Room, and the aqueduct from the loft to A.
func _palace() -> void:
	for door: Array in [[13.9, 5.5, 1.0, 3.2], [13.9, 14.5, 1.0, 3.2], [19.7, 21.3, 3.6, 1.0], [30.3, 21.3, 3.6, 1.0], [18.8, 11.3, 3.4, 1.0],
			[24.3, 6.3, 1.0, 3.6], [24.3, 15.5, 1.0, 3.2], [27.3, 1.4, 3.6, 1.0]]:
		put("block", Vector3(float(door[0]), 2.9, float(door[1])), Vector3(float(door[2]), 1.5, float(door[3])), 0, {}, "temple_red")
	slab_with_holes("block", 14.0, 24.2, 11.4, 21.2, 0.5, "temple_blocks", 4.4, [[17.4, 21.2, 14.2, 18.0]])
	put("floor_paved", Vector3(19.3, -0.18, 16.1), Vector3(3.8, 0.2, 3.8), 0, {}, "jade_water")
	put("block", Vector3(35.5, TERRACE - 0.35, -1.55), Vector3(2.6, 0.35, 7.1), 0, {}, PAVED)
	for side: float in [-1.0, 1.0]:
		put("block", Vector3(35.5 + side * 1.42, TERRACE - 0.6, -1.55), Vector3(0.3, 0.8, 7.1), 0, {}, "temple_glyphs")
		put("column", Vector3(35.5 + side * 1.0, 0, -1.6), Vector3(0.6, 2.4, 0.6), 0, {}, "temple_red")
	put("stone_head", Vector3(17.0, 0, 5.2), Vector3(2.2, 2.6, 1.9), 60)
	put("block", Vector3(20.8, 0, 8.6), Vector3(1.8, 1.2, 1.2), 10, {}, "temple_glyphs")
	put("block", Vector3(28.2, 0, 6.8), Vector3(1.3, 1.9, 1.3), 20, {}, "temple_blocks")
	put("block", Vector3(16.0, 0, 18.8), Vector3(1.5, 1.2, 1.3), 0, {}, "temple_glyphs")
	put("block", Vector3(28.0, 0, 15.8), Vector3(1.6, 1.2, 1.3), 340, {}, "temple_blocks")
	put("column", Vector3(30.6, 0, 13.6), Vector3(0.9, 3.6, 0.9), 0, {}, "temple_red")
	put("block", Vector3(33.2, TERRACE, 6.6), Vector3(1.4, 1.2, 1.8), 12, {}, "temple_glyphs")
	put("block", Vector3(37.4, TERRACE, 3.8), Vector3(1.4, 1.9, 1.4), 0, {}, "temple_blocks")


func _cover() -> void:
	_gate(Vector2(5.4, 24.2), 0, 4.0, 0.0, "temple_turquoise")
	_gate(Vector2(-9, -26.2), 0, 4.4, 0.0, "temple_turquoise")
	_gate(Vector2(-27.9, 23.4), 349, 4.4, 0.0, "temple_turquoise")
	_gate(Vector2(27.5, -4.3), 0, 6.4, 0.0, "temple_red")
	# Carved stones, stelae and fallen palms standing loose in the yards.
	for stone: Array in [
			
			["block", 14.4, 32.8, 1.8, 1.25, 1.3, 330, "temple_glyphs"],
			["stone_head", 28.8, 27.4, 2.4, 2.8, 2.1, 215, ""], 
			["block", -22.6, 22.4, 1.4, 1.9, 1.4, 25, "temple_blocks"], ["stela", -30.6, 26.6, 1.4, 3.0, 0.6, 70, ""],
			["block", 10.6, 14.4, 1.4, 1.2, 1.4, 20, "temple_glyphs"], ["block", 12.4, 2.6, 1.3, 1.2, 1.3, 0, "temple_blocks"],
			["block", 24.2, -3.4, 1.4, 1.2, 1.4, 15, "temple_glyphs"], ["stela", 32.6, -2.4, 1.4, 3.0, 0.6, 300, ""],
			["block", 5.6, -14.4, 1.5, 1.25, 1.4, 20, "temple_blocks"], 
			["block", -13.4, -16.8, 2.2, 2.6, 1.4, 10, "temple_glyphs"], ["block", 22.4, 24.0, 2.2, 2.5, 1.3, 40, "temple_glyphs"], ["block", 6.4, -38.2, 2.4, 2.5, 1.4, 0, "temple_glyphs"],
			["block", -20.4, -15.0, 1.6, 1.25, 1.3, 340, "temple_blocks"], ["stone_head", -33.4, -17.4, 2.3, 2.7, 2.0, 130, ""],
			["block", -24.6, -29.2, 1.6, 1.2, 1.3, 15, "temple_glyphs"],
			["block", 21.4, -41.6, 1.6, 1.25, 1.3, 20, "temple_glyphs"]]:
		put(str(stone[0]), Vector3(float(stone[1]), 0.0, float(stone[2])),
			Vector3(float(stone[3]), float(stone[4]), float(stone[5])), float(stone[6]), {}, str(stone[7]))
	for stone: Array in [[-35.4, 10.4, 1.4, 1.2, 1.8, "temple_glyphs"], [-23.0, -2.4, 1.6, 1.2, 1.3, "temple_blocks"], [-21.6, 11.6, 1.2, 1.2, 1.4, "temple_glyphs"]]:
		put("block", Vector3(float(stone[0]), GARDEN, float(stone[1])), Vector3(float(stone[2]), float(stone[3]), float(stone[4])), 20, {}, str(stone[5]))
	# The defenders' observatory: a stepped drum with a jade sphere's stand.
	put("block", Vector3(-9.6, 0, -36.6), Vector3(3.2, 1.0, 3.2), 45, {}, "temple_blocks")
	put("column", Vector3(-9.6, 1.0, -36.6), Vector3(2.0, 1.6, 2.0), 0, {}, "temple_glyphs")
	put("block", Vector3(-9.6, 2.6, -36.6), Vector3(1.3, 1.3, 1.3), 45, {}, "jade_polished")
	# The expedition's camp where the attackers start.
	# Kerbs beside the foot of the Rim Stair, so nobody walks into its side.
	for z: float in [-26.75, -21.25]:
		put("block", Vector3(6.6, 0, z), Vector3(2.2, 1.0, 0.45), 0, {}, "temple_glyphs")
	put("market_stall", Vector3(9.4, 0, 53.4), Vector3(3.0, 2.6, 1.6), 250, {}, "weathered_wood")
	put("braced_crate", Vector3(-8.4, 0, 42.6), Vector3(1.45, 1.1, 1.15), 15)
	put("braced_crate", Vector3(-8.0, 0, 51.4), Vector3(1.2, 0.9, 1.0), 70)
	put("sack_pile", Vector3(11.2, 0, 43.4), Vector3(1.6, 0.8, 1.1), 80)


# --- jungle ---------------------------------------------------------------------------------------

## Vines, ferns and flowers along the foot and the lip of every rock face that looks onto a lane.
func _edges() -> void:
	for chunk: Dictionary in _chunks:
		var shape := chunk["shape"] as PackedVector2Array
		var top := float(chunk["top"])
		for i: int in shape.size():
			var a := shape[i]
			var b := shape[(i + 1) % shape.size()]
			var length := a.distance_to(b)
			var along := (b - a) / maxf(length, 0.01)
			var out := Vector2(along.y, -along.x)
			var t := 1.3
			while t < length - 1.0:
				var at := a + along * t
				var found := area_at(at + out * 0.7)
				var pick := hash01(at, 5)
				var step := roundi((t - 1.3) / 1.15)
				if step % 2 == 1:
					_grow(at, out, found, hash01(at, 7))
				elif not found.is_empty() and area_at(at + out * 0.06).get("name", "") == found["name"]:
					_dress_edge(at, out, float(found["level"]), top, pick, bool(chunk["ruin"]), str(found["name"]))
				t += 1.15
	

## Undergrowth along the foot of the walls; nothing collides with it.
func _grow(at: Vector2, out: Vector2, found: Dictionary, pick: float) -> void:
	if found.is_empty() or float(found["level"]) == POOL or pick > 0.8:
		return
	if SLOPES.any(func(slope: Array) -> bool: return slope[0] == found["name"]):
		return
	var spot := Vector3(at.x + out.x * 0.28, float(found["level"]), at.y + out.y * 0.28)
	if pick < 0.24:
		put("fern", spot, Vector3(1.3, 0.75, 1.3), pick * 900.0, {}, "jungle_leaves")
	else:
		put("grass_tuft", spot, Vector3(0.9 + pick * 0.7, 0.35 + pick * 0.35, 0.9 + pick * 0.7), pick * 900.0, {}, "jungle_grass" if pick < 0.6 else "jungle_leaves")


func _dress_edge(at: Vector2, out: Vector2, level: float, top: float, pick: float, ruin: bool, where: String) -> void:
	var yaw := rad_to_deg(atan2(out.x, out.y))
	var sloped := SLOPES.any(func(slope: Array) -> bool: return slope[0] == where)
	if pick < 0.42:
		var drop := minf(top - level - 1.2, 1.8 + pick * 6.0)
		put("vine_curtain", Vector3(at.x + out.x * 0.09, top - 0.3 - drop, at.y + out.y * 0.09), Vector3(1.5 + pick * 2.4, drop, 0.16), yaw, {},
			"jungle_leaves" if pick < 0.2 else "jungle_leaves_deep")
	if pick > 0.3 and pick < 0.62 and not sloped and level != POOL:
		put("fern", Vector3(at.x + out.x * 0.2, level, at.y + out.y * 0.2), Vector3(1.4, 0.55 + pick * 0.4, 1.4), pick * 900.0, {},
			"jungle_leaves" if pick < 0.48 else "jungle_leaves_deep")
	elif pick > 0.9:
		# A spray of blossom tumbling over the lip.
		var side := Vector2(out.y, -out.x)
		for k: int in 5:
			var spot := at + side * (float(k) - 2.0) * 0.34 + out * 0.12
			var size := 0.26 + 0.2 * hash01(spot, 11)
			put("block", Vector3(spot.x, top - 0.55 - 0.7 * hash01(spot, 12), spot.y), Vector3(size, size, size * 0.8), yaw + 45.0 * hash01(spot, 13), {},
				"petal_magenta" if pick < 0.96 else "petal_gold")
	if ruin and pick > 0.62 and pick < 0.8 and not sloped:
		put("block", Vector3(at.x + out.x * 0.05, level + 1.5, at.y + out.y * 0.05), Vector3(1.7, 0.9, 0.16), yaw, {},
			"temple_turquoise" if at.x < -8.0 else "temple_red" if at.x > 14.0 else "temple_glyphs")


## Trees on the rock, clear of the lanes, and the great kapok over the ball court.
func _jungle() -> void:
	for chunk: Dictionary in _chunks:
		var shape := chunk["shape"] as PackedVector2Array
		if absf(_area(shape)) < 7.0:
			continue
		var middle := Vector2.ZERO
		for corner: Vector2 in shape:
			middle += corner / float(shape.size())
		if not Geometry2D.is_point_in_polygon(middle, shape) or middle.distance_to(Vector2(56, -25)) < 17.0:
			continue
		var pick := hash01(middle, 7)
		var base := Vector3(middle.x, float(chunk["crown"]) - 0.05, middle.y)
		var far := area_at(middle).is_empty() and _clearance(middle) > 3.0
		if far and pick < 0.62:
			put("kapok_tree", base, Vector3(9.0 + pick * 6.0, 9.0 + pick * 9.0, 9.0 + pick * 6.0), pick * 720.0, {}, "jungle_leaves" if pick < 0.34 else "jungle_leaves_deep")
		elif _clearance(middle) > 1.2:
			if pick < 0.5:
				put("jungle_palm", base, Vector3(4.2, 4.6 + pick * 4.0, 4.2), pick * 720.0)
			else:
				put("fern", base, Vector3(2.6, 1.5, 2.6), pick * 720.0, {}, "jungle_leaves")
	put("kapok_tree", Vector3(-47.5, 2.0, -33.0), Vector3(22, 27, 22), 15)


## Metres from [param point] to the nearest lane.
func _clearance(point: Vector2) -> float:
	var nearest := INF
	for entry: Dictionary in _areas:
		var shape := entry["shape"] as PackedVector2Array
		for i: int in shape.size():
			nearest = minf(nearest, point.distance_to(Geometry2D.get_closest_point_to_segment(point, shape[i], shape[(i + 1) % shape.size()])))
	return nearest


func _lights() -> void:
	# Glowing jade in the caves and round the pool, fire at the sites.
	for glow: Array in [[Vector3(13.6, -1.0, 0.0), 180], [Vector3(18.4, 0.7, -4.4), 0], [Vector3(3.3, -1.6, 17.6), 90], [Vector3(-11.3, -1.6, -19.0), 90]]:
		var at: Vector3 = glow[0]
		put("block", at, Vector3(0.5, 0.7, 0.3), float(glow[1]), {}, "glow_jade")
		lamp(at + Vector3(0, 0.3, 0) + Vector3(sin(deg_to_rad(float(glow[1]))), 0, cos(deg_to_rad(float(glow[1])))) * 0.7, 1.9, 9.0, "6ff0c0")
	lamp(Vector3(3.6, POOL + 1.6, -4.5), 1.0, 9.0, "7fe8cc")
	lamp(Vector3(2.5, POOL + 1.6, 9.5), 1.0, 9.0, "7fe8cc")
	lamp(Vector3(16.4, 3.0, 13.4), 1.4, 9.0, "ffc988")
	for fire: Vector3 in [Vector3(26.6, TERRACE, -30.8), Vector3(35.0, TERRACE, -30.6), Vector3(-17.4, POOL, -8.4), Vector3(-8.8, POOL, -8.6),
			Vector3(-4.4, 0, -42.4), Vector3(5.2, 0, -41.8), Vector3(22.8, 0, 12.8), Vector3(38.0, 0, 0.0)]:
		put("brazier", fire, Vector3(0.7, 1.0, 0.7))


# --- match ----------------------------------------------------------------------------------------

## The trunks can be crossed, rim to rim, and the aqueduct joins the palace to A.
func _check(analysis: MapAnalysis) -> bool:
	var across := analysis.path_length(Vector3(-3.4, 0, 20.5), Vector3(3.4, 0, -16.6))
	var high := analysis.path_length(Vector3(35, TERRACE, 9), Vector3(35.5, TERRACE, -14.4))
	print("over the Well: %.1f m, over the aqueduct: %.1f m" % [across, high])
	return across > 0.0 and across < 44.0 and high > 0.0 and high < 30.0


func _gameplay() -> void:
	spawns("attack", Vector3(1.0, 0, 52.6), 0, Vector3(20, 3, 9))
	spawns("defence", Vector3(1, 0, -33.6), 180, Vector3(18, 3, 9))
	put("bombsite", SITE_A, Vector3(10, 3, 9), 0, {"site": "A"})
	put("bombsite", SITE_B, Vector3(9, 3, 8), 0, {"site": "B"})


func _callouts() -> void:
	area("Basecamp", -10, 13, 39, 56)
	area("Camp Gate", -9, 12, 34, 38.6)
	area("Meadow", -4, 14, 23.5, 33.8)
	area("West Meadow", -33, -13.4, 21, 34)
	area("East Meadow", 14.4, 35, 22, 33)
	area("South Rim", -13, 2.8, 18.2, 22.2)
	_slope_area("Moss Steps", 3.2, 7.6, 7.6, 23.4, "", POOL)
	_slope_area("Garden Ramp", -32, -26, 16, 22.8, "", GARDEN)
	area("Hanging Gardens", -38, -21, -5.6, 15.4, "", GARDEN)
	_slope_area("Garden Steps", -25, -20, 2.4, 8, "entrance_b", POOL)
	area("Rain Balcony", 8, 13.4, 1.4, 17)
	area("Rain Room", 14.4, 23.8, 11.8, 20.8)
	area("Throne Room", 14.4, 23.8, 1.9, 10.8)
	area("Ruined Palace", 24.8, 31.4, 2, 20.6)
	area("Palace Loft", 31.6, 39, 2, 10, "", TERRACE)
	area("Aqueduct", 34, 37, -13, 1.8, "entrance_a", TERRACE)
	area("Idol Court", 22.4, 33.6, -4.8, 0.8, "entrance_a")
	_slope_area("Sun Stairs", 24, 31, -13, -5)
	_slope_area("Serpent Tunnel", 11, 22, -4.4, 0, "", POOL)
	area("World Tree", -7.4, 1.4, -2.4, 6.4, "mid")
	area("South Trunk", -5, -1.6, 6.4, 18)
	area("East Trunk", 1.6, 10.8, 3.6, 9)
	area("North Trunk", -1.2, 3.8, -15.4, -2.4)
	_slope_area("Loft Stairs", 33.4, 38, 10, 20.6)
	_slope_area("Priest's Ramp", -32.6, -27.4, -13, -5.6, "", GARDEN)
	area("Jade Pool", 1.8, 11, -11, 11, "", POOL)
	area("Drowned Court", -19.6, -7.8, -9.6, 5.6, "", POOL)
	area("Under the Roots", -15, -3, 6.4, 14.6, "entrance_b", POOL)
	_slope_area("Priest's Stair", -11.4, -6.6, -25.4, -13.8, "", POOL)
	area("North Rim", -6.4, 13.8, -26.4, -8)
	_slope_area("Rim Stair", 6.4, 13.8, -26.4, -21.4)
	area("Sun Terrace", 14.4, 40, -31.4, -13.4, "", TERRACE)
	_slope_area("Terrace Steps", 26, 32, -39.6, -32, "", 0.0)
	area("Priest's Court", -37, -11.8, -31, -12.8)
	area("Observatory", -17, 12.6, -45, -27)
	area("Sun Yard", 13.4, 34, -46, -36)


## A callout on a flight of steps: tall enough to hold its whole climb, so the walk along it is never unnamed.
func _slope_area(area_name: String, x1: float, x2: float, z1: float, z2: float, role: String = "", base: float = 0.0) -> void:
	put("callout", Vector3((x1 + x2) / 2.0, base, (z1 + z2) / 2.0), Vector3(x2 - x1, 6.0, z2 - z1), 0.0, {"name": area_name, "role": role})


func _tactical() -> void:
	anchor("Altar", "plant", Vector3(30.5, TERRACE, -23.2))
	anchor("Fallen Stone", "plant", Vector3(27.8, TERRACE, -19.4))
	anchor("Terrace Edge", "plant", Vector3(33.8, TERRACE, -20.4))
	anchor("Centre Court", "plant", Vector3(-13, POOL, -3.6))
	anchor("Root End", "plant", Vector3(-9.8, POOL, -2.4))
	anchor("West End", "plant", Vector3(-16.4, POOL, -5.0))
	anchor("Tree Deck", "default", Vector3(-0.2, 0, 4.8))
	anchor("Rim Watch", "default", Vector3(-0.4, 0, 20.4))
	anchor("Throne", "default", Vector3(20.0, 0, 5.0))
	anchor("Garden Bed", "default", Vector3(-27.0, GARDEN, 2.6))
	anchor("Terrace smoke", "utility", Vector3(30.8, 0, -0.6))
	anchor("Court smoke", "utility", Vector3(-24.0, GARDEN, 9.0))
	anchor("Balcony flash", "utility", Vector3(12.2, 0, 10.4))
	anchor("Steps flash", "utility", Vector3(-10.4, 0, 20.2))
	hint("ai_hold", Vector3(35.4, TERRACE, -28.6), 180, "A")
	hint("ai_hold", Vector3(23.4, TERRACE, -27.0), 200, "A")
	hint("ai_hold", Vector3(28.8, TERRACE, -30.0), 180, "A")
	hint("ai_hold", Vector3(-12.6, POOL, -10.4), 180, "B")
	hint("ai_hold", Vector3(-0.4, POOL, -11.4), 160, "B")
	hint("ai_hold", Vector3(-12.2, 0, -14.4), 180, "B")
	hint("ai_angle", Vector3(-3.6, 0, -15.0), 180, "")
	hint("ai_cover", Vector3(6.4, 0, -16.4), 180, "")
